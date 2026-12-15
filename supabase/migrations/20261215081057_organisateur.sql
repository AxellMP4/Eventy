-- Un seul organisateur, désigné par l'administrateur du projet.
create schema eventy_private;
revoke all on schema eventy_private from public, anon, authenticated, invitation_portal;
create table eventy_private.organizer (
  singleton boolean primary key default true check(singleton),
  user_id uuid not null references auth.users
);
revoke all on eventy_private.organizer from public, anon, authenticated, invitation_portal;

create function eventy_private.organizer_id() returns uuid
language plpgsql stable security definer set search_path = '' as $$
begin
  if not exists(select from eventy_private.organizer where user_id=auth.uid()) then
    raise exception 'forbidden';
  end if;
  return auth.uid();
end $$;

alter table public.events add column archived boolean not null default false;
alter table public.events add constraint archived_hidden check (not archived or (not published and not registration_open));

-- Une seule lecture cohérente. Aucun jeton ni empreinte dans le résultat.
create function public.eventy_snapshot() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare owner uuid := eventy_private.organizer_id();
begin
  return jsonb_build_object(
    'events', coalesce((select jsonb_agg(to_jsonb(e)-'owner_id' order by e.starts_at)
      from public.events e where e.owner_id=owner),'[]'),
    'guests', coalesce((select jsonb_agg(to_jsonb(g) || jsonb_build_object(
        'ticket_id',t.id,'used_at',t.used_at) order by g.submitted_at desc)
      from public.guests g join public.events e on e.id=g.event_id
      left join public.tickets t on t.guest_id=g.id and t.revoked_at is null
      where e.owner_id=owner),'[]'),
    'activity', coalesce((select jsonb_agg(a order by a.created_at desc) from (
      select l.* from public.activity l join public.events e on e.id=l.event_id
      where e.owner_id=owner order by l.created_at desc limit 250) a),'[]')
  );
end $$;

create function public.save_event(p_event jsonb) returns uuid
language plpgsql security definer set search_path = '' as $$
declare owner uuid := eventy_private.organizer_id(); ev public.events; action_name text;
begin
  ev := jsonb_populate_record(null::public.events,p_event);
  ev.name := nullif(btrim(ev.name),'');
  ev.venue := nullif(btrim(ev.venue),'');
  ev.archived := coalesce(ev.archived,false);
  ev.published := coalesce(ev.published,false) and not ev.archived;
  ev.registration_open := coalesce(ev.registration_open,false) and ev.published;
  if length(ev.venue)>200 or ev.deadline>ev.ends_at then raise exception 'bad_event'; end if;
  if ev.id is null then
    insert into public.events(owner_id,name,venue,starts_at,ends_at,capacity,published,registration_open,deadline)
    values(owner,ev.name,ev.venue,ev.starts_at,ev.ends_at,ev.capacity,ev.published,ev.registration_open,ev.deadline)
    returning id into ev.id;
    action_name := 'event_created';
  else
    perform from public.events where id=ev.id and owner_id=owner for update;
    if not found then raise exception 'forbidden'; end if;
    if ev.capacity < (select count(*) from public.guests where event_id=ev.id and status='accepted')
      then raise exception 'full'; end if;
    update public.events set name=ev.name,venue=ev.venue,starts_at=ev.starts_at,ends_at=ev.ends_at,
      capacity=ev.capacity,published=ev.published,registration_open=ev.registration_open,
      deadline=ev.deadline,archived=ev.archived where id=ev.id;
    action_name := case when ev.archived then 'event_archived' else 'event_updated' end;
  end if;
  insert into public.activity(event_id,target_id,action) values(ev.id,ev.id,action_name);
  return ev.id;
end $$;

