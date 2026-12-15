-- Comptabilité des places. Une sortie concerne tout le groupe présent.
alter table public.tickets add column admitted integer check (admitted > 0);
alter table eventy_private.gates add column quantity integer check (quantity > 0);
alter table public.activity add column door text, add column operator_code text,
 add column assignee text, add column resolved boolean not null default false;
create index pulse_history on public.activity(event_id,created_at desc,id desc);

create table eventy_private.zones(
 event_id uuid references public.events on delete cascade, door text not null,
 badge text not null, primary key(event_id,door));
alter table eventy_private.zones enable row level security;
revoke all on eventy_private.zones from public,anon,authenticated,invitation_portal;
create table eventy_private.stations(
 event_id uuid references public.events on delete cascade, person uuid references auth.users on delete cascade,
 device uuid, door text not null, seen timestamptz not null default now(), primary key(event_id,person,device));
alter table eventy_private.stations enable row level security;
revoke all on eventy_private.stations from public,anon,authenticated,invitation_portal;

create function eventy_api.pulse_gate(p_event uuid,p_token text,p_door text,p_exit boolean,p_count integer,p_request uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare t public.tickets; g public.guests; outcome text; stamp timestamptz; prev text; required text;
 gate text:=left(coalesce(nullif(trim(p_door),''),'Entrée principale'),40);
 total int; n int; inside int; agent text:=left(md5(auth.uid()::text||p_event::text),8);
begin
 if eventy_private.duty(p_event) is null or p_count is null or p_count<0 or p_exit is null then raise exception 'forbidden';end if;
 perform 1 from public.events where id=p_event and published and not archived and ends_at>clock_timestamp() for share;
 if not found then raise exception 'event_closed';end if;
 select * into t from public.tickets where event_id=p_event and token_hash=sha256(convert_to(p_token,'UTF8')) for update;
 if not found then
   outcome:=case when exists(select from public.tickets other where other.token_hash=sha256(convert_to(p_token,'UTF8')) and eventy_private.duty(other.event_id) is not null) then 'wrong_event' else 'invalid' end;
 elsif t.revoked_at is not null then outcome:='revoked';
 else
   select * into g from public.guests where id=t.guest_id and event_id=p_event and status='accepted' and not absent;
   if not found then outcome:='invalid';
   else
     total:=1+g.companions;
     inside:=case when t.used_at is null or t.outside then 0 else coalesce(t.admitted,total) end;
     select badge into required from eventy_private.zones where event_id=p_event and door=lower(gate);
     select door,at_time into prev,stamp from eventy_private.gates where ticket=t.id and movement<>'exit' order by at_time desc limit 1;
     stamp:=coalesce(stamp,t.used_at);
     if p_exit and inside=0 then outcome:='not_inside';
     elsif not p_exit and required is not null and required is distinct from g.badge then outcome:='zone';
     elsif not p_exit and inside>=total then outcome:='already_used';
     elsif not p_exit and p_count>total-inside then outcome:='overflow';
     else
       n:=case when p_exit then inside when p_count=0 then total-inside else p_count end;
       stamp:=clock_timestamp();
       outcome:=case when p_exit then 'exit' else 'valid' end;
       update public.tickets set outside=p_exit,used_at=coalesce(used_at,stamp),
          admitted=case when p_exit then null else inside+n end where id=t.id;
       insert into eventy_private.gates(ticket,person,door,movement,quantity,at_time)
         values(t.id,auth.uid(),gate,case when p_exit then 'exit' when t.outside then 'return' else 'in' end,n,stamp);
       inside:=case when p_exit then 0 else inside+n end;
     end if;
   end if;
 end if;
 -- La même tentative ne peut jamais débiter deux fois un groupe, même après un délai réseau.
 insert into public.activity(id,event_id,target_id,action,door,operator_code)
 values(coalesce(p_request,gen_random_uuid()),p_event,t.id,'scan_'||outcome,gate,agent);
 return jsonb_build_object('result',outcome,'used_at',stamp,'seats',n,'remaining',total-inside,
 'vip',g.badge='VIP','previous',prev,'name',g.first_name||' '||g.last_name);
exception when unique_violation then return jsonb_build_object('result','uncertain');
end $$;
create function public.pulse_gate(p_event uuid,p_token text,p_door text,p_exit boolean,p_count integer,p_request uuid)
returns jsonb language sql security invoker set search_path='' as $$select eventy_api.pulse_gate(p_event,p_token,p_door,p_exit,p_count,p_request)$$;
create or replace function eventy_api.passage(p_event uuid,p_token text,p_door text,p_exit boolean) returns jsonb
language sql security definer set search_path='' as $$select eventy_api.pulse_gate(p_event,p_token,p_door,p_exit,0,null)$$;
create or replace function eventy_api.check_entry(p_event uuid,p_token text) returns jsonb
language sql security definer set search_path='' as $$select eventy_api.pulse_gate(p_event,p_token,'Entrée principale',false,0,null)$$;

create function eventy_api.pulse(p_event uuid,p_data jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare role_name text:=eventy_private.duty(p_event); op text:=p_data->>'op'; gate text:=left(trim(p_data->>'door'),40);
 actor text:=left(md5(auth.uid()::text||p_event::text),8); badge_name text:=nullif(trim(p_data->>'badge'),'');
begin
 if role_name is null then raise exception 'forbidden'; end if;
 if op='zone' and role_name='owner' and length(gate)>0 then
    if badge_name is null then delete from eventy_private.zones where event_id=p_event and door=lower(gate);
    else insert into eventy_private.zones values(p_event,lower(gate),left(badge_name,32))
    on conflict(event_id,door) do update set badge=excluded.badge;end if;
    return '{}'::jsonb;
 end if;
 if op='station' then
    insert into eventy_private.stations values(p_event,auth.uid(),(p_data->>'device')::uuid,gate,now())
    on conflict(event_id,person,device) do update set seen=now(),door=excluded.door;
    return jsonb_build_object('badge',(select badge from eventy_private.zones where event_id=p_event and door=lower(gate)),
     'traffic',(select coalesce(jsonb_object_agg(d.c,d.n),'{}') from
      (select m.door c,count(*) n from eventy_private.gates m join public.tickets t on m.ticket=t.id
      where t.event_id=p_event and m.at_time>now()-interval '5 minutes' and movement<>'exit' group by m.door) d));
 end if;
 if op in ('signal','sync') then
    insert into public.activity(event_id,target_id,action,operator_code,door) values(p_event,gen_random_uuid(),'incident_'||op,actor,gate);
    return '{}'::jsonb;
 end if;
 if role_name='scanner' then raise exception 'forbidden'; end if;
 if op='assign' then
   update public.activity set assignee=nullif(left(trim(p_data->>'assignee'),40),''),resolved=coalesce((p_data->>'resolved')::boolean,false)
    where event_id=p_event and id=(p_data->>'id')::uuid and (action like 'incident_%' or action like 'scan_%' and action not in ('scan_valid','scan_exit'));
   return '{}'::jsonb;
 end if;
 if op in ('log','issues') then
   return (select coalesce(jsonb_agg(x order by x.created_at desc,x.id desc),'[]') from (
     select a.*, case when role_name='owner' then g.first_name||' '||g.last_name end as guest,
       a.created_at::text as cursor_time
     from public.activity a left join public.tickets t on a.target_id=t.id and t.event_id=p_event
     left join public.guests g on g.id=coalesce(t.guest_id,a.target_id) and g.event_id=p_event
     where a.event_id=p_event and (p_data->>'before' is null or (a.created_at,a.id)<((p_data->>'before')::timestamptz,(p_data->>'cursor')::uuid))
       and (p_data->>'day' is null or (a.created_at at time zone 'Europe/Paris')::date=(p_data->>'day')::date)
       and (coalesce(p_data->>'scans','false')<>'true' or a.action like 'scan_%')
       and (op='log' or a.action like 'incident_%' or a.action like 'scan_%' and a.action not in ('scan_valid','scan_exit'))
       and position(lower(coalesce(p_data->>'query','')) in lower(concat_ws(' ',a.door,a.operator_code,a.assignee,
        case when role_name='owner' then g.first_name||' '||g.last_name end,to_char(a.created_at at time zone 'Europe/Paris','HH24:MI'))))>0
     order by a.created_at desc,a.id desc limit 50) x);
 end if;
 return jsonb_build_object(
   'stations',(select count(*) from eventy_private.stations where event_id=p_event and seen>now()-interval '45 seconds'),
   'open',(select count(*) from public.activity where event_id=p_event and not resolved and
       (action like 'incident_%' or action like 'scan_%' and action not in ('scan_valid','scan_exit'))),
   'groups',(select coalesce(jsonb_agg(d),'[]') from (
     select coalesce(nullif(g.badge,''),'Standard') as category,sum(1+g.companions) as expected,
      sum(case when t.used_at is null then 0 else coalesce(t.admitted,1+g.companions) end) as arrived,
      sum(case when t.used_at is null or t.outside then 0 else coalesce(t.admitted,1+g.companions) end) as inside
      from public.guests g left join public.tickets t on t.guest_id=g.id and t.revoked_at is null
      where g.event_id=p_event and g.status='accepted' and not g.absent group by 1) d),
   'minutes',(select coalesce(jsonb_agg(d order by d.minute),'[]') from (
     select floor(extract(epoch from m.at_time)/60)::bigint as minute,m.door,
     sum(case when m.movement='exit' then 0 else coalesce(m.quantity,1+g.companions) end) as arrivals,
     sum(case when m.movement='exit' then coalesce(m.quantity,1+g.companions) else 0 end) as departures
     from eventy_private.gates m join public.tickets t on t.id=m.ticket join public.guests g on g.id=t.guest_id
     where t.event_id=p_event group by 1,2) d));
end $$;
create function public.pulse(p_event uuid,p_data jsonb) returns jsonb language sql security invoker set search_path='' as $$select eventy_api.pulse(p_event,p_data)$$;
revoke all on function public.pulse(uuid,jsonb),eventy_api.pulse(uuid,jsonb),public.pulse_gate(uuid,text,text,boolean,integer,uuid),eventy_api.pulse_gate(uuid,text,text,boolean,integer,uuid) from public,anon,invitation_portal;
grant execute on function public.pulse(uuid,jsonb),eventy_api.pulse(uuid,jsonb),public.pulse_gate(uuid,text,text,boolean,integer,uuid),eventy_api.pulse_gate(uuid,text,text,boolean,integer,uuid) to authenticated;
create or replace function eventy_api.board(p_event uuid,p_data jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare op text:=p_data->>'op'; k text:=p_data->>'kind'; item uuid:=(p_data->>'id')::uuid; target uuid:=(p_data->>'person')::uuid; role_name text:=eventy_private.duty(p_event); n integer;
begin
 if role_name is null or role_name='scanner' then raise exception 'forbidden';end if;
 if op<>'read' then perform 1 from public.events where id=p_event for update;end if;
 if op='add' then
   if k='seat' and role_name='owner' and exists(select from public.guests where id=target and event_id=p_event and status='accepted') then
     delete from eventy_private.posts where event_id=p_event and guest_id=target and kind='seat';
     insert into eventy_private.posts(event_id,guest_id,kind,body) values(p_event,target,k,trim(p_data->>'body'));
   elsif k in ('task','cost','income','budget','table','news','poll','gift','song') then
     insert into eventy_private.posts(event_id,kind,body,amount,visible)
     values(p_event,k,trim(p_data->>'body'),coalesce((p_data->>'amount')::int,0),k in ('news','poll','gift','song'));
   else raise exception 'forbidden';end if;
 elsif op='delete' then
   delete from eventy_private.posts where event_id=p_event and id=item and (role_name='owner' or kind not in ('meal','seat'));
 elsif op='approve' then
   update eventy_private.posts set visible=true where event_id=p_event and id=item and kind in ('photo','ride','song','note');
 elsif op='done' then
   update eventy_private.posts set done=not done where event_id=p_event and id=item and kind in ('task','gift');
 elsif op='release' and role_name='owner' then
   insert into eventy_private.gates(ticket,person,door,movement,quantity)
    select t.id,auth.uid(),'Accueil','exit',coalesce(t.admitted,1+g.companions) from public.tickets t join public.guests g on g.id=t.guest_id
    where t.event_id=p_event and t.guest_id=target and t.used_at is not null and not t.outside and t.revoked_at is null;
   update public.tickets set outside=true,admitted=null where event_id=p_event and guest_id=target and used_at is not null and not outside and revoked_at is null returning 1 into n;
   if n is null then raise exception 'invalid_transition';end if;
   insert into public.activity(event_id,target_id,action) values(p_event,target,'scan_exit');
 end if;
 return jsonb_build_object(
 'posts',case when role_name='owner' then eventy_private.feed(p_event,null,true)
   else (select coalesce(jsonb_agg(x),'[]') from jsonb_array_elements(eventy_private.feed(p_event,null,true)) x where x->>'kind' not in ('meal','seat')) end,
 'inside',(select coalesce(sum(coalesce(t.admitted,g.companions+1)),0) from public.tickets t join public.guests g on g.id=t.guest_id
 where t.event_id=p_event and t.used_at is not null and t.revoked_at is null and not t.outside and g.status='accepted'),
 'doors',(select coalesce(jsonb_agg(d),'[]') from (select door,count(*) as total from eventy_private.gates m join public.tickets t on t.id=m.ticket where t.event_id=p_event and m.movement<>'exit' group by door) d),
 'outside',case when role_name='owner' then (select coalesce(jsonb_agg(guest_id),'[]') from public.tickets where event_id=p_event and outside and revoked_at is null) else '[]'::jsonb end);
end $$;
create or replace function public.personal_ticket(p_token text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select case
    when t.revoked_at is not null or g.status<>'accepted' then jsonb_build_object('status','revoked')
    when t.used_at is not null and not t.outside and coalesce(t.admitted,1+g.companions)>=1+g.companions then jsonb_build_object('status','used','stamp',t.used_at,
      'event',e.name,'style',e.ticket_style,'tint',e.ticket_tint,'hue',case when e.ticket_art=-2 then e.hue else 0 end,
      'art',case when e.ticket_art=-2 then e.art else e.ticket_art end)
    when not e.published or e.archived or e.ends_at<=now() then jsonb_build_object('status','closed')
    else jsonb_build_object('status','active','event',e.name,'venue',e.venue,'start',e.starts_at,
      'look',e.look-'music'-'location','category',case when e.look->>'categories'='true' and g.badge in ('VIP','Équipe','Staff','Artiste','Presse','Famille') then g.badge end,
      'categoryTint',case when e.look->>'categories'='true' then g.tint end,'end',e.ends_at,'program',e.program,'map_pin',e.map_pin,'practical',e.practical,
      'art',case when e.ticket_art=-2 then e.art else e.ticket_art end,
      'cover',case when e.ticket_art=-2 then e.cover else '' end,
      'hue',case when e.ticket_art=-2 then e.hue else 0 end,
      'style',e.ticket_style,'radius',e.ticket_radius,'tint',e.ticket_tint,
      'tilt',e.ticket_tilt,'foil',e.ticket_foil,'label',e.ticket_label,
      'seats',1+g.companions-coalesce(t.admitted,0),'name',g.first_name || ' ' || g.last_name) end
  from public.tickets t join public.guests g on g.id=t.guest_id join public.events e on e.id=t.event_id
  where t.token_hash=sha256(convert_to(p_token,'UTF8'));
$$;

