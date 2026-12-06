<?php
/**
 * GymRénov – noyau commun (base de données, sessions, sécurité, utilitaires).
 * Chaque page définit $BASE ('' à la racine, '../' dans admin/ et espace/) avant d'inclure ce fichier.
 */
declare(strict_types=1);

if (!isset($BASE)) { $BASE = ''; }

define('APP_DIR', dirname(__DIR__));
define('DATA_DIR', APP_DIR . '/data');
define('UPLOAD_DIR', APP_DIR . '/uploads');
define('DB_FILE', DATA_DIR . '/gymrenov.sqlite');
define('APP_VERSION', '2.6.0');

date_default_timezone_set('Europe/Paris');
mb_internal_encoding('UTF-8');

// ---------- Session sécurisée ----------
if (session_status() !== PHP_SESSION_ACTIVE) {
    $secure = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off') || (($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https');
    session_name('GYMRENOVSESS');
    session_set_cookie_params(['lifetime' => 0, 'path' => '/', 'secure' => $secure, 'httponly' => true, 'samesite' => 'Lax']);
    session_start();
}

header('X-Content-Type-Options: nosniff');
header('Referrer-Policy: same-origin');
header('X-Frame-Options: SAMEORIGIN');

require_once __DIR__ . '/schema.php';
require_once __DIR__ . '/icons.php';

// ---------- Base de données ----------
function db(): PDO
{
    static $pdo = null;
    if ($pdo) return $pdo;
    if (!is_dir(DATA_DIR)) @mkdir(DATA_DIR, 0775, true);
    $pdo = new PDO('sqlite:' . DB_FILE, null, null, [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
    ]);
    $pdo->exec('PRAGMA foreign_keys = ON');
    $pdo->exec('PRAGMA busy_timeout = 5000');
    schema_ensure($pdo);
    return $pdo;
}

function q(string $sql, array $p = []): PDOStatement
{
    $st = db()->prepare($sql);
    $st->execute($p);
    return $st;
}
function one(string $sql, array $p = []): ?array { $r = q($sql, $p)->fetch(); return $r ?: null; }
function all(string $sql, array $p = []): array { return q($sql, $p)->fetchAll(); }
function val(string $sql, array $p = []) { $r = q($sql, $p)->fetchColumn(); return $r === false ? null : $r; }
function now(): string { return date('Y-m-d H:i:s'); }

function is_installed(): bool
{
    return is_file(DB_FILE) && (int) val('SELECT COUNT(*) FROM admins') > 0;
}

// ---------- Réglages (textes du site) ----------
function setting(string $k, string $default = ''): string
{
    static $cache = null;
    if ($cache === null) {
        $cache = [];
        foreach (all('SELECT k, v FROM settings') as $r) $cache[$r['k']] = $r['v'];
    }
    if (array_key_exists($k, $cache)) return (string) $cache[$k];
    $d = default_settings();
    return $d[$k] ?? $default;
}
function set_setting(string $k, string $v): void
{
    q('INSERT INTO settings(k, v) VALUES(?, ?) ON CONFLICT(k) DO UPDATE SET v = excluded.v', [$k, $v]);
}

