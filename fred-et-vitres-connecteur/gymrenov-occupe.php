<?php
/**
 * Connecteur GymRénov pour le planning Fred et Vitres (app.fredetvitres.fr/rendez-vous).
 *
 * À copier dans le dossier rendez-vous/ (ou rendez-vous/api/) du site Fred et Vitres, puis :
 *   require_once __DIR__ . '/gymrenov-occupe.php';
 *
 * - public-slots.php : $slots = gymrenov_filtrer_creneaux($slots);  → les dates prises par GymRénov disparaissent pour les clients
 * - requests.php     : if ($c = gymrenov_conflit($debut, $fin)) { refuser("Créneau déjà pris"); }  → sécurité au moment de l'envoi
 * - planning admin   : foreach (gymrenov_occupe() as $o) { afficher $o['title'], $o['start'], $o['end'] }  → voir les RDV GymRénov
 *
 * Le lien vient de GymRénov : Administration → Appli iPhone → « Fred et Vitres ⇄ GymRénov » → bouton Copier.
 */

// Heures sans fuseau (« 2026-12-10 09:00 ») = heure de Paris.
if (date_default_timezone_get() === 'UTC') date_default_timezone_set('Europe/Paris');

// Collez ici le lien copié dans GymRénov (ou définissez GYMRENOV_OCCUPE_URL ailleurs dans votre config).
if (!defined('GYMRENOV_OCCUPE_URL')) define('GYMRENOV_OCCUPE_URL', '');
// Durée d'un rendez-vous Fred et Vitres quand le créneau ne donne que l'heure de début (minutes).
if (!defined('GYMRENOV_DUREE_RDV_FV')) define('GYMRENOV_DUREE_RDV_FV', 120);
// Relecture au plus toutes les 5 minutes (copie gardée en cache, utilisée aussi si GymRénov ne répond pas).
if (!defined('GYMRENOV_CACHE_SECONDES')) define('GYMRENOV_CACHE_SECONDES', 300);

/** Créneaux pris par GymRénov : liste de ['title', 'start' (timestamp), 'end' (timestamp), 'allDay', 'type', 'status']. */
function gymrenov_occupe(): array
{
    static $memo = null;
    if ($memo !== null) return $memo;
    if (GYMRENOV_OCCUPE_URL === '') return $memo = [];
    $cache = sys_get_temp_dir() . '/gymrenov-occupe-' . md5(GYMRENOV_OCCUPE_URL) . '.json';
    $raw = null;
    if (is_file($cache) && time() - filemtime($cache) < GYMRENOV_CACHE_SECONDES) $raw = @file_get_contents($cache);
    if (!$raw) {
        $fresh = gymrenov_http(GYMRENOV_OCCUPE_URL);
        $j = $fresh ? json_decode($fresh, true) : null;
        if (is_array($j) && !empty($j['ok'])) { $raw = $fresh; @file_put_contents($cache, $fresh, LOCK_EX); }
        elseif (is_file($cache)) $raw = @file_get_contents($cache); // GymRénov injoignable : on garde la dernière copie
    }
    $j = $raw ? json_decode($raw, true) : null;
    $out = [];
    foreach ((is_array($j) ? ($j['busy'] ?? []) : []) as $b) {
        $s = strtotime((string) ($b['start'] ?? '')); $e = strtotime((string) ($b['end'] ?? ''));
        if (!$s || !$e) continue;
        $out[] = ['title' => (string) ($b['title'] ?? 'GymRénov'), 'start' => $s, 'end' => max($e, $s + 60), 'allDay' => !empty($b['allDay']),
                  'type' => (string) ($b['type'] ?? ''), 'status' => (string) ($b['status'] ?? ''), 'uid' => (string) ($b['uid'] ?? '')];
    }
    return $memo = $out;
}

function gymrenov_http(string $url): ?string
{
    if (function_exists('curl_init')) {
        $c = curl_init($url);
        curl_setopt_array($c, [CURLOPT_RETURNTRANSFER => true, CURLOPT_FOLLOWLOCATION => true, CURLOPT_CONNECTTIMEOUT => 3, CURLOPT_TIMEOUT => 6,
                               CURLOPT_USERAGENT => 'FredEtVitres/rendez-vous', CURLOPT_HTTPHEADER => ['Accept: application/json']]);
        $r = curl_exec($c); $code = (int) curl_getinfo($c, CURLINFO_HTTP_CODE); curl_close($c);
        return ($r !== false && $code < 400) ? $r : null;
    }
    $r = @file_get_contents($url, false, stream_context_create(['http' => ['timeout' => 6]]));
    return $r === false ? null : $r;
}

