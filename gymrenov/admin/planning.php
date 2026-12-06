<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$a = require_admin();

if (is_post() && post('action') === 'stop_series') {
    csrf_check();
    $sr = one('SELECT * FROM series WHERE id = ?', [post('series_id')]);
    if ($sr) {
        $from = date('Y-m-d');
        $n = q("DELETE FROM interventions WHERE series_id = ? AND date >= ? AND status = 'planned'", [$sr['id'], $from])->rowCount();
        q('UPDATE series SET active = 0, until = ? WHERE id = ?', [date('Y-m-d', strtotime('-1 day')), $sr['id']]);
        flash("Série arrêtée : $n intervention(s) à venir supprimée(s). Les interventions passées sont conservées.", 'info');
    }
    redirect('planning.php' . (get('client') ? '?client=' . (int) get('client') : ''));
}

if (is_post() && post('action') === 'series_days') {
    csrf_check();
    $sr = one('SELECT * FROM series WHERE id = ?', [post('series_id')]);
    if ($sr) {
        $days = parse_days($_POST['days'] ?? []);
        q('UPDATE series SET days = ? WHERE id = ?', [implode(',', $days) ?: null, $sr['id']]);
        $sr['days'] = implode(',', $days);
        // Recale les interventions à venir : chacune repart de sa date « théorique » de la série
        $theo = [];
        for ($n = 0; $n <= (int) $sr['last_n']; $n++) $theo[] = nth_date($sr['start_date'], $sr['step'], $n);
        $moved = 0;
        foreach (all("SELECT id, date FROM interventions WHERE series_id = ? AND status = 'planned' AND date >= ?", [$sr['id'], date('Y-m-d')]) as $iv) {
            $best = null;
            foreach ($theo as $t) { $gap = abs(strtotime($t) - strtotime($iv['date'])) / 86400; if ($gap <= 3 && ($best === null || $gap < $best[1])) $best = [$t, $gap]; }
            if (!$best) continue; // date déplacée à la main : on n'y touche pas
            $new = snap_day($best[0], $days);
            if ($new !== $iv['date'] && $new >= date('Y-m-d')) { q('UPDATE interventions SET date = ? WHERE id = ?', [$new, $iv['id']]); $moved++; }
        }
        flash('Jours enregistrés' . ($days ? ' (' . days_label($days) . ')' : ' : n’importe quel jour') . ". $moved intervention(s) à venir recalée(s).");
    }
    redirect('planning.php' . (get('client') ? '?client=' . (int) get('client') : '') . '#series');
}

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
    db()->beginTransaction();
    if (isset(REPEATS[$repeat])) {
        $open = post('forever') === '1';
        if (!$open && (!preg_match('/^\d{4}-\d{2}-\d{2}$/', $until) || $until <= $date)) {
            db()->rollBack();
            flash('Pour une série, indiquez une date de fin après la première date, ou cochez « sans date de fin ».', 'err');
            redirect('planning.php#new');
        }
        $sid = bin2hex(random_bytes(6));
        $days = parse_days($_POST['days'] ?? []);
        $first = snap_day($date, $days);
        q('INSERT INTO series(id, client_id, step, start_date, until, time, title, details, days, last_n, active, created_at) VALUES(?,?,?,?,?,?,?,?,?,0,1,?)',
          [$sid, $cid, $repeat, $date, $open ? null : $until, $time ?: null, $title, $details, implode(',', $days) ?: null, now()]);
        q('INSERT INTO interventions(client_id, date, time, title, details, status, series_id, created_at) VALUES(?,?,?,?,?,?,?,?)',
          [$cid, $first, $time ?: null, $title, $details, 'planned', $sid, now()]);
        $date = $first;
        $n = 1 + fill_series(one('SELECT * FROM series WHERE id = ?', [$sid]));
        db()->commit();
        flash("Série créée : $n interventions « " . REPEATS[$repeat][0] . ($days ? ', ' . days_label($days) : '') . ' »' . ($open ? ', prolongée automatiquement sans fin.' : ' jusqu’au ' . fr_short($until) . '.'));
    } else {
        q('INSERT INTO interventions(client_id, date, time, title, details, status, created_at) VALUES(?,?,?,?,?,?,?)',
          [$cid, $date, $time ?: null, $title, $details, 'planned', now()]);
        db()->commit();
        flash('Intervention planifiée.');
    }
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
  <a class="btn ghost" href="../export.php?what=planning&amp;m=<?= e($ym) ?><?= $filter ? '&amp;client=' . $filter : '' ?>"><?= icon('download', 18) ?> PDF / image</a>
</form>

<?php render_calendar($y, $m, $events, 'admin', $filter ? 'client=' . $filter : ''); ?>

<?php
$series = all('SELECT s.*, c.company, (SELECT MIN(date) FROM interventions i WHERE i.series_id = s.id AND i.status = \'planned\' AND i.date >= ?) AS next_date,
               (SELECT COUNT(*) FROM interventions i WHERE i.series_id = s.id AND i.date >= ?) AS remaining
               FROM series s JOIN clients c ON c.id = s.client_id WHERE s.active = 1' . ($filter ? ' AND s.client_id = ?' : '') . ' ORDER BY c.company COLLATE NOCASE, s.start_date',
               $filter ? [date('Y-m-d'), date('Y-m-d'), $filter] : [date('Y-m-d'), date('Y-m-d')]);
