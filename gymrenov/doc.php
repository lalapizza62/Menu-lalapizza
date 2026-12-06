<?php
/** Téléchargement sécurisé d'un document PDF (devis, rapport) : le client ne voit que les siens. */
$BASE = '';
require __DIR__ . '/inc/bootstrap.php';
$d = one('SELECT * FROM documents WHERE id = ?', [(int) get('id')]);
$admin = current_admin();
$client = $admin ? null : current_client();
if (!$d || !($admin || ($client && (int) $client['id'] === (int) $d['client_id'] && (int) $d['visible'] === 1))) {
    http_response_code(404);
    exit('Document introuvable.');
}
$path = DATA_DIR . '/docs/' . $d['file'];
if (!preg_match('/^[\w.-]+\.pdf$/', $d['file']) || !is_file($path)) { http_response_code(404); exit('Fichier introuvable.'); }
$name = preg_replace('/[^\w.-]+/', '_', iconv('UTF-8', 'ASCII//TRANSLIT//IGNORE', ($d['title'] ?: 'document')) ?: 'document') . '.pdf';
header('Content-Type: application/pdf');
header('Content-Length: ' . filesize($path));
header('Content-Disposition: ' . (get('dl') ? 'attachment' : 'inline') . '; filename="' . $name . '"');
header('Cache-Control: private, no-store');
header('X-Content-Type-Options: nosniff');
readfile($path);
