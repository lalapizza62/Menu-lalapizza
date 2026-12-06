<?php
/**
 * Liaison avec le planning Fred et Vitres (app.fredetvitres.fr/rendez-vous).
 *
 * Fred et Vitres → GymRénov : le site lit l'agenda Fred et Vitres (lien iCalendar .ics ou JSON)
 *   et range chaque rendez-vous dans la table busy (source « fv ») : ces créneaux sont alors pris
 *   pour GymRénov (planning admin, alerte de conflit, calendrier des clients « complet »).
 *   Lecture au plus toutes les 10 minutes, au moment où une page qui affiche des disponibilités s'ouvre.
 *
 * GymRénov → Fred et Vitres : api/occupe.php?k=JETON publie les créneaux pris par GymRénov
 *   (interventions, jours bloqués, demandes de clients en attente). Le planning Fred et Vitres
 *   le lit pour bloquer ces dates (voir fred-et-vitres-connecteur/).
 */

const FV_REFRESH_SECONDS = 600;
const FV_SOURCE = 'fv';
const FV_LABEL = 'Fred et Vitres';

/** Lu directement en base : setting() garde en cache les valeurs du début de la requête. */
function fv_setting(string $k): string { return (string) (val('SELECT v FROM settings WHERE k = ?', [$k]) ?? ''); }
function fv_feed_url(): string { return fv_setting('fv_feed_url'); }

/** Jeton du lien lu par Fred et Vitres, créé au premier besoin. */
function fv_export_token(): string
{
    $t = fv_setting('fv_export_token');
    if ($t === '') { $t = bin2hex(random_bytes(16)); set_setting('fv_export_token', $t); }
    return $t;
}

/** Relit l'agenda Fred et Vitres si la dernière lecture date de plus de 10 minutes (ou tout de suite si $force). */
function fv_refresh(bool $force = false): ?string
{
    static $done = false;
    $url = fv_feed_url();
    if ($url === '' || ($done && !$force) || db()->inTransaction()) return null;
    $done = true;
    $last = (int) fv_setting('fv_last_try');
    if (!$force && time() - $last < FV_REFRESH_SECONDS) return null;
    set_setting('fv_last_try', (string) time());
    try {
        $body = fv_http_get($url);
        $events = fv_parse($body);
        if ($events === null) throw new RuntimeException('le lien ne renvoie ni un agenda .ics ni une liste JSON de rendez-vous');
        db()->beginTransaction();
        q('DELETE FROM busy WHERE source = ?', [FV_SOURCE]);
        $n = 0;
        foreach ($events as $ev) {
            q('INSERT INTO busy(source, uid, title, calendar, start_at, end_at, all_day, created_at) VALUES(?,?,?,?,?,?,?,?)',
              [FV_SOURCE, mb_substr($ev['uid'], 0, 200), mb_substr($ev['title'], 0, 200), FV_LABEL, $ev['start'], $ev['end'], $ev['all_day'] ? 1 : 0, now()]);
            $n++;
        }
        db()->commit();
        set_setting('fv_last_ok', now());
        set_setting('fv_count', (string) $n);
        set_setting('fv_error', '');
        return null;
    } catch (Throwable $e) {
        if (db()->inTransaction()) db()->rollBack();
        $msg = mb_substr($e->getMessage(), 0, 300);
        set_setting('fv_error', $msg);
        return $msg; // les créneaux de la dernière lecture réussie restent en place
    }
}