// ---------- Sortie / URL ----------
function e($s): string { return htmlspecialchars((string) ($s ?? ''), ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8'); }
function url(string $path = ''): string { global $BASE; return $BASE . ltrim($path, '/'); }
function redirect(string $to): void
{
    // Envoi de photos fait par le navigateur (barre de progression) : il suit lui-même la redirection.
    if (($_SERVER['HTTP_X_GYM_UPLOAD'] ?? '') === '1') { header('Content-Type: application/json'); echo json_encode(['redirect' => $to]); exit; }
    header('Location: ' . $to); exit;
}
function ini_bytes(string $v): int
{
    $v = trim($v); $n = (float) $v; $u = strtolower(substr($v, -1));
    return (int) ($u === 'g' ? $n * 1073741824 : ($u === 'm' ? $n * 1048576 : ($u === 'k' ? $n * 1024 : $n)));
}
function nl(string $s): string { return nl2br(e($s)); }

function flash(string $msg, string $type = 'ok'): void { $_SESSION['flash'][] = [$type, $msg]; }
function flashes(): string
{
    $out = '';
    foreach ($_SESSION['flash'] ?? [] as [$t, $m]) $out .= '<div class="flash flash-' . e($t) . '" role="status">' . e($m) . '</div>';
    unset($_SESSION['flash']);
    return $out;
}

// ---------- CSRF ----------
function csrf_token(): string
{
    if (empty($_SESSION['csrf'])) $_SESSION['csrf'] = bin2hex(random_bytes(32));
    return $_SESSION['csrf'];
}
function csrf_field(): string { return '<input type="hidden" name="csrf" value="' . e(csrf_token()) . '">'; }
function csrf_check(): void
{
    if ($_SERVER['REQUEST_METHOD'] === 'POST' && !hash_equals(csrf_token(), (string) ($_POST['csrf'] ?? ''))) {
        http_response_code(400);
        if (empty($_POST) && (int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 0) {
            exit('Envoi trop lourd pour l’hébergement (maximum ' . ini_get('post_max_size') . ' par envoi). Revenez en arrière et envoyez moins de fichiers à la fois, ou des fichiers plus légers.');
        }
        exit('Session expirée. Rechargez la page et réessayez.');
    }
}
function is_post(): bool { return $_SERVER['REQUEST_METHOD'] === 'POST'; }
function post(string $k, string $d = ''): string { return trim((string) ($_POST[$k] ?? $d)); }
function get(string $k, string $d = ''): string { return trim((string) ($_GET[$k] ?? $d)); }

// ---------- Authentification ----------
function client_ip(): string { return substr((string) ($_SERVER['REMOTE_ADDR'] ?? '0'), 0, 64); }

function too_many_attempts(string $area): bool
{
    q("DELETE FROM login_attempts WHERE at < ?", [date('Y-m-d H:i:s', time() - 3600)]);
    $n = (int) val("SELECT COUNT(*) FROM login_attempts WHERE ip = ? AND area = ? AND at > ?", [client_ip(), $area, date('Y-m-d H:i:s', time() - 900)]);
    return $n >= 8;
}
function record_failed_attempt(string $area): void { q('INSERT INTO login_attempts(ip, area, at) VALUES(?,?,?)', [client_ip(), $area, now()]); }
function clear_attempts(string $area): void { q('DELETE FROM login_attempts WHERE ip = ? AND area = ?', [client_ip(), $area]); }

function current_admin(): ?array
{
    if (empty($_SESSION['admin_id'])) return null;
    return one('SELECT * FROM admins WHERE id = ?', [$_SESSION['admin_id']]);
}
function require_admin(): array
{
    if (!is_installed()) redirect(url('install.php'));
    $a = current_admin();
    if (!$a) redirect(url('admin/login.php'));
    extend_series();
    return $a;
}
function current_client(): ?array
{
    if (empty($_SESSION['client_id'])) return null;
    return one('SELECT * FROM clients WHERE id = ? AND active = 1', [$_SESSION['client_id']]);
}
function require_client(bool $allowPwChange = false): array
{
    if (!is_installed()) redirect(url('install.php'));
    $c = current_client();
    if (!$c) redirect(url('espace/login.php'));
    if (!$allowPwChange && (int) $c['must_change_pw'] === 1) redirect(url('espace/compte.php?first=1'));
    extend_series();
    return $c;
}

function random_password(int $len = 10): string
{
    $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789';
    $p = '';
    for ($i = 0; $i < $len; $i++) $p .= $chars[random_int(0, strlen($chars) - 1)];
    return $p;
}

// ---------- Dates ----------
const FR_MONTHS = ['', 'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
const FR_DAYS = ['dimanche', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi'];

function fr_date(?string $iso, bool $withDay = false): string
{
    if (!$iso) return '';
    $t = strtotime($iso);
    if (!$t) return e($iso);
    $s = (int) date('j', $t) . ' ' . FR_MONTHS[(int) date('n', $t)] . ' ' . date('Y', $t);
    return $withDay ? FR_DAYS[(int) date('w', $t)] . ' ' . $s : $s;
}
function fr_short(?string $iso): string { return $iso ? date('d/m/Y', strtotime($iso)) : ''; }
function days_until(string $iso): int { return (int) floor((strtotime($iso) - strtotime(date('Y-m-d'))) / 86400); }

// ---------- Envoi de fichiers ----------
const IMG_TYPES = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp', 'image/gif' => 'gif'];
const VIDEO_TYPES = ['video/mp4' => 'mp4', 'video/webm' => 'webm', 'video/quicktime' => 'mov'];

/** Normalise un champ <input type=file multiple> en liste de fichiers. */
function files_list(string $field): array
{
    if (empty($_FILES[$field])) return [];
    $f = $_FILES[$field];
    if (!is_array($f['name'])) return [$f];
    $out = [];
    foreach ($f['name'] as $i => $n) {
        $out[$i] = ['name' => $n, 'type' => $f['type'][$i], 'tmp_name' => $f['tmp_name'][$i], 'error' => $f['error'][$i], 'size' => $f['size'][$i]];
    }
    return $out;
}

/**
 * Enregistre un fichier envoyé. Retourne [chemin relatif, 'photo'|'video'] ou null.
 * Les images sont réduites à 1800 px max (si GD est disponible).
 */
function save_upload(array $file, string $subdir, bool $allowVideo = false): ?array
{
    if (($file['error'] ?? UPLOAD_ERR_NO_FILE) !== UPLOAD_ERR_OK || !is_uploaded_file($file['tmp_name'])) return null;
    $mime = (new finfo(FILEINFO_MIME_TYPE))->file($file['tmp_name']) ?: '';
    $kind = null;
    if (isset(IMG_TYPES[$mime])) { $kind = 'photo'; $ext = IMG_TYPES[$mime]; }
    elseif ($allowVideo && isset(VIDEO_TYPES[$mime])) { $kind = 'video'; $ext = VIDEO_TYPES[$mime]; }
    else return null;

    $dir = UPLOAD_DIR . '/' . $subdir;
    if (!is_dir($dir)) @mkdir($dir, 0775, true);
    $name = date('Ymd-His') . '-' . bin2hex(random_bytes(5)) . '.' . $ext;
    $dest = $dir . '/' . $name;

    if ($kind === 'photo' && $ext !== 'gif' && function_exists('imagecreatefromstring')) {
        $resized = resize_image($file['tmp_name'], $dest, $ext, 1800);
        if (!$resized && !move_uploaded_file($file['tmp_name'], $dest)) return null;
    } elseif (!move_uploaded_file($file['tmp_name'], $dest)) {
        return null;
    }
    @chmod($dest, 0644);
    return ['uploads/' . $subdir . '/' . $name, $kind];
}

function resize_image(string $src, string $dest, string $ext, int $max): bool
{
    $data = @file_get_contents($src);
    if ($data === false) return false;
    $img = @imagecreatefromstring($data);
    if (!$img) return false;
    // Corrige l'orientation des photos de téléphone
    if ($ext === 'jpg' && function_exists('exif_read_data')) {
        $exif = @exif_read_data($src);
        $o = (int) ($exif['Orientation'] ?? 1);
        if ($o === 3) $img = imagerotate($img, 180, 0);
        elseif ($o === 6) $img = imagerotate($img, -90, 0);
        elseif ($o === 8) $img = imagerotate($img, 90, 0);
    }
    $w = imagesx($img); $h = imagesy($img);
    $r = min(1, $max / max($w, $h));
    if ($r < 1) {
        $nw = (int) round($w * $r); $nh = (int) round($h * $r);
        $dst = imagecreatetruecolor($nw, $nh);
        if ($ext === 'png' || $ext === 'webp') { imagealphablending($dst, false); imagesavealpha($dst, true); }
        imagecopyresampled($dst, $img, 0, 0, 0, 0, $nw, $nh, $w, $h);
        $img = $dst;
    }
    $ok = match ($ext) {
        'png' => imagepng($img, $dest, 7),
        'webp' => function_exists('imagewebp') ? imagewebp($img, $dest, 82) : false,
        default => imagejpeg($img, $dest, 84),
    };
    return (bool) $ok;
}

/** Enregistre une image reçue en data:URL (photos prises dans l'appli). Retourne le chemin relatif ou null. */
function save_data_image(string $dataUrl, string $subdir): ?string
{
    if (!preg_match('#^data:image/(jpeg|png|webp);base64,#', $dataUrl)) return null;
    $bin = base64_decode(substr($dataUrl, strpos($dataUrl, ',') + 1), true);
    if ($bin === false || strlen($bin) > 15 * 1024 * 1024) return null;
    $mime = (new finfo(FILEINFO_MIME_TYPE))->buffer($bin) ?: '';
    if (!isset(IMG_TYPES[$mime]) || $mime === 'image/gif') return null;
    $dir = UPLOAD_DIR . '/' . $subdir;
    if (!is_dir($dir)) @mkdir($dir, 0775, true);
    $name = date('Ymd-His') . '-' . bin2hex(random_bytes(5)) . '.' . IMG_TYPES[$mime];
    if (file_put_contents($dir . '/' . $name, $bin) === false) return null;
    @chmod($dir . '/' . $name, 0644);
    return 'uploads/' . $subdir . '/' . $name;
}

/** Documents PDF (devis, rapports) : rangés dans data/docs, inaccessibles directement depuis le web. */
function save_pdf_document(string $base64): ?string
{
    $bin = base64_decode(preg_replace('#^data:application/pdf;[^,]*,#', '', $base64), true);
    if ($bin === false || !str_starts_with($bin, '%PDF') || strlen($bin) > 40 * 1024 * 1024) return null;
    $dir = DATA_DIR . '/docs';
    if (!is_dir($dir)) @mkdir($dir, 0775, true);
    $name = date('Ymd-His') . '-' . bin2hex(random_bytes(8)) . '.pdf';
    return file_put_contents($dir . '/' . $name, $bin) === false ? null : $name;
}
function delete_document_file(?string $name): void
{
    if ($name && preg_match('/^[\w.-]+\.pdf$/', $name) && is_file(DATA_DIR . '/docs/' . $name)) @unlink(DATA_DIR . '/docs/' . $name);
}
const DOC_TYPES = ['devis' => 'Devis', 'rapport' => 'Rapport d’intervention', 'facture' => 'Facture'];

function delete_upload(?string $rel): void
{
    if (!$rel || !str_starts_with($rel, 'uploads/') || str_contains($rel, '..')) return;
    $p = APP_DIR . '/' . $rel;
    if (is_file($p)) @unlink($p);
}

// ---------- Métier ----------
const STATES = ['ok' => 'Bon état', 'surv' => 'À surveiller', 'rep' => 'À réparer'];
const STATUSES = ['planned' => 'Planifiée', 'done' => 'Réalisée', 'cancelled' => 'Annulée'];
const FAMILIES = [
    'rower' => 'Rameurs', 'ski' => 'SkiErg', 'bike' => 'Vélos', 'treadmill' => 'Tapis de course',
    'strength' => 'StrengthErg', 'other' => 'Autres appareils',
];
const FAMILY_ONE = [
    'rower' => 'Rameur', 'ski' => 'SkiErg', 'bike' => 'Vélo', 'treadmill' => 'Tapis',
    'strength' => 'StrengthErg', 'other' => 'Appareil',
];

function state_badge(string $s): string { return '<span class="badge st-' . e($s) . '">' . e(STATES[$s] ?? $s) . '</span>'; }
function status_badge(string $s): string { return '<span class="badge sta-' . e($s) . '">' . e(STATUSES[$s] ?? $s) . '</span>'; }

/** Notification e-mail à l'administrateur (silencieuse si l'hébergeur bloque mail()). */
function notify_admin(string $subject, string $body): void
{
    $to = setting('notify_email', setting('contact_email'));
    if (!$to || !filter_var($to, FILTER_VALIDATE_EMAIL)) return;
    $from = setting('contact_email');
    $headers = "Content-Type: text/plain; charset=UTF-8\r\n";
    if ($from && filter_var($from, FILTER_VALIDATE_EMAIL)) $headers .= "From: GymRénov <{$from}>\r\n";
    @mail($to, '=?UTF-8?B?' . base64_encode('[GymRénov] ' . $subject) . '?=', $body, $headers);
}

function pending_requests_count(): int { return (int) val("SELECT COUNT(*) FROM requests WHERE status = 'pending'") + (int) val("SELECT COUNT(*) FROM bookings WHERE status = 'pending'"); }
function unread_messages_count(): int { return (int) val("SELECT COUNT(*) FROM messages WHERE is_read = 0"); }

const FR_MONTHS_SHORT = ['', 'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
/** Tri SQL des familles dans l'ordre logique (rameurs, SkiErg, vélos…) – alias de table « m ». */
const FAM_ORDER = "CASE m.family WHEN 'rower' THEN 1 WHEN 'ski' THEN 2 WHEN 'bike' THEN 3 WHEN 'treadmill' THEN 4 WHEN 'strength' THEN 5 ELSE 6 END";

// ---------- Séries récurrentes ----------
const REPEATS = [
    '7' => ['Toutes les semaines', 7, 'days'], '14' => ['Tous les 15 jours', 14, 'days'], '21' => ['Toutes les 3 semaines', 21, 'days'],
    'month' => ['Tous les mois', 1, 'months'], '2month' => ['Tous les 2 mois', 2, 'months'], '3month' => ['Tous les 3 mois', 3, 'months'],
    '6month' => ['Tous les 6 mois', 6, 'months'],
];
const SERIES_HORIZON_DAYS = 365; // les séries sans fin sont toujours remplies un an à l'avance

/** Date de la n-ième occurrence (n = 0 : date de départ). Les mois gardent le même jour (ou le dernier jour du mois). */
function nth_date(string $start, string $repeat, int $n): string
{
    [, $k, $unit] = REPEATS[$repeat];
    $t = strtotime($start);
    if ($unit === 'days') return date('Y-m-d', strtotime("+" . ($k * $n) . " days", $t));
    $y = (int) date('Y', $t); $m = (int) date('n', $t) + $k * $n; $d = (int) date('j', $t);
    $y += intdiv($m - 1, 12); $m = (($m - 1) % 12) + 1;
    return sprintf('%04d-%02d-%02d', $y, $m, min($d, cal_days($y, $m)));
}
function cal_days(int $y, int $m): int { return (int) date('t', mktime(0, 0, 0, $m, 1, $y)); }

/** Jours de la semaine (0 = dimanche … 6 = samedi), dans l'ordre lundi → dimanche. */
const WEEKDAYS = [1 => 'Lundi', 2 => 'Mardi', 3 => 'Mercredi', 4 => 'Jeudi', 5 => 'Vendredi', 6 => 'Samedi', 0 => 'Dimanche'];
const WEEKDAYS_SHORT = [1 => 'lun.', 2 => 'mar.', 3 => 'mer.', 4 => 'jeu.', 5 => 'ven.', 6 => 'sam.', 0 => 'dim.'];

/** "6,0" → [6, 0] ; liste vide = n'importe quel jour. */
function parse_days($v): array
{
    $out = [];
    foreach (is_array($v) ? $v : explode(',', (string) $v) as $d) if (is_numeric($d) && (int) $d >= 0 && (int) $d <= 6) $out[(int) $d] = (int) $d;
    return array_values($out);
}

/**
 * Cale une date sur le jour autorisé le plus proche (au plus 3 jours avant ou après ;
 * à égalité, le jour d'avant). Sans jour imposé, la date ne bouge pas.
 */
function snap_day(string $date, array $days): string
{
    if (!$days || in_array((int) date('w', strtotime($date)), $days, true)) return $date;
    foreach ([-1, 1, -2, 2, -3, 3] as $o) {
        $d = date('Y-m-d', strtotime("$date $o days"));
        if (in_array((int) date('w', strtotime($d)), $days, true)) return $d;
    }
    return $date;
}

/** Date de la n-ième intervention d'une série, calée sur ses jours autorisés. */
function series_date(array $s, int $n): string
{
    return snap_day(nth_date($s['start_date'], $s['step'], $n), parse_days($s['days'] ?? ''));
}

function days_label(array $days): string
{
    if (!$days) return '';
    $names = [];
    foreach (WEEKDAYS as $k => $l) if (in_array($k, $days, true)) $names[] = count($days) === 1 ? mb_strtolower($l) : WEEKDAYS_SHORT[$k];
    return count($days) === 1 ? 'le ' . $names[0] : implode(' / ', $names);
}

/** Crée les interventions manquantes d'une série jusqu'à sa date de fin (ou un an à l'avance si elle est sans fin). */
function fill_series(array $s): int
{
    $limit = $s['until'] ?: date('Y-m-d', strtotime('+' . SERIES_HORIZON_DAYS . ' days'));
    $n = (int) $s['last_n']; $added = 0;
    while ($added < 400) {
        $d = series_date($s, $n + 1);
        if ($d > $limit) break;
        $n++;
        q('INSERT INTO interventions(client_id, date, time, title, details, status, series_id, created_at) VALUES(?,?,?,?,?,?,?,?)',
          [$s['client_id'], $d, $s['time'], $s['title'], $s['details'], 'planned', $s['id'], now()]);
        $added++;
    }
    if ($n !== (int) $s['last_n']) q('UPDATE series SET last_n = ? WHERE id = ?', [$n, $s['id']]);
    return $added;
}

/** Prolonge automatiquement les séries sans date de fin (appelé à chaque ouverture de l'admin ou de l'espace client). */
function extend_series(): void
{
    $horizon = date('Y-m-d', strtotime('+' . (SERIES_HORIZON_DAYS - 7) . ' days'));
    foreach (all("SELECT * FROM series WHERE until IS NULL AND active = 1") as $s) {
        if (series_date($s, (int) $s['last_n'] + 1) <= $horizon) fill_series($s);
    }
}

function series_label(?string $seriesId): string
{
    if (!$seriesId) return '';
    $s = one('SELECT * FROM series WHERE id = ?', [$seriesId]);
    if (!$s) return 'Série';
    $days = parse_days($s['days'] ?? '');
    return (REPEATS[$s['step']][0] ?? 'Série') . ($days ? ', ' . days_label($days) : '') . ($s['active'] ? ($s['until'] ? ' jusqu’au ' . fr_short($s['until']) : ' · sans fin') : ' · arrêtée');
}

// ---------- Images du site vitrine ----------
/**
 * Emplacements d'images modifiables dans Administration → Site vitrine.
 * clé du réglage => [rubrique, nom, conseil, vidéo acceptée, ancre sur le site]
 */
function site_image_slots(): array
{
    $lines = fn(string $k) => array_values(array_filter(array_map('trim', explode("\n", setting($k)))));
    $slots = [
        'img_logo' => ['Accueil', 'Logo', 'En haut et en bas du site. PNG à fond transparent conseillé.', false, 'top'],
        'hero_media' => ['Accueil', 'Fond de l’accueil', 'Photo ou vidéo en plein écran, derrière le grand titre.', true, 'top'],
        'img_hero_visual' => ['Accueil', 'Image à droite du titre', 'Remplace le rameur dessiné. Photo carrée conseillée (une machine, toi en intervention…).', false, 'top'],
    ];
    foreach ($lines('steps') as $i => $l) {
        $slots['img_step_' . ($i + 1)] = ['Présentation', 'Étape ' . ($i + 1) . ' : ' . explode('|', $l)[0], 'Photo en haut de la carte de l’étape.', false, 'methode'];
    }
    $slots['about_media'] = ['Présentation', 'Grande image : ' . setting('about_title'), 'Grande image à côté du texte (le vélo dessiné par défaut). Photo ou vidéo.', true, 'presentation'];
    foreach ($lines('offers') as $i => $l) {
        $slots['img_offer_' . ($i + 1)] = ['Formules et tarifs', 'Formule : ' . explode('|', $l)[0], 'Photo en haut de la carte de la formule.', false, 'formules'];
    }
    $slots['img_prices'] = ['Formules et tarifs', 'Image au-dessus de la grille tarifaire', 'Bandeau large (format paysage).', false, 'formules'];
    $slots['img_portal'] = ['Espace client et contact', 'Image de l’espace client', 'Remplace la maquette de calendrier (ex. capture d’écran de l’espace client sur téléphone).', false, 'espace'];
    $slots['img_contact'] = ['Espace client et contact', 'Image de la section contact', 'Photo de toi, de ton véhicule, d’une intervention…', false, 'contact'];
    return $slots;
}

function site_img(string $key): string { return setting($key); }
function site_logo(): string { return setting('img_logo') ?: 'assets/img/logo-dark.png'; }
function is_video_path(string $p): bool { return (bool) preg_match('/\.(mp4|webm|mov)$/i', $p); }

require_once __DIR__ . '/dispo.php';
require_once __DIR__ . '/fredvitres.php';
