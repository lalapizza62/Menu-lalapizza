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
    if (in_array($action, ['slot_upload', 'slot_pick', 'slot_clear'], true)) {
        $slots = site_image_slots();
        $key = post('slot');
        if (!isset($slots[$key])) redirect('site.php#images');
        $old = setting($key);
        $new = null;
        if ($action === 'slot_upload') {
            $r = save_upload($_FILES['file'] ?? [], 'site', $slots[$key][3]);
            if (!$r) { flash('Fichier refusé : formats acceptés JPG, PNG, WEBP' . ($slots[$key][3] ? ', MP4, WEBM, MOV' : '') . ' — ou fichier trop lourd (' . ini_get('upload_max_filesize') . ' max).', 'err'); redirect('site.php#s-' . $key); }
            $new = $r[0];
        } elseif ($action === 'slot_pick') {
            $g = one('SELECT file, type FROM gallery WHERE id = ?', [(int) post('gid')]);
            if (!$g || ($g['type'] === 'video' && !$slots[$key][3])) { flash('Choisissez une photo de la galerie.', 'err'); redirect('site.php#s-' . $key); }
            $new = $g['file'];
        } else {
            $new = '';
        }
        set_setting($key, $new);
        // L'ancien fichier envoyé directement ici est supprimé s'il ne sert plus nulle part
        if ($old && $old !== $new && str_starts_with($old, 'uploads/site/') && !one('SELECT id FROM gallery WHERE file = ?', [$old])
            && !val('SELECT COUNT(*) FROM settings WHERE v = ?', [$old])) delete_upload($old);
        flash($new === '' ? 'Image retirée : l’illustration d’origine est rétablie.' : 'Image mise à jour : « ' . $slots[$key][1] . ' ».');
        redirect('site.php#s-' . $key);
    }
    $g = one('SELECT * FROM gallery WHERE id = ?', [(int) post('gid')]);
    if ($g) {
        if ($action === 'gsave') {
            q('UPDATE gallery SET title = ?, caption = ?, visible = ?, sort = ? WHERE id = ?', [post('title'), post('caption'), post('visible') === '1' ? 1 : 0, (int) post('sort'), $g['id']]);
            flash('Élément mis à jour.');
        } elseif ($action === 'gdelete') {
            delete_upload($g['file']);
            q('DELETE FROM gallery WHERE id = ?', [$g['id']]);
            foreach (array_keys(site_image_slots()) as $k) if (setting($k) === $g['file']) set_setting($k, '');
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

<!-- ============ Images, section par section ============ -->
<?php
$slots = site_image_slots();
$groups = [];
foreach ($slots as $k => $sl) $groups[$sl[0]][$k] = $sl;
$photos = array_filter($gallery, fn($x) => $x['type'] !== 'video');
?>
<h2 class="section-t" id="images" style="margin-top:0"><?= icon('image', 24) ?> Images du site, section par section</h2>
<p class="muted" style="margin:-6px 0 14px">Chaque emplacement du site public a sa propre image. Envoyez une photo depuis votre téléphone ou votre ordinateur, ou reprenez-en une de la galerie. « Rétablir » remet l’illustration d’origine.</p>
<nav class="row-actions" style="margin-bottom:16px" aria-label="Rubriques">
  <?php foreach (array_keys($groups) as $gname): ?><a class="btn ghost sm" href="#g-<?= e(md5($gname)) ?>"><?= e($gname) ?></a><?php endforeach; ?>
  <a class="btn ghost sm" href="#galerie">Galerie (Réalisations)</a>
</nav>
<?php foreach ($groups as $gname => $list): ?>
  <h3 class="slot-g" id="g-<?= e(md5($gname)) ?>"><?= e($gname) ?></h3>
  <div class="slots">
  <?php foreach ($list as $k => [, $label, $hint, $video, $anchor]): $cur = setting($k); ?>
    <article class="mcard slot" id="s-<?= e($k) ?>">
      <div class="mv<?= $cur ? ' has-photo' : '' ?>" style="position:relative<?= $k === 'img_logo' && $cur ? ';background:#0B0C0E' : '' ?>">
        <?php if ($cur && is_video_path($cur)): ?><video src="<?= e(url($cur)) ?>#t=0.5" muted playsinline preload="metadata" style="width:100%;height:100%;object-fit:cover"></video>
        <?php elseif ($cur): ?><img src="<?= e(url($cur)) ?>" alt="" loading="lazy" style="<?= $k === 'img_logo' ? 'object-fit:contain;padding:18px' : '' ?>">
        <?php else: ?><span class="slot-def"><?= icon('image', 28) ?><small>Illustration d’origine</small></span><?php endif; ?>
        <span class="num"><?= $cur ? ($video && is_video_path($cur) ? 'Vidéo' : 'Photo') : 'Par défaut' ?></span>
      </div>
      <div class="mbody">
        <div><h3 style="font-size:19px"><?= e($label) ?></h3><p class="hint" style="margin:4px 0 0"><?= e($hint) ?></p></div>
        <form method="post" enctype="multipart/form-data" class="slot-up">
          <?= csrf_field() ?><input type="hidden" name="action" value="slot_upload"><input type="hidden" name="slot" value="<?= e($k) ?>">
          <label class="btn sm"><?= icon('plus', 16) ?> <?= $cur ? 'Changer' : 'Ajouter' ?> <?= $video ? 'une photo / vidéo' : 'une photo' ?>
            <input type="file" name="file" accept="image/*<?= $video ? ',video/mp4,video/webm,video/quicktime' : '' ?>" hidden onchange="this.form.requestSubmit ? this.form.requestSubmit() : this.form.submit()"></label>
        </form>
        <?php if ($photos || ($video && $gallery)): ?>
        <form method="post" class="row-actions" style="gap:6px">
          <?= csrf_field() ?><input type="hidden" name="action" value="slot_pick"><input type="hidden" name="slot" value="<?= e($k) ?>">
          <select name="gid" aria-label="Choisir dans la galerie" style="flex:1;min-width:0" onchange="if(this.value)this.form.submit()">
            <option value="">… ou choisir dans la galerie</option>
            <?php foreach ($gallery as $gi): if ($gi['type'] === 'video' && !$video) continue; ?><option value="<?= (int) $gi['id'] ?>"><?= e(($gi['type'] === 'video' ? '🎬 ' : '') . ($gi['title'] ?: basename($gi['file']))) ?></option><?php endforeach; ?>
          </select>
        </form>
        <?php endif; ?>
        <div class="row-actions" style="gap:6px">
          <a class="btn ghost sm" href="../index.php#<?= e($anchor) ?>" target="_blank" rel="noopener"><?= icon('external', 14) ?> Voir</a>
          <?php if ($cur): ?><form method="post"><?= csrf_field() ?><input type="hidden" name="action" value="slot_clear"><input type="hidden" name="slot" value="<?= e($k) ?>"><button class="btn ghost sm" type="submit" data-confirm="Retirer cette image et remettre l’illustration d’origine ?">Rétablir</button></form><?php endif; ?>
        </div>
      </div>
    </article>
  <?php endforeach; ?>
  </div>
<?php endforeach; ?>

<!-- ============ Galerie ============ -->
<h2 class="section-t" id="galerie"><?= icon('image', 24) ?> Galerie « Réalisations » (photos et vidéos)</h2>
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
