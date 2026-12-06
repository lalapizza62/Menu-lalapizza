<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$a = require_admin();

// ---------- Demandes de rendez-vous (prises depuis l'espace client) ----------
if (is_post() && post('booking_id') !== '') {
    csrf_check();
    $b = one("SELECT b.*, c.company FROM bookings b JOIN clients c ON c.id = b.client_id WHERE b.id = ? AND b.status = 'pending'", [(int) post('booking_id')]);
    if ($b) {
        $note = mb_substr(post('admin_note'), 0, 1000);
        if (post('decision') === 'accept') {
            $clash = conflicts_text($b['date'], null, null, (int) $b['id'], $b['slot']);
            $time = $b['slot'] === 'day' ? null : (SLOT_START[$b['slot']] ?? null);
            $details = trim(($b['slot'] === 'day' ? "Journée entière.\n" : '') . ($b['message'] ? 'Message du client : ' . $b['message'] : ''));
            q('INSERT INTO interventions(client_id, date, time, title, details, status, created_at) VALUES(?,?,?,?,?,?,?)',
              [$b['client_id'], $b['date'], $time, $b['title'] ?: 'Entretien des machines', $details ?: null, 'planned', now()]);
            $iid = (int) db()->lastInsertId();
            q("UPDATE bookings SET status = 'accepted', admin_note = ?, decided_at = ?, intervention_id = ? WHERE id = ?", [$note, now(), $iid, $b['id']]);
            flash('Rendez-vous confirmé : il est ajouté au planning (et sur l’iPhone à la prochaine synchro de l’appli).');
            if ($clash !== '') flash('⚠ Attention, ce créneau est aussi pris par : ' . $clash . '. Vérifie que tu es bien disponible.', 'err');
        } else {
            q("UPDATE bookings SET status = 'refused', admin_note = ?, decided_at = ? WHERE id = ?", [$note, now(), $b['id']]);
            flash('Demande de rendez-vous refusée : le créneau est de nouveau libre.', 'info');
        }
    }
    redirect('demandes.php');
}

if (is_post()) {
    csrf_check();
    $r = one("SELECT * FROM requests WHERE id = ? AND status = 'pending'", [(int) post('request_id')]);
    if ($r) {
        $note = mb_substr(post('admin_note'), 0, 1000);
        if (post('decision') === 'accept') {
            if ($r['kind'] === 'date') q('UPDATE interventions SET date = ?, time = COALESCE(?, time) WHERE id = ?', [$r['new_date'], $r['new_time'], $r['intervention_id']]);
            else q('UPDATE interventions SET title = ?, details = ? WHERE id = ?', [$r['new_title'], $r['new_details'], $r['intervention_id']]);
            q("UPDATE requests SET status = 'accepted', admin_note = ?, decided_at = ? WHERE id = ?", [$note, now(), $r['id']]);
            flash('Demande acceptée : l’intervention a été modifiée et le client en est informé dans son espace.');
        } else {
            q("UPDATE requests SET status = 'refused', admin_note = ?, decided_at = ? WHERE id = ?", [$note, now(), $r['id']]);
            flash('Demande refusée : l’intervention reste inchangée.', 'info');
        }
    }
    redirect('demandes.php');
}

$pending = all("SELECT r.*, c.company, c.contact, i.details AS cur_details FROM requests r JOIN clients c ON c.id = r.client_id JOIN interventions i ON i.id = r.intervention_id WHERE r.status = 'pending' ORDER BY r.created_at");
$done = all("SELECT r.*, c.company FROM requests r JOIN clients c ON c.id = r.client_id WHERE r.status <> 'pending' ORDER BY r.decided_at DESC LIMIT 30");

$bkPending = all("SELECT b.*, c.company, c.contact, c.city FROM bookings b JOIN clients c ON c.id = b.client_id WHERE b.status = 'pending' ORDER BY b.date");
$bkDone = all("SELECT b.*, c.company FROM bookings b JOIN clients c ON c.id = b.client_id WHERE b.status <> 'pending' ORDER BY b.decided_at DESC LIMIT 20");

