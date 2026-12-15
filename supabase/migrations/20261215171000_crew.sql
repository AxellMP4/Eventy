-- Les droits historiques de l'organisateur ne sont pas délégués.
create table eventy_private.team(
 event_id uuid references public.events on delete cascade,
 person uuid references auth.users on delete cascade,
 duty text not null check(duty in ('editor','scanner')),
 primary key(event_id,person)
);
create index team_accounts on eventy_private.team(person);
alter table eventy_private.team enable row level security;
revoke all on eventy_private.team from public,anon,authenticated,invitation_portal;
alter table public.tickets add column outside boolean not null default false;
create table eventy_private.gates(
 id uuid primary key default gen_random_uuid(), ticket uuid references public.tickets on delete cascade,
 person uuid references auth.users on delete set null, door text not null,
 movement text not null, at_time timestamptz not null default clock_timestamp()
);
create index gate_ticket on eventy_private.gates(ticket);
alter table eventy_private.gates enable row level security;
revoke all on eventy_private.gates from public,anon,authenticated,invitation_portal;
create function eventy_private.duty(ev uuid) returns text language sql stable security definer set search_path='' as $$
 select case when exists(select from public.events where id=ev and owner_id=auth.uid()) then 'owner'
 else (select duty from eventy_private.team t where t.event_id=ev and t.person=auth.uid()) end
$$;
revoke all on function eventy_private.duty(uuid) from public,anon,authenticated,invitation_portal;

create function eventy_api.crew(p_event uuid,p_member text,p_duty text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare member_id uuid;
begin
 if eventy_private.duty(p_event) is distinct from 'owner' then raise exception 'forbidden';end if;
 if p_duty='remove' then
   delete from eventy_private.team where event_id=p_event and person=p_member::uuid;
 elsif p_duty in ('editor','scanner') then
   select id into member_id from auth.users where lower(email)=lower(trim(p_member)) and email_confirmed_at is not null
     and deleted_at is null and id<>auth.uid();
   if member_id is null then raise exception 'unknown_member';end if;
   insert into eventy_private.team values(p_event,member_id,p_duty)
   on conflict(event_id,person) do update set duty=excluded.duty;
 end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',u.id,'email',u.email,'duty',t.duty))
  from eventy_private.team t join auth.users u on u.id=t.person where t.event_id=p_event),'[]');
end $$;

create function public.crew(p_event uuid,p_member text,p_duty text) returns jsonb
language sql security invoker set search_path='' as $$select eventy_api.crew(p_event,p_member,p_duty)$$;

create function eventy_api.workspace(p_version text) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare items jsonb; current_version text;
begin
 if exists(select from eventy_private.organizer where user_id=auth.uid()) then
   return eventy_api.eventy_changes(p_version);
 end if;
 select jsonb_agg((to_jsonb(e)-'owner_id'-'slug'-'look'-'cover'-'practical'-'intro'-'question'-'program'-'map_pin') ||
 jsonb_build_object('delegation',t.duty,'slug',e.id,'cover','','practical','','intro','','question','','program','','map_pin','') order by starts_at)
 into items from public.events e join eventy_private.team t on t.event_id=e.id where t.person=auth.uid() and not e.archived;
 if items is null then raise exception 'forbidden'; end if;
 current_version:=md5(items::text);
 if current_version=p_version then return jsonb_build_object('version',current_version); end if;
 return jsonb_build_object('version',current_version,'snapshot',jsonb_build_object('events',items,'activity','[]'::jsonb,'guests','[]'::jsonb));
end $$;
create function public.workspace(p_version text) returns jsonb language sql stable security invoker set search_path='' as $$select eventy_api.workspace(p_version)$$;

