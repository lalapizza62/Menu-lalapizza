<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$a = require_admin();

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

shell_start('admin', 'Demandes clients', 'demandes', $a);
?>
<?php if (!$pending): ?><p class="empty" style="margin-bottom:24px">Aucune demande en attente. Les demandes de changement de date ou de prestation de vos clients apparaîtront ici.</p><?php endif; ?>
<div class="stack">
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
