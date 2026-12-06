<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
if (!is_installed()) redirect('../install.php');
if (current_client()) redirect('index.php');

$err = ''; $email = '';
if (is_post()) {
    csrf_check();
    $email = post('email');
    if (too_many_attempts('client')) {
        $err = 'Trop de tentatives. Réessayez dans 15 minutes.';
    } else {
        $c = one('SELECT * FROM clients WHERE email = ? AND active = 1', [$email]);
        if ($c && $c['password_hash'] && password_verify((string) ($_POST['password'] ?? ''), $c['password_hash'])) {
            clear_attempts('client');
            session_regenerate_id(true);
            $_SESSION['client_id'] = (int) $c['id'];
            q('UPDATE clients SET last_login = ? WHERE id = ?', [now(), $c['id']]);
            if (password_needs_rehash($c['password_hash'], PASSWORD_DEFAULT)) q('UPDATE clients SET password_hash = ? WHERE id = ?', [password_hash($_POST['password'], PASSWORD_DEFAULT), $c['id']]);
            redirect((int) $c['must_change_pw'] === 1 ? 'compte.php?first=1' : 'index.php');
        }
        record_failed_attempt('client');
        $err = 'E-mail ou mot de passe incorrect.';
    }
}
auth_page('client', $err, $email);
