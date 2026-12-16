# Portail Aura

Le portail existant reste sur Netlify. Les liens personnels utilisent le domaine déjà communiqué. La publication sur GitHub reste indépendante du déploiement. Le 15 décembre 2026 les vingt publications de ce cycle ont représenté 300 crédits. Le prochain cycle de cette équipe commence le 19 décembre à 9 h à Paris.

## Publication groupée

Réserver le marqueur `[eventy-web]` dans le titre du commit sur main à une version web prête. Le filtre de production compte au plus huit commits marqués par cycle démarrant le 19 à Los Angeles. Les échecs consomment aussi une réservation locale. Les relances manuelles ou autres projets de l’équipe ne sont pas décomptés par le filtre. Vérifier le solde réel de l’équipe avant de publier. Les commits ordinaires restent sur GitHub. Les prévisualisations continuent sans marqueur si les crédits le permettent. Ne jamais donner les secrets de production aux prévisualisations non fiables.

## Portail de secours Vercel

L’équipe AxellMP4 utilise Hobby pour un usage personnel non commercial. Le projet eventy-aura a une règle de pare-feu active sur les URL commençant par /i/ avec 60 requêtes par minute par IP. Les déploiements Git automatiques sont désactivés. La configuration du portail cible Paris et demande Node 24 dans le paquet de déploiement.

Le rôle dédié eventy_vercel hérite uniquement du rôle invitation_portal. La migration le crée sans connexion. En production, LOGIN a été activé séparément pour ce seul compte avec un mot de passe propre à Vercel. Les trois variables sont enregistrées comme secrets de production. Configurer les secrets de production PORTAL_DATABASE_URL, PORTAL_RATE_SECRET et PORTAL_IP_HEADER avec x-vercel-forwarded-for derrière le proxy Vercel. Ne rien fournir aux prévisualisations. Pour suspendre les nouvelles connexions, désactiver LOGIN sur eventy_vercel. Le rôle Netlify est indépendant.

Pour une nouvelle publication, lancer `node scripts/prepare-vercel.mjs` depuis la racine. Dans le répertoire temporaire indiqué, utiliser `vercel link --project eventy-aura --scope axell-mp-4 --yes` puis `vercel deploy --prod --scope axell-mp-4`. Le script inclut uniquement le portail et le SVG commun. Les illustrations sont régénérées pendant la compilation.

Le domaine [eventy-aura.vercel.app](https://eventy-aura.vercel.app) est publié. Dans la version 3.0, ouvrir Réglages → Portail d’invitation → Modifier le site → Choisir Aura sur Vercel et confirmer l’adresse. Le widget a son propre sélecteur. Le choix reste manuel. Les liens déjà partagés restent sur leur domaine d’origine. Conserver celui-ci pour les invités concernés. Ne pas recopier le fragment personnel dans des paramètres de requête.

## Option Cloudflare Workers Free · 16 décembre 2026

Aucune migration effectuée. Le [quota gratuit](https://developers.cloudflare.com/workers/platform/limits/) est partagé entre les Workers du compte. Il autorise 100 000 appels par jour, avec remise à zéro à minuit UTC et un plafond de 10 ms de calcul par appel. Si le quota quotidien est épuisé, le portail dynamique peut devenir indisponible. [Les ressources statiques servies directement](https://developers.cloudflare.com/workers/platform/pricing/) sont gratuites.

Estimations à partir des minuteries dans \`apps/web/app/billet\`, sans mesure de trafic. Elles supposent un appel du Worker par requête API, une page visible, des réponses rapides et aucun échec.

| Usage | Appels périodiques estimés pour 200 invités |
| --- | ---: |
| QR agrandi durant 5 minutes, une vérification toutes les 5 secondes | 12 000 |
| Billet actif en vue normale durant 10 minutes, onglet Actualités, sans file ni effets en direct | 13 000 |
| Même vue normale durant une heure | 78 000 |

En vue normale, les intervalles sont de 45 secondes pour le billet, 30 secondes chacun pour Club et Aura, 90 secondes pour les actualités et 120 secondes pour le direct au repos. Le QR agrandi masque les espaces communautaires et arrête leurs minuteries. Ajouter les chargements initiaux, inscriptions, actions des invités, autres événements et appels éventuels de robots. Le direct interactif, les jeux et la file d’attente accélèrent les mises à jour.

Le portail utilise des routes dynamiques, des actions serveur et PostgreSQL. Une migration demanderait un [déploiement Next.js sur Workers](https://developers.cloudflare.com/workers/framework-guides/web-apps/nextjs/), une vérification du temps de calcul et un accès dédié au portail Supabase. Conserver les anciens domaines pour les liens déjà diffusés. Les limites de Supabase sont indépendantes.
