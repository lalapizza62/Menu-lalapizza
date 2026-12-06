<?php
$BASE = '';
require __DIR__ . '/inc/bootstrap.php';
require __DIR__ . '/inc/layout.php';

if (!is_installed()) redirect('install.php');

// Formulaire de contact
$sent = false; $err = '';
if (is_post() && isset($_POST['contact'])) {
    csrf_check();
    if (post('website') !== '') { $sent = true; } // pot de miel anti-robots
    else {
        $name = mb_substr(post('name'), 0, 120); $email = mb_substr(post('email'), 0, 160);
        $phone = mb_substr(post('phone'), 0, 40); $company = mb_substr(post('company'), 0, 160); $body = mb_substr(post('body'), 0, 4000);
        if ($name === '' || $body === '' || ($email === '' && $phone === '')) $err = 'Merci d’indiquer votre nom, un moyen de vous recontacter et votre message.';
        elseif ($email !== '' && !filter_var($email, FILTER_VALIDATE_EMAIL)) $err = 'L’adresse e-mail ne semble pas valide.';
        else {
            q('INSERT INTO messages(name, email, phone, company, body, created_at) VALUES(?,?,?,?,?,?)', [$name, $email, $phone, $company, $body, now()]);
            notify_admin('Nouveau message de ' . $name, "Nom : $name\nSociété / box : $company\nE-mail : $email\nTéléphone : $phone\n\n$body");
            $sent = true;
        }
    }
}

$lines = fn(string $k) => array_values(array_filter(array_map('trim', explode("\n", setting($k)))));
$steps = array_map(fn($l) => array_pad(explode('|', $l), 2, ''), $lines('steps'));
$offers = array_map(fn($l) => array_pad(explode('|', $l), 5, ''), $lines('offers'));
$prices = array_map(fn($l) => array_pad(explode('|', $l), 3, ''), $lines('prices'));
$gallery = all('SELECT * FROM gallery WHERE visible = 1 ORDER BY sort, id DESC');
$heroMedia = setting('hero_media'); $aboutMedia = setting('about_media');
$isVideo = fn($p) => (bool) preg_match('/\.(mp4|webm|mov)$/i', $p);
$title = setting('hero_title');
// Met en valeur la dernière partie du titre (après le premier espace du dernier tiers) comme sur le flyer
$words = explode(' ', $title); $cut = max(1, (int) floor(count($words) / 2));
$titleHtml = e(implode(' ', array_slice($words, 0, $cut))) . ' <em>' . e(implode(' ', array_slice($words, $cut))) . '</em>';
$phone = setting('contact_phone'); $mail = setting('contact_email');
$tel = preg_replace('/[^0-9+]/', '', $phone); if (str_starts_with($tel, '0')) $tel = '+33' . substr($tel, 1);
?>
<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="theme-color" content="#0B0C0E">
<title><?= e(setting('company_name')) ?> – <?= e(setting('hero_kicker')) ?></title>
<meta name="description" content="<?= e(setting('hero_text')) ?>">
<meta property="og:title" content="<?= e(setting('company_name') . ' – ' . $title) ?>">
<meta property="og:description" content="<?= e(setting('hero_text')) ?>">
<meta property="og:image" content="assets/img/logo-dark.png">
<link rel="icon" href="assets/img/favicon.svg" type="image/svg+xml">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Barlow:wght@400;500;600;700&family=Barlow+Condensed:wght@500;600;700;800&family=JetBrains+Mono:wght@500;700&display=swap" rel="stylesheet">
<link rel="stylesheet" href="assets/css/style.css?v=<?= APP_VERSION ?>">
</head>
<body class="site">

<header class="nav">
  <div class="wrap">
    <a class="nav-logo" href="#top"><img src="<?= e(site_logo()) ?>" alt="GymRénov" width="168" height="42" style="object-fit:contain"></a>
    <nav class="nav-links" aria-label="Sections">
      <a href="#methode">Méthode</a>
      <a href="#formules">Formules</a>
      <a href="#realisations">Réalisations</a>
      <a href="#espace">Espace client</a>
      <a href="#contact">Contact</a>
    </nav>
    <a class="btn sm nav-cta" href="espace/login.php"><?= icon('lock', 16) ?> Connexion</a>
    <button class="btn-icon nav-burger" type="button" aria-label="Menu" aria-expanded="false"><?= icon('list') ?></button>
  </div>
</header>

