<?php
/** Gabarits des espaces client et administration + calendrier. */

function head_tags(string $title): void
{ ?>
<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="theme-color" content="#0E0F11">
<meta name="robots" content="noindex">
<title><?= e($title) ?> · GymRénov</title>
<link rel="icon" href="<?= url('assets/img/favicon.svg') ?>" type="image/svg+xml">
<link rel="apple-touch-icon" href="<?= url('assets/img/icon-180.png') ?>">
<?php if (is_file(dirname($_SERVER['SCRIPT_FILENAME']) . '/manifest.webmanifest')): ?>
<link rel="manifest" href="manifest.webmanifest">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<meta name="apple-mobile-web-app-title" content="<?= str_contains(dirname($_SERVER['SCRIPT_FILENAME']), 'admin') ? 'GymRénov Pro' : 'GymRénov' ?>">
<?php endif; ?>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Barlow:wght@400;500;600;700&family=Barlow+Condensed:wght@500;600;700;800&family=JetBrains+Mono:wght@500;700&display=swap" rel="stylesheet">
<link rel="stylesheet" href="<?= url('assets/css/style.css') ?>?v=<?= APP_VERSION ?>">
</head>
<?php }

/**
 * @param string $area 'admin' ou 'client'
 */
function shell_start(string $area, string $title, string $active, array $user): void
{
    head_tags($title);
    if ($area === 'admin') {
        $pending = pending_requests_count();
        $unread = unread_messages_count();
        $nav = [
            ['index.php', 'home', 'Tableau de bord', 'dash', 0],
            ['app.php', 'doc', 'Devis & intervention', 'app', 0],
            ['planning.php', 'calendar', 'Planning', 'planning', 0],
            ['demandes.php', 'inbox', 'Demandes', 'demandes', $pending],
            ['clients.php', 'users', 'Clients', 'clients', 0],
            ['qonto.php', 'bank', 'Qonto', 'qonto', 0],
            ['appli.php', 'phone', 'Appli iPhone', 'appli', 0],
            ['modeles.php', 'machine', 'Catalogue machines', 'modeles', 0],
            ['site.php', 'image', 'Site vitrine', 'site', 0],
            ['messages.php', 'mail', 'Messages', 'messages', $unread],
            ['compte.php', 'settings', 'Mon compte', 'compte', 0],
        ];
        $who = $user['name'] ?: $user['email'];
        $tag = 'Administration';
    } else {
        $pending = (int) val("SELECT COUNT(*) FROM requests WHERE client_id = ? AND status = 'pending'", [$user['id']]);
        $nav = [
            ['index.php', 'home', 'Accueil', 'dash', 0],
            ['planning.php', 'calendar', 'Mon planning', 'planning', $pending],
            ['historique.php', 'history', 'Historique', 'historique', 0],
            ['materiel.php', 'machine', 'Mon matériel', 'materiel', 0],
            ['documents.php', 'doc', 'Mes documents', 'documents', 0],
            ['compte.php', 'user', 'Mon compte', 'compte', 0],
        ];
        $who = $user['company'];
        $tag = 'Espace client';
    }
    ?>
<body class="app app-<?= e($area) ?>">
<div class="bg-grid" aria-hidden="true"></div>
<aside class="side">
  <a class="side-brand" href="index.php"><img src="<?= url('assets/img/logo-dark.png') ?>" alt="GymRénov" width="160" height="40"></a>
  <p class="side-tag"><?= e($tag) ?></p>
  <nav class="side-nav" aria-label="Navigation principale">
    <?php foreach ($nav as [$href, $ic, $label, $key, $count]): ?>
      <a href="<?= e($href) ?>" class="<?= $key === $active ? 'on' : '' ?>"<?= $key === $active ? ' aria-current="page"' : '' ?>>
        <?= icon($ic) ?><span><?= e($label) ?></span><?php if ($count): ?><b class="pill"><?= (int) $count ?></b><?php endif; ?>
      </a>
    <?php endforeach; ?>
  </nav>
  <div class="side-foot">
    <div class="who"><span class="avatar"><?= e(mb_strtoupper(mb_substr((string) $who, 0, 1))) ?></span><span class="who-name"><?= e($who) ?></span></div>
    <a class="side-out" href="logout.php"><?= icon('logout', 18) ?> Déconnexion</a>
    <?php if ($area === 'admin'): ?><a class="side-out" href="<?= url('index.php') ?>" target="_blank" rel="noopener"><?= icon('external', 18) ?> Voir le site</a><?php endif; ?>
  </div>
</aside>
<nav class="tabbar" aria-label="Navigation mobile">
  <?php foreach (array_slice($nav, 0, 5) as [$href, $ic, $label, $key, $count]): ?>
    <a href="<?= e($href) ?>" class="<?= $key === $active ? 'on' : '' ?>"><?= icon($ic, 22) ?><span><?= e(short_label($label)) ?></span><?php if ($count): ?><b class="dot"></b><?php endif; ?></a>
  <?php endforeach; ?>
</nav>
<main class="main">
  <header class="topbar">
    <div>
      <p class="eyebrow"><?= e($tag) ?></p>
      <h1><?= e($title) ?></h1>
    </div>
    <div class="topbar-right">
      <span class="clock lcd-mini" data-clock><?= date('H:i') ?></span>
      <?php if ($area === 'client'): ?><a class="btn-icon only-mobile" href="compte.php" aria-label="Mon compte"><?= icon('user') ?></a><?php endif; ?>
      <a class="btn-icon only-mobile" href="logout.php" aria-label="Déconnexion"><?= icon('logout') ?></a>
    </div>
  </header>
  <?= flashes() ?>
<?php }

