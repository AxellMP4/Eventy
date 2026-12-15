-- Les contributions sont attachées à la fiche et disparaissent avec elle.
create table eventy_private.posts(
 id uuid primary key default gen_random_uuid(), event_id uuid not null references public.events on delete cascade,
 guest_id uuid, kind text not null, body text not null check(length(body) between 1 and 420),
 picture text, amount integer not null default 0 check(amount between 0 and 99999999),
 visible boolean not null default false, done boolean not null default false, created_at timestamptz not null default now(),
 foreign key(event_id,guest_id) references public.guests(event_id,id) on delete cascade
);
create index post_feed on eventy_private.posts(event_id,created_at);
create unique index table_per_person on eventy_private.posts(event_id,guest_id) where kind='seat';
create table eventy_private.votes(
 post uuid references eventy_private.posts on delete cascade, voter uuid references public.guests on delete cascade,
 choice boolean not null, primary key(post,voter)
);
create index votes_voter on eventy_private.votes(voter);
alter table eventy_private.posts enable row level security;
alter table eventy_private.votes enable row level security;
revoke all on eventy_private.posts,eventy_private.votes from public,anon,authenticated,invitation_portal;
create function eventy_private.feed(ev uuid, who uuid, manager boolean) returns jsonb
language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'kind',p.kind,'body',p.body,'picture',p.picture,
 'amount',p.amount,'visible',p.visible,'done',p.done,'mine',coalesce(p.guest_id=who,false),
 'person',case when manager and p.kind in ('meal','seat') then p.guest_id end,
 'author',case when manager and p.kind in ('meal','seat') then g.first_name||' '||g.last_name end,
 'yes',(select count(*) from eventy_private.votes where post=p.id and choice),
 'no',(select count(*) from eventy_private.votes where post=p.id and not choice),
 'vote',(select choice from eventy_private.votes where post=p.id and voter=who)) order by p.created_at desc),'[]')
 from eventy_private.posts p left join public.guests g on g.id=p.guest_id
 where p.event_id=ev and (manager or (p.visible and p.kind in ('photo','note','ride','song','poll','gift','news')) or (p.guest_id=who and p.kind<>'seat'))
$$;
revoke all on function eventy_private.feed(uuid,uuid,boolean) from public,anon,authenticated,invitation_portal;

create function eventy_api.board(p_event uuid,p_data jsonb) returns jsonb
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
   update public.tickets set outside=true where event_id=p_event and guest_id=target and used_at is not null and not outside and revoked_at is null returning 1 into n;
   if n is null then raise exception 'invalid_transition';end if;
   insert into public.activity(event_id,target_id,action) values(p_event,target,'scan_exit');
 end if;
 return jsonb_build_object(
 'posts',case when role_name='owner' then eventy_private.feed(p_event,null,true)
   else (select coalesce(jsonb_agg(x),'[]') from jsonb_array_elements(eventy_private.feed(p_event,null,true)) x where x->>'kind' not in ('meal','seat')) end,
 'inside',(select coalesce(sum(g.companions+1),0) from public.tickets t join public.guests g on g.id=t.guest_id
 where t.event_id=p_event and t.used_at is not null and t.revoked_at is null and not t.outside and g.status='accepted'),
 'doors',(select coalesce(jsonb_agg(d),'[]') from (select door,count(*) as total from eventy_private.gates m join public.tickets t on t.id=m.ticket where t.event_id=p_event and m.movement<>'exit' group by door) d),
 'outside',case when role_name='owner' then (select coalesce(jsonb_agg(guest_id),'[]') from public.tickets where event_id=p_event and outside and revoked_at is null) else '[]'::jsonb end);
end $$;
create function public.board(p_event uuid,p_data jsonb) returns jsonb language sql security invoker set search_path='' as $$select eventy_api.board(p_event,p_data)$$;
revoke all on function public.board(uuid,jsonb),eventy_api.board(uuid,jsonb) from public,anon,invitation_portal;
grant execute on function public.board(uuid,jsonb),eventy_api.board(uuid,jsonb) to authenticated;

