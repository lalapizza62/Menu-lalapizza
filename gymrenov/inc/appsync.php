<?php
/**
 * Synchronisation avec l'appli iPhone GymRénov (Xcode).
 *
 * L'appli et le site parlent le même langage : les fiches sont échangées exactement au format
 * de l'appli (Facility, ClientAsset, PlannedVisit). Les champs que le site ne connaît pas
 * (pièces, composants, tâches d'entretien…) sont gardés tels quels dans la colonne app_data,
 * et les champs que le site connaît (nom, téléphone, date, état…) sont toujours lus dans ses colonnes :
 * une modification faite sur le site repart donc vers l'appli, et inversement.
 */

const APP_FACILITY_KINDS = ['Box de CrossFit', 'Salle de musculation', 'Salle de sport / fitness', 'Studio / coach',
    'Club ou association', 'Entreprise / hôtel / CE', 'Particulier', 'Autre établissement'];
const APP_CATEGORIES = ['Ergos et cardio', 'Barres et poids', 'Sols et dalles', 'Murs et structures', 'Machines de musculation', 'Autres équipements'];
const APP_WORK_KINDS = ['Nettoyage', 'Désinfection', 'Entretien', 'Réparation', 'Contrôle'];
const APP_CONDITIONS = ['OK' => 'ok', 'À surveiller' => 'surv', 'Pas OK' => 'rep', 'Pièce à changer' => 'rep'];

function sync_stamp(): string { return (string) val("SELECT " . SQL_STAMP); }

function is_uuid($v): bool { return is_string($v) && preg_match('/^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$/', $v) === 1; }

/** UUID stable calculé à partir d'un texte (tâches proposées pour une intervention créée sur le site). */
function name_uuid(string $name): string
{
    $h = md5($name);
    return strtoupper(substr($h, 0, 8) . '-' . substr($h, 8, 4) . '-3' . substr($h, 13, 3) . '-8' . substr($h, 17, 3) . '-' . substr($h, 20, 12));
}

function app_json(?string $raw): array { $d = $raw ? json_decode($raw, true) : null; return is_array($d) ? $d : []; }
function str_in($v, int $max = 2000): string { return mb_substr(trim(is_scalar($v) ? (string) $v : ''), 0, $max); }

/** Date ISO de l'appli (UTC) → date et heure locales du site. */
function iso_to_local(string $iso): ?array
{
    $t = strtotime($iso);
    if ($t === false) return null;
    return [date('Y-m-d', $t), date('H:i', $t)];
}
function local_to_iso(string $date, ?string $time): string
{
    $t = strtotime($date . ' ' . ($time ?: '08:00'));
    return gmdate('Y-m-d\TH:i:s\Z', $t ?: time());
}
function sql_to_iso(?string $s): ?string { return $s ? gmdate('Y-m-d\TH:i:s\Z', strtotime($s)) : null; }

// ---------- Site → appli ----------

function facility_out(array $c): array
{
    $a = app_json($c['app_data'] ?? null);
    $kind = in_array($a['kind'] ?? '', APP_FACILITY_KINDS, true) ? $a['kind'] : (($c['kind'] ?? 'pro') === 'part' ? 'Particulier' : 'Box de CrossFit');
    if (($c['kind'] ?? 'pro') === 'part' && $kind !== 'Particulier') $kind = 'Particulier';
    if (($c['kind'] ?? 'pro') !== 'part' && $kind === 'Particulier') $kind = 'Autre établissement';
    $address = trim((string) ($c['address'] ?? ''));
    if ($address === '') $address = trim(($c['street'] ?? '') . "\n" . trim(($c['zip'] ?? '') . ' ' . ($c['city'] ?? '')));
    return array_merge($a, [
        'id' => $c['uuid'], 'name' => (string) $c['company'], 'kind' => $kind,
        'contact' => (string) ($c['contact'] ?? ''), 'phone' => (string) ($c['phone'] ?? ''),
        'email' => (string) ($c['email'] ?? ''), 'address' => $address, 'notes' => (string) ($c['notes'] ?? ''),
    ]);
}

