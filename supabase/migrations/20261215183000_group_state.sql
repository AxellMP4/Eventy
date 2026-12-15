alter table public.tickets add column peak integer;
update public.tickets t set peak=coalesce(t.admitted,g.companions+1) from public.guests g where t.guest_id=g.id and t.used_at is not null;
create function eventy_private.arrivals() returns trigger language plpgsql set search_path='' as $$
begin
 new.peak:=greatest(old.peak,new.admitted);
 return new;
end $$;
revoke all on function eventy_private.arrivals() from public,anon,authenticated,invitation_portal;
create trigger record_arrivals before update of admitted on public.tickets for each row execute function eventy_private.arrivals();
create or replace function eventy_api.eventy_snapshot() returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare owner uuid := eventy_private.organizer_id();
begin
  return jsonb_build_object(
    'events',coalesce((select jsonb_agg(to_jsonb(e)-'owner_id' order by e.starts_at)
      from public.events e where e.owner_id=owner),'[]'),
    'guests',coalesce((select jsonb_agg(to_jsonb(g) || jsonb_build_object(
        'ticket_id',t.id,'outside',t.outside,'admitted',t.admitted,'peak',t.peak,'used_at',coalesce(t.used_at,h.entered),'previous_tickets',h.previous)
        order by g.submitted_at desc)
      from public.guests g join public.events e on e.id=g.event_id
      left join public.tickets t on t.guest_id=g.id and t.revoked_at is null
      left join lateral (select max(old.used_at) entered,
        jsonb_agg(jsonb_build_object('id',old.id,'issued_at',old.issued_at,'revoked_at',old.revoked_at,
          'used_at',old.used_at) order by old.issued_at desc) previous
        from public.tickets old where old.guest_id=g.id and old.event_id=g.event_id and old.revoked_at is not null) h on true
      where e.owner_id=owner),'[]'),
    'activity',coalesce((select jsonb_agg(a order by a.created_at desc) from (
      select l.* from public.activity l join public.events e on e.id=l.event_id
      where e.owner_id=owner order by l.created_at desc limit 250) a),'[]')
  );
end $$;

create or replace function eventy_api.pulse(p_event uuid,p_data jsonb) returns jsonb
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
      sum(case when t.used_at is null then 0 else coalesce(t.peak,1+g.companions) end) as arrived,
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