/** Ce que GymRénov a déjà entre deux instants (timestamps), en texte ; null si libre. */
function gymrenov_conflit(int $debut, int $fin): ?string
{
    $l = [];
    foreach (gymrenov_occupe() as $o) if ($debut < $o['end'] && $fin > $o['start']) $l[] = $o['title'];
    return $l ? implode(' ; ', array_unique($l)) : null;
}

/**
 * Retire des créneaux proposés aux clients ceux qui tombent sur un rendez-vous GymRénov.
 * Chaque créneau doit avoir 'startsAt' (ISO) ou 'date' + 'time' ; 'endsAt' ou 'durationMinutes' facultatifs.
 */
function gymrenov_filtrer_creneaux(array $slots): array
{
    if (!gymrenov_occupe()) return $slots;
    return array_values(array_filter($slots, function ($x) {
        $x = (array) $x;
        $s = strtotime((string) ($x['startsAt'] ?? $x['starts_at'] ?? (($x['date'] ?? '') . ' ' . ($x['time'] ?? ''))));
        if (!$s) return true;
        $e = isset($x['endsAt']) || isset($x['ends_at']) ? strtotime((string) ($x['endsAt'] ?? $x['ends_at'])) : 0;
        if (!$e) $e = $s + 60 * (int) ($x['durationMinutes'] ?? $x['duration_minutes'] ?? GYMRENOV_DUREE_RDV_FV);
        return gymrenov_conflit($s, $e) === null;
    }));
}

/**
 * Pour l'autre sens (Fred et Vitres → GymRénov) : transforme vos rendez-vous en agenda .ics que GymRénov sait lire.
 * $rdv = [['id' => …, 'start' => '2026-12-10 09:00', 'end' => '2026-12-10 11:00' (facultatif), 'title' => 'Vitres M. Dupont'], …]
 * Exemple de fichier rendez-vous/api/agenda-gymrenov.php :
 *   require 'gymrenov-occupe.php';
 *   if (!hash_equals('UNE-CLE-SECRETE', $_GET['k'] ?? '')) { http_response_code(404); exit; }
 *   $rdv = … vos rendez-vous confirmés à venir, lus dans votre base …;
 *   fredvitres_ics($rdv);
 * Puis coller https://app.fredetvitres.fr/rendez-vous/api/agenda-gymrenov.php?k=UNE-CLE-SECRETE dans GymRénov.
 */
function fredvitres_ics(array $rdv): void
{
    $esc = fn($s) => str_replace(["\\", "\r\n", "\n", ',', ';'], ['\\\\', '\\n', '\\n', '\\,', '\;'], (string) $s);
    $L = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//FredEtVitres//Planning//FR', 'METHOD:PUBLISH', 'X-WR-CALNAME:Fred et Vitres'];
    foreach ($rdv as $r) {
        $s = strtotime((string) ($r['start'] ?? '')); if (!$s) continue;
        $e = !empty($r['end']) ? strtotime((string) $r['end']) : $s + 60 * GYMRENOV_DUREE_RDV_FV;
        array_push($L, 'BEGIN:VEVENT', 'UID:fv-' . $esc($r['id'] ?? md5($s . ($r['title'] ?? ''))) . '@fredetvitres', 'DTSTAMP:' . gmdate('Ymd\THis\Z'),
            'DTSTART:' . gmdate('Ymd\THis\Z', $s), 'DTEND:' . gmdate('Ymd\THis\Z', max($e, $s + 60)),
            'SUMMARY:' . $esc($r['title'] ?? 'Rendez-vous'), 'TRANSP:OPAQUE', 'END:VEVENT');
    }
    $L[] = 'END:VCALENDAR';
    header('Content-Type: text/calendar; charset=utf-8');
    header('Cache-Control: no-store');
    echo implode("\r\n", $L) . "\r\n";
}