function asset_out(array $e): array
{
    $a = app_json($e['app_data'] ?? null);
    $cat = in_array($a['category'] ?? '', APP_CATEGORIES, true) ? $a['category']
        : (in_array($e['family'] ?? 'other', ['rower', 'ski', 'bike', 'treadmill', 'strength'], true) ? 'Ergos et cardio' : 'Autres équipements');
    $cond = $a['condition'] ?? null;
    $state = $e['state'] ?? 'ok';
    if ((APP_CONDITIONS[$cond] ?? null) !== $state) $cond = ['ok' => 'OK', 'surv' => 'À surveiller', 'rep' => 'Pièce à changer'][$state] ?? null;
    $out = array_merge($a, [
        'id' => $e['uuid'], 'facilityID' => $e['client_uuid'], 'category' => $cat,
        'name' => (string) ($e['label'] ?: trim(($e['brand'] ?? '') . ' ' . ($e['model_name'] ?? '')) ?: 'Machine'),
        'brand' => (string) ($e['brand'] ?? ($a['brand'] ?? '')), 'model' => (string) ($e['model_name'] ?? ($a['model'] ?? '')),
        'serial' => (string) ($e['serial'] ?? ''), 'quantity' => max(1, (int) ($a['quantity'] ?? 1)),
        'notes' => (string) ($e['notes'] ?? ''), 'condition' => $cond,
    ]);
    if (($e['model_family'] ?? '') === 'other' && ($e['brand'] ?? '') === '' && in_array($e['model_name'] ?? '', APP_CATEGORIES, true)) $out['model'] = (string) ($a['model'] ?? '');
    if (!empty($e['firmware_version'])) $out['firmwareVersion'] = (string) $e['firmware_version'];
    if ($out['condition'] === null) unset($out['condition']);
    return $out;
}

/** Tâches proposées pour une intervention planifiée sur le site : une par machine du client. */
function default_items(array $i, bool $done): array
{
    $items = [];
    foreach (all('SELECT e.uuid, e.label, e.app_data, m.family, m.brand, m.name FROM equipment e LEFT JOIN models m ON m.id = e.model_id WHERE e.client_id = ? ORDER BY e.sort, e.id', [$i['client_id']]) as $e) {
        $a = app_json($e['app_data']);
        $cat = in_array($a['category'] ?? '', APP_CATEGORIES, true) ? $a['category'] : (in_array($e['family'] ?? 'other', ['rower', 'ski', 'bike', 'treadmill', 'strength'], true) ? 'Ergos et cardio' : 'Autres équipements');
        $items[] = ['id' => name_uuid($i['uuid'] . '/' . $e['uuid']), 'category' => $cat, 'kind' => 'Entretien',
            'assetID' => $e['uuid'], 'label' => (string) ($e['label'] ?: trim($e['brand'] . ' ' . $e['name'])), 'done' => $done];
    }
    return $items;
}

function visit_out(array $i): array
{
    $a = app_json($i['app_data'] ?? null);
    $done = ($i['status'] ?? '') === 'done';
    $date = null;
    if (!empty($a['date']) && ($l = iso_to_local((string) $a['date'])) && $l[0] === $i['date'] && $l[1] === substr((string) ($i['time'] ?: '08:00'), 0, 5)) $date = $a['date'];
    $items = isset($a['items']) && is_array($a['items']) ? $a['items'] : default_items($i, $done);
    if ($done && !isset($a['items'])) foreach ($items as &$it) $it['done'] = true;
    unset($it);
    $details = (string) ($i['details'] ?? '');
    if (isset($a['notes']) && ($a['__details'] ?? null) === $details) $notes = (string) $a['notes'];
    elseif (!isset($a['notes']) && !empty($i['title'])) $notes = trim($i['title'] . "\n" . $details);
    else $notes = $details;
    unset($a['__details']);
    $out = array_merge($a, [
        'id' => $i['uuid'], 'facilityID' => $i['client_uuid'], 'date' => $date ?? local_to_iso($i['date'], $i['time']),
        'durationMinutes' => max(15, (int) ($a['durationMinutes'] ?? 120)), 'items' => $items, 'notes' => $notes,
        'nextIntervalWeeks' => (int) ($a['nextIntervalWeeks'] ?? 0), 'reminderDays' => (int) ($a['reminderDays'] ?? 1),
    ]);
    if ($done) $out['completedAt'] = $a['completedAt'] ?? sql_to_iso($i['done_at'] ?: $i['date'] . ' 12:00:00');
    else unset($out['completedAt']);
    if (!isset($out['clientNotifiedAt'])) unset($out['clientNotifiedAt']);
    return $out;
}

