<img src="apps/web/app/apple-icon.png" width="92" alt="Aigle Eventy sur fond noir">

# Eventy

**Une invitation partageable, une décision privée.** Le visiteur fait sa demande sur le web. L’organisateur garde la main sur chaque billet depuis son iPhone.

[Découvrir le scénario Nuit Bleue](docs/nuit-bleue.md) · [Installer et tester](docs/developpement.md) · [Sécurité](SECURITY.md)

![Invitation fictive Nuit Bleue sur ordinateur](docs/invitation-1280.png)

## Essayer l’invitation

Depuis la racine du dépôt avec Node.js 24 et npm, exécuter les commandes suivantes dans un terminal macOS ou Linux.

```sh
npm ci
DEMO_MODE=true npm run dev
```

Ouvrir [localhost:3000](http://localhost:3000), choisir **Répondre à l’invitation**, puis **Simuler la demande**. La démo fonctionne sans base et sans coordonnées réelles. Elle ne délivre aucun billet.

## État du projet

| Composant | Disponible | À construire |
|---|---|---|
| [Portail Next.js](apps/web) | Invitation responsive, formulaire, validation serveur, confirmation, fermeture des demandes | Limitation de débit, personnalisation, lien de billet |
| [PostgreSQL et Supabase](supabase) | Migration, droits par organisateur, dédoublonnage, décision, jeton opaque, révocation, contrôle atomique et historique | Vérification sur Supabase, Auth, publication Realtime, renouvellement sécurisé |
| [App iPhone](apps/ios) | Projet XcodeGen, écran verrouillé et fiche de décision dans les aperçus SwiftUI | Connexion privée, gestion des événements, QR, caméra et partage Messages |
| [Tests](tests) | Sept scénarios PostgreSQL et trois parcours Chromium | Appareils physiques, VoiceOver, perte de réseau, reprise de session |

Version de développement uniquement. Aucun service Supabase distant ni envoi de SMS ne sont configurés. Ne pas utiliser avec de vrais invités.

## Contribuer

Créer une branche courte depuis `main` et décrire le parcours testé dans la pull request. Pour un changement d’accès, ajouter au moins un cas de refus et vérifier que le serveur impose la décision.
