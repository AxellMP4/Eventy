# Eventy sur iPhone

Ces captures viennent d’un test de l’application SwiftUI sur un simulateur iPhone. Les données sont fictives et le QR de démonstration n’ouvre aucun accès réel.

## Piloter un événement

Les deux jauges mesurent le remplissage et les entrées. Touchez une jauge pour retrouver les fiches acceptées ou les scans. Le sélecteur au-dessus du graphique permet de comparer les inscriptions et les entrées sur les sept derniers jours. Faites glisser un doigt pour lire la valeur d’une journée.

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
