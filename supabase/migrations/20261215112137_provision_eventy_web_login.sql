-- Cible de développement sans secret. La production a provisionné séparément
-- le mot de passe de son rôle de connexion. Ne jamais le copier dans ce fichier.
create role eventy_web nologin inherit nosuperuser nocreatedb nocreaterole
  noreplication nobypassrls connection limit 6 in role invitation_portal;
alter role eventy_web set statement_timeout = '5s';
