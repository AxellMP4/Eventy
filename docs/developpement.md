# Développement

## Chemin des données

```mermaid
flowchart LR
  A[Visiteur] --> B[Portail Next.js]
  B -->|invitation et request_seat| C[(PostgreSQL)]
  D[App organisateur à connecter] -->|Supabase Auth| E[Session privée]
  E -->|review_guest et scan_ticket| C
```

Le navigateur reçoit les champs publics et le résultat de la demande. Le serveur Next.js utilise un compte PostgreSQL limité aux fonctions du portail. Les opérations sensibles contrôlent le propriétaire via `auth.uid()`. Les tables ont des politiques RLS et les écritures clientes directes sont interdites.

La procédure de décision verrouille l’événement, contrôle la capacité et crée le billet dans la même transaction. Seule l’empreinte SHA-256 est conservée. Le jeton brut revient une fois à l’appelant autorisé. Avant d’intégrer l’app, prévoir la conservation dans le trousseau, le renouvellement après perte de réponse et l’invalidation de l’ancien lien. Ne jamais journaliser de jeton.

Le contrôle verrouille la ligne du billet pendant la vérification et l’écriture du passage. Les résultats alimentent `activity`. Cette version ne contrôle pas encore les horaires d’admission.

## Vérifications locales

Node 24 est indiqué dans `.nvmrc`. Les commandes suivantes partent de la racine du dépôt.

```sh
npm ci
npm run check
npm run build
npx playwright install chromium
npm run test:web
```

Sans les deux URL de test, Playwright exécute seulement les deux parcours de démonstration. Avec un navigateur installé, on peut fournir `CHROMIUM_PATH`. Pour actualiser les captures fictives, utiliser `CAPTURE=1 npm run test:web`.

### Tests avec PostgreSQL 17

Utiliser une **instance vierge jetable**. Les tests créent des rôles et simulent uniquement le schéma Auth et l’identité de session. Ne jamais pointer ces commandes vers une instance Supabase ou une base de production.

```sh
docker run --name eventy-test --rm -d -p 127.0.0.1:55432:5432 \
  -e POSTGRES_PASSWORD=disposable -e POSTGRES_DB=evenements_test postgres:17-alpine
until docker exec eventy-test pg_isready -h 127.0.0.1 -U postgres -d evenements_test; do sleep 1; done
export TEST_DATABASE_URL=postgresql://postgres:disposable@127.0.0.1:55432/evenements_test
npm test
docker exec eventy-test psql -U postgres -d evenements_test -v ON_ERROR_STOP=1 \
  -c "alter role invitation_portal login password 'temporary'"
export PORTAL_DATABASE_URL=postgresql://invitation_portal:temporary@127.0.0.1:55432/evenements_test
npm run test:web
docker stop eventy-test
unset TEST_DATABASE_URL PORTAL_DATABASE_URL
```

Les mots de passe ci-dessus sont réservés au conteneur local jetable. Recréer le conteneur pour chaque exécution de la suite SQL.

## Brancher un environnement de développement Supabase

1. Installer la CLI Supabase et Docker. Lancer `supabase start` sur une installation locale neuve pour appliquer la migration. Vérifier les droits des rôles et les paramètres Auth avant tout accès externe.
2. Provisionner le seul organisateur via l’administration Auth. L’inscription publique est désactivée dans la configuration locale. Créer un événement de test dans `public.events` avec son identifiant comme `owner_id`, un nom, un lieu, des dates futures et les indicateurs `published` et `registration_open` à vrai.
3. Créer un compte PostgreSQL de connexion dédié, sans droits d’administration ni contournement de RLS, membre de `invitation_portal`. Vérifier ses privilèges effectifs. Utiliser une connexion chiffrée vérifiée sur tout hôte distant.
4. Copier `apps/web/.env.example` dans `apps/web/.env.local`. Renseigner seulement côté serveur `PORTAL_DATABASE_URL` avec ce compte. Ne jamais rendre cette variable publique. Garder `DEMO_MODE=false`.
5. Ouvrir `/i/<slug>` avec le slug de l’événement. Vérifier la demande dans la base. Pour fermer les inscriptions, passer `registration_open` à faux.

Ces étapes Supabase restent à valider sur une installation complète. Avant ouverture publique, ajouter la limitation de débit et la protection anti-abus, vérifier les obligations d’information et de conservation, la confidentialité des journaux, les sauvegardes et la restauration.

## iPhone

Sur macOS avec Xcode 16 ou plus récent et XcodeGen, exécuter les commandes suivantes.

```sh
cd apps/ios
xcodegen generate
open Eventy.xcodeproj
```

Dans `Sources/EventyApp.swift`, ouvrir le canevas de prévisualisation. La fiche de décision simule une erreur réseau pour éviter toute fausse confirmation. Au lancement normal, l’app reste verrouillée tant que la connexion privée n’est pas implémentée. Remplacer l’identifiant d’exemple avant de distribuer une version signée.
