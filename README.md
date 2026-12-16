<img src="apps/web/app/apple-icon.png" width="92" alt="Aigle Eventy sur fond noir">

# Eventy

**Une invitation partageable, une décision privée.** Le visiteur fait sa demande sur le web. L’organisateur garde la main sur chaque billet depuis son iPhone.

**4.0.1 Écho (12)** · [Parcours Écho](docs/suivi.html#echo) · [Portail Cloudflare](https://eventy.axellmp4.workers.dev) · [Nouvel accueil](docs/suivi.html#espaces) · [Scanner et stabilité](docs/suivi.html#stabilite) · [Suivi des 15 priorités](docs/suivi.html#eclipse) · [Portail Vercel](https://eventy-aura.vercel.app) · [Hébergement](docs/hebergement.md)

Pour utiliser Cloudflare, ouvrir **Réglages → Portail d’invitation → Modifier le site → Choisir Cloudflare** puis confirmer l’adresse. Pour partager une invitation, ouvrir l’événement et copier son lien dans « Site des invités ». L’adresse d’accueil du portail ne contient aucun identifiant d’événement.

[Suivi interactif](docs/suivi.html) · [Galerie iPhone](docs/iphone.md) · [Scénario Nuit Bleue](docs/nuit-bleue.md) · [Installation](docs/developpement.md) · [Sécurité](SECURITY.md)

<p>
  <img src="docs/iphone/accueil.png" width="31%" alt="Vue d’ensemble et places libres">
  <img src="docs/iphone/evenements.png" width="31%" alt="Événements">
  <img src="docs/iphone/invites.png" width="31%" alt="Gestion des invités">
</p>

[Portail privé HTTPS](https://eventy-axellmp4.netlify.app) · [Introduction filmée](docs/iphone/introduction.mp4) · [Vue globale](docs/iphone/synthese.png)

## Eventy 4.0.1 · Accueil

Les flèches et le balayage changent ensemble la couverture, les compteurs et les raccourcis. Le sélecteur Avant / Pendant / Après permet de prévisualiser chaque moment. Le scanner reste indisponible sur un brouillon. Les espaces s’alignent sur la couverture et passent en colonne avec le texte agrandi.

## Eventy 4.0 · Écho

- **Accueil** permet de balayer les couvertures. Le bouton + donne accès au mode minimal. Sur grand écran, l’inspecteur regroupe suivi et journal.
- **Modifier → Studio de l’événement → Écho** affiche quatre moments simulés avec Jade. Le mot, le lien audio et les questions sont publics. L’ouverture du média contacte l’hébergeur audio. La surprise est réservée au billet actif et la dédicace commune au souvenir. Les réponses facultatives partagent la limite de 300 caractères.
- **Organisation → File et transferts** affiche les propositions de la file et les cessions. Le destinataire fournit le code de sa demande individuelle en attente. Le titulaire saisit ce code dans son billet individuel inutilisé. Après accord, le serveur révoque l’ancien billet et émet le nouveau dans la même transaction. L’organisateur le transmet depuis la fiche du destinataire. Une cession expire après 24 h. La priorité de 15 minutes tourne parmi les groupes admissibles, sans réservation de places.
- **Organisation** propose de créer jusqu’à douze brouillons à la semaine ou au mois. Les comptes entre participants sont indépendants du budget partagé et stockés dans le trousseau local. La répétition utilise des noms fictifs.
- **Scanner → Contrôle express** conserve le dernier verdict et le nombre de lectures valides sur cet appareil dans la dernière minute. **Activité → Contrôle** compare les portes et les événements. La projection à cinq minutes utilise les deux dernières périodes, avec un plafond égal aux places restantes.
- **Services et confidentialité** regroupe les rappels à J+30 et l’état de synchronisation. Les compteurs Workers et Hyperdrive sont des relevés manuels. La lettre à six mois est facultative et locale au navigateur. Elle ne modifie pas le délai de nettoyage des fiches. Le verrou temporel est visuel.
- **Publication** utilise la migration `20261216201623_echo.sql` et le Worker Cloudflare avec Hyperdrive. Les tickets et réponses privées restent hors cache. Les anciennes captures illustrent les versions antérieures. Aucun test fonctionnel pour cette livraison.

## Eventy 3.2 · Espaces

L’accueil propose quatre destinations. **Invitations** regroupe le site, les ajouts et la liste d’attente. **Organisation** ouvre les tâches, les tables, les accès et le direct selon votre rôle. **Tableau de bord** affiche la capacité et les widgets. **Bilan** réunit le graphique et l’activité récente. Pour les déplacer, touchez **+ → Organiser l’accueil** sur la couverture. Le calendrier permet de changer d’événement.

## Eventy 3.1 · Éclipse

**Accueil** propose les trois moments de la soirée. **Studio** réunit 300 décors, la palette extraite de la couverture et six nouvelles finitions de billet. **Activité → Stats → Régie Éclipse** ouvre le plan, les relèves, le stock et le direct sur un événement réel. Les compteurs de zone reflètent les derniers visas volontaires.

Sur un billet actif, les invités peuvent se donner rendez-vous, partager un pseudo par double accord, réserver un cadeau ou proposer un morceau. La collection locale ne garde aucun QR. Le formulaire propose cinq langues pour les principales actions. Les alertes nécessitent un navigateur compatible ouvert sur le billet.

Les migrations Éclipse suivent `20261215215000_vercel_portal.sql`. Le script de préparation Vercel inclut la page hors ligne. Les billets privés restent hors du cache du service worker. Générer les planches iOS depuis la racine avec `node apps/web/landscapes.mjs --ios`.

## Eventy 2.1 · Signature

Dans **Nouvel événement**, partez d’un anniversaire, d’un mariage, d’un festival ou d’une soirée privée. Ajustez les horaires et les zones dans le studio. L’invitation propose un plan schématique, une recherche dans les renseignements fournis et un rappel calendrier par étape. Le billet change de paysage à l’inclinaison. Le QR reste fixe.

**Organisation et équipe** regroupe le plan de salle, le budget par place, les publications et le direct. L’appel d’un groupe dans la file virtuelle ne consomme aucune place. Le contrôle par QR reste nécessaire. La vague Flash se déclenche sur les billets ouverts avec consentement. Les effets et les actualisations dépendent de la connexion.

Le **photomaton** applique le cadre sur l’appareil avant envoi. Les photos, objets perdus et titres proposés passent par la modération. Recap reprend les souvenirs approuvés. **Activité → Stats** propose la chronologie des contrôles, les parcours entre portes et un rapport PDF agrégé.

Les migrations `20261215191500_signature_seating.sql` et `20261215193200_signature_live.sql` suivent celles de Pulse. Le [suivi interactif](docs/suivi.html#signature) détaille les fonctions intégrées et les validations encore ouvertes.

## Eventy 2.0 · Pulse

**Scanner** propose une visée plein écran, la lampe, le zoom, le contrôle en rafale et les cinq derniers résultats de la session. Choisissez le nombre à admettre dans les options avant de scanner un groupe fractionné. Par défaut, le prochain scan admet toutes les places restantes. La sortie concerne le groupe présent. Un badge peut être exigé pour la porte configurée. Cette règle se base sur le nom de porte déclaré par le contrôleur.

**Activité** regroupe le direct, le journal paginé, les statistiques et les alertes. Le radar montre les passages par porte. Le curseur Replay additionne les entrées et retranche les sorties enregistrées jusqu’à la minute sélectionnée. Les mouvements antérieurs au journal des portes peuvent manquer. Le nombre sur place est calculé d’après les billets actifs. L’estimation de fin extrapole les cinq dernières minutes et inclut les retours.

**Activité → Pulse** ouvre le tableau multi-événements, la radio, la télécommande [Eventy TV](https://eventy-axellmp4.netlify.app/tv), la configuration du widget et le partage avec la montre. Le [guide iPhone](docs/iphone.md#pulse) décrit leurs limites.

**Composition et calques** ajoute six textes ou symboles, une police importée, un dégradé et des particules. Les cinq dernières versions enregistrées de l’identité restent sur l’appareil. Les invités peuvent modifier une réponse en attente depuis leur reçu privé, retrouver leur placement et le programme après le contrôle, participer aux Awards et exporter une vidéo des photos approuvées selon le navigateur.

Le projet iPhone par défaut inclut le widget. Pour embarquer aussi la montre, générer le projet XcodeGen avec `Watch.yml` à la place de `project.yml` dans la configuration locale. La commande `xcodebuild -project Eventy.xcodeproj -target Eventy -configuration Debug build` utilise les SDK des appareils. Les profils de signature restent locaux. Il faut configurer le même domaine dans le widget et dans l’application si le portail change.

## Studio et organisation

Dans **Accueil**, touchez la couverture pour l’agrandir ou le bouton **+** pour ajouter un invité, dupliquer un événement ou réorganiser les cartes. **Modifier → Studio de l’événement** réunit les dix univers du site, les matières, la signature et les outils de mise en page. Les thèmes enregistrés restent sur l’appareil.

**Accueil → Organisation et équipe** donne accès aux passages en direct, à la liste d’attente, au budget, aux tables, à la modération et aux comptes d’équipe. Les visiteurs ont besoin de leur billet personnel pour participer. Le lien d’invitation seul permet de déposer une demande.

[Guide de l’équipe, de l’espace privé et des souvenirs](docs/iphone.md#organisation-et-équipe) · [Suivi des dix priorités](docs/suivi.html#evolution)

## Couvertures et invités

<p>
  <img src="docs/iphone/couvertures.jpg" width="39%" alt="La collection Cosmos et le réglage de la teinte">
  <img src="docs/iphone/profil.jpg" width="39%" alt="Profil de démonstration et badge VIP menthe">
</p>

[36 illustrations revisitées](docs/iphone/galerie.jpg) · [36 nouvelles illustrations](docs/iphone/galerie1.jpg) · [Suivre les 13 points du lot](docs/suivi.html#treize)

À la création comme à la modification, choisissez parmi 72 illustrations dans 12 collections, retrouvez vos favoris ou importez une photo, puis ajustez la teinte et le mouvement. Les réglages apparaissent aussi sur la page des invités. La fiche de saisie affiche les initiales et la progression. Le badge reste privé par défaut. Les six badges prédéfinis peuvent apparaître sur le billet avec l’option Catégories. Ils ne modifient aucun droit d’entrée.

Dans **Invités**, filtrez la liste par envoi, entrée ou absence avant d’exporter les fiches visibles en CSV. Les coordonnées sont facultatives. Dans **Réglages → SMS des billets**, personnalisez le message qui précède le lien. Chaque envoi reste manuel. Le site et le billet permettent d’ajouter la date au calendrier et d’ouvrir un itinéraire. Le QR personnel peut s’agrandir.

## Obtenir le lien de son événement

1. Dans **Événements**, créez ou modifiez une fiche. Touchez **Choisir la couverture**, puis **Personnaliser le site et le formulaire** pour le texte et les questions.
2. Activez **Publier l’événement** et **Ouvrir les demandes**, puis enregistrez.
3. Sur **Accueil → Invitations → Site des invités**, touchez **Copier le lien**, **Partager**, l’adresse pour ouvrir le site ou le QR pour le faire scanner.
4. Suivez les demandes dans **Invités → En attente** pour cet événement. Le QR d’inscription ouvre la page. Seul le billet personnel créé après acceptation donne accès à l’événement.

Chaque lien utilise le chemin `/i/<identifiant aléatoire>`. La page d’accueil du portail ne liste aucun événement. Toute personne ayant le lien peut consulter le lieu et le contenu du site publié. Fermer les demandes laisse la page visible. Dépublier, archiver ou atteindre la date de fin la rend indisponible.

## Transférer un billet

Dans la fiche d’un invité accepté, **Ouvrir sur un autre téléphone** crée un QR de transfert affiché pendant une minute. L’invité l’ouvre avec son appareil photo, puis présente le QR du billet à l’entrée. Le scanner distingue les deux codes. Le masquage du lien ne révoque pas le billet.

[Suivi des huit dernières fonctions](docs/suivi.html#huit) · [Guide iPhone](docs/iphone.md) · [Archives chiffrées](docs/developpement.md#archives-chiffrées)

## Personnaliser les billets

Sur iPhone, ouvrez **Événements → Créer ou Modifier → Personnaliser le billet**. Le studio propose 30 modèles horizontaux avec talon QR, 8 encres en plus de celle du modèle, 72 illustrations ou la couverture de l’événement. Réglez les angles, la mention commune, les reflets et l’intensité du relief. Enregistrez l’événement pour mettre à jour les billets actifs, sans changer les liens.

Sur le site du billet personnel, **Activer la 3D** permet de piloter le décor à l’inclinaison. Le glissement sur le paysage fonctionne aussi sans autoriser les capteurs. Le QR reste fixe. Les mouvements restent sur l’appareil.

Le catalogue partagé se trouve dans `apps/web/app/billet/TicketThemes.json`. Le projet XcodeGen l’embarque comme ressource. Conservez l’ordre des modèles et des encres, dont les indices sont enregistrés avec l’événement. Appliquez dans l’ordre les migrations jusqu’à `20261215173000_delta.sql` avant les mises à jour iOS et web.

Dans **Modifier → Studio de l’événement**, les 12 ambiances coordonnent la carte, le site et le billet. La carte géographique est facultative. Le programme et le point de rendez-vous deviennent visibles à toute personne disposant de l’invitation publiée.

Le souvenir web est lié au billet utilisé. Le serveur ne renvoie plus le QR, le nom de l’invité ni la photo personnelle après l’entrée. Le lien peut encore afficher le nom de l’événement, un décor du catalogue et l’heure du passage, y compris après la fin, tant que la fiche existe et que le billet reste utilisé et non révoqué.

**Accueil → Mode soirée** simplifie le contrôle. **Suivre sur l’écran verrouillé** démarre une activité en direct facultative. Seuls les totaux de places et l’heure d’actualisation apparaissent sur l’écran verrouillé et la Dynamic Island. Les mises à jour suivent les synchronisations d’Eventy au premier plan.

## Garder le billet hors ligne

Depuis un billet actif, ouvrez **Garder mon billet hors ligne → Préparer mon billet → Télécharger le billet PNG**. La copie gratuite est créée dans le navigateur. Elle reprend le décor, le QR personnel, les horaires, le lieu et le nombre de places. Le nom est facultatif. Toute personne disposant de cette copie peut la présenter. Gardez-la confidentielle.

Dans **Scanner**, utilisez la caméra ou **Lire un QR depuis Photos**. Une image nécessite une confirmation avant d’enregistrer le passage. Le contrôle se fait toujours en ligne. L’option **Masquer les noms** permet d’afficher le résultat sans identité.

## Avancement du 15 décembre 2026

Pour filtrer les travaux par phase et par état, ouvrir [le tableau de suivi](docs/suivi.html) dans un navigateur depuis le dépôt téléchargé. GitHub affiche le code source du fichier HTML.

| État | Périmètre |
|---|---|
| Fait | Installation iPhone, brouillon privé, duplication, tri, synthèse globale, halo pastel, introduction, site par événement, formulaire configurable, validation groupée, synchronisation en direct et déploiement GitHub sur Netlify Free. Verrouillage facultatif, vibrations, export, SMS et journal local intégrés. |
| En ligne | Billets avec consignes, calendrier complet et actualisation automatique. Conservation du journal des événements après nettoyage manuel. |
| Option payante | Protection des mots de passe compromis de Supabase désactivée sur le forfait gratuit. |
| Intégré sans essai complémentaire | Billet PNG, transfert, luminosité, lecture par photo, résultats, accessibilité, robustesse et confidentialité. Les essais physiques et la restauration hébergée n’ont pas été effectués sur cette version. |

## Essayer l’app iPhone

Avec Xcode 16 ou plus récent et XcodeGen sur Mac, ouvrir le projet comme suit.

```sh
cd apps/ios
xcodegen generate
open Eventy.xcodeproj
```

Choisir le schéma **Eventy**, un simulateur iPhone et **Run**. En configuration Debug, **Essayer la démonstration** utilise uniquement des données fictives en mémoire. Accepter Camille dans **Invités**, puis sélectionner son billet deux fois dans **Scanner** pour voir les deux résultats.

| Onglet | Fonctions disponibles |
|---|---|
| Accueil | Bandeau illustré, jauge des places attribuées, accès directs, graphique interactif sur 7 jours, 30 jours ou toute la période et activité récente |
| Événements | Création, modification, duplication en brouillon, tri, publication, clôture, archives et suppression |
| Invités | Recherche, tri par date, nom ou statut, filtres, ajout manuel, décision, QR, renouvellement, révocation et préparation d’un SMS |
| Scanner | Lecture QR avec VisionKit, saisie du lien en secours, validation atomique et refus d’un second passage |
| Activité | Historique récent de l’événement avec filtre sur les scans |

L’app utilise Supabase Auth et le trousseau iOS. Seul le compte désigné en base peut accéder aux opérations de gestion. Au premier plan, Realtime signale les nouvelles activités. Une lecture complète reste prévue toutes les 15 secondes et après chaque modification. Chaque scan interroge le serveur.

## Essayer l’invitation

Depuis la racine du dépôt avec Node.js 24 et npm, exécuter les commandes suivantes.

```sh
npm ci
DEMO_MODE=true npm run dev
```

Ouvrir [localhost:3000](http://localhost:3000), choisir **Répondre à l’invitation**, puis **Simuler la demande**. La démo fonctionne sans base et sans coordonnées réelles. Elle ne délivre aucun billet.

![Invitation fictive Nuit Bleue sur ordinateur](docs/invitation-1280.png)

## Avant une utilisation réelle

La version de développement comprend le serveur SQL, l’app SwiftUI et le portail Next.js. Le portail déjà hébergé utilise un compte PostgreSQL limité. L’adresse de base est préremplie dans l’app. L’envoi dans Messages reste manuel. Vérifier la caméra et Messages sur un iPhone physique, la confidentialité, les sauvegardes et la protection anti-abus avant ouverture aux invités.

## Contribuer

Créer une branche courte depuis `main` et décrire le parcours testé dans la pull request. Pour un changement d’accès, ajouter au moins un cas de refus et vérifier que le serveur impose la décision.
