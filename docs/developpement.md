# Développement

## Chemin des données

```mermaid
flowchart LR
  A[Visiteur] --> B[Portail Next.js]
  B -->|invitation, request_seat et personal_ticket| C[(PostgreSQL)]
  D[App iPhone] -->|Supabase Auth| E[Session privée]
  E -->|decide et check_entry| C
```

Le navigateur reçoit les champs publics et le résultat de la demande. Le serveur Next.js utilise un compte PostgreSQL limité aux fonctions du portail. Les opérations sensibles contrôlent le propriétaire via `auth.uid()`. Les tables ont des politiques RLS et les écritures clientes directes sont interdites.

La procédure de décision verrouille l’événement, contrôle la capacité et crée le billet dans la même transaction. Seule l’empreinte SHA-256 est conservée. Le jeton brut revient une fois à l’appelant autorisé. L’app conserve le jeton dans le trousseau et permet de le renouveler en invalidant l’ancien lien. Ne jamais journaliser de jeton.

Le contrôle verrouille la ligne du billet pendant la vérification et l’écriture du passage. Les résultats alimentent `activity`. Le contrôle est ouvert dès publication et jusqu’à la fin de l’événement. Il est donc possible de tester une entrée avant l’heure de début. Toute lecture valide consomme réellement le billet.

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

1. Installer la CLI Supabase et Docker. Lancer `supabase start` sur une installation locale neuve pour appliquer les migrations. Vérifier les droits des rôles et les paramètres Auth avant tout accès externe.
2. Provisionner le seul organisateur via l’administration Auth. L’inscription publique est désactivée dans la configuration locale. Sur le projet Eventy hébergé, les inscriptions Auth restent ouvertes par choix. Créer un compte ne donne aucun droit organisateur. Désigner le compte vérifié une seule fois depuis l’éditeur SQL administrateur avec `insert into eventy_private.organizer(user_id) values ('<UUID_AUTH>')`. Laisser les schémas `eventy_api` et `eventy_private` hors des schémas exposés par PostgREST. Créer ensuite un événement de test depuis l’app.
3. La sixième migration crée `eventy_web`, membre de `invitation_portal`, sans droit de connexion par défaut. Provisionner son accès LOGIN et son mot de passe séparément pour chaque hébergement. Le fichier du dépôt ne contient aucun secret de production. Vérifier ses privilèges effectifs. Utiliser une connexion chiffrée vérifiée sur tout hôte distant.
4. Copier `apps/web/.env.example` dans `apps/web/.env.local`. Renseigner seulement côté serveur `PORTAL_DATABASE_URL` avec ce compte. Ne jamais rendre cette variable publique. Garder `DEMO_MODE=false`.
5. Ouvrir `/i/<slug>` avec le slug de l’événement. Vérifier la demande dans la base. Pour fermer les inscriptions, passer `registration_open` à faux.

Avant utilisation avec des invités, valider la limitation de débit et la protection anti-abus, vérifier les obligations d’information et de conservation, la confidentialité des journaux, les sauvegardes et la restauration.

### Limitation des demandes du portail

Appliquer la migration `20261215102159_portal_limits.sql` avant de mettre en ligne cette version du portail. Elle conserve les appels existants à quatre paramètres. Le nouveau serveur envoie un cinquième paramètre, facultatif, pour limiter les demandes provenant de la même source.

