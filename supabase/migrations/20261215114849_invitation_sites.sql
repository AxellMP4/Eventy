-- Un lien stable par événement. Les anciennes apps peuvent toujours modifier
-- les champs qu'elles connaissent sans effacer la présentation du site.
alter table public.events
  add column intro text not null default '' check (length(intro)<=1200),
  add column practical text not null default '' check (length(practical)<=800),
  add column cover text not null default '' check (cover='' or
    (length(cover)<=160000 and left(cover,4)='/9j/' and cover !~ '[^a-zA-Z0-9+/=]')),
  add column question text not null default '' check (length(question)<=140),
  add column ask_email boolean not null default false,
  add column rsvp boolean not null default false,
  add column max_extra integer not null default 0 check (max_extra between 0 and 10);

alter table public.guests
  add column email text check (length(email)<=254),
  add column prompt text check (length(prompt)<=140),
  add column answer text check (length(answer)<=300),
  add column companions integer not null default 0 check (companions between 0 and 10),
  add column absent boolean not null default false,
  add constraint absent_without_ticket check (not absent or (status='declined' and companions=0));

alter function eventy_api.save_event(jsonb) rename to save_core;
revoke all on function eventy_api.save_core(jsonb) from public,anon,authenticated,invitation_portal;
create function eventy_api.save_event(p_event jsonb) returns uuid
language plpgsql security definer set search_path='' as $$
declare ev uuid; owner uuid := eventy_private.organizer_id();
begin
  ev := eventy_api.save_core(p_event);
  update public.events e set
    intro=coalesce(trim(p_event->>'intro'),intro),
    practical=coalesce(trim(p_event->>'practical'),practical),
    cover=coalesce(p_event->>'cover',cover),
    question=coalesce(trim(p_event->>'question'),question),
    ask_email=coalesce((p_event->>'ask_email')::boolean,ask_email),
    rsvp=coalesce((p_event->>'rsvp')::boolean,rsvp),
    max_extra=coalesce((p_event->>'max_extra')::int,max_extra)
    where e.id=ev and e.owner_id=owner;
  if (select capacity from public.events where id=ev) <
     (select sum(1+companions) from public.guests where event_id=ev and status='accepted')
    then raise exception 'full'; end if;
  return ev;
end $$;
revoke all on function eventy_api.save_event(jsonb) from public,anon,invitation_portal;
grant execute on function eventy_api.save_event(jsonb) to authenticated;
create or replace function public.save_event(p_event jsonb) returns uuid
language sql security invoker set search_path='' as $$ select eventy_api.save_event(p_event) $$;

create function public.invitation_site(p_slug uuid)
returns table(name text,venue text,starts_at timestamptz,ends_at timestamptz,closes_at timestamptz,
  is_open boolean,intro text,practical text,cover text,question text,ask_email boolean,rsvp boolean,max_extra integer)
language sql stable security definer set search_path='' as $$
  select e.name,e.venue,e.starts_at,e.ends_at,coalesce(e.deadline,e.starts_at),
    e.registration_open and now()<coalesce(e.deadline,e.starts_at),
    e.intro,e.practical,e.cover,e.question,e.ask_email,e.rsvp,e.max_extra
  from public.events e where e.slug=p_slug and e.published and not e.archived and now()<e.ends_at;
$$;
revoke all on function public.invitation_site(uuid) from public,anon,authenticated;
grant execute on function public.invitation_site(uuid) to invitation_portal;

