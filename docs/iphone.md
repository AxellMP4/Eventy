# Eventy sur iPhone

Ces captures viennent d’un test de l’application SwiftUI sur un simulateur iPhone. Les données sont fictives et le QR de démonstration n’ouvre aucun accès réel.

## Ouvrir Eventy

Le logo 🦅 sur fond noir est entouré d’un halo pastel. Au lancement, un toucher permet de passer la diffusion de couleurs. L’option iOS **Réduire les animations** remplace l’effet par un bref fondu. Le retour depuis Messages ou une autre app ne relance pas l’introduction si Eventy est toujours en mémoire.

| Maintenir le doigt sur… | Actions proposées |
|---|---|
| L’icône Eventy | Scanner, consulter les demandes en attente, créer un événement ou retrouver les derniers scans après connexion |
| Le bandeau d’accueil | Modifier l’événement, consulter les demandes ou les scans |
| Une carte d’événement | Prévisualiser, ouvrir, afficher les invités, scanner si le contrôle est ouvert, modifier ou dupliquer |
| Une ligne d’invité | Prévisualiser la fiche, l’ouvrir, retrouver l’événement, filtrer par statut ou consulter les scans de l’événement |
| Le graphique | Choisir les inscriptions ou entrées et la période |

Les retours haptiques ajoutés par Eventy peuvent être désactivés dans **Réglages → Interactions**. Les menus système suivent les réglages d’iOS.

<img src="iphone/raccourcis.png" width="300" alt="Aperçu de la carte Nuit Bleue et actions accessibles par appui prolongé">

## Piloter un événement

Les deux jauges mesurent le remplissage et les entrées. Touchez une jauge pour retrouver les fiches acceptées ou les scans. Choisissez les inscriptions ou les entrées, puis la période de 7 jours, 30 jours ou la totalité de l’historique disponible. Faites glisser un doigt pour lire une valeur. Au-delà de 60 jours, chaque point regroupe plusieurs journées. Les compteurs reposent sur les fiches présentes et les billets actifs ou utilisés encore associés à ces fiches.

Pour préparer une nouvelle date, ouvrez le menu **…** de la carte dans **Événements**, puis **Dupliquer**. Vérifiez les horaires avant d’enregistrer. La copie reprend le lieu, la durée et la capacité, avec un nouveau lien. Elle démarre sans invité, billet ni date limite personnalisée. La publication et les demandes restent désactivées par défaut.

| Vue d’ensemble | Événements | Activité |
|---|---|---|
| ![Tableau de bord et graphique](iphone/accueil.png) | ![Cartes des événements](iphone/evenements.png) | ![Journal d’activité](iphone/activite.png) |

## De la demande au billet

L’organisateur ouvre la liste des invités puis valide la demande de Camille. Le badge des demandes en attente passe de deux à une. Le QR apparaît sur sa fiche après acceptation.

| Invités | Billet personnel |
|---|---|
| <img src="iphone/invites.png" width="320" alt="Demandes et invités"> | <img src="iphone/billet.png" width="320" alt="Fiche acceptée et QR de démonstration"> |

## À l’entrée

Le simulateur fournit le même code deux fois. L’app affiche le premier passage puis signale le doublon avec l’heure de la première entrée. Sur un iPhone compatible, le code vient du viseur de la caméra. En mode connecté, chaque contrôle exige une réponse du serveur.

| Premier passage | Seconde lecture |
|---|---|
| <img src="iphone/entree.png" width="320" alt="Accès autorisé"> | <img src="iphone/doublon.png" width="320" alt="Déjà utilisé"> |