if ($series): ?>
<section class="card" style="margin-top:22px" id="series">
  <div class="card-h"><h2><?= icon('refresh') ?> Séries récurrentes en cours</h2></div>
  <div class="list">
    <?php foreach ($series as $sr): ?>
      <div class="item" style="grid-template-columns:1fr auto">
        <div>
          <h4><?= e($sr['company']) ?> · <?= e($sr['title']) ?></h4>
          <p><?= e(series_label($sr['id'])) ?><?= $sr['time'] ? ' · ' . e(substr($sr['time'], 0, 5)) : '' ?> · depuis le <?= e(fr_short($sr['start_date'])) ?><?= $sr['next_date'] ? ' · prochaine : ' . e(fr_date($sr['next_date'], true)) : '' ?></p>
          <details class="days-edit">
            <summary class="link"><?= icon('calendar', 14) ?> Jours possibles</summary>
            <form method="post" class="days-form">
              <?= csrf_field() ?><input type="hidden" name="action" value="series_days"><input type="hidden" name="series_id" value="<?= e($sr['id']) ?>">
              <?= weekday_chips(parse_days($sr['days'] ?? '')) ?>
              <button class="btn sm" type="submit">Enregistrer et recaler les dates à venir</button>
            </form>
          </details>
        </div>
        <form method="post" class="row-actions">
          <?= csrf_field() ?><input type="hidden" name="action" value="stop_series"><input type="hidden" name="series_id" value="<?= e($sr['id']) ?>">
          <?php if ($sr['next_date']): ?><a class="btn ghost sm" href="intervention.php?id=<?= (int) val('SELECT id FROM interventions WHERE series_id = ? AND date = ? LIMIT 1', [$sr['id'], $sr['next_date']]) ?>">Modifier</a><?php endif; ?>
          <button class="btn danger sm" type="submit" data-confirm="Arrêter cette série ? Les <?= (int) $sr['remaining'] ?> interventions à venir seront supprimées, l’historique est conservé.">Arrêter</button>
        </form>
      </div>
    <?php endforeach; ?>
  </div>
</section>
<?php endif; ?>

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
        <option value="none">Une seule fois</option>
        <?php foreach (REPEATS as $k => [$l]): ?><option value="<?= $k ?>"><?= e($l) ?></option><?php endforeach; ?>
      </select></div>
    <div class="field"><label class="f" for="un">Jusqu’au</label><input id="un" type="date" name="until" value="<?= e(date('Y-m-d', strtotime('+6 months'))) ?>"></div>
  </div>
  <div id="serieOpts">
    <label class="switch field"><input type="checkbox" name="forever" value="1" id="fv" onchange="document.getElementById('un').disabled=this.checked;window.grPreview&&grPreview()"><span class="tr"></span> Sans date de fin : la série se prolonge toute seule (toujours un an d’avance)</label>
    <div class="field">
      <span class="f-lbl">Jours possibles chez ce client</span>
      <?= weekday_chips([]) ?>
      <p class="hint">Rien de coché : la date tombe n’importe quel jour. Un seul jour coché (ex. samedi) : chaque date est calée sur le samedi le plus proche. Plusieurs jours : sur le plus proche d’entre eux.</p>
    </div>
    <div class="preview" id="preview" aria-live="polite"></div>
  </div>
  <p class="hint" style="margin:6px 0 16px">Chaque date reste ensuite modifiable une par une, et on peut appliquer un changement à toutes les suivantes.</p>
  <button class="btn" type="submit">Planifier</button>
  <?php endif; ?>
</form>
<script>
(() => {
  const f = document.getElementById('new'); if (!f || !f.date) return;
  const R = <?= json_encode(array_map(fn($r) => [$r[1], $r[2]], REPEATS)) ?>;
  const MS = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'], DS = ['dim.', 'lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.'];
  const iso = d => d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');
  const parse = s => { const [y, m, d] = s.split('-').map(Number); return new Date(y, m - 1, d, 12); };
  function nth(start, k, unit, n){
    const t = parse(start);
    if (unit === 'days') { t.setDate(t.getDate() + k * n); return t; }
    const d = t.getDate(); const r = new Date(t.getFullYear(), t.getMonth() + k * n, 1, 12);
    r.setDate(Math.min(d, new Date(r.getFullYear(), r.getMonth() + 1, 0).getDate())); return r;
  }
  function snap(d, days){
    if (!days.length || days.includes(d.getDay())) return d;
    for (const o of [-1, 1, -2, 2, -3, 3]) { const x = new Date(d); x.setDate(x.getDate() + o); if (days.includes(x.getDay())) return x; }
    return d;
  }
  window.grPreview = function(){
    const rp = f.repeat.value, box = document.getElementById('preview'), opts = document.getElementById('serieOpts');
    opts.hidden = !R[rp];
    if (!R[rp] || !f.date.value) { box.innerHTML = ''; return; }
    const days = [...f.querySelectorAll('input[name="days[]"]:checked')].map(i => +i.value);
    const until = f.forever.checked ? null : f.until.value;
    const out = [];
    for (let n = 0; n < 8; n++) {
      const th = nth(f.date.value, R[rp][0], R[rp][1], n), d = snap(th, days);
      if (until && iso(d) > until) break;
      const moved = iso(d) !== iso(th);
      out.push(`<span class="pv${moved ? ' moved' : ''}" title="${moved ? 'Calée (date théorique : ' + DS[th.getDay()] + ' ' + th.getDate() + ' ' + MS[th.getMonth()] + ')' : ''}"><b>${DS[d.getDay()]}</b> ${d.getDate()} ${MS[d.getMonth()]}${d.getFullYear() !== new Date().getFullYear() ? ' ' + String(d.getFullYear()).slice(2) : ''}</span>`);
    }
    box.innerHTML = out.length ? '<span class="f-lbl" style="width:100%">Prochaines dates</span>' + out.join('') + '<span class="pv more">…</span>' : '';
  };
  f.addEventListener('input', grPreview); f.addEventListener('change', grPreview); grPreview();
})();
</script>
<?php shell_end();