create function public.remove_event(p_event uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare owner uuid := eventy_private.organizer_id();
begin
  delete from public.events where owner_id=owner and id=p_event;
  if not found then raise exception 'forbidden'; end if;
end $$;

create function public.save_guest(p_event uuid,p_guest uuid,p_first text,p_last text,p_phone text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare owner uuid := eventy_private.organizer_id(); guest uuid := p_guest;
begin
  perform from public.events where id=p_event and owner_id=owner and not archived for update;
  if not found then raise exception 'forbidden'; end if;
  if guest is null then
    insert into public.guests(event_id,first_name,last_name,phone)
      values(p_event,trim(p_first),trim(p_last),p_phone) returning id into guest;
  else
    update public.guests set first_name=trim(p_first),last_name=trim(p_last),phone=p_phone
      where id=guest and event_id=p_event;
    if not found then raise exception 'forbidden'; end if;
  end if;
  insert into public.activity(event_id,target_id,action)
    values(p_event,guest,case when p_guest is null then 'guest_added' else 'guest_updated' end);
  return guest;
end $$;

create function public.remove_guest(p_event uuid,p_guest uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare owner uuid := eventy_private.organizer_id();
begin
  perform from public.events where id=p_event and owner_id=owner for update;
  if not found then raise exception 'forbidden'; end if;
  delete from public.guests where id=p_guest and event_id=p_event;
  if not found then raise exception 'forbidden'; end if;
  insert into public.activity(event_id,target_id,action) values(p_event,p_guest,'guest_deleted');
end $$;

-- L'ancien point d'entrée reste interne pour imposer les contrôles ci-dessous.
revoke execute on function public.review_guest(uuid,text), public.scan_ticket(uuid,text) from authenticated;

create function public.decide(p_guest uuid,p_decision text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare owner uuid := eventy_private.organizer_id(); ev uuid; secret text; ticket uuid;
begin
  select e.id into ev from public.events e join public.guests g on e.id=g.event_id
    where e.owner_id=owner and g.id=p_guest and (not e.archived or p_decision='revoked') for update of e;
  if not found then raise exception 'forbidden'; end if;
  if p_decision='renew' then
    update public.tickets set revoked_at=clock_timestamp()
      where guest_id=p_guest and used_at is null and revoked_at is null
        and exists(select from public.guests where id=p_guest and status='accepted');
    if not found then raise exception 'invalid_transition'; end if;
    secret := gen_random_uuid()::text || gen_random_uuid()::text;
    insert into public.tickets(event_id,guest_id,token_hash)
      values(ev,p_guest,sha256(convert_to(secret,'UTF8')));
    insert into public.activity(event_id,target_id,action) values(ev,p_guest,'renewed');
  else
    secret := public.review_guest(p_guest,p_decision);
  end if;
  select id into ticket from public.tickets where guest_id=p_guest and revoked_at is null;
  return jsonb_build_object('ticket_id',ticket,'token',secret);
end $$;

create function public.check_entry(p_event uuid,p_token text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare owner uuid := eventy_private.organizer_id(); result text; label text; stamp timestamptz;
begin
  perform from public.events where id=p_event and owner_id=owner and not archived and published
    and ends_at>clock_timestamp() for share;
  if not found then raise exception 'event_closed'; end if;
  result := public.scan_ticket(p_event,p_token);
  if result in ('valid','already_used') then
    select g.first_name || ' ' || g.last_name,t.used_at into label,stamp
      from public.tickets t join public.guests g on g.id=t.guest_id
      where t.event_id=p_event and t.token_hash=sha256(convert_to(p_token,'UTF8'));
  end if;
  return jsonb_build_object('result',result,'name',label,'used_at',stamp);
end $$;

-- Le serveur web ne peut obtenir les informations que pour un jeton précis.
create function public.personal_ticket(p_token text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select case
    when t.revoked_at is not null or g.status<>'accepted' then jsonb_build_object('status','revoked')
    when t.used_at is not null then jsonb_build_object('status','used')
    when not e.published or e.archived or e.ends_at<=now() then jsonb_build_object('status','closed')
    else jsonb_build_object('status','active','event',e.name,'venue',e.venue,'start',e.starts_at,
      'name',g.first_name || ' ' || g.last_name) end
  from public.tickets t join public.guests g on g.id=t.guest_id join public.events e on e.id=t.event_id
  where t.token_hash=sha256(convert_to(p_token,'UTF8'));
$$;

revoke all on function public.eventy_snapshot(), public.save_event(jsonb), public.remove_event(uuid),
  public.save_guest(uuid,uuid,text,text,text),public.remove_guest(uuid,uuid),public.decide(uuid,text),
  public.check_entry(uuid,text),public.personal_ticket(text)
  from public,anon,authenticated,invitation_portal;
grant execute on function public.eventy_snapshot(), public.save_event(jsonb), public.remove_event(uuid),
  public.save_guest(uuid,uuid,text,text,text), public.remove_guest(uuid,uuid), public.decide(uuid,text),
  public.check_entry(uuid,text) to authenticated;
grant execute on function public.personal_ticket(text) to invitation_portal;
