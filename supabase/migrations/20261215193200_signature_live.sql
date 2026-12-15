-- File volontaire liée au billet. L'appel n'est jamais un contrôle d'entrée.
create table eventy_private.lines(
 event_id uuid primary key references public.events on delete cascade,
 enabled boolean not null default false, flash_at timestamptz);
create table eventy_private.turns(
 ticket uuid primary key references public.tickets on delete cascade,
 id uuid not null unique default gen_random_uuid(), queued_at timestamptz not null default clock_timestamp(), called_at timestamptz);
alter table eventy_private.lines enable row level security;
alter table eventy_private.turns enable row level security;
revoke all on eventy_private.lines,eventy_private.turns from public,anon,authenticated,invitation_portal;
create function eventy_private.waiting(ev uuid) returns table(id uuid,ticket uuid,ordinal bigint)
language sql stable security definer set search_path='' as $$
 select q.id,q.ticket,row_number() over(order by q.queued_at,q.id)
 from eventy_private.turns q join public.tickets t on q.ticket=t.id join public.guests g on t.guest_id=g.id
 where t.event_id=ev and t.revoked_at is null and t.used_at is null and g.status='accepted' and not g.absent
 and q.called_at is null
$$;
revoke all on function eventy_private.waiting(uuid) from public,anon,authenticated,invitation_portal;

create function public.signature_session(p_token text,p_action text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare ev uuid; who uuid; arrived boolean; opened boolean; moment timestamptz; rank_no bigint; rate int; called boolean;
begin
 if p_action not in ('status','join','leave') then raise exception 'invalid';end if;
 select e.id,t.id,t.used_at is not null into ev,who,arrived
 from public.tickets t join public.events e on e.id=t.event_id join public.guests g on g.id=t.guest_id
 where t.token_hash=sha256(convert_to(p_token,'UTF8')) and t.revoked_at is null and g.status='accepted'
 and not g.absent and e.published and not e.archived and e.ends_at>now();
 if ev is null then raise exception 'forbidden';end if;
 if p_action<>'status' then perform 1 from public.events where id=ev for update;end if;
 select enabled,flash_at into opened,moment from eventy_private.lines where event_id=ev;
 if p_action='join' and opened and not arrived then
    insert into eventy_private.turns(ticket) values(who) on conflict do nothing;
 elsif p_action='leave' then delete from eventy_private.turns where ticket=who;end if;
 if not arrived then
   select q.called_at is not null into called from eventy_private.turns q where q.ticket=who;
   if called=false then
     select w.ordinal into rank_no from eventy_private.waiting(ev) w where w.ticket=who;
     select count(*) into rate from eventy_private.turns q join public.tickets t on q.ticket=t.id
     where t.event_id=ev and q.called_at>=now()-interval '10 minutes';
   end if;
 end if;
 return jsonb_build_object('open',coalesce(opened,false) and not arrived,'called',coalesce(called,false),'rank',rank_no,
 'minutes',case when rate>0 then ceil(rank_no*10.0/rate) end,'flash',extract(epoch from moment)*1000,
 'clock',extract(epoch from clock_timestamp())*1000);
end $$;
revoke all on function public.signature_session(text,text) from public,anon,authenticated;
grant execute on function public.signature_session(text,text) to invitation_portal;

create or replace function eventy_private.feed(ev uuid, who uuid, manager boolean) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'kind',p.kind,'body',p.body,'picture',p.picture,
 'amount',p.amount,'visible',p.visible,'done',p.done,'mine',coalesce(p.guest_id=who,false),
 'person',case when manager and p.kind in ('meal','seat') then p.guest_id end,
 'author',case when manager and p.kind in ('meal','seat') then g.first_name||' '||g.last_name end,
 'yes',(select count(*) from eventy_private.votes where post=p.id and choice),
 'no',(select count(*) from eventy_private.votes where post=p.id and not choice),
 'vote',(select choice from eventy_private.votes where post=p.id and voter=who)) order by p.created_at desc),'[]')
 from eventy_private.posts p left join public.guests g on g.id=p.guest_id
 where p.event_id=ev and (manager or (p.visible and p.kind in ('photo','note','ride','song','poll','gift','news','friend','award','challenge','quiz','lost')) or (p.guest_id=who))
