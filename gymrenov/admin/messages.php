<?php
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/layout.php';
$a = require_admin();
if (is_post()) {
    csrf_check();
    if (post('action') === 'delete') { q('DELETE FROM messages WHERE id = ?', [(int) post('msg_id')]); flash('Message supprimé.', 'info'); }
    redirect('messages.php');
}
$rows = all('SELECT * FROM messages ORDER BY created_at DESC LIMIT 200');
shell_start('admin', 'Messages du site', 'messages', $a);
q('UPDATE messages SET is_read = 1 WHERE is_read = 0');
if (!$rows): ?><p class="empty">Les demandes envoyées depuis le formulaire de contact du site apparaîtront ici.</p><?php endif; ?>
<div class="stack">
<?php foreach ($rows as $m): ?>
  <article class="card"<?= $m['is_read'] ? '' : ' style="border-color:var(--brand)"' ?>>
    <div class="card-h">
      <div><p class="eyebrow"><?= e(fr_date($m['created_at'])) ?> · <?= e(substr($m['created_at'], 11, 5)) ?><?= $m['is_read'] ? '' : ' · Nouveau' ?></p><h3><?= e($m['name']) ?><?= $m['company'] ? ' · ' . e($m['company']) : '' ?></h3></div>
      <div class="row-actions">
        <?php if ($m['phone']): ?><a class="btn ghost sm" href="tel:<?= e(preg_replace('/[^0-9+]/', '', $m['phone'])) ?>"><?= icon('phone', 16) ?> <?= e($m['phone']) ?></a><?php endif; ?>
        <?php if ($m['email']): ?><a class="btn ghost sm" href="mailto:<?= e($m['email']) ?>?subject=<?= rawurlencode('Votre demande GymRénov') ?>"><?= icon('mail', 16) ?> Répondre</a><?php endif; ?>
        <form method="post"><?= csrf_field() ?><input type="hidden" name="action" value="delete"><input type="hidden" name="msg_id" value="<?= (int) $m['id'] ?>"><button class="btn-icon" type="submit" aria-label="Supprimer" data-confirm="Supprimer ce message ?"><?= icon('trash', 16) ?></button></form>
      </div>
    </div>
    <p class="prose"><?= e($m['body']) ?></p>
  </article>
<?php endforeach; ?>
</div>
<?php shell_end();
