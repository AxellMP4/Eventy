-- Détacher une place une seule fois, avant le premier passage du groupe.
create function eventy_api.eclipse_split(p_event uuid,p_guest uuid,p_first text,p_last text,p_phone text,p_expected int)
returns jsonb language plpgsql security definer set search_path='' as $$
declare g public.guests; child uuid; tic uuid; secret text:=gen_random_uuid()::text||gen_random_uuid()::text;
begin
 if eventy_private.duty(p_event) is distinct from 'owner' then raise exception 'forbidden'; end if;
 perform 1 from public.events where id=p_event and published and not archived and ends_at>now() for update;
 if not found then raise exception 'closed';end if;
 select * into strict g from public.guests where id=p_guest and event_id=p_event and status='accepted'
 and not absent and companions=p_expected and companions>0 for update;
 perform 1 from public.tickets where guest_id=g.id and revoked_at is null and used_at is null and admitted is null and peak is null for update;
 if not found then raise exception 'used';end if;
 update public.guests set companions=companions-1 where id=g.id;
 insert into public.guests(event_id,first_name,last_name,phone,status,reviewed_at,badge,tint,shimmer)
 values(p_event,trim(p_first),trim(p_last),p_phone,'accepted',now(),g.badge,g.tint,g.shimmer) returning id into child;
 insert into public.tickets(event_id,guest_id,token_hash) values(p_event,child,sha256(convert_to(secret,'UTF8'))) returning id into tic;
 insert into public.activity(event_id,target_id,action) values(p_event,child,'accepted'),(p_event,g.id,'guest_updated');
 return jsonb_build_object('ticket_id',tic,'token',secret);
end $$;
create function public.eclipse_split(p_event uuid,p_guest uuid,p_first text,p_last text,p_phone text,p_expected int)
returns jsonb language sql security invoker set search_path='' as $$select eventy_api.eclipse_split($1,$2,$3,$4,$5,$6)$$;
revoke all on function public.eclipse_split(uuid,uuid,text,text,text,int),eventy_api.eclipse_split(uuid,uuid,text,text,text,int) from public,anon,invitation_portal;
grant execute on function public.eclipse_split(uuid,uuid,text,text,text,int),eventy_api.eclipse_split(uuid,uuid,text,text,text,int) to authenticated;

create table eventy_private.eclipse(
 id uuid primary key default gen_random_uuid(), event_id uuid not null references public.events on delete cascade,
 person uuid, peer uuid, kind text not null, body text not null check(length(body) between 1 and 160),
 answer text check(length(answer) between 1 and 160), code uuid not null default gen_random_uuid(),
 x float8 not null default 0.5 check(x between 0 and 1), y float8 not null default 0.5 check(y between 0 and 1),
 quantity int not null default 1 check(quantity between 0 and 9999),
 done boolean not null default false, approved boolean not null default false,
 parent uuid references eventy_private.eclipse(id) on delete cascade,
 created timestamptz not null default clock_timestamp(),starts timestamptz,ends timestamptz,
 foreign key(event_id,person) references public.guests(event_id,id) on delete cascade,
 foreign key(event_id,peer) references public.guests(event_id,id) on delete cascade);
alter table eventy_private.eclipse enable row level security;
revoke all on eventy_private.eclipse from public,anon,authenticated,invitation_portal;
create index eclipse_items on eventy_private.eclipse(event_id,kind,created);
create unique index eclipse_stamp on eventy_private.eclipse(person,parent) where kind='stamp';
create unique index eclipse_gift on eventy_private.eclipse(parent) where kind='claim';
create unique index eclipse_duet on eventy_private.eclipse(event_id,person) where kind='duet' and peer is null;

