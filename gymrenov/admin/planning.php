<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$a = require_admin();

if (is_post()) {
    csrf_check();
    $cid = (int) post('client_id');
    $date = post('date'); $time = post('time'); $title = mb_substr(post('title'), 0, 160); $details = post('details');
    $repeat = post('repeat', 'none'); $until = post('until');
    if (!one('SELECT id FROM clients WHERE id = ?', [$cid]) || !preg_match('/^\d{4}-\d{2}-\d{2}$/', $date) || $title === '') {
        flash('Client, date et prestation sont obligatoires.', 'err');
        redirect('planning.php');
    }
    if ($time !== '' && !preg_match('/^\d{2}:\d{2}$/', $time)) $time = '';
    $dates = [$date];
    if ($repeat !== 'none' && preg_match('/^\d{4}-\d{2}-\d{2}$/', $until) && $until > $date) {
        $step = ['7' => '+7 days', '14' => '+14 days', '21' => '+21 days', 'month' => '+1 month', '2month' => '+2 months', '3month' => '+3 months'][$repeat] ?? null;
        if ($step) {
            $base = new DateTime($date); $i = 1;
            while (count($dates) < 160) {
                // n-ième occurrence calculée depuis la date de départ
                $d = clone $base;
                for ($k = 0; $k < $i; $k++) $d->modify($step);
                if ($d->format('Y-m-d') > $until) break;
                $dates[] = $d->format('Y-m-d'); $i++;
            }
        }
    }
    $series = count($dates) > 1 ? bin2hex(random_bytes(6)) : null;
    db()->beginTransaction();
    foreach ($dates as $d) {
        q('INSERT INTO interventions(client_id, date, time, title, details, status, series_id, created_at) VALUES(?,?,?,?,?,?,?,?)',
          [$cid, $d, $time ?: null, $title, $details, 'planned', $series, now()]);
    }
    db()->commit();
    flash(count($dates) > 1 ? count($dates) . ' interventions planifiées (série).' : 'Intervention planifiée.');
    redirect('planning.php?m=' . substr($date, 0, 7) . (get('client') ? '&client=' . (int) get('client') : ''));
}

[$y, $m, $ym] = month_param();
$filter = (int) get('client');
$clients = all('SELECT id, company FROM clients WHERE active = 1 ORDER BY company COLLATE NOCASE');
$sql = "SELECT i.*, c.company AS client_company, (SELECT COUNT(*) FROM requests r WHERE r.intervention_id = i.id AND r.status = 'pending') AS pending
        FROM interventions i JOIN clients c ON c.id = i.client_id WHERE substr(i.date, 1, 7) = ?" . ($filter ? ' AND i.client_id = ?' : '') . ' ORDER BY i.date, i.time';
$events = all($sql, $filter ? [$ym, $filter] : [$ym]);

shell_start('admin', 'Planning', 'planning', $a);
?>
<form class="row-actions" method="get" style="margin-bottom:16px">
  <input type="hidden" name="m" value="<?= e($ym) ?>">
  <select name="client" onchange="this.form.submit()" style="max-width:320px" aria-label="Filtrer par client">
    <option value="">Tous les clients</option>
    <?php foreach ($clients as $cl): ?><option value="<?= (int) $cl['id'] ?>"<?= $filter === (int) $cl['id'] ? ' selected' : '' ?>><?= e($cl['company']) ?></option><?php endforeach; ?>
  </select>
  <a class="btn" href="#new"><?= icon('plus', 18) ?> Nouvelle intervention</a>
</form>

<?php render_calendar($y, $m, $events, 'admin', $filter ? 'client=' . $filter : ''); ?>

<form class="card" id="new" method="post" style="margin-top:22px">
  <?= csrf_field() ?>
  <div class="card-h"><h2><?= icon('plus') ?> Planifier une intervention</h2></div>
  <?php if (!$clients): ?><p class="empty">Créez d’abord un client dans <a class="link" href="clients.php">Clients</a>.</p><?php else: ?>
  <div class="grid g3">
    <div class="field"><label class="f" for="cl">Client</label>
      <select id="cl" name="client_id" required><?php foreach ($clients as $cl): ?><option value="<?= (int) $cl['id'] ?>"<?= $filter === (int) $cl['id'] ? ' selected' : '' ?>><?= e($cl['company']) ?></option><?php endforeach; ?></select></div>
    <div class="field"><label class="f" for="d">Date</label><input id="d" type="date" name="date" required value="<?= e(date('Y-m-d')) ?>"></div>
    <div class="field"><label class="f" for="t">Heure (facultatif)</label><input id="t" type="time" name="time"></div>
  </div>
  <div class="field"><label class="f" for="ti">Prestation</label><input id="ti" type="text" name="title" required list="prestations" placeholder="Ex. : Entretien complet des ergos"><?= prestation_datalist() ?></div>
  <div class="field"><label class="f" for="de">Détail de ce qui sera fait (visible par le client)</label><textarea id="de" name="details" rows="4" placeholder="Ex. : Nettoyage des 8 rameurs + graissage des chaînes, mise à jour des moniteurs PM5, contrôle des sangles."></textarea></div>
  <div class="grid g2">
    <div class="field"><label class="f" for="rp">Répéter</label>
      <select id="rp" name="repeat">
        <option value="none">Une seule fois</option><option value="7">Toutes les semaines</option><option value="14">Tous les 15 jours</option>
        <option value="21">Toutes les 3 semaines</option><option value="month">Tous les mois</option><option value="2month">Tous les 2 mois</option><option value="3month">Tous les trimestres</option>
      </select></div>
    <div class="field"><label class="f" for="un">Jusqu’au</label><input id="un" type="date" name="until" value="<?= e(date('Y-m-d', strtotime('+6 months'))) ?>"></div>
  </div>
  <p class="hint" style="margin:-6px 0 16px">Pour une série, chaque date reste modifiable une par une ensuite (détail, heure, compte rendu).</p>
  <button class="btn" type="submit">Planifier</button>
  <?php endif; ?>
</form>
<?php shell_end();
