-- Seules les fonctions propriétaires ont besoin de consulter la désignation privée.
alter table eventy_private.organizer enable row level security;
create index organizer_account on eventy_private.organizer(user_id);
create index tickets_event_guest on public.tickets(event_id,guest_id);
