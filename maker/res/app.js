/* ES5: draait in Safari 8 */
var Brug = (function () {
  var rij = [], wacht = {}, nr = 0;
  return {
    vraag: function (wat, met, klaar, tussen) {
      nr++; wacht[nr] = { klaar: klaar, tussen: tussen }; rij.push({ nr: nr, wat: wat, met: met || {} });
      if (rij.length === 1) {
        var f = document.createElement('iframe'); f.style.display = 'none'; f.src = 'brug://x';
        document.body.appendChild(f); setTimeout(function () { document.body.removeChild(f); }, 0);
      }
    },
    haal: function () { var r = JSON.stringify(rij); rij = []; return r; },
    terug: function (n, uit, laatste) {
      var w = wacht[n]; if (!w) return;
      if (laatste) delete wacht[n];
      setTimeout(function () { var f = laatste ? w.klaar : w.tussen; if (f) f(uit); }, 0);
    }
  };
})();

var App = (function () {
  var tak = 'main', apps = [], infos = {}, taken = [], scherm = 'nieuw', open = null, iconen = {}, concept = {}, klok = null, bezigPeilen = false, waar = null, repoNaam = '';
  var STAPPEN = ['In de wachtrij', 'Gereedschap klaarzetten', 'Claude schrijft de app', 'IPA bouwen', 'Opslaan'];
  var IDEEEN = ['Een kookwekker met drie timers naast elkaar en grote cijfers', 'Een weerstation voor Leuven dat altijd aan blijft staan, met de komende uren en dagen', 'Een Yahtzee-spel voor twee spelers op één iPad'];

  function $(i) { return document.getElementById(i); }
  function esc(t) { return String(t == null ? '' : t).replace(/[&<>"']/g, function (k) { return '&#' + k.charCodeAt(0) + ';'; }); }
  function lees(k, a) { try { var v = localStorage.getItem(k); return v ? JSON.parse(v) : a; } catch (e) { return a; } }
  function bewaar(k, v) { try { localStorage.setItem(k, JSON.stringify(v)); } catch (e) {} }
  function id(v) { return v + new Date().getTime().toString(36) + Math.floor(Math.random() * 1296).toString(36); }
  function grootte(b) { return b > 1048576 ? (b / 1048576).toFixed(1).replace('.', ',') + ' MB' : Math.round(b / 1024) + ' kB'; }
  function tijd(s) {
    var d = new Date(s); if (isNaN(d)) return '';
    var m = ['jan', 'feb', 'mrt', 'apr', 'mei', 'jun', 'jul', 'aug', 'sep', 'okt', 'nov', 'dec'];
    return d.getDate() + ' ' + m[d.getMonth()] + ', ' + ('0' + d.getHours()).slice(-2) + ':' + ('0' + d.getMinutes()).slice(-2);
  }
  function taakVan(a) { for (var i = 0; i < taken.length; i++) if (taken[i].app === a) return taken[i]; return null; }
  function appVan(a) { for (var i = 0; i < apps.length; i++) if (apps[i].id === a) return apps[i]; return null; }

  function api(o, klaar) {
    Brug.vraag('api', o, function (r) {
      var f = '';
      if (r.fout) f = r.fout;
      else if (r.status === 401) f = 'GitHub weigert de sleutel. Hij is verlopen of fout. Maak een nieuwe en bouw IPA Maker opnieuw.';
      else if (r.status === 403 && /rate limit/i.test(r.tekst)) f = 'GitHub vraagt even geduld. Probeer het over enkele minuten opnieuw.';
      else if (r.status === 403) f = 'De sleutel mag dit niet. Geef hem Actions: Read and write en Contents: Read-only.';
      else if (r.status >= 400) f = r.status === 404 ? 'Niet gevonden in GitHub.' : 'GitHub gaf fout ' + r.status + '.';
      var d = null; try { d = JSON.parse(r.tekst); } catch (e) {}
      klaar(f, d, r);
    });
  }
  function bestand(p, klaar) { api({ pad: '/contents/apps/' + p + '?ref=' + encodeURIComponent(tak), ruw: true }, klaar); }

  /* ---------- gegevens ---------- */
  function laadLijst() {
    bestand('index.json', function (f, d) {
      if (d instanceof Array) { apps = d; bewaar('apps', apps); $('zijvoet').removeAttribute('data-fout'); apps.forEach(laadIcoon); }
      else $('zijvoet').setAttribute('data-fout', f || 'Laden mislukt');
      tekenLijst();
    });
  }
  function laadIcoon(a) {
    var c = iconen[a.id]; if (!a.versie || (c && c.v === a.versie)) return;
    bestand(a.id + '/icoon.svg', function (f, d, r) {
      if (f) return;
      try { iconen[a.id] = { v: a.versie, u: 'data:image/svg+xml;base64,' + btoa(unescape(encodeURIComponent(r.tekst))) }; } catch (e) { return; }
      bewaar('iconen', iconen); tekenLijst(); if (open === a.id) tekenKop();
    });
  }
  function laadInfo(a, klaar) {
    bestand(a + '/info.json', function (f, d) {
      if (d && d.versies) { infos[a] = d; bewaar('info-' + a, d); }
      if (klaar) klaar(f, d); else if (open === a && scherm === 'app') teken(!f);
    });
  }

  /* ---------- tekenen ---------- */
  function icoon(a) { var c = iconen[a]; return '<span class="icoon"' + (c ? ' style="background-image:url(' + c.u + ')"' : '') + '></span>'; }
  function tekenLijst() {
    var h = '', gezien = {};
    taken.forEach(function (t) { if (!appVan(t.app)) { gezien[t.app] = 1; h += rij(t.app, t.naam, t.fout ? 'Niet gelukt' : 'Wordt gemaakt', !t.fout); } });
    apps.forEach(function (a) {
      if (gezien[a.id]) return; var t = taakVan(a.id);
      h += rij(a.id, a.naam, t ? (t.fout ? 'Niet gelukt' : 'Wordt aangepast') : a.versie ? 'Versie ' + a.versie : 'Niet gelukt', !!t && !t.fout);
    });
    $('lijst').innerHTML = h || '<div class="stil">Je apps verschijnen hier.</div>';
    var f = $('zijvoet').getAttribute('data-fout');
    $('zijvoet').innerHTML = '<button data-doe="ververs">' + (f ? 'Niet verbonden. Opnieuw proberen' : 'Vernieuwen') + '</button>';
  }
  function rij(i, n, s, b) { return '<button class="rij' + (open === i && scherm === 'app' ? ' aan' : '') + (b ? ' bezig' : '') + '" data-doe="open" data-app="' + esc(i) + '">' + icoon(i) + '<b>' + esc(n) + '</b><i>' + s + '</i></button>'; }

  function tekenKop() {
    var i = infos[open], a = appVan(open), t = taakVan(open), n = i && i.versies.length;
    $('kop').innerHTML = icoon(open) + '<h2>' + esc(i ? i.naam : a ? a.naam : t ? t.naam : 'App') + '</h2><p>' + (n ? 'Versie ' + n : 'Nog geen versie') + '</p>' +
      (n ? '<div class="knoppen"><button class="knop licht" data-doe="start">Openen</button><button class="knop oranje" data-doe="installeer" data-n="' + n + '">Installeren</button></div>' : '');
  }
  function onthoud() {
    var v = $('vraag'); if (v) concept[v.getAttribute('data-voor')] = v.value;
  }
  function teken(houPlek) {
    onthoud();
    var h = $('hoofd'), inh = $('inhoud'), plek = inh.scrollTop, u = '';
    tekenLijst();
    if (scherm === 'stel') {
      h.className = ''; $('balk').innerHTML = '';
      inh.innerHTML = '<div class="stel"><h2>Verbinden met GitHub</h2><p>In deze versie van IPA Maker zit nog geen sleutel. Vul hem hier in, of bouw de app via GitHub zodat hij er al in zit.</p>' +
        '<label for="repo">Repo</label><input id="repo" autocapitalize="off" autocorrect="off" placeholder="naam/ipa-maker"><label for="token">GitHub-sleutel</label><input id="token" type="password" autocapitalize="off" autocorrect="off">' +
        '<button class="knop oranje" data-doe="verbind">Verbinden</button></div>'; $('repo').value = repoNaam;
      return;
    }
    if (scherm === 'nieuw') {
      h.className = ''; $('balk').innerHTML = '';
      inh.innerHTML = '<div class="start"><h2>Wat wil je maken?</h2><p>Beschrijf wat de app moet doen en hoe hij eruitziet. Claude bouwt hem voor deze iPad mini met iOS 8.4.1.</p>' +
        '<textarea id="vraag" data-voor="nieuw" placeholder="Een app die…"></textarea><button class="knop oranje" data-doe="maak">Maak de app</button><h3>Ideeën</h3>' +
        IDEEEN.map(function (t, i) { return '<button class="idee" data-doe="idee" data-i="' + i + '">' + esc(t) + '</button>'; }).join('') + '</div>';
      $('vraag').value = concept.nieuw || ''; return;
    }
    var i = infos[open], t = taakVan(open), l = [];
    tekenKop();
    if (i) {
      i.versies.forEach(function (v) { l.push(v); }); (i.fouten || []).forEach(function (f) { l.push(f); });
      l.sort(function (a, b) { return a.datum < b.datum ? -1 : a.datum > b.datum ? 1 : 0; });
    }
    l.forEach(function (v, k) {
      u += '<div class="vraag">' + esc(v.vraag) + '</div>';
      u += v.n ? '<div class="antw"><p>' + esc(v.antwoord) + '</p><div class="regel">Versie ' + v.n + ', ' + tijd(v.datum) + ', ' + grootte(v.grootte) + '<button data-doe="installeer" data-n="' + v.n + '">Installeren</button></div></div>'
        : '<div class="antw fout"><p>' + esc(v.melding) + '</p><div class="regel">' + tijd(v.datum) + (k === l.length - 1 && !t ? '<button data-doe="opnieuw">Opnieuw proberen</button>' : '') + '</div></div>';
    });
    if (t) {
      u += '<div class="vraag">' + esc(t.vraag) + '</div>';
      if (t.fout) u += '<div class="antw fout"><p>' + esc(t.fout) + '</p><div class="regel"><button style="padding-left:0" data-doe="sluittaak">Opdracht terug in het tekstvak zetten</button></div></div>';
      else u += '<div class="werk">' + STAPPEN.map(function (s, k) { return '<div class="stap' + (k < t.stap ? ' klaar' : k === t.stap ? ' nu' : '') + '">' + s + '</div>'; }).join('') +
        '<div class="regel"><span id="duur"></span> Je mag de iPad intussen wegleggen.</div><div class="regel">' + (t.run ? '<button data-doe="stop">Stoppen</button>' : '') + (t.net ? esc(t.net) : '') + '</div></div>';
    }
    if (!u) u = '<p class="antw">Laden…</p>';
    inh.innerHTML = u;
    var kan = !t; h.className = 'metkop' + (kan ? ' metbalk' : '');
    if (kan) {
      $('balk').innerHTML = '<textarea id="vraag" data-voor="' + esc(open) + '" placeholder="Wat wil je veranderen of toevoegen?"></textarea><button class="knop oranje" data-doe="maak">Verstuur</button>';
      $('vraag').value = concept[open] || '';
    } else $('balk').innerHTML = '';
    inh.scrollTop = houPlek && plek ? plek : inh.scrollHeight; tik();
  }
  function tik() {
    var d = $('duur'), t = taakVan(open); if (!d || !t) return;
    var m = Math.floor((new Date().getTime() - t.start) / 60000); d.textContent = m < 1 ? 'Net begonnen.' : 'Al ' + m + (m === 1 ? ' minuut bezig.' : ' minuten bezig.');
  }

  /* ---------- opdracht geven en volgen ---------- */
  function maak() {
    var v = $('vraag'), tekst = v.value.replace(/^\s+|\s+$/g, ''); if (!tekst) { v.focus(); return; }
    if (tekst.length > 30000) return melding('Te lang', 'Maak je opdracht korter dan 30.000 tekens.');
    v.blur();
    var nieuw = scherm === 'nieuw', a = nieuw ? id('app-') : open;
    var t = { taak: id('t-'), app: a, vraag: tekst, start: new Date().getTime(), stap: 0, naam: tekst.slice(0, 40), nieuw: nieuw };
    taken.unshift(t); bewaar('taken', taken); concept[nieuw ? 'nieuw' : a] = ''; v.value = '';
    scherm = 'app'; open = a; teken();
    api({ methode: 'POST', pad: '/actions/workflows/maak.yml/dispatches', body: { ref: tak, inputs: { taak: t.taak, app: a, vraag: tekst } } }, function (f, d, r) {
      if (f) t.fout = 'Je opdracht is niet verstuurd. ' + (r.status === 404 ? 'De repo of het bestand maak.yml is niet gevonden.' : f);
      t.verstuurd = true; bewaar('taken', taken); if (open === t.app) teken(); else tekenLijst();
    });
  }
  function stapVan(jobs) {
    var j = jobs && jobs[0], s = 0; if (!j || j.status === 'queued') return 0; s = 1;
    (j.steps || []).forEach(function (x) { var k = STAPPEN.indexOf(x.name); if (k > 0 && x.status !== 'queued' && x.status !== 'pending') s = Math.max(s, k); });
    return s;
  }
  function peil() {
    var l = taken.filter(function (t) { return !t.fout; }); if (!l.length || bezigPeilen) return;
    bezigPeilen = true;
    api({ pad: '/actions/runs?event=workflow_dispatch&per_page=50' }, function (f, d) {
      bezigPeilen = false; var runs = d && d.workflow_runs;
      l.forEach(function (t) {
        if (f || !runs) { zet(t, { net: f || 'Geen antwoord van GitHub.' }); return; }
        var run = null; runs.forEach(function (r) { if (r.display_title === t.taak || r.name === t.taak) run = r; });
        if (!run && t.run) { zet(t, { net: '' }); return; }
        if (!run) {
          if (new Date().getTime() - t.start > 300000) zet(t, { fout: 'GitHub is niet aan de opdracht begonnen. Probeer het opnieuw.' }); return;
        }
        if (run.status === 'completed') return af(t, run);
        api({ pad: '/actions/runs/' + run.id + '/jobs' }, function (f2, j) { zet(t, { run: run.id, net: '', stap: j ? stapVan(j.jobs) : t.stap }); });
      });
    });
  }
  function zet(t, v) {
    var anders = false; for (var k in v) if (t[k] !== v[k]) { t[k] = v[k]; anders = true; }
    if (!anders || taken.indexOf(t) < 0) return; bewaar('taken', taken);
    if (open === t.app && scherm === 'app') teken(true); else tekenLijst();
  }
  function weg(t) { var i = taken.indexOf(t); if (i >= 0) taken.splice(i, 1); bewaar('taken', taken); }
  function af(t, run) {
    if (t.afronden) return; t.afronden = true;
    laadInfo(t.app, function (f, i) {
      t.afronden = false;
      if (i && i.taak === t.taak) { weg(t); laadLijst(); if (open === t.app && scherm === 'app') teken(); else tekenLijst(); }
      else if (f && f !== 'Niet gevonden in GitHub.') zet(t, { net: f });
      else zet(t, { fout: run.conclusion === 'cancelled' ? 'Je hebt deze opdracht gestopt.' : 'Er ging iets mis in GitHub. Open je repo op een computer en kijk bij Actions.' });
    });
  }
  function terugInVak(app, tekst, t) {
    if (t) weg(t);
    var bestaat = infos[app] || appVan(app);
    if (bestaat) { concept[app] = tekst; var v = $('vraag'); if (v) v.value = tekst; teken(); }
    else { var o = $('vraag'); if (o) o.parentNode.removeChild(o); concept.nieuw = tekst; scherm = 'nieuw'; open = null; teken(); }
    if ($('vraag')) $('vraag').focus();
  }

  /* ---------- installeren ---------- */
  function doos(h) { $('venster').innerHTML = '<div class="doos">' + h + '</div>'; $('venster').style.display = 'block'; }
  function dicht() { $('venster').style.display = 'none'; $('venster').innerHTML = ''; }
  function melding(k, t) { doos('<h2>' + esc(k) + '</h2><p>' + esc(t) + '</p><button class="knop licht" data-doe="dicht">Sluiten</button>'); }
  function installeer(n) {
    var i = infos[open], naam = i.naam.replace(/[^A-Za-z0-9 _-]/g, '').replace(/^\s+|\s+$/g, '') || 'App';
    waar = { bestand: naam + ' v' + n + '.ipa', bundel: i.bundleId };
    doos('<h2>Downloaden</h2><div class="meter"><div id="meter"></div></div><p id="mt">Even geduld.</p>');
    Brug.vraag('download', { pad: '/contents/apps/' + open + '/versies/' + n + '.ipa?ref=' + encodeURIComponent(tak), bestand: waar.bestand }, function (r) {
      if (r.fout || r.status !== 200) return melding('Downloaden mislukt', r.fout || 'GitHub gaf fout ' + r.status + '.');
      doos('<h2>Installeren</h2><p>Dit duurt een paar seconden.</p>');
      Brug.vraag('installeer', waar, function (u) {
        if (u.gelukt) doos('<h2>Geïnstalleerd</h2><p>' + esc(i.naam) + ' staat op je beginscherm.</p><button class="knop oranje" data-doe="start">Openen</button><button class="knop licht" data-doe="dicht">Sluiten</button>');
        else doos('<h2>De .ipa staat klaar</h2><p>Rechtstreeks installeren lukte niet op deze iPad. ' + (u.filza ? 'Open het bestand in Filza en tik daar op Installeren.' : 'Open het bestand in Filza of iFile en tik daar op Installeren.') + '</p>' +
          (u.filza ? '<button class="knop oranje" data-doe="filza">Tonen in Filza</button>' : '') + '<button class="knop ' + (u.filza ? 'licht' : 'oranje') + '" data-doe="delen">Openen in een andere app</button><button class="knop licht" data-doe="dicht">Sluiten</button>');
      });
    }, function (v) { var m = $('meter'); if (m && v.deel >= 0) m.style.width = Math.round(v.deel * 100) + '%'; });
  }

  var DOE = {
    open: function (k) { onthoud(); $('balk').innerHTML = ''; var o = $('vraag'); if (o) o.parentNode.removeChild(o); open = k.getAttribute('data-app'); scherm = 'app'; if (!infos[open]) { var c = lees('info-' + open, null); if (c) infos[open] = c; } teken(); if (appVan(open)) laadInfo(open); },
    ververs: function () { laadLijst(); if (scherm === 'app' && open && appVan(open)) laadInfo(open); peil(); },
    maak: maak,
    idee: function (k) { var v = $('vraag'); v.value = IDEEEN[+k.getAttribute('data-i')]; v.focus(); },
    installeer: function (k) { installeer(+k.getAttribute('data-n')); },
    start: function () { Brug.vraag('open', { bundel: infos[open].bundleId }, function (r) { if (r.gelukt) dicht(); else melding('Nog niet geïnstalleerd', 'Tik eerst op Installeren, of open de app vanaf je beginscherm.'); }); },
    filza: function () { Brug.vraag('filza', waar, function (r) { if (r.gelukt) dicht(); }); },
    delen: function (k) { var r = k.getBoundingClientRect(); Brug.vraag('delen', { bestand: waar.bestand, x: r.left + r.width / 2, y: r.top }, function (u) { if (!u.gelukt) melding('Geen app gevonden', 'Installeer Filza via Cydia en probeer het opnieuw.'); }); },
    dicht: dicht,
    opnieuw: function () { var f = infos[open].fouten; terugInVak(open, f[f.length - 1].vraag); },
    sluittaak: function () { var t = taakVan(open); terugInVak(t.app, t.vraag, t); },
    stop: function (k) { var t = taakVan(open); k.disabled = true; api({ methode: 'POST', pad: '/actions/runs/' + t.run + '/cancel' }, function (f) { zet(t, f ? { net: f } : { fout: 'Je hebt deze opdracht gestopt.' }); }); },
    verbind: function () {
      var r = $('repo').value.replace(/\s/g, ''), t = $('token').value.replace(/\s/g, '');
      if (!/^[\w.-]+\/[\w.-]+$/.test(r) || !t) return melding('Nog niet volledig', 'Vul de repo in als naam/ipa-maker, en je sleutel.');
      Brug.vraag('verbind', { repo: r, token: t }, function () { scherm = 'nieuw'; teken(); laadLijst(); });
    }
  };
  function klik(e) {
    var k = e.target; while (k && k !== document && !(k.getAttribute && k.getAttribute('data-doe'))) k = k.parentNode;
    if (k && k !== document && !k.disabled) DOE[k.getAttribute('data-doe')](k);
  }
  function begin() {
    apps = lees('apps', []); taken = lees('taken', []); iconen = lees('iconen', {}); taken.forEach(function (t) { t.afronden = false; });
    document.addEventListener('click', klik); document.addEventListener('touchstart', function () {}, false);
    $('nieuw').onclick = function () { if (scherm === 'stel') return; onthoud(); $('balk').innerHTML = ''; var o = $('vraag'); if (o) o.parentNode.removeChild(o); scherm = 'nieuw'; open = null; teken(); };
    Brug.vraag('begin', {}, function (r) {
      tak = r.tak; if (!r.heeftToken) scherm = 'stel'; repoNaam = r.repo;
      if (scherm !== 'stel' && taken.length) { scherm = 'app'; open = taken[0].app; infos[open] = lees('info-' + open, null) || undefined; }
      teken(); if (scherm !== 'stel') { laadLijst(); peil(); }
      klok = setInterval(function () { peil(); tik(); }, 10000);
    });
  }
  begin();
  return { terug: function () { if (scherm !== 'stel') { laadLijst(); peil(); } }, toetsenbord: function () {} };
})();