<section class="hero" id="top">
  <?php if ($heroMedia): ?>
    <div class="hero-media" aria-hidden="true">
      <?php if ($isVideo($heroMedia)): ?><video src="<?= e($heroMedia) ?>" autoplay muted loop playsinline></video>
      <?php else: ?><img src="<?= e($heroMedia) ?>" alt=""><?php endif; ?>
    </div>
  <?php endif; ?>
  <div class="wrap">
    <div>
      <p class="kicker"><?= e(setting('hero_kicker')) ?></p>
      <h1><?= $titleHtml ?></h1>
      <p class="lead"><?= e(setting('hero_text')) ?></p>
      <div class="hero-cta">
        <a class="btn" href="#contact">Demander un devis gratuit</a>
        <a class="btn ghost" href="espace/login.php"><?= icon('lock', 18) ?> Espace client</a>
      </div>
      <p class="trust"><span><b><?= e(setting('brands')) ?></b></span></p>
    </div>
    <div class="hero-visual" aria-hidden="true">
      <div class="ring"></div><div class="ring r2"></div><div class="ring r3"></div>
      <?php if (site_img('img_hero_visual')): ?><img class="hv-img" src="<?= e(site_img('img_hero_visual')) ?>" alt=""><?php else: ?><?= machine_svg('rower') ?><?php endif; ?>
      <?= lcd('Rapport photo', '100%', 'à chaque passage') ?>
      <div class="lcd l2"><span class="lcd-lbl">Arrêt pendant vos cours</span><span class="lcd-big">0 min</span></div>
    </div>
  </div>
</section>

<section class="sec" id="methode">
  <div class="wrap">
    <div class="sec-h reveal">
      <p class="kicker">La méthode GymRénov</p>
      <h2>Quatre étapes, <em>zéro compromis.</em></h2>
      <p>Chaque machine est traitée de la même façon, passage après passage, et chaque étape est tracée dans votre espace client.</p>
    </div>
    <div class="steps">
      <?php foreach ($steps as $si => [$t, $d]): ?>
        <article class="step reveal<?= site_img('img_step_' . ($si + 1)) ? ' has-img' : '' ?>"><?php if (site_img('img_step_' . ($si + 1))): ?><img class="step-img" src="<?= e(site_img('img_step_' . ($si + 1))) ?>" alt="<?= e($t) ?>" loading="lazy"><?php endif; ?><h3><?= e($t) ?></h3><p><?= e($d) ?></p></article>
      <?php endforeach; ?>
    </div>
  </div>
</section>

<section class="sec alt" id="presentation">
  <div class="wrap about">
    <div class="reveal">
      <p class="kicker">Pourquoi entretenir</p>
      <h2 style="font-size:clamp(34px,4.4vw,54px);font-weight:800;margin-bottom:20px"><?= e(setting('about_title')) ?></h2>
      <p class="prose"><?= e(setting('about_text')) ?></p>
      <ul class="checks">
        <li><?= icon('check') ?> Intervention hors créneaux de cours</li>
        <li><?= icon('check') ?> Compte rendu détaillé et photos après chaque passage</li>
        <li><?= icon('check') ?> Numéros de série et mises à jour des moniteurs suivis</li>
        <li><?= icon('check') ?> <?= e(setting('zone')) ?></li>
      </ul>
    </div>
    <div class="about-media reveal">
      <?php if ($aboutMedia && $isVideo($aboutMedia)): ?><video src="<?= e($aboutMedia) ?>" autoplay muted loop playsinline></video>
      <?php elseif ($aboutMedia): ?><img src="<?= e($aboutMedia) ?>" alt="Intervention GymRénov">
      <?php else: ?><div class="ph-art"><?= machine_svg('bike') ?></div><?php endif; ?>
    </div>
  </div>
</section>

