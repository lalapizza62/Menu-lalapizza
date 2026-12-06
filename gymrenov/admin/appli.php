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
        case 'dispo':
            $days = array_values(array_intersect(array_map('strval', (array) ($_POST['closed'] ?? [])), ['0','1','2','3','4','5','6']));
            set_setting('closed_days', implode(',', $days));
            set_setting('visit_minutes', (string) max(30, min(600, (int) post('visit_minutes'))));
            flash('Disponibilités enregistrées.');
            redirect('appli.php#agenda');
        case 'ics_new':
            set_setting('ics_token', bin2hex(random_bytes(16)));
            flash('Nouveau lien d’agenda créé : l’ancien ne marche plus, réabonnez le téléphone et Google Agenda.', 'info');
            redirect('appli.php#agenda');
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
$icsUrl = $siteUrl . 'agenda.php?k=' . ics_token();
$webcal = preg_replace('#^https?://#', 'webcal://', $icsUrl);
$phoneBusy = (int) val("SELECT COUNT(*) FROM busy WHERE source = 'phone' AND end_at >= ?", [date('Y-m-d')]);
$lastBusy = setting('app_last_busy');
$closed = closed_days();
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

<div class="card" id="agenda" style="margin-top:18px">
  <div class="card-h"><h2><?= icon('calendar') ?> Mon planning sur le téléphone et Google Agenda (Gmail)</h2></div>
  <p class="muted">Ce lien d’abonnement affiche toutes les interventions GymRénov et vos jours bloqués dans l’agenda de votre choix. Il se met à jour tout seul (environ toutes les heures).</p>
  <div style="margin-top:12px">
    <div><span class="f">Lien d’abonnement</span><div class="lcd mono" id="ics" style="word-break:break-all"><?= e($icsUrl) ?></div><button class="btn ghost sm" type="button" data-copy="#ics">Copier</button></div>
  </div>
  <div class="grid g2" style="margin-top:14px">
    <div><h3 style="margin-bottom:6px">Google Agenda / Gmail</h3>
      <ol class="muted" style="padding-left:18px;line-height:1.6"><li>Sur un ordinateur, ouvrez <b>calendar.google.com</b>.</li><li>À gauche, <b>Autres agendas → + → À partir de l’URL</b>.</li><li>Collez le lien ci-dessus, puis <b>Ajouter un agenda</b>.</li></ol></div>
    <div><h3 style="margin-bottom:6px">iPhone</h3>
      <p class="muted">L’appli GymRénov met déjà vos rendez-vous dans le calendrier orange <b>« GymRénov »</b> de l’iPhone : pas besoin de vous abonner en plus (sinon ils apparaîtraient en double). Sur un autre téléphone ou iPad : <a href="<?= e($webcal) ?>">touchez ici pour s’abonner</a>.</p></div>
  </div>
  <div class="hr" style="margin:16px 0;border-top:1px solid var(--line)"></div>
  <h3 style="margin-bottom:6px">Vos autres rendez-vous (Fred et Vitres, perso…)</h3>
  <p class="muted">À chaque synchro, l’appli envoie au site les créneaux <b>occupés</b> des autres calendriers de l’iPhone (y compris votre Google Agenda s’il est ajouté dans <b>Réglages → Calendrier → Comptes</b>). Seuls les horaires et le titre servent à bloquer : vos clients voient juste « complet ».
    <br><?= $phoneBusy ? '<b>' . $phoneBusy . '</b> créneau(x) occupé(s) reçu(s) de l’iPhone' . ($lastBusy ? ' · dernière mise à jour le ' . e(fr_short($lastBusy)) : '') . '.' : 'Rien reçu pour l’instant : faites une synchro depuis l’appli (version 5.1).' ?></p>
  <form method="post" style="margin-top:14px"><?= csrf_field() ?><input type="hidden" name="action" value="dispo">
    <span class="f-lbl">Jours où vous ne travaillez jamais (fermé pour les clients)</span>
    <div class="slot-pick" style="margin:6px 0 12px">
      <?php foreach (['1' => 'Lun', '2' => 'Mar', '3' => 'Mer', '4' => 'Jeu', '5' => 'Ven', '6' => 'Sam', '0' => 'Dim'] as $k => $l): ?><label><input type="checkbox" name="closed[]" value="<?= $k ?>"<?= in_array((int) $k, $closed, true) ? ' checked' : '' ?>> <?= $l ?></label><?php endforeach; ?>
    </div>
    <div class="field" style="max-width:280px"><label class="f" for="vm">Durée d’une intervention avec heure (minutes)</label><input id="vm" type="number" name="visit_minutes" min="30" max="600" step="15" value="<?= (int) visit_minutes() ?>"></div>
    <div class="row-actions"><button class="btn" type="submit">Enregistrer</button><a class="btn ghost sm" href="planning.php#dispo">Bloquer des jours</a></div>
  </form>
  <form method="post" style="margin-top:10px"><?= csrf_field() ?><input type="hidden" name="action" value="ics_new"><button class="btn ghost sm" type="submit" data-confirm="Créer un nouveau lien ? L’ancien arrêtera de fonctionner.">Changer le lien d’agenda</button></form>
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