shell_start('admin', 'Demandes clients', 'demandes', $a);
?>
<?php if (!$pending && !$bkPending): ?><p class="empty" style="margin-bottom:24px">Aucune demande en attente. Les demandes de rendez-vous, de changement de date ou de prestation de vos clients apparaîtront ici.</p><?php endif; ?>
<div class="stack">
<?php foreach ($bkPending as $b): $clash = conflicts_text($b['date'], null, null, (int) $b['id'], $b['slot']); ?>
  <section class="card" id="b<?= (int) $b['id'] ?>" style="border-color:rgba(240,192,98,.4)">
    <div class="card-h">
      <div><p class="eyebrow">Nouveau rendez-vous · reçue le <?= e(fr_short($b['created_at'])) ?></p>
      <h2><?= e($b['company']) ?><?= $b['city'] ? ' <span class="dim" style="font-weight:400">· ' . e($b['city']) . '</span>' : '' ?></h2></div>
      <a class="btn ghost sm" href="planning.php?m=<?= e(substr($b['date'], 0, 7)) ?>">Voir le planning</a>
    </div>
    <div class="ba"><span class="new"><?= e(ucfirst(fr_date($b['date'], true))) ?> · <?= e(mb_strtolower(SLOT_CHOICES[$b['slot']] ?? '')) ?></span></div>
    <p class="muted" style="margin-top:8px">Prestation : <?= e($b['title']) ?></p>
    <p class="hint dispo-hint <?= $clash ? 'busy' : 'free' ?>"><?= $clash ? '⚠ Déjà pris ce jour-là : ' . e($clash) : '✓ Tu es disponible sur ce créneau.' ?></p>
    <?php if ($b['message']): ?><div class="req-box" style="color:var(--ink);background:var(--bg2);border-color:var(--line)">« <?= e($b['message']) ?> » <span class="dim">— <?= e($b['contact'] ?: $b['company']) ?></span></div><?php endif; ?>
    <form method="post" style="margin-top:16px">
      <?= csrf_field() ?><input type="hidden" name="booking_id" value="<?= (int) $b['id'] ?>">
      <div class="field"><label class="f" for="bn<?= (int) $b['id'] ?>">Réponse au client (facultatif)</label><input id="bn<?= (int) $b['id'] ?>" type="text" name="admin_note" placeholder="Ex. : C’est noté, j’arrive vers 8 h 30."></div>
      <div class="row-actions">
        <button class="btn ok" type="submit" name="decision" value="accept"><?= icon('check', 18) ?> Confirmer le rendez-vous</button>
        <button class="btn danger" type="submit" name="decision" value="refuse" data-confirm="Refuser ce rendez-vous ?">Refuser</button>
      </div>
    </form>
  </section>
