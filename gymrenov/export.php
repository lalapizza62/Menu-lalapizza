<?php
/**
 * Export en PDF ou en image (PNG) : liste du matériel, historique des interventions, calendrier.
 * Accessible depuis l'administration (tous les clients) et depuis l'espace client (ses propres données).
 *   export.php?what=materiel|historique|planning [&client=ID] [&m=AAAA-MM] [&year=AAAA] [&id=INTERVENTION] [&from=espace]
 */
$BASE = '';
require __DIR__ . '/inc/bootstrap.php';
require __DIR__ . '/inc/layout.php';

$fromEspace = get('from') === 'espace';
if ($fromEspace) {
    $c = require_client();
    $cid = (int) $c['id'];
    $back = 'espace/';
} else {
    require_admin();
    $cid = (int) get('client');
    $c = $cid ? one('SELECT * FROM clients WHERE id = ?', [$cid]) : null;
    if ($cid && !$c) redirect('admin/clients.php');
    $back = 'admin/';
}
$what = in_array(get('what'), ['materiel', 'historique', 'planning'], true) ? get('what') : 'materiel';
if ($what !== 'planning' && !$c) redirect('admin/clients.php');

$company = setting('company_name', 'GymRénov');
$generated = 'Édité le ' . fr_date(date('Y-m-d')) . ' à ' . date('H:i');
$titles = ['materiel' => 'Inventaire du matériel', 'historique' => 'Historique des interventions', 'planning' => 'Calendrier des interventions'];
$title = $titles[$what];
$sub = $c ? $c['company'] : 'Tous les clients';
$file = 'GymRenov-' . $what;
$backUrl = $back . ($what === 'materiel' ? ($fromEspace ? 'materiel.php' : 'client.php?id=' . $cid . '#materiel')
    : ($what === 'historique' ? ($fromEspace ? 'historique.php' : 'client.php?id=' . $cid) : 'planning.php'));

/** Petite pastille d'état lisible à l'impression. */
function xs(string $s): string { return '<span class="st st-' . e($s) . '">' . e(STATES[$s] ?? $s) . '</span>'; }
function photo_src(string $rel): string { return url($rel); }

