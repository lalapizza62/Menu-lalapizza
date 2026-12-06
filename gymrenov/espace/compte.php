<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$c = require_client(true);
$first = (int) $c['must_change_pw'] === 1;

if (is_post()) {
    csrf_check();
    $cur = (string) ($_POST['current'] ?? ''); $pw = (string) ($_POST['password'] ?? ''); $pw2 = (string) ($_POST['password2'] ?? '');
    if (!password_verify($cur, (string) $c['password_hash'])) flash('Le mot de passe actuel est incorrect.', 'err');
    elseif (mb_strlen($pw) < 8) flash('Le nouveau mot de passe doit faire au moins 8 caractères.', 'err');
    elseif ($pw !== $pw2) flash('Les deux nouveaux mots de passe ne correspondent pas.', 'err');
    elseif ($pw === $cur) flash('Choisissez un mot de passe différent de l’actuel.', 'err');
    else {
        q('UPDATE clients SET password_hash = ?, must_change_pw = 0 WHERE id = ?', [password_hash($pw, PASSWORD_DEFAULT), $c['id']]);
        session_regenerate_id(true);
        flash('Mot de passe modifié.');
        redirect($first ? 'index.php' : 'compte.php');
    }
    redirect('compte.php' . ($first ? '?first=1' : ''));
}

shell_start('client', 'Mon compte', 'compte', $c);
if ($first): ?>
  <div class="flash flash-info">Bienvenue dans votre espace GymRénov ! Pour sécuriser votre compte, choisissez votre propre mot de passe.</div>
<?php endif; ?>
<div class="cols">
  <form class="card" method="post">
    <?= csrf_field() ?>
    <div class="card-h"><h2><?= icon('lock') ?> Changer mon mot de passe</h2></div>
    <div class="field"><label class="f" for="cur">Mot de passe actuel<?= $first ? ' (celui reçu de GymRénov)' : '' ?></label><input id="cur" type="password" name="current" required autocomplete="current-password"></div>
    <div class="grid g2">
      <div class="field"><label class="f" for="pw">Nouveau mot de passe</label><input id="pw" type="password" name="password" required minlength="8" autocomplete="new-password"></div>
      <div class="field"><label class="f" for="pw2">Confirmer</label><input id="pw2" type="password" name="password2" required minlength="8" autocomplete="new-password"></div>
    </div>
    <p class="hint" style="margin:-4px 0 16px">8 caractères minimum. Mélangez lettres, chiffres et symboles.</p>
    <button class="btn" type="submit">Enregistrer</button>
  </form>
  <section class="card">
    <div class="card-h"><h2><?= icon('user') ?> Mes informations</h2></div>
    <dl class="kv" style="grid-template-columns:auto 1fr">
      <dt>Box / salle</dt><dd><?= e($c['company']) ?></dd>
      <dt>Contact</dt><dd><?= e($c['contact'] ?: '—') ?></dd>
      <dt>E-mail</dt><dd><?= e($c['email']) ?></dd>
      <dt>Téléphone</dt><dd><?= e($c['phone'] ?: '—') ?></dd>
      <dt>Adresse</dt><dd style="white-space:pre-line"><?= e($c['address'] ?: '—') ?></dd>
    </dl>
    <p class="hint" style="margin-top:16px">Une information à corriger ? Contactez GymRénov au <?= e(setting('contact_phone')) ?> ou à <?= e(setting('contact_email')) ?>.</p>
  </section>
</div>
<?php shell_end();
