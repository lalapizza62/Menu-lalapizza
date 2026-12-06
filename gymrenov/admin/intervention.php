<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$a = require_admin();

$id = (int) (get('id') ?: post('id'));
$iv = one('SELECT i.*, c.company, c.id AS cid FROM interventions i JOIN clients c ON c.id = i.client_id WHERE i.id = ?', [$id]);
if (!$iv) { flash('Intervention introuvable.', 'err'); redirect('planning.php'); }
$self = 'intervention.php?id=' . $id;

if (is_post()) {
    csrf_check();
    $action = post('action');

    if ($action === 'save') {
        $date = post('date'); $time = post('time'); $title = mb_substr(post('title'), 0, 160); $details = post('details'); $status = post('status');
        if (!preg_match('/^\d{4}-\d{2}-\d{2}$/', $date) || $title === '' || !isset(STATUSES[$status])) { flash('Date et prestation obligatoires.', 'err'); redirect($self); }
        if ($time !== '' && !preg_match('/^\d{2}:\d{2}$/', $time)) $time = '';
        q('UPDATE interventions SET date = ?, time = ?, title = ?, details = ?, status = ?, done_at = CASE WHEN ? = \'done\' THEN COALESCE(done_at, ?) ELSE NULL END WHERE id = ?',
          [$date, $time ?: null, $title, $details, $status, $status, now(), $id]);
        $n = 0;
        if (post('series') === '1' && $iv['series_id']) {
            $n = q("UPDATE interventions SET time = ?, title = ?, details = ? WHERE series_id = ? AND date > ? AND status = 'planned' AND id <> ?",
                   [$time ?: null, $title, $details, $iv['series_id'], $iv['date'], $id])->rowCount();
            // les prochaines dates créées automatiquement reprendront ces réglages
            q('UPDATE series SET time = ?, title = ?, details = ? WHERE id = ?', [$time ?: null, $title, $details, $iv['series_id']]);
        }
        flash('Intervention enregistrée.' . ($n ? " $n intervention(s) suivante(s) de la série mises à jour." : ''));
        redirect($self);
    }

    if ($action === 'report') {
        db()->beginTransaction();
        q('UPDATE interventions SET report = ?, observations = ? WHERE id = ?', [post('report'), post('observations'), $id]);
        $oldTasks = [];
        foreach (all('SELECT equipment_id, tasks FROM intervention_items WHERE intervention_id = ?', [$id]) as $o) $oldTasks[(int) $o['equipment_id']] = $o['tasks'];
        q('DELETE FROM intervention_items WHERE intervention_id = ?', [$id]);
        $treated = $_POST['treated'] ?? []; $states = $_POST['state'] ?? []; $notes = $_POST['note'] ?? []; $fw = $_POST['fw'] ?? [];
        $syncState = post('sync_state') === '1';
        foreach ((array) $treated as $eid => $_) {
            $eid = (int) $eid;
            if (!one('SELECT id FROM equipment WHERE id = ? AND client_id = ?', [$eid, $iv['cid']])) continue;
            $st = isset(STATES[$states[$eid] ?? '']) ? $states[$eid] : 'ok';
            q('INSERT INTO intervention_items(intervention_id, equipment_id, state, note, tasks) VALUES(?,?,?,?,?)', [$id, $eid, $st, mb_substr(trim((string) ($notes[$eid] ?? '')), 0, 500), $oldTasks[$eid] ?? null]);
            if ($syncState) q('UPDATE equipment SET state = ? WHERE id = ?', [$st, $eid]);
            if (!empty($fw[$eid])) q('UPDATE equipment SET firmware_ok = 1, firmware_date = ? WHERE id = ?', [$iv['date'], $eid]);
        }
        db()->commit();
        $added = 0; $bad = 0;
        foreach (files_list('photos') as $f) {
            if (($f['error'] ?? 0) === UPLOAD_ERR_NO_FILE) continue;
            if ($r = save_upload($f, 'interventions')) { q('INSERT INTO intervention_photos(intervention_id, file) VALUES(?,?)', [$id, $r[0]]); $added++; }
            else $bad++;
        }
        if ($bad) flash("$bad photo(s) refusée(s) : format non reconnu ou fichier trop lourd (" . ini_get('upload_max_filesize') . ' max).', 'err');
        if (post('finish') === '1') q("UPDATE interventions SET status = 'done', done_at = COALESCE(done_at, ?) WHERE id = ?", [now(), $id]);
        flash(post('finish') === '1' ? 'Compte rendu publié : le client le voit dans son historique.' : 'Compte rendu enregistré.' . ($added ? " $added photo(s) ajoutée(s)." : ''));
        redirect($self . '#rapport');
    }

    if ($action === 'delphoto') {
        $p = one('SELECT * FROM intervention_photos WHERE id = ? AND intervention_id = ?', [(int) post('photo_id'), $id]);
        if ($p) { delete_upload($p['file']); q('DELETE FROM intervention_photos WHERE id = ?', [$p['id']]); flash('Photo supprimée.', 'info'); }
        redirect($self . '#rapport');
    }

    if ($action === 'delete') {
        $scope = post('scope');
        $ids = $scope === 'following' && $iv['series_id']
            ? array_column(all('SELECT id FROM interventions WHERE series_id = ? AND date >= ?', [$iv['series_id'], $iv['date']]), 'id')
            : [$id];
        if ($scope === 'following' && $iv['series_id']) {
            q('UPDATE series SET active = 0, until = ? WHERE id = ?', [date('Y-m-d', strtotime($iv['date'] . ' -1 day')), $iv['series_id']]);
        }
        foreach ($ids as $did) {
            foreach (all('SELECT file FROM intervention_photos WHERE intervention_id = ?', [$did]) as $p) delete_upload($p['file']);
            foreach (all('SELECT id, file FROM documents WHERE intervention_id = ?', [$did]) as $d) { delete_document_file($d['file']); q('DELETE FROM documents WHERE id = ?', [$d['id']]); }
            q('DELETE FROM interventions WHERE id = ?', [$did]);
        }
        flash(count($ids) . ' intervention(s) supprimée(s).', 'info');
        redirect('planning.php?m=' . substr($iv['date'], 0, 7));
    }
    redirect($self);
}