- Chaque événement accepte au plus 120 soumissions par fenêtre d’une minute, doublons compris. Le formulaire bloque aussi les robots qui remplissent le champ invisible.
- Pour activer la limite de 15 soumissions par source et par événement sur une minute, choisir un en-tête contenant une seule adresse IP que le proxy impose et remplace systématiquement. Définir son nom dans `PORTAL_IP_HEADER` et une valeur aléatoire privée d’au moins 32 caractères dans `PORTAL_RATE_SECRET`. Sans proxy vérifié, laisser ces deux variables vides. Si un en-tête configuré manque ou contient une valeur invalide, le formulaire refuse la demande.
- Seule une empreinte calculée par le serveur pour cet événement atteint le compteur PostgreSQL. La table privée ne reçoit ni numéro ni IP en clair. Les compteurs de plus de dix minutes sont purgés lors de la prochaine soumission réussie. La suppression de l’événement les efface également.
- Ces seuils initiaux sont à ajuster aux volumes réels, particulièrement pour les réseaux Wi-Fi partagés. Sur l’hébergement retenu, tester la transmission de l’adresse et le retour à la normale avant d’ouvrir les inscriptions. Désactiver `DEMO_MODE` en production.

## iPhone

Sur macOS avec Xcode 16 ou plus récent et XcodeGen, exécuter les commandes suivantes.

```sh
cd apps/ios
xcodegen generate
open Eventy.xcodeproj
```

Dans Xcode, sélectionner le schéma **Eventy**. Le bouton de démonstration est disponible en Debug. Les données en mémoire sont réinitialisées à chaque lancement. Une version Release n’inclut pas ce mode.

Pour signer `fr.axellmp4.eventy` sur un iPhone physique, choisir son équipe dans Xcode. Pour conserver ce choix à chaque génération, créer le fichier local `apps/ios/Signing.local.yml` avec le contenu suivant, remplacer la valeur par l’identifiant de l’équipe, puis utiliser `xcodegen generate --spec Signing.local.yml` dans `apps/ios`. Git ignore ce fichier.

```yaml
include:
  - project.yml
settings:
  base:
    DEVELOPMENT_TEAM: "IDENTIFIANT_EQUIPE"
```

L’URL et la clé publiable de l’instance Eventy sont configurées dans `Sources/Supabase.swift`. Pour utiliser son propre projet, remplacer ces deux valeurs et `Supabase.portalURL` ensemble. Ne jamais utiliser de clé secrète ou de clé de service dans l’application. Les RPC exposées sous `public` délèguent les contrôles à `eventy_api`. Chaque opération vérifie la désignation du compte et le propriétaire des données concernées.

Le trousseau conserve le jeton de renouvellement de session et le code de chaque billet émis sur cet iPhone. Un autre appareil n’a pas accès au code. Si le trousseau est indisponible ou que la réponse d’acceptation a été perdue, actualiser la liste avant de renouveler le billet. L’ancien lien est alors invalidé. Après le premier scan, tout renouvellement est refusé.

## Partage et validation

Vérifier l’URL HTTPS préremplie dans **Accueil → Réglages**. Une mauvaise adresse peut transmettre les liens de billets à un autre site. Le lien d’invitation se partage depuis l’accueil. Les boutons de partage et de préparation de SMS apparaissent sur la fiche après acceptation, si le billet est disponible localement et l’événement publié. Messages nécessite un appareil compatible.

Le lien personnel utilise un fragment `/billet#…`. Le serveur reçoit le jeton dans le corps du POST, jamais dans le chemin de la requête. Configurer l’hébergeur pour exclure les corps de requêtes et les coordonnées des journaux. Le portail vérifie le statut à l’ouverture, au retour au premier plan et sur demande. Une copie du QR peut survivre à la révocation. Le scanner consulte donc systématiquement la base.

Le scanner iOS nécessite une caméra autorisée et un appareil compatible avec VisionKit DataScanner. La saisie du lien de billet reste disponible sans caméra. Tester l’accès refusé à la caméra, le mode avion, le double passage et le changement d’événement sur un appareil physique. Les tests UI de GitHub Actions utilisent l’option Debug `-eventy-demo` et n’appellent pas le serveur. Les captures des parcours fictifs sont conservées sept jours dans l’artefact Eventy-iPhone.


## Portail Netlify

