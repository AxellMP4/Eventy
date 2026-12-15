create or replace function public.portal_feed(p_token text,p_data jsonb,p_revision text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare entries jsonb; revision text; ended boolean; title text; deadline timestamptz; thanks text; guide jsonb;
begin
 entries:=public.guest_board(p_token,p_data);
 select e.name, e.ends_at<=now(),e.ends_at+interval '30 days'  ,left(e.look->'pulse'->>'thanks',400) ,
   case when t.used_at is not null and not t.outside and e.ends_at>now() then
     jsonb_build_object('venue',e.venue,'program',e.program,'pin',e.map_pin,'start',e.starts_at,'end',e.ends_at,
                        'zones',left(e.look->'pulse'->>'zones',1600)) end
   into title,ended,deadline,thanks,guide from public.tickets t join public.events e on e.id=t.event_id
 where t.token_hash=sha256(convert_to(p_token,'UTF8')) and t.revoked_at is null and not e.archived and e.published;
 if ended is null then raise exception 'forbidden';end if;
 revision:=encode(sha256(convert_to(entries::text,'UTF8')),'hex');
 return jsonb_build_object('guide',guide,'ended',ended,'thanks',thanks,'title',title,'deadline',deadline,'revision',revision,'entries',case when revision is distinct from p_revision then entries end);
end $$;
