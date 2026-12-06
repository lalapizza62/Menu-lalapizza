# GymRénov – Site vitrine + Espace client + Administration

Application PHP autonome (aucune base MySQL à créer : les données sont dans un fichier SQLite du dossier `data/`).

## Ce que contient le site

| Adresse | Pour qui | Contenu |
|---|---|---|
| `/` | Tout le monde | Site vitrine : méthode, formules et tarifs, réalisations (photos et vidéos), présentation de l'espace client, formulaire de devis |
| `/espace/` | Vos clients | Accueil avec la prochaine intervention, **planning** (calendrier + demandes de changement de date ou de prestation), **historique** avec comptes rendus et photos, **Mon matériel** (machines, numéros, numéros de série, programme à jour ou non), mot de passe |
| `/admin/` | Vous | Tableau de bord, planning (interventions ponctuelles ou récurrentes, par exemple tous les 15 jours), validation des demandes clients, fiches clients et matériel, catalogue de machines avec photos, textes / photos / vidéos du site, messages reçus |

## Installation sur IONOS (hébergement Web)

1. **Version PHP** : dans l'espace client IONOS → *Hébergement* → *PHP*, choisissez **PHP 8.1 ou plus récent**.
2. **Sous-domaine (conseillé)** : *Domaines & SSL* → votre domaine Fred et Vitres → *Ajouter un sous-domaine*, par exemple `gymrenov.votre-domaine.fr`, et faites-le pointer vers un nouveau dossier, par exemple `/gymrenov`.
   Vous pouvez aussi simplement envoyer le site dans un sous-dossier (`votre-domaine.fr/gymrenov`).
3. **Envoi des fichiers** : avec FileZilla (identifiants dans *Hébergement* → *SFTP & SSH*), envoyez **tout le contenu** du dossier `gymrenov` dans le dossier choisi, y compris les fichiers cachés `.htaccess` et `.user.ini`.
4. **Droits** : les dossiers `data/` et `uploads/` doivent être accessibles en écriture (clic droit → *Droits d'accès* → `755`, ou `775` si l'installation le demande).
5. **Mise en service** : ouvrez `https://votre-adresse/install.php`, vérifiez que tout est « OK », puis créez votre compte administrateur.
6. **SSL** : activez le certificat SSL gratuit du sous-domaine, puis dans `.htaccess`, retirez le `#` devant les 3 lignes « Force HTTPS ».
7. Par sécurité, supprimez ensuite `install.php` du serveur (il ne refait de toute façon rien une fois installé).

## Premiers pas

1. **Site vitrine** (`/admin/site.php`) : envoyez vos photos avant/après et vos montages vidéo. Le bouton « Fond d'accueil » met une vidéo ou une photo en fond du haut de la page ; « Image présentation » l'affiche à côté du texte de présentation. Tous les textes et tarifs sont modifiables.
2. **Clients** : créez le client (box), un mot de passe aléatoire est généré. Le bouton « Préparer l'e-mail au client » ouvre un e-mail prêt à envoyer avec ses identifiants. Le client devra choisir son propre mot de passe à la première connexion.
3. **Matériel** : dans la fiche client, ajoutez les machines par lots (par exemple 6 × Concept2 RowErg) ; elles sont numérotées automatiquement. Renseignez ensuite les numéros de série, l'interrupteur « Programme à jour », la version, l'état et une photo si besoin.
4. **Catalogue machines** : ajoutez des marques et modèles (Technogym, Matrix…) et une photo par modèle ; elle s'affichera chez tous les clients qui en ont un.
5. **Planning** : créez les interventions. Pour Portus, choisissez « Tous les 15 jours » et une date de fin : toutes les dates sont créées d'un coup, puis chacune reste modifiable une par une (avec l'option d'appliquer un changement aux suivantes).
6. **Compte rendu** : après le passage, ouvrez l'intervention, écrivez le compte rendu et vos observations, cochez les machines traitées et leur état, signalez les programmes mis à jour, ajoutez des photos depuis le téléphone, puis cliquez sur « Enregistrer et marquer réalisée ». Le client le voit aussitôt dans son historique.

## Demandes de modification des clients

Le client peut demander de changer **la date** ou **la prestation** d'une intervention à venir. L'intervention **ne change pas** tant que vous n'avez pas validé : la demande apparaît dans *Demandes* (et par e-mail si vous l'avez activé dans *Mon compte*). Si vous cliquez sur « Accepter et appliquer », la modification est faite et le client en est informé à sa prochaine connexion. Si vous cliquez sur « Refuser », rien ne change et le client voit votre réponse.

## Vidéos lourdes

`.user.ini` demande 256 Mo par fichier, mais certaines offres IONOS plafonnent plus bas (la limite réelle s'affiche sur la page *Site vitrine*). Pour un montage plus lourd, exportez-le en MP4 1080p (H.264) d'environ 1 à 2 minutes, ou envoyez-le par SFTP dans `uploads/galerie/` et ajoutez-le ensuite depuis l'administration.

## Sauvegarde

Toutes vos données sont dans `data/gymrenov.sqlite` et les fichiers envoyés sont dans `uploads/`. Téléchargez ces deux dossiers régulièrement par SFTP.

## Sécurité intégrée

- Mots de passe chiffrés (bcrypt)
- Protection CSRF sur tous les formulaires
- Blocage pendant 15 minutes après 8 tentatives de connexion ratées
- Dossiers `data/` et `inc/` inaccessibles depuis le web
- Aucun fichier envoyé ne peut être exécuté
- Chaque client ne voit que ses propres données
