# Portail Aura

Le portail existant reste sur Netlify. Les liens personnels utilisent le domaine déjà communiqué. La publication sur GitHub reste indépendante du déploiement. Le 15 décembre 2026 les vingt publications de ce cycle ont représenté 300 crédits. Le prochain cycle de cette équipe commence le 19 décembre à 9 h à Paris.

## Publication groupée

Réserver le marqueur `[eventy-web]` dans le titre du commit sur main à une version web prête. Le filtre de production compte au plus huit commits marqués par cycle démarrant le 19 à Los Angeles. Les échecs consomment aussi une réservation locale. Les relances manuelles ou autres projets de l’équipe ne sont pas décomptés par le filtre. Vérifier le solde réel de l’équipe avant de publier. Les commits ordinaires restent sur GitHub. Les prévisualisations continuent sans marqueur si les crédits le permettent. Ne jamais donner les secrets de production aux prévisualisations non fiables.

## Portail de secours Vercel

L’équipe AxellMP4 utilise Hobby pour un usage personnel non commercial. Le projet eventy-aura a une règle de pare-feu active sur les URL commençant par /i/ avec 60 requêtes par minute par IP. Les déploiements Git automatiques sont désactivés. Le projet utilise la région de Paris et Node 24.

Le rôle dédié eventy_vercel hérite uniquement du rôle invitation_portal. La migration le crée sans connexion. Son activation et le provisionnement du secret doivent se faire séparément. Configurer les secrets de production PORTAL_DATABASE_URL, PORTAL_RATE_SECRET et PORTAL_IP_HEADER avec x-vercel-forwarded-for derrière le proxy Vercel. Ne rien fournir aux prévisualisations. Pour suspendre les nouvelles connexions, désactiver LOGIN sur eventy_vercel. Le rôle Netlify est indépendant.

Pour une nouvelle publication, lancer `node scripts/prepare-vercel.mjs` depuis la racine. Dans le répertoire temporaire indiqué, utiliser `vercel link --project eventy-aura --scope axell-mp-4 --yes` puis `vercel deploy --prod --scope axell-mp-4`. Le script inclut uniquement le portail et le SVG commun. Les illustrations sont régénérées pendant la compilation.

Après la mise en service, choisir le domaine HTTPS dans Réglages → Portail d’invitation → Modifier le site. Les liens déjà partagés restent sur leur domaine d’origine. Conserver celui-ci pour les invités concernés. Ne pas recopier le fragment personnel dans des paramètres de requête.
