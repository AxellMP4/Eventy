-- Plan des tables. Pour les tables seules, amount encode x * 1000 + y sur une grille de 1000 unités.
create or replace function eventy_api.board(p_event uuid,p_data jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare op text:=p_data->>'op'; k text:=p_data->>'kind'; item uuid:=(p_data->>'id')::uuid; target uuid:=(p_data->>'person')::uuid; role_name text:=eventy_private.duty(p_event); n integer;
begin
 if role_name is null or role_name='scanner' then raise exception 'forbidden';end if;
 if op<>'read' then perform 1 from public.events where id=p_event for update;end if;
 if op='move' and role_name='owner' then
   update eventy_private.posts set amount=(p_data->>'amount')::int where event_id=p_event and kind='table' and id=item and (p_data->>'amount')::int between 0 and 999999;
   if not found then raise exception 'invalid_table';end if;
 elsif op='add' then
   if k='table' and (role_name<>'owner' or exists(select from eventy_private.posts where event_id=p_event and kind='table' and lower(body)=lower(trim(p_data->>'body')))) then raise exception 'invalid_table';end if;
   if k='seat' and role_name='owner' and exists(select from eventy_private.posts where event_id=p_event and kind='table' and body=trim(p_data->>'body')) and exists(select from public.guests where id=target and event_id=p_event and status='accepted') then
     delete from eventy_private.posts where event_id=p_event and guest_id=target and kind='seat';
     insert into eventy_private.posts(event_id,guest_id,kind,body) values(p_event,target,k,trim(p_data->>'body'));
   elsif k in ('task','cost','income','budget','table','news','poll','gift','song','award') then
     insert into eventy_private.posts(event_id,kind,body,amount,visible)
     values(p_event,k,trim(p_data->>'body'),coalesce((p_data->>'amount')::int,0),k in ('news','poll','gift','song','award'));
   else raise exception 'forbidden';end if;
 elsif op='delete' then
   if exists(select from eventy_private.posts t where t.event_id=p_event and t.kind='table' and t.id=item and
     (role_name<>'owner' or exists(select from eventy_private.posts s where s.event_id=p_event and s.kind='seat' and s.body=t.body))) then raise exception 'table_occupied';end if;
   delete from eventy_private.posts where event_id=p_event and id=item and (role_name='owner' or kind not in ('meal','seat'));
 elsif op='approve' then
   update eventy_private.posts set visible=true where event_id=p_event and id=item and kind in ('photo','ride','song','note','friend');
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
create or replace function public.portal_feed(p_token text,p_data jsonb,p_revision text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare entries jsonb; revision text; ended boolean; title text; deadline timestamptz; thanks text; guide jsonb; accent text;
begin
 entries:=public.guest_board(p_token,p_data);
 select e.name, e.ends_at<=now(),e.ends_at+interval '30 days'  ,left(e.look->'pulse'->>'thanks',400) ,
   case when t.used_at is not null and not t.outside and e.ends_at>now() then
     jsonb_build_object('venue',e.venue,'program',e.program,'pin',e.map_pin,'start',e.starts_at,'end',e.ends_at,
                        'zones',left(e.look->'pulse'->>'zones',1600)) end
   ,left(e.look->>'accent',6) into title,ended,deadline,thanks,guide,accent from public.tickets t join public.events e on e.id=t.event_id
 where t.token_hash=sha256(convert_to(p_token,'UTF8')) and t.revoked_at is null and not e.archived and e.published;
 if ended is null then raise exception 'forbidden';end if;
 revision:=encode(sha256(convert_to(entries::text,'UTF8')),'hex');
 return jsonb_build_object('guide',guide,'accent',accent,'ended',ended,'thanks',thanks,'title',title,'deadline',deadline,'revision',revision,'entries',case when revision is distinct from p_revision then entries end);
end $$;
