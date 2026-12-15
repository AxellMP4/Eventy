-- Élargissement sans réindexation des décors existants.
alter table public.events
  drop constraint events_art_check,
  drop constraint events_ticket_art_check,
  add constraint events_art_check check(art between -1 and 299),
  add constraint events_ticket_art_check check(ticket_art between -2 and 299);
