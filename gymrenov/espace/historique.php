<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$c = require_client();
$cid = (int) $c['id'];
$openId = (int) get('id');

$rows = all("SELECT * FROM interventions WHERE client_id = ? AND status = 'done' ORDER BY date DESC, time DESC", [$cid]);
$years = [];
foreach ($rows as $r) $years[substr($r['date'], 0, 4)][] = $r;

shell_start('client', 'Historique', 'historique', $c);
if (!$rows): ?>
  <p class="empty">Aucune intervention réalisée pour le moment. Les comptes rendus apparaîtront ici après chaque passage.</p>
<?php else: ?>
  <p class="row-actions" style="margin:0 0 6px"><a class="btn ghost sm" href="../export.php?what=historique&amp;from=espace"><?= icon('download', 16) ?> PDF / image de l’historique</a></p>
<?php endif;
foreach ($years as $year => $list): ?>
  <h2 class="section-t"><span class="mono" style="color:var(--brand2)"><?= e($year) ?></span> <span class="dim" style="font-size:16px;font-family:var(--f);font-weight:600"><?= count($list) ?> intervention<?= count($list) > 1 ? 's' : '' ?></span></h2>
  <div class="timeline">
  <?php foreach ($list as $i => $iv):
      $items = all('SELECT ii.*, e.label, e.serial, m.brand, m.name AS model_name, m.family FROM intervention_items ii
                    JOIN equipment e ON e.id = ii.equipment_id LEFT JOIN models m ON m.id = e.model_id
                    WHERE ii.intervention_id = ? ORDER BY ' . FAM_ORDER . ', e.sort, e.id', [$iv['id']]);
      $photos = all('SELECT * FROM intervention_photos WHERE intervention_id = ? ORDER BY id', [$iv['id']]);
      $pdf = one("SELECT id FROM documents WHERE intervention_id = ? AND type = 'rapport' AND visible = 1 AND client_id = ? ORDER BY id DESC LIMIT 1", [$iv['id'], $cid]);
      $cnt = ['ok' => 0, 'surv' => 0, 'rep' => 0];
      foreach ($items as $it) $cnt[$it['state']] = ($cnt[$it['state']] ?? 0) + 1;
      $open = $openId ? $openId === (int) $iv['id'] : ($i === 0 && $year === array_key_first($years));
      ?>
    <div class="tl" id="r<?= (int) $iv['id'] ?>">
      <details class="report"<?= $open ? ' open' : '' ?>>
        <summary>
          <div>
            <p class="eyebrow"><?= e(ucfirst(fr_date($iv['date'], true))) ?><?= $iv['time'] ? ' · ' . e(substr($iv['time'], 0, 5)) : '' ?></p>
            <h3><?= e($iv['title']) ?></h3>
            <div class="row-actions" style="margin-top:8px">
              <?php if ($items): ?><span class="badge b-info"><?= count($items) ?> machine<?= count($items) > 1 ? 's' : '' ?> traitée<?= count($items) > 1 ? 's' : '' ?></span><?php endif; ?>
              <?php if ($cnt['surv']): ?><span class="badge st-surv"><?= $cnt['surv'] ?> à surveiller</span><?php endif; ?>
              <?php if ($cnt['rep']): ?><span class="badge st-rep"><?= $cnt['rep'] ?> à réparer</span><?php endif; ?>
              <?php if ($photos): ?><span class="badge"><?= count($photos) ?> photo<?= count($photos) > 1 ? 's' : '' ?></span><?php endif; ?>
              <?php if ($pdf): ?><span class="badge b-info">Rapport PDF</span><?php endif; ?>
            </div>
          </div>
          <span class="chev"><?= icon('chev-r') ?></span>
        </summary>
        <div class="report-body">
          <?php if ($iv['details']): ?><h4>Prestation prévue</h4><p class="prose muted"><?= e($iv['details']) ?></p><?php endif; ?>
          <p style="margin-bottom:14px"><a class="btn ghost sm" href="../export.php?what=historique&amp;from=espace&amp;id=<?= (int) $iv['id'] ?>"><?= icon('download', 16) ?> PDF / image de ce passage</a></p>
          <?php if ($pdf): ?><p style="margin-bottom:14px"><a class="btn ghost sm" href="../doc.php?id=<?= (int) $pdf['id'] ?>" target="_blank" rel="noopener"><?= icon('download', 16) ?> Télécharger le rapport PDF</a></p><?php endif; ?>
          <h4>Compte rendu</h4>
          <p class="prose"><?= $iv['report'] ? e($iv['report']) : '<span class="dim">Compte rendu en cours de rédaction.</span>' ?></p>
          <?php if ($iv['observations']): ?><h4>Observations</h4><p class="prose"><?= e($iv['observations']) ?></p><?php endif; ?>
          <?php if ($items): ?>
            <h4>Machines traitées</h4>
            <div class="tablewrap"><table class="mtable">
              <thead><tr><th>Machine</th><th>Modèle</th><th>N° de série</th><th>État</th><th>Remarque</th></tr></thead>
              <tbody>
              <?php foreach ($items as $it): ?>
                <tr><td><b><?= e($it['label'] ?: FAMILY_ONE[$it['family'] ?? 'other']) ?></b></td><td><?= e(trim(($it['brand'] ?? '') . ' ' . ($it['model_name'] ?? ''))) ?></td>
                <td class="mono"><?= e($it['serial'] ?: '—') ?></td><td><?= state_badge($it['state']) ?></td><td class="muted"><?= e($it['note']) ?><?php if (!empty($it['tasks'])): ?><small style="display:block;margin-top:4px;opacity:.8">✓ <?= e($it['tasks']) ?></small><?php endif; ?></td></tr>
              <?php endforeach; ?>
              </tbody>
            </table></div>
          <?php endif; ?>
          <?php if ($photos): ?>
            <h4>Photos</h4>
            <div class="photos">
              <?php foreach ($photos as $p): ?><a href="<?= e(url($p['file'])) ?>" target="_blank" rel="noopener" title="<?= e($p['caption']) ?>"><img src="<?= e(url($p['file'])) ?>" alt="<?= e($p['caption'] ?: 'Photo de l’intervention') ?>" loading="lazy"></a><?php endforeach; ?>
            </div>
          <?php endif; ?>
        </div>
      </details>
    </div>
  <?php endforeach; ?>
  </div>
<?php endforeach;
shell_end();
