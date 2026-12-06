<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$c = require_client();
$cid = (int) $c['id'];
$today = date('Y-m-d');

// ---------- Demandes de modification ----------
if (is_post()) {
    csrf_check();
    $iid = (int) post('intervention_id');
    $iv = one('SELECT * FROM interventions WHERE id = ? AND client_id = ?', [$iid, $cid]);
    $back = 'planning.php?m=' . ($iv ? substr($iv['date'], 0, 7) : date('Y-m'));

    if (post('action') === 'cancel_request') {
        q("DELETE FROM requests WHERE intervention_id = ? AND client_id = ? AND status = 'pending'", [$iid, $cid]);
        flash('Votre demande a été retirée.', 'info');
        redirect($back);
    }

    $kind = post('kind');
    if (!$iv || $iv['status'] !== 'planned' || $iv['date'] < $today) { flash('Cette intervention ne peut plus être modifiée.', 'err'); redirect($back); }
    if (!in_array($kind, ['date', 'prestation'], true)) redirect($back);

    $newDate = null; $newTime = null; $newTitle = null; $newDetails = null;
    if ($kind === 'date') {
        $newDate = post('new_date'); $newTime = post('new_time');
        if (!preg_match('/^\d{4}-\d{2}-\d{2}$/', $newDate) || $newDate < $today) { flash('Choisissez une date à venir.', 'err'); redirect($back); }
        if ($newTime !== '' && !preg_match('/^\d{2}:\d{2}$/', $newTime)) $newTime = '';
        if ($newDate === $iv['date'] && $newTime === (string) substr((string) $iv['time'], 0, 5)) { flash('La date proposée est identique à la date actuelle.', 'err'); redirect($back); }
    } else {
        $newTitle = mb_substr(post('new_title'), 0, 160); $newDetails = mb_substr(post('new_details'), 0, 4000);
        if ($newTitle === '') { flash('Indiquez la prestation souhaitée.', 'err'); redirect($back); }
    }
    $msg = mb_substr(post('message'), 0, 2000);

    // Une seule demande en attente par intervention : la nouvelle remplace l'ancienne
    q("DELETE FROM requests WHERE intervention_id = ? AND client_id = ? AND status = 'pending'", [$iid, $cid]);
    q('INSERT INTO requests(intervention_id, client_id, kind, old_date, old_time, old_title, new_date, new_time, new_title, new_details, message, status, created_at)
       VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)', [$iid, $cid, $kind, $iv['date'], $iv['time'], $iv['title'], $newDate, $newTime ?: null, $newTitle, $newDetails, $msg, 'pending', now()]);

    $what = $kind === 'date' ? 'Nouvelle date proposée : ' . fr_date($newDate, true) . ($newTime ? ' à ' . $newTime : '') : "Nouvelle prestation : $newTitle\n$newDetails";
    notify_admin('Demande de modification – ' . $c['company'], "{$c['company']} demande une modification pour « {$iv['title']} » du " . fr_date($iv['date']) . ".\n\n$what\n\nMessage : $msg");
    flash('Demande envoyée. Elle sera appliquée dès que GymRénov l’aura validée.');
    redirect($back);
}

// ---------- Données ----------
[$y, $m, $ym] = month_param();
$monthEvents = all("SELECT * FROM interventions WHERE client_id = ? AND substr(date, 1, 7) = ? ORDER BY date, time", [$cid, $ym]);
$upcoming = all("SELECT * FROM interventions WHERE client_id = ? AND status = 'planned' AND date >= ? ORDER BY date, time LIMIT 12", [$cid, $today]);
$pendingRows = all("SELECT * FROM requests WHERE client_id = ? AND status = 'pending'", [$cid]);
$pending = [];
foreach ($pendingRows as $r) {
    $pending[$r['intervention_id']] = $r['kind'] === 'date'
        ? 'Nouvelle date demandée : ' . fr_date($r['new_date'], true) . ($r['new_time'] ? ' à ' . substr($r['new_time'], 0, 5) : '')
        : 'Nouvelle prestation demandée : ' . $r['new_title'];
}
$data = [];
foreach (array_merge($monthEvents, $upcoming) as $ev) {
    $id = (int) $ev['id'];
    $data[$id] = [
        'title' => $ev['title'], 'date' => $ev['date'], 'time' => $ev['time'] ? substr($ev['time'], 0, 5) : '',
        'when' => ucfirst(fr_date($ev['date'], true)) . ($ev['time'] ? ' · ' . substr($ev['time'], 0, 5) : ''),
        'details' => (string) $ev['details'],
        'statusHtml' => isset($pending[$id]) ? '<span class="badge b-pending">Modification en attente</span>' : status_badge($ev['status']),
        'pending' => $pending[$id] ?? '',
        'canChange' => $ev['status'] === 'planned' && $ev['date'] >= $today,
        'reportUrl' => $ev['status'] === 'done' ? 'historique.php?id=' . $id . '#r' . $id : '',
        'today' => $today,
        'days' => $ev['series_id'] ? days_label(parse_days((string) val('SELECT days FROM series WHERE id = ?', [$ev['series_id']]))) : '',
    ];
}
foreach ($monthEvents as &$ev) $ev['pending'] = isset($pending[$ev['id']]);
unset($ev);

