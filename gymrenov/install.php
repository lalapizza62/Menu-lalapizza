<?php
$BASE = '';
require __DIR__ . '/inc/bootstrap.php';
require __DIR__ . '/inc/layout.php';

$checks = [
    'PHP 8.0 ou plus' => version_compare(PHP_VERSION, '8.0.0', '>='),
    'Extension PDO SQLite' => extension_loaded('pdo_sqlite'),
    'Dossier data/ accessible en écriture' => is_writable(DATA_DIR),
    'Dossier uploads/ accessible en écriture' => is_writable(UPLOAD_DIR),
    'Extension GD (réduction des photos)' => extension_loaded('gd'),
    'Extension cURL (Qonto)' => function_exists('curl_init'),
];
$blocking = !$checks['PHP 8.0 ou plus'] || !$checks['Extension PDO SQLite'] || !$checks['Dossier data/ accessible en écriture'] || !$checks['Dossier uploads/ accessible en écriture'];

$installed = !$blocking && is_installed();
$err = '';
if (!$installed && !$blocking && is_post()) {
    csrf_check();
    $email = post('email'); $name = post('name'); $pw = (string) ($_POST['password'] ?? ''); $pw2 = (string) ($_POST['password2'] ?? '');
    if (!filter_var($email, FILTER_VALIDATE_EMAIL)) $err = 'Adresse e-mail invalide.';
    elseif (strlen($pw) < 10) $err = 'Le mot de passe doit faire au moins 10 caractères.';
    elseif ($pw !== $pw2) $err = 'Les deux mots de passe ne correspondent pas.';
    else {
        q('INSERT INTO admins(email, name, password_hash, created_at) VALUES(?,?,?,?)', [$email, $name, password_hash($pw, PASSWORD_DEFAULT), now()]);
        if (post('notify') !== '') set_setting('notify_email', $email);
        session_regenerate_id(true);
        $_SESSION['admin_id'] = (int) db()->lastInsertId();
        flash('Installation terminée. Bienvenue dans votre administration GymRénov !');
        redirect('admin/index.php');
    }
}
head_tags('Installation');
?>
<body class="app">
<div class="bg-grid" aria-hidden="true"></div>
<main style="position:relative;max-width:620px;margin:0 auto;padding:48px 18px">
  <img src="assets/img/logo-dark.png" alt="GymRénov" width="200" style="margin-bottom:28px">
  <p class="eyebrow">Première installation</p>
  <h1 style="font-size:42px;margin-bottom:22px">Mise en service</h1>

  <div class="card">
    <h3 style="font-size:20px;margin-bottom:12px">Vérification de l’hébergement</h3>
    <div class="list">
      <?php foreach ($checks as $label => $ok): ?>
        <div style="display:flex;justify-content:space-between;gap:12px"><span><?= e($label) ?></span><?= $ok ? '<span class="badge b-ok">OK</span>' : '<span class="badge b-refused">À corriger</span>' ?></div>
      <?php endforeach; ?>
    </div>
    <?php if ($blocking): ?><p class="hint" style="color:var(--rep)">Corrigez les points ci-dessus (version PHP dans l’espace IONOS, droits des dossiers data/ et uploads/ en 755 ou 775) puis rechargez cette page.</p><?php endif; ?>
  </div>

  <?php if ($installed): ?>
    <div class="card"><p>GymRénov est déjà installé. <a class="link" href="admin/login.php">Aller à la connexion administrateur</a>.</p>
    <p class="hint">Par sécurité, vous pouvez supprimer le fichier install.php du serveur.</p></div>
  <?php elseif (!$blocking): ?>
    <form class="card" method="post">
      <?= csrf_field() ?>
      <h3 style="font-size:20px;margin-bottom:14px">Votre compte administrateur</h3>
      <?php if ($err): ?><div class="flash flash-err"><?= e($err) ?></div><?php endif; ?>
      <div class="field"><label class="f" for="name">Votre nom</label><input id="name" type="text" name="name" value="<?= e(post('name')) ?>" autocomplete="name"></div>
      <div class="field"><label class="f" for="email">E-mail de connexion</label><input id="email" type="email" name="email" required value="<?= e(post('email', 'gymrenov@gmail.com')) ?>" autocomplete="email"></div>
      <div class="grid g2">
        <div class="field"><label class="f" for="pw">Mot de passe (10 caractères min.)</label><input id="pw" type="password" name="password" required minlength="10" autocomplete="new-password"></div>
        <div class="field"><label class="f" for="pw2">Confirmer</label><input id="pw2" type="password" name="password2" required minlength="10" autocomplete="new-password"></div>
      </div>
      <label class="check field"><input type="checkbox" name="notify" value="1" checked> Recevoir sur cette adresse les demandes des clients et les messages du site</label>
      <button class="btn block" type="submit">Installer GymRénov</button>
    </form>
  <?php endif; ?>
</main>
</body>
</html>
