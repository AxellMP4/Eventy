# Portail Aura

Le portail existant reste sur Netlify. Les liens personnels utilisent le domaine déjà communiqué. La publication sur GitHub reste indépendante du déploiement. Le 15 décembre 2026 les vingt publications de ce cycle ont représenté 300 crédits. Le prochain cycle de cette équipe commence le 19 décembre à 9 h à Paris.

## Publication groupée

Réserver le marqueur `[eventy-web]` dans le titre du commit sur main à une version web prête. Le filtre de production compte au plus huit commits marqués par cycle démarrant le 19 à Los Angeles. Les échecs consomment aussi une réservation locale. Les relances manuelles ou autres projets de l’équipe ne sont pas décomptés par le filtre. Vérifier le solde réel de l’équipe avant de publier. Les commits ordinaires restent sur GitHub. Les prévisualisations continuent sans marqueur si les crédits le permettent. Ne jamais donner les secrets de production aux prévisualisations non fiables.

## Secours Vercel facultatif

Hobby est réservé à un usage personnel non commercial. Aucun transfert automatique. Utiliser la racine apps/web, Node 24, avec les fichiers hors racine du monorepo accessibles pour le SVG commun. La configuration désactive les déploiements Git automatiques. Utiliser une publication manuelle depuis le dépôt autorisé. Définir côté serveur en production uniquement PORTAL_DATABASE_URL pour un compte PostgreSQL distinct limité au rôle invitation_portal, PORTAL_RATE_SECRET aléatoire et PORTAL_IP_HEADER seulement derrière un proxy qui réécrit cet en-tête. Configurer une règle de limitation sur /i/* équivalente à celle de Netlify avant diffusion. Ne jamais transmettre un lien contenant un jeton à une prévisualisation.

Après accord et mise en service, choisir le domaine HTTPS dans Réglages → Portail d’invitation. Les liens déjà partagés restent sur leur domaine d’origine. Conserver celui-ci pour les invités concernés. Ne pas recopier le fragment personnel dans des paramètres de requête.