<section class="sec" id="formules">
  <div class="wrap">
    <div class="sec-h reveal">
      <p class="kicker">Formules</p>
      <h2>Choisissez votre <em>rythme.</em></h2>
    </div>
    <div class="offers">
      <?php foreach ($offers as $oi => [$name, $price, $unit, $desc, $hl]): ?>
        <article class="offer reveal<?= trim($hl) === '1' ? ' hl' : '' ?>">
          <?php if (site_img('img_offer_' . ($oi + 1))): ?><img class="offer-img" src="<?= e(site_img('img_offer_' . ($oi + 1))) ?>" alt="<?= e($name) ?>" loading="lazy"><?php endif; ?>
          <h3><?= e($name) ?></h3>
          <p class="price"><?= e($price) ?></p>
          <p class="unit"><?= e($unit) ?></p>
          <p><?= e($desc) ?></p>
        </article>
      <?php endforeach; ?>
    </div>
    <?php if (site_img('img_prices')): ?><img class="prices-img reveal" src="<?= e(site_img('img_prices')) ?>" alt="" loading="lazy"><?php endif; ?>
    <?php if ($prices): ?>
    <div class="tablewrap reveal">
      <table class="ptable">
        <thead><tr><th>Modèle</th><th class="n">Nettoyage</th><th class="n">Entretien complet</th></tr></thead>
        <tbody>
          <?php foreach ($prices as [$m, $a, $b]): ?><tr><td><?= e($m) ?></td><td class="n"><?= e($a) ?></td><td class="n hl"><?= e($b) ?></td></tr><?php endforeach; ?>
        </tbody>
      </table>
    </div>
    <p class="pnote"><?= e(setting('prices_note')) ?></p>
    <?php endif; ?>
  </div>
</section>

<section class="sec alt" id="realisations">
  <div class="wrap">
    <div class="sec-h reveal">
      <p class="kicker">Réalisations</p>
      <h2>Avant, après, <em>en images.</em></h2>
      <p>Photos et vidéos prises lors de nos interventions.</p>
    </div>
    <div class="gal">
      <?php if (!$gallery): foreach (['rower', 'ski', 'bike', 'treadmill', 'strength'] as $f): ?>
        <div class="gi ph-art reveal" aria-hidden="true"><?= machine_svg($f) ?></div>
      <?php endforeach; endif; ?>
      <?php foreach ($gallery as $g): ?>
        <button type="button" class="gi reveal" data-lb="<?= e($g['file']) ?>" data-type="<?= e($g['type']) ?>" data-cap="<?= e(trim($g['title'] . ' – ' . $g['caption'], ' –')) ?>">
          <?php if ($g['type'] === 'video'): ?>
            <video src="<?= e($g['file']) ?>#t=0.5" muted playsinline preload="metadata"></video>
            <span class="play"><?= icon('play', 18) ?></span>
          <?php else: ?>
            <img src="<?= e($g['file']) ?>" alt="<?= e($g['title'] ?: 'Réalisation GymRénov') ?>" loading="lazy">
          <?php endif; ?>
          <?php if ($g['title'] || $g['caption']): ?><span class="cap"><?= e($g['title']) ?><?php if ($g['caption']): ?><small><?= e($g['caption']) ?></small><?php endif; ?></span><?php endif; ?>
        </button>
      <?php endforeach; ?>
    </div>
  </div>
</section>

<section class="sec" id="espace">
  <div class="wrap portal">
    <div class="reveal">
      <p class="kicker">Espace client</p>
      <h2 style="font-size:clamp(36px,4.6vw,58px);font-weight:800">Votre parc, <em style="font-style:normal;color:var(--brand2)">en temps réel.</em></h2>
      <p class="muted" style="font-size:18px;margin-top:16px"><?= e(setting('portal_pitch')) ?></p>
      <ul class="feat">
        <li><span class="fi"><?= icon('calendar') ?></span><div><b>Planning interactif</b><span>Vos prochaines interventions, et la possibilité de demander un changement de date ou de prestation.</span></div></li>
        <li><span class="fi"><?= icon('history') ?></span><div><b>Historique et comptes rendus</b><span>Ce qui a été fait, machine par machine, avec les photos.</span></div></li>
        <li><span class="fi"><?= icon('machine') ?></span><div><b>Mon matériel</b><span>Rameurs, SkiErg, vélos : numéros, numéros de série et état des mises à jour.</span></div></li>
      </ul>
      <a class="btn" href="espace/login.php"><?= icon('lock', 18) ?> Accéder à mon espace</a>
    </div>
    <?php if (site_img('img_portal')): ?>
    <div class="reveal"><img class="portal-img" src="<?= e(site_img('img_portal')) ?>" alt="Espace client GymRénov" loading="lazy"></div>
    <?php else: ?>
    <div class="mock reveal" aria-hidden="true">
      <div class="mock-top"><i></i><i></i><i></i></div>
      <div class="mock-cal">
        <?php for ($i = 1; $i <= 28; $i++): $c = in_array($i, [3, 17]) ? 'd' : (in_array($i, [10, 24]) ? 'e' : ''); ?>
          <span class="<?= $c ?><?= $i === 19 ? ' t' : '' ?>"><?= $i ?></span>
        <?php endfor; ?>
      </div>
      <div class="mock-row">
        <?= lcd('Prochaine', 'J-7') ?>
        <?= lcd('Machines', '18') ?>
        <?= lcd('À jour', '18/18') ?>
      </div>
    </div>
    <?php endif; ?>
  </div>
