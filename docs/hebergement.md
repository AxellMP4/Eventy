# Portails Eventy

Le [portail Cloudflare](https://eventy.axellmp4.workers.dev) est publié sur Workers Free. Les anciens liens Netlify et Vercel restent inchangés. Chaque événement publié conserve son identifiant sur les trois domaines.

Dans Eventy 3.2.1, ouvrir **Accueil → Réglages → Portail d’invitation → Modifier le site → Choisir Cloudflare → Confirmer cette adresse**. Autoriser avec Face ID ou le code. L’app conserve le choix précédent tant que cette étape n’est pas effectuée. Pour le widget Pulse, activer séparément **Utiliser Cloudflare**. Copier le lien depuis **Accueil → Invitations**. La racine du portail ne montre aucun événement privé.

## Ancien portail Netlify

Le site initial reste sur Netlify. Les liens personnels utilisent le domaine déjà communiqué. La publication sur GitHub reste indépendante du déploiement. Le 15 décembre 2026 les vingt publications de ce cycle ont représenté 300 crédits. Le prochain cycle de cette équipe commence le 19 décembre à 9 h à Paris.

## Publication groupée

Réserver le marqueur `[eventy-web]` dans le titre du commit sur main à une version web prête. Le filtre de production compte au plus huit commits marqués par cycle démarrant le 19 à Los Angeles. Les échecs consomment aussi une réservation locale. Les relances manuelles ou autres projets de l’équipe ne sont pas décomptés par le filtre. Vérifier le solde réel de l’équipe avant de publier. Les commits ordinaires restent sur GitHub. Les prévisualisations continuent sans marqueur si les crédits le permettent. Ne jamais donner les secrets de production aux prévisualisations non fiables.

## Portail de secours Vercel

L’équipe AxellMP4 utilise Hobby pour un usage personnel non commercial. Le projet eventy-aura a une règle de pare-feu active sur les URL commençant par /i/ avec 60 requêtes par minute par IP. Les déploiements Git automatiques sont désactivés. La configuration du portail cible Paris et demande Node 24 dans le paquet de déploiement.

Le rôle dédié eventy_vercel hérite uniquement du rôle invitation_portal. La migration le crée sans connexion. En production, LOGIN a été activé séparément pour ce seul compte avec un mot de passe propre à Vercel. Les trois variables sont enregistrées comme secrets de production. Configurer les secrets de production PORTAL_DATABASE_URL, PORTAL_RATE_SECRET et PORTAL_IP_HEADER avec x-vercel-forwarded-for derrière le proxy Vercel. Ne rien fournir aux prévisualisations. Pour suspendre les nouvelles connexions, désactiver LOGIN sur eventy_vercel. Le rôle Netlify est indépendant.

Pour une nouvelle publication, lancer `node scripts/prepare-vercel.mjs` depuis la racine. Dans le répertoire temporaire indiqué, utiliser `vercel link --project eventy-aura --scope axell-mp-4 --yes` puis `vercel deploy --prod --scope axell-mp-4`. Le script inclut uniquement le portail et le SVG commun. Les illustrations sont régénérées pendant la compilation.

Le domaine [eventy-aura.vercel.app](https://eventy-aura.vercel.app) est publié. Dans la version 3.0, ouvrir Réglages → Portail d’invitation → Modifier le site → Choisir Aura sur Vercel et confirmer l’adresse. Le widget a son propre sélecteur. Le choix reste manuel. Les liens déjà partagés restent sur leur domaine d’origine. Conserver celui-ci pour les invités concernés. Ne pas recopier le fragment personnel dans des paramètres de requête.

## Cloudflare Workers Free · 16 décembre 2026

Le [quota gratuit](https://developers.cloudflare.com/workers/platform/limits/) est partagé entre les Workers du compte. Il autorise 100 000 appels par jour, avec remise à zéro à minuit UTC et un plafond de 10 ms de calcul par appel. Si le quota quotidien est épuisé, le portail dynamique peut devenir indisponible. [Les ressources statiques servies directement](https://developers.cloudflare.com/workers/platform/pricing/) sont gratuites.

[Hyperdrive gratuit](https://developers.cloudflare.com/hyperdrive/platform/pricing/) a son propre plafond de 100 000 requêtes SQL par jour. Une opération web peut déclencher plusieurs requêtes SQL. Supabase applique aussi ses limites. Vérifier les deux compteurs dans Cloudflare avant une soirée très fréquentée.

Estimations à partir des minuteries dans `apps/web/app/billet`, sans mesure de trafic. Elles supposent un appel du Worker par requête API, une page visible, des réponses rapides et aucun échec.

| Usage | Appels périodiques estimés pour 200 invités |
| --- | ---: |
| QR agrandi durant 5 minutes, une vérification toutes les 5 secondes | 12 000 |
| Billet actif en vue normale durant 10 minutes, onglet Actualités, sans file ni effets en direct | 13 000 |
| Même vue normale durant une heure, les deux panneaux visibles | 78 000 |
| Une heure avec Club et Mon espace hors écran, alertes désactivées | 30 000 |

En vue normale, les intervalles sont de 45 secondes pour le billet, 30 secondes chacun pour Club et Aura, 90 secondes pour les actualités et 120 secondes pour le direct au repos. Le QR agrandi masque les espaces communautaires et arrête leurs minuteries. Ajouter les chargements initiaux, inscriptions, actions des invités, autres événements et appels éventuels de robots. Le direct interactif, les jeux et la file d’attente accélèrent les mises à jour.

Club et Mon espace suspendent leurs lectures périodiques lorsqu’ils sont à plus de 80 pixels de la zone visible. Club garde son rythme si les alertes sont activées. La première lecture, les actions manuelles, la file et le QR fonctionnent séparément.

## Publier une mise à jour Cloudflare

Le script prépare un répertoire temporaire indépendant avec les dépendances épinglées, les fichiers publics et le connecteur PostgreSQL spécifique à Cloudflare. Il conserve le projet Next.js utilisé par Vercel et Netlify. Utiliser Node 24 et le compte Cloudflare d’Eventy déjà relié à Wrangler.

```sh
stage="$(node scripts/prepare-cloudflare.mjs)" &&
cd "$stage" &&
npm ci &&
npx wrangler types worker-configuration.d.ts &&
npm run build &&
npm run deploy
```

[Vinext](https://developers.cloudflare.com/workers/framework-guides/web-apps/nextjs/) produit le Worker et les ressources statiques. Aucun cache de pages, cache de données, service Images payant ou aperçu public n’est configuré. Le service worker du navigateur ne conserve que la page de secours. La publication sur GitHub est indépendante du déploiement.

La liaison HYPERDRIVE utilise le serveur PostgreSQL direct de Supabase, cinq connexions au maximum, le certificat public Supabase et le mode TLS verify-full. Le cache SQL reste désactivé. Seul Hyperdrive conserve le mot de passe de production du rôle eventy_cloudflare. Le rôle hérite des fonctions autorisées de invitation_portal et n’a pas de privilège de contournement des règles de sécurité. La migration crée le rôle sans connexion. Son activation et la rotation du mot de passe se font séparément. Le Worker conserve le secret PORTAL_RATE_SECRET et utilise l’adresse transmise par Cloudflare pour limiter les demandes. Ne jamais déposer les secrets dans le projet.

Vérifier l’état du portail via [/api/disponibilite](https://eventy.axellmp4.workers.dev/api/disponibilite). Cette route lit uniquement la disponibilité de PostgreSQL. Pour revenir à Vercel, choisir **Aura sur Vercel** dans le même réglage. Les invitations déjà partagées gardent leur domaine.
