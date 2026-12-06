# Version 5.1 : disponibilités partagées avec le site

- À chaque synchro, l'appli envoie au site les créneaux **occupés** des autres calendriers de l'iPhone : Fred et Vitres, perso, et Google Agenda s'il est ajouté dans Réglages → Calendrier → Comptes.
  - Ne sont pas envoyés : le calendrier GymRénov lui-même, les anniversaires, les abonnements (jours fériés…) et les événements marqués « Disponible ».
- Le site s'en sert pour t'avertir d'un conflit quand tu planifies, et pour afficher aux clients les jours libres, à demi libres ou complets.
- Les clients voient seulement « complet », jamais le titre de tes rendez-vous.
- L'accès au calendrier doit être autorisé (Accueil → Calendrier iPhone).

# Version 5.0 : synchronisée avec le site, nouveau look

- **Synchronisation avec le site GymRénov** (nouveau fichier `SiteSync.swift`). Les clients, les machines et les interventions sont partagés avec l'administration du site, dans les deux sens. Le planning du site arrive dans l'appli, y compris les séries (ex. Portus le samedi).
  - À connecter une seule fois : Accueil → « Site GymRénov ». On y colle l'adresse du site et le code généré dans Administration → Appli iPhone.
  - Le code reste dans le trousseau, à côté de la clé Qonto.
  - Synchro à l'ouverture, après chaque modification et toutes les minutes. Un voyant sur l'accueil indique si le site est à jour.
  - Sauvegarde complète (devis, factures, contrats, inventaires, photos d'étiquettes) envoyée chaque jour sur le site.
- **Design aligné sur le site** :
  - fond anthracite quadrillé avec halo orange
  - boutons en dégradé orange lumineux
  - titres condensés en capitales avec barre orange
  - afficheurs LCD en chiffres façon moniteur
  - mêmes teintes exactes que le site (#0B0C0E, #FF6A2E → #E4501B, LCD #C7D0C0)
- Toutes les rubriques sont conservées : Qonto, devis, factures, vitres, contrats, floor, inventaires, pièces détachées et calendrier iPhone.

# GymRénov — projet Xcode personnel

Application iPhone/iPad en français, iOS 17 ou supérieur. Aucun compte : les fiches clients restent sur l'appareil ; l'annuaire nécessite Internet et les liens produits ouvrent Safari. Le logo GymRénov fourni est affiché dans l'accueil ; une version carrée du disque et de la flèche sert d'icône iPhone. Les couleurs de l'interface sont orange et anthracite.

## Design choisi

Le modèle **Énergie orange** est appliqué : accueil orange avec logo sur fond blanc, résumé et prochaine intervention sur panneau anthracite, boutons orange, autres listes en mode sombre. Le fichier `Apercu-GymRenov.png` est une maquette illustrative avec des clients fictifs, pas une capture d'un iPhone en fonctionnement.

## Ouvrir et installer

1. Décompresser l'archive et ouvrir `GymRenov.xcodeproj` sur un Mac avec Xcode récent.
2. Sélectionner la cible **GymRenov**, onglet **Signing & Capabilities**, puis choisir son équipe Apple. Le nom affiché sur l'iPhone est **GymRénov**.
3. Si l'identifiant `fr.fredetvitres.gymrenov` est déjà utilisé, le remplacer par un identifiant personnel unique.
4. Choisir son iPhone ou un simulateur et cliquer sur **Run** (▶). Pour installer sur iPhone, faire confiance au profil développeur si iOS le demande.

## Contenu

- Barre Rogue : nettoyage, désinfection, protection et démontage d'un manchon à circlips **seulement si le modèle correspond au guide officiel**.
- Concept2 : RowErg/Model D-E, SkiErg 2, BikeErg ; chaque fiche donne l'outillage à préparer selon le modèle et l'intervention.
- **Entretien ergos en vidéo** : nouvelle rubrique accessible depuis l'accueil et l'onglet Technique. Les vidéos sont séparées en Rameur, BikeErg, SkiErg et AssaultBike, avec titre français, titre d'origine, explication de l'intervention, filtres Entretien/Remplacement/Réglage/Montage/Transport et lien direct vers la vidéo. Le catalogue comprend 27 vidéos Concept2 vérifiées sur les pages d'assistance officielles et 3 vidéos d'entretien AssaultBike, plus les guides complémentaires pour les chaînes et le boîtier de pédalier.
- Rogue Echo Bike, AssaultBike Classic et Pro X.
- Wall ball Rogue : diagnostic, nettoyage et méthode d'atelier pour une couture localement ouverte sur enveloppe intacte. Vérifier la garantie avant réparation ; une déchirure, une fuite de garniture ou un poids anormal demandent un avis du fabricant et une mise hors service.
- Checklists de procédures techniques, compte rendu et historique local ; liens vers notices constructeur et matériel.
- **Suivi du floor** depuis l’accueil : choix de la période (toutes les 2 à 4 semaines, mensuelle ou mois 1/2/3), cases à cocher enregistrées automatiquement, client, date, numéros des 4 ergomètres, durée, anomalies et remarques.
- **Comptes rendus floor** conservés sur l’iPhone et inclus dans les nouvelles sauvegardes JSON, consultables dans l’historique, puis partageables en texte via la feuille iOS (WhatsApp, Messages, Mail, selon les apps installées) ou en PDF. Le partage demande toujours une action de ta part ; rien n’est envoyé automatiquement.
- **Listes envoyées par une box ou une salle** : depuis la fiche du client, importer un PDF, CSV, TXT ou une photo. Choisir la période (ergomètres, tour mensuel ou mois 1, 2 ou 3), vérifier et corriger les tâches extraites, puis les enregistrer comme cases à cocher pour cette salle. La période apparaît dans le suivi et le compte rendu. Les comptes rendus peuvent être partagés et sont inclus dans les sauvegardes JSON. Pour un fichier Excel, l’exporter en CSV ou PDF avant l’import.
- **Clients** : sections distinctes Box de CrossFit, Salles de musculation et Autres établissements ; recherche par nom/adresse, contact et notes.
- **Recherche en ligne** dans Établissements : saisis le nom de la box ou de la salle et sa ville. La recherche se lance après la saisie via Apple Plans, puis OpenStreetMap si nécessaire. Chaque résultat affiche un bouton Ajouter qui crée la fiche client et l'ouvre dans GymRenov ; une box déjà enregistrée ouvre sa fiche existante. La catégorie « Salle de musculation » propose les enseignes l'Orange bleue, Fitness Park, Basic-Fit et Keepcool. Connexion Internet nécessaire. Une box trouvée ne constitue pas une preuve d'affiliation CrossFit : vérifie-la sur l'annuaire officiel. Les données complémentaires OpenStreetMap sont créditées © contributeurs OpenStreetMap, ODbL : https://www.openstreetmap.org/copyright.
- **Sélection hors ligne CrossFit** dans Établissements : 22 box du Nord et du Pas-de-Calais consultables sans Internet. Si un nom n'y figure pas, la recherche en ligne avec le nom prérempli permet de l'ajouter directement depuis un résultat. La sélection ne couvre pas toutes les affiliées du site CrossFit : https://www.crossfit.com/gyms/france. Sans accès autorisé à l'annuaire complet, la recherche Apple Plans et OpenStreetMap ne peut pas garantir de retrouver toute affiliée.
- **Photos fabricant** dans Technique : RowErg/Model D, Model E, SkiErg 2 et BikeErg affichent leur photo de référence Concept2 ; les autres fiches demandent un aperçu depuis la page officielle Rogue ou Assault et proposent toujours le lien d'origine. Les produits précisément nommés dans « Produits » ont aussi leur aperçu ; les fournitures génériques restent sans photo de marque. Internet est requis et certains fabricants peuvent bloquer les aperçus ; le bouton vers le fabricant reste alors disponible. L'exemple de barre Ohio et l'Echo Bike V3 ne remplacent pas l'identification du modèle du client.
- **Inventaire détaillé par box ou salle** : bouton dédié depuis la fiche client. Chaque rameur, SkiErg, BikeErg ou autre ergo a sa fiche propre, son modèle et son numéro de série. Le parcours d’entretien sépare les actions/contrôles principaux et secondaires, permet de cocher les travaux effectués et de noter le produit ou le résultat. Le compte rendu PDF identifie le matériel et le numéro de série sur chaque action.
- **Comptage des équipements CrossFit** : barres d’haltérophilie 15 et 20 kg ; wall balls avec tailles en kg et variantes en lb, plus ajout de poids libre ; disques par taille standard de 0,5 à 25 kg ; racks, rig/armature, barres de traction suspendues et cibles de wall ball. Chaque ligne garde quantité, nombre défectueux, détail des défauts et cases de contrôle (ancrages, serrages, fissures, stabilité, coutures, usure, etc.).
- **PDF inventaire** : tableau imprimable en paysage avec quantités sans défaut déclaré, éléments à surveiller, éléments défectueux, défauts, contrôles cochés et actions d’entretien par numéro de série. Le menu de partage iPhone/iPad permet l’impression, Mail, WhatsApp ou toute app disponible. Les inventaires sont inclus dans les sauvegardes JSON.
- **Compatibilité iPad** : le projet est configuré en application universelle iPhone et iPad (famille d’appareils 1 et 2, orientations iPad portrait et paysage).
- **Tarifs depuis la fiche machine** : les lignes de la grille correspondant au modèle apparaissent dans la fiche de l'appareil. Chaque prix peut être modifié ou supprimé ; une ligne peut remplir directement un devis associé au client de la salle. La grille complète reste accessible pour ajouter d'autres prestations. Le devis garde son prix propre, même si la grille générale est ensuite modifiée.
- **Deux écrans intégrés** : depuis **Accueil > Box & salles > client > machine**, la fiche affiche les onglets Fiche, Entretien, Tarif et Documents, avec les actions scanner l'étiquette, modifier et supprimer. Depuis **Accueil > Grille tarifaire**, les filtres par famille, les prix en euros et l'ajout, la modification et la suppression des lignes sont accessibles. Les tarifs des machines correspondent à la marque et au modèle de la fiche ; ils peuvent remplir un devis pour le client concerné.
- **Tableau des ergos par box ou salle** : choisir individuellement chaque rameur, SkiErg, vélo, tapis de course ou StrengthErg dans un catalogue Concept2, Rogue et Assault Fitness ; saisir librement un autre modèle ou l'ajouter au catalogue réutilisable sur cet iPhone sans modifier le code. Chaque appareil possède sa référence produit, son numéro de série et un état vert **OK**, orange **À surveiller**, ou rouge **Pas OK / Pièce à changer**. Les autres équipements peuvent utiliser le même suivi. Les anciennes fiches restent lisibles ; un groupe de plusieurs ergos peut être séparé en fiches individuelles sans effacer sa première fiche. Les modèles personnalisés restent enregistrés sur cet iPhone et sont inclus dans les nouvelles sauvegardes JSON.
- **Étiquette photographiée** : depuis la fiche d'une machine, prendre une photo ou la choisir dans la photothèque. La lecture locale du texte tente de compléter numéro de série, référence et modèle ; relire les valeurs proposées. L'image compressée reste dans la fiche de la machine et est incluse dans les nouvelles sauvegardes JSON. Les photos prises sur le téléphone ne sont pas envoyées à un serveur par cette fonction. Permission caméra demandée à la première prise de vue.
- **Scan directement depuis le client** : boutons « Scanner l’étiquette » dans la fiche d’une box ou d’une salle, aussi bien pour les ergos que pour les machines de musculation. Une machine à poulies, une presse ou un autre appareil peut être classé, photographié et enregistré dans l’inventaire du client, avec une fiche individuelle. La lecture automatique suggère la marque, le type et les codes visibles lorsqu’ils sont lisibles ; le contrôle humain reste nécessaire.
- **Résultat du scan** : après la photo, la fiche affiche aussitôt le nom, la marque, le modèle, la référence et le numéro de série détectés. La lecture reconnaît aussi les codes-barres et QR imprimés sur la plaque. Le panneau « Fiche de l’appareil » regroupe points de contrôle et accès au guide de console ; les documents officiels correspondants suivent juste en dessous. Pour RowErg, SkiErg 2 et BikeErg, des liens directs ouvrent la notice et la fiche technique PDF du fabricant. Pour les autres marques et modèles, l’application propose les portails constructeur et une recherche ciblée, puis laisse enregistrer un lien de notice vérifié. Si la référence ne permet pas d’identifier exactement le modèle, l’application le signale et demande confirmation : aucune notice précise ne peut être garantie à partir de n’importe quel code-barres ou numéro de série.
- **Scanner en solo** : depuis Accueil, photographier l’étiquette d’un ergo ou d’une machine de musculation même sans client. La fiche et sa photo restent dans un inventaire indépendant ; « Attribuer à un client » les transfère ensuite vers une box ou une salle existante sans perdre les données.
- **Carte GymRenov** : dans Accueil > Identité > Ma carte et mon QR code, modifier le nom, le téléphone, l’email, Instagram et la ville. Afficher le QR code sur le téléphone pour proposer la fiche contact au scan, ou partager l’image du QR code et le fichier .vcf. Vérifier les coordonnées avant le premier partage.
- **Grille tarifaire** : accès depuis Accueil, avec une ligne modifiable par modèle d’ergo et type de prestation, des pièces et interventions détaillées, les machines de musculation, les barres, les dalles et accessoires. La main-d’œuvre HT et le coût des pièces HT sont séparés ; 0 € sur les lignes de pièces signifie « à chiffrer ». Les prix de départ sont des **propositions internes à ajuster**, pas des prix officiels de fabricant ni des relevés exhaustifs de concurrents. Ajoute tes propres prestations avec « + ». La grille est incluse dans la sauvegarde JSON et préservée lors de l’import d’anciennes sauvegardes sans grille.
- **Prix de nettoyage adaptés au matériel** : les 20 ergos du catalogue ont désormais chacun un prix indicatif de nettoyage courant et un prix d’entretien approfondi. Les montants de départ sont plus bas pour les ergos simples, différents pour les rameurs, SkiErg, vélos et tapis, et ajustables ligne par ligne. Les barres passent à 12 € HT (technique), 14 € HT (olympique / force) ou 16 € HT (trap) pour le brossage. Les anciens tarifs de départ encore à 24 €, 75 €, 18 €, 15 € ou 20 € sont actualisés une seule fois ; les montants personnels déjà modifiés à une autre valeur restent conservés.
- **Wall balls, racks et rigs** : le nettoyage de départ d’un wall ball est à 5 € HT par ballon. Le rack individuel est à 12 € HT ; un rig collectif est indiqué « sur devis » selon la taille et le nombre de postes. Lors de la première ouverture après mise à jour, l’ancienne ligne commune « Rig et rack » au tarif de départ devient une ligne rig à chiffrer, et une ligne rack individuel est ajoutée. Une ligne commune dont le montant avait été personnalisé reste conservée ; ses suppressions restent respectées.
- **Suppression des ajouts** : dans la grille, ouvre un tarif et utilise « Supprimer ce tarif », ou glisse sa ligne vers la gauche ; une confirmation évite une suppression involontaire. Dans la proposition client, « Retirer cette ligne » enlève immédiatement une prestation du brouillon. Dans la fiche d’un équipement, « Gérer mes modèles ajoutés » permet de supprimer un modèle personnel du catalogue sans effacer les machines déjà enregistrées. Les pièces de contrôle et les tâches ajoutées ont chacune un bouton de retrait ; une machine scannée en solo peut aussi être supprimée depuis sa fiche ou sa ligne d’inventaire.
- **Proposition pour un client** : depuis la grille ou la fiche du client, sélectionner des prestations, ajuster quantité et prix de main-d’œuvre / pièces en euros HT pour cette proposition seulement, puis vérifier le total HT, la TVA et le TTC. Renseigner l’adresse de GymRenov et le SIRET avant la première génération ; l’adresse du client vient de sa fiche. L’application crée un PDF avec la référence, la date et la durée de validité, l’affiche pour relecture puis ouvre le partage iOS (Mail, Messages ou autre application installée). Aucun envoi n’a lieu sans confirmation de l’utilisateur. Le taux de TVA proposé est 20 % et reste modifiable : contrôler le taux adapté à la prestation. Il s’agit d’une proposition de prix, pas d’une facture ni d’une garantie de conformité à toutes les situations contractuelles. Les PDF générés doivent être partagés ou enregistrés par l’utilisateur ; ils ne sont pas conservés dans un historique de devis dans l’application.
- **Contrat de nettoyage par client** : dans **Accueil > Box & salles > fiche client > Contrat et annexe 1**, remplir les parties, les huit postes de l’annexe, les surfaces/quantités, l’organisation, les prix HT et la TVA. Enregistrer un brouillon, puis recueillir sur le même iPhone ou iPad la signature de GymRenov et celle du représentant du client. Le PDF signé et son empreinte SHA-256 sont figés dans la fiche, avec date et référence ; une nouvelle version peut ensuite être créée sans modifier la précédente. Le bouton enveloppe ouvre Mail avec l’adresse client, un message et le PDF joint ; l’envoi exige une confirmation dans Mail. Si Mail n’est pas configuré, utiliser le bouton Partager. L’export JSON sauvegarde aussi les contrats et les PDF signés. Les signatures au doigt en présence des deux personnes ne vérifient pas à elles seules l’identité du client à distance : pour une signature distante avec contrôle d’identité et preuve renforcée, prévoir un prestataire de signature électronique et un service de transmission.
- **Notices liées à la machine** : après identification précise, la fiche propose les notices, guides d’entretien, vues éclatées et fiches techniques disponibles sur les sites Concept2, Rogue ou Assault Fitness. Pour Life Fitness, Hammer Strength, Cybex, Technogym et Precor, elle ouvre les portails officiels où choisir le modèle exact. Pour toute autre marque, un lien HTTPS vers la notice vérifiée peut être enregistré directement sur la fiche, sans changement de code. Une étiquette qui ne contient qu’un numéro de série ne suffit pas toujours à choisir automatiquement le bon document.
- **Musculation dans Technique** : guide d’inspection des machines à câbles, poulies et piles de poids ; relevé par pièce sur chaque fiche client. Les propositions sont des points de contrôle génériques, à compléter à partir de la nomenclature correspondant à la marque et à la version réelles.
- **Contrôles de pièces** : chaque ergo possède une liste de points de contrôle adaptée à sa famille, modifiable et extensible depuis l'application. Chaque ligne accepte Non contrôlée, OK, À surveiller, Pas OK ou À remplacer, ainsi qu'une observation et une référence de pièce. La liste est une aide à l'inspection, et non une nomenclature exhaustive de références constructeur ; un lien mène à la notice ou aux pièces du fabricant pour vérifier la variante avant toute commande.
- **Fiches consoles dans Technique** : PM5, PM4, Rogue M2, Rogue Echo Bike antérieure/autre et Assault Fitness. Les séquences documentées précisent les boutons pour relever les piles, la version et les diagnostics selon le boîtier. Les consoles sans parcours vérifiable renvoient à la notice exacte du modèle, sans inventer de menu. Choisir le type de console dans la fiche ergo pour consulter le bon guide et reporter les valeurs relevées.
- **Planning** : intervention datée avec durée, tâches de nettoyage, désinfection, entretien, réparation ou contrôle, liées éventuellement à l'inventaire. Suivi de chaque tâche, fin d'intervention et proposition de prochaine date.
- **Agenda iPhone** : depuis Planning, autoriser l'accès au calendrier pour créer un calendrier distinct **GymRénov** de couleur orange. Les interventions créées ou modifiées dans l'application y apparaissent sous le nom « GymRénov · nom du client » ; supprimer une intervention dans GymRénov retire uniquement l'événement correspondant de ce calendrier. Les rendez-vous des autres calendriers iPhone sont visibles dans le planning avec leur titre et le nom du calendrier. Si Fred et Vitres publie ses rendez-vous dans le calendrier du téléphone, ils s'affichent sous ce nom. Les événements des autres calendriers ne sont jamais modifiés par GymRénov. Le calendrier de l'iPhone nécessite l'autorisation **Accès complet** dans Réglages. La disponibilité d'un calendrier distinct dépend des comptes configurés sur l'iPhone ; un message d'erreur s'affiche si aucun compte ne permet d'en créer un.
- **Rappels** : notification personnelle sur l'iPhone avant l'intervention ; SMS ou email prérempli à relire et à envoyer toi-même depuis Messages/Mail. Le statut « rappel préparé » est enregistré seulement si le composeur iOS confirme l'envoi.
- **Sauvegarde** : export JSON des fiches clients, inventaire, modèles personnalisés, photos des étiquettes, interventions et contrats avec PDF signés depuis **Accueil > Identité** ; import d'une sauvegarde en remplacement de ces données locales. Les photos et PDF augmentent la taille du fichier JSON.

Le catalogue contient des liens, sans prix ni disponibilité garantie. Le produit U-Sport est indiqué comme mousse **nettoyante**, pas comme désinfectant. Pour une désinfection, suivre la fiche et le temps de contact d'un biocide compatible avec le matériau. Les versions des machines peuvent avoir des montages différents : vérifier la référence et la notice avant tout démontage ou remplacement.

### Portée de cette version

Les SMS et emails ne sont pas envoyés automatiquement en arrière-plan : iOS demande une confirmation dans l'application de messagerie. Pour des envois automatiques programmés, plusieurs appareils synchronisés, un portail client, une base exhaustive de tous les clubs ou une facturation, il faut ajouter un backend et obtenir une source de données adaptée pour l'annuaire. Les sauvegardes doivent être exportées régulièrement ; il n'y a pas encore de synchronisation iCloud. L'historique des fiches techniques du premier prototype reste enregistré localement, indépendamment de la sauvegarde CRM.

## Nouveautés version 3.0 — Offres, devis et factures Qonto

- **Fiche client > Offre, devis et factures Qonto** : trois offres au choix.
  - **Mensuel** : forfait par mois (350 € HT par défaut), engagement, nombre d’ergos inclus, prix par ergo en plus, prestations comprises à cocher et texte libre.
  - **Pack ergo** : prix par modèle d’ergo selon la formule Nettoyage ou Entretien complet, remise volume automatique (−5 % dès 4, −10 % dès 10, −15 % dès 20) et contrat 12 mois (−5 %).
  - **Pack jours** : prix à la journée et lignes libres.
- Les ergos viennent directement du **tableau des ergos** de la fiche client, regroupés par modèle. Chaque modèle a sa propre ligne dans le devis.
- **Entretien de la box** dans les trois offres : toiles d’araignée, étagères, sol, dépoussiérage, dalles (m²), piste de sled (m²), racks. **0 € = inclus** ; un prix vide bloque l’envoi pour éviter un oubli.
- **Déplacement** compris jusqu’à 30 km (dès 4 machines en pack ergo), puis 0,40 € HT/km aller-retour. **Remise commerciale** en % ou en € HT.
- **Qonto, directement depuis l’iPhone** : rechercher ou créer le client, créer, mettre à jour, envoyer et supprimer le devis, créer la **facture du mois en brouillon** (IBAN du compte principal ajouté automatiquement), supprimer un brouillon.
- **Historique du client** : chaque devis, mise à jour, envoi et facture est enregistré avec la date, le montant et le détail des lignes.
- **Identité > Banque Qonto** : identifiant et clé API rangés dans le **trousseau sécurisé** (jamais dans les sauvegardes JSON), test de connexion, choix de la TVA (20 %, 10 % ou 0 % avec la mention « TVA non applicable, art. 293 B du CGI »).
- Les offres et l’historique sont inclus dans les sauvegardes JSON et supprimés avec la fiche client.

### Première utilisation

1. Dans Qonto : Paramètres > Intégrations et partenaires > Clé API. Noter l’identifiant et la clé secrète.
2. Dans l’appli : Accueil > Identité > Banque Qonto. Saisir les deux valeurs, puis « Enregistrer et tester la connexion ».
3. Ouvrir une fiche client > Offre, devis et factures Qonto > Chercher ce client dans Qonto (ou le créer).

Fichier ajouté : `GymRenov/Billing.swift`. Projet non compilé dans l’environnement de création (pas de Xcode) : en cas d’erreur de compilation, transmettre le message exact pour correction.

## Nouveautés version 3.1 — Style et parcours de l’appli GymRénov sur Claude

- **Style commun à toute l’appli** : titres condensés en gras, barre de navigation anthracite avec filet orange, sélecteurs orange, mode sombre.
- **Fiche client en 4 étapes**, comme sur Claude : **Client · Devis · Intervention · Envoi**, avec un onglet en haut et un résumé sous chaque étape.
  - **Client** : la fiche complète (contact, inventaire, ergos, machines, équipements, contrats, interventions) ; rien n’est retiré.
  - **Devis** : offre Mensuel, Pack ergo ou Pack jours, ergos repris de la fiche, entretien de la box, déplacement, remise et récapitulatif.
  - **Intervention** : interventions programmées, cases à cocher du floor, listes de la salle, inventaire détaillé, fiches de chaque ergo avec leur état.
  - **Envoi** : proposition PDF détaillée, contrat et signatures, devis Qonto (créer, mettre à jour, envoyer, supprimer), facture du mois, historique.
- **Écran façon moniteur de rameur** en bas de la fiche client : total HT en direct (par mois en mensuel), nombre d’ergos ou état des ergos à l’étape Intervention, et bouton pour passer à l’étape suivante.

Fichier ajouté : `GymRenov/Theme.swift`.

## Nouveautés version 3.2 — Catalogue des ergos dans les devis

- Étape **Devis** : bloc **« Ergos (Concept2, Rogue, Assault) »** dans les trois offres (Mensuel, Pack ergo, Pack jours), avec + et − par modèle, rangé par famille :
  - Rameurs : Concept2 (RowErg / anciens), Rogue Echo Rower, AssaultRower ;
  - SkiErg : Concept2, Rogue Echo SKI ;
  - Vélos : Concept2 (BikeErg), Rogue Echo Bike, AssaultBike ;
  - Autres ergos : Tapis AssaultRunner, Concept2 StrengthErg.
- À la première ouverture, les quantités sont reprises du tableau des ergos de la fiche client ; le bouton « Reprendre les ergos de la fiche client » les recalcule.
- Prix HT modifiables par modèle (Nettoyage ou Entretien complet). En Pack jours, les ergos s’ajoutent au prix de la formule.

## Nouveautés version 3.3 — Devis entièrement modifiable

- **Lignes personnalisées** dans les trois offres (Mensuel, Pack ergo, Pack jours) : désignation libre, quantité et prix HT ; prix 0 = « inclus » ; glisser vers la gauche pour retirer.
- **Déplacement HT à la main** : vide = calcul automatique, 0 = offert, ou montant libre.
- **Remise volume automatique** (Pack ergo) activable ou désactivable.

## Nouveautés version 3.4 — Clients et Qonto

- Onglet **Clients** (anciennement Établissements) avec un bloc **Accès rapide** : Nouveau client, **Synchroniser avec Qonto**, Réglages Qonto.
- **Synchroniser avec Qonto** : liste les clients créés dans Qonto qui ne sont pas encore dans l’appli (pastille avec le nombre de nouveaux), choix du type pour chacun, ajout en un geste. Les clients ajoutés sont déjà reliés à Qonto pour les devis et factures.
- **Nouveaux types de clients** : Box de CrossFit, Salle de musculation, Salle de sport / fitness, Studio / coach, Club ou association, Entreprise / hôtel / CE, Particulier, Autre établissement. Seuls les types utilisés s’affichent dans la liste.

## Version 3.4.1 — Point de départ des déplacements

- **Réglages Qonto > Point de départ des déplacements** : ton adresse (domicile ou dépôt). Plus de ville imposée.
- Étape Devis > Déplacement et remise : **« Calculer la distance avec Plans »** mesure le trajet en voiture jusqu’à l’adresse du client. Calcul automatique à l’ouverture si la distance est encore à 0.

## Version 3.5 — Adresse secrète et frais de carburant

- **Adresse de départ en secret** : rangée dans le trousseau de l’iPhone (Clients > Réglages Qonto > Déplacements). Elle n’apparaît jamais sur les devis, factures ni sauvegardes ; elle sert uniquement au calcul des kilomètres.
- **Frais de carburant** dans Devis > Déplacement et remise : distance calculée avec Plans entre ton adresse et celle de la fiche client, kilomètres aller-retour, prix du gasoil (€/L) et consommation (L/100 km) modifiables, coût affiché en direct. Un interrupteur l’ajoute ou non au devis (ligne « Frais de carburant (X km aller-retour) »).
- Le dernier prix du gasoil et la consommation saisis sont mémorisés pour les devis suivants.

## Version 3.6 — Facturation de l’intervention, paiements et tableau de bord

- **À facturer ce mois-ci** (étapes Intervention et Envoi) : piles, pièces ou autres notées pendant l’intervention ; ajoutées à la prochaine facture seulement, puis la liste se vide.
- **Intervention terminée : préparer la facture** (étape Intervention) : ouvre directement l’étape Envoi. Une alerte signale une intervention terminée dont la facture n’est pas encore faite.
- **Suivi des paiements** : statut de chaque facture lu dans Qonto (Brouillon, À payer, Payée, En retard, Annulée), actualisé à l’ouverture de l’étape Envoi ou avec « Actualiser les paiements ». Montant TTC et échéance mémorisés. **Relancer par e-mail** pour une facture en retard (message prêt dans Mail).
- **Tableau de bord sur l’accueil** : abonnés, revenu mensuel HT des abonnements, facturé ce mois, factures à faire ce mois-ci (avec accès direct aux fiches), impayées et en retard.

## Version 4.0 — Nouveau look

- **Accueil redessiné** sur fond anthracite : en-tête avec logo, date et accroche ; **prochaine mission affichée façon moniteur de rameur** avec le bouton orange pour ouvrir l’intervention ; tableau de bord de facturation ; **8 raccourcis** (Clients et devis, Planning, Scanner en solo, Grille tarifaire, Suivi du floor, Entretien et vidéos, Guides techniques, Qonto et réglages) ; rappels clients ; compteurs (clients, box, salles, RDV).
- **Barre d’onglets** : onglet actif en orange, libellés condensés, filet orange.
- Teintes harmonisées avec l’appli GymRénov sur Claude (anthracite et panneaux).

## Version 4.0.1 — Remise visible sur les lignes Qonto

- Pack ergo : chaque ligne part dans Qonto au **prix de base**, avec la **remise volume / contrat affichée sur la ligne** (au lieu d’un prix déjà réduit). Le récapitulatif de l’appli indique aussi « (−5 %) » à côté de la ligne.
- La remise commerciale reste une remise globale, affichée dans les totaux du devis Qonto.

## Version 4.1 — Lignes supprimables, nouveaux devis et onglet Vitres

- **Supprimer une ligne du devis** : chaque ligne du récapitulatif a une **corbeille**. On peut aussi glisser la ligne vers la gauche. Selon la ligne, l’ergo est remis à 0, l’option est décochée, la ligne personnalisée est supprimée, ou le déplacement ou le carburant est retiré. Les lignes personnalisées ont aussi leur propre corbeille. Si le devis est déjà dans Qonto, appuyer ensuite sur « Mettre à jour le devis ».
- **Nouveau devis corrigé** : avant, « Créer un nouveau devis » refaisait une copie de l’ancien contenu. Maintenant, le bouton **Nouveau devis** (étapes Devis et Envoi) propose un **devis vierge** ou une **copie du devis actuel**. L’ancien devis est rangé dans **Devis précédents**, où l’on peut le voir, le reprendre ou le supprimer dans Qonto. L’appli ouvre ensuite l’étape Devis pour modifier les lignes.
- **Modifier les lignes du devis** depuis l’étape Envoi. Si Qonto refuse une mise à jour parce que le devis est déjà accepté, refusé ou annulé, un message explique qu’il faut créer un nouveau devis.
- **Onglet Vitres** dans la fiche client : prestations de nettoyage de vitres (intérieures et extérieures au m², en hauteur, baies, vitrine, miroirs, encadrements, verrière), lignes libres, fréquence de passage, déplacement, remise, récapitulatif avec corbeilles. Le **devis vitres Qonto** est séparé du devis matériel : création, mise à jour, envoi, suppression, devis précédents et **facture vitres en brouillon**.
- **Nom de la société des vitres** (par défaut « Fred et Vitres », modifiable) : écrit **devant chaque ligne** (désactivable), dans l’en-tête (« Prestation réalisée par … »), en bas du devis, et une mention libre (SIRET, téléphone) peut être ajoutée. La raison sociale et le SIRET imprimés par Qonto restent ceux du compte Qonto.
- **Suppressions involontaires corrigées** : dans la proposition PDF, les contrôles de pièces d’un ergo et les tâches d’une intervention, les boutons « Retirer » ne se déclenchent plus quand on touche ailleurs dans la ligne (sélecteur d’état, champ de texte).
- Tableau de bord : un abonné reste compté pendant qu’on prépare son nouveau devis ; les factures vitres ne faussent plus l’alerte « intervention terminée, facture pas encore faite ».

### Corrections de la relecture complète (4.1)

- **Photos d’étiquette** : enregistrées à 1 800 pixels au plus. Avant, elles étaient environ 3 fois trop grandes, ce qui alourdissait les sauvegardes JSON.
- **Comptes rendus du floor** : avant, seuls les 50 derniers étaient gardés, tous clients confondus ; les plus anciens s’effaçaient sans prévenir. La limite passe à 2 000.
- **Planning > Programmer** : la fiche de l’intervention pouvait s’ouvrir vide au premier essai ; elle s’ouvre maintenant directement sur le bon client.
- **Nouvelle intervention** : une tâche tapée mais pas encore ajoutée est enregistrée avec « Enregistrer » au lieu d’être perdue.
- **Rappel « le jour même »** : la notification arrive 2 heures avant l’intervention (avant : à l’heure exacte). Une intervention terminée n’envoie plus de rappel.
- **Carte de visite** : le partage du .vcf ou du QR code pouvait ouvrir une feuille vide au premier essai.
- **E-mail de rappel sans Mail configuré** : le lien « Ouvrir Mail » fonctionne (accent mal encodé) ; le lien SMS ignore les espaces du numéro.
- **Recherche de clients** : aussi par contact, téléphone, e-mail et notes.
- **Sauvegarde** : fichier daté (GymRenov-sauvegarde-AAAA-MM-JJ.json), date du dernier export affichée, message de confirmation après un import, et rappel sur l’accueil si aucune sauvegarde depuis 14 jours.

## Version 4.2 — Rouvrir et modifier les anciens devis

- **Tous les devis de ce client** (étapes Devis et Envoi, et onglet Vitres pour les devis vitres) : la liste est lue directement dans Qonto, avec numéro, date, montant TTC et statut (En attente, Accepté, Annulé). Elle comprend aussi les devis que l’ancienne version avait « perdus » en créant un nouveau devis par-dessus.
- **Modifier** : rouvre le devis dans l’étape Devis.
  - Un devis rangé depuis cette version revient **exactement** comme il était : offre, ergos, options, lignes, remise, carburant, déplacement.
  - Un devis plus ancien ou créé dans Qonto est relu dans Qonto : chaque ligne devient une ligne personnalisée modifiable (titre, détail, quantité, prix), avec la remise globale et l’en-tête.
  - Devis **en attente** : après les changements, « Mettre à jour le devis » corrige ce même devis dans Qonto.
  - Devis **accepté ou annulé** : Qonto interdit de le modifier. Son contenu est chargé pour faire un nouveau devis corrigé.
- **Corbeille** : supprime le devis dans Qonto (Qonto refuse la suppression d’un devis accepté : il faut alors l’annuler dans Qonto).
- **Remise commerciale** : interrupteur pour l’activer ou la désactiver ; le montant (en % ou en € HT) reste mémorisé quand elle est désactivée.
- **Carburant** : interrupteur pour l’ajouter ou non, puis « Afficher le carburant sur une ligne à part ». Si cette option est désactivée, le carburant est compris dans la ligne « Déplacement » et le client ne voit pas de ligne carburant.
- **Lignes personnalisées** : champ « Détail sous la ligne » (description affichée par Qonto).
- **En-tête du devis** modifiable dans le récapitulatif (vide = texte automatique).

- **Deux façons d’envoyer un devis** (matériel et vitres) :
  - **Envoyer sans signature (par Qonto)** : envoi direct depuis l’appli, comme avant.
  - **Faire signer dans Qonto (signature électronique)** : l’API Qonto ne permet pas de demander une signature, donc ce bouton copie le numéro du devis et ouvre Qonto pour l’envoyer avec demande de signature. Le client signe depuis le lien reçu par e-mail, sans compte Qonto ; le devis passe « Accepté », visible avec Actualiser dans la liste des devis. La signature électronique peut nécessiter une option Qonto selon l’abonnement.

## Version 4.3 — Pièces détachées

- **Nouvelle rubrique Pièces détachées**, accessible depuis l’accueil (raccourci « Pièces détachées »), l’onglet Technique et l’onglet **Documents** de chaque machine d’une fiche client (seulement les pièces du bon modèle).
- **Par matériel** : catalogue pour commander, schémas éclatés (PDF) et pièces principales.
  - Rameur Concept2 (RowErg / Model D noir, et schémas des C, D1, D2, E, Dynamic, Standard, Tall), SkiErg V1 et V2 (avec plateforme), BikeErg : catalogues Incept Sport et boutique Concept2 Europe.
  - Rogue Echo Bike (confirmer V2 ou V3), Echo Rower, Echo SKI : catalogues officiels Rogue.
  - AssaultRunner, AssaultBike, AssaultRower : catalogue Assault Europe et notices.
  - StrengthErg Concept2.
  - Barres d’haltérophilie : composants Rogue, kits de fixation Ohio Bar 20 kg et Bella Bar 15 kg (circlips et rondelles, sans roulements ni manchons).
- **Références connues** : vis longue inox de cage de roue Concept2 **1276** (10-24 UNC, 76,2 mm sous tête, pas du M5 ; vérifier environ 7,6 cm) et écrou **327**. Kit 4 vis + 4 écrous chez Fit Services Team (2,50 € affichés le 24/11/2026) ou vis à l’unité chez Incept Sport (0,40 €). Prix hors livraison, à vérifier.
- **Recherche par référence** : taper « 1276 » ou « 327 » retrouve directement la pièce.
- **Recherche d’une pièce par son nom, pour chaque ergo** : dans la page d’un matériel (ou depuis l’onglet Documents d’une machine), taper le nom de la pièce, par exemple « chaîne », « pédale », « siège », « cordon », « console », « courroie », « circlip ». L’appli affiche ce qu’est la pièce, ce qu’il faut vérifier avant de commander, la référence quand elle est connue et les liens directs : recherche de la pièce chez le fournisseur (Incept, Rogue ou Assault), catalogue du modèle et schéma pour trouver le numéro PN. Les accents et majuscules ne comptent pas. Si la pièce n’a pas de fiche, la recherche chez le fournisseur est quand même proposée avec le mot tapé.
- Depuis la rubrique Pièces détachées, la même recherche montre la pièce pour **tous les ergos** à la fois.
- **Mes pièces notées** : ajoute une pièce trouvée (matériel, nom, référence PN, fournisseur, lien, prix, notes). Elles sont incluses dans la sauvegarde JSON.
- **Comment retrouver une pièce** : schéma du bon modèle > numéro PN > recherche du numéro seul > vérification du modèle, de l’année et des dimensions.

## Validation

Projet et fichiers vérifiés structurellement dans l'environnement de création. Xcode et le SDK iOS n'y sont pas installés : la compilation et l'installation sur iPhone doivent être effectuées sur Mac.
