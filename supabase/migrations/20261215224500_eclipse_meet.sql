create table eventy_private.meetings(
 id uuid primary key default gen_random_uuid(), event_id uuid not null references public.events on delete cascade,
 person uuid not null, peer uuid, kind text not null check(kind='meeting'), body text not null check(length(body) between 1 and 160),
 code uuid unique not null default gen_random_uuid(),created timestamptz not null default now(),
 foreign key(event_id,person) references public.guests(event_id,id) on delete cascade,
 foreign key(event_id,peer) references public.guests(event_id,id) on delete cascade);
alter table eventy_private.meetings enable row level security;
revoke all on eventy_private.meetings from public,anon,authenticated,invitation_portal;
create index rendezvous on eventy_private.meetings(event_id,person);
-- Le code de rendez-vous est distinct du billet et de l’échange de contacts.
create function eventy_aura.meet(p_token text,p_data jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare ev uuid; who uuid; ending timestamptz; txt text:=trim(p_data->>'body'); op text:=p_data->>'op'; ids jsonb;
begin
 select t.event_id,t.guest_id,e.ends_at into strict ev,who,ending from public.tickets t
 join public.events e on t.event_id=e.id join public.guests g on t.guest_id=g.id
 where t.token_hash=sha256(convert_to(p_token,'UTF8')) and t.revoked_at is null and g.status='accepted' and not g.absent
 and e.published and not e.archived and e.ends_at+interval '30 days'>now();
 if op='read' and now()>=ending then
    return coalesce((select jsonb_agg(jsonb_build_object('id',id,'kind',kind,'body',body) order by created)
    from eventy_private.eclipse where event_id=ev and kind='highlight'),'[]'::jsonb);
 end if;
 if op in ('meet','agree','cancel') then
    perform 1 from public.events where id=ev and ends_at>now() and not archived and published for update;
    if not found then raise exception 'closed';end if;
    if op='meet' then
      if (select count(*) from eventy_private.meetings where event_id=ev and kind='meeting' and person=who)>=3 then raise exception 'full';end if;
      insert into eventy_private.meetings(event_id,kind,person,body) values(ev,'meeting',who,txt);
    elsif op='agree' then
      update eventy_private.meetings set peer=who where event_id=ev and kind='meeting' and code=(p_data->>'code')::uuid and person<>who and peer is null;
      if not found then raise exception 'invalid';end if;
    else
      delete from eventy_private.meetings where event_id=ev and id=(p_data->>'id')::uuid and kind='meeting' and who in(person,peer);
    end if;
    op:='read';
 end if;
 ids:=eventy_aura.eclipse(null,p_token,p_data||jsonb_build_object('op',op));
 return ids||coalesce((select jsonb_agg(jsonb_build_object('id',id,'kind',kind,'body',body,'paired',peer is not null,
 'mine',person=who,'code',case when person=who and peer is null then code end) order by created) from eventy_private.meetings
 where event_id=ev and kind='meeting' and who in(person,peer)),'[]'::jsonb);
end $$;
revoke all on function eventy_aura.meet(text,jsonb) from public,anon,authenticated,invitation_portal;
grant execute on function eventy_aura.meet(text,jsonb) to invitation_portal;
create or replace function public.eclipse_visit(p_token text,p_data jsonb) returns jsonb language sql security invoker set search_path='' as $$select eventy_aura.meet(p_token,p_data)$$;
