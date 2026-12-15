# Nuit Bleue · La dernière place

> Scénario de conception fictif. La démo web couvre la demande et sa confirmation. Les décisions et le contrôle sont testés en base. Le mode démonstration de l’app permet d’accepter Camille et de simuler deux passages successifs.

<img src="invitation-375.png" width="290" alt="Invitation Nuit Bleue sur téléphone avec date, lieu et bouton de réponse">

**Samedi 19 juin, 18 h 10.** Il reste une place au Belvédère, à Paris. Camille reçoit le lien par message. Sur son téléphone, la date et le lieu sont visibles avant le formulaire. Elle donne son nom et son numéro. Une fois la demande reçue, l’écran affiche « En attente de validation ». Elle ne reçoit aucun QR.

**18 h 12.** Noé obtient le même lien et fait une demande. L’organisateur voit deux demandes et une place disponible. Le premier arrivé n’est pas automatiquement prioritaire. L’organisateur choisit Camille et confirme sa décision. Si un autre appareil tente d’accepter Noé au même instant, une seule transaction peut prendre la place. L’autre demande reste en attente.

**18 h 14.** Depuis la fiche de Camille, l’organisateur prépare un SMS contenant son lien de billet. Il confirme l’envoi dans Messages. Si l’envoi est annulé, la fiche ne doit pas indiquer « Envoyé ».

**20 h 30.** À l’entrée, le nom de l’événement reste visible au-dessus du viseur. La première lecture valide le billet de Camille. Une deuxième lecture affiche « Déjà utilisé ». Si le réseau coupe avant la réponse, l’écran indique « Vérification impossible » et invite à réessayer.

## Décisions proposées pour la première version

- Une demande par événement et par numéro normalisé. Les numéros partagés par plusieurs personnes nécessiteront une autre règle.
- Une place est réservée à l’acceptation. Les demandes en attente ne consomment aucune place.
- Les horaires sont affichés dans le fuseau de Paris. Les valeurs sont stockées avec fuseau dans PostgreSQL.
- Un seul passage par billet et aucune validation hors ligne. Définir la plage horaire du contrôle et les règles de réentrée avant toute utilisation réelle.
- Définir le sort d’une place déjà utilisée lors d’une révocation. Actuellement, la capacité compte les invités acceptés au moment de la décision.
