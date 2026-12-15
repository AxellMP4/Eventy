-- Élargissement sans réindexation des décors existants.
alter table public.events
  drop constraint events_art_check,
  drop constraint events_ticket_art_check,
  add constraint events_art_check check(art between -1 and 149),
  add constraint events_ticket_art_check check(ticket_art between -2 and 149);
-- Résumé sans images ni données individuelles pour les widgets d’accueil.
create function eventy_api.aura_home(p_event uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if eventy_private.duty(p_event) is distinct from 'owner' then raise exception 'forbidden';end if;
 return (select jsonb_build_object(
 'balance',coalesce(sum(case when kind in ('budget','income') then amount when kind='cost' then -amount else 0 end),0),
 'tables',count(*) filter(where kind='table'),'seats',count(*) filter(where kind='seat'),
 'photos',count(*) filter(where kind='photo' and visible),
 'todo',(select body from eventy_private.posts where event_id=p_event and kind='task' and not done order by created_at limit 1))
 from eventy_private.posts where event_id=p_event);
end $$;
create function public.aura_home(p_event uuid) returns jsonb language sql stable security invoker set search_path='' as $$select eventy_api.aura_home(p_event)$$;
revoke all on function public.aura_home(uuid),eventy_api.aura_home(uuid) from public,anon,invitation_portal;
grant execute on function public.aura_home(uuid),eventy_api.aura_home(uuid) to authenticated;
