<?php
/**
 * Point d'entrée de l'appli iPhone GymRénov.
 * Authentification par le code de connexion généré dans Administration → Appli iPhone,
 * envoyé dans l'en-tête X-GymRenov-Token (l'en-tête Authorization est souvent filtré chez IONOS).
 */
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/appsync.php';

header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');

function out(array $d, int $code = 200): void
{
    http_response_code($code);
    echo json_encode($d, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

if (!is_installed()) out(['error' => 'Le site n’est pas encore installé.'], 503);
$token = (string) ($_SERVER['HTTP_X_GYMRENOV_TOKEN'] ?? '');
if (too_many_attempts('app')) out(['error' => 'Trop d’essais. Réessayez dans un quart d’heure.'], 429);
if (!app_token_ok($token)) {
    record_failed_attempt('app');
    out(['error' => 'Code de connexion refusé. Générez-en un nouveau dans Administration → Appli iPhone.'], 401);
}

$action = get('action', 'ping');
$raw = file_get_contents('php://input') ?: '';
if (strlen($raw) > 40 * 1024 * 1024) out(['error' => 'Envoi trop volumineux.'], 413);
$in = $raw !== '' ? json_decode($raw, true) : [];
if ($raw !== '' && !is_array($in)) out(['error' => 'Données illisibles.'], 400);

try {
    switch ($action) {
        case 'ping':
            out(['ok' => true, 'company' => setting('company_name', 'GymRénov'), 'version' => APP_VERSION]);

        case 'sync':
            extend_series();
            $since = preg_match('/^\d{4}-\d\d-\d\dT[\d:.]+Z$/', (string) ($in['since'] ?? '')) ? $in['since'] : '';
            $counts = ['facilities' => 0, 'assets' => 0, 'visits' => 0, 'deleted' => 0];
            db()->beginTransaction();
            foreach (['visit', 'asset', 'facility'] as $kind) {
                foreach ((array) ($in['deleted'] ?? []) as $d) if (is_array($d) && ($d['kind'] ?? '') === $kind) { apply_deleted($d); $counts['deleted']++; }
            }
            foreach ((array) ($in['facilities'] ?? []) as $f) if (is_array($f)) { apply_facility($f); $counts['facilities']++; }
            foreach ((array) ($in['assets'] ?? []) as $a) if (is_array($a)) { apply_asset($a); $counts['assets']++; }
            foreach ((array) ($in['visits'] ?? []) as $v) if (is_array($v)) { apply_visit($v); $counts['visits']++; }
            // Rendez-vous des autres calendriers de l'iPhone : remplacent la liste précédente.
            if (isset($in['busy']) && is_array($in['busy'])) {
                q("DELETE FROM busy WHERE source = 'phone'");
                foreach (array_slice($in['busy'], 0, 3000) as $b) {
                    if (!is_array($b) || !($s = strtotime((string) ($b['start'] ?? ''))) || !($e = strtotime((string) ($b['end'] ?? '')))) continue;
                    $all = !empty($b['allDay']);
                    if ($all) { $e = max($s, $e - 1); $startAt = date('Y-m-d 00:00:00', $s); $endAt = date('Y-m-d 23:59:59', $e); }
                    else { $startAt = date('Y-m-d H:i:s', $s); $endAt = date('Y-m-d H:i:s', max($e, $s + 60)); }
                    q('INSERT INTO busy(source, uid, title, calendar, start_at, end_at, all_day, created_at) VALUES(?,?,?,?,?,?,?,?)',
                      ['phone', str_in($b['id'] ?? '', 200), str_in($b['title'] ?? '', 200), str_in($b['calendar'] ?? '', 80), $startAt, $endAt, $all ? 1 : 0, now()]);
                }
                $counts['busy'] = count($in['busy']);
                set_setting('app_last_busy', now());
            }
            db()->commit();
            $stamp = sync_stamp();
            $pull = sync_pull($since);
            set_setting('app_last_sync', now());
            set_setting('app_last_device', str_in($in['device'] ?? '', 80));
            out(['ok' => true, 'stamp' => $stamp, 'received' => $counts] + $pull);

        case 'backup':
            if (!isset($in['facilities'])) out(['error' => 'Sauvegarde non reconnue.'], 400);
            $dir = DATA_DIR . '/app-backups';
            if (!is_dir($dir)) @mkdir($dir, 0775, true);
            $file = $dir . '/GymRenov-sauvegarde-' . date('Y-m-d-His') . '.json';
            if (file_put_contents($file, $raw) === false) out(['error' => 'Impossible d’écrire la sauvegarde sur le serveur.'], 500);
            $files = glob($dir . '/*.json') ?: [];
            sort($files);
            while (count($files) > 20) @unlink(array_shift($files));
            set_setting('app_last_backup', now());
            out(['ok' => true, 'saved' => basename($file)]);
    }
    out(['error' => 'Action inconnue.'], 400);
} catch (Throwable $e) {
    if (db()->inTransaction()) db()->rollBack();
    error_log('GymRenov sync: ' . $e->getMessage());
    out(['error' => 'Erreur du serveur : ' . $e->getMessage()], 500);
}
