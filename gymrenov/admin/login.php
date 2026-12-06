<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
if (!is_installed()) redirect('../install.php');
if (current_admin()) redirect('index.php');

$err = ''; $email = '';
if (is_post()) {
    csrf_check();
    $email = post('email');
    if (too_many_attempts('admin')) {
        $err = 'Trop de tentatives. Réessayez dans 15 minutes.';
    } else {
        $a = one('SELECT * FROM admins WHERE email = ?', [$email]);
        if ($a && password_verify((string) ($_POST['password'] ?? ''), $a['password_hash'])) {
            clear_attempts('admin');
            session_regenerate_id(true);
            $_SESSION['admin_id'] = (int) $a['id'];
            redirect('index.php');
        }
        record_failed_attempt('admin');
        $err = 'E-mail ou mot de passe incorrect.';
    }
}
auth_page('admin', $err, $email);
