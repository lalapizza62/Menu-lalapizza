# GymRénov – Site vitrine + Espace client + Administration

Application PHP autonome (aucune base MySQL à créer : les données sont dans un fichier SQLite du dossier `data/`).

## Ce que contient le site

| Adresse | Pour qui | Contenu |
|---|---|---|
| `/` | Tout le monde | Site vitrine : méthode, formules et tarifs, réalisations (photos et vidéos), présentation de l'espace client, formulaire de devis |
| `/espace/` | Vos clients | Accueil avec la prochaine intervention, **planning** (calendrier + demandes de changement de date ou de prestation), **historique** avec comptes rendus et photos, **Mon matériel** (machines, numéros, numéros de série, programme à jour ou non), **Mes documents** (devis et rapports PDF), mot de passe |
| `/admin/` | Vous | Tableau de bord, planning (interventions ponctuelles ou récurrentes, par exemple tous les 15 jours), validation des demandes clients, fiches clients et matériel, catalogue de machines avec photos, textes / photos / vidéos du site, messages reçus |
| `/admin/app.php` | Vous | **Devis & intervention** : l'appli GymRénov (Client, Devis, Intervention, Envoi) avec Qonto, reliée au planning, au matériel et à l'espace client |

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
5. **Planning** : créez les interventions. Pour une série, cochez les **jours possibles** chez le client (ex. *Sam* pour Portus) : chaque date est calée sur le samedi le plus proche, même « tous les mois ». Plusieurs jours cochés = le plus proche d'entre eux ; aucun = n'importe quel jour. Les jours d'une série existante se changent dans « Séries récurrentes en cours » → *Jours possibles*. Pour Portus, choisissez « Tous les 15 jours » et une date de fin : toutes les dates sont créées d'un coup, puis chacune reste modifiable une par une (avec l'option d'appliquer un changement aux suivantes).
6. **Compte rendu** : après le passage, ouvrez l'intervention, écrivez le compte rendu et vos observations, cochez les machines traitées et leur état, signalez les programmes mis à jour, ajoutez des photos depuis le téléphone, puis cliquez sur « Enregistrer et marquer réalisée ». Le client le voit aussitôt dans son historique.

## Mettre à jour un site déjà installé

Envoyez par SFTP tous les fichiers du dossier `gymrenov` **sauf les dossiers `data/` et `uploads/`** (ils contiennent vos données et vos photos : ne les écrasez jamais). La base se met à jour toute seule à la première page ouverte.

## Devis & intervention (l'appli intégrée)

Menu **Devis & intervention** (`/admin/app.php`) : ce sont les 4 étapes de l'appli GymRénov, avec les mêmes tarifs, remises, options box, PDF et boutons Qonto. La différence : tout est enregistré sur le site.

- **Client** : la liste « Mes clients » est celle de l'administration. Un nouveau client tapé ici apparaît aussitôt dans *Clients* (sans accès à l'espace client tant que vous ne lui créez pas de mot de passe dans sa fiche).
- **Devis** : « Télécharger le devis PDF » le met aussi dans l'espace du client (case à décocher si vous ne voulez pas).
- **Intervention** : choisissez l'intervention du planning (par défaut celle prévue ce jour-là). Si le client a du matériel dans sa fiche, les fiches par machine sont déjà prêtes. « Enregistrer l'intervention » : l'intervention passe en *Réalisée*, l'état de chaque machine est mis à jour dans son matériel, le compte rendu, les travaux cochés, les photos et le rapport PDF apparaissent dans l'historique et les documents du client.
- **Envoi** : devis et factures Qonto comme avant.

Depuis une intervention du planning, le bouton « Fiches d'intervention dans l'appli » ouvre directement la bonne fiche.

## Appli iPhone GymRénov (Xcode) synchronisée avec le site

Ton appli iPhone et le site partagent les mêmes **clients**, **machines** et **interventions**, dans les deux sens.