Le projet utilise le dépôt à sa racine et le répertoire de paquet `apps/web`. La commande de compilation et le répertoire publié sont déclarés dans `netlify.toml`. Pour déployer depuis un poste Netlify déjà relié, utiliser `netlify deploy --prod --filter @eventy/web`. Vérifier les crédits disponibles avant de déployer. La branche `main` du seul dépôt `AxellMP4/Eventy` est reliée au portail. Le [premier déploiement Git](https://app.netlify.com/projects/eventy-axellmp4/deploys/6b214bd75f9d9f97ac731fda) a publié le commit `ba36965`. Le filtre `ignore` dans `netlify.toml` exclut les modifications limitées à la documentation ou à iOS des prochains déploiements continus.

Le contexte de production doit contenir `DEMO_MODE=false` et le secret `PORTAL_DATABASE_URL` du compte limité. Aucune variable de connexion ne doit porter le préfixe `NEXT_PUBLIC_`. Pour les hôtes du pool Supabase, le serveur vérifie le nom et la chaîne TLS à partir du [certificat public Supabase](https://supabase.com/docs/guides/platform/ssl-enforcement) dans `apps/web/app/supabase-ca.json`. Vérifier son renouvellement avant le 26 avril 2031. Ne pas désactiver le contrôle du certificat.

## Sites des invités

La migration `20261215114849_invitation_sites.sql` précède la mise à jour des deux clients. Les RPC historiques restent disponibles. Le serveur lit les seuls champs publics via `invitation_site`. Le formulaire envoie le slug à `respond_to_site`. La base résout elle-même l’événement et vérifie à nouveau les dates, les réglages, la question et les limites. La réponse conserve le libellé de la question au moment de l’inscription. Le booléen `absent` distingue les absences des refus dans les réponses sans billet.

Le client prépare une miniature JPEG limitée à 120 000 octets. Les couvertures sont incluses dans l’instantané organisateur. Surveiller le volume de téléchargement avec de nombreuses photos. Les métadonnées des anciens billets excluent les codes et leurs empreintes. Une réémission après révocation exige une nouvelle acceptation et reste bloquée dès qu’une entrée a été enregistrée.

Le canal [Supabase Realtime](https://supabase.com/docs/guides/realtime/protocol) écoute les insertions du journal sous la session de l’organisateur. Il déclenche une nouvelle lecture de l’instantané. Le contrôle des places et des billets reste transactionnel côté serveur. Les notifications internes ne nécessitent ni fournisseur SMS ni push. Le partage d’un billet dans Messages reste manuel.

### Contrôles Swift hors ligne sur Mac

Depuis la racine du dépôt, ces contrôles n’utilisent ni le compte organisateur ni le portail.

```sh
swiftc -D DEBUG -swift-version 6 apps/ios/Sources/{Models,MessageHistory,Desk,Demo,Supabase}.swift tests/DeskChecks.swift -o /private/tmp/eventy-desk-checks
/private/tmp/eventy-desk-checks
```

Sur Netlify, la fonction de périphérie `invitations` applique une [limite par IP et domaine](https://docs.netlify.com/manage/security/secure-access-to-sites/rate-limiting/) aux pages `/i/*` et ajoute une consigne de non-indexation. Le plafond de 60 requêtes sur 60 secondes inclut les consultations et les réponses, toutes invitations confondues. Un réseau partagé peut atteindre ce plafond. Cette règle complète le compteur par événement et fonctionne sans les variables de proxy facultatives ci-dessus. Vérifier la section `traffic_rules` du manifeste du déploiement et l’en-tête `X-Robots-Tag` sur une invitation de test.

## Galerie et profils

Appliquer les migrations `20261215121959_cover_and_profile.sql`, `20261215135537_studio_extended.sql` et `20261215140647_preserve_event_activity.sql` avant les clients. La commande `npm run build` produit les 72 SVG à partir de `apps/web/landscapes.mjs`. Après avoir modifié les dessins, exécuter `node apps/web/landscapes.mjs --ios` depuis la racine pour mettre à jour les deux planches JPEG et les noms intégrés à l’app. Conserver les indices déjà publiés. Le client utilise les ressources locales pour les illustrations. Les photos personnelles restent dans les données de l’événement.

Le portail consulte `site_art` avec le même identifiant que `invitation_site`. L’API organisateur `save_profile` enregistre les attributs privés dans la même transaction que les coordonnées. L’appel `eventy_changes` ne renvoie que la version si rien n’a changé. Toute nouvelle écriture doit aussi créer une entrée dans le journal d’activité, sauf la suppression d’un événement qui modifie déjà la liste des identifiants.

## Données et reprise

Une archive masque l’événement et conserve les données. La suppression de l’événement retire les fiches liées, leurs billets et le journal associé. La durée retenue est de 30 jours calendaires après la fin en heure de Paris. L’accueil rappelle le nettoyage dès le 23e jour, archives comprises, jusqu’au retrait de la dernière fiche. Aucun effacement automatique des invités n’est programmé. Sur l’iPhone, le journal des compositions Messages est limité à 500 traces, sans le texte ni le numéro. Il est nettoyé à la synchronisation lorsque les fiches n’existent plus.

Le test de reprise de `tests/access.test.mjs` utilise exclusivement des événements fictifs dans `evenements_test`. Il vérifie la restitution de quatre tables, leurs relations et le refus d’un second passage après restauration. Pour valider une sauvegarde de l’hébergement, restaurer une copie isolée sans accès public, vérifier la désignation du compte et les droits des rôles, comparer les effectifs par événement et contrôler les révocations et les passages. Les codes personnels dans le trousseau ne figurent pas dans la base. Une sauvegarde antérieure au dernier scan ne suffit pas à rétablir les contrôles d’entrée.

## Billets personnels

La migration `20261215141802_ticket_practical_details.sql` ajoute la fin de l’événement et les consignes déjà publiques à la réponse d’un billet actif. Le portail accepte les deux formats de réponse pendant la mise à jour. La vérification automatique s’effectue toutes les 45 secondes tant que le billet actif reste visible. Une coupure, un changement de lien ou la perte de visibilité masque le QR. Seul le contrôle côté base enregistre l’entrée.

## Archives chiffrées

Le script [archives.sh](../scripts/archives.sh) est manuel. Il nécessite les outils PostgreSQL adaptés à la version du serveur et [age](https://github.com/FiloSottile/age). Aucune sauvegarde de production n’est lancée par l’app ou par GitHub.

1. Configurer un service libpq privé nommé `eventy_archive` avec une connexion directe ou un pooler en mode session, TLS vérifié et des droits de lecture complets sur les quatre tables. Garder les identifiants hors du dépôt. Le rôle limité du site ne convient pas à cette opération.
2. Sur Mac, exécuter `PGSERVICE=eventy_archive bash scripts/archives.sh sauvegarder`. Le script envoie la sortie de [pg_dump](https://www.postgresql.org/docs/17/app-pgdump.html) à age. Conserver la phrase secrète séparément. Le fichier se trouve dans `~/Library/Application Support/Eventy/Archives`.
3. Préparer une base locale isolée et vide nommée `eventy_reprise` sur le socket `/tmp` et le port 5432, avec le schéma Eventy correspondant et l’identité de l’organisateur déjà désignée dans Auth. Restaurer uniquement une archive de confiance avec `bash scripts/archives.sh restaurer-local "/chemin/vers/archive.dump.age"`. [pg_restore](https://www.postgresql.org/docs/17/app-pgrestore.html) importe les données dans une transaction. Ne jamais repointer la production vers une copie ancienne sans réconcilier les passages et révocations postérieurs.

Seules les données des événements, invités, billets et actions sont incluses. Les comptes Auth, les clés du trousseau, les réglages de l’hébergement et le journal local des SMS restent exclus. Une archive peut contenir des fiches de plusieurs événements. Appliquer le calendrier de conservation également aux copies et aux exports locaux. Un nettoyage dans l’app ne détruit pas les anciennes archives.