/** Cases à cocher des jours de la semaine (lundi → dimanche). */
function weekday_chips(array $checked): string
{
    $h = '<div class="wdays" role="group" aria-label="Jours possibles">';
    foreach (WEEKDAYS as $k => $l) {
        $h .= '<label><input type="checkbox" name="days[]" value="' . $k . '"' . (in_array($k, $checked, true) ? ' checked' : '') . '><span title="' . e($l) . '">' . e(mb_substr($l, 0, 3)) . '</span></label>';
    }
    return $h . '</div>';
}

function short_label(string $l): string
{
    $map = ['Devis & intervention' => 'Devis', 'Mes documents' => 'Documents', 'Tableau de bord' => 'Accueil', 'Mon planning' => 'Planning', 'Mon matériel' => 'Matériel', 'Mon compte' => 'Compte', 'Catalogue machines' => 'Machines', 'Site vitrine' => 'Site'];
    return $map[$l] ?? $l;
}

function shell_end(): void
{ ?>
</main>
<script>window.GYM_UPLOAD = { file: <?= ini_bytes(ini_get('upload_max_filesize')) ?>, post: <?= ini_bytes(ini_get('post_max_size')) ?>, count: <?= (int) ini_get('max_file_uploads') ?> };</script>
<script src="<?= url('assets/js/app.js') ?>?v=<?= APP_VERSION ?>"></script>
</body>
</html>
<?php }

/**
 * Calendrier mensuel.
 * $events : liste de lignes interventions (avec client_company éventuel et pending).
 * $mode : 'admin' (liens vers la fiche) ou 'client' (ouvre le panneau de détail).
 */
