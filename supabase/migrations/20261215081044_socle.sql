-- Prérequis Supabase : auth.users, auth.uid(), anon, authenticated.
-- Le serveur Next se connecte avec un rôle dédié, créé sans mot de passe.
create role invitation_portal nologin;
grant usage on schema public to invitation_portal;

create table public.events (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users,
  slug uuid unique not null default gen_random_uuid(),
  name text not null check (length(name) between 1 and 100),
  venue text not null,
  starts_at timestamptz not null,
  ends_at timestamptz not null check (ends_at > starts_at),
  capacity integer check (capacity > 0),
  published boolean not null default false,
  registration_open boolean not null default false,
  deadline timestamptz
);
create index events_owner on public.events(owner_id, starts_at);

create table public.guests (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events on delete cascade,
  first_name text not null check (length(first_name) between 1 and 64),
  last_name text not null check (length(last_name) between 1 and 64),
  phone text not null check (phone ~ '^[+][1-9][0-9]{7,14}$'),
  status text not null default 'pending' check (status in ('pending','accepted','declined','revoked')),
  submitted_at timestamptz not null default now(),
  reviewed_at timestamptz,
  unique(event_id,phone),
  unique(event_id,id)
);
create index guests_queue on public.guests(event_id,status,submitted_at);

create table public.tickets (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null,
  guest_id uuid not null,
  foreign key(event_id,guest_id) references public.guests(event_id,id) on delete cascade,
  token_hash bytea unique not null,
  issued_at timestamptz not null default now(),
  revoked_at timestamptz,
  used_at timestamptz
);
create unique index ticket_current on public.tickets(guest_id) where revoked_at is null;

create table public.activity (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events on delete cascade,
  target_id uuid,
  action text not null,
  created_at timestamptz not null default clock_timestamp()
);
create index activity_feed on public.activity(event_id,created_at desc);

alter table public.events enable row level security;
alter table public.guests enable row level security;
alter table public.tickets enable row level security;
alter table public.activity enable row level security;
revoke all on public.events,public.guests,public.tickets,public.activity from public,anon,authenticated,invitation_portal;
grant select on public.events,public.guests,public.activity to authenticated;
grant select (id,event_id,guest_id,issued_at,revoked_at,used_at) on public.tickets to authenticated;
create policy organizer on public.events for select to authenticated using (owner_id = (select auth.uid()));
create policy organizer on public.guests for select to authenticated using (event_id in (select id from public.events));
create policy organizer on public.tickets for select to authenticated using (event_id in (select id from public.events));
create policy organizer on public.activity for select to authenticated using (event_id in (select id from public.events));

create function public.invitation(p_slug uuid)
returns table(name text, venue text, starts_at timestamptz, is_open boolean)
language sql stable security definer set search_path = '' as $$
  select name,venue,starts_at,registration_open and now() < coalesce(deadline,starts_at)
    from public.events where published and slug=p_slug and now()<ends_at;
$$;

create function public.request_seat(p_slug uuid, p_first text, p_last text, p_phone text)
returns void language plpgsql security definer set search_path = '' as $$
declare ev uuid; participant uuid;
begin
  select id into ev from public.events where slug=p_slug and published and registration_open
    and clock_timestamp() < least(coalesce(deadline,starts_at),ends_at) for share;
  if not found then raise exception 'registration_closed'; end if;
  insert into public.guests(event_id,first_name,last_name,phone)
    values (ev,trim(p_first),trim(p_last),p_phone)
    on conflict (event_id,phone) do nothing returning id into participant;
  -- Même réponse en cas de doublon. Aucune information sur l'invité existant.
  if found then
    insert into public.activity(event_id,target_id,action) values(ev,participant,'pending');
  end if;
end $$;

create function public.review_guest(p_guest uuid, p_decision text)
returns text language plpgsql security definer set search_path = '' as $$
declare ev public.events; previous text; secret text;
begin
  -- Sérialise les décisions pour la dernière place, y compris entre deux appareils.
  select e.* into ev from public.events e join public.guests g on g.event_id=e.id
    where g.id=p_guest and e.owner_id=auth.uid() for update of e;
  if not found then raise exception 'forbidden'; end if;
  select status into strict previous from public.guests where id=p_guest for update;
  if previous='pending' and p_decision='accepted' then
    if ev.capacity is not null and
       (select count(*) from public.guests where event_id=ev.id and status='accepted') >= ev.capacity
       then raise exception 'full'; end if;
    secret := gen_random_uuid()::text || gen_random_uuid()::text;
    insert into public.tickets(event_id,guest_id,token_hash)
      values (ev.id,p_guest,sha256(convert_to(secret,'UTF8')));
  elsif previous='accepted' and p_decision='revoked' then
    update public.tickets set revoked_at=clock_timestamp() where guest_id=p_guest and revoked_at is null;
  elsif previous='pending' and p_decision='declined' then
    null;
  else
    raise exception 'invalid_transition';
  end if;
  update public.guests set status=p_decision,reviewed_at=clock_timestamp() where id=p_guest;
  insert into public.activity(event_id,target_id,action) values(ev.id,p_guest,p_decision);
  return secret;
end $$;

create function public.scan_ticket(p_event uuid, p_token text)
returns text language plpgsql security definer set search_path = '' as $$
declare t public.tickets; outcome text;
begin
  if not exists(select 1 from public.events where id=p_event and owner_id=auth.uid())
    then raise exception 'forbidden'; end if;
  select ticket.* into t from public.tickets ticket join public.events ev on ev.id=ticket.event_id
    where ev.owner_id=auth.uid() and ticket.token_hash=sha256(convert_to(p_token,'UTF8'))
    for update of ticket;
  if not found then outcome := 'invalid';
  elsif t.event_id<>p_event then outcome := 'wrong_event';
  elsif t.revoked_at is not null then outcome := 'revoked';
  elsif t.used_at is not null then outcome := 'already_used';
  elsif not exists(select 1 from public.guests where id=t.guest_id and status='accepted')
    then outcome := 'invalid';
  else
    update public.tickets set used_at=clock_timestamp() where id=t.id;
    outcome := 'valid';
  end if;
  insert into public.activity(event_id,target_id,action) values(p_event,t.id,'scan_' || outcome);
  return outcome;
end $$;

-- Supabase peut accorder des droits de fonction par défaut aux rôles API.
revoke all on function public.invitation(uuid),public.request_seat(uuid,text,text,text),
  public.review_guest(uuid,text),public.scan_ticket(uuid,text) from public,anon,authenticated,invitation_portal;
grant execute on function public.invitation(uuid),public.request_seat(uuid,text,text,text) to invitation_portal;
grant execute on function public.review_guest(uuid,text),public.scan_ticket(uuid,text) to authenticated;