create function eventy_api.passage(p_event uuid,p_token text,p_door text,p_exit boolean) returns jsonb
language plpgsql security definer set search_path='' as $$
declare t public.tickets; g public.guests; outcome text; stamp timestamptz;
begin
 if eventy_private.duty(p_event) is null then raise exception 'forbidden'; end if;
 perform 1 from public.events where id=p_event and published and not archived and ends_at>clock_timestamp() for share;
 if not found then raise exception 'event_closed';end if;
 select * into t from public.tickets where event_id=p_event and token_hash=sha256(convert_to(p_token,'UTF8')) for update;
 if not found then
   outcome:=case when exists(select from public.tickets other where other.token_hash=sha256(convert_to(p_token,'UTF8')) and eventy_private.duty(other.event_id) is not null) then 'wrong_event' else 'invalid' end;
 elsif t.revoked_at is not null then outcome:='revoked';
 else
   select * into g from public.guests where id=t.guest_id and event_id=p_event and status='accepted';
   if not found then outcome:='invalid';
   elsif p_exit and (t.used_at is null or t.outside) then outcome:='not_inside';
   elsif not p_exit and t.used_at is not null and not t.outside then outcome:='already_used';stamp:=t.used_at;
   else
     stamp:=clock_timestamp();
     outcome:=case when p_exit then 'exit' else 'valid' end;
     update public.tickets set outside=p_exit,used_at=coalesce(used_at,stamp) where id=t.id;
     insert into eventy_private.gates(ticket,person,door,movement)
       values(t.id,auth.uid(),left(coalesce(p_door,''),40),case when p_exit then 'exit' when t.outside then 'return' else 'in' end);
   end if;
 end if;
 insert into public.activity(event_id,target_id,action) values(p_event,t.id,'scan_'||outcome);
 return jsonb_build_object('result',outcome,'used_at',stamp,'seats',1+g.companions,'name',g.first_name||' '||g.last_name);
end $$;
create function public.passage(p_event uuid,p_token text,p_door text,p_exit boolean) returns jsonb
language sql security invoker set search_path='' as $$select eventy_api.passage(p_event,p_token,p_door,p_exit)$$;
revoke all on function public.passage(uuid,text,text,boolean),eventy_api.passage(uuid,text,text,boolean),
public.crew(uuid,text,text),eventy_api.crew(uuid,text,text),public.workspace(text),eventy_api.workspace(text) from public,anon,invitation_portal;
grant execute on function public.passage(uuid,text,text,boolean),eventy_api.passage(uuid,text,text,boolean),
public.crew(uuid,text,text),eventy_api.crew(uuid,text,text),public.workspace(text),eventy_api.workspace(text) to authenticated;

create or replace function public.personal_ticket(p_token text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select case
    when t.revoked_at is not null or g.status<>'accepted' then jsonb_build_object('status','revoked')
    when t.used_at is not null and not t.outside then jsonb_build_object('status','used','stamp',t.used_at,
      'event',e.name,'style',e.ticket_style,'tint',e.ticket_tint,'hue',case when e.ticket_art=-2 then e.hue else 0 end,
      'art',case when e.ticket_art=-2 then e.art else e.ticket_art end)
    when not e.published or e.archived or e.ends_at<=now() then jsonb_build_object('status','closed')
    else jsonb_build_object('status','active','event',e.name,'venue',e.venue,'start',e.starts_at,
      'look',e.look-'music'-'location','category',case when e.look->>'categories'='true' and g.badge in ('VIP','Équipe','Staff','Artiste','Presse','Famille') then g.badge end,
      'categoryTint',case when e.look->>'categories'='true' then g.tint end,'end',e.ends_at,'program',e.program,'map_pin',e.map_pin,'practical',e.practical,
      'art',case when e.ticket_art=-2 then e.art else e.ticket_art end,
      'cover',case when e.ticket_art=-2 then e.cover else '' end,
      'hue',case when e.ticket_art=-2 then e.hue else 0 end,
      'style',e.ticket_style,'radius',e.ticket_radius,'tint',e.ticket_tint,
      'tilt',e.ticket_tilt,'foil',e.ticket_foil,'label',e.ticket_label,
      'seats',1+g.companions,'name',g.first_name || ' ' || g.last_name) end
  from public.tickets t join public.guests g on g.id=t.guest_id join public.events e on e.id=t.event_id
  where t.token_hash=sha256(convert_to(p_token,'UTF8'));
$$;

