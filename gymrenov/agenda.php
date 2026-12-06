<?php
/**
 * Flux d'agenda (iCalendar) des interventions GymRénov et des jours bloqués.
 * À ajouter comme « calendrier par abonnement » sur l'iPhone, dans Google Agenda (Gmail) ou Outlook.
 * Adresse secrète : agenda.php?k=JETON (visible dans Administration → Appli iPhone).
 */
$BASE = '';
require __DIR__ . '/inc/bootstrap.php';

$k = (string) ($_GET['k'] ?? '');
if (!is_installed() || setting('ics_token') === '' || !hash_equals(setting('ics_token'), $k)) { http_response_code(404); exit('Agenda introuvable.'); }

function ics_esc(string $s): string { return str_replace(["\\", "\r\n", "\n", ',', ';'], ['\\\\', '\\n', '\\n', '\\,', '\;'], $s); }
function ics_fold(string $line): string
{
    $out = ''; $len = 0;
    foreach (preg_split('//u', $line, -1, PREG_SPLIT_NO_EMPTY) as $ch) {
        $b = strlen($ch);
        if ($len + $b > 74) { $out .= "\r\n "; $len = 1; }
        $out .= $ch; $len += $b;
    }
    return $out . "\r\n";
}
function utc(int $t): string { return gmdate('Ymd\THis\Z', $t); }

$from = date('Y-m-d', strtotime('-90 days'));
$to = date('Y-m-d', strtotime('+400 days'));
$host = preg_replace('/[^a-z0-9.-]/i', '', $_SERVER['HTTP_HOST'] ?? 'gymrenov');
$company = setting('company_name', 'GymRénov');
$lines = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//GymRenov//Planning//FR', 'CALSCALE:GREGORIAN', 'METHOD:PUBLISH',
    'X-WR-CALNAME:' . ics_esc($company), 'X-WR-TIMEZONE:Europe/Paris', 'REFRESH-INTERVAL;VALUE=DURATION:PT1H', 'X-PUBLISHED-TTL:PT1H'];

$rows = all("SELECT i.*, c.company, c.address, c.phone FROM interventions i JOIN clients c ON c.id = i.client_id
             WHERE i.status <> 'cancelled' AND i.date BETWEEN ? AND ? ORDER BY i.date", [$from, $to]);
foreach ($rows as $i) {
    $lines[] = 'BEGIN:VEVENT';
    $lines[] = 'UID:' . ($i['uuid'] ?: 'iv' . $i['id']) . '@' . $host;
    $lines[] = 'DTSTAMP:' . utc(strtotime($i['updated_at'] ?? 'now') ?: time());
    if ($i['time']) {
        $app = $i['app_data'] ? json_decode($i['app_data'], true) : [];
        $min = (int) ($app['durationMinutes'] ?? 0) ?: visit_minutes();
        $s = strtotime($i['date'] . ' ' . substr($i['time'], 0, 5));
        $lines[] = 'DTSTART:' . utc($s);
        $lines[] = 'DTEND:' . utc($s + $min * 60);
    } else {
        $lines[] = 'DTSTART;VALUE=DATE:' . date('Ymd', strtotime($i['date']));
        $lines[] = 'DTEND;VALUE=DATE:' . date('Ymd', strtotime($i['date'] . ' +1 day'));
    }
    $lines[] = 'SUMMARY:' . ics_esc('GymRénov · ' . $i['company'] . ' – ' . $i['title'] . ($i['status'] === 'done' ? ' ✓' : ''));
    if ($i['address']) $lines[] = 'LOCATION:' . ics_esc(str_replace("\n", ', ', $i['address']));
    $lines[] = 'DESCRIPTION:' . ics_esc(trim(($i['details'] ?? '') . ($i['phone'] ? "\nTél. client : " . $i['phone'] : '')));
    $lines[] = 'STATUS:CONFIRMED';
    $lines[] = 'END:VEVENT';
}
foreach (all("SELECT * FROM busy WHERE source = 'manual' AND end_at >= ?", [$from]) as $b) {
    $lines[] = 'BEGIN:VEVENT';
    $lines[] = 'UID:busy' . $b['id'] . '@' . $host;
    $lines[] = 'DTSTAMP:' . utc(strtotime($b['created_at'] ?? 'now') ?: time());
    if ($b['all_day']) {
        $lines[] = 'DTSTART;VALUE=DATE:' . date('Ymd', strtotime($b['start_at']));
        $lines[] = 'DTEND;VALUE=DATE:' . date('Ymd', strtotime(substr($b['end_at'], 0, 10) . ' +1 day'));
    } else {
        $lines[] = 'DTSTART:' . utc(strtotime($b['start_at']));
        $lines[] = 'DTEND:' . utc(strtotime($b['end_at']));
    }
    $lines[] = 'SUMMARY:' . ics_esc('Indisponible' . ($b['title'] ? ' · ' . $b['title'] : ''));
    $lines[] = 'TRANSP:OPAQUE';
    $lines[] = 'END:VEVENT';
}
$lines[] = 'END:VCALENDAR';

header('Content-Type: text/calendar; charset=utf-8');
header('Content-Disposition: inline; filename="gymrenov.ics"');
header('Cache-Control: no-cache');
foreach ($lines as $l) echo ics_fold($l);