1. Sur le site (ordinateur ou téléphone) : **Administration → Appli iPhone → Générer le code de connexion**.
2. Dans l'appli : **Accueil → Site GymRénov** (ou Identité ⚙︎ → Synchronisation avec le site). Colle l'**adresse du site** et le **code**, puis **Connecter**.
3. C'est tout : l'appli reste connectée (code gardé dans le trousseau de l'iPhone) et se synchronise à l'ouverture, après chaque modification et chaque minute. Le voyant de l'accueil indique « SITE À JOUR ».

- Premier branchement : les clients qui existent des deux côtés avec le même nom sont rapprochés, pas doublés.
- Si une même fiche est modifiée des deux côtés, la modification la plus récente gagne.
- Une intervention annulée sur le site disparaît de l'appli. Une suppression dans l'appli supprime aussi sur le site.
- Devis, factures Qonto, contrats et inventaires restent dans l'appli (la clé Qonto de l'appli reste dans le téléphone). Une **sauvegarde complète** de l'appli est envoyée chaque jour sur le site. Les 20 dernières sont téléchargeables dans Administration → Appli iPhone.
- Le site doit être en **https** (certificat SSL IONOS activé). Sinon l'iPhone refuse la connexion.

## Changer les images du site public

Va dans **Administration → Site vitrine → « Images du site, section par section »**. Chaque endroit du site a sa carte :
- **Accueil :**
  - le logo
  - le fond (photo ou vidéo)
  - l'image ronde à droite du titre, à la place du rameur dessiné
- **Présentation :**
  - une photo par étape de la méthode
  - la grande image « Un parc machine qui tourne… », à la place du vélo dessiné
- **Formules et tarifs :**
  - une photo par formule
  - un bandeau au-dessus de la grille de prix
- **Espace client et contact :**
  - l'image de l'espace client, à la place de la maquette
  - une photo dans la partie contact

Sur chaque carte :
- **Ajouter / Changer** : envoie une photo depuis le téléphone ou l'ordinateur.
- **… ou choisir dans la galerie** : reprend une photo déjà envoyée.
- **Voir** : ouvre le site à cet endroit.
- **Rétablir** : remet l'illustration d'origine.

Les photos des **Réalisations** se gèrent juste en dessous, dans la **Galerie**.

## Exporter en PDF ou en image

Un bouton **PDF / image** est disponible :
- **Matériel :** dans la fiche client (admin) et dans « Mon matériel » (espace client).
- **Historique :** dans la fiche client (admin) et dans « Historique » (espace client). Tu peux exporter tout l'historique, une année ou un seul passage.
- **Calendrier :** dans le Planning (admin : tous les clients ou un client filtré, espace client : son planning). L'export se fait mois par mois.

La page d'export montre la mise en page au format A4. Choisis ensuite **Télécharger en PDF** (plusieurs pages, numérotées) ou **Télécharger en image** (PNG). Sur iPhone, la feuille de partage s'ouvre : « Enregistrer l'image », « Enregistrer dans Fichiers », Mail, WhatsApp…

## Qonto (clé API)

1. Sur ordinateur, connectez-vous à Qonto (app.qonto.com) avec le compte propriétaire.
2. **Paramètres** → **Intégrations et partenaires** → **Clé API** (l'intitulé peut légèrement varier).
3. Copiez l'**identifiant** (login de l'organisation) et la **clé secrète**.
4. Sur le site : **Administration → Qonto**, collez-les, enregistrez puis cliquez sur **Tester la connexion** (le nom de la société et l'IBAN doivent s'afficher).

La clé reste sur le serveur, dans `data/` (inaccessible depuis le web). L'hébergement doit avoir l'extension PHP **cURL** (activée par défaut chez IONOS).

## Reprendre les fiches de l'ancienne appli

Dans l'ancienne appli (claude.ai), étape **Client** → **Exporter mes fiches vers le site** : un fichier `.json` est téléchargé. Sur le site : **Administration → Qonto → Reprendre les fiches de l'ancienne appli**, choisissez ce fichier. Les clients de même nom sont complétés sans rien écraser.

## Sur le téléphone, comme une appli

