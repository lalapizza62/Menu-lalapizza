<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$c = require_client();
$docs = all('SELECT * FROM documents WHERE client_id = ? AND visible = 1 ORDER BY created_at DESC, id DESC', [(int) $c['id']]);
$byType = [];
foreach ($docs as $d) $byType[$d['type']][] = $d;

shell_start('client', 'Mes documents', 'documents', $c);
if (!$docs): ?>
  <p class="empty">Vos devis et rapports d’intervention apparaîtront ici.</p>
<?php endif;
foreach (['devis', 'rapport', 'facture'] as $t): if (empty($byType[$t])) continue; ?>
  <h2 class="section-t"><?= icon('doc', 24) ?> <?= e($t === 'rapport' ? 'Rapports d’intervention' : ($t === 'devis' ? 'Devis' : 'Factures')) ?></h2>
  <div class="list">
    <?php foreach ($byType[$t] as $d): $ts = strtotime($d['created_at']); ?>
      <div class="item">
        <span class="datebox"><b><?= date('d', $ts) ?></b><small><?= e(FR_MONTHS_SHORT[(int) date('n', $ts)]) ?> <?= date('y', $ts) ?></small></span>
        <div><h4><?= e($d['title'] ?: DOC_TYPES[$d['type']] ?? 'Document') ?></h4>
          <p><?= e(implode(' · ', array_filter([$d['number'] ? 'N° ' . $d['number'] : '', $d['amount'] ?? '']))) ?></p></div>
        <div class="row-actions">
          <?php if (!empty($d['link']) && str_starts_with($d['link'], 'https://')): ?><a class="btn ghost sm" href="<?= e($d['link']) ?>" target="_blank" rel="noopener"><?= icon('external', 16) ?> En ligne</a><?php endif; ?>
          <a class="btn sm" href="../doc.php?id=<?= (int) $d['id'] ?>" target="_blank" rel="noopener"><?= icon('download', 16) ?> PDF</a>
        </div>
      </div>
    <?php endforeach; ?>
  </div>
<?php endforeach;
shell_end();
