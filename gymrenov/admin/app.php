<?php
/**
 * GymRénov Pro : l'appli Client / Devis / Intervention / Envoi (avec Qonto),
 * intégrée au site. Mêmes rubriques et mêmes calculs que l'appli d'origine,
 * mais tout est enregistré sur le site et relié au planning, au matériel
 * et à l'espace client.
 */
$BASE = '../';
require __DIR__ . '/../inc/bootstrap.php';
require __DIR__ . '/../inc/qonto.php';
require_admin();
if (in_array(get('theme'), ['dark', 'light'], true)) {
    setcookie('gr_theme', get('theme'), ['expires' => time() + 31536000, 'path' => '/', 'samesite' => 'Lax']);
    $_COOKIE['gr_theme'] = get('theme');
}
$theme = ($_COOKIE['gr_theme'] ?? 'dark') === 'light' ? 'light' : 'dark';
$start = [
    'c' => ctype_digit(get('c')) ? get('c') : '',
    'i' => ctype_digit(get('i')) ? get('i') : '',
    'step' => in_array(get('step'), ['client', 'devis', 'inter', 'envoi'], true) ? get('step') : '',
];
header('Cache-Control: no-store');
?>
<!DOCTYPE html>
<html lang="fr" data-theme="<?= e($theme) ?>">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>GymRénov Pro – Devis, intervention et Qonto</title>
<meta name="theme-color" content="#161719">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<meta name="apple-mobile-web-app-title" content="GymRénov Pro">
<link rel="manifest" href="manifest.webmanifest">
<link rel="icon" href="../assets/img/favicon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="../assets/img/icon-180.png">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Barlow:wght@400;500;600&family=Barlow+Condensed:wght@500;600;700;800&family=JetBrains+Mono:wght@600;700&display=swap" rel="stylesheet">
<style>
:root{
  --bg:#F4F4F2; --surface:#FFFFFF; --ink:#1F2023; --muted:#5E6267; --line:#E1E1DC;
  --brand:#E4501B; --brand-ink:#FFFFFF; --chip:#FBEAE2; --field:#FAFAF8;
  --ok:#1F7A3D; --okbg:#E3F2E7; --surv:#9A6400; --survbg:#FBF0D9; --rep:#B4231B; --repbg:#FBE3E1;
  --lcd:#C7D0C0; --lcd-ink:#1A1D19; --bezel:#1B1C1E;
  color-scheme: light; box-sizing:border-box;
  padding-top:env(safe-area-inset-top,0px); padding-bottom:env(safe-area-inset-bottom,0px);
}
@media (prefers-color-scheme: dark){
  :root:not([data-theme="light"]){
    --bg:#161719; --surface:#212225; --ink:#EFEFEC; --muted:#A2A5AA; --line:#35373B;
    --brand:#F2672F; --brand-ink:#FFFFFF; --chip:#3A2820; --field:#1B1C1F;
    --ok:#6FD08F; --okbg:#1E3326; --surv:#F0C062; --survbg:#3A3020; --rep:#FF8A80; --repbg:#3D2321;
    --lcd:#AEB8A7; --lcd-ink:#121411; --bezel:#0E0F10; color-scheme: dark;
  }
}
:root[data-theme="dark"]{
  --bg:#161719; --surface:#212225; --ink:#EFEFEC; --muted:#A2A5AA; --line:#35373B;
  --brand:#F2672F; --brand-ink:#FFFFFF; --chip:#3A2820; --field:#1B1C1F;
  --ok:#6FD08F; --okbg:#1E3326; --surv:#F0C062; --survbg:#3A3020; --rep:#FF8A80; --repbg:#3D2321;
  --lcd:#AEB8A7; --lcd-ink:#121411; --bezel:#0E0F10; color-scheme: dark;
}
*,*::before,*::after{box-sizing:inherit}
html{scroll-padding-top:env(safe-area-inset-top,0px)}
html,body{overflow-x:hidden}
input,select,textarea{min-width:0;max-width:100%}
input[type=date],input[type=month]{-webkit-appearance:none;appearance:none;min-height:44px;display:block}
body{margin:0;background:var(--bg);color:var(--ink);font-family:"Barlow",system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;font-size:16px;line-height:1.45;-webkit-font-smoothing:antialiased}
.wrap{max-width:720px;margin:0 auto;padding:16px 16px 150px}
header.top{display:flex;align-items:flex-end;justify-content:space-between;gap:12px;padding:8px 0 14px}
.brand{font-family:"Barlow Condensed","Arial Narrow",sans-serif;font-weight:700;font-size:34px;line-height:1}
.brand span{color:var(--brand)}
.qstat{font-size:13px;color:var(--muted);text-align:right}
.qstat b{color:var(--ink);font-weight:600}
nav.steps{display:grid;grid-template-columns:repeat(4,1fr);border-bottom:3px solid var(--brand);margin-bottom:6px}
nav.steps button{appearance:none;border:0;background:transparent;color:var(--muted);font:600 15px "Barlow",sans-serif;padding:10px 2px 9px;cursor:pointer;border-bottom:3px solid transparent;margin-bottom:-3px;display:flex;flex-direction:column;align-items:center;gap:1px}
nav.steps button small{font:500 11px "Barlow",sans-serif;opacity:.8}
nav.steps button[aria-current="step"]{color:var(--ink);border-bottom-color:var(--ink)}
section.view{display:none} section.view.on{display:block}
h2{font-family:"Barlow Condensed","Arial Narrow",sans-serif;font-weight:600;font-size:24px;margin:24px 0 10px;line-height:1.1}
.card{background:var(--surface);border:1px solid var(--line);border-radius:14px;padding:16px}
.card + .card{margin-top:12px}
.grid2{display:grid;grid-template-columns:1fr 1fr;gap:12px}
.grid3{display:grid;grid-template-columns:2fr 1fr 2fr;gap:12px}
@media (max-width:520px){.grid2,.grid3{grid-template-columns:1fr}}
label.f{display:block;font-size:14px;color:var(--muted);margin-bottom:4px}
input[type=text],input[type=number],input[type=date],input[type=email],input[type=search],select,textarea{width:100%;font:16px "Barlow",sans-serif;color:var(--ink);background:var(--field);border:1px solid var(--line);border-radius:10px;padding:10px 12px}
textarea{resize:vertical;min-height:56px}
input:focus-visible,select:focus-visible,textarea:focus-visible,button:focus-visible,a:focus-visible{outline:3px solid var(--brand);outline-offset:2px}
.field{margin-bottom:12px}
.seg{display:grid;grid-template-columns:1fr 1fr;gap:6px;background:var(--field);border:1px solid var(--line);border-radius:12px;padding:4px}
.seg.three{grid-template-columns:1fr 1fr 1fr}
.seg button{appearance:none;border:0;background:transparent;color:var(--ink);font:600 15px "Barlow",sans-serif;padding:10px 6px;border-radius:9px;cursor:pointer}
.seg button[aria-pressed="true"]{background:var(--brand);color:var(--brand-ink)}
.seg button[data-etat="ok"][aria-pressed="true"]{background:var(--okbg);color:var(--ok);box-shadow:inset 0 0 0 2px var(--ok)}
.seg button[data-etat="surv"][aria-pressed="true"]{background:var(--survbg);color:var(--surv);box-shadow:inset 0 0 0 2px var(--surv)}
.seg button[data-etat="rep"][aria-pressed="true"]{background:var(--repbg);color:var(--rep);box-shadow:inset 0 0 0 2px var(--rep)}
.hint{color:var(--muted);font-size:14px;margin:8px 2px 0}
.btn{appearance:none;border:0;background:var(--brand);color:var(--brand-ink);font:600 16px "Barlow",sans-serif;padding:12px 16px;border-radius:10px;cursor:pointer;min-height:44px}
.btn.full{width:100%;margin-top:12px}
.btn[disabled]{opacity:.45;cursor:not-allowed}
.ghost{appearance:none;background:transparent;border:1px solid var(--line);color:var(--ink);font:500 15px "Barlow",sans-serif;padding:10px 14px;border-radius:10px;cursor:pointer;min-height:44px}
.ghost.full{width:100%;margin-top:10px}
.ghost[disabled]{opacity:.45;cursor:not-allowed}
.msg{font-size:14px;margin:10px 0 0;min-height:1em}
.msg.err{color:var(--rep)} .msg.good{color:var(--ok)}
.searchrow{display:grid;grid-template-columns:1fr auto;gap:8px}
.results{margin-top:10px}
.res{display:flex;justify-content:space-between;align-items:center;gap:10px;width:100%;appearance:none;background:var(--field);border:1px solid var(--line);border-radius:10px;padding:10px 12px;margin-top:6px;color:var(--ink);font:500 15px "Barlow",sans-serif;text-align:left;cursor:pointer}
.res small{color:var(--muted);font-size:13px}
.linked{display:flex;justify-content:space-between;align-items:center;gap:10px;background:var(--okbg);color:var(--ok);border-radius:10px;padding:10px 12px;font-weight:600}
.linked button{appearance:none;border:0;background:none;color:var(--ok);font:600 14px "Barlow",sans-serif;text-decoration:underline;cursor:pointer}
.fam{font-family:"Barlow Condensed","Arial Narrow",sans-serif;font-weight:600;font-size:17px;color:var(--brand);margin:18px 0 4px}
.fam:first-child{margin-top:0}
.row{display:flex;align-items:center;justify-content:space-between;gap:10px;padding:10px 0;border-top:1px solid var(--line)}
.fam + .row{border-top:0}
.row .nm{font-weight:500}
.row .pr{color:var(--muted);font-size:14px}
.step{display:flex;align-items:center;gap:4px;flex:none}
.step button{width:40px;height:40px;border-radius:10px;border:1px solid var(--line);background:var(--field);color:var(--ink);font:600 20px "Barlow",sans-serif;cursor:pointer;line-height:1}
.step input{width:52px;text-align:center;padding:8px 4px;font-weight:600}
.step output{min-width:30px;text-align:center;font-weight:600}
.row.on .step input{border-color:var(--brand)}
.check{display:flex;gap:10px;align-items:flex-start;cursor:pointer}
.check input{width:22px;height:22px;accent-color:var(--brand);margin-top:1px;flex:none}
.muted{color:var(--muted)}
table.rc{width:100%;border-collapse:collapse;font-size:15px}
table.rc td{padding:8px 0;border-top:1px solid var(--line);vertical-align:top}
table.rc td.n{text-align:right;white-space:nowrap;padding-left:12px;font-variant-numeric:tabular-nums}
table.rc tr.minus td{color:var(--brand)}
table.rc tr.tot td{font-weight:600;border-top:2px solid var(--ink)}
.tblwrap{overflow-x:auto}
.empty{color:var(--muted);text-align:center;padding:20px 10px;border:1.5px dashed var(--line);border-radius:14px}
.addrow{display:grid;grid-template-columns:1fr auto auto;gap:8px;align-items:end}
@media (max-width:520px){.addrow{grid-template-columns:1fr auto}.addrow .btn{grid-column:1 / -1}}
.machine{background:var(--surface);border:1px solid var(--line);border-left:5px solid var(--line);border-radius:14px;padding:14px 14px 16px;margin-top:12px}
.machine.e-ok{border-left-color:var(--ok)} .machine.e-surv{border-left-color:var(--surv)} .machine.e-rep{border-left-color:var(--rep)}
.mhead{display:flex;gap:8px;align-items:flex-start;justify-content:space-between}
.mname{font-family:"Barlow Condensed","Arial Narrow",sans-serif;font-weight:600;font-size:20px;line-height:1.15}
.mfam{color:var(--muted);font-size:13px}
.del{appearance:none;border:1px solid var(--line);background:transparent;color:var(--muted);width:36px;height:36px;border-radius:9px;font-size:20px;cursor:pointer;flex:none}
.tasks{display:flex;flex-wrap:wrap;gap:6px;margin:6px 0 4px}
.task{appearance:none;border:1px solid var(--line);background:var(--field);color:var(--ink);font:500 14px "Barlow",sans-serif;padding:8px 11px;border-radius:999px;cursor:pointer;text-align:left}
.task[aria-pressed="true"]{background:var(--chip);border-color:var(--brand)}
.task[aria-pressed="true"]::before{content:"✓ ";color:var(--brand);font-weight:700}
.tline{display:flex;justify-content:space-between;align-items:center;margin-top:12px}
.tline .lbl,.sub{font-size:14px;color:var(--muted)}
.sub{margin:12px 0 6px}
.linkbtn{appearance:none;border:0;background:none;color:var(--brand);font:600 14px "Barlow",sans-serif;cursor:pointer;padding:4px 0}
.photos{display:flex;flex-wrap:wrap;gap:8px;margin-top:8px}
.ph{position:relative;width:84px;height:84px;border-radius:10px;overflow:hidden;border:1px solid var(--line)}
.ph img{width:100%;height:100%;object-fit:cover;display:block}
.ph button{position:absolute;top:3px;right:3px;width:26px;height:26px;border-radius:50%;border:0;background:rgba(0,0,0,.6);color:#fff;font-size:15px;cursor:pointer}
.phadd{width:84px;height:84px;border-radius:10px;border:1.5px dashed var(--line);background:var(--field);color:var(--muted);font:500 13px "Barlow",sans-serif;cursor:pointer;display:flex;align-items:center;justify-content:center;text-align:center;padding:4px}
.jl{display:grid;grid-template-columns:1fr 64px 84px 36px;gap:6px;align-items:center;padding:6px 0;border-top:1px solid var(--line)}
.jl:first-child{border-top:0}
.jl input{padding:8px 8px;font-size:15px}
.jl .jh{font-size:12px;color:var(--muted)}
.bx{display:grid;grid-template-columns:auto 1fr;gap:4px 10px;align-items:start;padding:10px 0;border-top:1px solid var(--line)}
.bx:first-child{border-top:0}
.bx input[type=checkbox]{width:22px;height:22px;accent-color:var(--brand);margin-top:2px}
.bx .bl{font-weight:500}
.bx .bf{grid-column:2;display:flex;flex-wrap:wrap;gap:8px;align-items:center;font-size:14px;color:var(--muted)}
.bx .bf input{width:84px;padding:7px 8px;font-size:15px}
.bx .bt{margin-left:auto;color:var(--ink);font-weight:600;font-variant-numeric:tabular-nums}
.qbox{border:1.5px solid var(--line);border-radius:12px;padding:12px;margin-top:12px}
.qbox h3{margin:0 0 4px;font:600 16px "Barlow",sans-serif}
.qbox p{margin:0;font-size:14px;color:var(--muted)}
.done{background:var(--okbg);color:var(--ok);border-radius:10px;padding:10px 12px;font-size:15px;margin-top:10px}
.done a{color:var(--ok);font-weight:600}
ol.how{margin:6px 0 0;padding-left:20px;font-size:15px}
ol.how li{margin:4px 0}
.bar{position:fixed;left:0;right:0;bottom:0;padding:10px 12px calc(10px + env(safe-area-inset-bottom,0px));background:var(--bezel);z-index:20}
.bar-in{max-width:720px;margin:0 auto;display:flex;align-items:center;gap:10px}
.lcd{flex:1;background:var(--lcd);color:var(--lcd-ink);border-radius:8px;padding:6px 12px;display:flex;justify-content:space-between;align-items:center;gap:8px;box-shadow:inset 0 2px 6px rgba(0,0,0,.28);min-width:0}
.lcd .lbl{font:500 12px "Barlow",sans-serif;line-height:1.2}
.lcd .big{font:700 28px "Barlow Condensed","Arial Narrow",sans-serif;font-variant-numeric:tabular-nums;line-height:1.05;white-space:nowrap}
.lcd .st{font:500 13px "Barlow",sans-serif;text-align:right;line-height:1.3;white-space:nowrap}
.bar .go{appearance:none;border:0;background:var(--brand);color:#fff;font:600 15px "Barlow",sans-serif;padding:14px 16px;border-radius:10px;cursor:pointer;flex:none}
dialog.cf{border:0;border-radius:16px;padding:20px;max-width:360px;width:calc(100% - 32px);background:var(--surface);color:var(--ink);box-shadow:0 10px 40px rgba(0,0,0,.35)}
dialog.cf::backdrop{background:rgba(0,0,0,.45)}
dialog.cf p{margin:0 0 16px;font-size:16px;line-height:1.4}
dialog.cf .cfb{display:grid;grid-template-columns:1fr 1fr;gap:10px}
#clList .res[aria-current="true"]{border-color:var(--brand);box-shadow:inset 0 0 0 1px var(--brand)}
#clList .res:first-child{margin-top:0}
details.h{border-top:1px solid var(--line);padding:10px 0}
details.h:first-child{border-top:0;padding-top:0}
details.h summary{cursor:pointer;list-style:none;display:grid;grid-template-columns:auto 1fr auto;gap:8px;align-items:baseline}
details.h summary::-webkit-details-marker{display:none}
details.h .bd{font:600 12px "Barlow",sans-serif;padding:2px 8px;border-radius:999px;background:var(--chip);color:var(--ink);white-space:nowrap}
details.h .ht{font-weight:500}
details.h .hd{font-size:13px;color:var(--muted);white-space:nowrap}
details.h ul{margin:8px 0 0;padding-left:18px;font-size:14px}
details.h li{margin:2px 0}
.toplinks{display:flex;gap:14px;flex-wrap:wrap;font-size:14px;margin:-6px 0 10px}
.toplinks a{color:var(--muted);text-decoration:none}
.toplinks a:hover{color:var(--brand)}
.pill{display:inline-block;font:600 12px "Barlow",sans-serif;padding:2px 8px;border-radius:999px;background:var(--chip);color:var(--ink)}
.portal{font-size:14px;color:var(--muted);margin-top:10px}
.portal a{color:var(--brand)}
/* ---------- Habillage « site GymRénov » (mode sombre) ---------- */
:root[data-theme="dark"]{
  --bg:#0B0C0E; --surface:rgba(22,24,27,.86); --ink:#F1F1EE; --muted:#9EA2A8; --line:#2A2D32;
  --brand:#E4501B; --chip:rgba(228,80,27,.16); --field:#111215; --bezel:rgba(11,12,14,.92);
  --ok:#5BD08A; --okbg:rgba(91,208,138,.12); --surv:#F0C062; --survbg:rgba(240,192,98,.13); --rep:#FF7B72; --repbg:rgba(255,123,114,.13);
  --lcd:#C7D0C0; --lcd-ink:#161915; --glow:rgba(228,80,27,.45);
}
:root[data-theme="dark"] body{background:var(--bg)}
:root[data-theme="dark"] body::before{content:"";position:fixed;inset:0;pointer-events:none;z-index:-1;
  background:radial-gradient(900px 500px at 85% -10%,rgba(228,80,27,.14),transparent 60%),radial-gradient(700px 500px at -10% 110%,rgba(228,80,27,.07),transparent 60%),
  linear-gradient(rgba(255,255,255,.025) 1px,transparent 1px) 0 0/44px 44px,linear-gradient(90deg,rgba(255,255,255,.025) 1px,transparent 1px) 0 0/44px 44px;
  -webkit-mask-image:linear-gradient(180deg,#000,rgba(0,0,0,.6));mask-image:linear-gradient(180deg,#000,rgba(0,0,0,.6))}
:root[data-theme="dark"] .brand{font-weight:800;letter-spacing:.3px;text-shadow:0 0 28px rgba(228,80,27,.25)}
:root[data-theme="dark"] .brand span{background:linear-gradient(180deg,#FF6A2E,#E4501B);-webkit-background-clip:text;background-clip:text;color:transparent}
:root[data-theme="dark"] .card,:root[data-theme="dark"] .machine{backdrop-filter:blur(10px);-webkit-backdrop-filter:blur(10px);box-shadow:0 20px 50px -24px rgba(0,0,0,.8),inset 0 1px 0 rgba(255,255,255,.03)}
:root[data-theme="dark"] h2{font-weight:700;letter-spacing:.3px;text-transform:uppercase;font-size:21px;display:flex;align-items:center;gap:10px}
:root[data-theme="dark"] h2::before{content:"";width:4px;height:18px;border-radius:2px;background:linear-gradient(180deg,#FF6A2E,#E4501B);box-shadow:0 0 12px var(--glow)}
:root[data-theme="dark"] nav.steps{border-bottom:1px solid var(--line);gap:6px;padding-bottom:8px}
:root[data-theme="dark"] nav.steps button{border:1px solid transparent;border-radius:12px;margin:0;padding:10px 2px}
:root[data-theme="dark"] nav.steps button[aria-current="step"]{color:#fff;background:linear-gradient(180deg,rgba(255,106,46,.22),rgba(228,80,27,.10));border-color:rgba(228,80,27,.55);box-shadow:0 8px 24px -12px var(--glow)}
:root[data-theme="dark"] .btn,:root[data-theme="dark"] .bar .go,:root[data-theme="dark"] .seg button[aria-pressed="true"]:not([data-etat]){background:linear-gradient(180deg,#FF6A2E,#E4501B);box-shadow:0 8px 24px -10px var(--glow),inset 0 1px 0 rgba(255,255,255,.2)}
:root[data-theme="dark"] .btn:not([disabled]):hover,:root[data-theme="dark"] .bar .go:hover{transform:translateY(-1px)}
:root[data-theme="dark"] .ghost{background:rgba(255,255,255,.03);border-color:#363A40}
:root[data-theme="dark"] .ghost:not([disabled]):hover,:root[data-theme="dark"] .res:hover{border-color:var(--brand);background:rgba(228,80,27,.10)}
:root[data-theme="dark"] .seg{background:#111215;border-color:#363A40}
:root[data-theme="dark"] .task[aria-pressed="true"]{box-shadow:0 0 0 1px var(--brand),0 6px 18px -10px var(--glow)}
:root[data-theme="dark"] input:focus,:root[data-theme="dark"] select:focus,:root[data-theme="dark"] textarea:focus{border-color:var(--brand);box-shadow:0 0 0 3px rgba(228,80,27,.18);outline:none}
:root[data-theme="dark"] .bar{backdrop-filter:blur(14px);-webkit-backdrop-filter:blur(14px);border-top:1px solid var(--line)}
:root[data-theme="dark"] .lcd{box-shadow:inset 0 2px 8px rgba(0,0,0,.35),0 0 30px -12px rgba(199,208,192,.5)}
.lcd .big{font-family:"JetBrains Mono",ui-monospace,monospace!important;letter-spacing:-1px;font-size:26px!important}
:root[data-theme="dark"] .machine.e-ok{border-left-color:var(--ok)} :root[data-theme="dark"] .machine.e-surv{border-left-color:var(--surv)} :root[data-theme="dark"] .machine.e-rep{border-left-color:var(--rep)}
</style>
</head>
<body>
<div class="wrap">
  <header class="top">
    <div class="brand">Gym<span>Rénov</span></div>
    <div class="qstat" id="qstat">Qonto : vérification…</div>
  </header>
  <div class="toplinks"><a href="index.php">← Administration</a><a href="planning.php">Planning</a><a href="clients.php">Clients</a><a href="qonto.php">Réglages Qonto</a><a href="?theme=<?= $theme === 'dark' ? 'light' : 'dark' ?>"><?= $theme === 'dark' ? 'Mode clair' : 'Mode sombre' ?></a></div>
  <nav class="steps" aria-label="Étapes">
    <button type="button" data-go="client">Client<small id="nClient">à remplir</small></button>
    <button type="button" data-go="devis">Devis<small id="nDevis">0 ergo</small></button>
    <button type="button" data-go="inter">Intervention<small id="nInter">0 fiche</small></button>
    <button type="button" data-go="envoi">Envoi<small id="nEnvoi">PDF, Qonto</small></button>
  </nav>

  <!-- CLIENT -->
  <section class="view" id="v-client">
    <h2>Mes clients</h2>
    <div class="card">
      <div id="clList"></div>
      <button type="button" class="btn full" id="clNew">+ Nouveau client</button>
      <p class="hint" id="syncState">Chargement des fiches…</p>
      <input type="search" id="clFilter" placeholder="Filtrer les clients…" style="margin-top:10px" hidden>
    </div>
    <h2>Client</h2>
    <div class="card" id="qCard">
      <label class="f" for="qSearch">Chercher un client existant dans Qonto</label>
      <div class="searchrow"><input type="search" id="qSearch" placeholder="Nom du client, ex. Portus"><button type="button" class="btn" id="qSearchBtn">Chercher</button></div>
      <div class="results" id="qResults"></div>
      <div id="qLinked"></div>
      <p class="msg" id="qMsg" role="status"></p>
    </div>
    <div class="card">
      <div class="seg" role="group" aria-label="Type de client">
        <button type="button" data-type="pro">Professionnel</button>
        <button type="button" data-type="part">Particulier</button>
      </div>
      <div style="height:14px"></div>
      <div id="proFields">
        <div class="grid2">
          <div class="field"><label class="f" for="c_nom">Nom de la structure</label><input type="text" id="c_nom" autocomplete="off"></div>
          <div class="field"><label class="f" for="c_siren">SIREN (facultatif)</label><input type="text" id="c_siren" inputmode="numeric" autocomplete="off"></div>
        </div>
        <div class="field"><label class="f" for="c_contact">À l’attention de</label><input type="text" id="c_contact" autocomplete="off"></div>
      </div>
      <div id="partFields" class="grid2">
        <div class="field"><label class="f" for="c_prenom">Prénom</label><input type="text" id="c_prenom" autocomplete="off"></div>
        <div class="field"><label class="f" for="c_nomf">Nom</label><input type="text" id="c_nomf" autocomplete="off"></div>
      </div>
      <div class="field"><label class="f" for="c_rue">Adresse</label><input type="text" id="c_rue" autocomplete="off"></div>
      <div class="grid3">
        <div class="field"><label class="f" for="c_cp">Code postal</label><input type="text" id="c_cp" inputmode="numeric" autocomplete="off"></div>
        <div class="field" style="grid-column:span 2"><label class="f" for="c_ville">Ville</label><input type="text" id="c_ville" autocomplete="off"></div>
      </div>
      <div class="grid2">
        <div class="field"><label class="f" for="c_email">E-mail</label><input type="email" id="c_email" autocomplete="off"></div>
        <div class="field"><label class="f" for="c_tel">Téléphone</label><input type="text" id="c_tel" inputmode="tel" autocomplete="off"></div>
      </div>
      <button type="button" class="ghost full" id="qCreateClient">Enregistrer ce client dans Qonto</button>
      <p class="msg" id="qcMsg" role="status"></p>
      <p class="portal" id="portalInfo"></p>
    </div>
    <h2>Historique du client</h2>
    <div class="card"><div id="histList"></div></div>
    <button type="button" class="linkbtn" id="clDel" style="color:var(--rep);margin-top:16px">Supprimer la fiche de ce client</button>
  </section>

  <!-- DEVIS -->
  <section class="view" id="v-devis">
    <h2>Offre</h2>
    <div class="card">
      <div class="seg three" role="group" aria-label="Offre">
        <button type="button" data-offer="mensuel">Mensuel</button>
        <button type="button" data-offer="ergo">Pack ergo</button>
        <button type="button" data-offer="jours">Pack jours</button>
      </div>
      <p class="hint" id="offerHint"></p>
    </div>
    <div id="blkMensuel">
      <h2>Abonnement mensuel</h2>
      <div class="card">
        <div class="grid2">
          <div class="field"><label class="f" for="m_prix">Forfait par mois, HT (€)</label><input type="number" id="m_prix" min="0" step="1" inputmode="decimal"></div>
          <div class="field"><label class="f" for="m_mois">Engagement (mois)</label><input type="number" id="m_mois" min="1" step="1" inputmode="numeric"></div>
        </div>
        <div class="grid2">
          <div class="field"><label class="f" for="m_inclus">Ergos inclus dans le forfait</label><input type="number" id="m_inclus" min="0" step="1" inputmode="numeric"></div>
          <div class="field"><label class="f" for="m_extra">Par ergo en plus, HT par mois (€)</label><input type="number" id="m_extra" min="0" step="0.5" inputmode="decimal"></div>
        </div>
        <div class="sub" style="margin-top:4px">Compris chaque mois</div>
        <div id="m_list"></div>
        <div class="field" style="margin-top:10px"><label class="f" for="m_note">Autres prestations comprises (texte libre)</label><textarea id="m_note" rows="2" placeholder="Ex. : nettoyage des vestiaires une fois par mois"></textarea></div>
      </div>
    </div>
    <div id="blkFormule">
      <h2>Formule</h2>
      <div class="card">
        <div class="seg" role="group" aria-label="Formule">
          <button type="button" data-formula="net">Nettoyage</button>
          <button type="button" data-formula="ent">Entretien complet</button>
        </div>
        <p class="hint" id="formulaHint"></p>
      </div>
    </div>
    <div id="blkMachines">
      <h2 id="machinesTitle">Machines</h2>
      <div class="card" id="machines"></div>
    </div>
    <div id="blkJours">
      <h2>Pack jours</h2>
      <div class="card">
        <div class="grid2">
          <div class="field"><label class="f" for="j_jours">Nombre de jours sur place</label><input type="number" id="j_jours" min="0" step="0.5" inputmode="decimal"></div>
          <div class="field"><label class="f" for="j_prixj">Prix d’une journée, HT (€)</label><input type="number" id="j_prixj" min="0" step="1" inputmode="decimal" placeholder="À définir"></div>
        </div>
        <div class="sub" style="margin-top:4px">Matériel à traiter (facultatif)</div>
        <div id="j_lines"></div>
        <div class="addrow" style="margin-top:10px">
          <div><label class="f" for="j_cat">Ajouter</label><select id="j_cat"></select></div>
          <div></div>
          <button type="button" class="btn" id="j_add">Ajouter</button>
        </div>
      </div>
    </div>
    <h2>Entretien de la box</h2>
    <div class="card">
      <p class="hint" style="margin-top:0" id="boxHint"></p>
      <div id="boxList"></div>
      <button type="button" class="ghost full" id="boxAll">Nettoyage complet de la box (tout cocher)</button>
    </div>
    <h2>Lignes personnalisées</h2>
    <div class="card">
      <p class="hint" style="margin-top:0">Écris ce que tu veux, avec ta quantité et ton prix HT. Prix à 0 = « inclus ». Le × retire la ligne.</p>
      <div id="c_lines"></div>
      <button type="button" class="ghost full" id="c_add">+ Ajouter une ligne</button>
    </div>
    <h2>Déplacement et options</h2>
    <div class="card">
      <div class="grid2">
        <div class="field"><label class="f" for="km">Distance depuis ton point de départ (km, aller)</label><input type="number" id="km" min="0" step="1" inputmode="numeric" placeholder="0"></div>
        <div class="field"><label class="f" for="d_num">N° de devis</label><input type="text" id="d_num"></div>
      </div>
      <div class="field"><label class="f" for="d_date">Date du devis</label><input type="date" id="d_date"></div>
      <label class="check" id="contratBox"><input type="checkbox" id="contrat"><span>Contrat d’entretien 12 mois<br><span class="muted" style="font-size:14px">−5 % en plus de la remise volume</span></span></label>
      <div class="sub" style="margin-top:16px">Remise commerciale</div>
      <div class="grid2">
        <div class="seg" role="group" aria-label="Type de remise"><button type="button" data-rem="pct">En %</button><button type="button" data-rem="eur">En € HT</button></div>
        <input type="number" id="remVal" min="0" step="0.5" inputmode="decimal" placeholder="0" aria-label="Montant de la remise">
      </div>
      <p class="hint" id="remHint">S’applique au total du devis, déplacement compris.</p>
      <div class="field" style="margin-top:16px"><label class="f" for="travelHT">Prix du déplacement HT à la main (vide = calcul automatique, 0 = offert)</label><input type="number" id="travelHT" min="0" step="0.5" inputmode="decimal" placeholder="Automatique"></div>
      <label class="check" id="autoDiscBox"><input type="checkbox" id="autoDisc"><span>Remise automatique<br><span class="muted" style="font-size:14px" id="autoDiscHint"></span></span></label>
    </div>
    <h2>Récapitulatif</h2>
    <div class="card"><div class="tblwrap"><table class="rc" id="recap"></table></div></div>
  </section>

  <!-- INTERVENTION -->
  <section class="view" id="v-inter">
    <h2>Intervention</h2>
    <div class="card">
      <div class="grid2">
        <div class="field"><label class="f" for="i_date">Date de l’intervention</label><input type="date" id="i_date"></div>
        <div class="field"><label class="f" for="i_tech">Technicien</label><input type="text" id="i_tech" autocomplete="off"></div>
      </div>
      <div class="field"><label class="f" for="i_plan">Intervention du planning</label><select id="i_plan"></select></div>
      <button type="button" class="btn full" id="fromDevis">Créer les fiches depuis le devis</button>
      <button type="button" class="ghost full" id="fromEquip" style="margin-top:8px">Créer les fiches depuis le matériel du client</button>
      <p class="hint" id="fromDevisHint"></p>
    </div>
    <h2>Ajouter un ergo hors devis</h2>
    <div class="card">
      <div class="addrow">
        <div><label class="f" for="model">Modèle</label><select id="model"></select></div>
        <div><label class="f">Nombre</label><div class="step"><button type="button" id="qMinus" aria-label="Moins">−</button><output id="qOut">1</output><button type="button" id="qPlus" aria-label="Plus">+</button></div></div>
        <button type="button" class="btn" id="addBtn">Ajouter</button>
      </div>
    </div>
    <h2>Fiches par ergo</h2>
    <div id="list"></div>
    <h2>Observations générales</h2>
    <div class="card"><textarea id="i_obs" rows="3" placeholder="Ex. : prévoir le remplacement de 2 sangles le mois prochain."></textarea></div>
    <button type="button" class="btn full" id="interSave" style="margin-top:16px">Enregistrer l’intervention (historique, planning et espace client)</button>
    <p class="msg" id="interMsg" role="status"></p>
  </section>

  <!-- ENVOI -->
  <section class="view" id="v-envoi">
    <h2>Devis</h2>
    <div class="card">
      <div id="envoiResume" class="muted"></div>
      <button type="button" class="ghost full" id="pdfDevis">Télécharger le devis PDF</button>
      <label class="check"><input type="checkbox" id="pubDevis" checked><span>Mettre aussi le PDF dans l’espace client</span></label>
      <div class="qbox">
        <h3>Créer le devis dans Qonto</h3>
        <p id="qQuoteHint">Le client doit d’abord être lié à Qonto (étape Client).</p>
        <button type="button" class="btn full" id="qUpdBtn">Mettre à jour le devis dans Qonto</button>
        <button type="button" class="btn full" id="qQuoteBtn">Créer le devis dans Qonto</button>
        <button type="button" class="ghost full" id="qDelBtn" style="color:var(--rep);border-color:var(--rep)">Supprimer le devis dans Qonto</button>
        <button type="button" class="linkbtn" id="qForgetBtn" style="margin-top:10px">Remettre à zéro le devis dans l’appli</button>
        <div id="qQuoteDone"></div>
        <p class="msg" id="qqMsg" role="status"></p>
      </div>
      <div class="qbox" id="sendBox">
        <h3>Envoyer le devis au client par Qonto</h3>
        <div class="field" style="margin-top:8px"><label class="f" for="s_email">E-mail du client</label><input type="email" id="s_email"></div>
        <label class="check"><input type="checkbox" id="s_copy" checked><span>M’envoyer une copie</span></label>
        <button type="button" class="btn full" id="qSendBtn">Envoyer le devis</button>
        <p class="msg" id="qsMsg" role="status"></p>
      </div>
    </div>
    <h2>Facture</h2>
    <div class="card">
      <p id="factHint" style="margin:0"></p>
      <div class="field" id="factMonthBox" style="margin-top:12px"><label class="f" for="f_month">Mois facturé</label><input type="month" id="f_month"></div>
      <button type="button" class="btn full" id="qInvBtn">Créer la facture dans Qonto</button>
      <div id="factList"></div>
      <p class="msg" id="qiMsg" role="status"></p>
    </div>
    <h2>Rapport d’intervention</h2>
    <div class="card">
      <div id="rapResume" class="muted"></div>
      <button type="button" class="ghost full" id="pdfRapport">Télécharger le rapport PDF</button>
    </div>
    <p class="msg" id="msg" role="status"></p>
    <button type="button" class="ghost full" id="resetBtn" style="margin-top:28px">Nouveau client</button>
  </section>
</div>

<dialog class="cf" id="cfDlg"><p id="cfTxt"></p><div class="cfb"><button type="button" class="ghost" id="cfNo">Annuler</button><button type="button" class="btn" id="cfYes">Confirmer</button></div></dialog>
<div class="bar">
  <div class="bar-in">
    <div class="lcd" aria-live="polite">
      <div><div class="lbl" id="lcdLbl">Total HT</div><div class="big" id="lcdBig">0,00 €</div></div>
      <div class="st" id="lcdSt">0 ergo</div>
    </div>
    <button type="button" class="go" id="nextBtn">Suivant</button>
  </div>
</div>

<script src="../assets/vendor/jspdf.umd.min.js"></script>
<script src="../assets/vendor/jspdf.plugin.autotable.min.js"></script>
<script>
const CSRF = <?= json_encode(csrf_token()) ?>, QONTO_ON = <?= qonto_configured() ? 'true' : 'false' ?>, START = <?= json_encode($start, JSON_UNESCAPED_UNICODE) ?>;
async function api(a, data){
  const r = await fetch('api.php', {method:'POST', headers:{'Content-Type':'application/json', 'X-CSRF':CSRF}, body:JSON.stringify({a, ...(data||{})}), credentials:'same-origin'});
  let j = null; try { j = await r.json(); } catch(e) {}
  if (r.status === 401) { location.href = 'login.php'; throw new Error('Session expirée'); }
  if (!j) throw new Error('Réponse illisible du serveur (' + r.status + ')');
  return j;
}
// ================= Données =================
const MACHINES = [
  {id:'c2row', fam:'Rameur', famP:'Rameurs', name:'Rameur Concept2 (RowErg / anciens)', net:14, ent:19, t:['clean','aspi','rail','trans','strap','bolts','batt','mon']},
  {id:'echorow', fam:'Rameur', famP:'Rameurs', name:'Rameur Rogue Echo Rower', net:16, ent:22, t:['clean','aspi','rail','trans','strap','bolts','batt','mon']},
  {id:'arow', fam:'Rameur', famP:'Rameurs', name:'Rameur AssaultRower', net:16, ent:22, t:['clean','aspi','rail','trans','strap','bolts','batt','mon']},
  {id:'ski', fam:'SkiErg', famP:'SkiErg', name:'SkiErg Concept2', net:15, ent:21, t:['clean','aspi','cable','bolts','batt','mon']},
  {id:'echoski', fam:'SkiErg', famP:'SkiErg', name:'SkiErg Rogue Echo SKI', net:17, ent:24, t:['clean','aspi','cable','bolts','batt','mon']},
  {id:'bike', fam:'Vélo', famP:'Vélos', name:'Vélo Concept2 (BikeErg)', net:13, ent:18, t:['clean','aspi','trans','strap','bolts','batt','mon']},
  {id:'echobike', fam:'Vélo', famP:'Vélos', name:'Vélo Rogue Echo Bike', net:15, ent:20, t:['clean','aspi','trans','strap','bolts','batt','mon']},
  {id:'abike', fam:'Vélo', famP:'Vélos', name:'Vélo AssaultBike', net:15, ent:21, t:['clean','aspi','trans','strap','bolts','batt','mon']},
  {id:'arun', fam:'Tapis', famP:'Autres ergos', name:'Tapis AssaultRunner', net:20, ent:29, t:['clean','belt','bolts','batt','mon']},
  {id:'str', fam:'StrengthErg', famP:'Autres ergos', name:'Concept2 StrengthErg', net:15, ent:22, t:['clean','aspi','cable','bolts','batt','mon']}
];
const TASKS = {
  clean:{l:'Nettoyage et désinfection', meca:false},
  aspi:{l:'Aspiration ventilateur et carter', meca:false},
  rail:{l:'Rail et chariot du siège nettoyés', meca:false},
  belt:{l:'Bande et lattes nettoyées et contrôlées', meca:false},
  trans:{l:'Transmission (chaîne ou courroie) graissée et tendue', meca:true},
  cable:{l:'Câbles et poignées contrôlés', meca:true},
  strap:{l:'Sangles ou pédales contrôlées', meca:true},
  bolts:{l:'Boulons et vis resserrés', meca:true},
  batt:{l:'Piles du moniteur changées', meca:true},
  mon:{l:'Moniteur testé', meca:false}
};
const FORMULAS = {
  net:{label:'Nettoyage', desc:'Dépoussiérage et désinfection complète, aspiration du ventilateur et du carter accessibles, nettoyage poignées, siège et rail, contrôle visuel.'},
  ent:{label:'Entretien complet', desc:'Nettoyage complet + graissage de la chaîne, resserrage des boulons et vis, remplacement des piles du moniteur, tension de chaîne (AssaultBike), contrôle des câbles (SkiErg) et des sangles, fiche d’état avec photos.'}
};
const ETATS = {ok:{l:'Bon état', c:[31,122,61], bg:[227,242,231]}, surv:{l:'À surveiller', c:[154,100,0], bg:[251,240,217]}, rep:{l:'À réparer', c:[180,35,27], bg:[251,227,225]}};
const CONDITIONS = 'Prix valables pour du matériel en état d’usage normal ; un appareil très encrassé ou rouillé est chiffré avant intervention. Non inclus : démontage, pièces et réparation ; pièces facturées au prix fournisseur, sur devis accepté. Devis valable 30 jours.';
const KEY = 'gymrenov-app-v1';
const STEPS = ['client','devis','inter','envoi'];

const today = () => new Date().toISOString().slice(0,10);
const plusDays = (iso, n) => { const d = new Date(iso + 'T12:00:00'); d.setDate(d.getDate()+n); return d.toISOString().slice(0,10); };
function newNum(){ const d=new Date(); const p=n=>String(n).padStart(2,'0'); return `GYR-${d.getFullYear()}-${p(d.getMonth()+1)}${p(d.getDate())}-${p(d.getHours())}${p(d.getMinutes())}`; }
function blank(){ return {
  step:'client',
  client:{type:'pro', nom:'', siren:'', contact:'', prenom:'', nomf:'', rue:'', cp:'', ville:'', email:'', tel:'', qontoId:'', qontoName:''},
  devis:{offer:'mensuel', formula:'ent', qty:{}, contrat:false, km:'', num:newNum(), date:today()},
  inter:{date:today(), tech:'', obs:'', items:[]},
  qonto:{quoteId:'', quoteNumber:'', quoteUrl:'', sentTo:''},
  mensuel:{prix:350, mois:12, inclus:10, extra:15, incl:{passage:false, ergos:false, trim:false, rotation:false, rapport:false}, note:''},
  jours:{jours:1, prixj:'', lines:[]},
  box:{},
  factures:[]
}; }
let S = blank(); S.mensuel.v2 = true;
const newCid = () => 'n' + Date.now().toString(36) + Math.random().toString(36).slice(2,6);
S.cid = newCid();
try { const t = localStorage.getItem('gymrenov-tech'); if (t) S.inter.tech = t; } catch(e) {}
function save(){ if (typeof syncClient === 'function') syncClient(); }
const photos = {};
const $ = id => document.getElementById(id);
function askConfirm(text, yes){
  return new Promise(res => {
    const d = $('cfDlg'); $('cfTxt').textContent = text; $('cfYes').textContent = yes || 'Confirmer';
    const done = v => { $('cfYes').onclick = null; $('cfNo').onclick = null; d.onclose = null; try { d.close(); } catch(e) { d.removeAttribute('open'); } res(v); };
    $('cfYes').onclick = () => done(true); $('cfNo').onclick = () => done(false); d.onclose = () => res(false);
    try { d.showModal(); } catch(e) { d.setAttribute('open', ''); }
  });
}

const model = id => MACHINES.find(m => m.id === id);
const r2 = n => Math.round((n + Number.EPSILON) * 100) / 100;
const fmt = n => new Intl.NumberFormat('fr-FR',{minimumFractionDigits:2,maximumFractionDigits:2}).format(n).replace(/\u202F/g,'\u00A0') + '\u00A0€';
const clientName = () => S.client.type === 'pro' ? S.client.nom.trim() : `${S.client.prenom} ${S.client.nomf}`.trim();
function setMsg(id, text, kind){ const el = $(id); el.textContent = text || ''; el.className = 'msg' + (kind ? ' ' + kind : ''); }

// ================= Calcul du devis =================
function calc(){
  const isPro = S.client.type === 'pro', d = S.devis;
  const lines = MACHINES.filter(m => (d.qty[m.id]||0) > 0).map(m => ({m, q:d.qty[m.id], u:m[d.formula], t:m[d.formula]*d.qty[m.id]}));
  const count = lines.reduce((a,l)=>a+l.q,0), sub = lines.reduce((a,l)=>a+l.t,0);
  const km = Math.max(0, parseFloat(d.km)||0);
  let discounts = [], net = sub, travel = 0, travelLabel = '', travelQuote = false, volPct = 0, ctr = false;
  if (isPro) {
    volPct = S.devis.autoDisc === false ? 0 : count>=20?15:count>=10?10:count>=4?5:0;
    if (volPct) { const x = r2(sub*volPct/100); discounts.push({label:`Remise volume ${count} machines (−${volPct} %)`, v:x}); net -= x; }
    if (d.contrat && count) { ctr = true; const x = r2(net*0.05); discounts.push({label:'Contrat 12 mois (−5 %)', v:x}); net -= x; }
    if (km > 30) { travel = r2((km-30)*2*0.40); travelLabel = `Déplacement : ${Math.round((km-30)*2)} km au-delà de 30 km × 0,40 €`; }
    else if (count >= 4) { travel = 0; travelLabel = 'Déplacement (offert dès 4 machines)'; }
    else { travel = km <= 15 ? 12.5 : 20; travelLabel = km <= 15 ? 'Déplacement zone 1 (0 à 15 km)' : 'Déplacement zone 2 (15 à 30 km)'; }
  } else {
    if (count > 1 && S.devis.autoDisc !== false) { const maxU = Math.max(...lines.map(l=>l.u)); const x = r2((sub-maxU)*0.10); discounts.push({label:'Machines supplémentaires même adresse (−10 %)', v:x}); net -= x; }
    if (km <= 15) { travel = 15/1.2; travelLabel = 'Déplacement zone 1 (0 à 15 km)'; }
    else if (km <= 30) { travel = 25/1.2; travelLabel = 'Déplacement zone 2 (15 à 30 km)'; }
    else if (km <= 60) { travel = 40/1.2; travelLabel = 'Déplacement zone 3 (30 à 60 km)'; }
    else { travel = 0; travelQuote = true; travelLabel = 'Déplacement au-delà de 60 km : sur devis'; }
  }
  const tov = travelOverride();
  if (tov !== null) { travel = isPro ? tov : tov; travelLabel = tov === 0 ? 'Déplacement offert' : 'Déplacement'; travelQuote = false; }
  const ht = count ? r2(net + travel) : 0, tva = r2(ht*0.2);
  return {isPro, lines, count, sub, discounts, travel, travelLabel, travelQuote, volPct, ctr, ht, tva, ttc:r2(ht+tva)};
}

// ================= Navigation =================
function go(step){ S.step = step; save(); renderNav(); window.scrollTo(0,0); }
function renderNav(){
  STEPS.forEach(s => { $('v-'+s).classList.toggle('on', S.step === s); });
  document.querySelectorAll('[data-go]').forEach(b => b.setAttribute('aria-current', b.dataset.go === S.step ? 'step' : 'false'));
  const i = STEPS.indexOf(S.step);
  $('nextBtn').style.display = i < STEPS.length-1 ? '' : 'none';
  $('nextBtn').textContent = i === 0 ? 'Vers le devis' : i === 1 ? 'Vers l’intervention' : 'Vers l’envoi';
  if (S.step === 'envoi') renderEnvoi();
}

// ================= CLIENT =================
const CF = {c_nom:'nom', c_siren:'siren', c_contact:'contact', c_prenom:'prenom', c_nomf:'nomf', c_rue:'rue', c_cp:'cp', c_ville:'ville', c_email:'email', c_tel:'tel'};
function renderClient(){
  const pro = S.client.type === 'pro';
  document.querySelectorAll('[data-type]').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.type === S.client.type)));
  $('proFields').style.display = pro ? '' : 'none';
  $('partFields').style.display = pro ? 'none' : '';
  const L = $('qLinked'); L.innerHTML = '';
  if (S.client.qontoId) {
    const d = document.createElement('div'); d.className = 'linked';
    const s = document.createElement('span'); s.textContent = `Lié à Qonto : ${S.client.qontoName || clientName()}`;
    const b = document.createElement('button'); b.type = 'button'; b.textContent = 'Délier';
    b.onclick = () => { S.client.qontoId = ''; S.client.qontoName = ''; save(); renderClient(); renderSummary(); };
    d.append(s, b); L.appendChild(d);
  }
  $('qCreateClient').style.display = S.client.qontoId ? 'none' : '';
  renderSummary();
}
function bindClient(){
  Object.entries(CF).forEach(([id,k]) => { const el = $(id); el.value = S.client[k] || ''; el.addEventListener('input', () => { S.client[k] = el.value; save(); renderSummary(); }); });
  document.querySelectorAll('[data-type]').forEach(b => b.onclick = () => { S.client.type = b.dataset.type; save(); renderClient(); renderDevis(); });
  $('qSearchBtn').onclick = searchClients;
  $('qSearch').addEventListener('keydown', e => { if (e.key === 'Enter') searchClients(); });
  $('qCreateClient').onclick = createClient;
}

// ================= DEVIS =================
function buildMachines(){
  const box = $('machines'); box.innerHTML = ''; let fam = '';
  MACHINES.forEach(m => {
    if (m.famP !== fam) { fam = m.famP; const h = document.createElement('div'); h.className = 'fam'; h.textContent = fam; box.appendChild(h); }
    const row = document.createElement('div'); row.className = 'row'; row.dataset.id = m.id;
    row.innerHTML = `<div><div class="nm"></div><div class="pr"></div></div><div class="step"><button type="button" data-d="-1" aria-label="Retirer">−</button><input type="number" min="0" inputmode="numeric" aria-label="Quantité" placeholder="0"><button type="button" data-d="1" aria-label="Ajouter">+</button></div>`;
    row.querySelector('.nm').textContent = m.name;
    row.querySelectorAll('button').forEach(b => b.onclick = () => setQty(m.id, (S.devis.qty[m.id]||0) + Number(b.dataset.d)));
    row.querySelector('input').addEventListener('input', e => setQty(m.id, parseInt(e.target.value,10)||0, true));
    box.appendChild(row);
  });
}
function setQty(id, v, fromInput){ S.devis.qty[id] = Math.max(0, Math.min(99, v)); save(); renderDevis(fromInput ? id : null); }
function renderDevis(skipId){
  const o = S.devis.offer, c = calc(), oc = offerCalc(), isPro = c.isPro, k = isPro ? 1 : 1.2;
  document.querySelectorAll('[data-offer]').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.offer === o)));
  $('offerHint').textContent = OFFER_HINT[o];
  $('blkMensuel').style.display = o === 'mensuel' ? '' : 'none';
  $('blkJours').style.display = o === 'jours' ? '' : 'none';
  $('blkFormule').style.display = '';
  $('blkMachines').style.display = '';
  $('machinesTitle').textContent = o === 'mensuel' ? 'Ergos du client' : o === 'jours' ? 'Ergos à traiter (Concept2, Rogue, Assault)' : 'Ergos (Concept2, Rogue, Assault)';
  document.querySelectorAll('[data-formula]').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.formula === S.devis.formula)));
  $('formulaHint').textContent = o === 'mensuel' ? 'Formule de ce passage, pour le rapport : Nettoyage les autres mois, Entretien complet 1 mois sur 3. Sans effet sur le prix mensuel.' : FORMULAS[S.devis.formula].desc;
  $('contratBox').style.display = isPro && o === 'ergo' ? '' : 'none';
  $('contrat').checked = !!S.devis.contrat;
  document.querySelectorAll('[data-rem]').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.rem === (S.devis.remType || 'pct'))));
  $('remHint').textContent = o === 'mensuel' ? 'S’applique au montant mensuel, sur chaque facture.' : 'S’applique au total du devis, déplacement compris.';
  document.querySelectorAll('#machines .row').forEach(row => {
    const m = model(row.dataset.id), q = S.devis.qty[m.id]||0, u = m[S.devis.formula];
    row.querySelector('.pr').textContent = o === 'mensuel' ? '' : isPro ? `${fmt(u)} HT` : `${fmt(r2(u*1.2))} TTC`;
    if (skipId !== m.id) row.querySelector('input').value = q || '';
    row.classList.toggle('on', q > 0);
  });
  if (o === 'jours') renderJours();
  renderCustom();
  $('autoDiscBox').style.display = o === 'ergo' ? '' : 'none';
  $('autoDisc').checked = S.devis.autoDisc !== false;
  $('autoDiscHint').textContent = isPro ? 'Remise volume : −5 % dès 4 machines, −10 % dès 10, −15 % dès 20.' : '−10 % sur chaque machine supplémentaire à la même adresse.';
  renderBoxTotals();
  $('boxHint').textContent = (o === 'mensuel' ? 'Options ajoutées au forfait, chaque mois.' : 'Options ajoutées au devis.') + ' Mets 0 € si c’est déjà compris : l’option est alors écrite « inclus », sans supplément.';
  const t = $('recap'); t.innerHTML = '';
  const add = (a, b, cls) => { const tr = document.createElement('tr'); if (cls) tr.className = cls; const x = document.createElement('td'); x.textContent = a; const y = document.createElement('td'); y.className = 'n'; y.textContent = b; tr.append(x,y); t.appendChild(tr); };
  if (o === 'ergo' && c.count) {
    c.lines.forEach(l => add(`${l.q} × ${l.m.name} (${fmt(r2(l.u*k))})`, fmt(r2(l.t*k))));
    c.discounts.forEach(d => add(d.label, '−' + fmt(r2(d.v*k)), 'minus'));
    oc.box.forEach(i => add(lineLabel(i, k), i.u === 0 ? 'inclus' : fmt(r2(i.q*i.u*k))));
    customItems().forEach(i => add(lineLabel(i, k), i.u === 0 ? 'inclus' : fmt(r2(i.q*i.u*k))));
    add(c.travelLabel, c.travelQuote ? 'sur devis' : c.travel === 0 ? 'offert' : fmt(r2(c.travel*k)));
  } else {
    if (!oc.ok) add(o === 'mensuel' ? 'Indique le forfait mensuel.' : o === 'ergo' ? 'Ajoute des machines ou des options d’entretien de la box.' : 'Indique le prix d’une journée ou ajoute du matériel.', '');
    else {
      oc.items.forEach(i => add(lineLabel(i, k), i.u === 0 ? 'inclus' : fmt(r2(i.q*i.u*k))));
      if (oc.travel === 0) add(oc.travelLabel, oc.travelQuote ? 'sur devis' : 'inclus');
    }
  }
  boxIssues().forEach(l => add(`À compléter, non compté : ${l}`, '', 'minus'));
  if (oc.ok && oc.rem.v) add(oc.rem.label, '−' + fmt(r2(oc.rem.v*k)), 'minus');
  if (oc.ok) {
    const per = oc.monthly ? ' par mois' : '';
    if (isPro) { add('Total HT' + per, fmt(oc.ht), 'tot'); add('TVA 20 %', fmt(oc.tva)); add('Total TTC' + per, fmt(oc.ttc), 'tot'); }
    else { add('Total TTC' + per, fmt(oc.ttc), 'tot'); add('dont TVA 20 %', fmt(oc.tva)); }
    if (oc.monthly) add(`Sur ${oc.months} mois d’engagement`, fmt(r2((isPro ? oc.ht : oc.ttc) * oc.months)) + (isPro ? ' HT' : ' TTC'));
  }
  renderSummary();
}
function renderBox(){
  const L = $('boxList'); L.innerHTML = '';
  BOX.forEach(b => {
    const st = boxState(b.k), row = document.createElement('div'); row.className = 'bx'; row.dataset.k = b.k;
    const cb = document.createElement('input'); cb.type = 'checkbox'; cb.checked = !!st.on; cb.id = 'bx_' + b.k;
    const lab = document.createElement('label'); lab.className = 'bl'; lab.htmlFor = cb.id; lab.textContent = b.l;
    const f = document.createElement('div'); f.className = 'bf';
    if (b.t !== 'forfait') {
      const q = document.createElement('input'); q.type = 'number'; q.min = '0'; q.step = '1'; q.inputMode = 'decimal'; q.value = st.q; q.placeholder = b.t === 'm2' ? 'm²' : 'nb'; q.setAttribute('aria-label', b.t === 'm2' ? 'Surface en m²' : 'Nombre');
      q.oninput = () => { st.q = q.value; if (q.value && !st.on) { st.on = true; cb.checked = true; } save(); renderDevisLight(); };
      f.append(q, document.createTextNode(b.t === 'm2' ? 'm² ×' : '×'));
    } else f.append(document.createTextNode('Forfait'));
    const u = document.createElement('input'); u.type = 'number'; u.min = '0'; u.step = '0.5'; u.inputMode = 'decimal'; u.value = st.u; u.placeholder = 'à définir'; u.setAttribute('aria-label', 'Prix HT');
    u.oninput = () => { st.u = u.value; save(); renderDevisLight(); };
    const tot = document.createElement('span'); tot.className = 'bt';
    f.append(u, document.createTextNode(b.t === 'forfait' ? '€ HT' : '€ HT'), tot);
    cb.onchange = () => { st.on = cb.checked; save(); renderDevisLight(); };
    row.append(cb, lab, f); L.appendChild(row);
  });
  renderBoxTotals();
}
function renderBoxTotals(){
  document.querySelectorAll('#boxList .bx').forEach(row => {
    const b = BOX.find(x => x.k === row.dataset.k), st = boxState(b.k), q = b.t === 'forfait' ? 1 : (parseFloat(st.q)||0), u = parseFloat(st.u)||0;
    row.querySelector('.bt').textContent = !st.on ? '' : priceEmpty(st.u) ? 'prix ?' : u === 0 ? 'inclus' : q ? fmt(r2(q*u)) : (b.t === 'm2' ? 'm² ?' : 'nombre ?');
  });
}
function renderJours(){
  const box = $('j_lines'); box.innerHTML = '';
  if (!S.jours.lines.length) { const p = document.createElement('p'); p.className = 'hint'; p.style.margin = '0'; p.textContent = 'Aucun matériel ajouté : seules les journées sont comptées.'; box.appendChild(p); return; }
  const h = document.createElement('div'); h.className = 'jl'; h.innerHTML = '<span class="jh">Désignation</span><span class="jh">Qté</span><span class="jh">PU HT €</span><span></span>'; box.appendChild(h);
  S.jours.lines.forEach((l, idx) => {
    const r = document.createElement('div'); r.className = 'jl';
    const a = document.createElement('input'); a.type = 'text'; a.value = l.label; a.setAttribute('aria-label','Désignation');
    const b = document.createElement('input'); b.type = 'number'; b.min = '0'; b.step = '1'; b.inputMode = 'decimal'; b.value = l.qty; b.setAttribute('aria-label','Quantité');
    const c = document.createElement('input'); c.type = 'number'; c.min = '0'; c.step = '0.5'; c.inputMode = 'decimal'; c.value = l.u; c.setAttribute('aria-label','Prix unitaire HT');
    const d = document.createElement('button'); d.type = 'button'; d.className = 'del'; d.textContent = '×'; d.setAttribute('aria-label','Retirer la ligne');
    a.oninput = () => { l.label = a.value; save(); renderDevisLight(); };
    b.oninput = () => { l.qty = b.value; save(); renderDevisLight(); };
    c.oninput = () => { l.u = c.value; save(); renderDevisLight(); };
    d.onclick = () => { S.jours.lines.splice(idx, 1); save(); renderDevis(); };
    r.append(a, b, c, d); box.appendChild(r);
  });
}
// Recalcule sans reconstruire les lignes (garde le focus pendant la saisie)
function renderDevisLight(){ const kj = renderJours, kc = renderCustom; renderJours = () => {}; renderCustom = () => {}; renderDevis(); renderJours = kj; renderCustom = kc; }
function renderCustom(){
  const box = $('c_lines'); box.innerHTML = '';
  const lines = S.devis.lines || (S.devis.lines = []);
  if (!lines.length) return;
  const h = document.createElement('div'); h.className = 'jl'; h.innerHTML = '<span class="jh">Désignation</span><span class="jh">Qté</span><span class="jh">PU HT €</span><span></span>'; box.appendChild(h);
  lines.forEach((l, idx) => {
    const r = document.createElement('div'); r.className = 'jl';
    const a = document.createElement('input'); a.type = 'text'; a.value = l.label || ''; a.placeholder = 'Ex. : nettoyage vestiaires'; a.setAttribute('aria-label','Désignation');
    const b = document.createElement('input'); b.type = 'number'; b.min = '0'; b.step = '1'; b.inputMode = 'decimal'; b.value = l.qty ?? 1; b.setAttribute('aria-label','Quantité');
    const c = document.createElement('input'); c.type = 'number'; c.min = '0'; c.step = '0.5'; c.inputMode = 'decimal'; c.value = l.u ?? ''; c.placeholder = 'prix'; c.setAttribute('aria-label','Prix unitaire HT');
    const d = document.createElement('button'); d.type = 'button'; d.className = 'del'; d.textContent = '×'; d.setAttribute('aria-label','Retirer la ligne');
    a.oninput = () => { l.label = a.value; save(); renderDevisLight(); };
    b.oninput = () => { l.qty = b.value; save(); renderDevisLight(); };
    c.oninput = () => { l.u = c.value; save(); renderDevisLight(); };
    d.onclick = () => { lines.splice(idx, 1); save(); renderDevis(); };
    r.append(a, b, c, d); box.appendChild(r);
  });
}
function fillDevisInputs(){
  [['km','km'],['d_num','num'],['d_date','date']].forEach(([id,k]) => $(id).value = S.devis[k] || '');
  [['m_prix','prix'],['m_mois','mois'],['m_inclus','inclus'],['m_extra','extra']].forEach(([id,k]) => $(id).value = S.mensuel[k] ?? '');
  [['j_jours','jours'],['j_prixj','prixj']].forEach(([id,k]) => $(id).value = S.jours[k] ?? '');
  $('m_note').value = S.mensuel.note || '';
  $('remVal').value = S.devis.remVal || '';
  $('travelHT').value = S.devis.travelHT ?? '';
  renderBox();
  const ml = $('m_list'); ml.innerHTML = '';
  INCL.forEach(i => { const lab = document.createElement('label'); lab.className = 'check'; lab.style.margin = '8px 0';
    const cb = document.createElement('input'); cb.type = 'checkbox'; cb.checked = !!S.mensuel.incl[i.k]; cb.onchange = () => { S.mensuel.incl[i.k] = cb.checked; save(); renderDevis(); };
    const sp = document.createElement('span'); sp.textContent = i.l; lab.append(cb, sp); ml.appendChild(lab); });
}
function bindDevis(){
  document.querySelectorAll('[data-offer]').forEach(b => b.onclick = () => { S.devis.offer = b.dataset.offer; save(); renderDevis(); });
  document.querySelectorAll('[data-formula]').forEach(b => b.onclick = () => { S.devis.formula = b.dataset.formula; save(); renderDevis(); renderList(); });
  $('contrat').onchange = e => { S.devis.contrat = e.target.checked; save(); renderDevis(); };
  [['km','km'],['d_num','num'],['d_date','date']].forEach(([id,k]) => $(id).addEventListener('input', () => { S.devis[k] = $(id).value; save(); renderDevis(); }));
  [['m_prix','prix'],['m_mois','mois'],['m_inclus','inclus'],['m_extra','extra']].forEach(([id,k]) => $(id).addEventListener('input', () => { S.mensuel[k] = $(id).value; save(); renderDevis(); }));
  [['j_jours','jours'],['j_prixj','prixj']].forEach(([id,k]) => $(id).addEventListener('input', () => { S.jours[k] = $(id).value; save(); renderDevis(); }));
  $('m_note').addEventListener('input', () => { S.mensuel.note = $('m_note').value; save(); renderDevisLight(); });
  const sel = $('j_cat'); CAT.forEach((c, i) => { const op = document.createElement('option'); op.value = i; op.textContent = c.u ? `${c.l} : ${String(c.u).replace('.',',')} € HT` : c.l; sel.appendChild(op); });
  $('j_add').onclick = () => { const c = CAT[+sel.value]; S.jours.lines.push({label: c.u ? c.l : '', qty:1, u:c.u || '', unit:c.unit || 'unit'}); save(); renderDevis(); };
  document.querySelectorAll('[data-rem]').forEach(b => b.onclick = () => { S.devis.remType = b.dataset.rem; save(); renderDevis(); });
  $('remVal').addEventListener('input', () => { S.devis.remVal = $('remVal').value; save(); renderDevis(); });
  $('c_add').onclick = () => { (S.devis.lines = S.devis.lines || []).push({label:'', qty:1, u:''}); save(); renderDevis(); };
  $('autoDisc').onchange = e => { S.devis.autoDisc = e.target.checked; save(); renderDevis(); };
  $('travelHT').addEventListener('input', () => { S.devis.travelHT = $('travelHT').value; save(); renderDevis(); });
  $('boxAll').onclick = () => { BOX.forEach(b => { const st = boxState(b.k); st.on = true; }); save(); renderBox(); renderDevis(); };
  fillDevisInputs();
}

// ================= INTERVENTION =================
let addQty = 1;
const tasksFor = it => model(it.model).t.filter(k => S.devis.formula === 'ent' || !TASKS[k].meca);
const uid = () => Date.now().toString(36) + Math.random().toString(36).slice(2,6);
function addItems(mid, n){
  const m = model(mid); const already = S.inter.items.filter(i => model(i.model).fam === m.fam).length;
  for (let i=1;i<=n;i++) S.inter.items.push({id:uid(), model:mid, rep:`${m.fam} ${already+i}`, done:{}, etat:'ok', note:''});
}
function bindInter(){
  const sel = $('model');
  MACHINES.forEach(m => { const o = document.createElement('option'); o.value = m.id; o.textContent = `${m.fam} : ${m.name}`; sel.appendChild(o); });
  $('qMinus').onclick = () => { addQty = Math.max(1, addQty-1); $('qOut').textContent = addQty; };
  $('qPlus').onclick = () => { addQty = Math.min(30, addQty+1); $('qOut').textContent = addQty; };
  $('addBtn').onclick = () => { addItems(sel.value, addQty); addQty = 1; $('qOut').textContent = 1; save(); renderList(); renderSummary(); };
  $('fromDevis').onclick = () => {
    let added = 0;
    MACHINES.forEach(m => { const want = S.devis.qty[m.id]||0, have = S.inter.items.filter(i => i.model === m.id).length; if (want > have) { addItems(m.id, want-have); added += want-have; } });
    save(); renderList(); renderSummary();
    $('fromDevisHint').textContent = added ? `${added} fiche${added>1?'s':''} ajoutée${added>1?'s':''} depuis le devis.` : 'Toutes les machines du devis ont déjà leur fiche.';
  };
  [['i_date','date'],['i_tech','tech'],['i_obs','obs']].forEach(([id,k]) => { const el = $(id); el.value = S.inter[k] || ''; el.addEventListener('input', () => { S.inter[k] = el.value; save(); }); });
}
function renderList(){
  const list = $('list'); list.innerHTML = '';
  if (!S.inter.items.length) { const e = document.createElement('div'); e.className = 'empty'; e.textContent = 'Appuie sur « Créer les fiches depuis le devis », ou ajoute un ergo à la main.'; list.appendChild(e); return; }
  S.inter.items.forEach(it => {
    const m = model(it.model);
    const card = document.createElement('div'); card.className = `machine e-${it.etat}`;
    card.innerHTML = `<div class="mhead"><div><div class="mname"></div><div class="mfam"></div></div><button type="button" class="del" aria-label="Retirer cet ergo">×</button></div>
      <div class="field" style="margin:10px 0 0"><label class="f">Repère (n° ou emplacement)</label><input type="text" class="repIn"></div>
      <div class="tline"><span class="lbl">Travaux réalisés</span><button type="button" class="linkbtn allBtn"></button></div>
      <div class="tasks"></div>
      <div class="sub">État de la machine</div>
      <div class="seg three" role="group" aria-label="État"><button type="button" data-etat="ok">Bon état</button><button type="button" data-etat="surv">À surveiller</button><button type="button" data-etat="rep">À réparer</button></div>
      <div class="sub">Remarque</div>
      <textarea class="noteIn" rows="2" placeholder="Ex. : sangle droite usée, à changer."></textarea>
      <div class="sub">Photos</div><div class="photos"></div>`;
    card.querySelector('.mname').textContent = m.name;
    card.querySelector('.mfam').textContent = m.fam;
    const repIn = card.querySelector('.repIn'); repIn.value = it.rep; repIn.oninput = () => { it.rep = repIn.value; save(); };
    const noteIn = card.querySelector('.noteIn'); noteIn.value = it.note; noteIn.oninput = () => { it.note = noteIn.value; save(); };
    card.querySelector('.del').onclick = async () => { if (!(await askConfirm(`Retirer ${it.rep || m.name} ?`))) return; S.inter.items = S.inter.items.filter(x => x !== it); delete photos[it.id]; save(); renderList(); renderSummary(); };
    const tbox = card.querySelector('.tasks'), allBtn = card.querySelector('.allBtn'), keys = tasksFor(it);
    const refreshAll = () => { allBtn.textContent = keys.every(k => it.done[k]) ? 'Tout décocher' : 'Tout cocher'; };
    keys.forEach(k => { const b = document.createElement('button'); b.type = 'button'; b.className = 'task'; b.textContent = TASKS[k].l; b.setAttribute('aria-pressed', String(!!it.done[k])); b.onclick = () => { it.done[k] = !it.done[k]; b.setAttribute('aria-pressed', String(it.done[k])); save(); refreshAll(); }; tbox.appendChild(b); });
    allBtn.onclick = () => { const all = keys.every(k => it.done[k]); keys.forEach(k => it.done[k] = !all); save(); renderList(); };
    refreshAll();
    card.querySelectorAll('[data-etat]').forEach(b => { b.setAttribute('aria-pressed', String(b.dataset.etat === it.etat)); b.onclick = () => { it.etat = b.dataset.etat; save(); card.className = `machine e-${it.etat}`; card.querySelectorAll('[data-etat]').forEach(x => x.setAttribute('aria-pressed', String(x.dataset.etat === it.etat))); renderSummary(); }; });
    const pbox = card.querySelector('.photos');
    (photos[it.id] || []).forEach((p, idx) => { const d = document.createElement('div'); d.className = 'ph'; const img = document.createElement('img'); img.src = p.src; img.alt = `Photo ${idx+1}`; const x = document.createElement('button'); x.type = 'button'; x.textContent = '×'; x.setAttribute('aria-label','Supprimer la photo'); x.onclick = () => { photos[it.id].splice(idx,1); renderList(); }; d.append(img, x); pbox.appendChild(d); });
    if ((photos[it.id] || []).length < 3) {
      const lab = document.createElement('label'); lab.className = 'phadd'; lab.textContent = '+ Photo';
      const inp = document.createElement('input'); inp.type = 'file'; inp.accept = 'image/*'; inp.hidden = true;
      inp.onchange = async () => { const f = inp.files && inp.files[0]; if (!f) return; try { (photos[it.id] = photos[it.id] || []).push(await shrink(f)); renderList(); } catch(e) { setMsg('msg', 'Cette photo n’a pas pu être lue. Essaie avec une autre image.', 'err'); } };
      lab.appendChild(inp); pbox.appendChild(lab);
    }
    list.appendChild(card);
  });
}
function shrink(file){
  return new Promise((res, rej) => { const url = URL.createObjectURL(file); const img = new Image();
    img.onload = () => { const r = Math.min(1, 900 / Math.max(img.width, img.height)); const w = Math.round(img.width*r), h = Math.round(img.height*r); const c = document.createElement('canvas'); c.width = w; c.height = h; c.getContext('2d').drawImage(img, 0, 0, w, h); URL.revokeObjectURL(url); res({src:c.toDataURL('image/jpeg', 0.78), w, h}); };
    img.onerror = () => { URL.revokeObjectURL(url); rej(); }; img.src = url; });
}
function counts(){ const c = {ok:0, surv:0, rep:0}; S.inter.items.forEach(i => c[i.etat]++); return c; }

// ================= Résumé (onglets + écran) =================
function renderSummary(){
  const oc = offerCalc(), n = counts();
  $('nClient').textContent = clientName() ? (S.client.qontoId ? 'lié à Qonto' : 'rempli') : 'à remplir';
  $('nDevis').textContent = OFFERS[oc.offer];
  $('nInter').textContent = `${S.inter.items.length} fiche${S.inter.items.length>1?'s':''}`;
  $('nEnvoi').textContent = S.qonto.quoteId ? 'devis dans Qonto' : 'PDF, Qonto';
  $('lcdLbl').textContent = `${oc.isPro ? (oc.monthly ? 'Par mois HT' : 'Total HT') : (oc.monthly ? 'Par mois TTC' : 'Total TTC')} · ${OFFERS[oc.offer]}`;
  $('lcdBig').textContent = fmt(oc.isPro ? oc.ht : oc.ttc);
  let st;
  if (S.step === 'inter') st = `${n.ok} bon état<br>${n.surv} à surveiller · ${n.rep} à réparer`;
  else if (oc.monthly) st = `${oc.count} ergo${oc.count>1?'s':''}<br>${fmt(r2((oc.isPro ? oc.ht : oc.ttc) * oc.months))} / ${oc.months} mois`;
  else if (oc.offer === 'ergo') st = `${oc.count} ergo${oc.count>1?'s':''}${oc.isPro ? '<br>' + fmt(oc.ttc) + ' TTC' : ''}`;
  else st = oc.isPro ? `${fmt(oc.ttc)} TTC` : 'Pack jours';
  $('lcdSt').innerHTML = st;
}

// ================= Qonto =================
let mcp = QONTO_ON ? {} : null, mcpChecked = true;
setTimeout(() => renderQStatus(), 0);
function renderQStatus(){
  $('qstat').innerHTML = mcp ? 'Qonto : <b>connecté</b>' : 'Qonto : <a href="qonto.php" style="color:var(--brand)">à configurer</a>';
  ['qSearchBtn','qCreateClient','qQuoteBtn','qSendBtn','qInvBtn','qUpdBtn','qDelBtn'].forEach(id => $(id).disabled = !mcp);
  if (!mcp) setMsg('qMsg', 'Qonto n’est pas encore relié : renseigne ta clé API dans « Réglages Qonto ». Le devis et les PDF marchent quand même.');
  renderEnvoi();
}
async function qcall(tool, input){
  if (!mcp) throw {code:'not_configured', message:''};
  let r;
  try { r = await api('qonto', {tool, input}); } catch(e) { throw {code:'upstream_error', message:String(e && e.message || '')}; }
  if (r.ok) return r.payload;
  const map = {refused:'tool_error', uncertain:'upstream_error', unavailable:'server_unavailable'};
  throw {code: map[r.code] || r.code || 'tool_error', message: r.error || ''};
}
function qerr(e, isWrite){
  const c = e && e.code;
  if (c === 'not_configured') return 'Qonto n’est pas relié : renseigne ta clé API dans « Réglages Qonto ».';
  if (c === 'auth') return 'Qonto refuse la clé API : vérifie l’identifiant et la clé secrète dans « Réglages Qonto ».';
  if (c === 'server') return String(e.message || 'Erreur du serveur.');
  if (c === 'needs_reauth') return 'La connexion Qonto a expiré. Reconnecte Qonto dans claude.ai : Paramètres, puis Connecteurs.';
  if (c === 'server_not_connected') return 'Qonto n’est pas connecté. Ajoute-le dans claude.ai : Paramètres, puis Connecteurs.';
  if (c === 'selection_required') return 'Plusieurs comptes Qonto sont connectés. Choisis celui à utiliser dans la fenêtre proposée, puis réessaie.';
  if (c === 'not_in_manifest' || c === 'approval_required') return 'Cette appli n’a pas l’autorisation d’utiliser Qonto. Autorise-la quand claude.ai le demande, puis réessaie.';
  if (c === 'blocked_by_policy') return 'Ton organisation bloque cette action Qonto.';
  if (c === 'tool_error') return 'Qonto a refusé : ' + String(e.message || '').slice(0, 300);
  if (c === 'server_unavailable' || c === 'upstream_error' || c === 'cancelled') return isWrite ? 'Pas de réponse claire de Qonto. Vérifie dans Qonto si l’opération a été faite avant de réessayer.' : 'Qonto ne répond pas pour le moment. Réessaie dans un instant.';
  if (c === 'not_granted' || c === 'capability_disabled' || c === 'capability_removed') return 'Qonto n’est pas joignable dans cet affichage. Ouvre l’appli dans claude.ai.';
  return 'Erreur Qonto : ' + String((e && e.message) || 'inconnue').slice(0, 200);
}
function findKey(o, keys, depth=0){
  if (!o || typeof o !== 'object' || depth > 4) return undefined;
  for (const k of keys) if (o[k] !== undefined && o[k] !== null && typeof o[k] !== 'object') return o[k];
  for (const v of Object.values(o)) { const r = findKey(v, keys, depth+1); if (r !== undefined) return r; }
  return undefined;
}
async function searchClients(){
  const q = $('qSearch').value.trim(), R = $('qResults'); R.innerHTML = '';
  if (q.length < 2) { setMsg('qMsg', 'Tape au moins 2 lettres du nom.'); return; }
  setMsg('qMsg', 'Recherche dans Qonto…');
  try {
    const p = await qcall('list_clients', {filter:{name:q}, per_page:20});
    const list = (p && p.clients) || [];
    if (!list.length) { setMsg('qMsg', `Aucun client « ${q} » dans Qonto. Remplis la fiche ci-dessous puis enregistre-le.`); return; }
    setMsg('qMsg', `${list.length} client${list.length>1?'s':''} trouvé${list.length>1?'s':''}. Touche le bon.`);
    list.forEach(cl => {
      const b = document.createElement('button'); b.type = 'button'; b.className = 'res';
      const name = cl.name || `${cl.first_name||''} ${cl.last_name||''}`.trim();
      const ba = cl.billing_address || {};
      const s = document.createElement('span'); s.textContent = name;
      const sm = document.createElement('small'); sm.textContent = [ba.zip_code || cl.zip_code, ba.city || cl.city].filter(Boolean).join(' ');
      b.append(s, sm);
      b.onclick = () => {
        const C = S.client; C.qontoId = cl.id; C.qontoName = name;
        C.type = cl.kind === 'individual' ? 'part' : 'pro';
        if (C.type === 'pro') { C.nom = cl.name || ''; C.siren = cl.tax_identification_number || C.siren; } else { C.prenom = cl.first_name || ''; C.nomf = cl.last_name || ''; }
        C.rue = ba.street_address || cl.address || C.rue; C.cp = ba.zip_code || cl.zip_code || C.cp; C.ville = ba.city || cl.city || C.ville;
        if (cl.email) C.email = cl.email;
        save(); Object.entries(CF).forEach(([id,k]) => $(id).value = C[k] || '');
        R.innerHTML = ''; setMsg('qMsg', ''); renderClient(); renderDevis();
      };
      R.appendChild(b);
    });
  } catch(e) { setMsg('qMsg', qerr(e, false), 'err'); }
}
async function createClient(){
  const C = S.client, pro = C.type === 'pro';
  if (pro ? !C.nom.trim() : !(C.prenom.trim() && C.nomf.trim())) { setMsg('qcMsg', pro ? 'Indique le nom de la structure.' : 'Indique le prénom et le nom.', 'err'); return; }
  if (!C.rue.trim() || !C.cp.trim() || !C.ville.trim()) { setMsg('qcMsg', 'Qonto a besoin de l’adresse complète : rue, code postal et ville.', 'err'); return; }
  const body = {kind: pro ? 'company' : 'individual', currency:'EUR', locale:'fr', billing_address:{street_address:C.rue.trim(), zip_code:C.cp.trim(), city:C.ville.trim(), country_code:'FR'}};
  if (pro) { body.name = C.nom.trim(); if (C.siren.trim()) body.tax_identification_number = C.siren.replace(/\s/g,''); } else { body.first_name = C.prenom.trim(); body.last_name = C.nomf.trim(); }
  if (C.email.trim()) body.email = C.email.trim();
  const btn = $('qCreateClient'); btn.disabled = true; setMsg('qcMsg', 'Enregistrement dans Qonto…');
  try {
    // Évite les doublons : on cherche d'abord par nom.
    const nm = pro ? body.name : `${body.first_name} ${body.last_name}`;
    const ex = await qcall('list_clients', {filter:{name:nm}, per_page:5});
    const same = ((ex && ex.clients) || []).find(c => (c.name || `${c.first_name||''} ${c.last_name||''}`.trim()).toLowerCase() === nm.toLowerCase());
    if (same) { C.qontoId = same.id; C.qontoName = nm; save(); setMsg('qcMsg', 'Ce client existait déjà dans Qonto : il est maintenant lié.', 'good'); renderClient(); return; }
    const p = await qcall('create_client', {body});
    const id = findKey(p, ['id']);
    if (!id) { setMsg('qcMsg', 'Qonto a répondu sans identifiant de client. Vérifie dans Qonto, puis retrouve-le avec la recherche ci-dessus.', 'err'); return; }
    C.qontoId = String(id); C.qontoName = nm; save();
    setMsg('qcMsg', 'Client enregistré dans Qonto.', 'good'); renderClient();
  } catch(e) { setMsg('qcMsg', qerr(e, true), 'err'); }
  finally { btn.disabled = !mcp; }
}
const money = n => (Math.round(n*100)/100).toFixed(2);
const OFFERS = {mensuel:'Mensuel', ergo:'Pack ergo', jours:'Pack jours'};
const BOX = [
  {k:'toiles', l:'Retrait des toiles d’araignée (zones accessibles)', t:'forfait', u:15},
  {k:'etageres', l:'Nettoyage des étagères de dumbbells et wall balls', t:'forfait', u:20},
  {k:'sol', l:'Nettoyage du sol tout autour de la box', t:'forfait', u:100},
  {k:'poussiere', l:'Dépoussiérage général : rig, racks, rebords et surfaces', t:'forfait', u:''},
  {k:'dalles', l:'Nettoyage des dalles caoutchouc', t:'m2', u:6},
  {k:'sled', l:'Nettoyage de la piste de sled', t:'m2', u:9},
  {k:'racks', l:'Nettoyage des racks individuels', t:'unit', u:12}
];
function boxState(k){ const d = BOX.find(b => b.k === k); S.box = S.box || {}; if (!S.box[k]) S.box[k] = {on:false, q: d.t === 'forfait' ? 1 : '', u:d.u}; return S.box[k]; }
function priceEmpty(v){ return v === '' || v === null || v === undefined || isNaN(parseFloat(v)); }
function boxIssues(){
  return BOX.filter(b => { const st = boxState(b.k); if (!st.on) return false; if (priceEmpty(st.u)) return true; if (parseFloat(st.u) === 0) return false; return b.t !== 'forfait' && !(parseFloat(st.q)||0); })
    .map(b => { const st = boxState(b.k); return priceEmpty(st.u) ? `${b.l} (prix manquant)` : `${b.l} (${b.t === 'm2' ? 'surface' : 'nombre'} manquant)`; });
}
// Options cochées avec un prix à 0 : comprises dans le forfait, sans supplément
function boxIncluded(){
  return BOX.filter(b => { const st = boxState(b.k); return st.on && !priceEmpty(st.u) && parseFloat(st.u) === 0; })
    .map(b => { const q = parseFloat(boxState(b.k).q)||0; return b.t === 'm2' && q ? `${b.l} (${String(q).replace('.',',')} m²)` : b.t === 'unit' && q ? `${b.l} (${q})` : b.l; });
}
function boxItems(){
  const items = [];
  BOX.forEach(b => { const st = boxState(b.k); if (!st.on || priceEmpty(st.u)) return; const q0 = Math.max(0, parseFloat(st.q)||0), q = b.t === 'forfait' ? 1 : q0, u = Math.max(0, parseFloat(st.u)||0);
    if (u === 0) { items.push({title: b.t === 'm2' && q0 ? `${b.l} (${String(q0).replace('.',',')} m²)` : b.t === 'unit' && q0 ? `${b.l} (${q0})` : b.l, desc: S.devis.offer === 'mensuel' ? 'Compris dans l’abonnement.' : 'Inclus, sans supplément.', q:1, u:0, unit:'unit', box:true, incl:true}); return; }
    if (!q) return;
    items.push({title: b.t === 'm2' ? `${b.l} (m²)` : b.l, desc: S.devis.offer === 'mensuel' ? 'Chaque mois.' : '', q, u, unit: b.t === 'm2' ? 'square_meter' : 'unit', box:true}); });
  return items;
}
const OFFER_HINT = {
  mensuel:'Un prix fixe par mois, tout compris : le client paie le même montant chaque mois, quel que soit le travail du mois.',
  ergo:'Prix à la machine, selon la formule. Pour une intervention ponctuelle.',
  jours:'Sur devis : une ou plusieurs journées sur place, plus le matériel à traiter si besoin.'
};
const INCL = [
  {k:'passage', s:'1 passage par mois', l:'1 passage par mois, hors créneaux de cours'},
  {k:'rotation', s:'rotation du matériel', l:'Rotation du matériel : barres et disques, puis haltères, kettlebells et ballons, puis accessoires, boxes et bancs'},
  {k:'rapport', s:'rapport avec photos', l:'Rapport d’intervention avec photos après chaque passage'}
];
const CAT = [
  {l:'Barre olympique / force (brossage)', u:14},
  {l:'Barre technique (brossage)', u:12},
  {l:'Barre trap (brossage)', u:16},
  {l:'Disque bumper', u:5},
  {l:'Haltère ou kettlebell', u:6},
  {l:'Wall ball', u:5},
  {l:'Rack individuel', u:12},
  {l:'Sol : dalles caoutchouc (m²)', u:6, unit:'square_meter'},
  {l:'Piste de sled (m²)', u:9, unit:'square_meter'},
  {l:'Machine à poulie / charges guidées', u:30},
  {l:'Tapis de course', u:24},
  {l:'Vélo cardio', u:16},
  {l:'Elliptique', u:20}
].concat([{l:'Ligne libre', u:0}]);

function ergoItems(){
  const c = calc(), f = FORMULAS[S.devis.formula].label, items = [];
  const item = (title, desc, q, u, unit) => items.push({title, desc, q, u:r2(u), unit:unit || 'unit'});
  if (c.isPro) {
    const k = (1 - c.volPct/100) * (c.ctr ? 0.95 : 1);
    const why = [c.volPct ? `remise volume −${c.volPct} %` : '', c.ctr ? 'contrat 12 mois −5 %' : ''].filter(Boolean).join(', ');
    c.lines.forEach(l => item(`${l.m.name} : ${f}`, why ? `Prix unitaire ${money(l.u).replace('.',',')} € HT, ${why} incluse.` : FORMULAS[S.devis.formula].desc.slice(0, 290), l.q, l.u * k));
  } else {
    if (S.devis.autoDisc === false) { c.lines.forEach(l => item(`${l.m.name} : ${f}`, FORMULAS[S.devis.formula].desc.slice(0, 290), l.q, l.u)); if (c.travel > 0) item(c.travelLabel, 'Frais de déplacement.', 1, c.travel); return items; }
    const top = c.lines.reduce((a,l) => l.u > a.u ? l : a, c.lines[0]);
    c.lines.forEach(l => {
      if (l === top) { item(`${l.m.name} : ${f}`, FORMULAS[S.devis.formula].desc.slice(0, 290), 1, l.u); if (l.q > 1) item(`${l.m.name} : ${f} (machine supplémentaire)`, 'Remise −10 % sur chaque machine supplémentaire à la même adresse.', l.q-1, l.u*0.9); }
      else item(`${l.m.name} : ${f} (machine supplémentaire)`, 'Remise −10 % sur chaque machine supplémentaire à la même adresse.', l.q, l.u*0.9);
    });
  }
  if (c.travel > 0) item(c.travelLabel, 'Frais de déplacement.', 1, c.travel);
  return items;
}
function lineLabel(i, k){ const q = String(i.q).replace('.',','); return i.q === 1 ? i.title : i.u === 0 ? `${q} × ${i.title}` : `${q} × ${i.title} (${fmt(r2(i.u*k))})`; }
function toQ(items, suffix){
  return items.map(i => { const o = {title:(i.title + (suffix && i.unit === 'month' ? suffix : '')).slice(0, 120), quantity:String(i.q), unit:i.unit || 'unit', unit_price:{value:money(i.u), currency:'EUR'}, vat_rate:'0.2', currency:'EUR'}; if (i.desc) o.description = i.desc.slice(0, 300); return o; });
}
function travelOverride(){ const v = S.devis.travelHT; if (v === '' || v === null || v === undefined || isNaN(parseFloat(v))) return null; return Math.max(0, parseFloat(v)); }
function customItems(){
  return (S.devis.lines || []).filter(l => String(l.label || '').trim() && (parseFloat(l.qty) || 0) > 0 && !(l.u === '' || l.u === null || l.u === undefined || isNaN(parseFloat(l.u))))
    .map(l => ({title:String(l.label).trim(), desc:'', q:parseFloat(l.qty), u:Math.max(0, parseFloat(l.u)), unit:'unit'}));
}
function travelOther(isPro, km){
  const tov = travelOverride(); if (tov !== null) return tov === 0 ? {v:0, l:'Déplacement offert'} : {v:tov, l:'Déplacement'};
  if (isPro) return km > 30 ? {v:r2((km-30)*2*0.40), l:`Déplacement : ${Math.round((km-30)*2)} km au-delà de 30 km × 0,40 €`} : {v:0, l:'Déplacement inclus (moins de 30 km)'};
  if (km <= 15) return {v:15/1.2, l:'Déplacement zone 1 (0 à 15 km)'};
  if (km <= 30) return {v:25/1.2, l:'Déplacement zone 2 (15 à 30 km)'};
  if (km <= 60) return {v:40/1.2, l:'Déplacement zone 3 (30 à 60 km)'};
  return {v:0, l:'Déplacement au-delà de 60 km : sur devis', quote:true};
}
function remise(sub){
  const v = Math.max(0, parseFloat(S.devis.remVal)||0);
  if (!v || !sub) return {v:0, label:''};
  if (S.devis.remType === 'eur') { const x = r2(Math.min(v, sub)); return {v:x, raw:x, type:'eur', label:`Remise commerciale (−${fmt(x)} HT)`}; }
  const pct = Math.min(v, 100); return {v:r2(sub*pct/100), raw:pct, type:'pct', label:`Remise commerciale (−${String(pct).replace('.',',')} %)`};
}
function qDiscount(oc, absName){
  if (!oc.rem || !oc.rem.v) return {};
  return {discount: oc.rem.type === 'pct' ? {type:'percentage', value:(oc.rem.raw/100).toFixed(4)} : {type:absName, value:money(oc.rem.raw)}};
}
function offerCalc(){
  const o = S.devis.offer || 'ergo', isPro = S.client.type === 'pro';
  const count = MACHINES.reduce((a,m) => a + (S.devis.qty[m.id]||0), 0);
  const months = Math.max(1, parseInt(S.mensuel.mois,10) || 12);
  const bx = boxItems(), bxHT = r2(bx.reduce((a,i) => a + i.q*i.u, 0));
  if (o === 'ergo' && count > 0) {
    const c = calc(), items = ergoItems(); const tr = c.travel > 0 ? items.pop() : null; const cx = customItems(); items.push(...bx, ...cx); if (tr) items.push(tr);
    const sub = r2(c.ht + bxHT + cx.reduce((a,i) => a + i.q*i.u, 0)), rem = remise(sub), ht = r2(sub - rem.v), tva = r2(ht*0.2);
    return {offer:o, isPro, items, box:bx, sub, rem, ht, tva, ttc:r2(ht+tva), count, monthly:false, months, travel:c.travel, travelLabel:c.travelLabel, travelQuote:c.travelQuote, ok:true};
  }
  const km = Math.max(0, parseFloat(S.devis.km)||0), t = travelOther(isPro, km), items = [];
  if (o === 'mensuel') {
    const M = S.mensuel, F = Math.max(0, parseFloat(M.prix)||0), inc = Math.max(0, parseInt(M.inclus,10)||0), xu = Math.max(0, parseFloat(M.extra)||0), xn = Math.max(0, count - inc);
    const sh = INCL.filter(i => M.incl[i.k]).map(i => i.s).concat(String(M.note || '').trim() ? [String(M.note).trim()] : []).join(', ');
    if (F) items.push({title:'Abonnement entretien mensuel', desc: sh ? `Inclus : ${sh}. Détail ci-dessous.` : 'Détail des prestations ci-dessous.', q:1, u:F, unit:'month'});
    const fl = FORMULAS[S.devis.formula].label;
    if (F) MACHINES.forEach(m => { const n = S.devis.qty[m.id]||0; if (n) items.push({title:`${m.name} : ${fl}`, desc:'Compris dans l’abonnement.', q:n, u:0, unit:'unit', incl:true}); });
    if (xn && xu) items.push({title:`Ergos au-delà des ${inc} inclus`, desc:'Nettoyage mensuel des ergos supplémentaires.', q:xn, u:xu, unit:'unit'});
  } else {
    const J = S.jours, d = Math.max(0, parseFloat(J.jours)||0), pj = Math.max(0, parseFloat(J.prixj)||0);
    if (d && pj) items.push({title:'Journée de nettoyage sur site', desc:'Intervention sur place, journée complète.', q:d, u:pj, unit:'day'});
    const fj = FORMULAS[S.devis.formula].label;
    MACHINES.forEach(m => { const n = S.devis.qty[m.id]||0; if (n) items.push({title:`${m.name} : ${fj}`, desc:'', q:n, u:m[S.devis.formula], unit:'unit'}); });
    J.lines.forEach(l => { const q = Math.max(0, parseFloat(l.qty)||0), u = Math.max(0, parseFloat(l.u)||0); if (q && u && String(l.label||'').trim()) items.push({title:String(l.label).trim(), desc:'', q, u, unit:l.unit || 'unit'}); });
  }
  items.push(...bx, ...customItems());
  const ok = items.length > 0;
  if (ok && t.v > 0) items.push({title:t.l, desc:'Frais de déplacement.', q:1, u:r2(t.v), unit:'unit'});
  const sub = ok ? r2(items.reduce((a,i) => a + i.q*i.u, 0)) : 0, rem = remise(sub), ht = r2(sub - rem.v), tva = r2(ht*0.2);
  return {offer:o, isPro, items, box:bx, sub, rem, ht, tva, ttc:r2(ht+tva), count, monthly:o === 'mensuel', months, travel:t.v, travelLabel:t.l, travelQuote:!!t.quote, ok};
}
function offerHeader(oc){
  if (oc.offer === 'mensuel') { const inc = INCL.filter(i => S.mensuel.incl[i.k]).map(i => i.l).concat(String(S.mensuel.note || '').trim() ? [String(S.mensuel.note).trim()] : []); const opt = (oc.box || []).map(i => i.title); return `Abonnement mensuel d’entretien, engagement ${oc.months} mois.` + (inc.length ? ` Compris chaque mois : ${inc.join(' ; ')}.` : '') + (opt.length ? ` Entretien de la box : ${opt.join(' ; ')}.` : '') + ' Montants indiqués par mois.'; }
  const extra = '';
  if (oc.offer === 'jours') return 'Pack jours : nettoyage sur site, chiffré sur devis.' + extra;
  return `Formule ${FORMULAS[S.devis.formula].label}. ${FORMULAS[S.devis.formula].desc}` + extra;
}
async function createQuote(){
  const oc = offerCalc();
  if (!S.client.qontoId) { setMsg('qqMsg', 'Lie d’abord le client à Qonto (étape Client).', 'err'); return; }
  if (!oc.ok) { setMsg('qqMsg', 'Le devis est vide : complète l’étape Devis.', 'err'); return; }
  if (boxIssues().length) { setMsg('qqMsg', 'Option cochée incomplète : ' + boxIssues().join(', ') + '. Complète-la ou décoche-la dans l’étape Devis.', 'err'); return; }
  if (S.qonto.quoteId && !(await askConfirm('Un devis Qonto existe déjà pour ce client. En créer un nouveau ?'))) return;
  const issue = S.devis.date || today();
  const input = {
    client_id: S.client.qontoId, currency:'EUR', issue_date: issue, expiry_date: plusDays(issue, 30),
    number: S.devis.num || undefined,
    header: offerHeader(oc),
    items: toQ(oc.items),
    ...qDiscount(oc, 'amount'),
    terms_and_conditions: CONDITIONS + (oc.monthly ? ` Facturation mensuelle, engagement ${oc.months} mois.` : '') + (oc.travelQuote ? ' Déplacement au-delà de 60 km chiffré séparément.' : ''),
    footer: 'GymRénov • 06 77 46 72 21 • gymrenov@gmail.com'
  };
  const btn = $('qQuoteBtn'); btn.disabled = true; setMsg('qqMsg', 'Création du devis dans Qonto…');
  try {
    const p = await qcall('create_quote', input);
    const id = findKey(p, ['id']);
    if (!id) { setMsg('qqMsg', 'Qonto a répondu sans identifiant de devis. Vérifie dans Qonto, menu Ventes, puis Devis.', 'err'); return; }
    S.qonto = {quoteId:String(id), quoteNumber:String(findKey(p, ['number']) || ''), quoteUrl:String(findKey(p, ['quote_url']) || ''), sentTo:''}; save();
    addHist({type:'devis', title:`Devis ${S.qonto.quoteNumber} créé dans Qonto (${OFFERS[oc.offer]})`, amount:oc.ht, monthly:oc.monthly, lines:histLines(oc.items)});
    setMsg('qqMsg', ''); renderEnvoi(); renderSummary();
  } catch(e) { setMsg('qqMsg', qerr(e, true), 'err'); }
  finally { btn.disabled = !mcp; }
}
const MOIS = ['janvier','février','mars','avril','mai','juin','juillet','août','septembre','octobre','novembre','décembre'];
const monthLabel = ym => { const [y,m] = ym.split('-').map(Number); return `${MOIS[m-1]} ${y}`; };
const lastDay = ym => { const [y,m] = ym.split('-').map(Number); return new Date(Date.UTC(y, m, 0)).toISOString().slice(0,10); };
let IBAN = '';
async function getIban(){
  if (IBAN) return IBAN;
  const p = await qcall('list_bank_accounts', {per_page:20});
  const acc = ((p && p.bank_accounts) || []).filter(a => !a.is_external_account && a.status !== 'closed');
  const main = acc.find(a => a.main) || acc[0];
  if (!main || !main.iban) throw {code:'tool_error', message:'aucun compte Qonto avec IBAN trouvé'};
  IBAN = main.iban; return IBAN;
}
function renderFacture(oc){
  oc = oc || offerCalc();
  const fm = $('f_month'); if (!fm.value) fm.value = today().slice(0,7);
  $('factMonthBox').style.display = oc.monthly ? '' : 'none';
  const amt = oc.isPro ? `${fmt(oc.ht)} HT` : `${fmt(oc.ttc)} TTC`;
  $('factHint').textContent = !S.client.qontoId ? 'Lie d’abord le client à Qonto (étape Client).'
    : oc.monthly ? `Chaque mois, crée la facture de l’abonnement (${amt}). Elle arrive en brouillon dans Qonto : tu la vérifies, puis tu la valides.`
    : `Quand le client a accepté le devis, crée la facture (${amt}). Elle reprend les mêmes lignes et arrive en brouillon dans Qonto : tu la vérifies, puis tu la valides.`;
  $('qInvBtn').textContent = oc.monthly ? `Créer la facture de ${monthLabel(fm.value)}` : 'Créer la facture dans Qonto';
  const L = $('factList'); L.innerHTML = '';
  S.factures.slice().reverse().slice(0, 12).forEach(f => {
    const d = document.createElement('div'); d.className = 'done';
    d.append(document.createTextNode(`Facture ${f.month ? monthLabel(f.month) + ' ' : ''}${f.number ? '(' + f.number + ') ' : ''}créée en brouillon. `));
    if (f.url) { const a = document.createElement('a'); a.href = f.url; a.target = '_blank'; a.rel = 'noopener'; a.textContent = 'Voir'; d.appendChild(a); }
    const del = document.createElement('button'); del.type = 'button'; del.className = 'linkbtn'; del.style.cssText = 'color:var(--rep);margin-left:12px'; del.textContent = 'Supprimer le brouillon';
    del.disabled = !mcp; del.onclick = () => deleteInvoice(f); d.appendChild(del);
    L.appendChild(d);
  });
}
async function createInvoice(){
  const oc = offerCalc();
  if (!S.client.qontoId) { setMsg('qiMsg', 'Lie d’abord le client à Qonto (étape Client).', 'err'); return; }
  if (!oc.ok) { setMsg('qiMsg', 'Le devis est vide : complète l’étape Devis.', 'err'); return; }
  const ym = oc.monthly ? ($('f_month').value || today().slice(0,7)) : '';
  if (oc.monthly && S.factures.some(f => f.month === ym && f.client === S.client.qontoId) && !(await askConfirm(`Une facture de ${monthLabel(ym)} existe déjà pour ce client. En créer une autre ?`))) return;
  if (!oc.monthly && S.factures.some(f => !f.month && f.client === S.client.qontoId && f.quote === S.qonto.quoteId) && !(await askConfirm('Une facture existe déjà pour ce devis. En créer une autre ?'))) return;
  const btn = $('qInvBtn'); btn.disabled = true; setMsg('qiMsg', 'Création de la facture dans Qonto…');
  try {
    const iban = await getIban();
    const issue = today();
    const input = {
      client_id:S.client.qontoId, currency:'EUR', issue_date:issue, due_date:plusDays(issue, oc.isPro ? 30 : 15), status:'draft',
      items: toQ(oc.items, oc.monthly ? ` : ${monthLabel(ym)}` : ''),
      payment_methods:{iban},
      ...qDiscount(oc, 'absolute'),
      header: oc.monthly ? `Abonnement mensuel d’entretien : ${monthLabel(ym)}.` : offerHeader(oc),
      footer:'GymRénov • 06 77 46 72 21 • gymrenov@gmail.com',
      terms_and_conditions: oc.isPro ? 'Règlement par virement à 30 jours.' : 'Règlement par virement à réception.'
    };
    if (oc.monthly) { input.performance_start_date = ym + '-01'; input.performance_end_date = lastDay(ym); }
    else if (S.qonto.quoteId) input.quote_id = S.qonto.quoteId;
    const p = await qcall('create_client_invoice', input);
    const id = findKey(p, ['id']);
    if (!id) { setMsg('qiMsg', 'Qonto a répondu sans identifiant de facture. Vérifie dans Qonto, menu Ventes, puis Factures.', 'err'); return; }
    S.factures.push({id:String(id), number:String(findKey(p, ['number']) || ''), url:String(findKey(p, ['invoice_url']) || ''), month:ym, client:S.client.qontoId, quote:S.qonto.quoteId || ''}); save();
    addHist({type:'facture', title:`Facture${ym ? ' de ' + monthLabel(ym) : ''} créée en brouillon`, amount:oc.ht, lines:histLines(oc.items), month:ym});
    setMsg('qiMsg', 'Facture créée en brouillon dans Qonto. Ouvre Qonto pour la vérifier et la valider.', 'good'); renderFacture(oc);
  } catch(e) { setMsg('qiMsg', qerr(e, true), 'err'); }
  finally { btn.disabled = !mcp; }
}
async function updateQuote(){
  const oc = offerCalc();
  if (!S.qonto.quoteId) return;
  if (!oc.ok) { setMsg('qqMsg', 'Le devis est vide : complète l’étape Devis.', 'err'); return; }
  if (boxIssues().length) { setMsg('qqMsg', 'Option cochée incomplète : ' + boxIssues().join(', ') + '. Complète-la ou décoche-la dans l’étape Devis.', 'err'); return; }
  if (!(await askConfirm(`Remplacer le contenu du devis ${S.qonto.quoteNumber || ''} dans Qonto par celui de l’appli ?`))) return;
  const btn = $('qUpdBtn'); btn.disabled = true; setMsg('qqMsg', 'Mise à jour du devis dans Qonto…');
  try {
    const input = {id:S.qonto.quoteId, header:offerHeader(oc), items:toQ(oc.items), footer:'GymRénov • 06 77 46 72 21 • gymrenov@gmail.com',
      terms_and_conditions: CONDITIONS + (oc.monthly ? ` Facturation mensuelle, engagement ${oc.months} mois.` : '') + (oc.travelQuote ? ' Déplacement au-delà de 60 km chiffré séparément.' : ''), ...qDiscount(oc, 'amount')};
    await qcall('update_quote', input);
    let check = '';
    try {
      const g = await qcall('get_quote', {id:S.qonto.quoteId});
      const q = (g && g.quote) || g || {};
      const n = Array.isArray(q.items) ? q.items.length : 0, tot = q.total_amount && q.total_amount.value;
      check = ` Qonto contient maintenant ${n} ligne${n>1?'s':''}` + (tot ? `, total ${fmt(parseFloat(tot))} TTC` : '') + '.';
      if (n !== input.items.length) { setMsg('qqMsg', `Qonto n’a pas pris toutes les lignes (${n} sur ${input.items.length}). Envoie une capture à Claude.`, 'err'); return; }
    } catch(e) {}
    setMsg('qqMsg', `Devis ${S.qonto.quoteNumber || ''} mis à jour.${check} Recharge la page Qonto pour voir la nouvelle version.`, 'good');
    addHist({type:'devis', title:`Devis ${S.qonto.quoteNumber || ''} mis à jour`, amount:oc.ht, monthly:oc.monthly, lines:histLines(oc.items)});
  } catch(e) { setMsg('qqMsg', qerr(e, true), 'err'); }
  finally { btn.disabled = !mcp; }
}
async function deleteQuote(){
  if (!S.qonto.quoteId) return;
  const num = S.qonto.quoteNumber || '';
  if (!(await askConfirm(`Supprimer définitivement le devis ${num} dans Qonto ? Cette action est irréversible.`))) return;
  const btn = $('qDelBtn'); btn.disabled = true; setMsg('qqMsg', 'Suppression du devis dans Qonto…');
  try {
    await qcall('delete_quote', {id:S.qonto.quoteId});
    S.qonto = {quoteId:'', quoteNumber:'', quoteUrl:'', sentTo:''}; save();
    setMsg('qqMsg', `Devis ${num} supprimé de Qonto. Tu peux en créer un nouveau.`, 'good');
    addHist({type:'devis', title:`Devis ${num} supprimé de Qonto`});
  } catch(e) {
    if (e && e.code === 'tool_error' && /404|not.?found|introuvable/i.test(String(e.message || ''))) {
      S.qonto = {quoteId:'', quoteNumber:'', quoteUrl:'', sentTo:''}; save();
      setMsg('qqMsg', `Le devis ${num} n’existe plus dans Qonto (déjà supprimé). L’appli l’a oublié.`, 'good');
    } else setMsg('qqMsg', qerr(e, true), 'err');
  }
  finally { btn.disabled = !mcp; renderEnvoi(); renderSummary(); }
}
async function deleteInvoice(f){
  if (!(await askConfirm(`Supprimer définitivement le brouillon de facture${f.month ? ' de ' + monthLabel(f.month) : ''} dans Qonto ?`))) return;
  setMsg('qiMsg', 'Suppression du brouillon dans Qonto…');
  try {
    await qcall('delete_client_invoice', {id:f.id});
    S.factures = S.factures.filter(x => x !== f); save();
    setMsg('qiMsg', 'Brouillon de facture supprimé.', 'good');
    addHist({type:'facture', title:`Brouillon de facture${f.month ? ' de ' + monthLabel(f.month) : ''} supprimé`});
  } catch(e) {
    const m = String((e && e.message) || '');
    if (e && e.code === 'tool_error' && /404|not.?found|introuvable/i.test(m)) { S.factures = S.factures.filter(x => x !== f); save(); setMsg('qiMsg', 'Cette facture n’existe plus dans Qonto. L’appli l’a retirée de la liste.', 'good'); }
    else if (e && e.code === 'tool_error') setMsg('qiMsg', 'Qonto refuse : cette facture a sans doute déjà été validée. Une facture validée ne se supprime pas, elle s’annule dans Qonto avec un avoir.', 'err');
    else setMsg('qiMsg', qerr(e, true), 'err');
  }
  finally { renderFacture(); }
}
async function sendQuote(){
  const to = $('s_email').value.trim();
  if (!S.qonto.quoteId) { setMsg('qsMsg', 'Crée d’abord le devis dans Qonto.', 'err'); return; }
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(to)) { setMsg('qsMsg', 'Indique une adresse e-mail valide.', 'err'); return; }
  if (!(await askConfirm(`Envoyer le devis ${S.qonto.quoteNumber || ''} à ${to} ?`))) return;
  const btn = $('qSendBtn'); btn.disabled = true; setMsg('qsMsg', 'Envoi par Qonto…');
  try {
    await qcall('send_quote', {id:S.qonto.quoteId, send_to:[to], copy_to_self:$('s_copy').checked, email_title:`Devis GymRénov ${S.qonto.quoteNumber || ''}`.trim(), email_body:`Bonjour,\n\nVeuillez trouver ci-joint notre devis pour l’entretien de vos ergomètres.\n\nBien cordialement,\nGymRénov\n06 77 46 72 21`});
    S.qonto.sentTo = to; save(); setMsg('qsMsg', `Devis envoyé à ${to}.`, 'good');
    addHist({type:'envoi', title:`Devis ${S.qonto.quoteNumber || ''} envoyé à ${to}`});
  } catch(e) { setMsg('qsMsg', qerr(e, true), 'err'); }
  finally { btn.disabled = !mcp; }
}
function renderEnvoi(){
  const oc = offerCalc(), n = counts();
  const amt = (oc.isPro ? fmt(oc.ht) + ' HT' : fmt(oc.ttc) + ' TTC') + (oc.monthly ? ' par mois' : '');
  $('envoiResume').textContent = oc.ok ? `${clientName() || 'Client sans nom'} : ${OFFERS[oc.offer]}${oc.offer === 'ergo' ? `, ${oc.count} ergo${oc.count>1?'s':''}` : ''}, ${amt}.` : 'Le devis est vide : complète l’étape Devis.';
  $('rapResume').textContent = S.inter.items.length ? `${S.inter.items.length} fiche${S.inter.items.length>1?'s':''} : ${n.ok} en bon état, ${n.surv} à surveiller, ${n.rep} à réparer.` : 'Aucune fiche : remplis l’étape Intervention.';
  $('pdfDevis').disabled = !oc.ok; $('pdfRapport').disabled = !S.inter.items.length;
  renderFacture(oc);
  $('qQuoteHint').textContent = S.client.qontoId ? `Client Qonto : ${S.client.qontoName || clientName()}. Le devis reprend les lignes ci-dessus, remises incluses dans les prix.` : 'Le client doit d’abord être lié à Qonto (étape Client).';
  $('qQuoteBtn').textContent = S.qonto.quoteId ? 'Créer un nouveau devis dans Qonto' : 'Créer le devis dans Qonto';
  $('qQuoteBtn').className = S.qonto.quoteId ? 'ghost full' : 'btn full';
  $('qUpdBtn').style.display = S.qonto.quoteId ? '' : 'none';
  $('qUpdBtn').textContent = `Mettre à jour le devis ${S.qonto.quoteNumber || ''} dans Qonto`.replace('  ', ' ');
  $('qUpdBtn').disabled = !mcp;
  $('qDelBtn').style.display = S.qonto.quoteId ? '' : 'none';
  $('qDelBtn').textContent = `Supprimer le devis ${S.qonto.quoteNumber || ''} dans Qonto`.replace('  ', ' ');
  $('qDelBtn').disabled = !mcp;
  $('qForgetBtn').style.display = S.qonto.quoteId ? '' : 'none';
  const D = $('qQuoteDone'); D.innerHTML = '';
  if (S.qonto.quoteId) {
    const d = document.createElement('div'); d.className = 'done';
    d.append(document.createTextNode(`Devis ${S.qonto.quoteNumber || ''} créé dans Qonto. `));
    if (S.qonto.quoteUrl) { const a = document.createElement('a'); a.href = S.qonto.quoteUrl; a.target = '_blank'; a.rel = 'noopener'; a.textContent = 'Voir le devis'; d.appendChild(a); }
    D.appendChild(d);
  }
  $('sendBox').style.display = S.qonto.quoteId ? '' : 'none';
  if (!$('s_email').value) $('s_email').value = S.client.email || '';
  if (!mcp) { $('qQuoteBtn').disabled = true; $('qSendBtn').disabled = true; $('qInvBtn').disabled = true; }
}

