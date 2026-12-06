/* GymRénov – interactions (aucune dépendance) */
(function () {
  'use strict';
  const $ = (s, r = document) => r.querySelector(s);
  const $$ = (s, r = document) => Array.from(r.querySelectorAll(s));

  // Horloge LCD
  const clock = $('[data-clock]');
  if (clock) setInterval(() => { const d = new Date(); clock.textContent = String(d.getHours()).padStart(2, '0') + ':' + String(d.getMinutes()).padStart(2, '0'); }, 15000);

  // Confirmation avant action
  document.addEventListener('submit', (e) => {
    const f = e.target;
    const msg = (e.submitter && e.submitter.dataset.confirm) || f.dataset.confirm;
    if (msg && !confirm(msg)) e.preventDefault();
  });
  $$('a[data-confirm]').forEach(a => a.addEventListener('click', e => { if (!confirm(a.dataset.confirm)) e.preventDefault(); }));

  // Générateur de mot de passe
  $$('[data-genpw]').forEach(b => b.addEventListener('click', () => {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789';
    const arr = new Uint32Array(10); crypto.getRandomValues(arr);
    const pw = Array.from(arr, n => chars[n % chars.length]).join('');
    const inp = document.getElementById(b.dataset.genpw); if (inp) { inp.value = pw; inp.type = 'text'; inp.focus(); }
  }));
  // Afficher / masquer mot de passe
  $$('[data-togglepw]').forEach(b => b.addEventListener('click', () => {
    const inp = document.getElementById(b.dataset.togglepw); if (!inp) return;
    inp.type = inp.type === 'password' ? 'text' : 'password';
    b.textContent = inp.type === 'password' ? 'Afficher' : 'Masquer';
  }));

  // Fermeture des dialogues
  $$('dialog').forEach(d => {
    d.addEventListener('click', e => { if (e.target === d) d.close(); });
    $$('[data-close]', d).forEach(b => b.addEventListener('click', () => d.close()));
  });
  $$('[data-open]').forEach(b => b.addEventListener('click', () => { const d = document.getElementById(b.dataset.open); if (d) d.showModal(); }));

  // ---------- Espace client : panneau de détail d'une intervention ----------
  const dataEl = document.getElementById('ev-data');
  const dlg = document.getElementById('ev-dialog');
  if (dataEl && dlg) {
    const EV = JSON.parse(dataEl.textContent);
    const esc = s => String(s == null ? '' : s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
    const open = (id) => {
      const ev = EV[id]; if (!ev) return;
      $('#ev-title', dlg).textContent = ev.title;
      $('#ev-when', dlg).textContent = ev.when;
      $('#ev-status', dlg).innerHTML = ev.statusHtml;
      $('#ev-details', dlg).innerHTML = ev.details ? esc(ev.details) : '<span class="dim">Aucun détail particulier pour cette intervention.</span>';
      const req = $('#ev-req', dlg);
      req.hidden = !ev.pending;
      if (ev.pending) req.innerHTML = '<b>Demande de modification en attente</b><br>' + esc(ev.pending);
      const rep = $('#ev-report', dlg); rep.hidden = !ev.reportUrl; if (ev.reportUrl) rep.href = ev.reportUrl;
      const actions = $('#ev-actions', dlg); actions.hidden = !ev.canChange;
      $$('input[name=intervention_id]', dlg).forEach(i => i.value = id);
      const fd = $('#rq-date-in', dlg); if (fd) { fd.value = ev.date; fd.min = ev.today; }
      const dh = $('#rq-days', dlg); if (dh) { dh.hidden = !ev.days; dh.textContent = ev.days ? 'Passages habituels : ' + ev.days + '.' : ''; }
      const ft = $('#rq-time', dlg); if (ft) ft.value = ev.time || '';
      const fp = $('#rq-title', dlg); if (fp) fp.value = ev.title;
      const fdt = $('#rq-details', dlg); if (fdt) fdt.value = ev.details || '';
      $$('.rq-form', dlg).forEach(f => f.hidden = true);
      const cancel = $('#rq-cancel', dlg); if (cancel) cancel.hidden = !ev.pending;
      dlg.showModal();
    };
    $$('[data-ev]').forEach(b => b.addEventListener('click', () => open(b.dataset.ev)));
    $$('[data-rq]', dlg).forEach(b => b.addEventListener('click', () => {
      $$('.rq-form', dlg).forEach(f => f.hidden = f.id !== 'rq-' + b.dataset.rq);
      const f = document.getElementById('rq-' + b.dataset.rq); if (f) f.querySelector('input,textarea')?.focus();
    }));
    const auto = new URLSearchParams(location.search).get('ev'); if (auto) open(auto);
  }

  // ---------- Site vitrine ----------
  const nav = $('.nav');
  if (nav) {
    const onScroll = () => nav.classList.toggle('scrolled', window.scrollY > 30);
    onScroll(); window.addEventListener('scroll', onScroll, { passive: true });
    const burger = $('.nav-burger');
    burger && burger.addEventListener('click', () => { const o = nav.classList.toggle('open'); burger.setAttribute('aria-expanded', String(o)); });
    $$('.nav-links a').forEach(a => a.addEventListener('click', () => nav.classList.remove('open')));
  }
  if ('IntersectionObserver' in window) {
    const io = new IntersectionObserver(es => es.forEach(en => { if (en.isIntersecting) { en.target.classList.add('in'); io.unobserve(en.target); } }), { threshold: .12 });
    $$('.reveal').forEach(el => io.observe(el));
  } else $$('.reveal').forEach(el => el.classList.add('in'));

  // Compteurs animés
  $$('[data-count]').forEach(el => {
    const target = parseInt(el.dataset.count, 10) || 0; let n = 0; const step = Math.max(1, Math.round(target / 40));
    const t = setInterval(() => { n = Math.min(target, n + step); el.textContent = n; if (n >= target) clearInterval(t); }, 30);
  });

  // Visionneuse
  const lb = document.getElementById('lightbox');
  if (lb) {
    const media = $('.lb-media', lb), cap = $('.lb-cap', lb);
    $$('[data-lb]').forEach(b => b.addEventListener('click', () => {
      media.innerHTML = '';
      if (b.dataset.type === 'video') { const v = document.createElement('video'); v.src = b.dataset.lb; v.controls = true; v.autoplay = true; v.playsInline = true; media.appendChild(v); }
      else { const i = document.createElement('img'); i.src = b.dataset.lb; i.alt = b.dataset.cap || ''; media.appendChild(i); }
      cap.textContent = b.dataset.cap || ''; cap.hidden = !b.dataset.cap;
      lb.showModal();
    }));
    lb.addEventListener('close', () => { media.innerHTML = ''; });
  }
})();

// Installation sur l'écran d'accueil (administration et espace client)
if ('serviceWorker' in navigator && document.querySelector('link[rel=manifest]')) {
  window.addEventListener('load', () => navigator.serviceWorker.register('sw.js').catch(() => {}));
}