function render_calendar(int $y, int $m, array $events, string $mode, string $baseQuery = '', array $extra = []): void
{
    $first = mktime(0, 0, 0, $m, 1, $y);
    $daysIn = (int) date('t', $first);
    $startDow = ((int) date('N', $first)) - 1; // lundi = 0
    $prev = date('Y-m', mktime(0, 0, 0, $m - 1, 1, $y));
    $next = date('Y-m', mktime(0, 0, 0, $m + 1, 1, $y));
    $today = date('Y-m-d');
    $byDay = [];
    foreach ($events as $ev) $byDay[$ev['date']][] = $ev;
    $sep = $baseQuery ? '&' : '';
    ?>
<section class="cal" aria-label="Calendrier">
  <div class="cal-head">
    <a class="btn-icon" href="?<?= e($baseQuery . $sep) ?>m=<?= $prev ?>" aria-label="Mois précédent"><?= icon('chev-l') ?></a>
    <h2 class="cal-title"><span><?= e(ucfirst(FR_MONTHS[$m])) ?></span> <span class="mono"><?= $y ?></span></h2>
    <a class="btn-icon" href="?<?= e($baseQuery . $sep) ?>m=<?= $next ?>" aria-label="Mois suivant"><?= icon('chev-r') ?></a>
    <a class="btn ghost sm cal-today" href="?<?= e($baseQuery . $sep) ?>m=<?= date('Y-m') ?>">Aujourd’hui</a>
  </div>
  <div class="cal-grid">
    <?php foreach (['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'] as $d): ?><div class="cal-dow"><?= $d ?></div><?php endforeach; ?>
    <?php for ($i = 0; $i < $startDow; $i++): ?><div class="cal-cell out"></div><?php endfor; ?>
    <?php for ($d = 1; $d <= $daysIn; $d++):
        $iso = sprintf('%04d-%02d-%02d', $y, $m, $d);
        $evs = $byDay[$iso] ?? [];
        $cls = 'cal-cell' . ($iso === $today ? ' today' : '') . ($iso < $today ? ' past' : '') . ($evs ? ' has' : '');
        $av = $iso > $today ? ($extra['avail'][$iso] ?? null) : null;
        if ($av) $cls .= ' av-' . $av;
        ?>
      <div class="<?= $cls ?>"<?= $av ? ' data-day="' . $iso . '" data-av="' . $av . '"' : '' ?>>
        <span class="cal-num mono"><?= $d ?></span>
        <?php if ($av && $mode === 'client'): ?><span class="av-tag"><?= e(['free' => 'Libre', 'am' => 'Matin libre', 'pm' => 'Aprèm libre', 'full' => 'Complet', 'closed' => 'Fermé'][$av] ?? '') ?></span><?php endif; ?>
        <?php foreach ($extra['busy'][$iso] ?? [] as [$kind, $blabel]): ?><span class="ev ev-busy ev-<?= e($kind) ?>" title="<?= e($blabel) ?>"><i></i><span><?= e($blabel) ?></span></span><?php endforeach; ?>
        <?php foreach ($evs as $ev):
            $label = $mode === 'admin' ? ($ev['client_company'] ?? '') . ' · ' . $ev['title'] : $ev['title'];
            $lbl = ($ev['time'] ? '<small>' . e(substr($ev['time'], 0, 5)) . '</small>' : '') . e($label);
            $c = 'ev ev-' . e($ev['status']) . (!empty($ev['pending']) ? ' ev-pending' : '');
            if ($mode === 'admin'): ?>
              <a class="<?= $c ?>" href="intervention.php?id=<?= (int) $ev['id'] ?>" title="<?= e($ev['title']) ?>"><i></i><span><?= $lbl ?></span></a>
            <?php else: ?>
              <button type="button" class="<?= $c ?>" data-ev="<?= (int) $ev['id'] ?>" title="<?= e($ev['title']) ?>"><i></i><span><?= $lbl ?></span></button>
            <?php endif;
        endforeach; ?>
      </div>
    <?php endfor; ?>
    <?php $tail = (7 - (($startDow + $daysIn) % 7)) % 7; for ($i = 0; $i < $tail; $i++): ?><div class="cal-cell out"></div><?php endfor; ?>
  </div>
  <div class="cal-legend">
    <span><i class="lg lg-planned"></i>Planifiée</span>
    <span><i class="lg lg-done"></i>Réalisée</span>
    <span><i class="lg lg-pending"></i>Modification en attente</span>
    <span><i class="lg lg-cancelled"></i>Annulée</span>
    <?php if (!empty($extra['busy'])): ?><span><i class="lg lg-busy"></i>Pris ailleurs (iPhone, bloqué, demande)</span><?php endif; ?>
    <?php if ($mode === 'client' && !empty($extra['avail'])): ?><span><i class="lg lg-free"></i>Disponible</span><span><i class="lg lg-half"></i>Demi-journée</span><span><i class="lg lg-full"></i>Complet</span><?php endif; ?>
  </div>
</section>
<?php }

function month_param(): array
{
    $m = get('m', date('Y-m'));
    if (!preg_match('/^(\d{4})-(\d{2})$/', $m, $mm)) $mm = [0, date('Y'), date('m')];
    $y = max(2000, min(2100, (int) $mm[1]));
    $mo = max(1, min(12, (int) $mm[2]));
    return [$y, $mo, sprintf('%04d-%02d', $y, $mo)];
}