$$;
create or replace function eventy_api.board(p_event uuid,p_data jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare op text:=p_data->>'op'; k text:=p_data->>'kind'; item uuid:=(p_data->>'id')::uuid; target uuid:=(p_data->>'person')::uuid; role_name text:=eventy_private.duty(p_event); n integer;
begin
 if role_name is null or role_name='scanner' then raise exception 'forbidden';end if;
 if op<>'read' then perform 1 from public.events where id=p_event for update;end if;
 if op in ('flash','start_line','stop_line','call') then
   if not exists(select from public.events where id=p_event and published and not archived and ends_at>now()) then raise exception 'inactive';end if;
   if op='flash' then
      insert into eventy_private.lines(event_id,flash_at) values(p_event,now()+interval '18 seconds')
      on conflict(event_id) do update set flash_at=excluded.flash_at where eventy_private.lines.flash_at is null or eventy_private.lines.flash_at<now()-interval '12 seconds';
      if not found then raise exception 'already_scheduled';end if;
   elsif op='call' then
      update eventy_private.turns set called_at=now() where id=item and id=(select w.id from eventy_private.waiting(p_event) w where w.ordinal=1);
      if not found then raise exception 'expired';end if;
   else
      insert into eventy_private.lines(event_id,enabled) values(p_event,op='start_line') on conflict(event_id) do update set enabled=excluded.enabled;
   end if;
 elsif op='move' and role_name='owner' then
   update eventy_private.posts set amount=(p_data->>'amount')::int where event_id=p_event and kind='table' and id=item and (p_data->>'amount')::int between 0 and 999999;
   if not found then raise exception 'invalid_table';end if;
 elsif op='add' then
   if k='table' and (role_name<>'owner' or exists(select from eventy_private.posts where event_id=p_event and kind='table' and lower(body)=lower(trim(p_data->>'body')))) then raise exception 'invalid_table';end if;
   if k='seat' and role_name='owner' and exists(select from eventy_private.posts where event_id=p_event and kind='table' and body=trim(p_data->>'body')) and exists(select from public.guests where id=target and event_id=p_event and status='accepted') then
     delete from eventy_private.posts where event_id=p_event and guest_id=target and kind='seat';
     insert into eventy_private.posts(event_id,guest_id,kind,body) values(p_event,target,k,trim(p_data->>'body'));
   elsif k in ('task','cost','income','budget','table','news','poll','gift','song','award','challenge','quiz') then
     insert into eventy_private.posts(event_id,kind,body,amount,visible)
     values(p_event,k,trim(p_data->>'body'),coalesce((p_data->>'amount')::int,0),k in ('news','poll','gift','song','award','challenge','quiz'));
   else raise exception 'forbidden';end if;
 elsif op='delete' then
   if exists(select from eventy_private.posts t where t.event_id=p_event and t.kind='table' and t.id=item and
     (role_name<>'owner' or exists(select from eventy_private.posts s where s.event_id=p_event and s.kind='seat' and s.body=t.body))) then raise exception 'table_occupied';end if;
   delete from eventy_private.posts where event_id=p_event and id=item and (role_name='owner' or kind not in ('meal','seat'));
 elsif op='approve' then
   update eventy_private.posts set visible=true where event_id=p_event and id=item and kind in ('photo','ride','song','note','friend','lost');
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
 'line',jsonb_build_object('opened',coalesce((select enabled from eventy_private.lines where event_id=p_event),false),
 'flash',(select extract(epoch from flash_at) from eventy_private.lines where event_id=p_event),
 'waiting',(select count(*) from eventy_private.waiting(p_event)),
 'first',(select w.id from eventy_private.waiting(p_event) w where w.ordinal=1)),
 'posts',case when role_name='owner' then eventy_private.feed(p_event,null,true)
   else (select coalesce(jsonb_agg(x),'[]') from jsonb_array_elements(eventy_private.feed(p_event,null,true)) x where x->>'kind' not in ('meal','seat')) end,
 'inside',(select coalesce(sum(coalesce(t.admitted,g.companions+1)),0) from public.tickets t join public.guests g on g.id=t.guest_id
 where t.event_id=p_event and t.used_at is not null and t.revoked_at is null and not t.outside and g.status='accepted'),
 'doors',(select coalesce(jsonb_agg(d),'[]') from (select door,count(*) as total from eventy_private.gates m join public.tickets t on t.id=m.ticket where t.event_id=p_event and m.movement<>'exit' group by door) d),
 'outside',case when role_name='owner' then (select coalesce(jsonb_agg(guest_id),'[]') from public.tickets where event_id=p_event and outside and revoked_at is null) else '[]'::jsonb end);