function fv_http_get(string $url): string
{
    $url = preg_replace('#^webcal://#i', 'https://', trim($url));
    if (!preg_match('#^https?://#i', $url)) throw new RuntimeException('le lien doit commencer par https://');
    $ua = 'GymRenov/' . APP_VERSION . ' (planning)';
    if (function_exists('curl_init')) {
        $c = curl_init($url);
        curl_setopt_array($c, [CURLOPT_RETURNTRANSFER => true, CURLOPT_FOLLOWLOCATION => true, CURLOPT_MAXREDIRS => 4,
            CURLOPT_CONNECTTIMEOUT => 4, CURLOPT_TIMEOUT => 8, CURLOPT_USERAGENT => $ua,
            CURLOPT_HTTPHEADER => ['Accept: text/calendar, application/json;q=0.9, */*;q=0.5']]);
        $body = curl_exec($c);
        $code = (int) curl_getinfo($c, CURLINFO_HTTP_CODE);
        $err = curl_error($c);
        curl_close($c);
        if ($body === false) throw new RuntimeException('site Fred et Vitres injoignable (' . $err . ')');
    } else {
        $ctx = stream_context_create(['http' => ['timeout' => 8, 'user_agent' => $ua, 'ignore_errors' => true]]);
        $body = @file_get_contents($url, false, $ctx);
        if ($body === false) throw new RuntimeException('site Fred et Vitres injoignable');
        $code = preg_match('#HTTP/\S+\s+(\d{3})#', implode("\n", $http_response_header ?? []), $m) ? (int) $m[1] : 200;
    }
    if ($code >= 400) throw new RuntimeException("le site Fred et Vitres a répondu « erreur $code » (lien ou clé incorrects ?)");
    if (strlen($body) > 8 * 1024 * 1024) throw new RuntimeException('réponse trop volumineuse');
    return $body;
}

/**
 * Transforme la réponse en liste de rendez-vous [uid, title, start, end, all_day] (heure de Paris, « Y-m-d H:i:s »).
 * Renvoie null si le format n'est pas reconnu.
 */
function fv_parse(string $body): ?array
{
    $body = preg_replace('/^\xEF\xBB\xBF/', '', $body);
    $t = ltrim($body);
    if (stripos($t, 'BEGIN:VCALENDAR') === 0) return fv_parse_ics($body);
    if ($t !== '' && ($t[0] === '{' || $t[0] === '[')) {
        $j = json_decode($t, true);
        return is_array($j) ? fv_parse_json($j) : null;
    }
    return null;
}

function fv_window(): array { return [strtotime('-2 days'), strtotime('+400 days')]; }

/** Rendez-vous déjà venus de GymRénov (renvoyés par Fred et Vitres) : ignorés pour ne pas tourner en boucle. */
function fv_is_echo(string $uid, string $title): bool
{
    return stripos($uid, 'gymrenov') !== false || preg_match('/^\s*gym\s*r[ée]nov/iu', $title) === 1;
}

function fv_event(string $uid, string $title, int $s, int $e, bool $allDay): ?array
{
    [$wFrom, $wTo] = fv_window();
    if ($e <= $s) $e = $allDay ? $s + 86400 : $s + 3600;
    if ($e < $wFrom || $s > $wTo || fv_is_echo($uid, $title)) return null;
    if ($allDay) return ['uid' => $uid, 'title' => $title, 'start' => date('Y-m-d 00:00:00', $s), 'end' => date('Y-m-d 23:59:59', $e - 1), 'all_day' => true];
    return ['uid' => $uid, 'title' => $title, 'start' => date('Y-m-d H:i:s', $s), 'end' => date('Y-m-d H:i:s', $e), 'all_day' => false];
}

// ---------- iCalendar (.ics) ----------
function fv_ics_time(string $params, string $value, bool &$allDay): ?int
{
    $value = trim($value);
    if (stripos($params, 'VALUE=DATE') !== false && stripos($params, 'VALUE=DATE-TIME') === false || preg_match('/^\d{8}$/', $value)) {
        $allDay = true;
        $d = DateTime::createFromFormat('!Ymd', substr($value, 0, 8), new DateTimeZone('Europe/Paris'));
        return $d ? $d->getTimestamp() : null;
    }
    $allDay = false;
    if (!preg_match('/^(\d{8}T\d{4})(\d{2})?(Z)?$/', $value, $m)) return null;
    $tz = 'Europe/Paris';
    if (!empty($m[3])) $tz = 'UTC';
    elseif (preg_match('/TZID="?([^;:"]+)"?/i', $params, $z)) { try { new DateTimeZone($z[1]); $tz = $z[1]; } catch (Throwable $e) {} }
    $d = DateTime::createFromFormat('Ymd\THi s', $m[1] . ' ' . ($m[2] ?? '00'), new DateTimeZone($tz));
    return $d ? $d->getTimestamp() : null;
}

function fv_ics_duration(string $v): int
{
    if (!preg_match('/^([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$/', trim($v), $m)) return 0;
    return ((int) ($m[2] ?? 0)) * 604800 + ((int) ($m[3] ?? 0)) * 86400 + ((int) ($m[4] ?? 0)) * 3600 + ((int) ($m[5] ?? 0)) * 60 + (int) ($m[6] ?? 0);
}

