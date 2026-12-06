/* GymRénov – export de la page en PDF (A4, plusieurs pages) ou en image PNG. */
(function () {
  var sheet = document.getElementById('sheet');
  var msg = document.getElementById('msg');
  var bPdf = document.getElementById('toPdf');
  var bPng = document.getElementById('toPng');
  if (!sheet || !bPdf || !bPng) return;
  var name = sheet.dataset.file || 'GymRenov';

  // Aperçu à la largeur de l'écran (téléphone) ; la capture se fait toujours au format A4.
  var fit = document.getElementById('fit');
  function layout() {
    if (!fit) return;
    fit.style.transform = ''; fit.style.height = '';
    var avail = fit.parentNode.clientWidth - 20, w = sheet.offsetWidth;
    if (avail < w) {
      var k = avail / w;
      fit.style.transform = 'scale(' + k + ')';
      fit.style.height = (sheet.offsetHeight * k) + 'px';
      fit.style.width = w + 'px';
    } else { fit.style.width = ''; }
  }
  layout();
  window.addEventListener('resize', layout);
  window.addEventListener('load', layout);
  function unfit() { if (fit) { fit.style.transform = ''; fit.style.height = ''; } }

  function say(t) { msg.textContent = t || ''; }
  function busy(on) { bPdf.disabled = bPng.disabled = on; if (on) unfit(); else layout(); }

  function ready() {
    var imgs = Array.prototype.slice.call(sheet.querySelectorAll('img'));
    var loads = imgs.map(function (im) {
      return im.complete ? Promise.resolve() : new Promise(function (r) { im.onload = im.onerror = r; });
    });
    if (document.fonts && document.fonts.ready) loads.push(document.fonts.ready);
    return Promise.all(loads);
  }

  function shot(el, scale) {
    return html2canvas(el, { scale: scale, backgroundColor: '#ffffff', useCORS: true, logging: false });
  }

  // Sur iPhone : feuille de partage (Enregistrer l'image / Enregistrer dans Fichiers). Sinon : téléchargement.
  function save(blob, filename) {
    var file;
    try { file = new File([blob], filename, { type: blob.type }); } catch (e) { file = null; }
    var mobile = /iPhone|iPad|iPod|Android/i.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
    if (mobile && file && navigator.canShare && navigator.canShare({ files: [file] })) {
      return navigator.share({ files: [file], title: filename }).catch(function (e) {
        if (e && e.name === 'AbortError') return;
        download(blob, filename);
      });
    }
    download(blob, filename);
    return Promise.resolve();
  }
  function download(blob, filename) {
    var a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    setTimeout(function () { URL.revokeObjectURL(a.href); a.remove(); }, 4000);
  }

  bPng.addEventListener('click', function () {
    busy(true); say('Préparation de l’image…');
    ready().then(function () {
      // Les navigateurs limitent la taille d'une image (~16 millions de pixels sur iPhone).
      var w = sheet.offsetWidth, h = sheet.offsetHeight;
      var scale = Math.min(2, Math.sqrt(15e6 / (w * h)));
      return shot(sheet, scale);
    }).then(function (canvas) {
      return new Promise(function (r) { canvas.toBlob(r, 'image/png'); });
    }).then(function (blob) {
      say('');
      return save(blob, name + '.png');
    }).catch(function (e) { say('Impossible de créer l’image : ' + (e && e.message ? e.message : e)); })
      .then(function () { busy(false); });
  });

  bPdf.addEventListener('click', function () {
    busy(true); say('Préparation du PDF…');
    var blocks = Array.prototype.slice.call(sheet.querySelectorAll(':scope > .blk'));
    var pdf = new window.jspdf.jsPDF({ unit: 'pt', format: 'a4', compress: true });
    var pw = pdf.internal.pageSize.getWidth(), ph = pdf.internal.pageSize.getHeight();
    var top = 18, bottom = 30, y = top;
    var k = pw / sheet.offsetWidth; // points PDF par pixel de la page

    function place(canvas, scale) {
      var hPt = canvas.height / scale * k;
      var room = ph - bottom - y;
      if (hPt <= room) {
        pdf.addImage(canvas.toDataURL('image/jpeg', 0.92), 'JPEG', 0, y, pw, hPt);
        y += hPt;
        return;
      }
      if (hPt <= ph - top - bottom) { // le bloc tient sur une page : on passe à la suivante
        pdf.addPage(); y = top;
        return place(canvas, scale);
      }
      // Bloc plus haut qu'une page : on le découpe
      if (room < 80) { pdf.addPage(); y = top; room = ph - bottom - y; }
      var slicePx = Math.floor(room / k * scale);
      var done = 0;
      while (done < canvas.height) {
        var hPx = Math.min(slicePx, canvas.height - done);
        var part = document.createElement('canvas');
        part.width = canvas.width; part.height = hPx;
        part.getContext('2d').drawImage(canvas, 0, done, canvas.width, hPx, 0, 0, canvas.width, hPx);
        var partPt = hPx / scale * k;
        pdf.addImage(part.toDataURL('image/jpeg', 0.92), 'JPEG', 0, y, pw, partPt);
        done += hPx; y += partPt;
        if (done < canvas.height) { pdf.addPage(); y = top; slicePx = Math.floor((ph - top - bottom) / k * scale); }
      }
    }

    ready().then(function () {
      var chain = Promise.resolve();
      blocks.forEach(function (b, i) {
        chain = chain.then(function () {
          say('Préparation du PDF… ' + Math.round((i / blocks.length) * 100) + ' %');
          return shot(b, 2).then(function (c) { place(c, 2); });
        });
      });
      return chain;
    }).then(function () {
      var n = pdf.getNumberOfPages();
      for (var p = 1; p <= n; p++) {
        pdf.setPage(p);
        pdf.setFontSize(8); pdf.setTextColor(140);
        pdf.text('Page ' + p + ' / ' + n, pw - 40, ph - 14, { align: 'right' });
      }
      say('');
      return save(pdf.output('blob'), name + '.pdf');
    }).catch(function (e) { say('Impossible de créer le PDF : ' + (e && e.message ? e.message : e)); })
      .then(function () { busy(false); });
  });
})();