/** Tout ce qui a changé sur le site depuis $since (ou tout, au premier passage). */
function sync_pull(string $since): array
{
    $w = $since === '' ? '1' : 'x.updated_at >= ?';
    $p = $since === '' ? [] : [$since];
    $facilities = array_map('facility_out', all("SELECT x.* FROM clients x WHERE $w ORDER BY x.id", $p));
    $assets = array_map('asset_out', all("SELECT x.*, c.uuid AS client_uuid, m.brand, m.name AS model_name, m.family, m.family AS model_family
        FROM equipment x JOIN clients c ON c.id = x.client_id LEFT JOIN models m ON m.id = x.model_id WHERE $w ORDER BY x.id", $p));
    $visits = []; $deleted = [];
    foreach (all("SELECT x.*, c.uuid AS client_uuid FROM interventions x JOIN clients c ON c.id = x.client_id WHERE $w ORDER BY x.date", $p) as $i) {
        if ($i['status'] === 'cancelled') { $deleted[] = ['kind' => 'visit', 'id' => $i['uuid']]; continue; }
        $visits[] = visit_out($i);
    }
    if ($since !== '') foreach (all('SELECT kind, uuid FROM sync_deleted WHERE at >= ? ORDER BY id', [$since]) as $d) $deleted[] = ['kind' => $d['kind'], 'id' => $d['uuid']];
    return ['facilities' => $facilities, 'assets' => $assets, 'visits' => $visits, 'deleted' => $deleted];
}

// ---------- Appli → site ----------

/** Une modification de l'appli plus ancienne que la dernière modification faite sur le site est ignorée (le plus récent gagne). */
function app_is_newer(array $rec, ?string $serverUpdated): bool
{
    if (!$serverUpdated || empty($rec['__modifiedAt'])) return true;
    $app = strtotime((string) $rec['__modifiedAt']);
    return $app === false || $app >= strtotime($serverUpdated);
}

function clean_app($rec): array
{
    $rec = (array) $rec;
    unset($rec['__modifiedAt']);
    return $rec;
}

function apply_facility(array $f): ?int
{
    if (!is_uuid($f['id'] ?? null)) return null;
    $uuid = strtoupper($f['id']);
    $name = str_in($f['name'] ?? '', 160) ?: 'Client sans nom';
    $c = one('SELECT * FROM clients WHERE uuid = ?', [$uuid]);
    if (!$c) {
        // Premier passage : on rapproche des fiches déjà présentes sur le site (même nom).
        $c = one('SELECT * FROM clients WHERE company = ? COLLATE NOCASE AND (app_data IS NULL OR app_data = \'\') ORDER BY id LIMIT 1', [$name]);
        if ($c) q('UPDATE clients SET uuid = ? WHERE id = ?', [$uuid, $c['id']]);
    }
    if ($c && !app_is_newer($f, $c['updated_at'])) return (int) $c['id'];
    $kind = ($f['kind'] ?? '') === 'Particulier' ? 'part' : 'pro';
    $address = str_in($f['address'] ?? '', 500);
    [$street, $zip, $city] = ['', '', ''];
    if (preg_match('/^(.*?)[,\n]\s*(\d{5})\s+(.+)$/su', $address, $m)) [$street, $zip, $city] = [trim($m[1]), $m[2], trim($m[3])];
    $email = mb_strtolower(str_in($f['email'] ?? '', 190));
    $cid = $c ? (int) $c['id'] : 0;
    if ($email !== '' && (!filter_var($email, FILTER_VALIDATE_EMAIL) || one('SELECT id FROM clients WHERE email = ? AND id <> ?', [$email, $cid]))) $email = $c['email'] ?? '';
    $data = json_encode(clean_app($f), JSON_UNESCAPED_UNICODE);
    if (!$c) {
        q('INSERT INTO clients(uuid, company, contact, email, phone, address, notes, kind, street, zip, city, must_change_pw, active, created_at, app_data)
           VALUES(?,?,?,?,?,?,?,?,?,?,?,1,1,?,?)', [$uuid, $name, str_in($f['contact'] ?? '', 160), $email ?: null, str_in($f['phone'] ?? '', 40),
            $address, str_in($f['notes'] ?? '', 4000), $kind, $street, $zip, $city, now(), $data]);
        return (int) db()->lastInsertId();
    }
    q('UPDATE clients SET company = ?, contact = ?, email = ?, phone = ?, address = ?, notes = ?, kind = ?,
       street = CASE WHEN ? <> \'\' THEN ? ELSE street END, zip = CASE WHEN ? <> \'\' THEN ? ELSE zip END, city = CASE WHEN ? <> \'\' THEN ? ELSE city END,
       app_data = ? WHERE id = ?', [$name, str_in($f['contact'] ?? '', 160), $email ?: null, str_in($f['phone'] ?? '', 40), $address,
        str_in($f['notes'] ?? '', 4000), $kind, $street, $street, $zip, $zip, $city, $city, $data, $cid]);
    return $cid;
}

