<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
require __DIR__ . '/../inc/appsync.php';
$a = require_admin();

$newCode = null;
if (is_post()) {
    csrf_check();
    switch (post('action')) {
        case 'token':
            $newCode = new_app_token();
            break;
        case 'revoke':
            set_setting('app_token_hash', '');
            flash('Code effacé : l’appli ne peut plus se synchroniser tant que vous n’en générez pas un nouveau.', 'info');
            redirect('appli.php');
        case 'download':
            $name = basename(post('file'));
            $path = DATA_DIR . '/app-backups/' . $name;
            if (!preg_match('/^GymRenov-sauvegarde-[\d-]+\.json$/', $name) || !is_file($path)) { flash('Sauvegarde introuvable.', 'err'); redirect('appli.php'); }
            header('Content-Type: application/json');
            header('Content-Disposition: attachment; filename="' . $name . '"');
            readfile($path);
            exit;
    }
}

$scheme = ((!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') || (($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https')) ? 'https' : 'http';
$siteUrl = $scheme . '://' . ($_SERVER['HTTP_HOST'] ?? 'votre-site.fr') . rtrim(dirname(dirname($_SERVER['SCRIPT_NAME'] ?? '/admin/appli.php')), '/\\') . '/';
$hasToken = setting('app_token_hash') !== '';
$last = setting('app_last_sync');
$backups = glob(DATA_DIR . '/app-backups/*.json') ?: [];
rsort($backups);
$counts = [
    'Clients' => (int) val('SELECT COUNT(*) FROM clients'),
    'Machines' => (int) val('SELECT COUNT(*) FROM equipment'),
    'RDV à venir' => (int) val("SELECT COUNT(*) FROM interventions WHERE status = 'planned' AND date >= ?", [date('Y-m-d')]),
];
shell_start('admin', 'Appli iPhone', 'appli', $a);
?>
<?php if ($newCode): ?>
<div class="card code-card" style="margin-bottom:18px">
  <div class="card-h"><h2><?= icon('lock') ?> Votre code de connexion</h2><span class="badge b-ok">Nouveau</span></div>
  <p class="muted">Dans l’appli GymRénov : <b>Réglages → Site GymRénov</b>, saisissez :</p>
  <div class="grid g2" style="margin:12px 0">
    <div><span class="f">Adresse du site</span><div class="lcd mono" id="u"><?= e($siteUrl) ?></div><button class="btn ghost sm" type="button" data-copy="#u">Copier</button></div>
    <div><span class="f">Code de connexion</span><div class="lcd mono" id="t"><?= e($newCode) ?></div><button class="btn ghost sm" type="button" data-copy="#t">Copier</button></div>
  </div>
  <p class="hint">Ce code ne s’affiche qu’une fois. L’appli le garde dans le trousseau de l’iPhone : vous n’aurez plus à vous connecter. Générer un nouveau code déconnecte l’ancien.</p>
</div>
<?php endif; ?>

<div class="cols">
  <div class="card">
    <div class="card-h"><h2><?= icon('phone') ?> Synchronisation</h2><?= $hasToken ? '<span class="badge b-ok">Activée</span>' : '<span class="badge b-pending">À activer</span>' ?></div>
    <p>L’appli iPhone et le site partagent les mêmes <b>clients</b>, <b>machines</b> et <b>interventions</b>. Une modification faite d’un côté apparaît de l’autre à la synchro suivante. L’appli se synchronise toute seule à l’ouverture, après chaque modification et toutes les minutes.</p>
    <p class="muted">Dernière synchro : <b><?= $last ? e(fr_date($last, true)) . ' à ' . e(date('H:i', strtotime($last))) : 'jamais' ?></b><?= setting('app_last_device') ? ' · ' . e(setting('app_last_device')) : '' ?></p>
    <div class="row-actions" style="margin-top:12px">
      <form method="post"><?= csrf_field() ?><input type="hidden" name="action" value="token"><button class="btn" type="submit"<?= $hasToken ? ' data-confirm="Générer un nouveau code ? L’appli devra être reconnectée avec ce nouveau code."' : '' ?>><?= $hasToken ? 'Générer un nouveau code' : 'Générer le code de connexion' ?></button></form>
      <?php if ($hasToken): ?><form method="post"><?= csrf_field() ?><input type="hidden" name="action" value="revoke"><button class="btn ghost sm" type="submit" data-confirm="Couper la synchronisation de l’appli ?">Couper la synchro</button></form><?php endif; ?>
    </div>
  </div>
  <div class="card">
    <div class="card-h"><h2><?= icon('list') ?> Ce qui est partagé</h2></div>
    <div class="kpis" style="display:grid;grid-template-columns:repeat(3,1fr);gap:10px;margin-bottom:12px">
      <?php foreach ($counts as $l => $n): ?><div class="lcd" style="text-align:center"><div class="mono" style="font-size:1.6rem;font-weight:700"><?= $n ?></div><div style="font-size:.72rem;text-transform:uppercase;letter-spacing:.06em"><?= e($l) ?></div></div><?php endforeach; ?>
    </div>
    <ul class="muted" style="margin:0;padding-left:20px;line-height:1.6">
      <li>Fiches clients : nom, type, contact, téléphone, e-mail, adresse, notes.</li>
      <li>Machines : nom, marque, modèle, n° de série, état, version du moniteur, notes (et toutes les fiches détaillées de l’appli).</li>
      <li>Interventions : date et heure, tâches, notes, réalisée ou non. Les séries du planning arrivent dans l’appli.</li>
      <li>Devis, factures Qonto, contrats, inventaires : restent dans l’appli, et sont copiés ici à chaque <b>sauvegarde</b>.</li>
    </ul>
  </div>
</div>

<div class="card" style="margin-top:18px">
  <div class="card-h"><h2><?= icon('download') ?> Sauvegardes complètes de l’appli</h2></div>
  <?php if (!$backups): ?>
    <p class="muted">Aucune pour l’instant. L’appli en envoie une automatiquement chaque jour (et depuis <b>Réglages → Site GymRénov → Sauvegarder sur le site</b>). Les 20 dernières sont gardées.</p>
  <?php else: ?>
    <p class="muted" style="margin-bottom:10px">Pour tout récupérer sur un nouvel iPhone : téléchargez la plus récente, puis dans l’appli <b>Réglages → Restaurer une sauvegarde</b>.</p>
    <div class="tablewrap"><table class="mtable"><tbody>
      <?php foreach (array_slice($backups, 0, 20) as $f): $n = basename($f); ?>
      <tr><td class="mono"><?= e($n) ?></td><td class="muted"><?= e(number_format(filesize($f) / 1024, 0, ',', ' ')) ?> Ko</td>
        <td style="text-align:right"><form method="post"><?= csrf_field() ?><input type="hidden" name="action" value="download"><input type="hidden" name="file" value="<?= e($n) ?>"><button class="btn ghost sm" type="submit"><?= icon('download') ?> Télécharger</button></form></td></tr>
      <?php endforeach; ?>
    </tbody></table></div>
  <?php endif; ?>
</div>
<script>
document.querySelectorAll('[data-copy]').forEach(function (b) {
  b.addEventListener('click', function () {
    var t = document.querySelector(b.dataset.copy).textContent.trim();
    (navigator.clipboard ? navigator.clipboard.writeText(t) : Promise.reject()).then(function () { b.textContent = 'Copié ✓'; }, function () {});
  });
});
</script>
<?php shell_end();