// ================= PDF =================
const clean = s => String(s || '').replace(/[\u202F\u00A0]/g, ' ');
const frDate = iso => { if (!iso) return ''; const [y,m,d] = iso.split('-'); return `${d}/${m}/${y}`; };
function clientLines(){ const C = S.client, a = []; if (C.type === 'pro' && C.contact) a.push(`À l’attention de ${C.contact}`); if (C.rue) a.push(C.rue); if (C.cp || C.ville) a.push(`${C.cp} ${C.ville}`.trim()); if (C.tel) a.push(C.tel); if (C.email) a.push(C.email); return a; }
function pdfHead(doc, title, rightLines){
  const W = 210, M = 16, OR = [228,80,27], INK = [31,32,35], G = [94,98,103];
  doc.setFont('helvetica','bold'); doc.setFontSize(24); doc.setTextColor(...INK); doc.text('Gym', M, 24);
  doc.setTextColor(...OR); doc.text('Rénov', M + doc.getTextWidth('Gym'), 24);
  doc.setFont('helvetica','normal'); doc.setFontSize(9); doc.setTextColor(...G);
  doc.text('Nettoyage, désinfection et entretien de matériel sportif', M, 30); doc.text('06 77 46 72 21  •  gymrenov@gmail.com', M, 35);
  doc.setFont('helvetica','bold'); doc.setFontSize(16); doc.setTextColor(...INK); doc.text(title, W-M, 22, {align:'right'});
  doc.setFont('helvetica','normal'); doc.setFontSize(9); doc.setTextColor(...G); rightLines.forEach((l,i) => doc.text(clean(l), W-M, 28 + i*5, {align:'right'}));
  doc.setDrawColor(...OR); doc.setLineWidth(0.8); doc.line(M, 40, W-M, 40);
  let y = 49; doc.setFont('helvetica','bold'); doc.setFontSize(9); doc.setTextColor(...OR); doc.text(S.client.type === 'pro' ? 'CLIENT PROFESSIONNEL' : 'CLIENT PARTICULIER', M, y);
  doc.setFontSize(11); doc.setTextColor(...INK); y += 6; doc.text(clean(clientName() || '—'), M, y);
  doc.setFont('helvetica','normal'); doc.setFontSize(9.5); doc.setTextColor(...G); clientLines().forEach(l => { y += 5; doc.text(clean(l), M, y); });
  return y;
}
function pdfFoot(doc, leftBoxLabel, y){
  const W = 210, M = 16, G = [94,98,103];
  y = Math.max(y + 8, 240); if (y > 262) { doc.addPage(); y = 30; }
  doc.setDrawColor(210,210,205); doc.setLineWidth(0.3); doc.roundedRect(M, y, 84, 30, 2, 2); doc.roundedRect(W-M-84, y, 84, 30, 2, 2);
  doc.setFontSize(8.5); doc.setTextColor(...G); doc.text(leftBoxLabel, M+3, y+6); doc.text('Signature GymRénov', W-M-81, y+6);
  const pages = doc.getNumberOfPages();
  for (let i=1;i<=pages;i++){ doc.setPage(i); doc.setFontSize(8); doc.setTextColor(...G); doc.text(`GYMRÉNOV  •  06 77 46 72 21  •  gymrenov@gmail.com  •  ${i}/${pages}`, W/2, 289, {align:'center'}); }
}
function buildDevisPdf(){
  const { jsPDF } = window.jspdf; const doc = new jsPDF({unit:'mm', format:'a4'});
  const c = calc(), oc = offerCalc(), isPro = oc.isPro, k = isPro ? 1 : 1.2, W = 210, M = 16, OR = [228,80,27], INK = [31,32,35], G = [94,98,103], f = n => clean(fmt(n));
  let y = pdfHead(doc, 'DEVIS', [`N° ${S.devis.num || ''}`, `Date : ${frDate(S.devis.date)}  •  Validité : 30 jours`]);
  const title = oc.offer === 'mensuel' ? `Offre : Abonnement mensuel (engagement ${oc.months} mois)` : oc.offer === 'jours' ? 'Offre : Pack jours, nettoyage sur site' : `Offre : Pack ergo, formule ${FORMULAS[S.devis.formula].label}`;
  const sub = oc.offer === 'mensuel' ? 'Un prix fixe par mois, tout compris. Détail de ce qui est inclus sous le tableau.' : oc.offer === 'jours' ? 'Intervention sur place à la journée, avec le matériel indiqué.' : FORMULAS[S.devis.formula].desc;
  y += 10; doc.setFillColor(251,234,226); doc.roundedRect(M, y-5, W-2*M, 18, 2, 2, 'F');
  doc.setFont('helvetica','bold'); doc.setFontSize(11); doc.setTextColor(...INK); doc.text(clean(title), M+4, y+1);
  doc.setFont('helvetica','normal'); doc.setFontSize(8.5); doc.setTextColor(...G); doc.text(doc.splitTextToSize(clean(sub), W-2*M-8), M+4, y+6);
  y += 18;
  let body;
  if (oc.offer === 'ergo' && c.count) {
    body = c.lines.map(l => [l.m.name, String(l.q), f(r2(l.u*k)), f(r2(l.t*k))]);
    c.discounts.forEach(d => body.push([{content:d.label, styles:{textColor:OR}}, '', '', {content:'-'+f(r2(d.v*k)), styles:{textColor:OR}}]));
    oc.box.forEach(i => body.push([clean(i.title), String(i.q).replace('.',','), i.u === 0 ? '' : f(r2(i.u*k)), i.u === 0 ? 'inclus' : f(r2(i.q*i.u*k))]));
    customItems().forEach(i => body.push([clean(i.title), String(i.q).replace('.',','), i.u === 0 ? '' : f(r2(i.u*k)), i.u === 0 ? 'inclus' : f(r2(i.q*i.u*k))]));
    body.push([c.travelLabel, '', '', c.travelQuote ? 'sur devis' : c.travel === 0 ? 'offert' : f(r2(c.travel*k))]);
  } else {
    body = oc.items.map(i => [clean(i.title), String(i.q).replace('.',','), i.u === 0 ? '' : f(r2(i.u*k)), i.u === 0 ? 'inclus' : f(r2(i.q*i.u*k))]);
    if (oc.travel === 0) body.push([clean(oc.travelLabel), '', '', oc.travelQuote ? 'sur devis' : 'inclus']);
  }
  if (oc.rem.v) body.push([{content:clean(oc.rem.label), styles:{textColor:OR}}, '', '', {content:'-'+f(r2(oc.rem.v*k)), styles:{textColor:OR}}]);
  const per = oc.monthly ? ' / mois' : '';
  doc.autoTable({startY:y, margin:{left:M, right:M}, head:[['Prestation','Qté', isPro ? 'PU HT' : 'PU TTC', (isPro ? 'Total HT' : 'Total TTC') + per]], body, theme:'plain',
    styles:{font:'helvetica', fontSize:9.5, textColor:INK, cellPadding:{top:2.6,bottom:2.6,left:3,right:3}, lineColor:[225,225,220], lineWidth:{bottom:0.2}},
    headStyles:{fillColor:INK, textColor:[255,255,255], fontStyle:'bold'}, columnStyles:{1:{halign:'center', cellWidth:16}, 2:{halign:'right', cellWidth:28}, 3:{halign:'right', cellWidth:34}}});
  y = doc.lastAutoTable.finalY + 6;
  const tots = isPro ? [['Total HT' + per, f(oc.ht), true], ['TVA 20 %', f(oc.tva), false], ['Total TTC' + per, f(oc.ttc), true]] : [['Total TTC' + per, f(oc.ttc), true], ['dont TVA 20 %', f(oc.tva), false]];
  if (oc.monthly) tots.push([`Sur ${oc.months} mois`, f(r2((isPro ? oc.ht : oc.ttc) * oc.months)) + (isPro ? ' HT' : ' TTC'), false]);
  tots.forEach(([a,b,bold]) => {
    doc.setFont('helvetica', bold ? 'bold' : 'normal'); doc.setFontSize(bold ? 12 : 10); doc.setTextColor(...(a.startsWith('Total TTC') ? OR : INK));
    doc.text(a, W-M-52, y, {align:'right'}); doc.text(b, W-M-3, y, {align:'right'}); y += 6.5; });
  if (oc.monthly) {
    y += 3; doc.setFont('helvetica','bold'); doc.setFontSize(9.5); doc.setTextColor(...INK); doc.text('Compris chaque mois', M, y); y += 5;
    doc.setFont('helvetica','normal'); doc.setFontSize(9); doc.setTextColor(...INK);
    INCL.filter(i => S.mensuel.incl[i.k]).forEach(i => { const ls = doc.splitTextToSize('•  ' + clean(i.l), W-2*M); doc.text(ls, M, y); y += ls.length*4.4; });
    const inc = parseInt(S.mensuel.inclus,10) || 0;
    if (S.mensuel.extra) { const ls = doc.splitTextToSize(clean(`Jusqu’à ${inc} ergos inclus ; au-delà, ${fmt(parseFloat(S.mensuel.extra)||0)} HT par ergo et par mois.`), W-2*M); doc.setTextColor(...G); doc.text(ls, M, y); y += ls.length*4.4; }
  }
  y += 4; doc.setFont('helvetica','bold'); doc.setFontSize(9.5); doc.setTextColor(...INK); doc.text('Conditions', M, y); y += 5;
  doc.setFont('helvetica','normal'); doc.setFontSize(8.5); doc.setTextColor(...G);
  const ls = doc.splitTextToSize(CONDITIONS + (oc.monthly ? ` Facturation mensuelle, engagement ${oc.months} mois.` : '') + (isPro ? ' Règlement à 30 jours.' : ' Règlement à l’intervention.'), W-2*M); doc.text(ls, M, y); y += ls.length*4.2;
  pdfFoot(doc, 'Bon pour accord : date, nom et signature du client', y);
  return doc;
}
function buildRapportPdf(){
  const { jsPDF } = window.jspdf; const doc = new jsPDF({unit:'mm', format:'a4'});
  const W = 210, M = 16, INK = [31,32,35], G = [94,98,103], LINE = [225,225,220], bottom = 272;
  let y = pdfHead(doc, 'RAPPORT D’INTERVENTION', [`Date : ${frDate(S.inter.date)}`].concat(S.inter.tech ? [`Technicien : ${S.inter.tech}`] : []));
  const c = counts(); y += 9;
  doc.setFillColor(251,234,226); doc.roundedRect(M, y, W-2*M, 20, 2, 2, 'F');
  doc.setFont('helvetica','bold'); doc.setFontSize(11); doc.setTextColor(...INK);
  doc.text(`Formule : ${FORMULAS[S.devis.formula].label}`, M+4, y+7);
  const nn = S.inter.items.length; doc.text(`${nn} ergomètre${nn>1?'s':''} traité${nn>1?'s':''}`, W-M-4, y+7, {align:'right'});
  let bx = M+4;
  [['ok',c.ok],['surv',c.surv],['rep',c.rep]].forEach(([k,n]) => { const e = ETATS[k], t = `${e.l} : ${n}`; doc.setFontSize(9); const w = doc.getTextWidth(t) + 6; doc.setFillColor(...e.bg); doc.roundedRect(bx, y+11, w, 6, 1.5, 1.5, 'F'); doc.setTextColor(...e.c); doc.text(t, bx+3, y+15.2); bx += w + 4; });
  y += 28;
  const ensure = h => { if (y + h > bottom) { doc.addPage(); y = 22; } };
  S.inter.items.forEach((it, idx) => {
    const m = model(it.model), e = ETATS[it.etat], keys = tasksFor(it);
    const done = keys.filter(k => it.done[k]).map(k => TASKS[k].l), notDone = keys.filter(k => !it.done[k]).map(k => TASKS[k].l);
    doc.setFont('helvetica','normal'); doc.setFontSize(9);
    const dL = doc.splitTextToSize(clean(`Réalisé : ${done.length ? done.join(', ') : 'aucun travail coché'}.`), W-2*M-8);
    const nL = notDone.length ? doc.splitTextToSize(clean(`Non réalisé : ${notDone.join(', ')}.`), W-2*M-8) : [];
    const oL = it.note ? doc.splitTextToSize(clean(`Remarque : ${it.note}`), W-2*M-8) : [];
    const ph = photos[it.id] || [], h = 12 + (dL.length + nL.length + oL.length) * 4.3 + (ph.length ? 38 : 0) + 6;
    ensure(Math.min(h, bottom - 22));
    doc.setDrawColor(...LINE); doc.setLineWidth(0.3); doc.line(M, y, W-M, y);
    doc.setFillColor(...e.c); doc.rect(M, y+2, 1.4, h-6, 'F');
    doc.setFont('helvetica','bold'); doc.setFontSize(11); doc.setTextColor(...INK);
    const title = clean(`${idx+1}. ${it.rep || m.fam}`), tw = doc.getTextWidth(title); doc.text(title, M+5, y+7.5);
    doc.setFont('helvetica','normal'); doc.setFontSize(9); doc.setTextColor(...G); doc.text(clean(m.name), M+5+tw+4, y+7.5);
    doc.setFont('helvetica','bold'); const ew = doc.getTextWidth(e.l) + 6; doc.setFillColor(...e.bg); doc.roundedRect(W-M-ew, y+3, ew, 6.2, 1.5, 1.5, 'F'); doc.setTextColor(...e.c); doc.text(e.l, W-M-ew+3, y+7.4);
    let yy = y + 13.5; doc.setFont('helvetica','normal'); doc.setTextColor(...INK); doc.text(dL, M+5, yy); yy += dL.length*4.3;
    if (nL.length) { doc.setTextColor(...G); doc.text(nL, M+5, yy); yy += nL.length*4.3; }
    if (oL.length) { doc.setFont('helvetica','bold'); doc.setTextColor(...e.c); doc.text(oL, M+5, yy); doc.setFont('helvetica','normal'); yy += oL.length*4.3; }
    if (ph.length) { let px = M+5; yy += 1; ph.forEach(p => { let hh = 34, ww = hh*p.w/p.h; if (ww > 52) { ww = 52; hh = ww*p.h/p.w; } try { doc.addImage(p.src, 'JPEG', px, yy, ww, hh); } catch(err) {} px += ww + 4; }); yy += 36; }
    y = yy + 4;
  });
  const bxDone = boxItems();
  const bxInc = [];
  if (bxInc.length) bxInc.forEach(l => bxDone.push({title:l, q:1, unit:'forfait'}));
  if (bxDone.length) { doc.setFontSize(9.5); const bl = doc.splitTextToSize(clean('Réalisé : ' + bxDone.map(i => i.unit === 'square_meter' ? `${i.title.replace(' (m²)','')} (${String(i.q).replace('.',',')} m²)` : i.unit === 'unit' && i.q > 1 ? `${i.title} (${i.q})` : i.title).join(', ') + '.'), W-2*M); ensure(12 + bl.length*4.6); doc.setDrawColor(...LINE); doc.line(M, y, W-M, y); y += 7; doc.setFont('helvetica','bold'); doc.setTextColor(...INK); doc.text('Entretien de la box', M, y); y += 5.5; doc.setFont('helvetica','normal'); doc.text(bl, M, y); y += bl.length*4.6 + 2; }
  if (S.inter.obs) { doc.setFontSize(9.5); const ol = doc.splitTextToSize(clean(S.inter.obs), W-2*M); ensure(12 + ol.length*4.6); doc.setDrawColor(...LINE); doc.line(M, y, W-M, y); y += 7; doc.setFont('helvetica','bold'); doc.setTextColor(...INK); doc.text('Observations générales', M, y); y += 5.5; doc.setFont('helvetica','normal'); doc.text(ol, M, y); y += ol.length*4.6; }
  pdfFoot(doc, 'Visa du client : date, nom et signature', y);
  return doc;
}
const safeName = () => (clientName() || 'client').normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/[^A-Za-z0-9]+/g,'_').replace(/^_|_$/g,'') || 'client';
async function savePdf(build, filename, publish){
  if (!window.jspdf || !window.jspdf.jsPDF) { setMsg('msg', 'Le générateur de PDF ne s’est pas chargé. Recharge la page.', 'err'); return; }
  try {
    const doc = build(); doc.save(filename.replace(/[^\w.-]+/g, '_'));
    if (publish && isSaved()) {
      setMsg('msg', 'PDF téléchargé. Copie dans l’espace client…');
      const r = await api('doc', {cid:S.cid, ...publish, pdf: doc.output('datauristring')});
      setMsg('msg', r.ok ? 'PDF téléchargé et visible dans l’espace client.' : 'PDF téléchargé, mais pas copié dans l’espace client : ' + r.error, r.ok ? 'good' : 'err');
    } else setMsg('msg', 'PDF téléchargé.', 'good');
  } catch(e) { setMsg('msg', 'Le PDF n’a pas pu être créé : ' + String(e && e.message || e), 'err'); }
}

