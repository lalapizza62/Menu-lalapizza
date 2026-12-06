<?php
/**
 * Créneaux pris par GymRénov, lus par le planning Fred et Vitres pour bloquer ces dates.
 *   api/occupe.php?k=JETON                → JSON  {ok, company, generated, busy:[{uid,type,status,title,allDay,date,start,end,…}]}
 *   api/occupe.php?k=JETON&format=ics     → même contenu en agenda iCalendar
 *   &from=AAAA-MM-JJ&to=AAAA-MM-JJ        → période (par défaut : d'il y a 2 jours à dans 400 jours)
 * Jeton visible (et remplaçable) dans Administration → Appli iPhone → Fred et Vitres.
 */
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';

header('Cache-Control: no-store');
$k = (string) ($_GET['k'] ?? '');
if (!is_installed() || too_many_attempts('fvfeed')) { http_response_code(404); exit; }
if (fv_setting('fv_export_token') === '' || !hash_equals(fv_setting('fv_export_token'), $k)) {
    record_failed_attempt('fvfeed');
    http_response_code(404);
    exit('Lien introuvable.');
}

$re = '/^\d{4}-\d{2}-\d{2}$/';
$from = preg_match($re, (string) ($_GET['from'] ?? '')) ? $_GET['from'] : date('Y-m-d', strtotime('-2 days'));
$to = preg_match($re, (string) ($_GET['to'] ?? '')) ? $_GET['to'] : date('Y-m-d', strtotime('+400 days'));
if ($to < $from || strtotime($to) - strtotime($from) > 800 * 86400) $to = date('Y-m-d', strtotime($from . ' +400 days'));
$busy = gym_busy_export($from, $to);
set_setting('fv_export_last_read', now());

if (($_GET['format'] ?? '') === 'ics') {
    $esc = fn(string $s) => str_replace(["\\", "\r\n", "\n", ',', ';'], ['\\\\', '\\n', '\\n', '\\,', '\;'], $s);
    $utc = fn(string $iso) => gmdate('Ymd\THis\Z', strtotime($iso));
    $host = preg_replace('/[^a-z0-9.-]/i', '', $_SERVER['HTTP_HOST'] ?? 'gymrenov');
    $L = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//GymRenov//Occupe//FR', 'CALSCALE:GREGORIAN', 'METHOD:PUBLISH',
          'X-WR-CALNAME:' . $esc(setting('company_name', 'GymRénov') . ' (occupé)'), 'X-WR-TIMEZONE:Europe/Paris', 'REFRESH-INTERVAL;VALUE=DURATION:PT15M'];
    foreach ($busy as $b) {
        $L[] = 'BEGIN:VEVENT';
        $L[] = 'UID:' . $b['uid'] . '@' . $host;
        $L[] = 'DTSTAMP:' . gmdate('Ymd\THis\Z');
        if ($b['allDay']) {
            $L[] = 'DTSTART;VALUE=DATE:' . date('Ymd', strtotime($b['start']));
            $L[] = 'DTEND;VALUE=DATE:' . date('Ymd', strtotime(substr($b['end'], 0, 10) . ' +1 day'));
        } else {
            $L[] = 'DTSTART:' . $utc($b['start']);
            $L[] = 'DTEND:' . $utc($b['end']);
        }
        $L[] = 'SUMMARY:' . $esc($b['title']);
        if (!empty($b['location'])) $L[] = 'LOCATION:' . $esc($b['location']);
        $L[] = 'STATUS:' . ($b['status'] === 'pending' ? 'TENTATIVE' : 'CONFIRMED');
        $L[] = 'TRANSP:OPAQUE';
        $L[] = 'END:VEVENT';
    }
    $L[] = 'END:VCALENDAR';
    header('Content-Type: text/calendar; charset=utf-8');
    header('Content-Disposition: inline; filename="gymrenov-occupe.ics"');
    echo implode("\r\n", $L) . "\r\n";
    exit;
}

header('Content-Type: application/json; charset=utf-8');
echo json_encode(['ok' => true, 'company' => setting('company_name', 'GymRénov'), 'generated' => date('c'), 'from' => $from, 'to' => $to,
                  'slots' => ['am' => SLOTS['am'], 'pm' => SLOTS['pm']], 'busy' => $busy], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