- **iPhone (Safari)** : ouvrez `https://votre-adresse/admin/app.php`, connectez-vous, bouton **Partager** → **Sur l'écran d'accueil**. L'icône « GymRénov Pro » s'ouvre en plein écran.
- **Android (Chrome)** : même adresse, menu **⋮** → **Installer l'application** (ou « Ajouter à l'écran d'accueil »).
- Vos clients peuvent faire de même avec `https://votre-adresse/espace/` (icône « GymRénov »).

## Demandes de modification des clients

Le client peut demander de changer **la date** ou **la prestation** d'une intervention à venir. L'intervention **ne change pas** tant que vous n'avez pas validé : la demande apparaît dans *Demandes* (et par e-mail si vous l'avez activé dans *Mon compte*). Si vous cliquez sur « Accepter et appliquer », la modification est faite et le client en est informé à sa prochaine connexion. Si vous cliquez sur « Refuser », rien ne change et le client voit votre réponse.

## Vidéos lourdes

`.user.ini` demande 256 Mo par fichier, mais certaines offres IONOS plafonnent plus bas (la limite réelle s'affiche sur la page *Site vitrine*). Pour un montage plus lourd, exportez-le en MP4 1080p (H.264) d'environ 1 à 2 minutes, ou envoyez-le par SFTP dans `uploads/galerie/` et ajoutez-le ensuite depuis l'administration.

## Sauvegarde

Toutes vos données sont dans `data/` (base `gymrenov.sqlite` et PDF dans `data/docs/`) et les photos dans `uploads/`. Téléchargez ces deux dossiers régulièrement par SFTP.

## Sécurité intégrée

- Mots de passe chiffrés (bcrypt)
- Protection CSRF sur tous les formulaires
- Blocage pendant 15 minutes après 8 tentatives de connexion ratées
- Dossiers `data/` et `inc/` inaccessibles depuis le web
- Aucun fichier envoyé ne peut être exécuté
- Chaque client ne voit que ses propres données

## Disponibilités, agenda du téléphone et rendez-vous clients (v2.5)

- **Planning (admin)** : la carte « Mes indisponibilités » permet de bloquer des jours ou des demi-journées (congés, autre chantier). En planifiant, le site prévient si le créneau est déjà pris.
- **Rendez-vous de l'iPhone** : l'appli 5.1 envoie au site, à chaque synchro, les créneaux occupés de tes autres calendriers (Fred et Vitres, perso, Google Agenda ajouté sur l'iPhone). Les clients ne voient jamais leur titre, seulement « complet ».
- **Google Agenda / Gmail** : Administration → Appli iPhone → « Mon planning sur le téléphone ». Copie le lien d'abonnement, puis sur calendar.google.com → Autres agendas → + → À partir de l'URL. Toutes les interventions GymRénov s'y affichent et se mettent à jour toutes seules.
- **Espace client** : dans « Mon planning », chaque jour indique Libre, Matin libre, Aprèm libre, Complet ou Fermé. Le client choisit un jour libre et un créneau (matin, après-midi ou journée entière). La demande arrive dans **Demandes** : « Confirmer » l'ajoute au planning, et donc à l'iPhone et à Google.
- Jours fermés (ex. dimanche) et durée d'une intervention : Appli iPhone → même carte.
- Horaires utilisés : matin 8 h – 12 h 30, après-midi 12 h 30 – 19 h.

## Fred et Vitres ⇄ GymRénov : un seul planning (v2.6)

Administration → Appli iPhone → carte **« Fred et Vitres ⇄ GymRénov »**.

- **Fred et Vitres → GymRénov** : colle le lien d'agenda du planning Fred et Vitres (.ics ou JSON). Le site le relit toutes les 10 minutes : chaque rendez-vous Fred et Vitres rend le créneau « complet » pour les clients GymRénov, apparaît au planning (pastille turquoise) et déclenche l'alerte de conflit quand tu planifies.
- **GymRénov → Fred et Vitres** : copie le lien `api/occupe.php?k=…` et colle-le dans le planning Fred et Vitres avec le connecteur `fred-et-vitres-connecteur/gymrenov-occupe.php` (mode d'emploi dans son README). Les interventions, jours bloqués et demandes en attente de GymRénov y bloquent alors les dates.
- Les rendez-vous qui reviennent de l'autre planning sont ignorés : pas de boucle ni de doublon.
