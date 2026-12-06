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
        case 'fv_save':
            $url = trim(post('fv_url'));
            $url = preg_replace('#^webcal://#i', 'https://', $url);
            if ($url !== '' && !preg_match('#^https?://[^\s]+$#i', $url)) { flash('Le lien du planning Fred et Vitres doit commencer par https://', 'err'); redirect('appli.php#fredvitres'); }
            set_setting('fv_feed_url', $url);
            if ($url === '') { q("DELETE FROM busy WHERE source = 'fv'"); set_setting('fv_error', ''); set_setting('fv_count', '0'); flash('Lien retiré : les rendez-vous Fred et Vitres ne bloquent plus GymRénov.', 'info'); redirect('appli.php#fredvitres'); }
            // fall through : lecture immédiate
        case 'fv_refresh':
            $err = fv_refresh(true);
            if ($err) flash('Lecture du planning Fred et Vitres impossible : ' . $err . '.', 'err');
            else flash((int) val("SELECT COUNT(*) FROM busy WHERE source = 'fv'") . ' rendez-vous Fred et Vitres lus : ces créneaux sont maintenant pris pour GymRénov.');
            redirect('appli.php#fredvitres');
        case 'fv_token_new':
            set_setting('fv_export_token', bin2hex(random_bytes(16)));
            flash('Nouveau lien créé : l’ancien ne marche plus. Recolle le nouveau dans le planning Fred et Vitres.', 'info');
            redirect('appli.php#fredvitres');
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
$fvUrl = fv_feed_url();
$fvExport = $siteUrl . 'api/occupe.php?k=' . fv_export_token();
$fvCount = (int) val("SELECT COUNT(*) FROM busy WHERE source = 'fv' AND end_at >= ?", [date('Y-m-d')]);
$fvNext = all("SELECT * FROM busy WHERE source = 'fv' AND end_at >= ? ORDER BY start_at LIMIT 8", [date('Y-m-d H:i:s')]);
$gymNext = array_slice(gym_busy_export(date('Y-m-d'), date('Y-m-d', strtotime('+60 days'))), 0, 8);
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
  <h3 style="margin-bottom:6px">Vos autres rendez-vous (perso, Google…)</h3>
  <p class="muted">À chaque synchro, l’appli envoie au site les créneaux <b>occupés</b> des autres calendriers de l’iPhone (y compris votre Google Agenda s’il est ajouté dans <b>Réglages → Calendrier → Comptes</b>). Seuls les horaires et le titre servent à bloquer : vos clients voient juste « complet ». Le planning Fred et Vitres, lui, est lu directement sur son site : <a class="link" href="#fredvitres">voir plus bas</a>.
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

<div class="card" id="fredvitres" style="margin-top:18px">
  <div class="card-h"><h2><?= icon('refresh') ?> Fred et Vitres ⇄ GymRénov : un seul planning</h2></div>
  <p class="muted">Les deux plannings se bloquent l’un l’autre : un rendez-vous Fred et Vitres rend le créneau <b>complet</b> pour les clients GymRénov, et un rendez-vous GymRénov bloque la date dans Fred et Vitres. Les clients ne voient jamais le détail, seulement « complet ».</p>

  <h3 style="margin:16px 0 6px">1. Fred et Vitres → GymRénov</h3>
  <p class="muted">Collez ici le lien d’agenda de votre planning Fred et Vitres (lien d’abonnement <b>.ics</b>, ou liste JSON des rendez-vous). Le site le relit tout seul toutes les 10 minutes.</p>
  <form method="post" class="grid g3" style="align-items:end;margin-top:8px">
    <?= csrf_field() ?><input type="hidden" name="action" value="fv_save">
    <div class="field" style="grid-column:1/-2"><label class="f" for="fvu">Lien du planning Fred et Vitres</label><input id="fvu" type="url" name="fv_url" value="<?= e($fvUrl) ?>" placeholder="https://app.fredetvitres.fr/rendez-vous/api/…"></div>
    <div class="field"><button class="btn block" type="submit">Enregistrer et lire</button></div>
  </form>
  <?php if ($fvUrl !== ''): ?>
    <?php if (setting('fv_error') !== ''): ?><p class="flash flash-err" style="margin:8px 0 0">Dernière lecture en échec : <?= e(setting('fv_error')) ?>. Les créneaux déjà connus restent bloqués.</p><?php endif; ?>
    <p class="muted" style="margin-top:8px"><b><?= $fvCount ?></b> rendez-vous Fred et Vitres à venir bloquent GymRénov<?= setting('fv_last_ok') ? ' · dernière lecture réussie le ' . e(fr_short(setting('fv_last_ok'))) . ' à ' . e(substr(setting('fv_last_ok'), 11, 5)) : '' ?>.</p>
    <?php if ($fvNext): ?><ul class="muted" style="padding-left:18px;margin:6px 0"><?php foreach ($fvNext as $b): ?><li><?= e(ucfirst(fr_date(substr($b['start_at'], 0, 10), true))) ?><?= $b['all_day'] ? ' · journée' : ' · ' . e(substr($b['start_at'], 11, 5) . '–' . substr($b['end_at'], 11, 5)) ?> · <?= e($b['title']) ?></li><?php endforeach; ?></ul><?php endif; ?>
    <form method="post"><?= csrf_field() ?><input type="hidden" name="action" value="fv_refresh"><button class="btn ghost sm" type="submit">Relire maintenant</button></form>
  <?php endif; ?>

  <div class="hr" style="margin:16px 0;border-top:1px solid var(--line)"></div>
  <h3 style="margin-bottom:6px">2. GymRénov → Fred et Vitres</h3>
  <p class="muted">Le planning Fred et Vitres lit ce lien pour bloquer les dates prises par GymRénov : interventions, jours bloqués ici et demandes de clients en attente. Ajoutez <span class="mono">&amp;format=ics</span> à la fin pour l’avoir en agenda .ics.</p>
  <div style="margin-top:8px"><span class="f">Lien à coller dans Fred et Vitres</span><div class="lcd mono" id="fvx" style="word-break:break-all"><?= e($fvExport) ?></div><button class="btn ghost sm" type="button" data-copy="#fvx">Copier</button></div>
  <p class="muted" style="margin-top:8px"><?= setting('fv_export_last_read') ? 'Lu par Fred et Vitres pour la dernière fois le ' . e(fr_short(setting('fv_export_last_read'))) . ' à ' . e(substr(setting('fv_export_last_read'), 11, 5)) . '.' : 'Pas encore lu par Fred et Vitres.' ?></p>
  <?php if ($gymNext): ?><p class="muted" style="margin-top:6px">Prochaines dates envoyées :</p><ul class="muted" style="padding-left:18px;margin:6px 0"><?php foreach ($gymNext as $b): ?><li><?= e(ucfirst(fr_date($b['date'], true))) ?><?= $b['allDay'] ? ' · journée' : ' · ' . e(date('H:i', strtotime($b['start'])) . '–' . date('H:i', strtotime($b['end']))) ?> · <?= e($b['title']) ?></li><?php endforeach; ?></ul><?php endif; ?>
  <form method="post" style="margin-top:10px"><?= csrf_field() ?><input type="hidden" name="action" value="fv_token_new"><button class="btn ghost sm" type="submit" data-confirm="Créer un nouveau lien ? L’ancien arrêtera de fonctionner dans Fred et Vitres.">Changer ce lien</button></form>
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