$equip = all('SELECT e.*, m.family, m.brand, m.name AS model_name FROM equipment e LEFT JOIN models m ON m.id = e.model_id
              WHERE e.client_id = ? ORDER BY ' . FAM_ORDER . ', e.sort, e.id', [$iv['cid']]);
$items = [];
foreach (all('SELECT * FROM intervention_items WHERE intervention_id = ?', [$id]) as $it) $items[$it['equipment_id']] = $it;
$photos = all('SELECT * FROM intervention_photos WHERE intervention_id = ? ORDER BY id', [$id]);
$req = one("SELECT * FROM requests WHERE intervention_id = ? AND status = 'pending'", [$id]);
$rapport = one("SELECT id FROM documents WHERE intervention_id = ? AND type = 'rapport' ORDER BY id DESC LIMIT 1", [$id]);
$seriesCount = $iv['series_id'] ? (int) val('SELECT COUNT(*) FROM interventions WHERE series_id = ? AND date > ?', [$iv['series_id'], $iv['date']]) : 0;

shell_start('admin', $iv['company'], 'planning', $a);
?>
<p class="row-actions" style="margin:-12px 0 20px">
  <a class="link" href="planning.php?m=<?= e(substr($iv['date'], 0, 7)) ?>">← Planning</a>
  <a class="link" href="client.php?id=<?= (int) $iv['cid'] ?>">Fiche client</a>
  <a class="btn sm" href="app.php?c=<?= (int) $iv['cid'] ?>&amp;i=<?= $id ?>&amp;step=inter"><?= icon('doc', 16) ?> Fiches d’intervention dans l’appli</a>
  <?php if ($rapport): ?><a class="btn ghost sm" href="../doc.php?id=<?= (int) $rapport['id'] ?>" target="_blank" rel="noopener"><?= icon('download', 16) ?> Rapport PDF</a><?php endif; ?>
  <?php if (!empty($iv['tech'])): ?><span class="badge">Technicien : <?= e($iv['tech']) ?></span><?php endif; ?>
  <?= status_badge($iv['status']) ?>
  <?php if ($iv['series_id']): ?><span class="badge b-info"><?= e(series_label($iv['series_id'])) ?> · <?= $seriesCount ?> suivante<?= $seriesCount > 1 ? 's' : '' ?></span><?php endif; ?>
</p>

<?php if ($req): ?>
  <div class="req-box" style="margin:0 0 18px">
    <b>Demande de modification du client en attente</b> —
    <?= $req['kind'] === 'date' ? 'nouvelle date : ' . e(fr_date($req['new_date'], true)) . ($req['new_time'] ? ' à ' . e(substr($req['new_time'], 0, 5)) : '') : 'nouvelle prestation : ' . e($req['new_title']) ?>.
    <a class="link" href="demandes.php#q<?= (int) $req['id'] ?>">Traiter la demande →</a>
  </div>
<?php endif; ?>

<div class="cols">
  <form class="card" method="post">
    <?= csrf_field() ?><input type="hidden" name="action" value="save"><input type="hidden" name="id" value="<?= $id ?>">
    <div class="card-h"><h2><?= icon('calendar') ?> Planification</h2></div>
    <div class="grid g3">
      <div class="field"><label class="f" for="d">Date</label><input id="d" type="date" name="date" required value="<?= e($iv['date']) ?>"></div>
      <div class="field"><label class="f" for="t">Heure</label><input id="t" type="time" name="time" value="<?= e(substr((string) $iv['time'], 0, 5)) ?>"></div>
      <div class="field"><label class="f" for="s">Statut</label><select id="s" name="status"><?php foreach (STATUSES as $k => $l): ?><option value="<?= $k ?>"<?= $iv['status'] === $k ? ' selected' : '' ?>><?= e($l) ?></option><?php endforeach; ?></select></div>
    </div>
    <div class="field"><label class="f" for="ti">Prestation</label><input id="ti" type="text" name="title" required list="prestations" value="<?= e($iv['title']) ?>"><?= prestation_datalist() ?></div>
    <div class="field"><label class="f" for="de">Détail de ce qui sera fait (visible par le client)</label><textarea id="de" name="details" rows="5"><?= e($iv['details']) ?></textarea></div>
    <?php if ($seriesCount): ?><label class="check field"><input type="checkbox" name="series" value="1"> Appliquer l’heure, la prestation et le détail aux <?= $seriesCount ?> interventions suivantes de la série</label><?php endif; ?>
    <button class="btn" type="submit">Enregistrer</button>
  </form>

  <form class="card" method="post" data-confirm="Supprimer définitivement ?">
    <?= csrf_field() ?><input type="hidden" name="action" value="delete"><input type="hidden" name="id" value="<?= $id ?>">
    <div class="card-h"><h2><?= icon('trash') ?> Supprimer</h2></div>
    <?php if ($iv['series_id']): ?>
      <div class="field"><label class="check"><input type="radio" name="scope" value="one" checked> Cette intervention uniquement</label></div>
      <div class="field"><label class="check"><input type="radio" name="scope" value="following"> Celle-ci et toutes les suivantes (arrête la série)</label></div>
    <?php else: ?><input type="hidden" name="scope" value="one"><p class="muted" style="margin-bottom:14px">Le compte rendu et les photos seront aussi supprimés.</p><?php endif; ?>
    <button class="btn danger" type="submit">Supprimer</button>
  </form>
</div>

<form class="card" id="rapport" method="post" enctype="multipart/form-data" style="margin-top:18px">
  <?= csrf_field() ?><input type="hidden" name="action" value="report"><input type="hidden" name="id" value="<?= $id ?>">
  <div class="card-h"><h2><?= icon('history') ?> Compte rendu d’intervention</h2><span class="muted">Visible par le client dès que l’intervention est « Réalisée »</span></div>
  <div class="field"><label class="f" for="rep">Ce qui a été fait</label><textarea id="rep" name="report" rows="6" placeholder="Ex. : Nettoyage et désinfection des 8 rameurs, aspiration des ventilateurs, chaînes graissées et tendues, piles PM5 changées sur les rameurs 3 et 7."><?= e($iv['report']) ?></textarea></div>
  <div class="field"><label class="f" for="obs">Ce que j’ai remarqué / à prévoir</label><textarea id="obs" name="observations" rows="3" placeholder="Ex. : sangle droite du rameur 4 usée, à remplacer au prochain passage."><?= e($iv['observations']) ?></textarea></div>

  <p class="f-lbl" style="margin-top:8px">Machines traitées</p>
  <?php if (!$equip): ?>
    <p class="empty">Aucune machine dans l’inventaire de ce client. <a class="link" href="client.php?id=<?= (int) $iv['cid'] ?>#materiel">Ajouter du matériel</a></p>
  <?php else: ?>
    <div class="row-actions" style="margin-bottom:10px">
      <button type="button" class="btn ghost sm" onclick="document.querySelectorAll('.tr-cb').forEach(c=>c.checked=true)">Tout cocher</button>
      <button type="button" class="btn ghost sm" onclick="document.querySelectorAll('.tr-cb').forEach(c=>c.checked=false)">Tout décocher</button>
    </div>
    <div class="tablewrap"><table class="mtable">
      <thead><tr><th>Traitée</th><th>Machine</th><th>N° série</th><th>État constaté</th><th>Programme mis à jour</th><th>Remarque</th></tr></thead>
      <tbody>
      <?php foreach ($equip as $eq): $it = $items[$eq['id']] ?? null; $st = $it['state'] ?? $eq['state']; ?>
        <tr>
          <td><input class="tr-cb" type="checkbox" name="treated[<?= (int) $eq['id'] ?>]" value="1" style="width:22px;height:22px;accent-color:var(--brand)"<?= $it || !$items ? ' checked' : '' ?> aria-label="Machine traitée"></td>
          <td><b><?= e($eq['label'] ?: FAMILY_ONE[$eq['family'] ?? 'other']) ?></b><br><span class="dim" style="font-size:13px"><?= e(trim($eq['brand'] . ' ' . $eq['model_name'])) ?></span></td>
          <td class="mono" style="font-size:13px"><?= e($eq['serial'] ?: '—') ?></td>
          <td><div class="seg"><?php foreach (STATES as $k => $l): ?><label><input type="radio" name="state[<?= (int) $eq['id'] ?>]" value="<?= $k ?>"<?= $st === $k ? ' checked' : '' ?>><span><?= e($l) ?></span></label><?php endforeach; ?></div></td>
          <td><label class="switch"><input type="checkbox" name="fw[<?= (int) $eq['id'] ?>]" value="1"><span class="tr"></span></label> <?= (int) $eq['firmware_ok'] ? '<span class="dim" style="font-size:12px">déjà à jour</span>' : '' ?></td>
          <td><input type="text" name="note[<?= (int) $eq['id'] ?>]" value="<?= e($it['note'] ?? '') ?>" placeholder="Remarque" style="min-width:180px"></td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table></div>
    <label class="check" style="margin:14px 0 4px"><input type="checkbox" name="sync_state" value="1" checked> Reporter l’état constaté dans l’inventaire « Mon matériel » du client</label>
  <?php endif; ?>

  <p class="f-lbl" style="margin-top:20px">Photos</p>
  <?php if ($photos): ?>
    <div class="photos" style="margin-bottom:14px">
      <?php foreach ($photos as $p): ?>
        <div class="ph"><img src="<?= e(url($p['file'])) ?>" alt="" loading="lazy">
          <button type="submit" form="del<?= (int) $p['id'] ?>" aria-label="Supprimer la photo" data-confirm="Supprimer cette photo ?"><?= icon('trash', 14) ?></button></div>
      <?php endforeach; ?>
    </div>
  <?php endif; ?>
  <input type="file" name="photos[]" accept="image/*" multiple>
  <p class="hint">Vous pouvez en sélectionner plusieurs d’un coup, directement depuis le téléphone.</p>

  <div class="row-actions" style="margin-top:22px">
    <button class="btn ghost" type="submit">Enregistrer le brouillon</button>
    <button class="btn ok" type="submit" name="finish" value="1"><?= icon('check', 18) ?> Enregistrer et marquer réalisée</button>
  </div>
</form>
<?php foreach ($photos as $p): ?>
  <form id="del<?= (int) $p['id'] ?>" method="post" hidden><?= csrf_field() ?><input type="hidden" name="action" value="delphoto"><input type="hidden" name="id" value="<?= $id ?>"><input type="hidden" name="photo_id" value="<?= (int) $p['id'] ?>"></form>
<?php endforeach; ?>
<?php shell_end();