// ---------- Données ----------
if ($what === 'materiel') {
    $eq = all('SELECT e.*, m.family, m.brand, m.name AS model_name FROM equipment e LEFT JOIN models m ON m.id = e.model_id
               WHERE e.client_id = ? ORDER BY ' . FAM_ORDER . ', e.sort, e.id', [$cid]);
    $byFam = [];
    foreach ($eq as $r) $byFam[$r['family'] ?? 'other'][] = $r;
    $file .= '-' . $c['company'];
} elseif ($what === 'historique') {
    $w = "client_id = ? AND status = 'done'"; $p = [$cid];
    if ((int) get('id')) { $w .= ' AND id = ?'; $p[] = (int) get('id'); }
    elseif (preg_match('/^\d{4}$/', get('year'))) { $w .= ' AND substr(date, 1, 4) = ?'; $p[] = get('year'); $sub .= ' · ' . get('year'); }
    $rows = all("SELECT * FROM interventions WHERE $w ORDER BY date DESC, time DESC", $p);
    $years = all("SELECT DISTINCT substr(date, 1, 4) AS y FROM interventions WHERE client_id = ? AND status = 'done' ORDER BY y DESC", [$cid]);
    $file .= '-' . $c['company'] . (get('year') ? '-' . get('year') : '');
} else {
    [$y, $mo, $ym] = month_param();
    $sql = "SELECT i.*, c.company FROM interventions i JOIN clients c ON c.id = i.client_id WHERE substr(i.date, 1, 7) = ? AND i.status <> 'cancelled'";
    $p = [$ym];
    if ($cid) { $sql .= ' AND i.client_id = ?'; $p[] = $cid; }
    $events = all($sql . ' ORDER BY i.date, i.time', $p);
    $byDay = [];
    foreach ($events as $ev) $byDay[$ev['date']][] = $ev;
    $monthName = ['', 'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'][$mo];
    $sub .= ' · ' . $monthName . ' ' . $y;
    $file .= '-' . $ym . ($c ? '-' . $c['company'] : '');
    $prev = date('Y-m', strtotime("$ym-01 -1 month")); $next = date('Y-m', strtotime("$ym-01 +1 month"));
}
$file = preg_replace('/[^A-Za-z0-9_-]+/', '-', iconv('UTF-8', 'ASCII//TRANSLIT//IGNORE', $file) ?: $file);
$qs = fn(array $over) => 'export.php?' . http_build_query(array_filter(array_merge(['what' => $what, 'client' => $fromEspace ? null : ($cid ?: null), 'from' => $fromEspace ? 'espace' : null], $over), fn($v) => $v !== null && $v !== ''));
?>
<!doctype html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex">
<title><?= e($title . ' – ' . $sub) ?></title>
<link rel="icon" href="assets/img/favicon.svg" type="image/svg+xml">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Barlow:wght@400;500;600;700&family=Barlow+Condensed:wght@600;700;800&family=JetBrains+Mono:wght@500;700&display=swap" rel="stylesheet">
<style>
:root{--brand:#E4501B;--brand2:#FF6A2E;--ink:#16181B;--muted:#6D7178;--line:#E3E4E1;--soft:#F5F5F2;--lcd:#C7D0C0}
*{box-sizing:border-box}
body{margin:0;background:#0B0C0E;color:var(--ink);font:14px/1.45 "Barlow",system-ui,-apple-system,sans-serif;-webkit-font-smoothing:antialiased}
.bar{position:sticky;top:0;z-index:5;display:flex;flex-wrap:wrap;gap:10px;align-items:center;justify-content:space-between;padding:12px 16px;background:rgba(17,18,21,.94);backdrop-filter:blur(8px);border-bottom:1px solid #2A2D32;color:#F1F1EE}
.bar a{color:#9EA2A8;text-decoration:none;font-weight:600}
.bar .t{font:700 18px "Barlow Condensed",sans-serif;letter-spacing:.3px}
.btns{display:flex;flex-wrap:wrap;gap:8px;align-items:center}
.b{appearance:none;border:0;cursor:pointer;border-radius:10px;padding:10px 16px;font:700 14px "Barlow",sans-serif;color:#fff;background:linear-gradient(135deg,var(--brand2),var(--brand));box-shadow:0 8px 22px -8px rgba(228,80,27,.7)}
.b.g{background:#1C1F23;border:1px solid #363A40;box-shadow:none;color:#F1F1EE}
.b[disabled]{opacity:.6;cursor:wait}
.opts{display:flex;flex-wrap:wrap;gap:6px;align-items:center;font-size:13px;color:#9EA2A8}
.opts a,.opts span{padding:5px 10px;border-radius:8px;border:1px solid #2A2D32;color:#C9CCD0}
.opts .on{border-color:var(--brand);color:#fff;background:rgba(228,80,27,.18)}
.wrap{padding:22px 10px 60px;overflow:hidden}
#fit{transform-origin:top left}
#sheet{width:794px;margin:0 auto;background:#fff;box-shadow:0 20px 60px -20px rgba(0,0,0,.8)}
.blk{padding:14px 40px}
.blk:first-child{padding-top:34px}
.blk:last-child{padding-bottom:34px}
.hd{display:flex;justify-content:space-between;align-items:flex-start;gap:20px;border-bottom:3px solid var(--brand);padding-bottom:16px}
.hd img{height:38px;width:auto}
.hd .r{text-align:right;color:var(--muted);font-size:12px}
h1{font:800 30px/1.05 "Barlow Condensed",sans-serif;margin:16px 0 2px;text-transform:uppercase;letter-spacing:.3px}
h1+p{margin:0;font-size:16px;font-weight:600;color:var(--brand)}
h2{font:700 19px "Barlow Condensed",sans-serif;margin:0 0 8px;display:flex;align-items:center;gap:8px;text-transform:uppercase;letter-spacing:.4px}
h2::before{content:"";width:4px;height:16px;border-radius:2px;background:linear-gradient(var(--brand2),var(--brand))}
h3{font:700 17px "Barlow Condensed",sans-serif;margin:0}
h4{font:700 12px "Barlow",sans-serif;text-transform:uppercase;letter-spacing:1px;color:var(--muted);margin:10px 0 4px}
.kpis{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;margin-top:14px}
.kpi{background:var(--lcd);border-radius:10px;padding:10px 12px;border:1px solid #B3BCAB}
.kpi b{display:block;font:700 24px "JetBrains Mono",monospace;letter-spacing:-1px}
.kpi span{font-size:10px;font-weight:700;text-transform:uppercase;letter-spacing:1.2px;opacity:.75}
table{width:100%;border-collapse:collapse;font-size:12.5px}
th{text-align:left;font-size:10.5px;text-transform:uppercase;letter-spacing:.8px;color:var(--muted);border-bottom:2px solid var(--line);padding:6px 6px}
td{border-bottom:1px solid var(--line);padding:7px 6px;vertical-align:top}
.mono{font-family:"JetBrains Mono",monospace;font-size:11.5px}
.mut{color:var(--muted)}
.st{display:inline-block;padding:2px 8px;border-radius:20px;font-size:11px;font-weight:700;white-space:nowrap}
.st-ok,.st-done{background:#E2F5EA;color:#1D7A45}.st-surv{background:#FCF0D6;color:#8A5A00}.st-rep{background:#FDE3E1;color:#B3261E}.st-planned{background:#E4F1FC;color:#175C93}
.iv{border:1px solid var(--line);border-radius:12px;padding:14px 16px}
.iv .when{font-size:12px;font-weight:700;color:var(--brand);text-transform:uppercase;letter-spacing:.8px}
.iv p{margin:0;white-space:pre-line}
.ph{display:grid;grid-template-columns:repeat(4,1fr);gap:6px;margin-top:6px}
.ph img{width:100%;height:110px;object-fit:cover;border-radius:6px;display:block}
.cal{display:grid;grid-template-columns:repeat(7,1fr);border-top:1px solid var(--line);border-left:1px solid var(--line)}
.cal div{border-right:1px solid var(--line);border-bottom:1px solid var(--line);min-height:86px;padding:4px 5px;font-size:10.5px}
.cal .dn{min-height:0;background:var(--soft);font-weight:700;text-transform:uppercase;letter-spacing:.6px;font-size:10px;color:var(--muted);text-align:center}
.cal .out{background:#FAFAF8}
.cal .d{font:700 12px "JetBrains Mono",monospace;color:var(--muted)}
.cal .today .d{color:#fff;background:var(--brand);border-radius:6px;padding:0 5px}
.ev{margin-top:3px;padding:2px 4px;border-radius:4px;background:#FFF0E9;border-left:3px solid var(--brand);line-height:1.2;overflow:hidden}
.ev.done{background:#E9F6EE;border-left-color:#2E9E5B}
.foot{display:flex;justify-content:space-between;color:var(--muted);font-size:11px;border-top:1px solid var(--line);padding-top:10px}
.empty{color:var(--muted);font-style:italic}
.msg{color:#F1F1EE;text-align:center;font-size:13px;margin:8px 0 0;min-height:18px}
@media print{.bar,.msg{display:none}body{background:#fff}.wrap{padding:0}#sheet{box-shadow:none}}
</style>
</head>
<body>
<div class="bar">
  <div><a href="<?= e($backUrl) ?>">← Retour</a> &nbsp; <span class="t"><?= e($title) ?></span></div>
  <div class="btns">
    <button class="b" type="button" id="toPdf">Télécharger en PDF</button>
    <button class="b g" type="button" id="toPng">Télécharger en image</button>
  </div>
  <?php if ($what === 'planning'): ?>
    <div class="opts" style="width:100%"><a href="<?= e($qs(['m' => $prev])) ?>">← <?= e(date('m/Y', strtotime("$prev-01"))) ?></a><span class="on"><?= e(ucfirst($monthName) . ' ' . $y) ?></span><a href="<?= e($qs(['m' => $next])) ?>"><?= e(date('m/Y', strtotime("$next-01"))) ?> →</a></div>
  <?php elseif ($what === 'historique' && !(int) get('id') && count($years) > 1): ?>
    <div class="opts" style="width:100%">Période : <a class="<?= get('year') ? '' : 'on' ?>" href="<?= e($qs([])) ?>">Tout</a><?php foreach ($years as $yy): ?><a class="<?= get('year') === $yy['y'] ? 'on' : '' ?>" href="<?= e($qs(['year' => $yy['y']])) ?>"><?= e($yy['y']) ?></a><?php endforeach; ?></div>
  <?php endif; ?>
</div>
<p class="msg" id="msg" role="status"></p>
<div class="wrap"><div id="fit">
<div id="sheet" data-file="<?= e($file) ?>">
  <section class="blk">
    <div class="hd">
      <img src="assets/img/logo-light.png" alt="<?= e($company) ?>">
      <div class="r"><b style="color:var(--ink)"><?= e($company) ?></b><br><?= e(setting('contact_phone')) ?><br><?= e(setting('contact_email')) ?></div>
    </div>
    <h1><?= e($title) ?></h1>
    <p><?= e($sub) ?></p>
    <?php if ($c && $c['address']): ?><div class="mut" style="margin-top:4px;white-space:pre-line"><?= e($c['address']) ?></div><?php endif; ?>
    <?php if ($what === 'materiel'): ?>
      <div class="kpis">
        <div class="kpi"><b><?= count($eq) ?></b><span>Machines suivies</span></div>
        <div class="kpi"><b><?= count(array_filter($eq, fn($r) => (int) $r['firmware_ok'] === 1)) ?>/<?= count($eq) ?></b><span>Programmes à jour</span></div>
        <div class="kpi"><b><?= count(array_filter($eq, fn($r) => $r['state'] !== 'ok')) ?></b><span>À surveiller / réparer</span></div>
      </div>
    <?php elseif ($what === 'historique'): ?>
      <div class="kpis">
        <div class="kpi"><b><?= count($rows) ?></b><span>Interventions réalisées</span></div>
        <div class="kpi"><b><?= $rows ? e(date('d/m/y', strtotime(end($rows)['date']))) : '—' ?></b><span>Première</span></div>
        <div class="kpi"><b><?= $rows ? e(date('d/m/y', strtotime($rows[0]['date']))) : '—' ?></b><span>Dernière</span></div>
      </div>
    <?php else: ?>
      <div class="kpis">
        <div class="kpi"><b><?= count($events) ?></b><span>Interventions</span></div>
        <div class="kpi"><b><?= count(array_filter($events, fn($r) => $r['status'] === 'done')) ?></b><span>Réalisées</span></div>
        <div class="kpi"><b><?= count(array_filter($events, fn($r) => $r['status'] === 'planned')) ?></b><span>Prévues</span></div>
      </div>
    <?php endif; ?>
  </section>

<?php if ($what === 'materiel'): ?>
  <?php if (!$eq): ?><section class="blk"><p class="empty">Aucune machine enregistrée.</p></section><?php endif; ?>
  <?php foreach ($byFam as $fam => $list): ?>
  <section class="blk">
    <h2><?= e(FAMILIES[$fam] ?? 'Autres appareils') ?> · <?= count($list) ?></h2>
    <table>
      <thead><tr><th>N°</th><th>Modèle</th><th>N° de série</th><th>Programme</th><th>État</th><th>Notes</th></tr></thead>
      <tbody>
      <?php foreach ($list as $m): ?>
        <tr><td><b><?= e($m['label'] ?: FAMILY_ONE[$fam] ?? 'Appareil') ?></b></td>
          <td><?= e(trim(($m['brand'] ?? '') . ' ' . ($m['model_name'] ?? ''))) ?></td>
          <td class="mono"><?= e($m['serial'] ?: '—') ?></td>
          <td><?= (int) $m['firmware_ok'] === 1 ? '✓ À jour' : '<span class="mut">À faire</span>' ?><?= $m['firmware_version'] ? '<br><span class="mono mut">' . e($m['firmware_version']) . '</span>' : '' ?></td>
          <td><?= xs($m['state']) ?></td>
          <td class="mut"><?= e($m['notes']) ?></td></tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  </section>
  <?php endforeach; ?>

<?php elseif ($what === 'historique'): ?>
  <?php if (!$rows): ?><section class="blk"><p class="empty">Aucune intervention réalisée sur cette période.</p></section><?php endif; ?>
  <?php foreach ($rows as $iv):
      $items = all('SELECT ii.*, e.label, e.serial, m.brand, m.name AS model_name, m.family FROM intervention_items ii
                    JOIN equipment e ON e.id = ii.equipment_id LEFT JOIN models m ON m.id = e.model_id
                    WHERE ii.intervention_id = ? ORDER BY ' . FAM_ORDER . ', e.sort, e.id', [$iv['id']]);
      $photos = all('SELECT * FROM intervention_photos WHERE intervention_id = ? ORDER BY id', [$iv['id']]); ?>
  <section class="blk">
    <div class="iv">
      <div class="when"><?= e(ucfirst(fr_date($iv['date'], true))) ?><?= $iv['time'] ? ' · ' . e(substr($iv['time'], 0, 5)) : '' ?><?= $iv['tech'] ? ' · ' . e($iv['tech']) : '' ?></div>
      <h3><?= e($iv['title']) ?></h3>
      <?php if ($iv['report']): ?><h4>Compte rendu</h4><p><?= e($iv['report']) ?></p><?php endif; ?>
      <?php if ($iv['observations']): ?><h4>Observations</h4><p><?= e($iv['observations']) ?></p><?php endif; ?>
      <?php if ($items): ?>
        <h4>Machines traitées · <?= count($items) ?></h4>
        <table>
          <thead><tr><th>Machine</th><th>Modèle</th><th>N° de série</th><th>État</th><th>Remarque</th></tr></thead>
          <tbody><?php foreach ($items as $it): ?>
            <tr><td><b><?= e($it['label'] ?: FAMILY_ONE[$it['family'] ?? 'other']) ?></b></td><td><?= e(trim(($it['brand'] ?? '') . ' ' . ($it['model_name'] ?? ''))) ?></td>
              <td class="mono"><?= e($it['serial'] ?: '—') ?></td><td><?= xs($it['state']) ?></td>
              <td class="mut"><?= e($it['note']) ?><?= !empty($it['tasks']) ? '<br><small>✓ ' . e($it['tasks']) . '</small>' : '' ?></td></tr>
          <?php endforeach; ?></tbody>
        </table>
      <?php endif; ?>
      <?php if ($photos): ?>
        <h4>Photos</h4>
        <div class="ph"><?php foreach ($photos as $p): ?><img src="<?= e(photo_src($p['file'])) ?>" alt="<?= e($p['caption']) ?>"><?php endforeach; ?></div>
      <?php endif; ?>
    </div>
  </section>
  <?php endforeach; ?>

<?php else: ?>
  <section class="blk">
    <div class="cal">
      <?php foreach (['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'] as $dn): ?><div class="dn"><?= $dn ?></div><?php endforeach; ?>
      <?php
      $first = strtotime("$ym-01");
      $start = strtotime('-' . ((int) date('N', $first) - 1) . ' days', $first);
      $end = strtotime("$ym-" . date('t', $first));
      $end = strtotime('+' . (7 - (int) date('N', $end)) . ' days', $end);
      for ($t = $start; $t <= $end; $t = strtotime('+1 day', $t)):
          $d = date('Y-m-d', $t); ?>
        <div class="<?= date('Y-m', $t) !== $ym ? 'out' : '' ?><?= $d === date('Y-m-d') ? ' today' : '' ?>">
          <span class="d"><?= date('j', $t) ?></span>
          <?php foreach ($byDay[$d] ?? [] as $ev): ?>
            <div class="ev<?= $ev['status'] === 'done' ? ' done' : '' ?>"><?= $ev['time'] ? '<b>' . e(substr($ev['time'], 0, 5)) . '</b> ' : '' ?><?= e($cid ? $ev['title'] : $ev['company']) ?></div>
          <?php endforeach; ?>
        </div>
      <?php endfor; ?>
    </div>
  </section>
  <section class="blk">
    <h2>Détail du mois</h2>
    <?php if (!$events): ?><p class="empty">Aucune intervention ce mois-ci.</p><?php else: ?>
    <table>
      <thead><tr><th>Date</th><th>Heure</th><?php if (!$cid): ?><th>Client</th><?php endif; ?><th>Intervention</th><th>Statut</th></tr></thead>
      <tbody><?php foreach ($events as $ev): ?>
        <tr><td><b><?= e(ucfirst(fr_date($ev['date'], true))) ?></b></td><td class="mono"><?= e($ev['time'] ? substr($ev['time'], 0, 5) : '—') ?></td>
          <?php if (!$cid): ?><td><?= e($ev['company']) ?></td><?php endif; ?>
          <td><?= e($ev['title']) ?><?= $ev['details'] ? '<br><span class="mut">' . e(mb_strimwidth($ev['details'], 0, 140, '…')) . '</span>' : '' ?></td>
          <td><span class="st st-<?= e($ev['status']) ?>"><?= e(STATUSES[$ev['status']] ?? $ev['status']) ?></span></td></tr>
      <?php endforeach; ?></tbody>
    </table>
    <?php endif; ?>
  </section>
<?php endif; ?>
  <section class="blk"><div class="foot"><span><?= e($company) ?> · <?= e(setting('contact_phone')) ?></span><span><?= e($generated) ?></span></div></section>
</div>
</div></div>
<script src="assets/vendor/html2canvas.min.js"></script>
<script src="assets/vendor/jspdf.umd.min.js"></script>
<script src="assets/js/export.js?v=<?= APP_VERSION ?>"></script>
</body>
</html>
