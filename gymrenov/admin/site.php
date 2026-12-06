<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$a = require_admin();

$fields = [
    'Accueil' => [
        'hero_kicker' => ['Accroche (petite ligne au-dessus du titre)', 'text'],
        'hero_title' => ['Titre principal', 'text'],
        'hero_text' => ['Texte de présentation', 'area'],
        'brands' => ['Marques entretenues', 'text'],
    ],
    'Présentation' => [
        'about_title' => ['Titre de la section', 'text'],
        'about_text' => ['Texte', 'area'],
        'steps' => ['Les 4 étapes de la méthode — une par ligne : Titre|Description', 'area'],
    ],
    'Formules et tarifs' => [
        'offers' => ['Formules — une par ligne : Nom|Prix|Unité|Description|1 pour la mettre en avant', 'area'],
        'prices' => ['Grille tarifaire — une ligne par modèle : Modèle|Nettoyage|Entretien complet', 'area'],
        'prices_note' => ['Note sous la grille', 'area'],
    ],
    'Espace client et contact' => [
        'portal_pitch' => ['Présentation de l’espace client', 'area'],
        'contact_phone' => ['Téléphone', 'text'],
        'contact_email' => ['E-mail', 'text'],
        'zone' => ['Zone d’intervention', 'text'],
        'footer_text' => ['Texte du pied de page', 'text'],
        'legal_text' => ['Mentions légales (raison sociale, SIRET, hébergeur IONOS…)', 'area'],
    ],
];

if (is_post()) {
    csrf_check();
    $action = post('action');
    if ($action === 'texts') {
        foreach ($fields as $group) foreach ($group as $k => $_) if (isset($_POST[$k])) set_setting($k, str_replace("\r\n", "\n", trim((string) $_POST[$k])));
        flash('Textes du site enregistrés.');
        redirect('site.php');
    }
    if ($action === 'upload') {
        $n = 0; $bad = 0;
        $sort = (int) val('SELECT COALESCE(MIN(sort), 0) FROM gallery');
        foreach (files_list('media') as $f) {
            if (($f['error'] ?? 0) === UPLOAD_ERR_NO_FILE) continue;
            $r = save_upload($f, 'galerie', true);
            if ($r) { q('INSERT INTO gallery(type, file, title, caption, sort, visible, created_at) VALUES(?,?,?,?,?,1,?)', [$r[1], $r[0], post('title'), post('caption'), --$sort, now()]); $n++; }
            else $bad++;
        }
        if ($n) flash("$n fichier(s) ajouté(s) à la galerie.");
        if ($bad) flash("$bad fichier(s) refusé(s) : formats acceptés JPG, PNG, WEBP, MP4, WEBM, MOV — ou fichier trop lourd pour l’hébergement (" . ini_get('upload_max_filesize') . ' max).', 'err');
        if (!$n && !$bad) flash('Aucun fichier sélectionné.', 'err');
        redirect('site.php#galerie');
    }
    $g = one('SELECT * FROM gallery WHERE id = ?', [(int) post('gid')]);
    if ($g) {
        if ($action === 'gsave') {
            q('UPDATE gallery SET title = ?, caption = ?, visible = ?, sort = ? WHERE id = ?', [post('title'), post('caption'), post('visible') === '1' ? 1 : 0, (int) post('sort'), $g['id']]);
            flash('Élément mis à jour.');
        } elseif ($action === 'gdelete') {
            delete_upload($g['file']);
            q('DELETE FROM gallery WHERE id = ?', [$g['id']]);
            foreach (['hero_media', 'about_media'] as $k) if (setting($k) === $g['file']) set_setting($k, '');
            flash('Élément supprimé.', 'info');
        } elseif ($action === 'hero' || $action === 'about') {
            $k = $action . '_media';
            set_setting($k, setting($k) === $g['file'] ? '' : $g['file']);
            flash(setting($k) ? 'Fond mis à jour.' : 'Fond retiré.');
        }
    }
    redirect('site.php#galerie');
}

$gallery = all('SELECT * FROM gallery ORDER BY sort, id DESC');
shell_start('admin', 'Site vitrine', 'site', $a);
?>
<p class="row-actions" style="margin:-10px 0 20px"><a class="btn ghost sm" href="../index.php" target="_blank" rel="noopener"><?= icon('external', 16) ?> Voir le site public</a></p>

<!-- ============ Galerie ============ -->
<h2 class="section-t" id="galerie" style="margin-top:0"><?= icon('image', 24) ?> Photos et vidéos</h2>
<form class="card" method="post" enctype="multipart/form-data">
  <?= csrf_field() ?><input type="hidden" name="action" value="upload">
  <div class="grid g3" style="align-items:end">
    <div class="field"><label class="f" for="md">Fichiers (plusieurs possibles)</label><input id="md" type="file" name="media[]" accept="image/*,video/mp4,video/webm,video/quicktime" multiple required></div>
    <div class="field"><label class="f" for="gt">Titre (facultatif)</label><input id="gt" type="text" name="title" placeholder="Ex. : Rameurs après entretien"></div>
    <div class="field"><label class="f" for="gc">Légende (facultatif)</label><input id="gc" type="text" name="caption" placeholder="Ex. : CrossFit Portus, mars 2026"></div>
  </div>
  <button class="btn" type="submit"><?= icon('plus', 18) ?> Ajouter à la galerie</button>
  <p class="hint">Photos : réduites automatiquement. Vidéos : MP4 conseillé ; taille maximale acceptée par votre hébergement : <b><?= e(ini_get('upload_max_filesize')) ?></b> par fichier (pour vos montages plus lourds, voir la notice d’installation).</p>
