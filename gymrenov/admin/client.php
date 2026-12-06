<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$a = require_admin();

$id = (int) (get('id') ?: post('id'));
$c = one('SELECT * FROM clients WHERE id = ?', [$id]);
if (!$c) { flash('Client introuvable.', 'err'); redirect('clients.php'); }
$self = 'client.php?id=' . $id;

if (is_post()) {
    csrf_check();
    switch (post('action')) {
        case 'info':
            $email = mb_strtolower(post('email'));
            if (post('company') === '' || ($email !== '' && !filter_var($email, FILTER_VALIDATE_EMAIL))) { flash('Nom obligatoire et e-mail valide (ou vide).', 'err'); break; }
            if ($email === '' && $c['password_hash']) { flash('Ce client a un accès à l’espace client : son e-mail (identifiant) ne peut pas être vide.', 'err'); break; }
            if ($email !== '' && one('SELECT id FROM clients WHERE email = ? AND id <> ?', [$email, $id])) { flash('Cette adresse e-mail est déjà utilisée par un autre client.', 'err'); break; }
            $street = post('street'); $zip = post('zip'); $city = post('city');
            q('UPDATE clients SET company = ?, contact = ?, email = ?, phone = ?, address = ?, street = ?, zip = ?, city = ?, kind = ?, siren = ?, notes = ?, active = ? WHERE id = ?',
              [mb_substr(post('company'), 0, 160), post('contact'), $email ?: null, post('phone'), trim($street . "\n" . trim($zip . ' ' . $city)), $street, $zip, $city,
               post('kind') === 'part' ? 'part' : 'pro', post('siren'), post('notes'), post('active') === '1' ? 1 : 0, $id]);
            flash('Informations enregistrées.');
            break;

        case 'resetpw':
            if (!$c['email']) { flash('Renseignez d’abord l’e-mail du client : c’est son identifiant de connexion.', 'err'); break; }
            $pw = post('password') ?: random_password();
            q('UPDATE clients SET password_hash = ?, must_change_pw = 1 WHERE id = ?', [password_hash($pw, PASSWORD_DEFAULT), $id]);
            $_SESSION['newpw'] = ['id' => $id, 'pw' => $pw];
            flash('Nouveau mot de passe provisoire créé.');
            break;

        case 'add_eq':
            $model = one('SELECT * FROM models WHERE id = ?', [(int) post('model_id')]);
            $qty = max(1, min(50, (int) post('qty')));
            if ($model) {
                $prefix = post('prefix') ?: FAMILY_ONE[$model['family']] ?? 'Appareil';
                $start = (int) val('SELECT COUNT(*) FROM equipment e JOIN models m ON m.id = e.model_id WHERE e.client_id = ? AND m.family = ?', [$id, $model['family']]);
                $sort = (int) val('SELECT COALESCE(MAX(sort), 0) FROM equipment WHERE client_id = ?', [$id]);
                for ($i = 1; $i <= $qty; $i++) {
                    q('INSERT INTO equipment(client_id, model_id, label, state, sort, created_at) VALUES(?,?,?,?,?,?)', [$id, $model['id'], $prefix . ' ' . ($start + $i), 'ok', $sort + $i, now()]);
                }
                flash("$qty × {$model['brand']} {$model['name']} ajouté(s). Complétez les numéros de série ci-dessous.");
            }
            redirect($self . '#materiel');

        case 'save_eq':
            $rows = $_POST['eq'] ?? [];
            $photos = files_list('eqphoto');
            foreach ((array) $rows as $eid => $r) {
                $eid = (int) $eid;
                $cur = one('SELECT * FROM equipment WHERE id = ? AND client_id = ?', [$eid, $id]);
                if (!$cur) continue;
                $fwDate = preg_match('/^\d{4}-\d{2}-\d{2}$/', (string) ($r['firmware_date'] ?? '')) ? $r['firmware_date'] : null;
                $fwOk = !empty($r['firmware_ok']) ? 1 : 0;
                if ($fwOk && !$cur['firmware_ok'] && !$fwDate) $fwDate = date('Y-m-d');
                q('UPDATE equipment SET label = ?, serial = ?, model_id = ?, firmware_ok = ?, firmware_version = ?, firmware_date = ?, state = ?, notes = ? WHERE id = ?', [
                    mb_substr(trim((string) ($r['label'] ?? '')), 0, 60), mb_substr(trim((string) ($r['serial'] ?? '')), 0, 80),
                    (int) ($r['model_id'] ?? $cur['model_id']) ?: null, $fwOk, mb_substr(trim((string) ($r['firmware_version'] ?? '')), 0, 40), $fwDate,
                    isset(STATES[$r['state'] ?? '']) ? $r['state'] : 'ok', mb_substr(trim((string) ($r['notes'] ?? '')), 0, 500), $eid,
                ]);
                if (!empty($r['delphoto']) && $cur['photo']) { delete_upload($cur['photo']); q('UPDATE equipment SET photo = NULL WHERE id = ?', [$eid]); }
                if (isset($photos[$eid]) && ($up = save_upload($photos[$eid], 'machines'))) {
                    delete_upload($cur['photo']);
                    q('UPDATE equipment SET photo = ? WHERE id = ?', [$up[0], $eid]);
                }
            }
            flash('Matériel enregistré.');
            redirect($self . '#materiel');

        case 'fw_all':
            q('UPDATE equipment SET firmware_ok = ?, firmware_date = CASE WHEN ? = 1 THEN ? ELSE firmware_date END WHERE client_id = ?', [(int) post('val'), (int) post('val'), date('Y-m-d'), $id]);
            flash((int) post('val') ? 'Tous les programmes sont marqués à jour.' : 'Tous les programmes sont marqués « à mettre à jour ».');
            redirect($self . '#materiel');

        case 'del_eq':
            $e = one('SELECT * FROM equipment WHERE id = ? AND client_id = ?', [(int) post('eq_id'), $id]);
            if ($e) { delete_upload($e['photo']); q('DELETE FROM equipment WHERE id = ?', [$e['id']]); flash('Machine retirée.', 'info'); }
            redirect($self . '#materiel');

        case 'doc_toggle':
            q('UPDATE documents SET visible = 1 - visible WHERE id = ? AND client_id = ?', [(int) post('doc_id'), $id]);
            redirect($self . '#documents');

        case 'doc_del':
            if ($d = one('SELECT * FROM documents WHERE id = ? AND client_id = ?', [(int) post('doc_id'), $id])) { delete_document_file($d['file']); q('DELETE FROM documents WHERE id = ?', [$d['id']]); flash('Document supprimé.', 'info'); }
            redirect($self . '#documents');

        case 'delete':
            if (post('confirm_name') !== $c['company']) { flash('Pour supprimer, recopiez exactement le nom du client.', 'err'); break; }
            foreach (all('SELECT p.file FROM intervention_photos p JOIN interventions i ON i.id = p.intervention_id WHERE i.client_id = ?', [$id]) as $p) delete_upload($p['file']);
            foreach (all('SELECT photo FROM equipment WHERE client_id = ?', [$id]) as $p) delete_upload($p['photo']);
            foreach (all('SELECT file FROM documents WHERE client_id = ?', [$id]) as $d) delete_document_file($d['file']);
            q('DELETE FROM clients WHERE id = ?', [$id]);
            flash('Client supprimé avec tout son historique.', 'info');
            redirect('clients.php');
    }
    redirect($self);
}

