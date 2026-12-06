<?php
/**
 * Disponibilités de GymRénov, par demi-journée.
 * Une journée est découpée en matin (08:00 → 12:30) et après-midi (12:30 → 19:00).
 * Sont comptés comme « pris » : les interventions prévues ou faites, les rendez-vous du téléphone
 * (envoyés par l'appli : perso, Google Agenda…), le planning Fred et Vitres (lu directement sur son site),
 * les jours bloqués à la main
 * et les demandes de rendez-vous des clients en attente.
 */

const SLOTS = ['am' => ['08:00', '12:30', 'Matin'], 'pm' => ['12:30', '19:00', 'Après-midi']];
const SLOT_CHOICES = ['am' => 'Matin', 'pm' => 'Après-midi', 'day' => 'Journée entière'];
const SLOT_START = ['am' => '08:30', 'pm' => '14:00', 'day' => '08:30'];

function visit_minutes(): int { return max(30, (int) (setting('visit_minutes') ?: 180)); }
function closed_days(): array { return parse_days(setting('closed_days')); }

/**
 * Créneaux pris entre deux dates (incluses).
 * Renvoie [date => ['am' => [libellés], 'pm' => [libellés]]] ; un libellé = ['kind', 'label', 'private'].
 */
function busy_map(string $from, string $to, ?int $ignoreIntervention = null, ?int $ignoreBooking = null): array
{
    fv_refresh();
    $map = [];
    $add = function (string $start, string $end, string $kind, string $label) use (&$map, $from, $to) {
        $s = strtotime($start); $e = strtotime($end);
        if ($e <= $s) $e = $s + 60;
        for ($d = strtotime(max($from, date('Y-m-d', $s))); $d <= strtotime(min($to, date('Y-m-d', $e - 1))); $d = strtotime('+1 day', $d)) {
            $day = date('Y-m-d', $d);
            foreach (SLOTS as $k => [$ws, $we]) {
                if ($s < strtotime("$day $we") && $e > strtotime("$day $ws")) $map[$day][$k][] = [$kind, $label];
            }
        }
    };
    $sql = "SELECT i.id, i.date, i.time, i.title, i.app_data, c.company FROM interventions i JOIN clients c ON c.id = i.client_id
            WHERE i.status <> 'cancelled' AND i.date BETWEEN ? AND ?";
    foreach (all($sql, [$from, $to]) as $i) {
        if ($ignoreIntervention && (int) $i['id'] === $ignoreIntervention) continue;
        $label = $i['company'] . ' · ' . $i['title'];
        if (!$i['time']) { $add($i['date'] . ' 00:00', $i['date'] . ' 23:59', 'gym', $label); continue; }
        $app = $i['app_data'] ? json_decode($i['app_data'], true) : [];
        $min = (int) ($app['durationMinutes'] ?? 0) ?: visit_minutes();
        $st = $i['date'] . ' ' . substr($i['time'], 0, 5);
        $add($st, date('Y-m-d H:i', strtotime($st) + $min * 60), 'gym', substr($i['time'], 0, 5) . ' ' . $label);
    }
    foreach (all('SELECT * FROM busy WHERE start_at <= ? AND end_at >= ?', [$to . ' 23:59:59', $from . ' 00:00:00']) as $b) {
        $label = ($b['source'] === 'phone' ? ($b['calendar'] ?: 'iPhone') . ' · ' : ($b['source'] === FV_SOURCE ? FV_LABEL . ' · ' : '')) . ($b['title'] ?: 'Indisponible');
        if (!$b['all_day']) $label = date('H:i', strtotime($b['start_at'])) . ' ' . $label;
        $add($b['all_day'] ? date('Y-m-d 00:00', strtotime($b['start_at'])) : $b['start_at'], $b['all_day'] ? date('Y-m-d 23:59', strtotime($b['end_at'])) : $b['end_at'], $b['source'], $label);
    }
    foreach (all("SELECT b.*, c.company FROM bookings b JOIN clients c ON c.id = b.client_id WHERE b.status = 'pending' AND b.date BETWEEN ? AND ?", [$from, $to]) as $bk) {
        if ($ignoreBooking && (int) $bk['id'] === $ignoreBooking) continue;
        $slots = $bk['slot'] === 'day' ? ['am', 'pm'] : [$bk['slot']];
        foreach ($slots as $k) $map[$bk['date']][$k][] = ['booking', 'Demande · ' . $bk['company']];
    }
    return $map;
}

/** État de chaque jour : free | am (matin libre seulement) | pm (après-midi libre seulement) | full | closed | past. */
function availability(string $from, string $to, ?int $ignoreIntervention = null): array
{
    $map = busy_map($from, $to, $ignoreIntervention);
    $closed = closed_days();
    $out = [];
    $tomorrow = date('Y-m-d', strtotime('+1 day'));
    for ($d = strtotime($from); $d <= strtotime($to); $d = strtotime('+1 day', $d)) {
        $day = date('Y-m-d', $d);
        if (in_array((int) date('w', $d), $closed, true)) { $out[$day] = 'closed'; continue; }
        $am = empty($map[$day]['am']); $pm = empty($map[$day]['pm']);
        $out[$day] = $am && $pm ? 'free' : ($am ? 'am' : ($pm ? 'pm' : 'full'));
    }
    return $out;
}

function slot_fits(string $state, string $slot): bool
{
    return $state === 'free' || ($state === $slot && $slot !== 'day');
}

const AVAIL_LABELS = ['free' => 'Disponible', 'am' => 'Matin disponible', 'pm' => 'Après-midi disponible', 'full' => 'Complet', 'closed' => 'Fermé', 'past' => 'Passé'];

/** Créneau occupé par une heure de début (pour avertir l'administrateur). */
function slot_of_time(?string $time): string
{
    if (!$time) return 'day';
    return substr($time, 0, 5) < SLOTS['am'][1] ? 'am' : 'pm';
}

/** Ce qui est déjà prévu sur un créneau, en texte (avertissement à la création d'une intervention). */
function conflicts_text(string $date, ?string $time, ?int $ignoreIntervention = null, ?int $ignoreBooking = null, ?string $slot = null): string
{
    $map = busy_map($date, $date, $ignoreIntervention, $ignoreBooking)[$date] ?? [];
    $slot = $slot ?? slot_of_time($time);
    $slots = $slot === 'day' ? ['am', 'pm'] : [$slot];
    $labels = [];
    foreach ($slots as $k) foreach ($map[$k] ?? [] as [, $l]) $labels[$l] = true;
    return implode(' ; ', array_keys($labels));
}

/** Jeton du flux d'agenda (abonnement iPhone / Google Agenda), créé au premier besoin. */
function ics_token(): string
{
    $t = setting('ics_token');
    if ($t === '') { $t = bin2hex(random_bytes(16)); set_setting('ics_token', $t); }
    return $t;
}