function fv_ics_text(string $v): string
{
    return trim(str_replace(['\\n', '\\N', '\\,', '\\;', '\\\\'], ["\n", "\n", ',', ';', '\\'], $v));
}

function fv_parse_ics(string $body): array
{
    $body = preg_replace("/\r?\n[ \t]/", '', str_replace("\r\n", "\n", $body)); // lignes repliées
    $out = [];
    $ev = null;
    foreach (explode("\n", $body) as $line) {
        if ($line === 'BEGIN:VEVENT') { $ev = []; continue; }
        if ($line === 'END:VEVENT') {
            if ($ev !== null) { $r = fv_ics_event($ev); if ($r) $out[] = $r; }
            $ev = null; continue;
        }
        if ($ev === null || !preg_match('/^([A-Z-]+)((?:;[^:]*)?):(.*)$/s', $line, $m)) continue;
        if (!isset($ev[$m[1]])) $ev[$m[1]] = [$m[2], $m[3]];
    }
    return $out;
}

function fv_ics_event(array $ev): ?array
{
    if (!isset($ev['DTSTART'])) return null;
    $status = strtoupper(trim($ev['STATUS'][1] ?? ''));
    if ($status === 'CANCELLED' || strtoupper(trim($ev['TRANSP'][1] ?? '')) === 'TRANSPARENT') return null;
    $allDay = false;
    $s = fv_ics_time($ev['DTSTART'][0], $ev['DTSTART'][1], $allDay);
    if ($s === null) return null;
    $ad2 = false;
    if (isset($ev['DTEND'])) $e = fv_ics_time($ev['DTEND'][0], $ev['DTEND'][1], $ad2);
    elseif (isset($ev['DURATION'])) $e = $s + fv_ics_duration($ev['DURATION'][1]);
    else $e = $allDay ? $s + 86400 : $s + 3600;
    $title = fv_ics_text($ev['SUMMARY'][1] ?? '') ?: 'Rendez-vous';
    if ($status === 'TENTATIVE') $title = 'À confirmer · ' . $title;
    return fv_event(trim($ev['UID'][1] ?? ''), $title, $s, (int) $e, $allDay);
}

// ---------- JSON (liste de rendez-vous) ----------
function fv_pick(array $a, array $keys)
{
    foreach ($keys as $k) if (isset($a[$k]) && $a[$k] !== '' && is_scalar($a[$k])) return $a[$k];
    return null;
}

function fv_parse_json(array $j): ?array
{
    $list = null;
    if (array_is_list($j)) $list = $j;
    else foreach (['busy', 'events', 'appointments', 'rendez_vous', 'rdv', 'items', 'data'] as $k) if (isset($j[$k]) && is_array($j[$k])) { $list = $j[$k]; break; }
    if ($list === null) return null;
    $out = [];
    foreach ($list as $i => $a) {
        if (!is_array($a)) continue;
        $status = strtolower((string) fv_pick($a, ['status', 'statut', 'state']));
        if (preg_match('/cancel|annul|refus|reject|declin|deleted|supprim/', $status)) continue;
        $allDay = !empty($a['allDay']) || !empty($a['all_day']);
        $start = fv_pick($a, ['start', 'startsAt', 'starts_at', 'start_at', 'requested_start', 'scheduled_start', 'begin', 'dtstart']);
        $end = fv_pick($a, ['end', 'endsAt', 'ends_at', 'end_at', 'requested_end', 'scheduled_end', 'finish', 'dtend']);
        if ($start === null && ($d = fv_pick($a, ['date', 'day'])) !== null) {
            $time = fv_pick($a, ['time', 'heure', 'start_time']);
            $start = $time !== null ? "$d $time" : $d;
            if ($time === null) $allDay = true;
        }
        if ($start === null) continue;
        $s = is_numeric($start) ? (int) $start : strtotime((string) $start);
        if (!$s) continue;
        if ($end !== null) $e = is_numeric($end) ? (int) $end : (int) strtotime((string) $end);
        elseif (($min = fv_pick($a, ['durationMinutes', 'duration_minutes', 'duration'])) !== null) $e = $s + 60 * (int) $min;
        else $e = $allDay ? $s + 86400 : $s + 3600;
        if ($allDay && $end !== null && preg_match('/^\d{4}-\d{2}-\d{2}$/', (string) $end)) $e = strtotime((string) $end . ' +1 day'); // fin incluse
        $title = (string) (fv_pick($a, ['title', 'summary', 'service', 'label', 'name', 'client']) ?? 'Rendez-vous');
        $uid = (string) (fv_pick($a, ['uid', 'id', 'uuid']) ?? "json$i");
        if ($r = fv_event($uid, $title, $s, $e, $allDay)) $out[] = $r;
    }
    return $out;
}

