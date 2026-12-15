-- Les illustrations sont incluses dans les clients. Seuls l'identifiant et les réglages sont synchronisés.
alter table public.events
  add column art integer not null default -1 check(art between -1 and 35),
  add column hue integer not null default 0 check(hue between -180 and 180),
  add column motion integer not null default 0 check(motion between 0 and 3);
alter table public.guests
  add column badge text not null default '' check(length(badge)<=24),
  add column tint integer not null default 0 check(tint between 0 and 7),
  add column shimmer boolean not null default true;

create or replace function eventy_api.save_event(p_event jsonb) returns uuid
language plpgsql security definer set search_path='' as $$
declare ev uuid; owner uuid := eventy_private.organizer_id();
begin
  ev := eventy_api.save_core(p_event);
  update public.events e set
    intro=coalesce(trim(p_event->>'intro'),intro),
    practical=coalesce(trim(p_event->>'practical'),practical),
    cover=coalesce(p_event->>'cover',cover),
    art=coalesce((p_event->>'art')::int,art),
    hue=coalesce((p_event->>'hue')::int,hue),
    motion=coalesce((p_event->>'motion')::int,motion),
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

-- Les valeurs du badge sont privées et ne peuvent pas modifier la décision.
create function eventy_api.save_profile(p_event uuid,p_guest uuid,p_first text,p_last text,p_phone text,
  p_badge text,p_tint integer,p_shimmer boolean) returns uuid
language plpgsql security definer set search_path='' as $$
declare target uuid;
begin
  perform eventy_private.organizer_id();
  target := eventy_api.save_guest(p_event,p_guest,p_first,p_last,p_phone);
  update public.guests set badge=trim(p_badge),tint=p_tint,shimmer=p_shimmer
    where event_id=p_event and id=target;
  return target;
end $$;
create function public.save_profile(p_event uuid,p_guest uuid,p_first text,p_last text,p_phone text,
  p_badge text,p_tint integer,p_shimmer boolean) returns uuid
language sql security invoker set search_path='' as $$
  select eventy_api.save_profile(p_event,p_guest,p_first,p_last,p_phone,p_badge,p_tint,p_shimmer)
$$;
revoke all on function public.save_profile(uuid,uuid,text,text,text,text,integer,boolean),
  eventy_api.save_profile(uuid,uuid,text,text,text,text,integer,boolean) from public,anon,invitation_portal;
grant execute on function public.save_profile(uuid,uuid,text,text,text,text,integer,boolean),
  eventy_api.save_profile(uuid,uuid,text,text,text,text,integer,boolean) to authenticated;

create function public.site_art(p_slug uuid) returns table(art integer,hue integer,motion integer)
language sql stable security definer set search_path='' as $$
  select e.art,e.hue,e.motion from public.events e
  where e.slug=p_slug and e.published and not e.archived and now()<e.ends_at;
$$;
revoke all on function public.site_art(uuid) from public,anon,authenticated;
grant execute on function public.site_art(uuid) to invitation_portal;

-- Seul un nouvel état justifie le téléchargement des photos et fiches.
-- Toutes les écritures passent par les RPC et alimentent activity, sauf remove_event.
create function eventy_api.eventy_changes(p_version text) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare owner uuid:=eventy_private.organizer_id(); current_version text;
begin
  select md5(owner::text||coalesce(string_agg(e.id::text||':'||a.n::text||':'||coalesce(a.latest::text,''),',' order by e.id),''))
    into current_version
    from public.events e cross join lateral (
      select count(*) n,max(created_at) latest from public.activity where event_id=e.id
    ) a where e.owner_id=owner;
  if current_version=p_version then return jsonb_build_object('version',current_version); end if;
  return jsonb_build_object('version',current_version,'snapshot',eventy_api.eventy_snapshot());
end $$;
create function public.eventy_changes(p_version text) returns jsonb
language sql stable security invoker set search_path='' as $$select eventy_api.eventy_changes(p_version)$$;
revoke all on function eventy_api.eventy_changes(text),public.eventy_changes(text) from public,anon,invitation_portal;
grant execute on function eventy_api.eventy_changes(text),public.eventy_changes(text) to authenticated;