function guess_family(string $text): string
{
    $t = mb_strtolower($text);
    foreach (['ski' => 'ski', 'row' => 'rower', 'rame' => 'rower', 'bike' => 'bike', 'vélo' => 'bike', 'velo' => 'bike', 'run' => 'treadmill', 'tapis' => 'treadmill', 'strength' => 'strength'] as $k => $f) {
        if (str_contains($t, $k)) return $f;
    }
    return 'other';
}

/** Modèle du catalogue correspondant à la marque / au modèle saisis dans l'appli (créé s'il manque). */
function model_for(array $a): ?int
{
    $brand = str_in($a['brand'] ?? '', 80); $model = str_in($a['model'] ?? '', 120);
    $cat = $a['category'] ?? 'Autres équipements';
    if ($model !== '') {
        $m = one('SELECT id FROM models WHERE name = ? COLLATE NOCASE AND (brand = ? COLLATE NOCASE OR ? = \'\') ORDER BY id LIMIT 1', [$model, $brand, $brand]);
        if ($m) return (int) $m['id'];
        $fam = $cat === 'Ergos et cardio' ? guess_family("$brand $model " . ($a['name'] ?? '')) : 'other';
        q('INSERT INTO models(family, brand, name, sort) VALUES(?,?,?,?)', [$fam, $brand, $model, 500]);
        return (int) db()->lastInsertId();
    }
    $name = in_array($cat, APP_CATEGORIES, true) && $cat !== 'Ergos et cardio' ? $cat : 'Autres équipements';
    $m = one('SELECT id FROM models WHERE family = \'other\' AND (brand IS NULL OR brand = \'\') AND name = ?', [$name]);
    if ($m) return (int) $m['id'];
    q('INSERT INTO models(family, brand, name, sort) VALUES(\'other\', \'\', ?, 900)', [$name]);
    return (int) db()->lastInsertId();
}

function apply_asset(array $a): void
{
    if (!is_uuid($a['id'] ?? null) || !is_uuid($a['facilityID'] ?? null)) return;
    $c = one('SELECT id FROM clients WHERE uuid = ?', [strtoupper($a['facilityID'])]);
    if (!$c) return; // machine sans client sur le site (ex. matériel perso de l'appli)
    $uuid = strtoupper($a['id']);
    $e = one('SELECT * FROM equipment WHERE uuid = ?', [$uuid]);
    $label = str_in($a['name'] ?? '', 120) ?: 'Machine';
    $serial = str_in($a['serial'] ?? '', 80);
    if (!$e) {
        $e = $serial !== '' ? one('SELECT * FROM equipment WHERE client_id = ? AND serial = ? AND (app_data IS NULL OR app_data = \'\')', [$c['id'], $serial]) : null;
        $e = $e ?: one('SELECT * FROM equipment WHERE client_id = ? AND label = ? COLLATE NOCASE AND (app_data IS NULL OR app_data = \'\')', [$c['id'], $label]);
        if ($e) q('UPDATE equipment SET uuid = ? WHERE id = ?', [$uuid, $e['id']]);
    }
    if ($e && !app_is_newer($a, $e['updated_at'])) return;
    $state = APP_CONDITIONS[$a['condition'] ?? ''] ?? ($e['state'] ?? 'ok');
    $fw = str_in($a['firmwareVersion'] ?? '', 40);
    $data = json_encode(clean_app($a), JSON_UNESCAPED_UNICODE);
    $mid = model_for($a);
    if (!$e) {
        $sort = (int) val('SELECT COALESCE(MAX(sort), 0) FROM equipment WHERE client_id = ?', [$c['id']]) + 1;
        q('INSERT INTO equipment(uuid, client_id, model_id, label, serial, firmware_version, state, notes, sort, created_at, app_data) VALUES(?,?,?,?,?,?,?,?,?,?,?)',
          [$uuid, $c['id'], $mid, $label, $serial, $fw, $state, str_in($a['notes'] ?? '', 2000), $sort, now(), $data]);
        return;
    }
    q('UPDATE equipment SET client_id = ?, model_id = ?, label = ?, serial = ?, firmware_version = CASE WHEN ? <> \'\' THEN ? ELSE firmware_version END, state = ?, notes = ?, app_data = ? WHERE id = ?',
      [$c['id'], $mid, $label, $serial, $fw, $fw, $state, str_in($a['notes'] ?? '', 2000), $data, $e['id']]);
}