// ================= Fiches clients et historique (enregistrées sur le site) =================
var CLIENTS = {}, CLIENT_ORDER = [], HIST = [], EQUIP = [], PLANNED = [], PORTAL = null, syncTimer = null, pushing = Promise.resolve(), loaded = false;
const isSaved = () => /^\d+$/.test(String(S.cid || ''));
function wsData(){ const o = JSON.parse(JSON.stringify(S)); delete o.step; delete o.cid; return o; }
function setSync(st, extra){
  $('syncState').textContent = st === 'ok' ? 'Fiches enregistrées sur le site : tu les retrouves sur le téléphone, l’ordinateur et dans l’administration.'
    : st === 'saving' ? 'Enregistrement…'
    : st === 'err' ? 'Enregistrement impossible pour le moment (' + (extra || 'connexion') + '). Garde la page ouverte : l’appli réessaie toute seule.'
    : st === 'loading' ? 'Chargement des fiches…'
    : 'Nouvelle fiche : elle s’enregistre dès que le nom du client est rempli.';
}
function isRegistered(){ return !!(clientName() || S.client.qontoId || isSaved()); }
function syncClient(){
  if (!loaded || !S.cid || !isRegistered()) return;
  if (isSaved() && CLIENTS[S.cid]) { CLIENTS[S.cid].name = clientName() || CLIENTS[S.cid].name; CLIENTS[S.cid].offer = S.devis.offer; }
  clearTimeout(syncTimer); syncTimer = setTimeout(pushClient, 900);
}
function pushClient(){
  clearTimeout(syncTimer);
  pushing = pushing.then(async () => {
    if (!S.cid || !isRegistered()) return;
    const cid = S.cid, snap = wsData();
    try {
      setSync('saving');
      const r = await api('save', {cid, ws: snap});
      if (!r.ok) { setSync('err', r.error); return; }
      if (r.skipped) { setSync('new'); return; }
      if (r.note) setMsg('qcMsg', r.note, 'err');
      if (S.cid === cid && r.cid !== cid) { S.cid = r.cid; rememberCid(); }
      CLIENTS[r.cid] = {id:r.cid, name: snap.client && (snap.client.type === 'part' ? `${snap.client.prenom} ${snap.client.nomf}`.trim() : snap.client.nom) || 'Client sans nom', offer: snap.devis.offer, updated: r.updated};
      if (!CLIENT_ORDER.includes(r.cid)) CLIENT_ORDER.unshift(r.cid);
      if (r.created) { HIST = []; renderHist(); loadMeta(); }
      setSync('ok'); renderClients();
    } catch(e) { setSync('err', e.message); clearTimeout(syncTimer); syncTimer = setTimeout(pushClient, 8000); }
  });
  return pushing;
}
function rememberCid(){ try { localStorage.setItem('gymrenov-last', S.cid); history.replaceState(null, '', '?c=' + encodeURIComponent(S.cid)); } catch(e) {} }
function renderClients(){
  const L = $('clList'); L.innerHTML = '';
  const q = ($('clFilter').value || '').trim().toLowerCase();
  $('clFilter').hidden = CLIENT_ORDER.length < 6;
  const ids = CLIENT_ORDER.filter(cid => CLIENTS[cid] && (!q || String(CLIENTS[cid].name || '').toLowerCase().includes(q)));
  if (!ids.length) { const p = document.createElement('p'); p.className = 'hint'; p.style.margin = '0'; p.textContent = q ? 'Aucun client ne correspond.' : 'Aucune fiche pour l’instant : remplis le client ci-dessous, sa fiche se crée toute seule.'; L.appendChild(p); return; }
  ids.slice(0, q ? 50 : 12).forEach(cid => {
    const m = CLIENTS[cid], b = document.createElement('button'); b.type = 'button'; b.className = 'res';
    b.setAttribute('aria-current', String(cid === S.cid));
    const a = document.createElement('span'); a.textContent = m.name || 'Client sans nom';
    const sm = document.createElement('small'); sm.textContent = `${OFFERS[m.offer] || ''}${m.updated ? (m.offer ? ' · ' : '') + frDate(m.updated.slice(0,10)) : ''}`;
    b.append(a, sm); b.onclick = () => { if (cid !== S.cid) openClient(cid); }; L.appendChild(b);
  });
  if (!q && ids.length > 12) { const p = document.createElement('p'); p.className = 'hint'; p.textContent = `${ids.length - 12} autres fiches : utilise le filtre.`; L.appendChild(p); }
}
function mergeWs(ws){
  const b = blank(); ws = ws || {};
  return {...b, ...ws, client:{...b.client, ...(ws.client||{})}, devis:{...b.devis, ...(ws.devis||{})}, inter:{...b.inter, ...(ws.inter||{})}, qonto:{...b.qonto, ...(ws.qonto||{})},
    mensuel:{...b.mensuel, ...(ws.mensuel||{}), incl:{...b.mensuel.incl, ...((ws.mensuel||{}).incl||{})}, v2:true}, jours:{...b.jours, ...(ws.jours||{})}, box: ws.box || {}, factures: ws.factures || []};
}
function refreshAll(){
  Object.entries(CF).forEach(([id,k]) => $(id).value = S.client[k] || '');
  fillDevisInputs(); $('i_date').value = S.inter.date || ''; $('i_tech').value = S.inter.tech || ''; $('i_obs').value = S.inter.obs || '';
  $('f_month').value = ''; $('s_email').value = ''; $('qSearch').value = ''; $('qResults').innerHTML = '';
  ['qMsg','qcMsg','qqMsg','qsMsg','qiMsg','msg','interMsg'].forEach(id => setMsg(id, ''));
  renderClient(); renderDevis(); renderList(); renderNav(); renderEnvoi(); renderClients(); renderPlan(); renderPortal();
  if (!mcp) renderQStatus();
}
function applyLoad(r){
  EQUIP = r.equipment || []; PLANNED = r.planned || []; HIST = r.hist || []; PORTAL = r.portal || null;
}
async function openClient(cid, step){
  await pushClient();
  setSync('loading');
  let r;
  try { r = await api('load', {cid}); } catch(e) { setSync('err', e.message); return; }
  if (!r.ok) { setSync('err', r.error); if (r.error && /introuvable/.test(r.error)) { delete CLIENTS[cid]; renderClients(); } return; }
  const tech = S.inter.tech;
  S = mergeWs(r.ws); S.client = {...S.client, ...r.client}; S.cid = String(cid); S.step = step || 'client';
  if (!S.inter.tech) S.inter.tech = tech;
  applyLoad(r);
  // Client créé depuis l'administration : ses machines deviennent les fiches d'intervention.
  if (!S.inter.items.length && EQUIP.length) itemsFromEquip();
  Object.keys(photos).forEach(k => delete photos[k]);
  rememberCid(); refreshAll(); renderHist(); setSync('ok'); window.scrollTo(0,0);
}
async function loadMeta(){
  if (!isSaved()) return;
  try { const r = await api('load', {cid:S.cid}); if (r.ok) { applyLoad(r); renderHist(); renderPlan(); renderPortal(); } } catch(e) {}
}
async function newClient(){
  await pushClient();
  const tech = S.inter.tech; S = blank(); S.cid = newCid(); S.inter.tech = tech; S.mensuel.v2 = true;
  EQUIP = []; PLANNED = []; HIST = []; PORTAL = null;
  Object.keys(photos).forEach(k => delete photos[k]);
  try { localStorage.removeItem('gymrenov-last'); history.replaceState(null, '', 'app.php'); } catch(e) {}
  refreshAll(); renderHist(); setSync('new'); go('client');
}
async function deleteClientFiche(){
  const name = clientName() || 'ce client';
  if (!isSaved()) { await newClient(); return; }
  if (!(await askConfirm(`Supprimer la fiche de ${name} et son historique ? Rien n’est supprimé dans Qonto.`, 'Supprimer'))) return;
  clearTimeout(syncTimer);
  try {
    const r = await api('delete', {cid:S.cid});
    if (!r.ok) { setMsg('qcMsg', r.error, 'err'); go('client'); return; }
  } catch(e) { setMsg('qcMsg', e.message, 'err'); return; }
  delete CLIENTS[S.cid]; CLIENT_ORDER = CLIENT_ORDER.filter(x => x !== S.cid);
  S.cid = newCid(); await newClient();
}
async function addHist(entry){
  entry.t = new Date().toISOString();
  if (!isSaved()) await pushClient();
  if (!isSaved()) { HIST.push(entry); renderHist(); return; }
  try {
    const r = await api('hist_add', {cid:S.cid, entry});
    if (r.ok) { entry.id = r.id; entry.t = r.t; } else setSync('err', r.error);
  } catch(e) { setSync('err', e.message); }
  HIST.push(entry); renderHist(); save();
}
const histLines = items => (items || []).map(i => ({t:i.title, q:i.q, u:i.u}));
function interSnapshot(){ return {inter: JSON.parse(JSON.stringify(S.inter)), formula: S.devis.formula, box: JSON.parse(JSON.stringify(S.box || {}))}; }
function renderHist(){
  const L = $('histList'); L.innerHTML = '';
  if (!HIST.length) { const p = document.createElement('p'); p.className = 'hint'; p.style.margin = '0'; p.textContent = 'Rien pour l’instant. Les devis, factures et interventions de ce client s’ajouteront ici.'; L.appendChild(p); return; }
  const BADGE = {devis:'Devis', facture:'Facture', inter:'Intervention', envoi:'Envoi'};
  HIST.slice().reverse().forEach(e => {
    const d = document.createElement('details'); d.className = 'h';
    const sm = document.createElement('summary');
    const b = document.createElement('span'); b.className = 'bd'; b.textContent = BADGE[e.type] || 'Note';
    const t = document.createElement('span'); t.className = 'ht'; t.textContent = e.title || '';
    const dt = document.createElement('span'); dt.className = 'hd'; dt.textContent = frDate(String(e.t || '').slice(0,10));
    sm.append(b, t, dt); d.appendChild(sm);
    const ul = document.createElement('ul');
    if (e.amount !== undefined) { const li = document.createElement('li'); li.textContent = `Montant : ${fmt(e.amount)} HT${e.monthly ? ' par mois' : ''}`; ul.appendChild(li); }
    (e.lines || []).forEach(l => { const li = document.createElement('li'); li.textContent = `${String(l.q).replace('.',',')} × ${l.t}${l.u === 0 ? ' : inclus' : ' : ' + fmt(r2(l.q*l.u)) + ' HT'}`; ul.appendChild(li); });
    if (e.type === 'inter' && e.snap) {
      const items = (e.snap.inter && e.snap.inter.items) || [];
      items.forEach(it => { const m = model(it.model) || {name:''}; const li = document.createElement('li'); li.textContent = `${it.rep || m.name} (${m.name}) : ${(ETATS[it.etat] || {}).l || ''}${it.note ? ' : ' + it.note : ''}`; ul.appendChild(li); });
      if (e.snap.inter && e.snap.inter.obs) { const li = document.createElement('li'); li.textContent = `Observations : ${e.snap.inter.obs}`; ul.appendChild(li); }
    }
    if (ul.children.length) d.appendChild(ul);
    if (e.type === 'inter' && e.snap) {
      const btn = document.createElement('button'); btn.type = 'button'; btn.className = 'ghost full'; btn.textContent = 'Télécharger ce rapport (sans les photos)';
      btn.onclick = () => savePdf(() => withSnap(e.snap, buildRapportPdf), `Rapport_GymRenov_${safeName()}_${(e.snap.inter && e.snap.inter.date) || ''}.pdf`);
      d.appendChild(btn);
      if (e.intervention_id) { const a = document.createElement('a'); a.href = 'intervention.php?id=' + encodeURIComponent(e.intervention_id); a.className = 'linkbtn'; a.style.display = 'inline-block'; a.style.marginTop = '8px'; a.textContent = 'Voir le compte rendu dans l’administration'; d.appendChild(a); }
    }
    L.appendChild(d);
  });
}
function withSnap(snap, fn){
  const keep = {inter:S.inter, formula:S.devis.formula, box:S.box}, keepPh = {...photos};
  S.inter = snap.inter; S.devis.formula = snap.formula; S.box = snap.box || {}; Object.keys(photos).forEach(k => delete photos[k]);
  try { return fn(); } finally { S.inter = keep.inter; S.devis.formula = keep.formula; S.box = keep.box; Object.assign(photos, keepPh); }
}

