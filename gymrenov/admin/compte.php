<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$a = require_admin();
if (is_post()) {
    csrf_check();
    if (post('action') === 'profile') {
        $email = post('email');
        if (!filter_var($email, FILTER_VALIDATE_EMAIL)) flash('E-mail invalide.', 'err');
        else { q('UPDATE admins SET name = ?, email = ? WHERE id = ?', [post('name'), $email, $a['id']]); set_setting('notify_email', post('notify_email')); flash('Profil enregistré.'); }
    } else {
        $pw = (string) ($_POST['password'] ?? '');
        if (!password_verify((string) ($_POST['current'] ?? ''), $a['password_hash'])) flash('Mot de passe actuel incorrect.', 'err');
        elseif (strlen($pw) < 10) flash('10 caractères minimum.', 'err');
        elseif ($pw !== ($_POST['password2'] ?? '')) flash('Les deux mots de passe ne correspondent pas.', 'err');
        else { q('UPDATE admins SET password_hash = ? WHERE id = ?', [password_hash($pw, PASSWORD_DEFAULT), $a['id']]); session_regenerate_id(true); flash('Mot de passe modifié.'); }
    }
    redirect('compte.php');
}
shell_start('admin', 'Mon compte', 'compte', $a);
?>
<div class="cols">
  <form class="card" method="post">
    <?= csrf_field() ?><input type="hidden" name="action" value="profile">
    <div class="card-h"><h2><?= icon('user') ?> Profil</h2></div>
    <div class="grid g2">
      <div class="field"><label class="f" for="n">Nom</label><input id="n" type="text" name="name" value="<?= e($a['name']) ?>"></div>
      <div class="field"><label class="f" for="e">E-mail de connexion</label><input id="e" type="email" name="email" required value="<?= e($a['email']) ?>"></div>
    </div>
    <div class="field"><label class="f" for="ne">Recevoir les notifications (demandes clients, messages du site) sur</label><input id="ne" type="email" name="notify_email" value="<?= e(setting('notify_email')) ?>" placeholder="Laisser vide pour ne rien recevoir">
      <p class="hint">Les e-mails partent via le serveur IONOS ; pensez à vérifier vos spams la première fois.</p></div>
    <button class="btn" type="submit">Enregistrer</button>
  </form>
  <form class="card" method="post">
    <?= csrf_field() ?><input type="hidden" name="action" value="password">
    <div class="card-h"><h2><?= icon('lock') ?> Mot de passe</h2></div>
    <div class="field"><label class="f" for="c">Actuel</label><input id="c" type="password" name="current" required autocomplete="current-password"></div>
    <div class="field"><label class="f" for="p">Nouveau (10 caractères min.)</label><input id="p" type="password" name="password" required minlength="10" autocomplete="new-password"></div>
    <div class="field"><label class="f" for="p2">Confirmer</label><input id="p2" type="password" name="password2" required minlength="10" autocomplete="new-password"></div>
    <button class="btn" type="submit">Changer le mot de passe</button>
  </form>
</div>
<p class="hint" style="margin-top:20px">GymRénov v<?= APP_VERSION ?> · Sauvegarde : téléchargez régulièrement le dossier <b>data/</b> et le dossier <b>uploads/</b> par SFTP.</p>
<?php shell_end();