create function eventy_aura.eclipse(ev uuid,token text,p jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
 manager boolean:=ev is not null; who uuid; winner uuid; owner_access boolean:=false;
 op text:=p->>'op'; k text:=p->>'kind'; txt text:=trim(p->>'body'); item uuid:=(p->>'id')::uuid;
 dest eventy_private.eclipse; qty int:=coalesce((p->>'quantity')::int,1);
 debut timestamptz:=to_timestamp((p->>'starts')::float8); finish timestamptz:=to_timestamp((p->>'ends')::float8);
begin
 if op is null or octet_length(p::text)>1800 then raise exception 'invalid';end if;
 if manager then
    if coalesce(eventy_private.duty(ev),'') not in ('owner','editor') then raise exception 'forbidden';end if;
    owner_access:=eventy_private.duty(ev)='owner';
 else
    select t.event_id,t.guest_id into ev,who from public.tickets t
     join public.events e on t.event_id=e.id join public.guests g on t.guest_id=g.id
     where t.token_hash=sha256(convert_to(token,'UTF8')) and t.revoked_at is null and g.status='accepted' and not g.absent
      and e.published and not e.archived and e.ends_at>now();
    if ev is null or who is null then raise exception 'forbidden';end if;
 end if;
 if op<>'read' then
    perform 1 from public.events where id=ev and not archived for update;
    if not found then raise exception 'closed'; end if;
    if not manager then
      perform 1 from public.tickets t join public.guests g on g.id=t.guest_id where t.guest_id=who
       and t.token_hash=sha256(convert_to(token,'UTF8')) and t.revoked_at is null and not g.absent and g.status='accepted' for update of t;
      if not found then raise exception 'forbidden';end if;
    end if;
    if op in ('add','sing','share','stamp','raffle','claim') and (select count(*) from eventy_private.eclipse where event_id=ev)>=3000 then raise exception 'full';end if;
    if item is not null then select * into strict dest from eventy_private.eclipse where id=item and event_id=ev;end if;
    if manager then
      if op='add' and k in ('table','stage','bar','door','shift','break','stock','gift','zone','cue','highlight') then
        if k in ('shift','break') and (debut is null or finish is null or finish<=debut) then raise exception 'time';end if;
        insert into eventy_private.eclipse(event_id,kind,body,quantity,starts,ends,approved) values(ev,k,txt,qty,debut,finish,k<>'cue');
      elsif op='move' and dest.kind in ('table','stage','bar','door','zone') then
        update eventy_private.eclipse set x=(p->>'x')::float8,y=(p->>'y')::float8 where id=item;
      elsif op='stock' and dest.kind='stock' then
        update eventy_private.eclipse set quantity=quantity+(p->>'delta')::int where id=item;
      elsif op='show' and dest.kind in ('cue','song') then
        if dest.kind='cue' then update eventy_private.eclipse set approved=false where event_id=ev and kind='cue';end if;
        update eventy_private.eclipse set approved=not dest.approved where id=item;
      elsif op='done' and dest.kind in ('song','shift','break','stock') then
        update eventy_private.eclipse set done=not done where id=item;
      elsif op='remove' and dest.kind not in ('duet','claim','stamp') then
        delete from eventy_private.eclipse where id=item;
      elsif op='raffle' and owner_access then
        select t.guest_id into strict winner from public.tickets t join public.guests g on t.guest_id=g.id
        where t.event_id=ev and t.used_at is not null and not t.outside and t.revoked_at is null and g.status='accepted' and not g.absent
         and not exists(select from eventy_private.eclipse r where r.kind='winner' and r.event_id=ev and r.person=g.id)
        order by random() limit 1;
        insert into eventy_private.eclipse(event_id,kind,body,person) values(ev,'winner','Tirage',winner);
      else raise exception 'invalid'; end if;
    elsif op in ('sing','share') and (select count(*) from eventy_private.eclipse where event_id=ev and person=who and kind in ('song','duet'))<8 then
        insert into eventy_private.eclipse(event_id,kind,body,person) values(ev,case when op='sing' then 'song' else 'duet' end,txt,who);
    elsif op='join' then
        update eventy_private.eclipse set peer=who,answer=txt where event_id=ev and kind='duet' and code=(p->>'code')::uuid and person<>who and peer is null and txt is not null;
        if not found then raise exception 'unavailable';end if;
    elsif op='confirm' and dest.kind='duet' and dest.person=who and dest.peer is not null then
        update eventy_private.eclipse set approved=true where id=item;
    elsif op='claim' and dest.kind='gift' then
        insert into eventy_private.eclipse(event_id,kind,person,parent,body) values(ev,'claim',who,item,'Réservé');
    elsif op='release' and dest.kind='gift' then
        delete from eventy_private.eclipse where parent=item and person=who and kind='claim';
    elsif op='stamp' then
        select * into strict dest from eventy_private.eclipse where event_id=ev and kind='zone' and code=(p->>'code')::uuid;
        insert into eventy_private.eclipse(event_id,kind,person,parent,body) values(ev,'stamp',who,dest.id,dest.body)
         on conflict(person,parent) where kind='stamp' do update set created=clock_timestamp();
    elsif op='withdraw' and ((dest.kind='duet' and who in(dest.person,dest.peer)) or (dest.kind='song' and who=dest.person)) then
        delete from eventy_private.eclipse where id=item;
    else raise exception 'invalid';end if;
 end if;
 return coalesce((select jsonb_agg(jsonb_build_object(
   'id',d.id,'kind',d.kind,'x',d.x,'y',d.y,'quantity',d.quantity,'done',d.done,'approved',d.approved,
   'starts',extract(epoch from d.starts),'ends',extract(epoch from d.ends),
   'body',case when d.kind='winner' and owner_access then (select g.first_name||' '||g.last_name from public.guests g where g.id=d.person)
       when d.kind='duet' then case when not d.approved then 'Échange privé' when d.person=who then d.answer else d.body end else d.body end,
   'code',case when (manager and d.kind='zone') or (d.kind='duet' and d.person=who and d.peer is null) then d.code end,
   'paired',d.peer is not null,'mine',coalesce(d.person=who,false) or exists(select from eventy_private.eclipse c where c.parent=d.id and c.person=who),
   'total',case when d.kind='gift' then (select count(*) from eventy_private.eclipse c where c.parent=d.id)
     when manager and d.kind='zone' then (select count(*) from
       (select distinct on(person) parent from eventy_private.eclipse where event_id=ev and kind='stamp' order by person,created desc) last_zone where parent=d.id)
     else 0 end) order by d.created)
   from eventy_private.eclipse d where d.event_id=ev and
   ((manager and d.kind not in ('duet','claim','stamp') and (d.kind<>'winner' or owner_access)) or
    (not manager and (d.kind in ('gift','zone','highlight') or (d.kind='cue' and d.approved and exists(select from public.tickets t where t.guest_id=who and t.revoked_at is null and t.used_at is not null and not t.outside))
    or (d.kind='song' and (d.approved or d.person=who)) or (d.kind='duet' and who in(d.person,d.peer)) or (d.kind='winner' and d.person=who))))),'[]'::jsonb);
end $$;
create function public.eclipse_manage(p_event uuid,p_data jsonb) returns jsonb language sql security invoker set search_path='' as $$select eventy_aura.eclipse(p_event,null,p_data)$$;
create function public.eclipse_visit(p_token text,p_data jsonb) returns jsonb language sql security invoker set search_path='' as $$select eventy_aura.eclipse(null,p_token,p_data)$$;
revoke all on function eventy_aura.eclipse(uuid,text,jsonb), public.eclipse_manage(uuid,jsonb), public.eclipse_visit(text,jsonb) from public,anon,authenticated,invitation_portal;
grant execute on function eventy_aura.eclipse(uuid,text,jsonb) to authenticated,invitation_portal;
grant execute on function public.eclipse_manage(uuid,jsonb) to authenticated;
grant execute on function public.eclipse_visit(text,jsonb) to invitation_portal;
