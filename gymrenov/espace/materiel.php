<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$c = require_client();
$cid = (int) $c['id'];

$eq = all('SELECT e.*, m.family, m.brand, m.name AS model_name, m.photo AS model_photo FROM equipment e
           LEFT JOIN models m ON m.id = e.model_id WHERE e.client_id = ? ORDER BY e.sort, e.id', [$cid]);
$byFam = [];
foreach ($eq as $row) $byFam[$row['family'] ?? 'other'][] = $row;
uksort($byFam, fn($a, $b) => array_search($a, array_keys(FAMILIES)) <=> array_search($b, array_keys(FAMILIES)));
$fwOk = count(array_filter($eq, fn($r) => (int) $r['firmware_ok'] === 1));

shell_start('client', 'Mon matériel', 'materiel', $c);
if (!$eq): ?>
  <p class="empty">L’inventaire de vos machines sera renseigné par GymRénov lors de la première intervention.</p>
<?php else: ?>
  <p class="row-actions" style="margin:0 0 14px"><a class="btn ghost sm" href="../export.php?what=materiel&amp;from=espace"><?= icon('download', 16) ?> PDF / image de l’inventaire</a></p>
  <div class="stats" style="grid-template-columns:repeat(3,minmax(0,1fr))">
    <?= lcd('Machines suivies', (string) count($eq)) ?>
    <?= lcd('Programmes à jour', $fwOk . '/' . count($eq)) ?>
    <?= lcd('À surveiller / réparer', (string) count(array_filter($eq, fn($r) => $r['state'] !== 'ok'))) ?>
  </div>
  <nav class="overview" aria-label="Familles de machines">
    <?php foreach ($byFam as $fam => $list): ?>
      <a class="ov" href="#f-<?= e($fam) ?>"><?= machine_svg($fam) ?><b><?= count($list) ?></b><span><?= e(FAMILIES[$fam] ?? 'Autres') ?></span></a>
    <?php endforeach; ?>
  </nav>
  <?php foreach ($byFam as $fam => $list): ?>
    <div class="fam-h" id="f-<?= e($fam) ?>"><h2><?= e(FAMILIES[$fam] ?? 'Autres') ?></h2><span class="count"><?= count($list) ?></span></div>
    <div class="machines">
      <?php foreach ($list as $m): ?>
        <article class="mcard">
          <div style="position:relative">
            <?= machine_visual($m) ?>
            <?php if ($m['label']): ?><span class="num"><?= e($m['label']) ?></span><?php endif; ?>
            <span class="fw"><?= (int) $m['firmware_ok'] === 1 ? '<span class="fwbadge fw-ok">' . icon('check', 14) . ' Programme à jour</span>' : '<span class="fwbadge fw-no">' . icon('refresh', 14) . ' Mise à jour à faire</span>' ?></span>
          </div>
          <div class="mbody">
            <div><p class="brand"><?= e($m['brand'] ?? '') ?></p><h3><?= e($m['model_name'] ?? 'Appareil') ?></h3></div>
            <dl class="kv">
              <dt>Numéro</dt><dd><?= e($m['label'] ?: '—') ?></dd>
              <dt>N° de série</dt><dd class="mono"><?= e($m['serial'] ?: '—') ?></dd>
              <?php if ($m['firmware_version']): ?><dt>Version</dt><dd class="mono"><?= e($m['firmware_version']) ?></dd><?php endif; ?>
              <?php if ($m['firmware_date']): ?><dt>Mise à jour</dt><dd><?= e(fr_short($m['firmware_date'])) ?></dd><?php endif; ?>
              <dt>État</dt><dd><?= state_badge($m['state']) ?></dd>
            </dl>
            <?php if ($m['notes']): ?><p class="hint" style="margin:0"><?= e($m['notes']) ?></p><?php endif; ?>
          </div>
        </article>
      <?php endforeach; ?>
    </div>
  <?php endforeach;
endif;
shell_end();
