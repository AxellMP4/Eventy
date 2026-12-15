-- Compte technique réservé au portail de production Vercel.
-- Activer LOGIN séparément lors du provisionnement, avec un secret propre à cet hébergeur.
create role eventy_vercel nologin inherit nosuperuser nocreatedb nocreaterole
  noreplication nobypassrls connection limit 6 in role invitation_portal;
alter role eventy_vercel set statement_timeout = '5s';
