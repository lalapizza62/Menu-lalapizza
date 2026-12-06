<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
require __DIR__ . '/../inc/qonto.php';
$a = require_admin();

$test = null;
if (is_post()) {
    csrf_check();
    switch (post('action')) {
        case 'key':
            $login = preg_replace('/\s+/', '', post('qonto_login'));
            $secret = preg_replace('/\s+/', '', (string) ($_POST['qonto_secret'] ?? ''));
            set_setting('qonto_login', mb_substr($login, 0, 120));
            if ($secret !== '') set_setting('qonto_secret', mb_substr($secret, 0, 200));
            flash('Clé Qonto enregistrée. Testez la connexion ci-dessous.');
            redirect('qonto.php#test');
        case 'forget':
            set_setting('qonto_login', ''); set_setting('qonto_secret', '');
            flash('Clé Qonto effacée du site.', 'info');
            redirect('qonto.php');
        case 'test':
            try {
                $o = qonto_request('GET', '/organization');
                $org = $o['organization'] ?? [];
                $ibans = array_map(fn($b) => ($b['name'] ?? 'Compte') . ' : ' . ($b['iban'] ?? '—') . (!empty($b['main']) ? ' (principal)' : ''), $org['bank_accounts'] ?? []);
                $test = ['ok', 'Connexion réussie à « ' . ($org['legal_name'] ?? $org['name'] ?? $org['slug'] ?? 'votre organisation') . ' ».', $ibans];
            } catch (QontoError $e) {
                $test = ['err', $e->getMessage(), []];
            }
            break;
        case 'import':
            $f = $_FILES['file'] ?? null;
            $raw = ($f && $f['error'] === UPLOAD_ERR_OK && is_uploaded_file($f['tmp_name'])) ? file_get_contents($f['tmp_name']) : '';
            $data = json_decode((string) $raw, true);
            if (!is_array($data) || !isset($data['clients']) || !is_array($data['clients'])) { flash('Fichier non reconnu : choisissez le fichier « GymRenov-export… .json » exporté depuis l’ancienne appli.', 'err'); redirect('qonto.php#import'); }
            [$nNew, $nUpd, $nHist] = [0, 0, 0];
            db()->beginTransaction();
            foreach ($data['clients'] as $row) {
                $ws = $row['ws'] ?? null;
                if (!is_array($ws)) continue;
                $ac = (array) ($ws['client'] ?? []);
                $pro = ($ac['type'] ?? 'pro') !== 'part';
                $name = trim($pro ? (string) ($ac['nom'] ?? '') : trim(($ac['prenom'] ?? '') . ' ' . ($ac['nomf'] ?? '')));
                if ($name === '') $name = trim((string) ($row['meta']['name'] ?? ''));
                if ($name === '') continue;
                $c = one('SELECT * FROM clients WHERE company = ? COLLATE NOCASE', [$name]);
                if (!$c && !empty($ac['qontoId'])) $c = one('SELECT * FROM clients WHERE qonto_id = ?', [$ac['qontoId']]);
                if (!$c) {
                    q('INSERT INTO clients(company, must_change_pw, active, created_at) VALUES(?,1,1,?)', [mb_substr($name, 0, 160), now()]);
                    $cid = (int) db()->lastInsertId(); $nNew++;
                } else { $cid = (int) $c['id']; $nUpd++; }
                $email = mb_strtolower(trim((string) ($ac['email'] ?? '')));
                $emailOk = $email !== '' && filter_var($email, FILTER_VALIDATE_EMAIL) && !one('SELECT id FROM clients WHERE email = ? AND id <> ?', [$email, $cid]);
                q('UPDATE clients SET kind = ?, siren = COALESCE(NULLIF(?, \'\'), siren), contact = COALESCE(NULLIF(?, \'\'), contact), first_name = ?, last_name = ?,
                   street = COALESCE(NULLIF(?, \'\'), street), zip = COALESCE(NULLIF(?, \'\'), zip), city = COALESCE(NULLIF(?, \'\'), city),
                   phone = COALESCE(NULLIF(?, \'\'), phone), qonto_id = COALESCE(NULLIF(?, \'\'), qonto_id), qonto_name = COALESCE(NULLIF(?, \'\'), qonto_name),
                   email = CASE WHEN ? = 1 AND (email IS NULL OR email = \'\') THEN ? ELSE email END,
                   address = CASE WHEN address IS NULL OR address = \'\' THEN ? ELSE address END WHERE id = ?', [
                    $pro ? 'pro' : 'part', (string) ($ac['siren'] ?? ''), (string) ($ac['contact'] ?? ''), (string) ($ac['prenom'] ?? ''), (string) ($ac['nomf'] ?? ''),
                    (string) ($ac['rue'] ?? ''), (string) ($ac['cp'] ?? ''), (string) ($ac['ville'] ?? ''), (string) ($ac['tel'] ?? ''),
                    (string) ($ac['qontoId'] ?? ''), (string) ($ac['qontoName'] ?? ''), $emailOk ? 1 : 0, $email,
                    trim(($ac['rue'] ?? '') . "\n" . trim(($ac['cp'] ?? '') . ' ' . ($ac['ville'] ?? ''))), $cid,
                ]);
                unset($ws['step'], $ws['cid']);
                $exists = one('SELECT client_id FROM workspaces WHERE client_id = ?', [$cid]);
                if (!$exists) q('INSERT INTO workspaces(client_id, data, updated_at) VALUES(?,?,?)', [$cid, json_encode($ws, JSON_UNESCAPED_UNICODE), now()]);
                foreach ((array) ($row['hist'] ?? []) as $h) {
                    if (!is_array($h)) continue;
                    $t = isset($h['t']) && strtotime((string) $h['t']) ? date('Y-m-d H:i:s', strtotime((string) $h['t'])) : now();
                    if (one('SELECT id FROM client_history WHERE client_id = ? AND created_at = ? AND title = ?', [$cid, $t, (string) ($h['title'] ?? '')])) continue;
                    $type = (string) ($h['type'] ?? 'note'); $title = (string) ($h['title'] ?? '');
                    unset($h['type'], $h['title'], $h['t'], $h['id']);
                    q('INSERT INTO client_history(client_id, type, title, data, created_at) VALUES(?,?,?,?,?)', [$cid, $type, $title, json_encode($h, JSON_UNESCAPED_UNICODE), $t]);
                    $nHist++;
                }
            }
            db()->commit();
            flash("Reprise terminée : $nNew client(s) créé(s), $nUpd complété(s), $nHist ligne(s) d’historique.");
            redirect('qonto.php#import');
    }
}

$login = setting('qonto_login');
$hasSecret = setting('qonto_secret') !== '';
shell_start('admin', 'Qonto', 'qonto', $a);
?>
<div class="cols">
  <form class="card" method="post" autocomplete="off">
    <?= csrf_field() ?><input type="hidden" name="action" value="key">
    <div class="card-h"><h2><?= icon('bank') ?> Clé API Qonto</h2><?= qonto_configured() ? '<span class="badge b-ok">Renseignée</span>' : '<span class="badge b-pending">À renseigner</span>' ?></div>
    <div class="field"><label class="f" for="ql">Identifiant (login de l’organisation)</label><input id="ql" type="text" name="qonto_login" value="<?= e($login) ?>" placeholder="ex. gymrenov-1234" spellcheck="false"></div>
    <div class="field"><label class="f" for="qs">Clé secrète</label><input id="qs" type="password" name="qonto_secret" value="" placeholder="<?= $hasSecret ? '•••••••• (déjà enregistrée, laisser vide pour la garder)' : 'Collez la clé secrète' ?>" spellcheck="false" autocomplete="new-password"></div>
    <p class="hint">La clé reste sur le serveur (dossier <b>data/</b>, inaccessible depuis le web). Elle n’est jamais envoyée au téléphone ni aux clients.</p>
    <div class="row-actions" style="margin-top:12px">
      <button class="btn" type="submit">Enregistrer</button>
      <?php if (qonto_configured()): ?><button class="btn ghost sm" type="submit" form="forget" data-confirm="Effacer la clé Qonto du site ?">Effacer la clé</button><?php endif; ?>
    </div>
  </form>
  <div class="card">
    <div class="card-h"><h2><?= icon('list') ?> Où trouver la clé ?</h2></div>
    <ol style="margin:0;padding-left:20px;line-height:1.6">
      <li>Connectez-vous à Qonto sur <b>ordinateur</b> (app.qonto.com) avec le compte du <b>propriétaire</b>.</li>
      <li>Menu <b>Paramètres</b> → <b>Intégrations et partenaires</b> (ou <b>Clé API</b> selon la version).</li>
      <li>Ouvrez <b>Clé API</b> et cliquez sur <b>Générer</b> / <b>Afficher</b>.</li>
      <li>Copiez l’<b>identifiant</b> (login) dans le premier champ et la <b>clé secrète</b> dans le second.</li>
      <li>Enregistrez, puis cliquez sur <b>Tester la connexion</b>.</li>
    </ol>
    <p class="hint" style="margin-top:10px">Si la clé est un jour régénérée dans Qonto, recollez simplement la nouvelle ici.</p>
  </div>
</div>
<form id="forget" method="post" hidden><?= csrf_field() ?><input type="hidden" name="action" value="forget"></form>

<form class="card" method="post" id="test" style="margin-top:18px">
  <?= csrf_field() ?><input type="hidden" name="action" value="test">
  <div class="card-h"><h2><?= icon('refresh') ?> Tester la connexion</h2></div>
  <?php if ($test): ?>
    <div class="flash <?= $test[0] === 'ok' ? 'flash-ok' : 'flash-err' ?>" style="margin:0 0 12px"><?= e($test[1]) ?></div>
    <?php if ($test[2]): ?><ul class="muted" style="margin:0 0 12px;padding-left:20px"><?php foreach ($test[2] as $l): ?><li class="mono"><?= e($l) ?></li><?php endforeach; ?></ul><?php endif; ?>
  <?php endif; ?>
  <p class="muted" style="margin-bottom:12px">Vérifie la clé et affiche le compte dont l’IBAN figurera sur les factures.</p>
  <button class="btn ghost" type="submit"<?= qonto_configured() ? '' : ' disabled' ?>>Tester la connexion</button>
</form>

<form class="card" method="post" enctype="multipart/form-data" id="import" style="margin-top:18px">
  <?= csrf_field() ?><input type="hidden" name="action" value="import">
  <div class="card-h"><h2><?= icon('download') ?> Reprendre les fiches de l’ancienne appli</h2></div>
  <p class="muted" style="margin-bottom:12px">Dans l’ancienne appli GymRénov (claude.ai), étape <b>Client</b>, touchez <b>« Exporter mes fiches vers le site »</b> : un fichier <b>.json</b> est téléchargé. Choisissez-le ici. Les clients déjà présents (même nom) sont complétés, rien n’est écrasé.</p>
  <div class="row-actions"><input type="file" name="file" accept=".json,application/json" required><button class="btn" type="submit">Importer</button></div>
</form>
<?php shell_end();
