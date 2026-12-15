-- Réponses conditionnelles. Un retrait de droit est pris en compte avant la comparaison.
create function public.portal_feed(p_token text,p_data jsonb,p_revision text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare entries jsonb; revision text; ended boolean; title text; deadline timestamptz;
begin
 entries:=public.guest_board(p_token,p_data);
 select e.name, e.ends_at<=now(),e.ends_at+interval '30 days' into title,ended,deadline from public.tickets t join public.events e on e.id=t.event_id
 where t.token_hash=sha256(convert_to(p_token,'UTF8')) and t.revoked_at is null and not e.archived and e.published;
 if ended is null then raise exception 'forbidden';end if;
 revision:=encode(sha256(convert_to(entries::text,'UTF8')),'hex');
 return jsonb_build_object('ended',ended,'title',title,'deadline',deadline,'revision',revision,'entries',case when revision is distinct from p_revision then entries end);
end $$;
revoke all on function public.portal_feed(text,jsonb,text) from public,anon,authenticated;
grant execute on function public.portal_feed(text,jsonb,text) to invitation_portal;

create function public.plan_feed(p_event uuid,p_data jsonb,p_revision text)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare value jsonb; revision text;
begin
 value:=eventy_api.board(p_event,p_data);
 revision:=encode(sha256(convert_to((value->'posts')::text,'UTF8')),'hex');
 return (value-'posts') || jsonb_build_object('revision',revision,'posts',case when revision is distinct from p_revision then value->'posts' end);
end $$;
revoke all on function public.plan_feed(uuid,jsonb,text) from public,anon,invitation_portal;
grant execute on function public.plan_feed(uuid,jsonb,text) to authenticated;

