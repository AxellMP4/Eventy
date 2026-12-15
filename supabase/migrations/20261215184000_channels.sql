-- Le QR de la TV ne contient que l’empreinte du secret éphémère détenu par l’écran.
create table eventy_private.displays(
 event_id uuid references public.events on delete cascade, kind text check(kind in ('tv','widget')),
 digest bytea unique not null, until_at timestamptz not null, mode text not null default 'mix',
 primary key(event_id,kind));
create table eventy_private.radio(
 id uuid primary key default gen_random_uuid(), event_id uuid references public.events on delete cascade,
 agent text not null, body text not null check(length(body) between 1 and 200),
 audio text, sent timestamptz not null default now());
create index radio_history on eventy_private.radio(event_id,sent desc);
alter table eventy_private.displays enable row level security;
alter table eventy_private.radio enable row level security;
revoke all on eventy_private.radio,eventy_private.displays from public,anon,authenticated,invitation_portal;
create function eventy_api.control(p_event uuid,p_data jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare role_name text:=eventy_private.duty(p_event); op text:=p_data->>'op'; k text:=p_data->>'kind';
 actor text:=left(md5(auth.uid()::text||p_event::text),8); voice text:=nullif(p_data->>'audio','');
begin
 if role_name is null then raise exception 'forbidden';end if;
 if op in ('read','talk') then
   if op='talk' then
     perform 1 from public.events where id=p_event and not archived and ends_at>now() for update;
     if not found or length(voice)>90000 or voice!~'^[a-zA-Z0-9+/=]+$' then raise exception 'invalid';end if;
     if (select count(*) from eventy_private.radio where event_id=p_event and agent=actor and sent>now()-interval '1 minute')>=12 then raise exception 'limit';end if;
     insert into eventy_private.radio(event_id,agent,body,audio) values(p_event,actor,trim(p_data->>'body'),voice);
     delete from eventy_private.radio where id in (select id from eventy_private.radio where event_id=p_event order by sent desc offset 40);
   end if;
   return (select coalesce(jsonb_agg(jsonb_build_object('id',id,'agent',agent,'body',body,'sent',sent,'voice',audio is not null) order by sent desc),'[]')
    from eventy_private.radio where event_id=p_event and sent>now()-interval '12 hours');
 elsif op='play' then
    return (select jsonb_build_object('audio',audio) from eventy_private.radio where id=(p_data->>'id')::uuid and event_id=p_event and sent>now()-interval '12 hours');
 end if;
 if role_name<>'owner' or k not in ('tv','widget') then raise exception 'forbidden';end if;
 if op='pair' and p_data->>'hash' ~ '^[0-9a-f]{64}$' then
    insert into eventy_private.displays(event_id,kind,digest,until_at)
    values(p_event,k,decode(p_data->>'hash','hex'),now()+interval '12 hours')
    on conflict(event_id,kind) do update set digest=excluded.digest,until_at=excluded.until_at,mode='mix';
 elsif op='stop' then
    delete from eventy_private.displays where event_id=p_event and kind=k;
 elsif op='mode' and p_data->>'mode' in ('mix','photo','news','count','pause','poll') then
    update eventy_private.displays set mode=p_data->>'mode' where event_id=p_event and kind=k;
 end if;
 return coalesce((select jsonb_build_object('mode',mode,'until',until_at) from eventy_private.displays
 where event_id=p_event and kind=k and until_at>now()),'{}');
end $$;
create function public.control(p_event uuid,p_data jsonb) returns jsonb language sql security invoker set search_path='' as $$
select eventy_api.control(p_event,p_data)$$;
revoke all on function public.control(uuid,jsonb),eventy_api.control(uuid,jsonb) from public,anon,invitation_portal;
grant execute on function public.control(uuid,jsonb),eventy_api.control(uuid,jsonb) to authenticated;
create function public.display_feed(p_secret text,p_kind text) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare ev uuid; title text; scene text; crowd integer; entry jsonb;
begin
 select e.id,e.name,d.mode into ev,title,scene from eventy_private.displays d join public.events e on e.id=d.event_id
 where d.digest=sha256(convert_to(p_secret,'UTF8')) and d.kind=p_kind and d.until_at>now() and not e.archived;
 if ev is null then return null;end if;
 select coalesce(sum(coalesce(t.admitted,1+g.companions)),0) into crowd from public.tickets t join public.guests g on t.guest_id=g.id
 where t.event_id=ev and not t.outside and t.used_at is not null and t.revoked_at is null and g.status='accepted';
 if p_kind='widget' then
    return jsonb_build_object('inside',crowd,'alerts',(select count(*) from public.activity where event_id=ev and not resolved and
       (action like 'incident_%' or action like 'scan_%' and action not in ('scan_valid','scan_exit'))));
 end if;
 if scene='pause' then return jsonb_build_object('mode','pause');end if;
 if scene in ('mix','news','photo','poll') then
   select jsonb_build_object('kind',kind,'body',body,'image',picture,
     'yes',(select count(*) from eventy_private.votes where post=p.id and choice))
   into entry from eventy_private.posts p where p.event_id=ev and visible and kind in ('news','photo','poll','award')
     and (scene='mix' or kind=scene or scene='poll' and kind='award')
   order by md5(p.id::text || floor(extract(epoch from now())/12)::text) limit 1;
 end if;
 return jsonb_build_object('title',title,'mode',scene,'entry',entry,'inside',crowd);
end $$;
revoke all on function public.display_feed(text,text) from public,anon,authenticated;
grant execute on function public.display_feed(text,text) to invitation_portal;
create function eventy_private.end_radio() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.action='guests_cleared' then
   delete from eventy_private.radio where event_id=new.event_id;
   delete from eventy_private.displays where event_id=new.event_id;
   delete from eventy_private.stations where event_id=new.event_id;
 end if;
 return new;
end $$;
revoke all on function eventy_private.end_radio() from public,anon,authenticated,invitation_portal;
create trigger close_channels after insert on public.activity for each row when (new.action='guests_cleared') execute function eventy_private.end_radio();
