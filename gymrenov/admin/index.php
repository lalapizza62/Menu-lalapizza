<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$a = require_admin();
$today = date('Y-m-d');
$in14 = date('Y-m-d', strtotime('+14 days'));

$nbClients = (int) val('SELECT COUNT(*) FROM clients WHERE active = 1');
$nbWeek = (int) val("SELECT COUNT(*) FROM interventions WHERE status = 'planned' AND date BETWEEN ? AND ?", [$today, date('Y-m-d', strtotime('+6 days'))]);
$nbPending = pending_requests_count();
$nbEq = (int) val('SELECT COUNT(*) FROM equipment');
$nbFwTodo = (int) val('SELECT COUNT(*) FROM equipment WHERE firmware_ok = 0');
$late = all("SELECT i.*, c.company AS client_company FROM interventions i JOIN clients c ON c.id = i.client_id WHERE i.status = 'planned' AND i.date < ? ORDER BY i.date DESC LIMIT 10", [$today]);
$next = all("SELECT i.*, c.company AS client_company FROM interventions i JOIN clients c ON c.id = i.client_id WHERE i.status = 'planned' AND i.date BETWEEN ? AND ? ORDER BY i.date, i.time", [$today, $in14]);
$reqs = all("SELECT r.*, c.company FROM requests r JOIN clients c ON c.id = r.client_id WHERE r.status = 'pending' ORDER BY r.created_at LIMIT 5");
$msgs = all('SELECT * FROM messages WHERE is_read = 0 ORDER BY created_at DESC LIMIT 4');

shell_start('admin', 'Tableau de bord', 'dash', $a);
?>
<div class="stats">
  <div class="stat"><span class="k"><?= icon('users', 16) ?> Clients actifs</span><span class="v"><?= $nbClients ?></span><a class="s link" href="clients.php">Gérer →</a></div>
  <div class="stat"><span class="k"><?= icon('calendar', 16) ?> Cette semaine</span><span class="v"><?= $nbWeek ?></span><span class="s">interventions planifiées</span></div>
  <div class="stat"><span class="k"><?= icon('inbox', 16) ?> Demandes</span><span class="v" style="<?= $nbPending ? 'color:var(--surv)' : '' ?>"><?= $nbPending ?></span><a class="s link" href="demandes.php">À valider →</a></div>
  <div class="stat"><span class="k"><?= icon('refresh', 16) ?> Programmes</span><span class="v"><?= $nbEq - $nbFwTodo ?><span class="dim" style="font-size:22px">/<?= $nbEq ?></span></span><span class="s"><?= $nbFwTodo ?> machine<?= $nbFwTodo > 1 ? 's' : '' ?> à mettre à jour</span></div>
</div>

<?php if ($nbClients === 0): ?>
  <div class="card" style="margin-bottom:18px;border-color:rgba(228,80,27,.4)">
    <div class="card-h"><h2><?= icon('plus') ?> Pour bien démarrer</h2></div>
    <ol class="muted" style="margin:0;padding-left:20px;line-height:1.9">
      <li><a class="link" href="site.php">Personnalisez le site vitrine</a> : textes, photos et vidéos de vos réalisations.</li>
      <li><a class="link" href="clients.php">Créez votre premier client</a> : un mot de passe aléatoire est généré pour lui.</li>
      <li>Dans sa fiche, ajoutez son matériel (rameurs, SkiErg, vélos…) avec numéros et numéros de série.</li>
      <li><a class="link" href="planning.php">Planifiez ses interventions</a>, ponctuelles ou récurrentes (tous les 15 jours…).</li>
    </ol>
  </div>
<?php endif; ?>

<?php if ($late): ?>
  <div class="card" style="margin-bottom:18px;border-color:rgba(240,192,98,.4)">
    <div class="card-h"><h2 style="color:var(--surv)"><?= icon('clock') ?> Comptes rendus à faire</h2><span class="muted">Interventions passées encore « planifiées »</span></div>
    <div class="list">
      <?php foreach ($late as $l): ?>
        <a class="item" href="intervention.php?id=<?= (int) $l['id'] ?>#rapport">
          <span class="datebox"><b><?= date('d', strtotime($l['date'])) ?></b><small><?= e(FR_MONTHS_SHORT[(int) date('n', strtotime($l['date']))]) ?></small></span>
          <div><h4><?= e($l['client_company']) ?></h4><p><?= e($l['title']) ?></p></div>
          <span class="btn sm">Rédiger</span>
        </a>
      <?php endforeach; ?>
    </div>
  </div>
<?php endif; ?>

<div class="cols">
  <section class="card">
    <div class="card-h"><h2><?= icon('calendar') ?> 14 prochains jours</h2><a class="btn sm" href="planning.php#new"><?= icon('plus', 16) ?> Planifier</a></div>
    <?php if (!$next): ?><p class="empty">Rien de planifié sur les 14 prochains jours.</p><?php else: ?>
    <div class="list">
      <?php foreach ($next as $n): $t = strtotime($n['date']); ?>
        <a class="item" href="intervention.php?id=<?= (int) $n['id'] ?>">
          <span class="datebox"><b><?= date('d', $t) ?></b><small><?= e(FR_MONTHS_SHORT[(int) date('n', $t)]) ?></small></span>
          <div><h4><?= e($n['client_company']) ?></h4><p><?= e(ucfirst(FR_DAYS[(int) date('w', $t)])) ?><?= $n['time'] ? ' · ' . e(substr($n['time'], 0, 5)) : '' ?> · <?= e($n['title']) ?></p></div>
          <?= $n['date'] === $today ? '<span class="badge b-ok">Aujourd’hui</span>' : '<span class="badge">J-' . days_until($n['date']) . '</span>' ?>
        </a>
      <?php endforeach; ?>
    </div>
    <?php endif; ?>
  </section>
  <div class="stack">
    <section class="card">
      <div class="card-h"><h2><?= icon('inbox') ?> Demandes clients</h2><a class="link" href="demandes.php">Tout voir →</a></div>
      <?php if (!$reqs): ?><p class="empty">Aucune demande en attente.</p><?php else: ?>
      <div class="list">
        <?php foreach ($reqs as $r): ?>
          <a class="item" href="demandes.php#q<?= (int) $r['id'] ?>" style="grid-template-columns:1fr auto">
            <div><h4><?= e($r['company']) ?></h4><p><?= $r['kind'] === 'date' ? 'Changement de date → ' . e(fr_date($r['new_date'])) : 'Changement de prestation → ' . e($r['new_title']) ?></p></div>
            <span class="badge b-pending">À valider</span>
          </a>
        <?php endforeach; ?>
      </div>
      <?php endif; ?>
    </section>
    <?php if ($msgs): ?>
    <section class="card">
      <div class="card-h"><h2><?= icon('mail') ?> Nouveaux messages</h2><a class="link" href="messages.php">Tout voir →</a></div>
      <div class="list">
        <?php foreach ($msgs as $m): ?><a class="item" href="messages.php" style="grid-template-columns:1fr"><div><h4><?= e($m['name']) ?><?= $m['company'] ? ' · ' . e($m['company']) : '' ?></h4><p><?= e(mb_strimwidth($m['body'], 0, 90, '…')) ?></p></div></a><?php endforeach; ?>
      </div>
    </section>
    <?php endif; ?>
  </div>
</div>
<?php shell_end();
