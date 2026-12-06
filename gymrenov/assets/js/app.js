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

/* Envoi de photos / vidéos : les photos sont réduites dans le téléphone avant l'envoi (plus rapide,
   et l'hébergement n'accepte pas les fichiers trop lourds), avec une barre de progression. */
(function () {
  'use strict';
  if (!window.FormData || !window.XMLHttpRequest || !document.createElement('canvas').toBlob) return;
  const LIM = window.GYM_UPLOAD || { file: 2 * 1048576, post: 8 * 1048576, count: 20 };
  const MAXPX = 2000;
  const mb = n => (n / 1048576).toLocaleString('fr-FR', { maximumFractionDigits: 1 }) + ' Mo';

  function shrink(file) {
    const isImg = /^image\//.test(file.type) || /\.(heic|heif|jpe?g|png|webp)$/i.test(file.name);
    if (!isImg || /gif$/i.test(file.type)) return Promise.resolve(file);
    return new Promise(resolve => {
      const url = URL.createObjectURL(file), img = new Image();
      img.onload = () => {
        const r = Math.min(1, MAXPX / Math.max(img.naturalWidth, img.naturalHeight));
        if (r === 1 && file.size < 1.5 * 1048576 && /jpe?g|png|webp/i.test(file.type)) { URL.revokeObjectURL(url); return resolve(file); }
        const name = file.name.replace(/\.\w+$/, '') + '.jpg';
        // Réduit jusqu'à passer sous la limite de l'hébergement (qualité puis taille).
        const tries = [[r, 0.85], [r, 0.7], [r * 0.75, 0.7], [r * 0.5, 0.65]];
        const attempt = i => {
          const [k, q] = tries[i];
          const c = document.createElement('canvas');
          c.width = Math.round(img.naturalWidth * k); c.height = Math.round(img.naturalHeight * k);
          const g = c.getContext('2d');
          g.fillStyle = '#fff'; g.fillRect(0, 0, c.width, c.height);
          g.drawImage(img, 0, 0, c.width, c.height);
          c.toBlob(b => {
            if (!b) { URL.revokeObjectURL(url); return resolve(file); }
            if (b.size > LIM.file * 0.9 && i < tries.length - 1) return attempt(i + 1);
            URL.revokeObjectURL(url);
            resolve(new File([b], name, { type: 'image/jpeg' }));
          }, 'image/jpeg', q);
        };
        attempt(0);
      };
      img.onerror = () => { URL.revokeObjectURL(url); resolve(file); }; // format illisible ici : envoyé tel quel
      img.src = url;
    });
  }

  function overlay() {
    let o = document.getElementById('up-ov');
    if (!o) {
      o = document.createElement('div'); o.id = 'up-ov';
      o.innerHTML = '<div class="up-box"><b id="up-t">Préparation des photos…</b><div class="up-bar"><i id="up-p"></i></div><small id="up-s">Gardez cette page ouverte.</small></div>';
      document.body.appendChild(o);
    }
    o.hidden = false;
    return { text: t => { o.querySelector('#up-t').textContent = t; }, pct: p => { o.querySelector('#up-p').style.width = p + '%'; }, sub: t => { o.querySelector('#up-s').textContent = t; }, hide: () => { o.hidden = true; } };
  }

  document.addEventListener('submit', e => {
    const form = e.target;
    if (e.defaultPrevented || form.enctype !== 'multipart/form-data' || form.dataset.plain) return;
    const inputs = Array.from(form.querySelectorAll('input[type=file]')).filter(i => i.files && i.files.length);
    if (!inputs.length) return;
    e.preventDefault();
    const ui = overlay();
    const fd = new FormData(form);
    if (e.submitter && e.submitter.name) fd.set(e.submitter.name, e.submitter.value);
    const jobs = [];
    inputs.forEach(inp => { fd.delete(inp.name); Array.from(inp.files).forEach(f => jobs.push([inp.name, f])); });
    let done = 0;
    Promise.all(jobs.map(([name, f]) => shrink(f).then(out => { ui.text('Préparation des photos… ' + (++done) + ' / ' + jobs.length); return [name, out]; })))
      .then(list => {
        const tooBig = list.filter(([, f]) => f.size > LIM.file);
        if (tooBig.length) {
          ui.hide();
          alert('Fichier trop lourd pour l’hébergement (maximum ' + mb(LIM.file) + ' par fichier) :\n' + tooBig.map(([, f]) => '• ' + f.name + ' (' + mb(f.size) + ')').join('\n') + '\n\nPour une vidéo : raccourcissez-la ou exportez-la en qualité réduite.');
          return;
        }
        list.forEach(([name, f]) => fd.append(name, f, f.name));
        const total = list.reduce((s, [, f]) => s + f.size, 0);
        if (LIM.post && total > LIM.post * 0.95) {
          ui.hide();
          alert('Trop de fichiers en une fois (' + mb(total) + ', maximum ' + mb(LIM.post) + '). Envoyez-les en plusieurs fois.');
          return;
        }
        const xhr = new XMLHttpRequest();
        xhr.open('POST', form.getAttribute('action') || location.href);
        xhr.setRequestHeader('X-Gym-Upload', '1');
        ui.text('Envoi… 0 %'); ui.pct(0);
        xhr.upload.onprogress = ev => { if (ev.lengthComputable) { const p = Math.round(ev.loaded / ev.total * 100); ui.pct(p); ui.text(p < 100 ? 'Envoi… ' + p + ' %' : 'Enregistrement…'); ui.sub(mb(ev.loaded) + ' / ' + mb(ev.total)); } };
        xhr.onload = () => {
          let j = null; try { j = JSON.parse(xhr.responseText); } catch (_) {}
          if (j && j.redirect) {
            const u = new URL(j.redirect, xhr.responseURL || location.href);
            // Même page avec seulement une ancre (#…) : le navigateur ne recharge pas tout seul.
            if (u.pathname + u.search === location.pathname + location.search) { history.replaceState(null, '', u.href); location.reload(); }
            else location.href = u.href;
            return;
          }
          if (xhr.status >= 200 && xhr.status < 300 && /<html/i.test(xhr.responseText)) { document.open(); document.write(xhr.responseText); document.close(); return; }
          ui.hide();
          alert((xhr.responseText || '').replace(/<[^>]+>/g, '').trim().slice(0, 400) || ('Envoi impossible (erreur ' + xhr.status + ').'));
        };
        xhr.onerror = () => { ui.hide(); alert('La connexion a été coupée pendant l’envoi. Vérifiez le réseau et réessayez.'); };
        xhr.send(fd);
      });
  });
})();
