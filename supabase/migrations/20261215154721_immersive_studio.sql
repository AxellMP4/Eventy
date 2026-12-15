-- Les styles déjà enregistrés conservent leurs indices.
alter table public.events drop constraint events_ticket_style_check,
  add constraint events_ticket_style_check check(ticket_style between 0 and 29),
  add column program text not null default '' check(length(program)<=1600),
  add column map_pin text not null default '' check(length(map_pin)<=64),
  add column invitation_fx boolean not null default true;

create or replace function eventy_api.save_event(p_event jsonb) returns uuid
language plpgsql security definer set search_path='' as $$
declare ev uuid; owner uuid := eventy_private.organizer_id();
begin
  ev := eventy_api.save_core(p_event);
  update public.events e set
    program=coalesce(trim(p_event->>'program'),e.program),
    map_pin=coalesce(trim(p_event->>'map_pin'),e.map_pin),
    invitation_fx=coalesce((p_event->>'invitation_fx')::boolean,e.invitation_fx),
    ticket_style=coalesce((p_event->>'ticket_style')::integer,e.ticket_style),
    ticket_art=coalesce((p_event->>'ticket_art')::integer,e.ticket_art),
    ticket_radius=coalesce((p_event->>'ticket_radius')::integer,e.ticket_radius),
    ticket_tint=coalesce((p_event->>'ticket_tint')::integer,e.ticket_tint),
    ticket_tilt=coalesce((p_event->>'ticket_tilt')::integer,e.ticket_tilt),
    ticket_foil=coalesce((p_event->>'ticket_foil')::boolean,e.ticket_foil),
    ticket_label=coalesce(trim(p_event->>'ticket_label'),e.ticket_label),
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

-- Le rendu ne reçoit que l’illustration choisie et les propriétés du billet actif.
create or replace function public.personal_ticket(p_token text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select case
    when t.revoked_at is not null or g.status<>'accepted' then jsonb_build_object('status','revoked')
    when t.used_at is not null then jsonb_build_object('status','used','stamp',t.used_at,
      'event',e.name,'style',e.ticket_style,'tint',e.ticket_tint,'hue',case when e.ticket_art=-2 then e.hue else 0 end,
      'art',case when e.ticket_art=-2 then e.art else e.ticket_art end)
    when not e.published or e.archived or e.ends_at<=now() then jsonb_build_object('status','closed')
    else jsonb_build_object('status','active','event',e.name,'venue',e.venue,'start',e.starts_at,
      'end',e.ends_at,'program',e.program,'map_pin',e.map_pin,'practical',e.practical,
      'art',case when e.ticket_art=-2 then e.art else e.ticket_art end,
      'cover',case when e.ticket_art=-2 then e.cover else '' end,
      'hue',case when e.ticket_art=-2 then e.hue else 0 end,
      'style',e.ticket_style,'radius',e.ticket_radius,'tint',e.ticket_tint,
      'tilt',e.ticket_tilt,'foil',e.ticket_foil,'label',e.ticket_label,
      'seats',1+g.companions,'name',g.first_name || ' ' || g.last_name) end
  from public.tickets t join public.guests g on g.id=t.guest_id join public.events e on e.id=t.event_id
  where t.token_hash=sha256(convert_to(p_token,'UTF8'));
$$;

-- Même visibilité que site_art, aucun champ privé de l'organisateur.
create function public.invitation_design(p_slug uuid)
returns table(program text,map_pin text,invitation_fx boolean,ticket_style integer,ticket_tint integer,ticket_radius integer)
language sql stable security definer set search_path='' as $$
 select e.program,e.map_pin,e.invitation_fx,e.ticket_style,e.ticket_tint,e.ticket_radius
 from public.events e where e.slug=p_slug and e.published and not e.archived and now()<e.ends_at;
$$;
revoke all on function public.invitation_design(uuid) from public,anon,authenticated;
grant execute on function public.invitation_design(uuid) to invitation_portal;
