create function eventy_api.aura_insights(p_event uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if eventy_private.duty(p_event) is distinct from 'owner' then raise exception 'forbidden';end if;
 return jsonb_build_object(
 'stations',(select coalesce(jsonb_agg(d),'[]') from (
   select coalesce(nullif(door,''),'Accueil') label,coalesce(operator_code,'—') agent,count(*) scans,
   count(*) filter(where action='scan_valid') admitted,count(*) filter(where action='scan_already_used') duplicates
   from public.activity where event_id=p_event and action like 'scan_%' group by 1,2 order by 3 desc) d),
 'stay',(select round(avg(extract(epoch from (at_time-first_time))/60)) from (
   select m.at_time,m.movement, min(m.at_time) filter(where m.movement<>'exit') over(partition by m.ticket,session_no) first_time
   from (select x.*,count(*) filter(where x.movement='exit') over(partition by x.ticket order by x.at_time rows between unbounded preceding and 1 preceding) session_no from eventy_private.gates x join public.tickets t on x.ticket=t.id where t.event_id=p_event)m
 ) q where movement='exit' and first_time<at_time));
end $$;
create function public.aura_insights(p_event uuid) returns jsonb language sql stable security invoker set search_path='' as $$select eventy_api.aura_insights(p_event)$$;
revoke all on function public.aura_insights(uuid),eventy_api.aura_insights(uuid) from public,anon,invitation_portal;
grant execute on function public.aura_insights(uuid),eventy_api.aura_insights(uuid) to authenticated;

create schema eventy_aura;
revoke all on schema eventy_aura from public,anon;
grant usage on schema eventy_aura to authenticated,invitation_portal;
create table eventy_private.aura(
 id uuid primary key default gen_random_uuid(), event_id uuid not null references public.events on delete cascade,
 person uuid, kind text not null, body text not null check(length(body) between 1 and 420),
 starts timestamptz, created timestamptz not null default now(), media text, format text,
 approved boolean not null default false, done boolean not null default false, capacity int check(capacity between 1 and 20000),
 parent uuid references eventy_private.aura(id) on delete cascade,
 foreign key(event_id,person) references public.guests(event_id,id) on delete cascade);
alter table eventy_private.aura enable row level security;
revoke all on eventy_private.aura from public,anon,authenticated,invitation_portal;
create index aura_items on eventy_private.aura(event_id,created);
create unique index aura_reserve on eventy_private.aura(person,parent) where kind='booking';
create unique index aura_profile on eventy_private.aura(person) where kind='match';

-- Un seul chemin de lecture pour les médias et les métadonnées. Les règles de visibilité précèdent la sélection.
create function eventy_aura.hub(ev uuid,token text,p jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
 manager boolean:=ev is not null;
 who uuid; role_name text; ending timestamptz; live boolean;
 k text:=p->>'kind'; op text:=p->>'op'; txt text:=trim(p->>'body'); item uuid:=(p->>'id')::uuid;
 moment timestamptz:=to_timestamp((p->>'starts')::float8); data text:=p->>'media'; mime text:=p->>'format';
 dest eventy_private.aura; count_in int; entries jsonb; person_id uuid;
begin
 if manager then
    role_name:=eventy_private.duty(ev);
    if role_name is null or role_name not in ('owner','editor') then raise exception 'forbidden';end if;
    select ends_at into ending from public.events where id=ev;
 else
    select t.event_id,t.guest_id,e.ends_at into ev,who,ending from public.tickets t
     join public.events e on t.event_id=e.id join public.guests g on t.guest_id=g.id
     where t.token_hash=sha256(convert_to(token,'UTF8')) and t.revoked_at is null and g.status='accepted' and not g.absent
      and e.published and not e.archived and e.ends_at+interval '30 days'>now();
    if ev is null or who is null then raise exception 'forbidden';end if;
 end if;
 if op is null then raise exception 'invalid';end if;
 if op not in ('read','media') then perform 1 from public.events where id=ev for update;end if;
 live:=now()<ending;
 if op='add' then
    if k='capsule' and (moment is null or moment>=ending+interval '30 days') then raise exception 'invalid';end if;
    if txt is null or length(txt) not between 1 and 420 or k is null then raise exception 'invalid';end if;
    if (select count(*) from eventy_private.aura where event_id=ev)>=650 then raise exception 'full';end if;
    if manager then
        if k not in ('room','trip','menu','crew','countdown','secret','capsule','rule','reply','stamp') then raise exception 'invalid';end if;
        if k in ('countdown','secret','capsule','crew','trip') and moment is null then raise exception 'invalid';end if;
        if k='countdown' and (moment<=now() or moment>ending) then raise exception 'invalid';end if;
        if k='rule' and (p->>'capacity') is null then raise exception 'invalid';end if;
        if k in ('stamp','reply') then
            if role_name<>'owner' then raise exception 'forbidden';end if;
            person_id:=(p->>'person')::uuid;
            if not exists(select from public.guests where id=person_id and event_id=ev and status='accepted') then raise exception 'invalid';end if;
        end if;
        insert into eventy_private.aura(event_id,person,kind,body,starts,approved,capacity)
         values(ev,person_id,k,txt,moment,true,case when k in ('rule','trip','room','menu') then (p->>'capacity')::int end);
    else
        if k not in ('moment','match','message','wall','capsule') or p->>'consent' is distinct from 'true'
           or (not live and k not in ('wall','message')) then raise exception 'forbidden';end if;
        if (select count(*) from eventy_private.aura where event_id=ev and person=who and kind in ('moment','message','wall','capsule'))>=18 then raise exception 'full';end if;
        if k='match' then delete from eventy_private.aura where event_id=ev and person=who and kind=k;end if;
        if k='capsule' and (moment is null or moment<now() or moment>=ending+interval '30 days') then raise exception 'invalid';end if;
        if k in ('wall','moment','capsule') and data is not null then
            if mime is null or mime not in ('image/jpeg','audio/mp4','audio/webm','video/mp4','video/webm') or length(data) not between 32 and 420000 or data !~ '^[A-Za-z0-9+/=]+$'
               or (select count(*) from eventy_private.aura where event_id=ev and media is not null)>=36 then raise exception 'invalid';end if;
        else data:=null;mime:=null;end if;
        insert into eventy_private.aura(event_id,person,kind,body,starts,media,format)
         values(ev,who,k,txt,case when k='capsule' then moment end,data,mime);
    end if;
 elsif op='reserve' and not manager and live then
    select * into dest from eventy_private.aura where id=item and event_id=ev and kind in ('room','trip','menu') and approved;
    if not found or dest.done or dest.starts<=now() then raise exception 'invalid';end if;
    if exists(select from eventy_private.aura where parent=item and person=who and kind='booking') then raise exception 'reserved';end if;
    if dest.capacity is not null and (select count(*) from eventy_private.aura where parent=item)>=dest.capacity then raise exception 'full';end if;
    if dest.kind='menu' then delete from eventy_private.aura where event_id=ev and person=who and kind='booking' and parent in (select id from eventy_private.aura where event_id=ev and kind='menu');end if;
    insert into eventy_private.aura(event_id,person,kind,body,parent,approved) values(ev,who,'booking',dest.body,item,true);
 elsif op='approve' and manager then
    update eventy_private.aura set approved=true where event_id=ev and id=item and kind in ('moment','wall','match','capsule');
 elsif op='done' and manager then
    update eventy_private.aura set done=not done where event_id=ev and id=item and kind in ('crew','room','menu','trip','rule');
 elsif op='remove' then
    delete from eventy_private.aura where event_id=ev and id=item and
     ((manager and (role_name='owner' or kind not in ('reply','message','stamp','booking'))) or
       (person=who and kind in ('moment','wall','match','capsule','message','booking')));
 elsif op not in ('read','media') then raise exception 'forbidden';
 end if;
 select coalesce(sum(coalesce(t.admitted,1+g.companions)),0) into count_in from public.tickets t join public.guests g on g.id=t.guest_id
 where t.event_id=ev and t.used_at is not null and not t.outside and t.revoked_at is null and g.status='accepted';
 select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
   'id',a.id,'kind',a.kind,'body',a.body,'starts',extract(epoch from a.starts),'created',extract(epoch from a.created),
   'mine',coalesce(a.person=who,false),'approved',a.approved,'done',a.done,'format',a.format,
   'parent',a.parent,'media',case when op='media' then a.media end,
   'capacity',case when a.kind<>'rule' or manager then a.capacity end,
   'person',case when role_name='owner' and a.kind in ('booking','reply','message','stamp') then a.person end,
   'total',case when a.kind in ('trip','menu','room') then (select count(*) from eventy_private.aura x where x.parent=a.id) end
 )) order by a.created desc),'[]') into entries from eventy_private.aura a
 where a.event_id=ev and (op<>'media' or a.id=item) and (
   (manager and (role_name='owner' or a.kind not in ('message','reply','booking','stamp')))
   or (not manager and (a.kind<>'moment' or a.created>now()-interval '24 hours') and (
        a.person=who or
        (a.approved and case
            when a.kind='rule' then not a.done and count_in>=a.capacity
            when a.kind in ('secret','capsule') then a.starts<=now()
            when a.kind='match' then exists(select from eventy_private.aura b where b.event_id=ev and b.person=who and b.kind='match' and b.approved and
                split_part(lower(b.body),'·',1)=split_part(lower(a.body),'·',1))
            else a.kind in ('moment','wall','countdown','room','trip','menu') end)
   )));
 return jsonb_build_object('items',entries,'clock',extract(epoch from clock_timestamp()),'live',live);
end $$;
revoke all on function eventy_aura.hub(uuid,text,jsonb) from public,anon;
grant execute on function eventy_aura.hub(uuid,text,jsonb) to authenticated,invitation_portal;
create function public.aura_manage(p_event uuid,p_data jsonb) returns jsonb language sql security invoker set search_path='' as $$select eventy_aura.hub(p_event,null,p_data)$$;
create function public.aura_visit(p_token text,p_data jsonb) returns jsonb language sql security invoker set search_path='' as $$select eventy_aura.hub(null,p_token,p_data)$$;
revoke all on function public.aura_manage(uuid,jsonb),public.aura_visit(text,jsonb) from public,anon,authenticated,invitation_portal;
grant execute on function public.aura_manage(uuid,jsonb) to authenticated;
grant execute on function public.aura_visit(text,jsonb) to invitation_portal;

