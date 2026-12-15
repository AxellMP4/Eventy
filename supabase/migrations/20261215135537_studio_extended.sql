-- Les indices existants restent stables. Aucun effacement lors de la migration.
alter table public.events drop constraint events_art_check,
  add constraint events_art_check check (art between -1 and 71);

-- Uniquement à la demande du propriétaire, après échéance en heure de Paris.
create function eventy_api.clear_expired_guests(p_event uuid,p_count integer) returns integer
language plpgsql security definer set search_path='' as $$
declare owner uuid:=eventy_private.organizer_id(); n integer;
begin
  perform 1 from public.events e where e.id=p_event and e.owner_id=owner
    and ((e.ends_at at time zone 'Europe/Paris') + interval '30 days') at time zone 'Europe/Paris' <= now()
    for update;
  if not found then raise exception 'not_due'; end if;
  delete from public.guests where event_id=p_event;
  get diagnostics n = row_count;
  if n<>p_count or p_count is null then raise exception 'list_changed'; end if;
  delete from public.activity where event_id=p_event and target_id is not null;
  insert into public.activity(event_id,action) values(p_event,'guests_cleared');
  return n;
end $$;
create function public.clear_expired_guests(p_event uuid,p_count integer) returns integer
language sql security invoker set search_path='' as $$
  select eventy_api.clear_expired_guests(p_event,p_count)
$$;
revoke all on function public.clear_expired_guests(uuid,integer),eventy_api.clear_expired_guests(uuid,integer)
  from public,anon,invitation_portal;
grant execute on function public.clear_expired_guests(uuid,integer),eventy_api.clear_expired_guests(uuid,integer)
  to authenticated;
