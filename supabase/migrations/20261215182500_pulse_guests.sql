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
 where p.event_id=ev and (manager or (p.visible and p.kind in ('photo','note','ride','song','poll','gift','news','friend','award')) or (p.guest_id=who))
$$;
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
   elsif k in ('task','cost','income','budget','table','news','poll','gift','song','award') then
     insert into eventy_private.posts(event_id,kind,body,amount,visible)
     values(p_event,k,trim(p_data->>'body'),coalesce((p_data->>'amount')::int,0),k in ('news','poll','gift','song','award'));
   else raise exception 'forbidden';end if;
 elsif op='delete' then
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
   if k is null or k not in ('photo','note','song','ride','meal','friend','rating') or p_data->>'consent' is distinct from 'true'
      or (ending<=now() and k not in ('photo','note','rating')) then raise exception 'forbidden';end if;
   if k='rating' and (ending>now() or (p_data->>'body') !~ '^[1-5]$') then raise exception 'invalid';end if;
   if (select count(*) from eventy_private.posts where guest_id=who)>=24
     or (select count(*) from eventy_private.posts where event_id=ev and guest_id is not null)>=300 then raise exception 'full';end if;
   if k='photo' then
     if photo is null or length(photo)>95000 or photo not like '/9j/%' or photo !~ '^[A-Za-z0-9+/=]+$'
        or (select count(*) from eventy_private.posts where kind='photo' and event_id=ev)>=30 then raise exception 'photo_limit';end if;
   else photo:=null;end if;
   if k in ('meal','friend','rating') then delete from eventy_private.posts where guest_id=who and kind=k;end if;
   insert into eventy_private.posts(event_id,guest_id,kind,body,picture) values(ev,who,k,trim(p_data->>'body'),photo);
 elsif op='delete' then
   delete from eventy_private.posts where event_id=ev and guest_id=who and id=item and kind<>'seat';
 elsif op='vote' and ending>now() then
   if not exists(select from eventy_private.posts where event_id=ev and id=item and kind in ('song','poll','gift','award') and visible) then raise exception 'forbidden';end if;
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
-- Réponses conditionnelles. Un retrait de droit est pris en compte avant la comparaison.
create or replace function public.portal_feed(p_token text,p_data jsonb,p_revision text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare entries jsonb; revision text; ended boolean; title text; deadline timestamptz; thanks text;
begin
 entries:=public.guest_board(p_token,p_data);
 select e.name, e.ends_at<=now(),e.ends_at+interval '30 days'  ,left(e.look->'pulse'->>'thanks',400) into title,ended,deadline,thanks from public.tickets t join public.events e on e.id=t.event_id
 where t.token_hash=sha256(convert_to(p_token,'UTF8')) and t.revoked_at is null and not e.archived and e.published;
 if ended is null then raise exception 'forbidden';end if;
 revision:=encode(sha256(convert_to(entries::text,'UTF8')),'hex');
 return jsonb_build_object('ended',ended,'thanks',thanks,'title',title,'deadline',deadline,'revision',revision,'entries',case when revision is distinct from p_revision then entries end);
end $$;
-- Le reçu secret permet de corriger seulement une réponse encore en attente.
create function public.amend_response(p_receipt text,p_slug uuid,p_count integer,p_absent boolean)
returns boolean language plpgsql security definer set search_path='' as $$
declare ev public.events; guest uuid;
begin
 select * into ev from public.events where slug=p_slug and published and registration_open and not archived
  and now()<least(coalesce(deadline,starts_at),ends_at) for share;
 if not found or p_count is null or p_count not between 0 and ev.max_extra or p_absent is null
  or (p_absent and (not ev.rsvp or p_count>0)) then return false;end if;
 update public.guests g set companions=p_count,absent=p_absent,status=case when p_absent then 'declined' else 'pending' end
 from eventy_private.receipts r where g.id=r.guest_id and r.digest=sha256(convert_to(p_receipt,'UTF8'))
 and g.event_id=ev.id and (g.status='pending' or g.absent) and (g.companions,g.absent) is distinct from (p_count,p_absent)
 returning g.id into guest;
 if guest is null then return false;end if;
 insert into public.activity(event_id,target_id,action) values(ev.id,guest,case when p_absent then 'absent' else 'guest_updated' end);
 return true;
end $$;
revoke all on function public.amend_response(text,uuid,int,boolean) from public,anon,authenticated;
grant execute on function public.amend_response(text,uuid,int,boolean) to invitation_portal;
