create or replace function public.personal_ticket(p_token text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select case
    when t.revoked_at is not null or g.status<>'accepted' then jsonb_build_object('status','revoked')
    when t.used_at is not null then jsonb_build_object('status','used')
    when not e.published or e.archived or e.ends_at<=now() then jsonb_build_object('status','closed')
    else jsonb_build_object('status','active','event',e.name,'venue',e.venue,'start',e.starts_at,
      'end',e.ends_at,'practical',e.practical,
      'seats',1+g.companions,'name',g.first_name || ' ' || g.last_name) end
  from public.tickets t join public.guests g on g.id=t.guest_id join public.events e on e.id=t.event_id
  where t.token_hash=sha256(convert_to(p_token,'UTF8'));
$$;