$models = all('SELECT m.* FROM models m ORDER BY ' . FAM_ORDER . ', m.sort, m.brand, m.name');
$equip = all('SELECT e.*, m.family, m.brand, m.name AS model_name, m.photo AS model_photo FROM equipment e LEFT JOIN models m ON m.id = e.model_id WHERE e.client_id = ? ORDER BY ' . FAM_ORDER . ', e.sort, e.id', [$id]);
$ivs = all("SELECT i.*, (SELECT COUNT(*) FROM requests r WHERE r.intervention_id = i.id AND r.status = 'pending') AS pending FROM interventions i WHERE client_id = ? ORDER BY date DESC, time DESC LIMIT 60", [$id]);
$docs = all('SELECT * FROM documents WHERE client_id = ? ORDER BY created_at DESC, id DESC', [$id]);
$newpw = ($_SESSION['newpw']['id'] ?? 0) === $id ? $_SESSION['newpw']['pw'] : null;
unset($_SESSION['newpw']);
$fwOk = count(array_filter($equip, fn($r) => (int) $r['firmware_ok'] === 1));
$loginUrl = (isset($_SERVER['HTTP_HOST']) ? ((!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') ? 'https://' : 'http://') . $_SERVER['HTTP_HOST'] . rtrim(dirname(dirname($_SERVER['SCRIPT_NAME'])), '/') : '') . '/espace/login.php';

shell_start('admin', $c['company'], 'clients', $a);
?>
<p class="row-actions" style="margin:-12px 0 20px">
  <a class="link" href="clients.php">← Clients</a>
  <a class="link" href="planning.php?client=<?= $id ?>#new">Planifier une intervention</a>
  <a class="btn sm" href="app.php?c=<?= $id ?>"><?= icon('doc', 16) ?> Devis &amp; intervention</a>
  <?php if (!empty($c['qonto_id'])): ?><span class="badge b-info">Lié à Qonto</span><?php endif; ?>
  <?= $c['active'] ? '<span class="badge b-ok">Accès actif</span>' : '<span class="badge b-refused">Accès désactivé</span>' ?>
  <?php if ($c['last_login']): ?><span class="badge">Dernière connexion : <?= e(fr_short($c['last_login'])) ?></span><?php endif; ?>
</p>

<?php if ($newpw): ?>
  <div class="card" style="border-color:var(--brand);margin-bottom:18px;box-shadow:0 0 40px -16px var(--brand-glow)">
    <div class="card-h"><h2><?= icon('lock') ?> Identifiants à transmettre au client</h2></div>
    <dl class="kv" style="grid-template-columns:auto 1fr;max-width:640px">
      <dt>Adresse</dt><dd style="text-align:left"><?= e($loginUrl) ?></dd>
      <dt>Identifiant</dt><dd style="text-align:left"><?= e($c['email']) ?></dd>
      <dt>Mot de passe provisoire</dt><dd style="text-align:left"><span class="secret"><?= e($newpw) ?></span></dd>
    </dl>
    <p class="hint" style="margin-top:12px">Notez-le maintenant : il ne sera plus affiché. Le client choisira son propre mot de passe à la première connexion.</p>
    <a class="btn ghost sm" style="margin-top:10px" href="mailto:<?= e($c['email']) ?>?subject=<?= rawurlencode('Votre espace client GymRénov') ?>&body=<?= rawurlencode("Bonjour,\n\nVotre espace client GymRénov est prêt : planning des interventions, comptes rendus et inventaire de vos machines.\n\nAdresse : $loginUrl\nIdentifiant : {$c['email']}\nMot de passe provisoire : $newpw\n\nVous choisirez votre propre mot de passe à la première connexion.\n\nÀ bientôt,\nGymRénov – " . setting('contact_phone')) ?>"><?= icon('mail', 16) ?> Préparer l’e-mail au client</a>
  </div>
<?php endif; ?>

<div class="cols">
  <form class="card" method="post">
    <?= csrf_field() ?><input type="hidden" name="action" value="info"><input type="hidden" name="id" value="<?= $id ?>">
    <div class="card-h"><h2><?= icon('user') ?> Informations</h2></div>
    <div class="grid g2">
      <div class="field"><label class="f" for="co">Box / salle</label><input id="co" type="text" name="company" required value="<?= e($c['company']) ?>"></div>
      <div class="field"><label class="f" for="ct">Contact</label><input id="ct" type="text" name="contact" value="<?= e($c['contact']) ?>"></div>
      <div class="field"><label class="f" for="em">E-mail (identifiant de l’espace client)</label><input id="em" type="email" name="email" value="<?= e($c['email']) ?>"></div>
      <div class="field"><label class="f" for="ph">Téléphone</label><input id="ph" type="tel" name="phone" value="<?= e($c['phone']) ?>"></div>
    </div>
    <?php $street = $c['street'] ?? ''; if ($street === '' && !$c['zip'] && !$c['city']) $street = str_replace(["\r", "\n"], ' ', (string) $c['address']); ?>
    <div class="field"><label class="f" for="ad">Adresse (rue)</label><input id="ad" type="text" name="street" value="<?= e($street) ?>"></div>
    <div class="grid" style="grid-template-columns:1fr 2fr">
      <div class="field"><label class="f" for="zp">Code postal</label><input id="zp" type="text" name="zip" inputmode="numeric" value="<?= e($c['zip']) ?>"></div>
      <div class="field"><label class="f" for="ci">Ville</label><input id="ci" type="text" name="city" value="<?= e($c['city']) ?>"></div>
    </div>
    <div class="grid g2">
      <div class="field"><label class="f" for="ki">Type</label><select id="ki" name="kind"><option value="pro">Professionnel</option><option value="part"<?= ($c['kind'] ?? '') === 'part' ? ' selected' : '' ?>>Particulier</option></select></div>
      <div class="field"><label class="f" for="si">SIREN</label><input id="si" type="text" name="siren" inputmode="numeric" value="<?= e($c['siren']) ?>"></div>
    </div>
    <div class="field"><label class="f" for="no">Notes internes (non visibles par le client)</label><textarea id="no" name="notes" rows="3"><?= e($c['notes']) ?></textarea></div>
    <label class="switch field"><input type="checkbox" name="active" value="1"<?= $c['active'] ? ' checked' : '' ?>><span class="tr"></span> Accès à l’espace client autorisé</label>
    <div><button class="btn" type="submit">Enregistrer</button></div>
  </form>
  <div class="stack">
    <form class="card" method="post">
      <?= csrf_field() ?><input type="hidden" name="action" value="resetpw"><input type="hidden" name="id" value="<?= $id ?>">
      <div class="card-h"><h2><?= icon('lock') ?> Mot de passe</h2></div>
      <p class="muted" style="margin-bottom:12px"><?= $c['password_hash'] ? 'Génère un nouveau mot de passe provisoire (le client devra le changer).' : '<b>Pas encore d’accès à l’espace client.</b> Renseignez son e-mail puis créez un mot de passe provisoire.' ?></p>
      <div class="row-actions"><input id="npw" type="text" name="password" placeholder="Automatique si vide" style="max-width:240px"><button type="button" class="btn ghost sm" data-genpw="npw">Générer</button></div>
      <?php if ($c['password_hash']): ?><button class="btn ghost" type="submit" style="margin-top:12px" data-confirm="Remplacer le mot de passe actuel du client ?">Réinitialiser</button>
      <?php else: ?><button class="btn" type="submit" style="margin-top:12px"<?= $c['email'] ? '' : ' disabled' ?>>Créer l’accès à l’espace client</button><?php endif; ?>
    </form>
    <div class="stats" style="grid-template-columns:1fr 1fr;margin:0">
      <?= lcd('Machines', (string) count($equip)) ?>
      <?= lcd('Prog. à jour', $fwOk . '/' . count($equip)) ?>
    </div>
  </div>
</div>

<!-- ============ Matériel ============ -->
<h2 class="section-t" id="materiel"><?= icon('machine', 24) ?> Matériel du client <a class="btn ghost sm" style="margin-left:auto" href="../export.php?what=materiel&amp;client=<?= $id ?>"><?= icon('download', 16) ?> PDF / image</a></h2>
<form class="card" method="post">
  <?= csrf_field() ?><input type="hidden" name="action" value="add_eq"><input type="hidden" name="id" value="<?= $id ?>">
  <div class="card-h"><h3><?= icon('plus') ?> Ajouter des machines</h3><a class="link" href="modeles.php">Gérer le catalogue (marques, modèles, photos) →</a></div>
  <div class="grid" style="grid-template-columns:2fr 1fr 1.4fr auto;align-items:end">
    <div class="field" style="margin:0"><label class="f" for="mo">Modèle</label>
      <select id="mo" name="model_id"><?php $fam = null; foreach ($models as $m): if ($fam !== $m['family']): if ($fam !== null) echo '</optgroup>'; $fam = $m['family']; echo '<optgroup label="' . e(FAMILIES[$fam] ?? $fam) . '">'; endif; ?>
        <option value="<?= (int) $m['id'] ?>"><?= e($m['brand'] . ' ' . $m['name']) ?></option><?php endforeach; if ($fam !== null) echo '</optgroup>'; ?></select></div>
    <div class="field" style="margin:0"><label class="f" for="qt">Nombre</label><input id="qt" type="number" name="qty" value="1" min="1" max="50"></div>
    <div class="field" style="margin:0"><label class="f" for="pf">Préfixe du numéro</label><input id="pf" type="text" name="prefix" placeholder="Auto (Rameur, SkiErg…)"></div>
    <button class="btn" type="submit">Ajouter</button>
  </div>
  <p class="hint">Les machines sont numérotées automatiquement (Rameur 1, Rameur 2…). Vous pouvez ensuite modifier chaque numéro.</p>
</form>

<?php if ($equip): ?>
<div class="row-actions" style="margin:16px 0">
  <form method="post"><?= csrf_field() ?><input type="hidden" name="action" value="fw_all"><input type="hidden" name="id" value="<?= $id ?>"><input type="hidden" name="val" value="1"><button class="btn ghost sm" type="submit"><?= icon('check', 16) ?> Tout marquer « programme à jour »</button></form>
  <form method="post"><?= csrf_field() ?><input type="hidden" name="action" value="fw_all"><input type="hidden" name="id" value="<?= $id ?>"><input type="hidden" name="val" value="0"><button class="btn ghost sm" type="submit" data-confirm="Marquer toutes les machines « à mettre à jour » ?"><?= icon('refresh', 16) ?> Tout marquer « à mettre à jour »</button></form>
</div>
<form method="post" enctype="multipart/form-data">
  <?= csrf_field() ?><input type="hidden" name="action" value="save_eq"><input type="hidden" name="id" value="<?= $id ?>">
  <div class="machines">
    <?php foreach ($equip as $m): $eid = (int) $m['id']; ?>
      <article class="mcard">
        <div style="position:relative"><?= machine_visual($m) ?><span class="num"><?= e($m['label'] ?: '—') ?></span></div>
        <div class="mbody">
          <div class="grid g2" style="gap:10px">
            <div><label class="f" for="l<?= $eid ?>">Numéro</label><input id="l<?= $eid ?>" type="text" name="eq[<?= $eid ?>][label]" value="<?= e($m['label']) ?>"></div>
            <div><label class="f" for="s<?= $eid ?>">N° de série</label><input id="s<?= $eid ?>" type="text" name="eq[<?= $eid ?>][serial]" value="<?= e($m['serial']) ?>" class="mono" style="font-family:var(--fm);font-size:14px"></div>
          </div>
          <div><label class="f" for="m<?= $eid ?>">Modèle</label><select id="m<?= $eid ?>" name="eq[<?= $eid ?>][model_id]"><?php foreach ($models as $mo): ?><option value="<?= (int) $mo['id'] ?>"<?= (int) $mo['id'] === (int) $m['model_id'] ? ' selected' : '' ?>><?= e($mo['brand'] . ' ' . $mo['name']) ?></option><?php endforeach; ?></select></div>
          <div style="background:var(--bg2);border:1px solid var(--line);border-radius:12px;padding:12px">
            <label class="switch"><input type="checkbox" name="eq[<?= $eid ?>][firmware_ok]" value="1"<?= $m['firmware_ok'] ? ' checked' : '' ?>><span class="tr"></span> Programme à jour</label>
            <div class="grid g2" style="gap:10px;margin-top:10px">
              <div><label class="f" for="v<?= $eid ?>">Version</label><input id="v<?= $eid ?>" type="text" name="eq[<?= $eid ?>][firmware_version]" value="<?= e($m['firmware_version']) ?>" placeholder="ex. PM5 v32"></div>
              <div><label class="f" for="fd<?= $eid ?>">Date de MAJ</label><input id="fd<?= $eid ?>" type="date" name="eq[<?= $eid ?>][firmware_date]" value="<?= e($m['firmware_date']) ?>"></div>
            </div>
          </div>
          <div><span class="f-lbl">État</span><div class="seg"><?php foreach (STATES as $k => $l): ?><label><input type="radio" name="eq[<?= $eid ?>][state]" value="<?= $k ?>"<?= $m['state'] === $k ? ' checked' : '' ?>><span><?= e($l) ?></span></label><?php endforeach; ?></div></div>
          <div><label class="f" for="n<?= $eid ?>">Remarque (visible par le client)</label><input id="n<?= $eid ?>" type="text" name="eq[<?= $eid ?>][notes]" value="<?= e($m['notes']) ?>"></div>
          <div><label class="f" for="p<?= $eid ?>">Photo de l’appareil</label><input id="p<?= $eid ?>" type="file" name="eqphoto[<?= $eid ?>]" accept="image/*">
            <?php if ($m['photo']): ?><label class="check" style="margin-top:6px;font-size:14px"><input type="checkbox" name="eq[<?= $eid ?>][delphoto]" value="1"> Retirer la photo actuelle</label><?php endif; ?></div>
          <button class="btn danger sm" type="submit" form="deleq<?= $eid ?>" data-confirm="Retirer <?= e($m['label'] ?: 'cette machine') ?> de l’inventaire ?" style="align-self:flex-start;margin-top:auto"><?= icon('trash', 14) ?> Retirer</button>
        </div>
      </article>
    <?php endforeach; ?>
  </div>
  <div style="position:sticky;bottom:90px;z-index:5;margin-top:18px;display:flex;justify-content:flex-end"><button class="btn" type="submit" style="box-shadow:0 10px 40px -6px rgba(0,0,0,.8),0 8px 24px -10px var(--brand-glow)"><?= icon('check', 18) ?> Enregistrer tout le matériel</button></div>
</form>
<?php foreach ($equip as $m): ?>
  <form id="deleq<?= (int) $m['id'] ?>" method="post" hidden><?= csrf_field() ?><input type="hidden" name="action" value="del_eq"><input type="hidden" name="id" value="<?= $id ?>"><input type="hidden" name="eq_id" value="<?= (int) $m['id'] ?>"></form>
<?php endforeach; ?>
<?php else: ?>
  <p class="empty" style="margin-top:16px">Aucune machine. Ajoutez-les ci-dessus.</p>
<?php endif; ?>

<!-- ============ Interventions ============ -->
<h2 class="section-t"><?= icon('calendar', 24) ?> Interventions <span style="margin-left:auto;display:flex;gap:8px;flex-wrap:wrap"><a class="btn ghost sm" href="../export.php?what=historique&amp;client=<?= $id ?>"><?= icon('download', 16) ?> PDF / image de l’historique</a><a class="btn ghost sm" href="../export.php?what=planning&amp;client=<?= $id ?>"><?= icon('download', 16) ?> Calendrier</a></span></h2>
<?php if (!$ivs): ?><p class="empty">Aucune intervention. <a class="link" href="planning.php?client=<?= $id ?>#new">Planifier</a></p><?php else: ?>
<div class="list">
  <?php foreach ($ivs as $iv): $t = strtotime($iv['date']); ?>
    <a class="item" href="intervention.php?id=<?= (int) $iv['id'] ?>">
      <span class="datebox"><b><?= date('d', $t) ?></b><small><?= e(FR_MONTHS_SHORT[(int) date('n', $t)]) ?> <?= date('y', $t) ?></small></span>
      <div><h4><?= e($iv['title']) ?></h4><p><?= e(ucfirst(FR_DAYS[(int) date('w', $t)])) ?><?= $iv['time'] ? ' · ' . e(substr($iv['time'], 0, 5)) : '' ?><?= $iv['series_id'] ? ' · série' : '' ?></p></div>
      <div class="row-actions"><?= $iv['pending'] ? '<span class="badge b-pending">Demande</span>' : '' ?><?= status_badge($iv['status']) ?></div>
    </a>
  <?php endforeach; ?>
</div>
<?php endif; ?>

<!-- ============ Documents ============ -->
<h2 class="section-t" id="documents"><?= icon('doc', 24) ?> Documents (devis, rapports)</h2>
<?php if (!$docs): ?><p class="empty">Aucun document. Les devis PDF et rapports créés dans <a class="link" href="app.php?c=<?= $id ?>">Devis &amp; intervention</a> apparaissent ici et dans l’espace du client.</p><?php else: ?>
<div class="list">
  <?php foreach ($docs as $d): $ts = strtotime($d['created_at']); ?>
    <div class="item">
      <span class="datebox"><b><?= date('d', $ts) ?></b><small><?= e(FR_MONTHS_SHORT[(int) date('n', $ts)]) ?> <?= date('y', $ts) ?></small></span>
      <div><h4><?= e($d['title'] ?: DOC_TYPES[$d['type']] ?? 'Document') ?></h4><p><?= e(DOC_TYPES[$d['type']] ?? '') ?><?= $d['amount'] ? ' · ' . e($d['amount']) : '' ?> · <?= $d['visible'] ? 'visible par le client' : 'masqué au client' ?></p></div>
      <div class="row-actions">
        <a class="btn ghost sm" href="../doc.php?id=<?= (int) $d['id'] ?>" target="_blank" rel="noopener"><?= icon('download', 16) ?> PDF</a>
        <form method="post"><?= csrf_field() ?><input type="hidden" name="action" value="doc_toggle"><input type="hidden" name="id" value="<?= $id ?>"><input type="hidden" name="doc_id" value="<?= (int) $d['id'] ?>"><button class="btn ghost sm" type="submit"><?= $d['visible'] ? 'Masquer' : 'Montrer' ?></button></form>
        <form method="post"><?= csrf_field() ?><input type="hidden" name="action" value="doc_del"><input type="hidden" name="id" value="<?= $id ?>"><input type="hidden" name="doc_id" value="<?= (int) $d['id'] ?>"><button class="btn danger sm" type="submit" data-confirm="Supprimer ce document ?"><?= icon('trash', 14) ?></button></form>
      </div>
    </div>
  <?php endforeach; ?>
</div>
<?php endif; ?>

<form class="card" method="post" style="margin-top:36px;border-color:rgba(255,123,114,.3)">
  <?= csrf_field() ?><input type="hidden" name="action" value="delete"><input type="hidden" name="id" value="<?= $id ?>">
  <div class="card-h"><h3 style="color:var(--rep)"><?= icon('trash') ?> Supprimer ce client</h3></div>
  <p class="muted" style="margin-bottom:12px">Supprime définitivement le client, son matériel, ses interventions, comptes rendus et photos. Pour bloquer seulement son accès, décochez plutôt « Accès autorisé ».</p>
  <div class="row-actions"><input type="text" name="confirm_name" placeholder="Recopiez : <?= e($c['company']) ?>" style="max-width:320px" aria-label="Nom du client pour confirmer"><button class="btn danger" type="submit">Supprimer définitivement</button></div>
</form>
<?php shell_end();
