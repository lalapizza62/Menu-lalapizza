<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$a = require_admin();

if (is_post()) {
    csrf_check();
    $company = mb_substr(post('company'), 0, 160); $email = mb_strtolower(post('email'));
    if ($company === '' || !filter_var($email, FILTER_VALIDATE_EMAIL)) { flash('Nom de la box et e-mail valide obligatoires.', 'err'); redirect('clients.php#new'); }
    if (one('SELECT id FROM clients WHERE email = ?', [$email])) { flash('Un client utilise déjà cette adresse e-mail.', 'err'); redirect('clients.php#new'); }
    $pw = post('password') ?: random_password();
    q('INSERT INTO clients(company, contact, email, phone, address, notes, password_hash, must_change_pw, active, created_at) VALUES(?,?,?,?,?,?,?,1,1,?)',
      [$company, post('contact'), $email, post('phone'), post('address'), post('notes'), password_hash($pw, PASSWORD_DEFAULT), now()]);
    $id = (int) db()->lastInsertId();
    $_SESSION['newpw'] = ['id' => $id, 'pw' => $pw];
    flash('Client créé. Ajoutez maintenant son matériel.');
    redirect('client.php?id=' . $id);
}

$search = get('q');
$rows = all("SELECT c.*,
   (SELECT COUNT(*) FROM equipment e WHERE e.client_id = c.id) AS nb_eq,
   (SELECT MIN(date) FROM interventions i WHERE i.client_id = c.id AND i.status = 'planned' AND i.date >= date('now','localtime')) AS next_date,
   (SELECT COUNT(*) FROM requests r WHERE r.client_id = c.id AND r.status = 'pending') AS pending
   FROM clients c" . ($search ? ' WHERE c.company LIKE ? OR c.email LIKE ? OR c.contact LIKE ?' : '') . ' ORDER BY c.active DESC, c.company COLLATE NOCASE',
   $search ? ["%$search%", "%$search%", "%$search%"] : []);

shell_start('admin', 'Clients', 'clients', $a);
?>
<form class="row-actions" method="get" style="margin-bottom:16px">
  <input type="search" name="q" value="<?= e($search) ?>" placeholder="Rechercher une box, un contact, un e-mail…" style="max-width:380px" aria-label="Rechercher">
  <a class="btn" href="#new"><?= icon('plus', 18) ?> Nouveau client</a>
</form>

<?php if (!$rows): ?><p class="empty"><?= $search ? 'Aucun résultat.' : 'Aucun client pour le moment.' ?></p><?php else: ?>
<div class="list">
  <?php foreach ($rows as $r): ?>
    <a class="item" href="client.php?id=<?= (int) $r['id'] ?>" style="<?= $r['active'] ? '' : 'opacity:.55' ?>">
      <span class="avatar" style="width:50px;height:50px;font-size:22px"><?= e(mb_strtoupper(mb_substr($r['company'], 0, 1))) ?></span>
      <div>
        <h4><?= e($r['company']) ?></h4>
        <p><?= e($r['contact'] ? $r['contact'] . ' · ' : '') ?><?= e($r['email']) ?></p>
      </div>
      <div class="row-actions" style="justify-content:flex-end">
        <span class="badge"><?= (int) $r['nb_eq'] ?> machine<?= $r['nb_eq'] > 1 ? 's' : '' ?></span>
        <?php if ($r['next_date']): ?><span class="badge sta-planned">Prochaine : <?= e(fr_short($r['next_date'])) ?></span><?php endif; ?>
        <?php if ($r['pending']): ?><span class="badge b-pending">Demande</span><?php endif; ?>
        <?php if (!$r['active']): ?><span class="badge b-refused">Désactivé</span><?php endif; ?>
        <?php if ((int) $r['must_change_pw'] === 1): ?><span class="badge">Jamais connecté</span><?php endif; ?>
      </div>
    </a>
  <?php endforeach; ?>
</div>
<?php endif; ?>

<form class="card" id="new" method="post" style="margin-top:24px">
  <?= csrf_field() ?>
  <div class="card-h"><h2><?= icon('plus') ?> Nouveau client</h2></div>
  <div class="grid g2">
    <div class="field"><label class="f" for="co">Box / salle *</label><input id="co" type="text" name="company" required placeholder="Ex. : CrossFit Portus"></div>
    <div class="field"><label class="f" for="ct">Contact</label><input id="ct" type="text" name="contact" placeholder="Prénom Nom"></div>
    <div class="field"><label class="f" for="em">E-mail (identifiant de connexion) *</label><input id="em" type="email" name="email" required></div>
    <div class="field"><label class="f" for="ph">Téléphone</label><input id="ph" type="tel" name="phone"></div>
  </div>
  <div class="field"><label class="f" for="ad">Adresse</label><textarea id="ad" name="address" rows="2"></textarea></div>
  <div class="field"><label class="f" for="no">Notes internes (non visibles par le client)</label><textarea id="no" name="notes" rows="2" placeholder="Ex. : code portail, créneaux sans cours, interlocuteur…"></textarea></div>
  <div class="field">
    <label class="f" for="pw">Mot de passe provisoire</label>
    <div class="row-actions"><input id="pw" type="text" name="password" placeholder="Laisser vide pour en générer un automatiquement" style="max-width:360px"><button type="button" class="btn ghost sm" data-genpw="pw">Générer</button></div>
    <p class="hint">Le client devra le remplacer par son propre mot de passe à sa première connexion.</p>
  </div>
  <button class="btn" type="submit">Créer le client</button>
</form>
<?php shell_end();
