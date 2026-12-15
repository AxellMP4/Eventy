-- Le rôle web ne peut appeler que la version limitée de request_seat.
alter function public.request_seat(uuid,text,text,text) set schema eventy_private;
revoke all on function eventy_private.request_seat(uuid,text,text,text)
  from public, anon, authenticated, invitation_portal;

create table eventy_private.request_windows (
  event_id uuid not null references public.events on delete cascade,
  bucket text not null,
  opened_at timestamptz not null,
  attempts integer not null,
  primary key(event_id, bucket)
);
alter table eventy_private.request_windows enable row level security;
revoke all on eventy_private.request_windows from public, anon, authenticated, invitation_portal;
create index request_windows_expiry on eventy_private.request_windows(opened_at);

create function public.request_seat(p_slug uuid, p_first text, p_last text, p_phone text,
                                    p_source text default null)
returns void language plpgsql security definer set search_path = '' as $$
declare
  ev uuid;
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
  perform eventy_private.request_seat(p_slug,p_first,p_last,p_phone);
end $$;

revoke all on function public.request_seat(uuid,text,text,text,text)
  from public, anon, authenticated, invitation_portal;
grant execute on function public.request_seat(uuid,text,text,text,text) to invitation_portal;