shell_start('client', 'Mon planning', 'planning', $c);
?>
<p class="row-actions" style="margin:0 0 14px"><a class="btn ghost sm" href="../export.php?what=planning&amp;from=espace&amp;m=<?= e($ym) ?>"><?= icon('download', 16) ?> PDF / image du calendrier</a></p>
<div class="cols">
  <div><?php render_calendar($y, $m, $monthEvents, 'client'); ?></div>
  <section class="card">
    <div class="card-h"><h2><?= icon('list') ?> Prochaines interventions</h2></div>
    <?php if (!$upcoming): ?><p class="empty">Aucune intervention à venir.</p><?php else: ?>
    <div class="list">
      <?php foreach ($upcoming as $u): $t = strtotime($u['date']); ?>
        <button type="button" class="item" data-ev="<?= (int) $u['id'] ?>">
          <span class="datebox"><b><?= date('d', $t) ?></b><small><?= e(FR_MONTHS_SHORT[(int) date('n', $t)]) ?></small></span>
          <div><h4><?= e($u['title']) ?></h4><p><?= e(ucfirst(FR_DAYS[(int) date('w', $t)])) ?><?= $u['time'] ? ' · ' . e(substr($u['time'], 0, 5)) : '' ?></p></div>
          <?= isset($pending[$u['id']]) ? '<span class="badge b-pending">En attente</span>' : '' ?>
        </button>
      <?php endforeach; ?>
    </div>
    <?php endif; ?>
    <p class="hint" style="margin-top:16px">Touchez une intervention pour voir le détail et demander une modification de date ou de prestation. Toute modification est appliquée après validation par GymRénov.</p>
  </section>
</div>

<dialog id="ev-dialog" aria-labelledby="ev-title">
  <div class="dlg-h">
    <div><p class="eyebrow" id="ev-when"></p><h2 id="ev-title"></h2><div id="ev-status" style="margin-top:8px"></div></div>
    <button class="dlg-x" type="button" data-close aria-label="Fermer">×</button>
  </div>
  <div class="dlg-b">
    <p class="f-lbl">Détail de la prestation</p>
    <p id="ev-details" class="prose"></p>
    <div id="ev-req" class="req-box" hidden></div>
    <a id="ev-report" class="btn ghost sm" style="margin-top:14px" hidden>Voir le compte rendu</a>

    <div id="ev-actions">
      <div class="dlg-tabs">
        <button type="button" class="btn ghost sm" data-rq="date"><?= icon('calendar', 16) ?> Modifier la date</button>
        <button type="button" class="btn ghost sm" data-rq="prestation"><?= icon('edit', 16) ?> Modifier la prestation</button>
      </div>

      <form id="rq-date" class="rq-form" method="post" hidden>
        <?= csrf_field() ?><input type="hidden" name="intervention_id"><input type="hidden" name="kind" value="date">
        <hr class="sep">
        <div class="grid g2">
          <div class="field"><label class="f" for="rq-date-in">Nouvelle date souhaitée</label><input id="rq-date-in" type="date" name="new_date" required><p class="hint" id="rq-days" hidden></p></div>
          <div class="field"><label class="f" for="rq-time">Heure (facultatif)</label><input id="rq-time" type="time" name="new_time"></div>
        </div>
        <div class="field"><label class="f" for="rq-msg1">Message pour GymRénov</label><textarea id="rq-msg1" name="message" rows="2" placeholder="Ex. : compétition dans la box ce jour-là."></textarea></div>
        <button class="btn block" type="submit">Envoyer la demande</button>
        <p class="hint">La date actuelle reste valable tant que GymRénov n’a pas accepté le changement.</p>
      </form>

      <form id="rq-prestation" class="rq-form" method="post" hidden>
        <?= csrf_field() ?><input type="hidden" name="intervention_id"><input type="hidden" name="kind" value="prestation">
        <hr class="sep">
        <div class="field"><label class="f" for="rq-title">Prestation souhaitée</label><input id="rq-title" type="text" name="new_title" required maxlength="160"></div>
        <div class="field"><label class="f" for="rq-details">Détail</label><textarea id="rq-details" name="new_details" rows="4"></textarea></div>
        <div class="field"><label class="f" for="rq-msg2">Message pour GymRénov</label><textarea id="rq-msg2" name="message" rows="2"></textarea></div>
        <button class="btn block" type="submit">Envoyer la demande</button>
        <p class="hint">La prestation actuelle reste valable tant que GymRénov n’a pas accepté le changement.</p>
      </form>

      <form method="post" id="rq-cancel" style="margin-top:12px">
        <?= csrf_field() ?><input type="hidden" name="intervention_id"><input type="hidden" name="action" value="cancel_request">
        <button class="btn danger sm" type="submit" data-confirm="Retirer votre demande de modification ?">Retirer ma demande en attente</button>
      </form>
    </div>
  </div>
</dialog>
<script type="application/json" id="ev-data"><?= json_encode($data, JSON_HEX_TAG | JSON_HEX_AMP | JSON_HEX_APOS | JSON_HEX_QUOT | JSON_UNESCAPED_UNICODE) ?></script>
<?php shell_end();
