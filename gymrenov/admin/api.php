<?php
/**
 * API JSON de l'appli Devis / Intervention / Envoi (admin/app.php).
 * Tout est enregistré dans la même base que le site : clients, matériel,
 * interventions, comptes rendus et documents visibles dans l'espace client.
 */
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/qonto.php';

header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');

function out(array $d, int $code = 200): void
{
    http_response_code($code);
    echo json_encode($d, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}
function fail(string $msg, int $code = 400): void { out(['ok' => false, 'error' => $msg], $code); }

if (!current_admin()) fail('Session expirée : reconnectez-vous.', 401);
if ($_SERVER['REQUEST_METHOD'] !== 'POST') fail('Méthode non autorisée.', 405);
if (!hash_equals(csrf_token(), (string) ($_SERVER['HTTP_X_CSRF'] ?? ''))) fail('Jeton de sécurité invalide : rechargez la page.', 403);
$in = json_decode((string) file_get_contents('php://input'), true);
if (!is_array($in)) fail((int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 0 ? 'Envoi trop lourd pour l’hébergement.' : 'Requête vide.');
@set_time_limit(120);

function str_in($v, int $max = 250): string { return mb_substr(trim((string) ($v ?? '')), 0, $max); }

function client_or_fail($cid): array
{
    $c = one('SELECT * FROM clients WHERE id = ?', [(int) $cid]);
    if (!$c) fail('Client introuvable (il a peut-être été supprimé).', 404);
    return $c;
}

/** Fiche client au format de l'appli. */
function client_to_app(array $c): array
{
    $pro = ($c['kind'] ?? 'pro') !== 'part';
    $street = (string) ($c['street'] ?? '');
    if ($street === '' && !$c['zip'] && !$c['city'] && $c['address']) $street = trim(str_replace(["\r", "\n"], ' ', $c['address']));
    return [
        'type' => $pro ? 'pro' : 'part',
        'nom' => $pro ? (string) $c['company'] : '',
        'siren' => (string) ($c['siren'] ?? ''), 'contact' => (string) ($c['contact'] ?? ''),
        'prenom' => (string) ($c['first_name'] ?? ''), 'nomf' => (string) ($c['last_name'] ?? ''),
        'rue' => $street, 'cp' => (string) ($c['zip'] ?? ''), 'ville' => (string) ($c['city'] ?? ''),
        'email' => (string) ($c['email'] ?? ''), 'tel' => (string) ($c['phone'] ?? ''),
        'qontoId' => (string) ($c['qonto_id'] ?? ''), 'qontoName' => (string) ($c['qonto_name'] ?? ''),
    ];
}

function app_name(array $ac): string
{
    return ($ac['type'] ?? 'pro') === 'part' ? trim(str_in($ac['prenom'] ?? '', 60) . ' ' . str_in($ac['nomf'] ?? '', 60)) : str_in($ac['nom'] ?? '', 160);
}

/** Enregistre les champs de la fiche de l'appli dans la table clients. Retourne un message éventuel. */
function client_from_app(int $id, array $ac): string
{
    $note = '';
    $pro = ($ac['type'] ?? 'pro') !== 'part';
    $name = app_name($ac);
    $rue = str_in($ac['rue'] ?? '', 250); $cp = str_in($ac['cp'] ?? '', 20); $ville = str_in($ac['ville'] ?? '', 80);
    $addr = trim($rue . "\n" . trim($cp . ' ' . $ville));
    $set = [
        'kind' => $pro ? 'pro' : 'part', 'siren' => str_in($ac['siren'] ?? '', 20), 'contact' => str_in($ac['contact'] ?? '', 120),
        'first_name' => str_in($ac['prenom'] ?? '', 60), 'last_name' => str_in($ac['nomf'] ?? '', 60),
        'street' => $rue, 'zip' => $cp, 'city' => $ville, 'phone' => str_in($ac['tel'] ?? '', 40),
        'qonto_id' => str_in($ac['qontoId'] ?? '', 80), 'qonto_name' => str_in($ac['qontoName'] ?? '', 250),
    ];
    if ($name !== '') $set['company'] = $name;
    if ($addr !== '') $set['address'] = $addr;
    if (!$pro && $set['contact'] === '') unset($set['contact']);
    $email = mb_strtolower(str_in($ac['email'] ?? '', 190));
    if ($email !== '' && filter_var($email, FILTER_VALIDATE_EMAIL)) {
        if (one('SELECT id FROM clients WHERE email = ? AND id <> ?', [$email, $id])) $note = 'Cette adresse e-mail est déjà celle d’un autre client : elle n’a pas été enregistrée sur cette fiche.';
        else $set['email'] = $email;
    }
    $cols = implode(', ', array_map(fn($k) => "$k = ?", array_keys($set)));
    q("UPDATE clients SET $cols WHERE id = ?", [...array_values($set), $id]);
    return $note;
}

function hist_rows(int $cid): array
{
    $out = [];
    foreach (all('SELECT * FROM client_history WHERE client_id = ? ORDER BY id', [$cid]) as $h) {
        $e = json_decode((string) $h['data'], true) ?: [];
        $e['id'] = (int) $h['id']; $e['type'] = $h['type']; $e['title'] = $h['title'];
        $e['t'] = str_replace(' ', 'T', $h['created_at']);
        $out[] = $e;
    }
    return $out;
}

function app_model_for(array $eq): string
{
    if (!empty($eq['app_id'])) return $eq['app_id'];
    return APP_FAMILY_DEFAULT[$eq['family'] ?? 'other'] ?? 'str';
}

switch ((string) ($in['a'] ?? '')) {

    // ---------- Liste des fiches ----------
    case 'clients':
        $rows = all('SELECT c.id, c.company, c.active, c.qonto_id, w.data, w.updated_at FROM clients c LEFT JOIN workspaces w ON w.client_id = c.id ORDER BY COALESCE(w.updated_at, c.created_at) DESC');
        $list = [];
        foreach ($rows as $r) {
            $ws = $r['data'] ? json_decode($r['data'], true) : null;
            $list[] = ['id' => (string) $r['id'], 'name' => $r['company'], 'offer' => $ws['devis']['offer'] ?? '', 'updated' => $r['updated_at'] ? str_replace(' ', 'T', $r['updated_at']) : '', 'active' => (int) $r['active']];
        }
        out(['ok' => true, 'clients' => $list, 'qonto' => qonto_configured()]);

    // ---------- Ouvrir une fiche ----------
    case 'load':
        $c = client_or_fail($in['cid'] ?? 0);
        $w = one('SELECT data FROM workspaces WHERE client_id = ?', [$c['id']]);
        $equip = all('SELECT e.id, e.label, e.state, e.serial, m.app_id, m.family, m.brand, m.name FROM equipment e LEFT JOIN models m ON m.id = e.model_id WHERE e.client_id = ? ORDER BY ' . FAM_ORDER . ', e.sort, e.id', [$c['id']]);
        $equip = array_map(fn($e) => ['id' => (int) $e['id'], 'label' => (string) $e['label'], 'model' => app_model_for($e), 'name' => trim(($e['brand'] ?? '') . ' ' . ($e['name'] ?? '')), 'state' => $e['state']], $equip);
        $planned = all("SELECT id, date, time, title, status FROM interventions WHERE client_id = ? AND (status = 'planned' AND date >= ?) ORDER BY date LIMIT 40", [$c['id'], date('Y-m-d', strtotime('-60 days'))]);
        out(['ok' => true, 'ws' => $w ? json_decode($w['data'], true) : null, 'client' => client_to_app($c), 'equipment' => $equip,
             'planned' => $planned, 'hist' => hist_rows((int) $c['id']), 'portal' => ['email' => $c['email'], 'access' => (bool) $c['password_hash'], 'active' => (int) $c['active']]]);

    // ---------- Enregistrer une fiche (création si nouvelle) ----------
    case 'save':
        $ws = $in['ws'] ?? null;
        if (!is_array($ws)) fail('Fiche vide.');
        $ac = (array) ($ws['client'] ?? []);
        $cid = (string) ($in['cid'] ?? '');
        $created = false;
        if (!ctype_digit($cid)) {
            $name = app_name($ac);
            if ($name === '') out(['ok' => true, 'cid' => $cid, 'skipped' => true]);
            q('INSERT INTO clients(company, must_change_pw, active, created_at) VALUES(?,1,1,?)', [$name, now()]);
            $cid = (string) db()->lastInsertId();
            $created = true;
        } else {
            client_or_fail($cid);
        }
        $note = client_from_app((int) $cid, $ac);
        unset($ws['step'], $ws['cid']);
        $json = json_encode($ws, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
        if (strlen($json) > 4 * 1024 * 1024) fail('Fiche trop volumineuse.');
        q('INSERT INTO workspaces(client_id, data, updated_at) VALUES(?,?,?) ON CONFLICT(client_id) DO UPDATE SET data = excluded.data, updated_at = excluded.updated_at', [(int) $cid, $json, now()]);
        out(['ok' => true, 'cid' => $cid, 'created' => $created, 'note' => $note, 'updated' => str_replace(' ', 'T', now())]);

    // ---------- Supprimer une fiche ----------
    case 'delete':
        $c = client_or_fail($in['cid'] ?? 0);
        $nIv = (int) val('SELECT COUNT(*) FROM interventions WHERE client_id = ?', [$c['id']]);
        if ($c['password_hash'] || $nIv > 0) {
            fail('Ce client a déjà un espace client ou des interventions : pour le supprimer avec tout son historique, passez par Administration → Clients → ' . $c['company'] . '.', 409);
        }
        foreach (all('SELECT file FROM documents WHERE client_id = ?', [$c['id']]) as $d) delete_document_file($d['file']);
        foreach (all('SELECT photo FROM equipment WHERE client_id = ?', [$c['id']]) as $p) delete_upload($p['photo']);
        q('DELETE FROM clients WHERE id = ?', [$c['id']]);
        out(['ok' => true]);

    // ---------- Historique ----------
    case 'hist_add':
        $c = client_or_fail($in['cid'] ?? 0);
        $e = (array) ($in['entry'] ?? []);
        $type = in_array($e['type'] ?? '', ['devis', 'facture', 'inter', 'envoi', 'note'], true) ? $e['type'] : 'note';
        $title = str_in($e['title'] ?? '', 250);
        unset($e['type'], $e['title'], $e['t'], $e['id']);
        $json = json_encode($e, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
        if (strlen($json) > 2 * 1024 * 1024) fail('Entrée d’historique trop volumineuse.');
        q('INSERT INTO client_history(client_id, type, title, data, created_at) VALUES(?,?,?,?,?)', [$c['id'], $type, $title, $json, now()]);
        out(['ok' => true, 'id' => (int) db()->lastInsertId(), 't' => str_replace(' ', 'T', now())]);

    // ---------- Intervention terminée : planning, matériel, compte rendu, photos, rapport PDF ----------
    case 'inter':
        $c = client_or_fail($in['cid'] ?? 0);
        $cid = (int) $c['id'];
        $date = preg_match('/^\d{4}-\d{2}-\d{2}$/', (string) ($in['date'] ?? '')) ? $in['date'] : date('Y-m-d');
        $items = array_values(array_filter((array) ($in['items'] ?? []), 'is_array'));
        $tasksL = (array) ($in['taskLabels'] ?? []);
        $formula = ($in['formula'] ?? 'ent') === 'net' ? 'Nettoyage des ergos' : 'Entretien complet des ergos';
        $pdo = db();
        $pdo->beginTransaction();
        try {
            // 1. Intervention du planning (celle choisie, sinon celle prévue ce jour-là, sinon nouvelle)
            $iv = null;
            if (!empty($in['intervention_id'])) $iv = one('SELECT * FROM interventions WHERE id = ? AND client_id = ?', [(int) $in['intervention_id'], $cid]);
            if (!$iv) $iv = one("SELECT * FROM interventions WHERE client_id = ? AND date = ? AND status <> 'cancelled' ORDER BY status = 'planned' DESC, id LIMIT 1", [$cid, $date]);
            if (!$iv) {
                q("INSERT INTO interventions(client_id, date, title, status, created_at) VALUES(?,?,?,'planned',?)", [$cid, $date, $formula, now()]);
                $iv = one('SELECT * FROM interventions WHERE id = ?', [(int) $pdo->lastInsertId()]);
            }
            $ivId = (int) $iv['id'];

            // 2. Matériel : chaque fiche de l'appli correspond à une machine de l'inventaire
            $modelIds = [];
            foreach (all('SELECT id, app_id FROM models WHERE app_id IS NOT NULL ORDER BY id DESC') as $m) $modelIds[$m['app_id']] = (int) $m['id'];
            $eqMap = [];
            $sort = (int) val('SELECT COALESCE(MAX(sort), 0) FROM equipment WHERE client_id = ?', [$cid]);
            $cnt = ['ok' => 0, 'surv' => 0, 'rep' => 0];
            q('DELETE FROM intervention_items WHERE intervention_id = ?', [$ivId]);
            $lines = [];
            foreach ($items as $it) {
                $state = isset(STATES[$it['etat'] ?? '']) ? $it['etat'] : 'ok';
                $cnt[$state]++;
                $rep = str_in($it['rep'] ?? '', 60);
                $note = str_in($it['note'] ?? '', 500);
                $eq = !empty($it['eqId']) ? one('SELECT * FROM equipment WHERE id = ? AND client_id = ?', [(int) $it['eqId'], $cid]) : null;
                if (!$eq) {
                    $mid = $modelIds[$it['model'] ?? ''] ?? null;
                    q('INSERT INTO equipment(client_id, model_id, label, state, notes, sort, created_at) VALUES(?,?,?,?,?,?,?)', [$cid, $mid, $rep, $state, $note, ++$sort, now()]);
                    $eid = (int) $pdo->lastInsertId();
                } else {
                    $eid = (int) $eq['id'];
                    q('UPDATE equipment SET state = ?, label = CASE WHEN ? <> \'\' THEN ? ELSE label END, notes = CASE WHEN ? <> \'\' THEN ? ELSE notes END WHERE id = ?', [$state, $rep, $rep, $note, $note, $eid]);
                }
                $eqMap[(string) ($it['id'] ?? '')] = $eid;
                $done = array_values(array_filter(array_map(fn($k) => $tasksL[$k] ?? null, array_keys(array_filter((array) ($it['done'] ?? []))))));
                q('INSERT OR REPLACE INTO intervention_items(intervention_id, equipment_id, state, note, tasks) VALUES(?,?,?,?,?)', [$ivId, $eid, $state, $note, implode(' · ', $done)]);
            }

            // 3. Compte rendu lisible par le client
            $n = count($items);
            $rep = [];
            if ($n) $rep[] = "$formula : $n appareil" . ($n > 1 ? 's' : '') . ' traité' . ($n > 1 ? 's' : '') . " ({$cnt['ok']} en bon état, {$cnt['surv']} à surveiller, {$cnt['rep']} à réparer).";
            $box = array_values(array_filter(array_map(fn($b) => str_in($b, 200), (array) ($in['boxLines'] ?? []))));
            if ($box) $rep[] = "Entretien de la box :\n– " . implode("\n– ", $box);
            $tech = str_in($in['tech'] ?? '', 80);
            if ($tech !== '') $rep[] = "Technicien : $tech.";
            q("UPDATE interventions SET status = 'done', date = ?, done_at = ?, report = ?, observations = ?, tech = ? WHERE id = ?",
              [$date, now(), implode("\n\n", $rep), str_in($in['obs'] ?? '', 4000), $tech, $ivId]);
            $pdo->commit();
        } catch (Throwable $e) {
            $pdo->rollBack();
            fail('Enregistrement impossible : ' . $e->getMessage(), 500);
        }

        // 4. Photos (hors transaction : fichiers)
        $nPh = 0;
        foreach ((array) ($in['photos'] ?? []) as $itemId => $list) {
            $caption = '';
            foreach ($items as $it) if ((string) ($it['id'] ?? '') === (string) $itemId) $caption = str_in($it['rep'] ?? '', 60);
            foreach ((array) $list as $data) {
                if (is_string($data) && ($f = save_data_image($data, 'interventions'))) {
                    q('INSERT INTO intervention_photos(intervention_id, file, caption) VALUES(?,?,?)', [$ivId, $f, $caption]);
                    $nPh++;
                }
            }
        }
        // 5. Rapport PDF, visible dans l'espace client
        if (!empty($in['pdf']) && ($file = save_pdf_document((string) $in['pdf']))) {
            foreach (all("SELECT * FROM documents WHERE intervention_id = ? AND type = 'rapport'", [$ivId]) as $old) { delete_document_file($old['file']); q('DELETE FROM documents WHERE id = ?', [$old['id']]); }
            q("INSERT INTO documents(client_id, type, title, file, intervention_id, visible, created_at) VALUES(?, 'rapport', ?, ?, ?, 1, ?)", [$cid, 'Rapport d’intervention du ' . fr_date($date), $file, $ivId, now()]);
        }
        out(['ok' => true, 'intervention_id' => $ivId, 'eqMap' => $eqMap, 'photos' => $nPh]);

    // ---------- Devis PDF : copie dans l'espace client ----------
    case 'doc':
        $c = client_or_fail($in['cid'] ?? 0);
        $type = isset(DOC_TYPES[$in['type'] ?? '']) ? $in['type'] : 'devis';
        $number = str_in($in['number'] ?? '', 60);
        $file = save_pdf_document((string) ($in['pdf'] ?? ''));
        if (!$file) fail('PDF illisible.');
        if ($number !== '') {
            foreach (all('SELECT * FROM documents WHERE client_id = ? AND type = ? AND number = ?', [$c['id'], $type, $number]) as $old) { delete_document_file($old['file']); q('DELETE FROM documents WHERE id = ?', [$old['id']]); }
        }
        q('INSERT INTO documents(client_id, type, title, number, file, amount, link, visible, created_at) VALUES(?,?,?,?,?,?,?,?,?)',
          [$c['id'], $type, str_in($in['title'] ?? DOC_TYPES[$type], 200), $number, $file, str_in($in['amount'] ?? '', 40), str_in($in['link'] ?? '', 500), empty($in['hidden']) ? 1 : 0, now()]);
        out(['ok' => true, 'id' => (int) db()->lastInsertId()]);

    // ---------- Qonto ----------
    case 'qonto':
        $tool = (string) ($in['tool'] ?? '');
        try {
            out(['ok' => true, 'payload' => qonto_tool($tool, (array) ($in['input'] ?? []))]);
        } catch (QontoError $e) {
            out(['ok' => false, 'code' => $e->kind, 'error' => $e->getMessage()]);
        }
}
fail('Action inconnue.');