// ----- Lien avec le planning et le matériel du site -----
function itemsFromEquip(){
  let added = 0;
  EQUIP.forEach(eq => {
    if (S.inter.items.some(i => String(i.eqId) === String(eq.id))) return;
    const m = model(eq.model) || MACHINES[0];
    S.inter.items.push({id:uid(), eqId:eq.id, model:m.id, rep:eq.label || m.fam, done:{}, etat:eq.state || 'ok', note:''}); added++;
  });
  return added;
}
function renderPlan(){
  const sel = $('i_plan'); sel.innerHTML = '';
  const o0 = document.createElement('option'); o0.value = ''; o0.textContent = isSaved() ? 'Automatique : celle prévue ce jour-là, sinon une nouvelle' : 'Nouvelle intervention';
  sel.appendChild(o0);
  PLANNED.forEach(p => { const o = document.createElement('option'); o.value = p.id; o.textContent = `${frDate(p.date)}${p.time ? ' ' + p.time.slice(0,5) : ''} : ${p.title}`; sel.appendChild(o); });
  if (S.inter.planId && !PLANNED.some(p => String(p.id) === String(S.inter.planId))) S.inter.planId = '';
  if (!S.inter.planId) { const same = PLANNED.find(p => p.date === S.inter.date); if (same) S.inter.planId = String(same.id); }
  sel.value = S.inter.planId || '';
  $('fromEquip').style.display = EQUIP.length ? '' : 'none';
}
function renderPortal(){
  const P = $('portalInfo'); P.innerHTML = '';
  if (!isSaved()) { P.textContent = 'La fiche sera aussi visible dans Administration → Clients dès que le nom est rempli.'; return; }
  const a = document.createElement('a'); a.href = 'client.php?id=' + encodeURIComponent(S.cid); a.textContent = 'Fiche complète du client (matériel, accès à l’espace client)';
  P.append(PORTAL && PORTAL.access ? `Espace client : actif (${PORTAL.email}). ` : 'Espace client : pas encore d’accès. ', a);
}
function bindExtra(){
  $('i_plan').addEventListener('change', () => {
    S.inter.planId = $('i_plan').value;
    const p = PLANNED.find(x => String(x.id) === S.inter.planId);
    if (p) { S.inter.date = p.date; $('i_date').value = p.date; }
    save();
  });
  $('i_date').addEventListener('change', () => { if (!S.inter.planId) renderPlan(); });
  $('i_tech').addEventListener('change', () => { try { localStorage.setItem('gymrenov-tech', S.inter.tech || ''); } catch(e) {} });
  $('fromEquip').onclick = () => { const n = itemsFromEquip(); save(); renderList(); renderSummary(); $('fromDevisHint').textContent = n ? `${n} fiche${n>1?'s':''} ajoutée${n>1?'s':''} depuis le matériel du client.` : 'Toutes les machines du client ont déjà leur fiche.'; };
  $('clFilter').addEventListener('input', renderClients);
}
async function saveIntervention(){
  if (!S.inter.items.length && !boxItems().length) { setMsg('interMsg', 'Rien à enregistrer : crée d’abord les fiches des ergos.', 'err'); return; }
  if (!isSaved()) { await pushClient(); if (!isSaved()) { setMsg('interMsg', 'Remplis d’abord le nom du client (étape Client).', 'err'); return; } }
  const btn = $('interSave'); btn.disabled = true; setMsg('interMsg', 'Enregistrement de l’intervention, des photos et du rapport…');
  const n = counts(), nb = S.inter.items.length;
  let pdf = '';
  try { pdf = buildRapportPdf().output('datauristring'); } catch(e) {}
  const ph = {}; Object.entries(photos).forEach(([k, list]) => { if (list && list.length) ph[k] = list.map(p => p.src); });
  const taskLabels = {}; Object.entries(TASKS).forEach(([k, t]) => taskLabels[k] = t.l);
  let r;
  try {
    r = await api('inter', {cid:S.cid, intervention_id:S.inter.planId || '', date:S.inter.date, tech:S.inter.tech, obs:S.inter.obs, formula:S.devis.formula,
      items:S.inter.items.map(it => ({...it, done: Object.fromEntries(tasksFor(it).filter(k => it.done[k]).map(k => [k, true]))})),
      taskLabels, boxLines: boxItems().map(i => i.title), photos: ph, pdf});
  } catch(e) { r = {ok:false, error:e.message}; }
  btn.disabled = false;
  if (!r.ok) { setMsg('interMsg', 'Pas enregistrée : ' + r.error, 'err'); return; }
  S.inter.items.forEach(it => { if (r.eqMap && r.eqMap[it.id]) it.eqId = r.eqMap[it.id]; });
  S.inter.planId = '';
  await addHist({type:'inter', title:`Intervention du ${frDate(S.inter.date)} : ${nb} ergo${nb>1?'s':''}`, snap: interSnapshot(), summary:n, intervention_id:r.intervention_id});
  setMsg('interMsg', `Intervention enregistrée : planning mis à jour, matériel synchronisé, compte rendu${r.photos ? ', ' + r.photos + ' photo' + (r.photos > 1 ? 's' : '') : ''} et rapport PDF visibles dans l’espace client.`, 'good');
  loadMeta();
  if (await askConfirm('Préparer le prochain passage ? Les cases, états et remarques sont vidés. Les machines et leurs repères restent.', 'Préparer')) {
    S.inter.items.forEach(it => { it.done = {}; it.etat = 'ok'; it.note = ''; });
    S.inter.obs = ''; S.inter.date = today(); Object.keys(photos).forEach(k => delete photos[k]);
    $('i_obs').value = ''; $('i_date').value = S.inter.date; save(); renderList(); renderSummary(); renderPlan();
    setMsg('interMsg', 'Intervention enregistrée. Les fiches sont prêtes pour le prochain passage.', 'good');
  }
}
async function boot(){
  setSync('loading');
  try {
    const r = await api('clients');
    if (r.ok) { r.clients.forEach(c => { CLIENTS[c.id] = c; }); CLIENT_ORDER = r.clients.map(c => c.id); }
  } catch(e) { setSync('err', e.message); }
  loaded = true;
  let cid = START.c || ''; try { if (!cid) cid = localStorage.getItem('gymrenov-last') || ''; } catch(e) {}
  if (cid && CLIENTS[cid]) await openClient(cid, START.step || 'client');
  else { renderClients(); setSync('new'); renderPlan(); renderPortal(); }
  if (START.i && isSaved()) { S.inter.planId = String(START.i); const p = PLANNED.find(x => String(x.id) === S.inter.planId); if (p) { S.inter.date = p.date; $('i_date').value = p.date; } renderPlan(); }
}
// ================= Démarrage =================
document.querySelectorAll('[data-go]').forEach(b => b.onclick = () => go(b.dataset.go));
$('nextBtn').onclick = () => { const i = STEPS.indexOf(S.step); if (i < STEPS.length-1) go(STEPS[i+1]); };
$('qQuoteBtn').onclick = createQuote;
$('qSendBtn').onclick = sendQuote;
$('qInvBtn').onclick = createInvoice;
$('qUpdBtn').onclick = updateQuote;
$('qDelBtn').onclick = deleteQuote;
$('qForgetBtn').onclick = async () => {
  if (!(await askConfirm('Remettre à zéro le devis dans l’appli ? Rien n’est supprimé dans Qonto.'))) return;
  S.qonto = {quoteId:'', quoteNumber:'', quoteUrl:'', sentTo:''}; save();
  setMsg('qqMsg', 'C’est remis à zéro : tu peux créer un nouveau devis.', 'good'); renderEnvoi(); renderSummary();
};
$('f_month').addEventListener('input', () => renderFacture());
$('pdfDevis').onclick = () => { const oc = offerCalc(); savePdf(buildDevisPdf, `Devis_GymRenov_${safeName()}_${S.devis.num || ''}.pdf`, $('pubDevis').checked ? {type:'devis', number:S.devis.num || '', title:`Devis ${S.devis.num || ''} : ${OFFERS[oc.offer]}`, amount:(oc.isPro ? fmt(oc.ht) + ' HT' : fmt(oc.ttc) + ' TTC') + (oc.monthly ? ' / mois' : ''), link:S.qonto.quoteUrl || ''} : null); };
$('pdfRapport').onclick = () => savePdf(buildRapportPdf, `Rapport_GymRenov_${safeName()}_${S.inter.date || ''}.pdf`);
$('resetBtn').onclick = () => newClient();
$('clNew').onclick = () => newClient();
$('clDel').onclick = () => deleteClientFiche();
$('interSave').onclick = () => saveIntervention();
buildMachines(); bindClient(); bindDevis(); bindInter(); bindExtra();
renderClient(); renderDevis(); renderList(); renderNav(); renderQStatus(); renderClients(); renderHist();
boot();
if ('serviceWorker' in navigator) window.addEventListener('load', () => navigator.serviceWorker.register('sw.js').catch(() => {}));
</script>
</body>
</html>