-- Réutiliser les mêmes compteurs, y compris pour les anciens formulaires.
create function public.respond_to_site(p_slug uuid, p_first text, p_last text, p_phone text,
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
    insert into public.activity(event_id,target_id,action)
      values(ev,participant,case when away then 'absent' else 'pending' end);
  end if;
end $$;
revoke all on function public.respond_to_site(uuid,text,text,text,text,jsonb) from public,anon,authenticated;
grant execute on function public.respond_to_site(uuid,text,text,text,text,jsonb) to invitation_portal;
create or replace function public.request_seat(p_slug uuid,p_first text,p_last text,p_phone text,p_source text default null)
returns void language sql security invoker set search_path='' as $$
  select public.respond_to_site(p_slug,p_first,p_last,p_phone,p_source,'{}')
$$;

-- Une décision vaut pour tout le groupe. La ligne de l'événement sérialise les acceptations.
alter function eventy_api.decide(uuid,text) rename to decide_core;
revoke all on function eventy_api.decide_core(uuid,text) from public,anon,authenticated,invitation_portal;
create function eventy_api.decide(p_guest uuid,p_decision text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare owner uuid := eventy_private.organizer_id(); ev public.events; g public.guests;
begin
  select e.* into ev from public.events e join public.guests x on e.id=x.event_id
    where x.id=p_guest and e.owner_id=owner for update of e;
  if not found then raise exception 'forbidden'; end if;
  select * into strict g from public.guests where id=p_guest for update;
  if p_decision='reissue' then
    if g.status<>'revoked' or ev.archived or ev.ends_at<=now() or
       exists(select from public.tickets where guest_id=p_guest and used_at is not null)
      then raise exception 'invalid_transition'; end if;
    update public.guests set status='pending' where id=p_guest;
    p_decision := 'accepted';
  end if;
  if p_decision='accepted' and (select status from public.guests where id=p_guest)='pending'
     and ev.capacity < 1+g.companions+coalesce(
       (select sum(1+companions) from public.guests where event_id=ev.id and status='accepted'),0)
    then raise exception 'full'; end if;
  return eventy_api.decide_core(p_guest,p_decision);
end $$;
revoke all on function eventy_api.decide(uuid,text) from public,anon,invitation_portal;
grant execute on function eventy_api.decide(uuid,text) to authenticated;
create or replace function public.decide(p_guest uuid,p_decision text) returns jsonb
language sql security invoker set search_path='' as $$ select eventy_api.decide(p_guest,p_decision) $$;

create or replace function eventy_api.eventy_snapshot() returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare owner uuid := eventy_private.organizer_id();
begin
  return jsonb_build_object(
    'events',coalesce((select jsonb_agg(to_jsonb(e)-'owner_id' order by e.starts_at)
      from public.events e where e.owner_id=owner),'[]'),
    'guests',coalesce((select jsonb_agg(to_jsonb(g) || jsonb_build_object(
        'ticket_id',t.id,'used_at',coalesce(t.used_at,h.entered),'previous_tickets',h.previous)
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

-- Transmettre à Realtime uniquement le journal, jamais les coordonnées ou les billets.
do $$ begin
  if exists(select from pg_publication where pubname='supabase_realtime') and not exists(
    select from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='activity')
  then alter publication supabase_realtime add table public.activity; end if;
end $$;
create or replace function public.personal_ticket(p_token text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select case
    when t.revoked_at is not null or g.status<>'accepted' then jsonb_build_object('status','revoked')
    when t.used_at is not null then jsonb_build_object('status','used')
    when not e.published or e.archived or e.ends_at<=now() then jsonb_build_object('status','closed')
    else jsonb_build_object('status','active','event',e.name,'venue',e.venue,'start',e.starts_at,
      'seats',1+g.companions,'name',g.first_name || ' ' || g.last_name) end
  from public.tickets t join public.guests g on g.id=t.guest_id join public.events e on e.id=t.event_id
  where t.token_hash=sha256(convert_to(p_token,'UTF8'));
$$;

create or replace function eventy_api.check_entry(p_event uuid,p_token text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare owner uuid := eventy_private.organizer_id(); result text; label text; stamp timestamptz; seats int;
begin
  perform from public.events where id=p_event and owner_id=owner and not archived and published
    and ends_at>clock_timestamp() for share;
  if not found then raise exception 'event_closed'; end if;
  result := public.scan_ticket(p_event,p_token);
  if result in ('valid','already_used') then
    select g.first_name || ' ' || g.last_name,t.used_at,1+g.companions into label,stamp,seats
      from public.tickets t join public.guests g on g.id=t.guest_id
      where t.event_id=p_event and t.token_hash=sha256(convert_to(p_token,'UTF8'));
  end if;
  return jsonb_build_object('result',result,'seats',seats,'name',label,'used_at',stamp);
end $$;