</form>

<?php if (!$gallery): ?>
  <p class="empty" style="margin-top:16px">Ajoutez vos photos avant/après et vos montages vidéo : ils s’afficheront dans la section « Réalisations » du site.</p>
<?php else: ?>
<div class="machines" style="margin-top:18px">
  <?php foreach ($gallery as $g): $isHero = setting('hero_media') === $g['file']; $isAbout = setting('about_media') === $g['file']; ?>
    <form class="mcard" method="post" style="<?= $g['visible'] ? '' : 'opacity:.6' ?>">
      <?= csrf_field() ?><input type="hidden" name="gid" value="<?= (int) $g['id'] ?>">
      <div class="mv has-photo" style="position:relative">
        <?php if ($g['type'] === 'video'): ?><video src="<?= e(url($g['file'])) ?>#t=0.5" muted playsinline preload="metadata" controls style="width:100%;height:100%;object-fit:cover"></video>
        <?php else: ?><img src="<?= e(url($g['file'])) ?>" alt="" loading="lazy"><?php endif; ?>
        <span class="num"><?= $g['type'] === 'video' ? 'Vidéo' : 'Photo' ?></span>
        <?php if ($isHero || $isAbout): ?><span class="fw"><span class="fwbadge fw-ok"><?= $isHero ? 'Fond accueil' : 'Présentation' ?></span></span><?php endif; ?>
      </div>
      <div class="mbody">
        <div><label class="f" for="t<?= (int) $g['id'] ?>">Titre</label><input id="t<?= (int) $g['id'] ?>" type="text" name="title" value="<?= e($g['title']) ?>"></div>
        <div><label class="f" for="c<?= (int) $g['id'] ?>">Légende</label><input id="c<?= (int) $g['id'] ?>" type="text" name="caption" value="<?= e($g['caption']) ?>"></div>
        <div class="grid g2" style="gap:10px;align-items:end">
          <div><label class="f" for="o<?= (int) $g['id'] ?>">Ordre</label><input id="o<?= (int) $g['id'] ?>" type="number" name="sort" value="<?= (int) $g['sort'] ?>"></div>
          <label class="switch" style="margin-bottom:10px"><input type="checkbox" name="visible" value="1"<?= $g['visible'] ? ' checked' : '' ?>><span class="tr"></span> Visible</label>
        </div>
        <div class="row-actions">
          <button class="btn sm" type="submit" name="action" value="gsave">Enregistrer</button>
          <button class="btn ghost sm" type="submit" name="action" value="hero"><?= $isHero ? 'Retirer du fond' : 'Fond d’accueil' ?></button>
          <button class="btn ghost sm" type="submit" name="action" value="about"><?= $isAbout ? 'Retirer' : 'Image présentation' ?></button>
          <button class="btn danger sm" type="submit" name="action" value="gdelete" data-confirm="Supprimer ce fichier ?" aria-label="Supprimer"><?= icon('trash', 14) ?></button>
        </div>
      </div>
    </form>
  <?php endforeach; ?>
</div>
<?php endif; ?>

<!-- ============ Textes ============ -->
<h2 class="section-t"><?= icon('edit', 24) ?> Textes du site</h2>
<form method="post">
  <?= csrf_field() ?><input type="hidden" name="action" value="texts">
  <?php foreach ($fields as $group => $list): ?>
    <section class="card">
      <div class="card-h"><h3><?= e($group) ?></h3></div>
      <?php foreach ($list as $k => [$label, $type]): ?>
        <div class="field"><label class="f" for="s-<?= e($k) ?>"><?= e($label) ?></label>
          <?php if ($type === 'area'): ?><textarea id="s-<?= e($k) ?>" name="<?= e($k) ?>" rows="<?= in_array($k, ['prices', 'about_text', 'legal_text'], true) ? 8 : 4 ?>"><?= e(setting($k)) ?></textarea>
          <?php else: ?><input id="s-<?= e($k) ?>" type="text" name="<?= e($k) ?>" value="<?= e(setting($k)) ?>"><?php endif; ?>
        </div>
      <?php endforeach; ?>
    </section>
  <?php endforeach; ?>
  <div style="position:sticky;bottom:90px;display:flex;justify-content:flex-end;margin-top:18px"><button class="btn" type="submit"><?= icon('check', 18) ?> Enregistrer les textes</button></div>
</form>
<?php shell_end();
