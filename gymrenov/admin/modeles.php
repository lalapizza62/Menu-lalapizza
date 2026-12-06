<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$a = require_admin();

if (is_post()) {
    csrf_check();
    $action = post('action');
    if ($action === 'add' || $action === 'edit') {
        $fam = isset(FAMILIES[post('family')]) ? post('family') : 'other';
        $brand = mb_substr(post('brand'), 0, 60); $name = mb_substr(post('name'), 0, 80);
        if ($name === '') { flash('Le nom du modèle est obligatoire.', 'err'); redirect('modeles.php'); }
        $up = null; $f = files_list('photo'); if ($f) $up = save_upload(reset($f), 'modeles');
        if ($action === 'add') {
            q('INSERT INTO models(family, brand, name, photo, sort) VALUES(?,?,?,?,?)', [$fam, $brand, $name, $up[0] ?? null, (int) val('SELECT COALESCE(MAX(sort),0)+1 FROM models')]);
            flash('Modèle ajouté au catalogue.');
        } else {
            $m = one('SELECT * FROM models WHERE id = ?', [(int) post('model_id')]);
            if ($m) {
                q('UPDATE models SET family = ?, brand = ?, name = ? WHERE id = ?', [$fam, $brand, $name, $m['id']]);
                if ($up) { delete_upload($m['photo']); q('UPDATE models SET photo = ? WHERE id = ?', [$up[0], $m['id']]); }
                if (post('delphoto') === '1' && !$up) { delete_upload($m['photo']); q('UPDATE models SET photo = NULL WHERE id = ?', [$m['id']]); }
                flash('Modèle mis à jour.');
            }
        }
    } elseif ($action === 'delete') {
        $m = one('SELECT * FROM models WHERE id = ?', [(int) post('model_id')]);
        $used = $m ? (int) val('SELECT COUNT(*) FROM equipment WHERE model_id = ?', [$m['id']]) : 0;
        if ($m && $used) flash("Ce modèle est utilisé par $used machine(s) : modifiez-les d’abord.", 'err');
        elseif ($m) { delete_upload($m['photo']); q('DELETE FROM models WHERE id = ?', [$m['id']]); flash('Modèle supprimé.', 'info'); }
    }
    redirect('modeles.php');
}

$models = all('SELECT m.*, (SELECT COUNT(*) FROM equipment e WHERE e.model_id = m.id) AS used FROM models m ORDER BY ' . FAM_ORDER . ', m.brand, m.name');
shell_start('admin', 'Catalogue machines', 'modeles', $a);
?>
<p class="muted" style="margin:-10px 0 20px;max-width:760px">Les modèles proposés quand vous ajoutez du matériel à un client. Ajoutez une photo de l’appareil : elle s’affichera chez tous les clients qui en possèdent un (sinon, le dessin de la famille est utilisé).</p>
<form class="card" method="post" enctype="multipart/form-data" style="margin-bottom:22px">
  <?= csrf_field() ?><input type="hidden" name="action" value="add">
  <div class="card-h"><h2><?= icon('plus') ?> Nouveau modèle</h2></div>
  <div class="grid g4" style="align-items:end">
    <div class="field"><label class="f" for="fa">Famille</label><select id="fa" name="family"><?php foreach (FAMILIES as $k => $l): ?><option value="<?= $k ?>"><?= e($l) ?></option><?php endforeach; ?></select></div>
    <div class="field"><label class="f" for="br">Marque</label><input id="br" type="text" name="brand" list="brands" placeholder="Concept2, Rogue, Assault…"><datalist id="brands"><option value="Concept2"><option value="Rogue"><option value="Assault"><option value="Technogym"><option value="Life Fitness"><option value="Matrix"><option value="WaterRower"><option value="Schwinn"></datalist></div>
    <div class="field"><label class="f" for="na">Modèle</label><input id="na" type="text" name="name" required placeholder="Ex. : Echo Bike V3"></div>
    <div class="field"><label class="f" for="ph">Photo</label><input id="ph" type="file" name="photo" accept="image/*"></div>
  </div>
  <button class="btn" type="submit">Ajouter au catalogue</button>
</form>

<div class="machines">
  <?php foreach ($models as $m): ?>
    <form class="mcard" method="post" enctype="multipart/form-data">
      <?= csrf_field() ?><input type="hidden" name="model_id" value="<?= (int) $m['id'] ?>">
      <div style="position:relative"><?= machine_visual(['photo' => $m['photo'], 'family' => $m['family']]) ?><span class="num"><?= (int) $m['used'] ?> en service</span></div>
      <div class="mbody">
        <div class="grid g2" style="gap:10px">
          <div><label class="f" for="b<?= (int) $m['id'] ?>">Marque</label><input id="b<?= (int) $m['id'] ?>" type="text" name="brand" value="<?= e($m['brand']) ?>" list="brands"></div>
          <div><label class="f" for="n<?= (int) $m['id'] ?>">Modèle</label><input id="n<?= (int) $m['id'] ?>" type="text" name="name" required value="<?= e($m['name']) ?>"></div>
        </div>
        <div><label class="f" for="f<?= (int) $m['id'] ?>">Famille</label><select id="f<?= (int) $m['id'] ?>" name="family"><?php foreach (FAMILIES as $k => $l): ?><option value="<?= $k ?>"<?= $m['family'] === $k ? ' selected' : '' ?>><?= e($l) ?></option><?php endforeach; ?></select></div>
        <div><label class="f" for="p<?= (int) $m['id'] ?>">Photo</label><input id="p<?= (int) $m['id'] ?>" type="file" name="photo" accept="image/*">
          <?php if ($m['photo']): ?><label class="check" style="margin-top:6px;font-size:14px"><input type="checkbox" name="delphoto" value="1"> Retirer la photo</label><?php endif; ?></div>
        <div class="row-actions" style="margin-top:auto">
          <button class="btn sm" type="submit" name="action" value="edit">Enregistrer</button>
          <?php if (!$m['used']): ?><button class="btn danger sm" type="submit" name="action" value="delete" data-confirm="Supprimer ce modèle du catalogue ?">Supprimer</button><?php endif; ?>
        </div>
      </div>
    </form>
  <?php endforeach; ?>
</div>
<?php shell_end();
