# Fred et Vitres ⇄ GymRénov : un seul planning

Les deux plannings se bloquent l’un l’autre. Les clients ne voient jamais le détail, seulement « complet ».

## GymRénov → Fred et Vitres (les RDV GymRénov bloquent Fred et Vitres)

1. Dans GymRénov : **Administration → Appli iPhone → Fred et Vitres ⇄ GymRénov**, partie 2, bouton **Copier**.
   Le lien ressemble à `https://…/api/occupe.php?k=…` (JSON ; ajouter `&format=ics` pour un agenda .ics).
2. Copier `gymrenov-occupe.php` dans le dossier `rendez-vous/api/` du site Fred et Vitres et y coller le lien :
   `define('GYMRENOV_OCCUPE_URL', 'https://…/api/occupe.php?k=…');`
3. Brancher le fichier dans le planning Fred et Vitres :
   - `public-slots.php` : `require_once __DIR__ . '/gymrenov-occupe.php';` puis, juste avant de renvoyer les créneaux,
     `$slots = gymrenov_filtrer_creneaux($slots);` → l’appli client Fred et Vitres ne propose plus ces dates.
   - `requests.php` : refuser la demande si `gymrenov_conflit($debut, $fin)` renvoie quelque chose (cas d’un client resté longtemps sur l’écran).
   - planning admin : `gymrenov_occupe()` donne la liste des RDV GymRénov à afficher.

Sont envoyés : les interventions GymRénov, les jours bloqués à la main et les demandes de clients GymRénov en attente.

## Fred et Vitres → GymRénov (les RDV Fred et Vitres bloquent GymRénov)

GymRénov lit un lien d’agenda **.ics** (ou une liste JSON de rendez-vous) toutes les 10 minutes.

1. Côté Fred et Vitres, publier les rendez-vous confirmés à venir avec `fredvitres_ics($rdv)` (exemple dans `gymrenov-occupe.php`),
   par exemple sur `https://app.fredetvitres.fr/rendez-vous/api/agenda-gymrenov.php?k=CLE-SECRETE`.
2. Dans GymRénov, partie 1 de la même carte : coller ce lien, **Enregistrer et lire**.

Formats JSON reconnus : `{"appointments":[…]}`, `{"events":[…]}`, `{"busy":[…]}` ou une liste, avec pour chaque rendez-vous
`start`/`startsAt`/`requested_start` (ou `date` + `time`), `end`/`endsAt` (ou `durationMinutes`), `title`/`service`, `status`
(les statuts annulé / refusé sont ignorés).