</section>

<section class="sec alt" id="contact">
  <div class="wrap">
    <div class="sec-h reveal">
      <p class="kicker">Devis gratuit</p>
      <h2>Parlons de <em>votre box.</em></h2>
      <p>Dites-nous combien de machines vous avez, on vous répond rapidement.</p>
    </div>
    <div class="contact">
      <div class="cinfo reveal">
        <?php if (site_img('img_contact')): ?><img class="contact-img" src="<?= e(site_img('img_contact')) ?>" alt="GymRénov" loading="lazy"><?php endif; ?>
        <a class="cline" href="tel:<?= e($tel) ?>"><span class="fi"><?= icon('phone', 22) ?></span><div><small>Téléphone</small><b><?= e($phone) ?></b></div></a>
        <a class="cline" href="mailto:<?= e($mail) ?>"><span class="fi"><?= icon('mail', 22) ?></span><div><small>E-mail</small><b style="font-size:20px"><?= e($mail) ?></b></div></a>
        <div class="cline"><span class="fi"><?= icon('pin', 22) ?></span><div><small>Zone d’intervention</small><b style="font-size:18px"><?= e(setting('zone')) ?></b></div></div>
      </div>
      <form class="card reveal" method="post" action="#contact">
        <?= csrf_field() ?><input type="hidden" name="contact" value="1">
        <?php if ($sent): ?><div class="flash flash-ok">Merci, votre message a bien été envoyé. Nous revenons vers vous très vite.</div><?php endif; ?>
        <?php if ($err): ?><div class="flash flash-err"><?= e($err) ?></div><?php endif; ?>
        <div class="grid g2">
          <div class="field"><label class="f" for="c-name">Nom *</label><input id="c-name" type="text" name="name" required autocomplete="name"></div>
          <div class="field"><label class="f" for="c-co">Box / salle</label><input id="c-co" type="text" name="company" autocomplete="organization"></div>
        </div>
        <div class="grid g2">
          <div class="field"><label class="f" for="c-mail">E-mail</label><input id="c-mail" type="email" name="email" autocomplete="email"></div>
          <div class="field"><label class="f" for="c-tel">Téléphone</label><input id="c-tel" type="tel" name="phone" autocomplete="tel"></div>
        </div>
        <div class="field"><label class="f" for="c-body">Votre message *</label><textarea id="c-body" name="body" rows="5" required placeholder="Ex. : 6 rameurs Concept2, 4 SkiErg et 8 Echo Bike, entretien tous les mois."></textarea></div>
        <input class="hp" type="text" name="website" tabindex="-1" autocomplete="off" aria-hidden="true">
        <button class="btn block" type="submit">Envoyer ma demande</button>
      </form>
    </div>
  </div>
</section>

<footer class="foot">
  <div class="wrap">
    <img src="<?= e(site_logo()) ?>" alt="GymRénov" width="140" height="35" style="object-fit:contain">
    <span><?= e(setting('footer_text')) ?> · <?= e(setting('brands')) ?></span>
    <span><a href="espace/login.php">Espace client</a> · <a href="admin/login.php">Administration</a><?php if (setting('legal_text')): ?> · <a href="#" data-open="legal">Mentions légales</a><?php endif; ?> · © <?= date('Y') ?> GymRénov</span>
  </div>
</footer>

<dialog id="lightbox" class="lightbox">
  <button class="dlg-x" type="button" data-close aria-label="Fermer">×</button>
  <div class="lb-media"></div>
  <p class="lb-cap"></p>
</dialog>
<?php if (setting('legal_text')): ?>
<dialog id="legal"><div class="dlg-h"><h2>Mentions légales</h2><button class="dlg-x" type="button" data-close aria-label="Fermer">×</button></div><div class="dlg-b prose"><?= e(setting('legal_text')) ?></div></dialog>
<?php endif; ?>
<script src="assets/js/app.js?v=<?= APP_VERSION ?>"></script>
</body>
</html>