create function public.guest_board(p_token text,p_data jsonb) returns jsonb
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
   if k is null or k not in ('photo','note','song','ride','meal') or p_data->>'consent' is distinct from 'true'
      or (ending<=now() and k not in ('photo','note')) then raise exception 'forbidden';end if;
   if (select count(*) from eventy_private.posts where guest_id=who)>=24
     or (select count(*) from eventy_private.posts where event_id=ev and guest_id is not null)>=300 then raise exception 'full';end if;
   if k='photo' then
     if photo is null or length(photo)>95000 or photo not like '/9j/%' or photo !~ '^[A-Za-z0-9+/=]+$'
        or (select count(*) from eventy_private.posts where kind='photo' and event_id=ev)>=30 then raise exception 'photo_limit';end if;
   else photo:=null;end if;
   if k='meal' then delete from eventy_private.posts where guest_id=who and kind=k;end if;
   insert into eventy_private.posts(event_id,guest_id,kind,body,picture) values(ev,who,k,trim(p_data->>'body'),photo);
 elsif op='delete' then
   delete from eventy_private.posts where event_id=ev and guest_id=who and id=item and kind<>'seat';
 elsif op='vote' and ending>now() then
   if not exists(select from eventy_private.posts where event_id=ev and id=item and kind in ('song','poll','gift') and visible) then raise exception 'forbidden';end if;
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
revoke all on function public.guest_board(text,jsonb) from public,anon,authenticated;
grant execute on function public.guest_board(text,jsonb) to invitation_portal;


create table eventy_private.receipts(guest_id uuid primary key references public.guests on delete cascade,digest bytea unique not null);
alter table eventy_private.receipts enable row level security;
revoke all on eventy_private.receipts from public,anon,authenticated,invitation_portal;
create function public.response_state(p_receipt text) returns text language sql stable security definer set search_path='' as $$
 select coalesce((select case when g.absent then 'absent' else g.status end from eventy_private.receipts r join public.guests g on g.id=r.guest_id
 join public.events e on e.id=g.event_id where r.digest=sha256(convert_to(p_receipt,'UTF8')) and e.published and not e.archived and e.ends_at>now()),'pending')
$$;
revoke all on function public.response_state(text) from public,anon,authenticated;
grant execute on function public.response_state(text) to invitation_portal;
create or replace function public.respond_to_site(p_slug uuid, p_first text, p_last text, p_phone text,
                                    p_source text,p_fields jsonb)
returns void language plpgsql security definer set search_path = '' as $$
declare
  ev uuid;
  cfg public.events;
  participant uuid;
  mail text := nullif(lower(trim(p_fields->>'email')),'');
  reply text := nullif(trim(p_fields->>'answer'),'');
  extra int := coalesce((p_fields->>'companions')::int,0);
  away boolean := coalesce((p_fields->>'absent')::boolean,false);
  stamp timestamptz := clock_timestamp();
  key_name text;
  attempts_count integer;
begin
  if p_source is not null and p_source !~ '^[a-f0-9]{64}$' then
    raise exception 'invalid_source';
  end if;
  select id into ev from public.events where slug=p_slug and published and registration_open
    and stamp < least(coalesce(deadline,starts_at),ends_at) for share;
  if not found then raise exception 'registration_closed'; end if;

  -- Compteurs communs aux instances du portail. Toujours verrouiller le total en premier.
  delete from eventy_private.request_windows where opened_at < stamp - interval '10 minutes';
  foreach key_name in array array['event',p_source] loop
    continue when key_name is null;
    insert into eventy_private.request_windows as w(event_id,bucket,opened_at,attempts)
      values(ev,key_name,stamp,1)
    on conflict(event_id,bucket) do update set
      attempts = case when w.opened_at <= stamp - interval '1 minute' then 1 else w.attempts+1 end,
      opened_at = case when w.opened_at <= stamp - interval '1 minute' then stamp else w.opened_at end
    returning attempts into attempts_count;
    if attempts_count > (case when key_name='event' then 120 else 15 end) then
      raise exception 'rate_limited';
    end if;
  end loop;
  select * into strict cfg from public.events where id=ev;
  if (mail is not null and (not cfg.ask_email or length(mail)>254
       or mail !~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$'))
    or (reply is not null and (cfg.question='' or length(reply)>300 or
        (p_fields->>'prompt') is distinct from cfg.question))
    or extra not between 0 and cfg.max_extra
    or (away and (not cfg.rsvp or extra>0))
    or (cfg.rsvp and not coalesce(p_fields ? 'absent',false))
    then raise exception 'invalid_fields'; end if;
  insert into public.guests(event_id,first_name,last_name,phone,email,prompt,answer,companions,absent,status)
    values(ev,trim(p_first),trim(p_last),p_phone,mail,case when reply is not null then cfg.question end,
      reply,extra,away,case when away then 'declined' else 'pending' end)
    on conflict(event_id,phone) do nothing returning id into participant;
  if found then
    if p_fields->>'receipt' ~ '^[0-9a-f]{64}$' then
      insert into eventy_private.receipts(guest_id,digest) values(participant,sha256(convert_to(p_fields->>'receipt','UTF8')));
    end if;
    insert into public.activity(event_id,target_id,action)
      values(ev,participant,case when away then 'absent' else 'pending' end);
  end if;
end $$;
