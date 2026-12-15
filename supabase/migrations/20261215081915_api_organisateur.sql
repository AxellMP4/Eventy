-- Seules les signatures publiques des RPC sont exposées par PostgREST.
-- Le schéma eventy_api reste hors de la liste des schémas exposés.
create schema eventy_api;
revoke all on schema eventy_api from public, anon, invitation_portal;
grant usage on schema eventy_api to authenticated;

alter function public.eventy_snapshot() set schema eventy_api;
alter function public.save_event(jsonb) set schema eventy_api;
alter function public.remove_event(uuid) set schema eventy_api;
alter function public.save_guest(uuid,uuid,text,text,text) set schema eventy_api;
alter function public.remove_guest(uuid,uuid) set schema eventy_api;
alter function public.decide(uuid,text) set schema eventy_api;
alter function public.check_entry(uuid,text) set schema eventy_api;

create function public.eventy_snapshot() returns jsonb
language sql stable security invoker set search_path = '' as $$ select eventy_api.eventy_snapshot() $$;
create function public.save_event(p_event jsonb) returns uuid
language sql security invoker set search_path = '' as $$ select eventy_api.save_event(p_event) $$;
create function public.remove_event(p_event uuid) returns void
language sql security invoker set search_path = '' as $$ select eventy_api.remove_event(p_event) $$;
create function public.save_guest(p_event uuid,p_guest uuid,p_first text,p_last text,p_phone text) returns uuid
language sql security invoker set search_path = '' as $$ select eventy_api.save_guest(p_event,p_guest,p_first,p_last,p_phone) $$;
create function public.remove_guest(p_event uuid,p_guest uuid) returns void
language sql security invoker set search_path = '' as $$ select eventy_api.remove_guest(p_event,p_guest) $$;
create function public.decide(p_guest uuid,p_decision text) returns jsonb
language sql security invoker set search_path = '' as $$ select eventy_api.decide(p_guest,p_decision) $$;
create function public.check_entry(p_event uuid,p_token text) returns jsonb
language sql security invoker set search_path = '' as $$ select eventy_api.check_entry(p_event,p_token) $$;

revoke all on function public.eventy_snapshot(), public.save_event(jsonb), public.remove_event(uuid),
  public.save_guest(uuid,uuid,text,text,text),public.remove_guest(uuid,uuid),public.decide(uuid,text),
  public.check_entry(uuid,text) from public,anon,invitation_portal;
grant execute on function public.eventy_snapshot(), public.save_event(jsonb), public.remove_event(uuid),
  public.save_guest(uuid,uuid,text,text,text),public.remove_guest(uuid,uuid),public.decide(uuid,text),
  public.check_entry(uuid,text) to authenticated;