// ---------- GymRénov → Fred et Vitres ----------
/**
 * Créneaux pris par GymRénov entre deux dates : interventions, jours bloqués à la main et demandes de
 * clients en attente. Les rendez-vous venus de Fred et Vitres ou de l'iPhone ne sont pas renvoyés
 * (Fred et Vitres les connaît déjà ; évite les boucles).
 */
function gym_busy_export(string $from, string $to): array
{
    $out = [];
    $rows = all("SELECT i.id, i.uuid, i.date, i.time, i.title, i.status, i.app_data, i.updated_at, c.company, c.address
                 FROM interventions i JOIN clients c ON c.id = i.client_id
                 WHERE i.status <> 'cancelled' AND i.date BETWEEN ? AND ? ORDER BY i.date, i.time", [$from, $to]);
    foreach ($rows as $i) {
        $ev = ['uid' => 'gymrenov-iv' . $i['id'], 'type' => 'intervention', 'status' => $i['status'] === 'done' ? 'done' : 'confirmed',
               'title' => 'GymRénov · ' . $i['company'] . ' – ' . $i['title'], 'location' => str_replace("\n", ', ', (string) $i['address'])];
        if ($i['time']) {
            $app = $i['app_data'] ? json_decode($i['app_data'], true) : [];
            $min = (int) ($app['durationMinutes'] ?? 0) ?: visit_minutes();
            $s = strtotime($i['date'] . ' ' . substr($i['time'], 0, 5));
            $ev += ['allDay' => false, 'date' => $i['date'], 'start' => date('c', $s), 'end' => date('c', $s + $min * 60)];
        } else {
            $ev += ['allDay' => true, 'date' => $i['date'], 'start' => date('c', strtotime($i['date'] . ' 00:00')), 'end' => date('c', strtotime($i['date'] . ' 23:59:59'))];
        }
        $out[] = $ev;
    }
    foreach (all("SELECT * FROM busy WHERE source = 'manual' AND start_at <= ? AND end_at >= ?", [$to . ' 23:59:59', $from . ' 00:00:00']) as $b) {
        $out[] = ['uid' => 'gymrenov-busy' . $b['id'], 'type' => 'bloque', 'status' => 'confirmed', 'title' => 'GymRénov · Indisponible' . ($b['title'] ? ' (' . $b['title'] . ')' : ''),
                  'allDay' => (bool) $b['all_day'], 'date' => substr($b['start_at'], 0, 10), 'start' => date('c', strtotime($b['start_at'])), 'end' => date('c', strtotime($b['end_at']))];
    }
    foreach (all("SELECT b.*, c.company FROM bookings b JOIN clients c ON c.id = b.client_id WHERE b.status = 'pending' AND b.date BETWEEN ? AND ?", [$from, $to]) as $bk) {
        [$hs, $he] = $bk['slot'] === 'day' ? [SLOTS['am'][0], SLOTS['pm'][1]] : [SLOTS[$bk['slot']][0] ?? '08:00', SLOTS[$bk['slot']][1] ?? '19:00'];
        $out[] = ['uid' => 'gymrenov-bk' . $bk['id'], 'type' => 'demande', 'status' => 'pending', 'title' => 'GymRénov · Demande en attente – ' . $bk['company'],
                  'allDay' => $bk['slot'] === 'day', 'date' => $bk['date'], 'slot' => $bk['slot'],
                  'start' => date('c', strtotime($bk['date'] . ' ' . $hs)), 'end' => date('c', strtotime($bk['date'] . ' ' . $he))];
    }
    usort($out, fn($a, $b) => strcmp($a['start'], $b['start']));
    return $out;
}
