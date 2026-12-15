<img src="apps/web/app/apple-icon.png" width="92" alt="Aigle Eventy sur fond noir">

# Eventy

**Une invitation partageable, une décision privée.** Le visiteur fait sa demande sur le web. L’organisateur garde la main sur chaque billet depuis son iPhone.

[Galerie iPhone](docs/iphone.md) · [Scénario Nuit Bleue](docs/nuit-bleue.md) · [Installation](docs/developpement.md) · [Sécurité](SECURITY.md)

<p>
  <img src="docs/iphone/accueil.png" width="31%" alt="Vue d’ensemble et jauges">
  <img src="docs/iphone/evenements.png" width="31%" alt="Événements">
  <img src="docs/iphone/invites.png" width="31%" alt="Gestion des invités">
</p>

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
| Accueil | Bandeau illustré, jauges animées, graphique interactif sur sept jours et activité récente |
| Événements | Création, modification, brouillon, publication, clôture, archives et suppression |
| Invités | Recherche, filtres, ajout manuel, décision, QR, renouvellement, révocation et préparation d’un SMS |
| Scanner | Lecture QR avec VisionKit, saisie du lien en secours, validation atomique et refus d’un second passage |
| Activité | Historique récent de l’événement avec filtre sur les scans |

L’app utilise Supabase Auth et le trousseau iOS. Seul le compte désigné en base peut accéder aux opérations de gestion. En mode connecté, l’affichage est actualisé toutes les 15 secondes au premier plan et après une modification. Chaque scan interroge le serveur.

## Essayer l’invitation

Depuis la racine du dépôt avec Node.js 24 et npm, exécuter les commandes suivantes.

```sh
npm ci
DEMO_MODE=true npm run dev
```

Ouvrir [localhost:3000](http://localhost:3000), choisir **Répondre à l’invitation**, puis **Simuler la demande**. La démo fonctionne sans base et sans coordonnées réelles. Elle ne délivre aucun billet.

![Invitation fictive Nuit Bleue sur ordinateur](docs/invitation-1280.png)

## Avant une utilisation réelle

La version de développement comprend le serveur SQL, l’app SwiftUI et le portail Next.js. Pour partager de vrais liens, il faut héberger le portail avec son compte PostgreSQL limité, puis saisir son URL HTTPS dans les réglages de l’app. L’envoi dans Messages reste manuel. Vérifier la caméra et Messages sur un iPhone physique, la confidentialité, les sauvegardes et la protection anti-abus avant ouverture aux invités.

## Contribuer

Créer une branche courte depuis `main` et décrire le parcours testé dans la pull request. Pour un changement d’accès, ajouter au moins un cas de refus et vérifier que le serveur impose la décision.