end $$;
create or replace function public.guest_board(p_token text,p_data jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare ev uuid; who uuid; op text:=p_data->>'op'; k text:=p_data->>'kind'; item uuid:=(p_data->>'id')::uuid;
 photo text:=p_data->>'picture'; ending timestamptz;
begin
 select e.id,t.guest_id,e.ends_at into ev,who,ending from public.tickets t join public.events e on t.event_id=e.id
 join public.guests g on g.id=t.guest_id where t.token_hash=sha256(convert_to(p_token,'UTF8'))
 and t.revoked_at is null and g.status='accepted' and e.published and not e.archived and e.ends_at+interval '30 days'>now();
 if ev is null then raise exception 'forbidden';end if;
 if op<>'read' then perform 1 from public.events where id=ev for update;end if;
 if op='add' then
   if k is null or k not in ('photo','lost','note','song','ride','meal','friend','rating') or p_data->>'consent' is distinct from 'true'
      or (ending<=now() and k not in ('photo','lost','note','rating')) then raise exception 'forbidden';end if;
   if k='rating' and (ending>now() or (p_data->>'body') !~ '^[1-5]$') then raise exception 'invalid';end if;
   if (select count(*) from eventy_private.posts where guest_id=who)>=24
     or (select count(*) from eventy_private.posts where event_id=ev and guest_id is not null)>=300 then raise exception 'full';end if;
   if k in ('photo','lost') then
     if photo is null or length(photo)>95000 or photo not like '/9j/%' or photo !~ '^[A-Za-z0-9+/=]+$'
        or (select count(*) from eventy_private.posts where kind in ('photo','lost') and event_id=ev)>=30 then raise exception 'photo_limit';end if;
   else photo:=null;end if;
   if k in ('meal','friend','rating') then delete from eventy_private.posts where guest_id=who and kind=k;end if;
   insert into eventy_private.posts(event_id,guest_id,kind,body,picture) values(ev,who,k,trim(p_data->>'body'),photo);
 elsif op='delete' then
   delete from eventy_private.posts where event_id=ev and guest_id=who and id=item and kind<>'seat';
 elsif op='vote' and ending>now() then
   if not exists(select from eventy_private.posts where event_id=ev and id=item and kind in ('song','poll','gift','award','quiz') and visible) then raise exception 'forbidden';end if;
   if exists(select from eventy_private.posts where id=item and kind='gift') then
     if (p_data->>'choice')::boolean then
       if exists(select from eventy_private.votes where post=item and voter<>who) then raise exception 'reserved';end if;
     else delete from eventy_private.votes where post=item and voter=who;
       return eventy_private.feed(ev,who,false);end if;
   end if;
   insert into eventy_private.votes values(item,who,(p_data->>'choice')::boolean)
     on conflict(post,voter) do update set choice=excluded.choice;
 end if;
 return eventy_private.feed(ev,who,false);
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
     'duplicates',(select count(*) from public.activity where event_id=p_event and action='scan_already_used' and created_at>=now()-interval '5 minutes'),
     'inside',(select coalesce(sum(coalesce(t.admitted,1+g.companions)),0) from public.tickets t join public.guests g on t.guest_id=g.id
     where t.event_id=p_event and t.used_at is not null and not t.outside and t.revoked_at is null and g.status='accepted'),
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
   'duplicates',(select count(*) from public.activity where event_id=p_event and action='scan_already_used' and created_at>=now()-interval '5 minutes'),
   'actions',(select coalesce(jsonb_object_agg(d.action,d.total),'{}') from (select action,count(*) total from public.activity where event_id=p_event group by action) d),
   'routes',(select coalesce(jsonb_agg(d),'[]') from (
     select origin,door as destination,count(*) as total from (
       select m.door,lag(m.door) over(partition by m.ticket order by m.at_time) origin
       from eventy_private.gates m join public.tickets t on m.ticket=t.id where t.event_id=p_event
     ) m where origin is not null and origin<>door group by origin,door
   ) d),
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
