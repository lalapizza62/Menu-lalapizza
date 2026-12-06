<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$c = require_client();
$cid = (int) $c['id'];
$today = date('Y-m-d');

$next = one("SELECT * FROM interventions WHERE client_id = ? AND status = 'planned' AND date >= ? ORDER BY date, time LIMIT 1", [$cid, $today]);
$upcoming = all("SELECT i.*, (SELECT COUNT(*) FROM requests r WHERE r.intervention_id = i.id AND r.status = 'pending') AS pending
                 FROM interventions i WHERE client_id = ? AND status = 'planned' AND date >= ? ORDER BY date, time LIMIT 6", [$cid, $today]);
$nbMachines = (int) val('SELECT COUNT(*) FROM equipment WHERE client_id = ?', [$cid]);
$nbFw = (int) val('SELECT COUNT(*) FROM equipment WHERE client_id = ? AND firmware_ok = 1', [$cid]);
$nbDone = (int) val("SELECT COUNT(*) FROM interventions WHERE client_id = ? AND status = 'done'", [$cid]);
$nbPending = (int) val("SELECT COUNT(*) FROM requests WHERE client_id = ? AND status = 'pending'", [$cid]);
$nbWatch = (int) val("SELECT COUNT(*) FROM equipment WHERE client_id = ? AND state <> 'ok'", [$cid]);
$last = one("SELECT * FROM interventions WHERE client_id = ? AND status = 'done' ORDER BY date DESC, time DESC LIMIT 1", [$cid]);
$decided = all("SELECT r.*, i.title AS cur_title, i.date AS cur_date FROM requests r JOIN interventions i ON i.id = r.intervention_id
                WHERE r.client_id = ? AND r.status <> 'pending' AND r.seen_by_client = 0 ORDER BY r.decided_at DESC", [$cid]);
if ($decided) q("UPDATE requests SET seen_by_client = 1 WHERE client_id = ? AND status <> 'pending'", [$cid]);

shell_start('client', 'Bonjour' . ($c['contact'] ? ', ' . explode(' ', $c['contact'])[0] : ''), 'dash', $c);
foreach ($decided as $r): ?>
  <div class="flash <?= $r['status'] === 'accepted' ? 'flash-ok' : 'flash-err' ?>">
    Votre demande de modification pour « <?= e($r['old_title']) ?> » du <?= fr_date($r['old_date']) ?> a été <b><?= $r['status'] === 'accepted' ? 'acceptée' : 'refusée' ?></b>.
    <?php if ($r['admin_note']): ?> Message de GymRénov : « <?= e($r['admin_note']) ?> »<?php endif; ?>
  </div>
<?php endforeach; ?>

<?php if ($next): $d = days_until($next['date']); ?>
  <section class="next">
    <?= lcd('Prochaine intervention', $d === 0 ? 'AUJ.' : 'J-' . $d, $d === 0 ? 'aujourd’hui' : ($d === 1 ? 'demain' : 'dans ' . $d . ' jours')) ?>
    <div>
      <p class="eyebrow">Prochain passage</p>
      <h2><?= e($next['title']) ?></h2>
      <div class="meta">
        <span><?= icon('calendar', 16) ?> <?= e(ucfirst(fr_date($next['date'], true))) ?></span>
        <?php if ($next['time']): ?><span><?= icon('clock', 16) ?> <?= e(substr($next['time'], 0, 5)) ?></span><?php endif; ?>
      </div>
    </div>
    <a class="btn" href="planning.php?m=<?= e(substr($next['date'], 0, 7)) ?>&ev=<?= (int) $next['id'] ?>">Voir le détail</a>
  </section>
<?php else: ?>
  <section class="next"><?= lcd('Prochaine intervention', '--', 'à planifier') ?><div><h2>Aucune intervention planifiée</h2><p class="muted">GymRénov ajoutera vos prochains passages ici.</p></div><span></span></section>
<?php endif; ?>

<div class="stats">
  <div class="stat"><span class="k"><?= icon('machine', 16) ?> Machines</span><span class="v"><?= $nbMachines ?></span><span class="s"><?= $nbWatch ? $nbWatch . ' à surveiller ou réparer' : 'Toutes en bon état' ?></span></div>
  <div class="stat"><span class="k"><?= icon('refresh', 16) ?> Programmes à jour</span><span class="v"><?= $nbFw ?><span class="dim" style="font-size:22px">/<?= $nbMachines ?></span></span><div class="bar"><i style="width:<?= $nbMachines ? round($nbFw / $nbMachines * 100) : 0 ?>%"></i></div></div>
  <div class="stat"><span class="k"><?= icon('check', 16) ?> Interventions</span><span class="v"><?= $nbDone ?></span><span class="s">réalisées</span></div>
  <div class="stat"><span class="k"><?= icon('inbox', 16) ?> Demandes</span><span class="v"><?= $nbPending ?></span><span class="s">en attente de validation</span></div>
</div>

<div class="cols">
  <section class="card">
    <div class="card-h"><h2><?= icon('calendar') ?> À venir</h2><a class="link" href="planning.php">Planning complet →</a></div>
    <?php if (!$upcoming): ?><p class="empty">Aucune intervention à venir.</p><?php else: ?>
    <div class="list">
      <?php foreach ($upcoming as $u): ?>
        <a class="item" href="planning.php?m=<?= e(substr($u['date'], 0, 7)) ?>&ev=<?= (int) $u['id'] ?>">
          <span class="datebox"><b><?= date('d', strtotime($u['date'])) ?></b><small><?= e(FR_MONTHS_SHORT[(int) date('n', strtotime($u['date']))]) ?></small></span>
          <div><h4><?= e($u['title']) ?></h4><p><?= e(ucfirst(FR_DAYS[(int) date('w', strtotime($u['date']))])) ?><?= $u['time'] ? ' · ' . e(substr($u['time'], 0, 5)) : '' ?></p></div>
          <?= $u['pending'] ? '<span class="badge b-pending">Modification en attente</span>' : status_badge('planned') ?>
        </a>
      <?php endforeach; ?>
    </div>
    <?php endif; ?>
  </section>
  <section class="card">
    <div class="card-h"><h2><?= icon('history') ?> Dernier passage</h2><a class="link" href="historique.php">Historique →</a></div>
    <?php if (!$last): ?><p class="empty">Le premier compte rendu apparaîtra ici après notre passage.</p><?php else: ?>
      <p class="eyebrow"><?= e(fr_date($last['date'], true)) ?></p>
      <h3 style="font-size:24px;margin-bottom:10px"><?= e($last['title']) ?></h3>
      <p class="prose muted"><?= e(mb_strimwidth((string) $last['report'], 0, 320, '…')) ?></p>
      <a class="btn ghost sm" style="margin-top:14px" href="historique.php?id=<?= (int) $last['id'] ?>#r<?= (int) $last['id'] ?>">Lire le compte rendu</a>
    <?php endif; ?>
  </section>
</div>
<?php shell_end();
