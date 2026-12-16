-- Aucun mot de passe dans le dépôt. Activer LOGIN séparément après le dépôt du secret.
create role eventy_cloudflare nologin inherit nosuperuser nocreatedb nocreaterole
  noreplication nobypassrls connection limit 6 in role invitation_portal;
alter role eventy_cloudflare set statement_timeout = '5s';