function visit_title(array $v): string
{
    $kinds = [];
    foreach ((array) ($v['items'] ?? []) as $it) if (in_array($it['kind'] ?? '', APP_WORK_KINDS, true)) $kinds[$it['kind']] = true;
    $n = count((array) ($v['items'] ?? []));
    return $kinds ? implode(', ', array_keys($kinds)) . ' · ' . $n . ' tâche' . ($n > 1 ? 's' : '') : 'Intervention GymRénov';
}

function apply_visit(array $v): void
{
    if (!is_uuid($v['id'] ?? null) || !is_uuid($v['facilityID'] ?? null)) return;
    $c = one('SELECT id FROM clients WHERE uuid = ?', [strtoupper($v['facilityID'])]);
    $when = iso_to_local((string) ($v['date'] ?? ''));
    if (!$c || !$when) return;
    $uuid = strtoupper($v['id']);
    $i = one('SELECT * FROM interventions WHERE uuid = ?', [$uuid]);
    if (!$i) {
        $i = one('SELECT * FROM interventions WHERE client_id = ? AND date = ? AND status = \'planned\' AND (app_data IS NULL OR app_data = \'\') ORDER BY id LIMIT 1', [$c['id'], $when[0]]);
        if ($i) q('UPDATE interventions SET uuid = ? WHERE id = ?', [$uuid, $i['id']]);
    }
    if ($i && !app_is_newer($v, $i['updated_at'])) return;
    $notes = str_in($v['notes'] ?? '', 4000);
    // Le titre du site est montré en tête des notes dans l'appli : on ne le recopie pas dans le détail.
    if ($i && !empty($i['title']) && ($notes === $i['title'] || str_starts_with($notes, $i['title'] . "\n"))) $notes = trim(mb_substr($notes, mb_strlen($i['title'])));
    $done = !empty($v['completedAt']);
    $rec = clean_app($v);
    $rec['__details'] = $notes;
    $data = json_encode($rec, JSON_UNESCAPED_UNICODE);
    $doneAt = $done && ($t = strtotime((string) $v['completedAt'])) ? date('Y-m-d H:i:s', $t) : null;
    if (!$i) {
        q('INSERT INTO interventions(uuid, client_id, date, time, title, details, status, done_at, created_at, app_data) VALUES(?,?,?,?,?,?,?,?,?,?)',
          [$uuid, $c['id'], $when[0], $when[1], visit_title($v), $notes, $done ? 'done' : 'planned', $doneAt, now(), $data]);
        return;
    }
    $status = $done ? 'done' : ($i['status'] === 'done' ? 'planned' : $i['status']);
    q('UPDATE interventions SET client_id = ?, date = ?, time = ?, details = ?, status = ?, done_at = ?, app_data = ? WHERE id = ?',
      [$c['id'], $when[0], $when[1], $notes, $status, $done ? ($i['done_at'] ?: $doneAt) : null, $data, $i['id']]);
}

function apply_deleted(array $d): void
{
    $id = strtoupper((string) ($d['id'] ?? ''));
    if (!is_uuid($id)) return;
    switch ($d['kind'] ?? '') {
        case 'facility':
            $c = one('SELECT id FROM clients WHERE uuid = ?', [$id]);
            if (!$c) return;
            foreach (all('SELECT file FROM documents WHERE client_id = ?', [$c['id']]) as $doc) delete_document_file($doc['file']);
            q('DELETE FROM clients WHERE id = ?', [$c['id']]);
            return;
        case 'asset':
            q('DELETE FROM equipment WHERE uuid = ?', [$id]);
            return;
        case 'visit':
            $i = one('SELECT id FROM interventions WHERE uuid = ?', [$id]);
            if (!$i) return;
            foreach (all('SELECT file FROM intervention_photos WHERE intervention_id = ?', [$i['id']]) as $p) delete_upload($p['file']);
            q('DELETE FROM interventions WHERE id = ?', [$i['id']]);
            return;
    }
}

// ---------- Jeton de l'appli ----------

function app_token_ok(string $token): bool
{
    $hash = setting('app_token_hash');
    return $hash !== '' && $token !== '' && hash_equals($hash, hash('sha256', strtoupper(preg_replace('/[^A-Za-z0-9]/', '', $token))));
}
function new_app_token(): string
{
    $alpha = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    $raw = '';
    for ($i = 0; $i < 20; $i++) $raw .= $alpha[random_int(0, strlen($alpha) - 1)];
    set_setting('app_token_hash', hash('sha256', $raw));
    set_setting('app_token_created', now());
    return implode('-', str_split($raw, 5));
}