/** Bloc « afficheur LCD » façon moniteur d'ergo. */
function lcd(string $label, string $big, string $sub = ''): string
{
    return '<div class="lcd"><span class="lcd-lbl">' . e($label) . '</span><span class="lcd-big">' . e($big) . '</span>' . ($sub !== '' ? '<span class="lcd-sub">' . e($sub) . '</span>' : '') . '</div>';
}

function machine_visual(array $eq, string $class = 'mv'): string
{
    $photo = $eq['photo'] ?: ($eq['model_photo'] ?? '');
    if ($photo) return '<div class="' . e($class) . ' has-photo"><img src="' . e(url($photo)) . '" alt="" loading="lazy"></div>';
    return '<div class="' . e($class) . '">' . machine_svg($eq['family'] ?? 'other') . '</div>';
}

/** Page de connexion commune (espace client / administration). */
function auth_page(string $area, string $err, string $email = ''): void
{
    $isAdmin = $area === 'admin';
    head_tags($isAdmin ? 'Administration' : 'Espace client');
    ?>
<body class="app">
<div class="auth">
  <div class="auth-art">
    <a href="<?= url('index.php') ?>"><img src="<?= url('assets/img/logo-dark.png') ?>" alt="GymRénov" width="190"></a>
    <?= machine_svg($isAdmin ? 'ski' : 'rower') ?>
    <div>
      <p class="kicker"><?= $isAdmin ? 'Pilotage' : 'Espace client' ?></p>
      <h2><?= $isAdmin ? 'Tout votre activité, <span>au même endroit.</span>' : 'Votre parc machine, <span>sous contrôle.</span>' ?></h2>
    </div>
  </div>
  <div class="auth-form">
    <form class="auth-card" method="post" autocomplete="on">
      <img class="logo-m" src="<?= url('assets/img/logo-dark.png') ?>" alt="GymRénov">
      <p class="eyebrow"><?= $isAdmin ? 'Administration' : 'Espace client' ?></p>
      <h1>Connexion</h1>
      <p class="muted"><?= $isAdmin ? 'Accès réservé à GymRénov.' : 'Identifiez-vous avec l’adresse e-mail et le mot de passe transmis par GymRénov.' ?></p>
      <?= flashes() ?>
      <?php if ($err): ?><div class="flash flash-err" role="alert"><?= e($err) ?></div><?php endif; ?>
      <?= csrf_field() ?>
      <div class="field"><label class="f" for="email">Adresse e-mail</label><input id="email" type="email" name="email" required autocomplete="username" value="<?= e($email) ?>" autofocus></div>
      <div class="field">
        <label class="f" for="password">Mot de passe</label>
        <div style="position:relative"><input id="password" type="password" name="password" required autocomplete="current-password" style="padding-right:96px">
        <button type="button" class="btn ghost sm" data-togglepw="password" style="position:absolute;right:5px;top:5px">Afficher</button></div>
      </div>
      <button class="btn block" type="submit"><?= icon('lock', 18) ?> Se connecter</button>
      <p class="hint" style="margin-top:18px"><?= $isAdmin ? '' : 'Mot de passe oublié ? Contactez GymRénov au ' . e(setting('contact_phone')) . ', un nouveau mot de passe vous sera transmis.' ?></p>
      <p style="margin-top:22px"><a class="link" href="<?= url('index.php') ?>">← Retour au site</a></p>
    </form>
  </div>
</div>
<script>window.GYM_UPLOAD = { file: <?= ini_bytes(ini_get('upload_max_filesize')) ?>, post: <?= ini_bytes(ini_get('post_max_size')) ?>, count: <?= (int) ini_get('max_file_uploads') ?> };</script>
<script src="<?= url('assets/js/app.js') ?>?v=<?= APP_VERSION ?>"></script>
</body>
</html>
<?php }

/** Prestations proposées dans les formulaires (liste modifiable librement). */
function prestation_datalist(): string
{
    $opts = ['Nettoyage des ergos', 'Entretien complet des ergos', 'Mise à jour des programmes', 'Nettoyage + désinfection', 'Journée grand nettoyage', 'Révision mécanique', 'Contrôle rapide'];
    $h = '<datalist id="prestations">';
    foreach ($opts as $o) $h .= '<option value="' . e($o) . '">';
    return $h . '</datalist>';
}
