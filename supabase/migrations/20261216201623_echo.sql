-- Le mot et les questions sont publics. La surprise est réservée au billet actif.
create or replace function public.invitation_look(p_slug uuid) returns jsonb
language sql stable security definer set search_path='' as $$
select (e.look-'signature'-'categories') #- '{echo,surprise}' #- '{echo,dedication}' from public.events e
 where e.slug=p_slug and e.published and not e.archived and e.ends_at>now()
$$;

create or replace function public.personal_ticket(p_token text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select case
    when t.revoked_at is not null or g.status<>'accepted' then jsonb_build_object('status','revoked')
    when t.used_at is not null and not t.outside and coalesce(t.admitted,1+g.companions)>=1+g.companions then jsonb_build_object('status','used','stamp',t.used_at,
      'edition',upper(left(t.id::text,8)),'dedication',left(e.look#>>'{echo,dedication}',500),
      'event',e.name,'style',e.ticket_style,'tint',e.ticket_tint,'hue',case when e.ticket_art=-2 then e.hue else 0 end,
      'art',case when e.ticket_art=-2 then e.art else e.ticket_art end)
    when not e.published or e.archived or e.ends_at<=now() then jsonb_build_object('status','closed')
    else jsonb_build_object('status','active','event',e.name,'venue',e.venue,'start',e.starts_at,
      'look',(e.look-'music'-'location') #- '{echo,dedication}','category',case when e.look->>'categories'='true' and g.badge in ('VIP','Équipe','Staff','Artiste','Presse','Famille','Amis') then g.badge end,
      'categoryTint',case when e.look->>'categories'='true' then g.tint end,'end',e.ends_at,'program',e.program,'map_pin',e.map_pin,'practical',e.practical,
      'art',case when e.ticket_art=-2 then e.art else e.ticket_art end,
      'cover',case when e.ticket_art=-2 then e.cover else '' end,
      'hue',case when e.ticket_art=-2 then e.hue else 0 end,
      'style',e.ticket_style,'radius',e.ticket_radius,'tint',e.ticket_tint,
      'tilt',e.ticket_tilt,'foil',e.ticket_foil,'label',e.ticket_label,
      'single',g.companions=0 and t.used_at is null and t.peak is null,'seats',1+g.companions-coalesce(t.admitted,0),'name',g.first_name || ' ' || g.last_name) end
  from public.tickets t join public.guests g on g.id=t.guest_id join public.events e on e.id=t.event_id
  where t.token_hash=sha256(convert_to(p_token,'UTF8'));
$$;

-- Un code de réception est un préfixe du hachage du suivi, jamais le reçu lui-même.
create table eventy_private.echo_transfer (
  ticket uuid primary key references public.tickets(id) on delete cascade,
  recipient uuid not null references public.guests(id) on delete cascade,
  request_id uuid not null unique default gen_random_uuid(),
  expires timestamptz not null default now()+interval '24 hours'
);
alter table eventy_private.echo_transfer enable row level security;
revoke all on eventy_private.echo_transfer from public,anon,authenticated,invitation_portal;
create index echo_recipient on eventy_private.echo_transfer(recipient);

create function public.echo_request(p_token text,p_code text) returns void
language plpgsql security definer set search_path='' as $$
declare src public.tickets; dest uuid;
begin
  if p_code is null or p_code !~ '^([0-9a-f]{16}|cancel)$' then raise exception 'invalid';end if;
  select t.* into strict src from public.tickets t join public.events e on e.id=t.event_id
    join public.guests g on g.id=t.guest_id
    where t.token_hash=sha256(convert_to(p_token,'UTF8')) and t.used_at is null and t.revoked_at is null
    and g.status='accepted' and not g.absent and g.companions=0 and t.peak is null and e.published
    and not e.archived and e.ends_at>now() for update of t;
  if p_code='cancel' then delete from eventy_private.echo_transfer where ticket=src.id;return;end if;
  select g.id into strict dest from public.guests g join eventy_private.receipts r on r.guest_id=g.id
    where g.event_id=src.event_id and g.status='pending' and not g.absent and g.companions=0
      and left(encode(r.digest,'hex'),16)=p_code;
  insert into eventy_private.echo_transfer(ticket,recipient) values(src.id,dest)
  on conflict(ticket) do update set recipient=excluded.recipient,request_id=excluded.request_id,expires=excluded.expires;
end $$;
revoke all on function public.echo_request(text,text) from public,anon,authenticated;
grant execute on function public.echo_request(text,text) to invitation_portal;

-- Une proposition tourne toutes les quinze minutes. Elle n'émet jamais de QR.
create function eventy_private.echo_offer(ev uuid) returns jsonb
language sql stable set search_path='' as $$
 with availability as (
  select e.id,e.capacity-coalesce(sum(1+g.companions) filter(where g.status='accepted'),0) as free,
     greatest(min(g.submitted_at) filter(where g.status='pending'),max(g.reviewed_at)) as origin
  from public.events e left join public.guests g on g.event_id=e.id
  where e.id=ev and e.look#>>'{echo,queue}'='true' and e.published and not e.archived and e.ends_at>now()
  group by e.id
 ), waiting as (
  select g.id,row_number() over(order by g.submitted_at,g.id)-1 as pos,count(*) over() as n,
    floor(extract(epoch from (now()-a.origin))/900)::bigint as slot,a.origin
  from availability a join public.guests g on g.event_id=a.id
  where g.status='pending' and not g.absent and (a.free is null or g.companions+1<=a.free)
 )
 select jsonb_build_object('guest',id,'until',extract(epoch from origin+(slot+1)*interval '15 minutes'))
 from waiting where pos=slot%n
$$;
revoke all on function eventy_private.echo_offer(uuid) from public,anon,authenticated,invitation_portal;

create function public.echo_priority(p_receipt text) returns numeric
language sql stable security definer set search_path='' as $$
 with candidate as materialized (
    select g.id,eventy_private.echo_offer(g.event_id) as offer
    from eventy_private.receipts r join public.guests g on g.id=r.guest_id
    where r.digest=sha256(convert_to(p_receipt,'UTF8')) and g.status='pending'
 )
 select (offer->>'until')::numeric from candidate where offer->>'guest'=id::text
$$;
revoke all on function public.echo_priority(text) from public,anon,authenticated;
grant execute on function public.echo_priority(text) to invitation_portal;

create function eventy_api.echo_manage(p_event uuid,p_action text,p_id uuid) returns jsonb
language plpgsql security definer set search_path='' as $$
declare src public.tickets; dest uuid; result jsonb;
begin
 if eventy_private.duty(p_event) is distinct from 'owner' then raise exception 'forbidden';end if;
 if p_action='read' then
   return jsonb_build_object('offer',eventy_private.echo_offer(p_event),'requests',coalesce((
     select jsonb_agg(jsonb_build_object('id',r.request_id,'sender',t.guest_id,'recipient',r.recipient,
       'expires',extract(epoch from r.expires)))
     from eventy_private.echo_transfer r join public.tickets t on r.ticket=t.id
     join public.guests g on g.id=r.recipient where t.event_id=p_event and t.used_at is null
       and t.revoked_at is null and r.expires>now() and g.status='pending' and not g.absent
   ),'[]'::jsonb));
 end if;
 if p_action is null or p_action not in ('accept','reject') then raise exception 'invalid';end if;
 perform 1 from public.events where id=p_event and published and not archived and ends_at>now() for update;
 if not found then raise exception 'closed';end if;
 select t.* into strict src from eventy_private.echo_transfer r join public.tickets t on t.id=r.ticket
   where t.event_id=p_event and r.request_id=p_id and r.expires>now() and t.used_at is null
     and t.revoked_at is null and t.peak is null for update of t,r;
 delete from eventy_private.echo_transfer where ticket=src.id and request_id=p_id returning recipient into strict dest;
 if p_action='reject' then return '{}'::jsonb;end if;
 perform 1 from public.guests where id=dest and event_id=p_event and status='pending' and not absent and companions=0 for update;
 if not found then raise exception 'invalid';end if;
 perform 1 from public.guests where id=src.guest_id and event_id=p_event and status='accepted' and not absent and companions=0 for update;
 if not found then raise exception 'invalid';end if;
 perform eventy_api.decide(src.guest_id,'revoked');
 result:=eventy_api.decide(dest,'accepted');
 return result;
end $$;
create function public.echo_manage(p_event uuid,p_action text,p_id uuid) returns jsonb
language sql security invoker set search_path='' as $$select eventy_api.echo_manage($1,$2,$3)$$;
revoke all on function public.echo_manage(uuid,text,uuid),eventy_api.echo_manage(uuid,text,uuid) from public,anon,invitation_portal;
grant execute on function public.echo_manage(uuid,text,uuid),eventy_api.echo_manage(uuid,text,uuid) to authenticated;