<?php endforeach; ?>
<?php foreach ($pending as $r): ?>
  <section class="card" id="q<?= (int) $r['id'] ?>" style="border-color:rgba(240,192,98,.4)">
    <div class="card-h">
      <div><p class="eyebrow"><?= $r['kind'] === 'date' ? 'Changement de date' : 'Changement de prestation' ?> · reçue le <?= e(fr_short($r['created_at'])) ?></p>
      <h2><?= e($r['company']) ?></h2></div>
      <a class="btn ghost sm" href="intervention.php?id=<?= (int) $r['intervention_id'] ?>">Voir l’intervention</a>
    </div>
    <?php if ($r['kind'] === 'date'): ?>
      <div class="ba">
        <span class="old"><?= e(ucfirst(fr_date($r['old_date'], true))) ?><?= $r['old_time'] ? ' · ' . e(substr($r['old_time'], 0, 5)) : '' ?></span>
        <span class="arrow"><?= icon('chev-r') ?></span>
        <span class="new"><?= e(ucfirst(fr_date($r['new_date'], true))) ?><?= $r['new_time'] ? ' · ' . e(substr($r['new_time'], 0, 5)) : '' ?></span>
      </div>
      <p class="muted" style="margin-top:8px">Prestation : <?= e($r['old_title']) ?></p>
    <?php else: ?>
      <div class="ba">
        <span class="old"><?= e($r['old_title']) ?></span><span class="arrow"><?= icon('chev-r') ?></span><span class="new"><?= e($r['new_title']) ?></span>
      </div>
      <?php if ($r['new_details']): ?><p class="f-lbl" style="margin-top:12px">Détail demandé</p><p class="prose"><?= e($r['new_details']) ?></p><?php endif; ?>
      <p class="muted" style="margin-top:8px">Date : <?= e(fr_date($r['old_date'], true)) ?></p>
    <?php endif; ?>
    <?php if ($r['message']): ?><div class="req-box" style="color:var(--ink);background:var(--bg2);border-color:var(--line)">« <?= e($r['message']) ?> » <span class="dim">— <?= e($r['contact'] ?: $r['company']) ?></span></div><?php endif; ?>
    <form method="post" style="margin-top:16px">
      <?= csrf_field() ?><input type="hidden" name="request_id" value="<?= (int) $r['id'] ?>">
      <div class="field"><label class="f" for="n<?= (int) $r['id'] ?>">Réponse au client (facultatif)</label><input id="n<?= (int) $r['id'] ?>" type="text" name="admin_note" placeholder="Ex. : C’est noté, à bientôt !"></div>
      <div class="row-actions">
        <button class="btn ok" type="submit" name="decision" value="accept"><?= icon('check', 18) ?> Accepter et appliquer</button>
        <button class="btn danger" type="submit" name="decision" value="refuse" data-confirm="Refuser cette demande ?">Refuser</button>
      </div>
    </form>
  </section>
<?php endforeach; ?>
</div>

<?php if ($bkDone): ?>
<h2 class="section-t"><?= icon('calendar') ?> Rendez-vous traités</h2>
<div class="card tablewrap" style="margin-bottom:24px">
  <table class="mtable">
    <thead><tr><th>Client</th><th>Rendez-vous</th><th>Décision</th><th>Le</th><th>Réponse</th></tr></thead>
    <tbody>
    <?php foreach ($bkDone as $b): ?>
      <tr><td><b><?= e($b['company']) ?></b></td>
      <td><?= e(fr_short($b['date'])) ?> · <?= e(mb_strtolower(SLOT_CHOICES[$b['slot']] ?? '')) ?></td>
      <td><?= $b['status'] === 'accepted' ? '<span class="badge b-ok">Confirmé</span>' : '<span class="badge b-refused">Refusé</span>' ?></td>
      <td><?= e(fr_short($b['decided_at'])) ?></td><td class="muted"><?= e($b['admin_note']) ?></td></tr>
    <?php endforeach; ?>
    </tbody>
  </table>
</div>
<?php endif; ?>

<?php if ($done): ?>
<h2 class="section-t"><?= icon('history') ?> Demandes traitées</h2>
<div class="card tablewrap">
  <table class="mtable">
    <thead><tr><th>Client</th><th>Demande</th><th>Décision</th><th>Le</th><th>Réponse</th></tr></thead>
    <tbody>
    <?php foreach ($done as $r): ?>
      <tr><td><b><?= e($r['company']) ?></b></td>
      <td><?= $r['kind'] === 'date' ? e(fr_short($r['old_date'])) . ' → ' . e(fr_short($r['new_date'])) : e($r['old_title']) . ' → ' . e($r['new_title']) ?></td>
      <td><?= $r['status'] === 'accepted' ? '<span class="badge b-ok">Acceptée</span>' : '<span class="badge b-refused">Refusée</span>' ?></td>
      <td><?= e(fr_short($r['decided_at'])) ?></td><td class="muted"><?= e($r['admin_note']) ?></td></tr>
    <?php endforeach; ?>
    </tbody>
  </table>
</div>
<?php endif;
shell_end();
