/* masterSync — Evolved "O fio" Scroll-Driven Engine.
   - Chapter 1 (Hero): Monumental Three.js PBR chrome sculpture alone with copy (no wire attached).
   - Section 2 (#dispositivos): MacBook + Android showcase & interactive demo (clean, no wire linking Mac to Android).
   - Chapters 3-5 (#dia -> #privacidade -> #recursos): Scroll-synced thread along the gutter, stations, and floor-plan.
   - Chapter 6 (#baixar): Clean gutter termination at #split + Three.js reconnection sculpture (no lines crossing download cards). */
(function () {
  'use strict';

  var doc = document.documentElement;
  var RM = window.matchMedia('(prefers-reduced-motion: reduce)');
  var reduced = RM.matches;
  doc.classList.add('js-motion');
  doc.classList.toggle('rm', reduced);

  var PROPOSAL = (doc.dataset.proposal || 'A').toUpperCase();
  var NS = 'http://www.w3.org/2000/svg';
  var HEX = '0123456789abcdef';

  var $ = function (q, c) { return (c || document).querySelector(q); };
  var $$ = function (q, c) { return [].slice.call((c || document).querySelectorAll(q)); };
  var clamp = function (v, a, b) { return Math.min(b === undefined ? 1 : b, Math.max(a === undefined ? 0 : a, v)); };
  var lerp = function (a, b, t) { return a + (b - a) * t; };
  var ease = function (t) { return t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2; };
  var eOut = function (t) { return 1 - Math.pow(1 - t, 3); };
  var sstep = function (a, b, v) { var t = clamp((v - a) / ((b - a) || 1), 0, 1); return t * t * (3 - 2 * t); };
  var hash = function (i) { var h = Math.sin(i * 127.1 + 11.3) * 43758.5453; return h - Math.floor(h); };
  var mobile = function () { return window.innerWidth <= 720; };
  var stacked = function () { return window.innerWidth <= 1100; };
  var theme = function () { return doc.dataset.theme === 'light' ? 'light' : 'dark'; };
  var shotSrc = function (key) { return 'assets/shots/' + key.replace('{t}', theme() === 'light' ? 'claro' : 'escuro') + '.webp'; };

  var ICON = {
    lock: '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M5 11h14v10H5zM8 11V7a4 4 0 0 1 8 0v4"/></svg>',
    file: '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8zM14 3v5h5"/></svg>',
    note: '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 18V5l12-2v13"/><circle cx="6" cy="18" r="3"/><circle cx="18" cy="16" r="3"/></svg>',
    sms: '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.4A8 8 0 1 1 21 12z"/></svg>',
    photo: '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="4" width="18" height="16" rx="3"/><circle cx="9" cy="10" r="2"/><path d="m21 16-5-5-9 9"/></svg>'
  };

  var PAY = {
    notice: { av: 'W', cls: 'av-neutral', t: 'Rafa', s: 'Bora no futebol quinta?', end: 'no Mac', mode: 'pulse' },
    sms: { av: 'LA', cls: 'av-neutral', t: 'Lucas Andrade', s: 'Fechado. Te mando até as 16h', end: 'no Mac', mode: 'bubbles' },
    photo: { av: ICON.photo, cls: 'av-neutral', t: 'IMG_2104.jpg', s: 'Câmera · agora', end: 'no Mac', mode: 'frames' },
    file: { av: ICON.file, cls: 'av-blue', t: 'Roteiro_viagem.docx', s: '312 KB · 64 KiB/bloco', end: 'no celular', mode: 'blocks' },
    code: { av: ICON.lock, cls: 'av-green', t: '482 913', s: 'código de verificação', end: 'no Mac', mode: 'hex' },
    music: { av: ICON.note, cls: 'av-neutral', t: 'Abracadabra', s: 'Lady Gaga · Pixel 9 Pro', end: 'no Mac', mode: 'wave' }
  };

  var HERO = {
    notice: {
      av: 'W',
      title: 'Rafa',
      sub: 'Bora no futebol quinta?',
      phoneHtml: '<span class="pl-dot"></span><div class="pl-tx"><b>Notificação · WhatsApp</b><small>Rafa · Bora no futebol quinta?</small><span class="pl-thread" aria-hidden="true"><i></i><i></i><i></i><i></i><i></i></span></div>',
      row: '<b>Rafa</b>Bora no futebol quinta? Tô montando o time',
      stStart: 'Notificação chegou no Android · enviando pela rede Wi‑Fi…',
      stDone: 'Notificação: celular → Mac · responda ou dispense no Mac'
    },
    sms: {
      av: 'SMS',
      title: 'Lucas Andrade',
      sub: 'SMS recebido · 15:09',
      phoneHtml: '<span class="pl-dot"></span><div class="pl-tx"><b>SMS · Lucas Andrade</b><small>Te mando a versão nova até as 16h</small><span class="pl-thread" aria-hidden="true"><i></i><i></i><i></i><i></i><i></i></span></div>',
      row: '<b>Lucas Andrade</b>Fechado. Te mando a versão nova até as 16h',
      stStart: 'SMS recebido no Android · encaminhando ao Mac em memória…',
      stDone: 'SMS: celular → Mac · fica só na memória do Mac'
    },
    photo: {
      av: 'IMG',
      title: 'IMG_2104.jpg',
      sub: 'Câmera · agora',
      thumb: 'assets/shots/photo-sample.webp',
      phoneHtml: '<img class="pl-thumb" src="assets/shots/photo-sample.webp" alt=""><div class="pl-tx"><b>Enviando IMG_2104.jpg</b><small>Galeria → MacBook Pro</small><span class="pl-thread" aria-hidden="true"><i></i><i></i><i></i><i></i><i></i></span></div>',
      row: '<b>Câmera</b>IMG_2104.jpg · agora',
      stStart: 'Foto tirada no Android · enviando para a galeria do Mac…',
      stDone: 'Foto: celular → Mac · adicionada em Fotos recentes'
    },
    file: {
      av: 'DOC',
      title: 'Roteiro_viagem.docx',
      sub: '312 KB · 5 blocos',
      phoneHtml: '<span class="pl-dot"></span><div class="pl-tx"><b>Enviando Roteiro_viagem.docx</b><small>312 KB · 5 blocos de 64 KiB</small><span class="pl-thread" aria-hidden="true"><i></i><i></i><i></i><i></i><i></i></span></div>',
      row: '<b>Roteiro_viagem.docx</b>312 KB · Download/MasterSync',
      stStart: 'Arquivo dividido em blocos de 64 KiB no Android…',
      stDone: 'Arquivo: 5 blocos conferidos por SHA‑256 no Mac'
    }
  };
  var heroKey = 'notice';

  var tb = $('#tb'), tf = $('#tf'), pkt = $('#pkt'), fx = $('#fx'), fnMorph = $('#fnMorph');
  var pAv = $('.av', pkt), pT = $('b', pkt), pS = $('small', pkt), pEm = $('em', pkt);
  var heroShot = $('#heroShot'), heroTgt = $('#heroTgt'), macImg = $('#macImg');
  var stations = $$('.st').map(function (el) {
    return {
      el: el, node: $('.node', el), media: $('.rv', el), dock: $('.dock', el), src: $('.tgt.src', el),
      pay: el.dataset.pay || 'notice', undock: el.hasAttribute('data-undock'),
      cells: $$('.blocks i', el), blkN: $('#blkN', el)
    };
  });

  var priv = $('.priv'), stage = $('#stage'), pb = $('#pb'), camera = $('#camera'), branch = $('#branch');
  var route = $('#route'), routeLen = route ? route.getTotalLength() : 0;
  var walls = $('.walls', camera), lates = $$('.late', camera), wifi = $('.wifi', camera), furn = $('.furn', camera), inet = $('.inet', camera);
  var cipherRows = $$('#cipher > div'), ct = $('#ct'), ctBase = ct ? ct.textContent : '';
  var split = $('#split'), dl = $('#baixar'), pair = $('#pair');
  var dlLoom = $('#dlLoom'), dlThesis = $('#dlThesis'), bridgeWire = $('#bridgeWire');
  var endMac = $('#endMac'), endAndroid = $('#endAndroid');
  var chips = [$('#c1'), $('#c2'), $('#c3')].filter(Boolean);
  var progBar = $('.prog');

  // Three.js Sculptures (mounted as soon as sculpture-three.js module is ready)
  var heroSculpEl = $('#heroSculpture');
  var phoneSculpEl = $('#phoneSculpture');
  var macSculpEl = $('#macSculpture');
  var bridgeSculpEl = $('#bridgeSculpture');
  var heroSculp = null;
  var phoneSculp = null;
  var macSculp = null;
  var bridgeSculp = null;

  var heroCycleEl = $('#heroCycleStatus');
  function updateCyclePhase(phase) {
    if (!heroCycleEl) return;
    if (phase === 'disconnected') heroCycleEl.innerHTML = '<i class="sig-dot" aria-hidden="true"></i>Este Mac ↔ Android · Buscando dispositivo na rede local…';
    else if (phase === 'connecting') heroCycleEl.innerHTML = '<i class="sig-dot amber" aria-hidden="true"></i>Este Mac ↔ Android · Conferindo certificado QR…';
    else if (phase === 'transferring') heroCycleEl.innerHTML = '<i class="sig-dot blue" aria-hidden="true"></i>Este Mac ↔ Android · Transferindo pela rede local';
    else heroCycleEl.innerHTML = '<i class="sig-dot green" aria-hidden="true"></i>Este Mac ↔ Android · Conectado na rede local';
  }

  function initSculptures() {
    var factory = window.createMasterSyncSculpture;
    if (!factory) return;
    if (heroSculpEl && !heroSculp) {
      heroSculp = factory(heroSculpEl, {
        theme: theme(),
        status: 'connected',
        material: 'chrome',
        morphStyle: PROPOSAL,
        reduced: reduced,
        autoCycle: true,
        onPhaseChange: updateCyclePhase,
        scale: PROPOSAL === 'C' ? 0.52 : 0.56,
        cameraZ: 7.0
      });
    }
    if (phoneSculpEl && !phoneSculp) {
      phoneSculp = factory(phoneSculpEl, {
        theme: theme(),
        status: 'connected',
        material: 'chrome',
        morphStyle: PROPOSAL,
        reduced: reduced,
        autoCycle: false,
        scale: 0.50,
        cameraZ: 5.0
      });
    }
    if (macSculpEl && !macSculp) {
      macSculp = factory(macSculpEl, {
        theme: theme(),
        status: 'connected',
        material: 'chrome',
        morphStyle: PROPOSAL,
        reduced: reduced,
        autoCycle: false,
        scale: 0.54,
        cameraZ: 5.2
      });
    }
    if (bridgeSculpEl && !bridgeSculp) {
      bridgeSculp = factory(bridgeSculpEl, {
        theme: theme(),
        status: 'connected',
        material: 'chrome',
        morphStyle: PROPOSAL,
        reduced: reduced,
        loomMode: true,
        loomProgress: reduced ? 1 : 0,
        orbit: true,
        scale: 0.66,
        cameraZ: 6.2
      });
    }
  }
  initSculptures();
  window.addEventListener('mastersync:sculpture-ready', function () {
    // Replace fallback if Three.js module finished loading after initial DOM pass
    if (heroSculp && !heroSculp.isThree) { heroSculp.destroy(); heroSculp = null; }
    if (phoneSculp && !phoneSculp.isThree) { phoneSculp.destroy(); phoneSculp = null; }
    if (macSculp && !macSculp.isThree) { macSculp.destroy(); macSculp = null; }
    if (bridgeSculp && !bridgeSculp.isThree) { bridgeSculp.destroy(); bridgeSculp = null; }
    initSculptures();
  });

  var G = null;
  function P(el, ax, ay) {
    if (!el) return { x: 0, y: 0, l: 0, t: 0, w: 0, h: 0 };
    var r = el.getBoundingClientRect();
    ax = ax === undefined ? 0.5 : ax;
    ay = ay === undefined ? 0.5 : ay;
    return {
      x: r.left + window.scrollX + r.width * ax,
      y: r.top + window.scrollY + r.height * ay,
      l: r.left + window.scrollX,
      t: r.top + window.scrollY,
      w: r.width,
      h: r.height
    };
  }

  function svgEl(tag, attrs, parent) {
    var e = document.createElementNS(NS, tag);
    for (var k in attrs) e.setAttribute(k, attrs[k]);
    if (parent) parent.appendChild(e);
    return e;
  }

  function curve(a, b, shape, k) {
    var dx = b.x - a.x, dy = b.y - a.y, c1, c2;
    switch (shape) {
      case 'out':
        c1 = [a.x + dx * 0.62, a.y];
        c2 = [b.x, a.y + dy * 0.12];
        break;
      case 'back':
        c1 = [a.x, b.y];
        c2 = [b.x + (a.x - b.x) * 0.35, b.y];
        break;
      case 'line':
        return 'M' + a.x.toFixed(1) + ' ' + a.y.toFixed(1) + ' L' + b.x.toFixed(1) + ' ' + b.y.toFixed(1);
      case 'spine':
        var w = (k % 2 ? 1 : -1) * (mobile() ? 5 : 16) * Math.min(1, Math.abs(dy) / 400);
        c1 = [a.x + w, a.y + dy * 0.35];
        c2 = [b.x - w, b.y - dy * 0.35];
        break;
      default:
        var kk = Math.max(70, Math.abs(dy) * 0.5);
        c1 = [a.x, a.y + kk];
        c2 = [b.x, b.y - kk];
    }
    var Wd = doc.clientWidth;
    c1[0] = clamp(c1[0], 8, Wd - 8);
    c2[0] = clamp(c2[0], 8, Wd - 8);
    return 'M' + a.x.toFixed(1) + ' ' + a.y.toFixed(1) + ' C ' + c1[0].toFixed(1) + ' ' + c1[1].toFixed(1) + ', ' + c2[0].toFixed(1) + ' ' + c2[1].toFixed(1) + ', ' + b.x.toFixed(1) + ' ' + b.y.toFixed(1);
  }

  function makeSeg(d, layer, carry, id) {
    var svg = layer === 'back' ? tb : tf;
    var g = svgEl('g', {}, svg);
    var ghost = svgEl('path', { d: d, class: 'ghost', id: 'sg' + id }, g);
    var len = ghost.getTotalLength();
    var halo = svgEl('path', { d: d, class: 'halo', 'stroke-dasharray': len + ' ' + len, 'stroke-dashoffset': len }, g);
    var lit = svgEl('path', { d: d, class: 'lit', 'stroke-dasharray': len + ' ' + len, 'stroke-dashoffset': len }, g);

    var gl = svgEl('g', { class: 'hx' }, g);
    var glyphs = [];
    var step = PROPOSAL === 'B' ? 9 : 12;
    var seed = typeof id === 'number' ? id + 3 : String(id).length * 17;
    for (var dd = step; dd < len - 4; dd += step) {
      var p0 = ghost.getPointAtLength(dd);
      var p1 = ghost.getPointAtLength(Math.min(len, dd + 1));
      var nx = -(p1.y - p0.y), ny = p1.x - p0.x, nl = Math.hypot(nx, ny) || 1;
      var side = (glyphs.length % 2 ? 1 : -1) * (5 + hash(seed * 7 + glyphs.length) * 4.5);
      var t = svgEl('text', { x: (p0.x + nx / nl * side).toFixed(1), y: (p0.y + ny / nl * side + 3).toFixed(1), opacity: 0 }, gl);
      t.textContent = HEX[Math.floor(hash(seed * 31 + glyphs.length) * 16)];
      glyphs.push({ d: dd, el: t, o: '0' });
    }

    var lo = 0, hi = 0, TRAIL = PROPOSAL === 'B' ? 190 : 140;
    var mp = {
      setAttribute: function (_, off) {
        var dr = len - parseFloat(off), nhi = hi, nlo = lo, i;
        while (nhi < glyphs.length && glyphs[nhi].d <= dr) nhi++;
        while (nhi > 0 && glyphs[nhi - 1].d > dr) nhi--;
        while (nlo < glyphs.length && glyphs[nlo].d <= dr - TRAIL) nlo++;
        while (nlo > 0 && glyphs[nlo - 1].d > dr - TRAIL) nlo--;
        for (i = Math.min(lo, nlo); i < Math.max(hi, nhi); i++) {
          var gg = glyphs[i];
          var o = i >= nlo && i < nhi ? (0.72 * (1 - (dr - gg.d) / TRAIL)).toFixed(1) : '0';
          if (gg.o !== o) { gg.o = o; gg.el.setAttribute('opacity', o); }
        }
        lo = nlo; hi = nhi;
      }
    };
    return { d: d, layer: layer, carry: carry, path: ghost, len: len, lit: lit, halo: halo, mp: mp, g: g, last: -1e9 };
  }

  function layout() {
    var sc = $('#scene');
    if (sc) sc.style.setProperty('--k', Math.min(1, sc.clientWidth / 812).toFixed(4));
    var vh = window.innerHeight, H = doc.scrollHeight, W = doc.clientWidth;
    [tb, tf].forEach(function (s) {
      if (!s) return;
      s.innerHTML = '';
      s.setAttribute('height', H);
      s.setAttribute('viewBox', '0 0 ' + W + ' ' + H);
      s.style.height = H + 'px';
    });

    var segs = [], holds = [], ends = { src: [], dock: [] };
    var gutX = stations.length && stations[0].node ? P(stations[0].node).x : (mobile() ? 18 : 56);
    var add = function (a, b, layer, carry, shape) {
      var s = makeSeg(curve(a, b, shape, segs.length), layer, carry, segs.length);
      s.start = segs.length ? segs[segs.length - 1].start + segs[segs.length - 1].len : 0;
      s.a = a; s.b = b;
      segs.push(s);
      return s;
    };

    // O fio begins cleanly at #dia (below Hero and #dispositivos — zero lines on Hero sculpture or Mac/Android scene)
    var dayTop = P($('.day')).t;
    var A1 = { x: gutX, y: dayTop + (mobile() ? 32 : 64) };
    var prev = A1;

    stations.forEach(function (st) {
      var art0 = P(st.el), med0 = P(st.media);
      if (st.node) {
        st.node.style.top = (st.el.classList.contains('wide') || stacked() ? med0.t - art0.t - (mobile() ? 24 : 34) : 54) + 'px';
      }
      var node = st.node ? P(st.node) : { x: gutX, y: art0.t + 54 };
      var mr = P(st.media), art = P(st.el), R = { x: gutX, y: art.t + art.h - 10 };
      st.mr = mr;
      add(prev, node, 'front', true, 'spine');
      st.nodeD = segs[segs.length - 1].start + segs[segs.length - 1].len;

      var dockRect = P(st.dock), dock, dHold = { type: 'dock', st: st };
      if (st.undock && st.src) {
        var srcRect = P(st.src), srcEdge = P(st.src, 0.32, 0), uHold = { type: 'undock', st: st };
        add(node, { x: srcEdge.x, y: mr.t + 2 }, 'front', false, 'out');
        add({ x: srcEdge.x, y: mr.t + 2 }, srcEdge, 'front', false, 'line').innerOf = uHold;
        st.srcD = segs[segs.length - 1].start + segs[segs.length - 1].len;
        st.srcP = srcRect; st.srcRect = srcRect;
        ends.src.push(st.srcD);
        uHold.y = srcEdge.y;
        holds.push(uHold);
        dock = P($('.hd', st.dock) || st.dock, 0.5, 0);
        add(srcEdge, dock, 'front', true, 'v').innerOf = dHold;
      } else {
        dock = P(st.dock, 0.5, 0);
        add(node, { x: dock.x, y: mr.t + 2 }, 'front', true, 'out');
        add({ x: dock.x, y: mr.t + 2 }, dock, 'front', true, 'line').innerOf = dHold;
      }
      st.dockD = segs[segs.length - 1].start + segs[segs.length - 1].len;
      st.dockP = dockRect; st.dockRect = dockRect;
      ends.dock.push(st.dockD);
      dHold.y = dock.y;
      holds.push(dHold);
      add(dock, R, 'back', true, 'back');
      prev = R;
    });

    var pr = P(priv), privTop = pr.t, privH = pr.h;
    var pTop = { x: gutX, y: privTop }, pBot = { x: gutX, y: privTop + privH };
    add(prev, pTop, 'front', true, 'spine');
    var dTop = segs[segs.length - 1].start + segs[segs.length - 1].len;
    add(pTop, pBot, 'front', false, 'line');
    var dBot = segs[segs.length - 1].start + segs[segs.length - 1].len;

    var dlBox = dl ? P(dl) : { l: 0, t: privTop + privH + 400, w: W, h: 600 };
    var endsEl = $('.ends', dl);
    var endsBox = endsEl ? P(endsEl) : null;
    if (split && dl) {
      split.style.top = (endsBox ? Math.max(40, endsBox.t - dlBox.t - 6) : Math.max(40, P(pair).y - dlBox.t + 26)) + 'px';
    }
    var loomEntry = { x: gutX, y: dlBox.t + (mobile() ? 22 : 30) };
    var sp = split ? P(split) : { x: gutX, y: dlBox.t + 160 };
    add(pBot, loomEntry, 'front', false, 'spine');
    var total = segs[segs.length - 1].start + segs[segs.length - 1].len;

    holds.forEach(function (h) { h.d = h.type === 'dock' ? h.st.dockD : h.st.srcD; });
    holds.sort(function (a, b) { return a.d - b.d; });
    var K = [{ s: Math.max(0, dayTop - vh * 0.72), d: 0 }];
    holds.forEach(function (h) { h.s = h.y - vh * 0.55; K.push({ s: h.s, d: h.d, hold: h }); });
    K.push({ s: privTop - vh * 0.55, d: dTop });
    K.push({ s: privTop + privH - vh * 0.55, d: dBot });
    K.push({ s: Math.max(privTop + privH - vh * 0.55 + 80, dlBox.t - vh * 0.80), d: total });
    for (var k = 1; k < K.length; k++) if (K[k].s < K[k - 1].s + 80) K[k].s = K[k - 1].s + 80;
    holds.forEach(function (h) {
      var i = K.indexOf(K.filter(function (q) { return q.hold === h; })[0]);
      h.s = K[i].s;
      var gap = Math.min(K[i].s - K[i - 1].s, K[i + 1] ? K[i + 1].s - K[i].s : 1e9);
      h.W = Math.min(vh * 0.34, gap * 0.45);
      h.h = 0.34; h.p = 0; h.prevP = 0;
    });

    var dots = [tb, tf].map(function (svg) {
      var g = svgEl('g', {}, svg);
      svgEl('circle', { r: 9, class: 'hr' }, g);
      svgEl('circle', { r: 2.8, class: 'hd' }, g);
      return g;
    });

    var sr = stage ? stage.getBoundingClientRect() : { left: 0, top: 0 };
    var br = pb ? pb.getBoundingClientRect() : { left: 0, top: 0, width: 1, height: 1 };
    var pbDoc = P(pb);
    var stg = {
      top: P(stage).t, h: privH,
      qStart: pbDoc.t - vh * 0.55, qLen: vh * 0.58,
      pbL: br.left - sr.left, pbT: br.top - sr.top, pbW: br.width, pbH: br.height, gutX: gutX
    };

    var catNodes = $$('.cat-node').map(function (n) { return { el: n, y: P(n).y }; });
    var ends2 = $$('.end');
    var mBtn = ends2[0] ? $('.btn', ends2[0]) : null;
    var aBtn = ends2[1] ? $('.btn', ends2[1]) : null;

    var loomData = null;
    if (bridgeWire && dl) {
      bridgeWire.innerHTML = '';
      bridgeWire.setAttribute('viewBox', '0 0 ' + Math.max(1, dlBox.w).toFixed(1) + ' ' + Math.max(1, dlBox.h).toFixed(1));
      var defs = svgEl('defs', {}, bridgeWire);
      var gradHi = svgEl('linearGradient', { id: 'bwGradHi', x1: '0%', y1: '0%', x2: '100%', y2: '15%' }, defs);
      svgEl('stop', { offset: '0%', style: 'stop-color:var(--thread);stop-opacity:0.95' }, gradHi);
      svgEl('stop', { offset: '55%', style: 'stop-color:var(--thread);stop-opacity:0.65' }, gradHi);
      svgEl('stop', { offset: '100%', style: 'stop-color:var(--muted);stop-opacity:0.25' }, gradHi);

      var gradMid = svgEl('linearGradient', { id: 'bwGradMid', x1: '0%', y1: '0%', x2: '100%', y2: '15%' }, defs);
      svgEl('stop', { offset: '0%', style: 'stop-color:var(--muted);stop-opacity:0.72' }, gradMid);
      svgEl('stop', { offset: '100%', style: 'stop-color:var(--faint);stop-opacity:0.16' }, gradMid);

      var gradOut = svgEl('linearGradient', { id: 'bwGradOut', x1: '0%', y1: '0%', x2: '100%', y2: '0%' }, defs);
      svgEl('stop', { offset: '0%', style: 'stop-color:var(--thread);stop-opacity:0.88' }, gradOut);
      svgEl('stop', { offset: '100%', style: 'stop-color:var(--muted);stop-opacity:0.55' }, gradOut);

      var scBox = bridgeSculpEl ? P(bridgeSculpEl) : { l: dlBox.l + 120, t: dlBox.t + 24, w: 320, h: 200, x: dlBox.l + 280, y: dlBox.t + 124 };
      var ex = gutX - dlBox.l;
      var ey = loomEntry.y - dlBox.t;
      var sx = scBox.x - dlBox.l;
      var sy = scBox.y - dlBox.t;
      var spY = sp.y - dlBox.t;

      var filGroup = svgEl('g', {}, bridgeWire);
      var filaments = [];
      for (var fi = 0; fi < 18; fi++) {
        var u = (fi / 17) * 2 - 1;
        var tier = fi % 3;
        var tx = sx - scBox.w * (0.14 + (1 - Math.abs(u)) * 0.08 + tier * 0.03);
        var ty = sy + u * scBox.h * 0.42;
        var c1x = ex + scBox.w * (0.10 + (1 - Math.abs(u)) * 0.08);
        var c1y = ey + u * (mobile() ? 16 : 26);
        var c2x = tx - scBox.w * (0.20 + tier * 0.05);
        var c2y = ty + Math.sin(u * 2.4) * (mobile() ? 12 : 22);
        var fd = 'M' + ex.toFixed(1) + ' ' + ey.toFixed(1) + ' C ' + c1x.toFixed(1) + ' ' + c1y.toFixed(1) + ', ' + c2x.toFixed(1) + ' ' + c2y.toFixed(1) + ', ' + tx.toFixed(1) + ' ' + ty.toFixed(1);
        var fp = svgEl('path', {
          d: fd,
          class: 'bw-fil',
          stroke: tier === 2 ? 'url(#bwGradMid)' : 'url(#bwGradHi)',
          'stroke-width': tier === 0 ? '1.3' : tier === 1 ? '0.95' : '0.68',
          opacity: '0'
        }, filGroup);
        var flen = fp.getTotalLength();
        fp.setAttribute('stroke-dasharray', flen + ' ' + flen);
        fp.setAttribute('stroke-dashoffset', flen);
        filaments.push({
          el: fp,
          len: flen,
          lag: (fi / 17) * 0.16 + hash(fi * 13) * 0.06,
          opMax: tier === 0 ? 0.90 : tier === 1 ? 0.56 : 0.30,
          opSettle: tier === 0 ? 0.46 : tier === 1 ? 0.24 : 0.12
        });
      }

      var ox = sx - scBox.w * 0.14;
      var oy = sy + scBox.h * 0.28;
      var exitD = 'M' + ox.toFixed(1) + ' ' + oy.toFixed(1) + ' C ' + ox.toFixed(1) + ' ' + (oy + 48).toFixed(1) + ', ' + ex.toFixed(1) + ' ' + Math.max(oy + 24, spY - 58).toFixed(1) + ', ' + ex.toFixed(1) + ' ' + spY.toFixed(1);
      var exitPath = svgEl('path', { d: exitD, class: 'bw-branch', stroke: 'var(--thread)', 'stroke-width': '1.45', opacity: '0' }, bridgeWire);
      var exitLen = exitPath.getTotalLength();
      exitPath.setAttribute('stroke-dasharray', exitLen + ' ' + exitLen);
      exitPath.setAttribute('stroke-dashoffset', exitLen);

      var mBox = endMac ? P(endMac) : ends2[0] ? P(ends2[0]) : null;
      var aBox = endAndroid ? P(endAndroid) : ends2[1] ? P(ends2[1]) : null;
      var macBranch = null, andBranch = null, macLen = 0, andLen = 0, macDot = null, andDot = null;
      if (mBox && aBox) {
        var mx = mBox.l - dlBox.l + (mobile() ? 22 : 24);
        var my = mBox.t - dlBox.t;
        var ax = aBox.l - dlBox.l + (mobile() ? 22 : 24);
        var ay = aBox.t - dlBox.t;
        var macD = 'M' + ex.toFixed(1) + ' ' + spY.toFixed(1) + ' C ' + ex.toFixed(1) + ' ' + my.toFixed(1) + ', ' + (ex + 20).toFixed(1) + ' ' + my.toFixed(1) + ', ' + mx.toFixed(1) + ' ' + my.toFixed(1);
        var andD = Math.abs(ay - my) < 20
          ? 'M' + ex.toFixed(1) + ' ' + spY.toFixed(1) + ' C ' + (ex + 42).toFixed(1) + ' ' + (my - 5).toFixed(1) + ', ' + (ax - 88).toFixed(1) + ' ' + (ay - 5).toFixed(1) + ', ' + ax.toFixed(1) + ' ' + ay.toFixed(1)
          : 'M' + ex.toFixed(1) + ' ' + spY.toFixed(1) + ' C ' + ex.toFixed(1) + ' ' + (spY + (ay - spY) * 0.55).toFixed(1) + ', ' + ex.toFixed(1) + ' ' + ay.toFixed(1) + ', ' + ax.toFixed(1) + ' ' + ay.toFixed(1);

        macBranch = svgEl('path', { d: macD, class: 'bw-branch', stroke: 'url(#bwGradOut)', 'stroke-width': '1.35', opacity: '0' }, bridgeWire);
        andBranch = svgEl('path', { d: andD, class: 'bw-branch', stroke: 'url(#bwGradOut)', 'stroke-width': '1.35', opacity: '0' }, bridgeWire);
        macLen = macBranch.getTotalLength();
        andLen = andBranch.getTotalLength();
        macBranch.setAttribute('stroke-dasharray', macLen + ' ' + macLen);
        macBranch.setAttribute('stroke-dashoffset', macLen);
        andBranch.setAttribute('stroke-dasharray', andLen + ' ' + andLen);
        andBranch.setAttribute('stroke-dashoffset', andLen);

        macDot = svgEl('circle', { cx: mx.toFixed(1), cy: my.toFixed(1), r: '3.5', class: 'bw-dot', fill: 'var(--thread)', opacity: '0' }, bridgeWire);
        andDot = svgEl('circle', { cx: ax.toFixed(1), cy: ay.toFixed(1), r: '3.5', class: 'bw-dot', fill: 'var(--thread)', opacity: '0' }, bridgeWire);
      }

      loomData = {
        filaments: filaments,
        exitPath: exitPath, exitLen: exitLen,
        macBranch: macBranch, macLen: macLen, macDot: macDot,
        andBranch: andBranch, andLen: andLen, andDot: andDot
      };
    }

    G = {
      segs: segs, holds: holds, K: K, total: total, ends: ends,
      dots: dots, sp: sp, pm: mBtn ? P(mBtn, 0.5, 0.5) : sp, pa: aBtn ? P(aBtn, 0.5, 0.5) : sp,
      stg: stg, vh: vh, H: H, gutX: gutX, catNodes: catNodes, dayTop: dayTop,
      loomTop: dlBox.t, loom: loomData
    };
    $$('.rv').forEach(function (m) { m._diag = Math.hypot(m.offsetWidth, m.offsetHeight); });
    G.heroDiag = heroShot ? heroShot._diag : 900;
  }

  function segAt(d) {
    var s = G.segs, lo = 0, hi = s.length - 1;
    while (lo < hi) { var mid = (lo + hi + 1) >> 1; if (s[mid].start <= d) lo = mid; else hi = mid - 1; }
    return s[lo];
  }
  function pointAt(d) {
    var s = segAt(Math.min(d, G.total));
    return { p: s.path.getPointAtLength(clamp(d - s.start, 0, s.len)), seg: s };
  }

  var curPay = null, lastTxt = '';
  function setPayload(key) {
    var safeKey = PAY[key] ? key : 'notice';
    if (curPay === safeKey) return;
    curPay = safeKey;
    var p = PAY[safeKey];
    if (pAv) { pAv.innerHTML = p.av; pAv.className = 'av ' + p.cls; }
    lastTxt = '';
  }

  function scramble(str, rd, seed, tick) {
    var out = '';
    for (var i = 0; i < str.length; i++) {
      var c = str[i];
      if (c === ' ' || rd >= 0.999 || rd > hash(seed * 7 + i) * 0.92 + 0.04) out += c;
      else out += HEX[(Math.floor(hash(seed * 13 + i) * 16) + tick) & 15];
    }
    return out;
  }

  var lastMorphMode = '';
  function paintFunctionalMorph(mode, x, y, op, tick) {
    if (!fnMorph) return;
    if (op < 0.08 || reduced) { fnMorph.style.opacity = '0'; return; }
    if (lastMorphMode !== mode) {
      lastMorphMode = mode;
      fnMorph.dataset.mode = mode;
      if (mode === 'frames') fnMorph.innerHTML = '<i></i><i></i><i></i>';
      else if (mode === 'bubbles') fnMorph.innerHTML = '<span></span><span></span>';
      else if (mode === 'wave') fnMorph.innerHTML = '<s></s><s></s><s></s><s></s><s></s><s></s>';
      else if (mode === 'blocks') fnMorph.innerHTML = '<b></b><b></b><b></b>';
      else fnMorph.innerHTML = '';
    }
    fnMorph.style.opacity = (op * 0.9).toFixed(2);
    fnMorph.style.transform = 'translate(' + (x - 42).toFixed(1) + 'px,' + (y + 18).toFixed(1) + 'px)';
    if (mode === 'wave') {
      var bars = fnMorph.children;
      for (var i = 0; i < bars.length; i++) {
        var h = 6 + Math.abs(Math.sin((tick * 0.45) + i * 0.9)) * 16;
        bars[i].style.height = h.toFixed(1) + 'px';
      }
    }
  }

  function paintPacket(key, x, y, rd, op, z, scale, tick, atStart) {
    var safeKey = PAY[key] ? key : 'notice';
    setPayload(safeKey);
    var p = PAY[safeKey];
    var cipher = rd < 0.5;
    var t = scramble(p.t, rd, 3, tick);
    var s = scramble(p.s, rd, 9, tick);
    var em = rd > 0.6 ? (atStart ? (safeKey === 'file' ? 'no Mac' : 'no celular') : p.end) : 'TLS 1.3';
    var txt = t + '|' + s + '|' + em;
    if (txt !== lastTxt) {
      if (pT) pT.textContent = t;
      if (pS) pS.textContent = s;
      if (pEm) pEm.textContent = em;
      pkt.classList.toggle('cipher', cipher);
      pkt.classList.toggle('delivered', rd > 0.92 && !atStart);
      lastTxt = txt;
    }
    var w = pkt.offsetWidth || 200, h = pkt.offsetHeight || 42;
    pkt.style.zIndex = z;
    pkt.style.opacity = op.toFixed(3);
    var hw = w * scale / 2;
    x = clamp(x, 12 + hw, doc.clientWidth - 12 - hw);
    pkt.style.transform = 'translate(' + (x - w * scale / 2).toFixed(1) + 'px,' + (y - h * scale / 2).toFixed(1) + 'px) scale(' + scale.toFixed(3) + ')';
    paintFunctionalMorph(p.mode, x, y, op * (1 - Math.abs(rd - 0.5) * 0.6), tick);
    return { w: w, h: h };
  }

  function burst(x, y) {
    if (reduced || !fx) return;
    var ring = document.createElement('i');
    ring.className = 'ring';
    ring.style.left = x + 'px'; ring.style.top = y + 'px';
    fx.appendChild(ring);
    ring.animate([{ transform: 'scale(.25)', opacity: 0.9 }, { transform: 'scale(1.6)', opacity: 0 }], { duration: 850, easing: 'cubic-bezier(.16,1,.3,1)' }).onfinish = function () { ring.remove(); };
    for (var i = 0; i < 8; i++) {
      var g = document.createElement('i');
      var a = (i / 8) * Math.PI * 2 + Math.random() * 0.5, r = 30 + Math.random() * 34;
      g.textContent = HEX[(Math.random() * 16) | 0];
      g.style.left = x + 'px'; g.style.top = y + 'px';
      fx.appendChild(g);
      g.animate([
        { transform: 'translate(-50%,-50%)', opacity: 0.9 },
        { transform: 'translate(calc(-50% + ' + (Math.cos(a) * r).toFixed(0) + 'px), calc(-50% + ' + (Math.sin(a) * r).toFixed(0) + 'px))', opacity: 0 }
      ], { duration: 680 + Math.random() * 260, easing: 'cubic-bezier(.16,1,.3,1)' }).onfinish = (function (n) { return function () { n.remove(); }; })(g);
    }
  }

  function reveal(m, cx, cy, r, bl) {
    if (!m) return;
    m.style.setProperty('--cx', cx.toFixed(2) + '%');
    m.style.setProperty('--cy', cy.toFixed(2) + '%');
    m.style.setProperty('--r', r.toFixed(0) + 'px');
    m.style.setProperty('--bl', bl.toFixed(3));
  }
  function relPct(m, pt) { var r = m._r; return [(pt.x - r.l) / (r.w || 1) * 100, (pt.y - r.t) / (r.h || 1) * 100]; }

  // Section 2 (#dispositivos) 3-stage animation: Phone arrival -> Flyer flight -> Mac landing overlay (macImg stays Visao Geral)
  var phoneLive = $('#phoneLiveEvent');
  var demoFlyer = $('#demoFlyer');
  var macLiveOverlay = $('#macLiveOverlay');
  var demoTimers = [];
  var flyAnim = null;

  function clearDemoTimers() {
    while (demoTimers.length) clearTimeout(demoTimers.pop());
    if (flyAnim) { try { flyAnim.cancel(); } catch (e) {} flyAnim = null; }
    if (demoFlyer) demoFlyer.style.opacity = '0';
  }

  function setLandedCard(key) {
    if (!macLiveOverlay) return;
    $$('[data-card]', macLiveOverlay).forEach(function (card) {
      card.classList.toggle('is-landed', card.dataset.card === key);
    });
  }

  function runDeviceDemo(key, immediate) {
    var h = HERO[key] || HERO.notice;
    heroKey = HERO[key] ? key : 'notice';
    var p = PAY[heroKey];
    var pIc = $('#pIc'), pTx = $('#pTx'), st = $('#status');
    clearDemoTimers();

    if (pIc) { pIc.className = 'ic ' + p.cls; pIc.innerHTML = p.av; }
    if (pTx) pTx.innerHTML = h.row;
    if (heroTgt) heroTgt.style.opacity = '0';

    // Stage 1: Arrival inside Android phone screen
    if (phoneLive) {
      phoneLive.classList.remove('is-on', 'is-done', 'flash');
      phoneLive.innerHTML = h.phoneHtml;
      void phoneLive.offsetWidth;
      phoneLive.classList.add('is-on');
      if (immediate || reduced) phoneLive.classList.add('is-done');
      if (heroKey === 'photo' && !immediate && !reduced) phoneLive.classList.add('flash');
    }

    if (immediate || reduced) {
      setLandedCard(heroKey);
      if (st) st.innerHTML = '<span class="sig-dot green" aria-hidden="true"></span>' + h.stDone + ' · <b>TLS 1.3</b>';
      return;
    }

    setLandedCard('');
    if (phoneSculp) {
      if (typeof phoneSculp.triggerSend === 'function') phoneSculp.triggerSend(heroKey);
      else phoneSculp.pulse();
    }
    if (st) st.innerHTML = '<span class="sig-dot blue" aria-hidden="true"></span>' + h.stStart + ' · <b>TLS 1.3</b>';

    // Stage 2: Launch flying packet from Android to MacBook target
    demoTimers.push(setTimeout(function () {
      var devicesEl = $('.devices');
      var targetCard = macLiveOverlay ? $('[data-card="' + heroKey + '"]', macLiveOverlay) : null;
      if (!demoFlyer || !devicesEl || !phoneLive || !targetCard) {
        setLandedCard(heroKey);
        if (st) st.innerHTML = '<span class="sig-dot green" aria-hidden="true"></span>' + h.stDone + ' · <b>TLS 1.3</b>';
        return;
      }
      var kScale = parseFloat(getComputedStyle($('#scene')).getPropertyValue('--k')) || 1;
      var devRect = devicesEl.getBoundingClientRect();
      var srcRect = phoneLive.getBoundingClientRect();
      var dstRect = targetCard.getBoundingClientRect();

      var dfIc = $('.df-ic', demoFlyer);
      var dfB = $('.df-tx b', demoFlyer);
      var dfSm = $('.df-tx small', demoFlyer);
      if (dfIc) dfIc.innerHTML = h.thumb ? '<img src="' + h.thumb + '" alt="">' : h.av;
      if (dfB) dfB.textContent = h.title;
      if (dfSm) dfSm.textContent = h.sub;

      var sx = (srcRect.left - devRect.left + srcRect.width * 0.25) / kScale;
      var sy = (srcRect.top - devRect.top + srcRect.height * 0.5) / kScale;
      var dx = (dstRect.left - devRect.left + dstRect.width * 0.5) / kScale - 80;
      var dy = (dstRect.top - devRect.top + dstRect.height * 0.5) / kScale - 16;
      var mx = (sx + dx) * 0.5;
      var my = Math.min(sy, dy) - 36;

      demoFlyer.style.opacity = '1';
      flyAnim = demoFlyer.animate([
        { transform: 'translate(' + sx.toFixed(1) + 'px,' + sy.toFixed(1) + 'px) scale(0.86)', opacity: 0.95 },
        { transform: 'translate(' + mx.toFixed(1) + 'px,' + my.toFixed(1) + 'px) scale(1.02)', opacity: 1, offset: 0.5 },
        { transform: 'translate(' + dx.toFixed(1) + 'px,' + dy.toFixed(1) + 'px) scale(0.9)', opacity: 0 }
      ], { duration: 480, easing: 'cubic-bezier(0.22, 1, 0.36, 1)' });
    }, 420));

    // Receive beat: animate the MacBook app screen sculpture as the packet arrives
    demoTimers.push(setTimeout(function () {
      if (macSculp) {
        if (typeof macSculp.triggerSend === 'function') macSculp.triggerSend(heroKey);
        else macSculp.pulse();
      }
    }, 460));

    // Stage 3: Land on MacBook overlay + confirmation status
    demoTimers.push(setTimeout(function () {
      if (flyAnim) { try { flyAnim.cancel(); } catch (e) {} flyAnim = null; }
      if (demoFlyer) demoFlyer.style.opacity = '0';
      if (phoneLive) phoneLive.classList.add('is-done');
      setLandedCard(heroKey);
      if (st) st.innerHTML = '<span class="sig-dot green" aria-hidden="true"></span>' + h.stDone + ' · <b>TLS 1.3</b>';
    }, 890));
  }

  $$('.showcase .seg button').forEach(function (b) {
    b.addEventListener('click', function () {
      $$('.showcase .seg button').forEach(function (x) { x.setAttribute('aria-pressed', String(x === b)); });
      runDeviceDemo(b.dataset.k, false);
    });
  });

  // Auto-play the Notification transfer once when Section 2 scrolls into view
  var showcaseEl = $('#dispositivos');
  if (showcaseEl && 'IntersectionObserver' in window) {
    var autoDemoDone = false;
    var sio = new IntersectionObserver(function (entries) {
      if (entries[0].isIntersecting && !autoDemoDone) {
        autoDemoDone = true;
        sio.disconnect();
        if (!reduced) runDeviceDemo(heroKey, false);
      }
    }, { threshold: 0.35 });
    sio.observe(showcaseEl);
  }

  function glyphify(m) {
    if (!m) return;
    var cv = $('canvas.gl', m), img = $('img', m);
    if (!cv || !img || reduced || !window.Glyph) return;
    var fresh = cv.cloneNode();
    fresh.classList.remove('ready');
    cv.replaceWith(fresh);
    m.classList.remove('glyphed');
    var cs = getComputedStyle(doc);
    var rgb = function (v, fb) {
      var val = cs.getPropertyValue(v).trim();
      return val ? val.split(',').map(Number) : fb;
    };
    window.Glyph(fresh, img.currentSrc || img.src, {
      cell: mobile() ? 4.8 : 6.4,
      ink: rgb('--glyph-ink', [210, 214, 220]),
      accent: rgb('--glyph-accent', [59, 130, 246]),
      light: theme() === 'light',
      done: function () { m.classList.add('glyphed'); }
    });
  }

  var gio = 'IntersectionObserver' in window ? new IntersectionObserver(function (es) {
    es.forEach(function (e) { if (e.isIntersecting) { gio.unobserve(e.target); glyphify(e.target); } });
  }, { rootMargin: '120% 0px' }) : null;
  function observeGlyphs() {
    $$('.rv').forEach(function (m) {
      if (gio) { gio.unobserve(m); gio.observe(m); } else glyphify(m);
    });
  }

  var ICON_SUN = 'M12 17a5 5 0 1 0 0-10 5 5 0 0 0 0 10zM12 1v2M12 21v2M4.2 4.2l1.4 1.4M18.4 18.4l1.4 1.4M1 12h2M21 12h2M4.2 19.8l1.4-1.4M18.4 5.6l1.4-1.4';
  var ICON_MOON = 'M21 12.8A9 9 0 1 1 11.2 3a7 7 0 0 0 9.8 9.8z';

  function applyTheme(next) {
    doc.dataset.theme = next;
    try { localStorage.setItem('mastersync-theme', next); } catch (e) {}
    var dark = next === 'dark', btn = $('#themeBtn');
    if (btn) {
      btn.setAttribute('aria-label', dark ? 'Mudar para tema claro' : 'Mudar para tema escuro');
      btn.title = btn.getAttribute('aria-label');
      var icon = $('#themeIcon');
      if (icon) icon.setAttribute('d', dark ? ICON_SUN : ICON_MOON);
    }
    $$('img[data-shot]').forEach(function (im) {
      var src = shotSrc(im.dataset.shot);
      if (im.getAttribute('src') !== src) im.src = src;
    });
    if (heroSculp) heroSculp.setTheme(next);
    if (phoneSculp) phoneSculp.setTheme(next);
    if (macSculp) macSculp.setTheme(next);
    if (bridgeSculp) bridgeSculp.setTheme(next);
    observeGlyphs();
  }

  if ($('#themeBtn')) {
    $('#themeBtn').addEventListener('click', function () {
      applyTheme(theme() === 'dark' ? 'light' : 'dark');
    });
  }

  window.addEventListener('message', function (e) {
    if (!e.data || typeof e.data !== 'object') return;
    if (e.data.type === 'set-theme' && (e.data.theme === 'dark' || e.data.theme === 'light')) {
      applyTheme(e.data.theme);
    }
    if (e.data.type === 'set-reduced') {
      reduced = !!e.data.reduced;
      doc.classList.toggle('rm', reduced);
      if (heroSculp) heroSculp.setReducedMotion(reduced);
      if (phoneSculp) phoneSculp.setReducedMotion(reduced);
      if (macSculp) macSculp.setReducedMotion(reduced);
      if (bridgeSculp) bridgeSculp.setReducedMotion(reduced);
      boot();
    }
  });

  var lastS = -1, raf = 0;
  function render() {
    raf = 0;
    if (!G) return;
    var s = Math.max(0, window.scrollY), vh = G.vh, now = performance.now(), down = s >= lastS;
    var maxScroll = Math.max(1, G.H - vh);

    if (progBar) progBar.style.transform = 'scaleX(' + clamp(s / maxScroll, 0, 1).toFixed(4) + ')';

    // Hero 3D sculpture gentle scroll transition (NO wire connected to it)
    if (heroSculp) heroSculp.setMorph(clamp(s / Math.max(280, vh * 0.7), 0, 1));

    // Showcase (#dispositivos): keep Visão Geral clean (only lower empty band shows hex glyphs)
    if (heroShot) {
      heroShot.classList.toggle('band', true);
    }

    // Main thread along #dia -> #privacidade -> #recursos -> #split
    var head = 0;
    var sw = s;
    for (var i = 0; i < G.holds.length; i++) {
      var hd = G.holds[i], u = s - hd.s;
      if (Math.abs(u) < hd.W) {
        var x = u / hd.W, g = Math.sign(x) * Math.max(0, (Math.abs(x) - hd.h) / (1 - hd.h));
        sw = hd.s + hd.W * g;
        hd.p = clamp((x + hd.h) / (hd.h * 1.3));
      } else {
        hd.p = u < 0 ? 0 : 1;
      }
    }
    var K = G.K, kk = 0;
    while (kk < K.length - 2 && sw >= K[kk + 1].s) kk++;
    var t = clamp((sw - K[kk].s) / ((K[kk + 1].s - K[kk].s) || 1));
    head = clamp(lerp(K[kk].d, K[kk + 1].d, t * 0.7 + ease(t) * 0.3), 0, G.total);

    G.segs.forEach(function (sg) {
      var raw = clamp(head - sg.start, -10, sg.len + 170);
      if (Math.abs(raw - sg.last) < 0.5) return;
      sg.last = raw;
      var off = (sg.len - clamp(raw, 0, sg.len)).toFixed(1);
      sg.lit.setAttribute('stroke-dashoffset', off);
      sg.halo.setAttribute('stroke-dashoffset', off);
      sg.mp.setAttribute('x', sg.len - raw);
    });

    G.segs.forEach(function (sg) {
      if (!sg.innerOf) return;
      var o = lerp(0.5, 0.2, sstep(0.55, 1, sg.innerOf.p)).toFixed(3);
      if (sg._o !== o) { sg._o = o; sg.g.style.opacity = o; }
    });

    var hp = pointAt(head);
    var showHead = head > 4 && head < G.total - 2;
    G.dots.forEach(function (d, i) {
      var mine = (hp.seg.layer === 'back') === (i === 0);
      d.setAttribute('transform', 'translate(' + hp.p.x.toFixed(1) + ' ' + hp.p.y.toFixed(1) + ')');
      d.style.opacity = mine && showHead ? 1 : 0;
    });

    G.catNodes.forEach(function (c) { c.el.classList.toggle('on', hp.p.y >= c.y - 4); });

    stations.forEach(function (st) {
      var m = st.media; m._r = st.mr;
      var near = Math.abs(st.mr.t + st.mr.h / 2 - s - vh / 2) < vh * 1.6;
      if (st.node) st.node.classList.toggle('on', head >= st.nodeD - 2);
      var dh = G.holds.filter(function (h) { return h.st === st && h.type === 'dock'; })[0];
      var uh = G.holds.filter(function (h) { return h.st === st && h.type === 'undock'; })[0];
      if (!dh) return;
      var keyD = st.undock && uh ? st.srcD : st.dockD;
      var keyP = st.undock && uh ? st.srcP : st.dockP;
      var keyHold = st.undock && uh ? uh : dh;
      var a = sstep(keyD - 650, keyD, head), p = keyHold.p, diag = m._diag || 900;
      var r = p > 0 ? lerp(diag * 0.26, diag * 1.15, eOut(p)) : lerp(0, diag * 0.26, a);
      var after = sstep(st.dockD, st.dockD + 320, head);
      var bl = p < 1 ? p * 0.9 : 0.9 * (1 - after);
      if (near) { var c = relPct(m, keyP); reveal(m, c[0], c[1], r, bl); }

      var tp = dh.p, tgt = st.dock;
      if (tgt) {
        tgt.style.opacity = sstep(0.2, 0.7, tp).toFixed(3);
        tgt.style.transform = st.undock ? '' : 'scale(' + lerp(0.94, 1, eOut(tp)).toFixed(3) + ')';
        tgt.style.filter = tp < 1 && !st.undock ? 'blur(' + ((1 - tp) * 6).toFixed(1) + 'px)' : '';
      }
      if (st.undock && uh) {
        if (st.src) st.src.style.opacity = (uh.p < 1 ? sstep(0, 0.6, uh.p) : 1 - sstep(st.srcD, st.srcD + 160, head)).toFixed(3);
        var frac = clamp((head - st.srcD) / ((st.dockD - st.srcD) || 1)), n = frac * 5;
        st.cells.forEach(function (cl, k) {
          cl.classList.toggle('ok', n >= k + 1);
          cl.classList.toggle('now', n > k && n < k + 1);
          var bar = $('b', cl);
          if (bar) bar.style.transform = 'scaleX(' + clamp(n - k).toFixed(3) + ')';
        });
        if (st.blkN) st.blkN.textContent = dh.p >= 1 ? '5 de 5 · SHA‑256 conferido' : 'bloco ' + Math.min(5, Math.floor(n) + 1) + ' de 5 · em trânsito';
        if (tgt) tgt.style.opacity = Math.max(0.001, sstep(0, 0.25, frac)).toFixed(3);
      }
      if (dh.p >= 0.97 && dh.prevP < 0.97 && down) burst(st.dockRect.x, st.dockRect.y);
      dh.prevP = dh.p;
    });

    // Packet along #dia
    var stg = G.stg, inStage = s >= stg.qStart - 1 && s < stg.qStart + stg.qLen;
    if (!inStage && pkt) {
      if (head <= 4 || head >= G.total - 2) {
        pkt.style.opacity = '0';
        if (fnMorph) fnMorph.style.opacity = '0';
      } else {
        var seg = hp.seg, op = seg.carry ? 1 : 0, scale = 1, rd = 0, z = seg.layer === 'back' ? 3 : 10;
        var nxt = G.holds.filter(function (h) { return h.type === 'dock' && h.st.dockD >= head - 0.5; })[0];
        var pay = nxt ? nxt.st.pay : 'notice';
        var cur = G.holds.filter(function (h) { return h.p > 0 && h.p < 1; })[0];
        if (cur && cur.type === 'dock' && Math.abs(head - cur.st.dockD) < 1) op = 1 - sstep(0.5, 0.9, cur.p);
        if (cur && cur.type === 'undock' && Math.abs(head - cur.st.srcD) < 1) op = sstep(0.3, 1, cur.p);
        G.ends.dock.forEach(function (d) { if (Math.abs(head - d) < 1 && !cur) op = 0; });
        var lastDock = G.ends.dock.filter(function (d) { return d < head - 1; }).pop();
        if (lastDock !== undefined && head - lastDock < 140) op *= sstep(lastDock + 20, lastDock + 140, head);

        var rdA = 0, rdB = 0;
        G.ends.dock.forEach(function (d) { if (d >= head - 0.5) rdA = Math.max(rdA, 1 - sstep(30, 240, d - head)); });
        G.ends.src.forEach(function (d) { if (d <= head + 0.5) rdB = Math.max(rdB, 1 - sstep(30, 240, head - d)); });
        rd = Math.max(rdA, rdB);
        var atStart = rdB > rdA;

        var px = hp.p.x, py = hp.p.y, morph = 0, T = null;
        if (cur && cur.type === 'dock' && Math.abs(head - cur.st.dockD) < 1) { morph = cur.p; T = cur.st.dockRect; }
        var box = { w: pkt.offsetWidth || 230, h: pkt.offsetHeight || 42 };
        px += (1 - sstep(G.gutX + 40, G.gutX + 260, hp.p.x)) * (box.w / 2 + 16);

        var Tn = nxt ? nxt.st.dockRect : null, dD = nxt ? nxt.st.dockD : 0;
        var sT = 1;
        if (Tn && seg.carry && seg.layer === 'front') {
          sT = clamp(Math.min(Tn.w / box.w, Tn.h / box.h) * 0.92, 0.3, 1.35);
          var pre = 1 - sstep(8, 170, dD - head);
          px = lerp(px, Tn.x, pre * 0.55); py = lerp(py, Tn.y, pre * 0.55); scale = lerp(1, sT, pre * 0.7);
        }
        if (T) {
          var e = eOut(morph);
          sT = clamp(Math.min(T.w / box.w, T.h / box.h) * 0.92, 0.3, 1.35);
          px = lerp(px, T.x, e); py = lerp(py, T.y, e); scale = lerp(scale, sT, e);
        }
        if (cur && cur.type === 'undock' && Math.abs(head - cur.st.srcD) < 1) {
          var e2 = 1 - eOut(cur.p), R = cur.st.srcRect;
          px = lerp(px, R.x, e2); py = lerp(py, R.y, e2);
          scale = lerp(1, clamp(Math.min(R.w / box.w, R.h / box.h), 0.35, 1.8), e2);
        }
        paintPacket(pay, px, py, rd, op, z, scale, Math.floor(head / 16), atStart);
      }
    }

    // Chapter 5: Privacy floor-plan camera pull-back
    if (camera && Math.abs(s - stg.top) < stg.h + vh * 1.5) {
      var q = clamp((s - stg.qStart) / (stg.qLen || 1)), stTop = stg.top - s;
      var ce = ease(clamp((q - 0.08) / 0.37)), S0 = mobile() ? 2.2 : 2.6, S = Math.exp(lerp(Math.log(S0), 0, ce));
      var toL = function (vx, vy) { return { x: (vx - 20) / 700 * stg.pbW, y: (vy - 60) / 640 * stg.pbH }; };
      var Pp = toL(483, 610), Mp = toL(165, 205);
      var F0 = { x: Pp.x - stg.pbW * 0.2, y: Pp.y - stg.pbH * 0.18 };
      var fxp = lerp(F0.x, Pp.x, ce), fyp = lerp(F0.y, Pp.y, ce);
      var Tx = fxp - S * Pp.x, Ty = fyp - S * Pp.y;
      camera.style.transform = 'translate(' + Tx.toFixed(1) + 'px,' + Ty.toFixed(1) + 'px) scale(' + S.toFixed(4) + ')';
      if (walls) walls.style.opacity = lerp(0.35, 1, ce).toFixed(3);
      if (wifi) wifi.style.opacity = ce.toFixed(3);
      if (furn) furn.style.opacity = lerp(0.4, 1, ce).toFixed(3);
      lates.forEach(function (l) { l.style.opacity = sstep(0.7, 1, ce).toFixed(3); });
      if (inet) inet.style.opacity = sstep(0.5, 0.6, q).toFixed(3);
      var rt = ease(clamp((q - 0.45) / 0.33));
      if (route) {
        route.setAttribute('stroke-dasharray', routeLen + ' ' + routeLen);
        route.setAttribute('stroke-dashoffset', (routeLen * (1 - rt)).toFixed(1));
      }
      if (branch) {
        var phone = { x: stg.pbL + Tx + S * Pp.x, y: stg.pbT + Ty + S * Pp.y };
        var b0 = { x: stg.gutX, y: vh * 0.55 - stTop };
        branch.setAttribute('d', 'M' + b0.x + ' ' + b0.y + ' C ' + (b0.x + 40) + ' ' + (b0.y + 30) + ', ' + (phone.x - 70) + ' ' + phone.y + ', ' + phone.x + ' ' + phone.y);
        var bl = branch.getTotalLength(), bq = ease(clamp(q / 0.08));
        branch.setAttribute('stroke-dasharray', bl + ' ' + bl);
        branch.setAttribute('stroke-dashoffset', (bl * (1 - bq)).toFixed(1));
        branch.style.opacity = (1 - sstep(0.1, 0.4, q)).toFixed(3);
      }
      cipherRows.forEach(function (row, k) { row.classList.toggle('on', k === (q < 0.45 ? 0 : q < 0.78 ? 1 : 2)); });
      if (ct && q > 0.45 && q < 0.8) {
        var sh = Math.floor(q * 240) % 40;
        ct.textContent = ctBase.slice(sh * 3 % 90) + ' ' + ctBase.slice(0, sh * 3 % 90);
      }
      if (inStage && pkt && branch) {
        var sp, srd, sop = 1;
        if (q < 0.08) {
          var bl2 = branch.getTotalLength(), bq2 = ease(clamp(q / 0.08));
          var bp = branch.getPointAtLength(bl2 * bq2);
          sp = { x: bp.x + (1 - sstep(stg.gutX + 40, stg.gutX + 260, bp.x)) * ((pkt.offsetWidth || 230) / 2 + 16), y: bp.y };
          srd = sstep(0.55, 1, bq2);
        } else if (q < 0.45) {
          sp = { x: stg.pbL + Tx + S * Pp.x, y: stg.pbT + Ty + S * Pp.y };
          srd = 1;
        } else if (q < 0.78) {
          var rp = route.getPointAtLength(routeLen * rt), rl = toL(rp.x, rp.y);
          sp = { x: stg.pbL + Tx + S * rl.x, y: stg.pbT + Ty + S * rl.y };
          srd = Math.max(1 - sstep(0, 0.16, rt), sstep(0.84, 1, rt));
        } else {
          sp = { x: stg.pbL + Tx + S * Mp.x, y: stg.pbT + Ty + S * Mp.y };
          srd = 1; sop = 1 - sstep(0.86, 0.93, q);
        }
        paintPacket('notice', sp.x, s + stTop + sp.y, srd, sop, 10, 1, Math.floor(q * 400), q < 0.45 || (q < 0.78 && rt < 0.5));
        if (q >= 0.82 && (G.privPrev || 0) < 0.82 && down) burst(stg.pbL + Tx + S * Mp.x, s + stTop + stg.pbT + Ty + S * Mp.y);
      }
      G.privPrev = q;
    }

    // Chapter 6: Transition Loom (18 metallic filaments -> 3D Sculpture -> Mac & Android endpoints) + Pairing
    var loomStart = Math.max(0, G.loomTop - vh * 0.92);
    var loomEnd = Math.max(loomStart + 180, Math.min(maxScroll - 12, G.loomTop - vh * 0.24));
    var loomP = clamp((s - loomStart) / ((loomEnd - loomStart) || 1), 0, 1);

    if (bridgeSculp && typeof bridgeSculp.setLoomProgress === 'function') {
      bridgeSculp.setLoomProgress(loomP);
    }

    if (dlThesis) {
      var tp = sstep(0.18, 0.72, loomP);
      dlThesis.style.opacity = lerp(0.45, 1, tp).toFixed(3);
      dlThesis.style.transform = 'translateY(' + ((1 - tp) * 10).toFixed(1) + 'px)';
    }

    var ld = G.loom;
    if (ld) {
      for (var fi = 0; fi < ld.filaments.length; fi++) {
        var fObj = ld.filaments[fi];
        var drawP = clamp((loomP - fObj.lag) / 0.42, 0, 1);
        var settleFade = sstep(0.60, 0.94, loomP);
        fObj.el.setAttribute('stroke-dashoffset', (fObj.len * (1 - ease(drawP))).toFixed(1));
        fObj.el.setAttribute('opacity', (drawP > 0 ? lerp(fObj.opMax, fObj.opSettle, settleFade) * sstep(0, 0.14, drawP) : 0).toFixed(3));
      }
      if (ld.exitPath) {
        var exP = ease(clamp((loomP - 0.56) / 0.22, 0, 1));
        ld.exitPath.setAttribute('stroke-dashoffset', (ld.exitLen * (1 - exP)).toFixed(1));
        ld.exitPath.setAttribute('opacity', exP > 0 ? (0.4 + 0.55 * exP).toFixed(3) : '0');
      }
      if (ld.macBranch && ld.andBranch) {
        var brP = ease(clamp((loomP - 0.74) / 0.22, 0, 1));
        ld.macBranch.setAttribute('stroke-dashoffset', (ld.macLen * (1 - brP)).toFixed(1));
        ld.andBranch.setAttribute('stroke-dashoffset', (ld.andLen * (1 - brP)).toFixed(1));
        var brOp = brP > 0 ? (0.45 + 0.5 * brP).toFixed(3) : '0';
        ld.macBranch.setAttribute('opacity', brOp);
        ld.andBranch.setAttribute('opacity', brOp);
        var dotOn = loomP >= 0.90;
        var dotColor = dotOn ? 'var(--sig-green)' : 'var(--thread)';
        if (ld.macDot) {
          ld.macDot.setAttribute('opacity', brP > 0.85 ? '1' : '0');
          ld.macDot.setAttribute('fill', dotColor);
        }
        if (ld.andDot) {
          ld.andDot.setAttribute('opacity', brP > 0.85 ? '1' : '0');
          ld.andDot.setAttribute('fill', dotColor);
        }
      }
    }

    var f0 = Math.max(0, G.sp.y - vh * 0.74);
    var f = clamp((s - f0) / Math.max(120, maxScroll - f0));
    var cs = [sstep(0.28, 0.42, f) * (1 - sstep(0.72, 0.82, f)), sstep(0.46, 0.60, f), sstep(0.70, 0.84, f)];
    chips.forEach(function (c, k) {
      c.style.opacity = (cs[k] || 0).toFixed(3);
      c.style.transform = 'translateY(' + ((1 - (cs[k] || 0)) * 8).toFixed(1) + 'px)';
    });

    var paired = f >= 0.90;
    if (dl && paired !== dl.classList.contains('paired')) {
      dl.classList.toggle('paired', paired);
    }

    if (pair) {
      var msg = f < 0.30
        ? 'Pareamento por QR: o Mac gera, o Android lê, você autoriza. <b>Uma vez só.</b>'
        : f < 0.54
        ? '<span class="sig-dot blue" aria-hidden="true"></span>1/3 · O Mac gera um QR que <b>vale 3 minutos</b>.'
        : f < 0.76
        ? '<span class="sig-dot blue" aria-hidden="true"></span>2/3 · O Android lê o QR e <b>confere o certificado</b> do Mac.'
        : f < 0.90
        ? '<span class="sig-dot amber" aria-hidden="true"></span>3/3 · O Mac mostra o nome e o modelo do aparelho. <b>Você autoriza.</b>'
        : '<span class="sig-dot green" aria-hidden="true"></span><b>Pareado.</b> O Mac e o Android conversam direto, pela sua rede.';
      if (pair._m !== msg) { pair.innerHTML = msg; pair._m = msg; pair.classList.toggle('done', paired); }
    }

    lastS = s;
  }

  function tick() { if (!reduced && !raf) raf = requestAnimationFrame(render); }

  function renderStatic() {
    if (!G) return;
    if (heroSculp) { heroSculp.setMorph(0); heroSculp.setStatus('connected'); }
    if (phoneSculp) { phoneSculp.setMorph(0); phoneSculp.setStatus('connected'); }
    if (macSculp) { macSculp.setMorph(0); macSculp.setStatus('connected'); }
    if (bridgeSculp && typeof bridgeSculp.setLoomProgress === 'function') bridgeSculp.setLoomProgress(1);
    if (dlThesis) { dlThesis.style.opacity = ''; dlThesis.style.transform = ''; }
    var ld = G.loom;
    if (ld) {
      ld.filaments.forEach(function (fObj) {
        fObj.el.setAttribute('stroke-dashoffset', '0');
        fObj.el.setAttribute('opacity', fObj.opSettle.toFixed(2));
      });
      if (ld.exitPath) {
        ld.exitPath.setAttribute('stroke-dashoffset', '0');
        ld.exitPath.setAttribute('opacity', '0.85');
      }
      if (ld.macBranch) {
        ld.macBranch.setAttribute('stroke-dashoffset', '0');
        ld.macBranch.setAttribute('opacity', '0.9');
      }
      if (ld.andBranch) {
        ld.andBranch.setAttribute('stroke-dashoffset', '0');
        ld.andBranch.setAttribute('opacity', '0.9');
      }
      if (ld.macDot) { ld.macDot.setAttribute('opacity', '1'); ld.macDot.setAttribute('fill', 'var(--sig-green)'); }
      if (ld.andDot) { ld.andDot.setAttribute('opacity', '1'); ld.andDot.setAttribute('fill', 'var(--sig-green)'); }
    }
    G.segs.forEach(function (sg) {
      sg.lit.setAttribute('stroke-dashoffset', 0);
      sg.halo.setAttribute('stroke-dashoffset', 0);
      sg.mp.setAttribute('x', -99999);
      if (sg.innerOf) sg.g.style.opacity = 0.2;
    });
    G.dots.forEach(function (d) { d.style.opacity = 0; });
    if (pkt) pkt.style.opacity = 0;
    if (fnMorph) fnMorph.style.opacity = 0;
    G.catNodes.forEach(function (c) { c.el.classList.add('on'); });
    stations.forEach(function (st) {
      if (st.node) st.node.classList.add('on');
      if (st.dock) st.dock.style.cssText = st.dock.style.cssText.replace(/opacity[^;]*;?|filter[^;]*;?|transform[^;]*;?/g, '');
    });
    if (camera) camera.style.transform = '';
    if (route) { route.removeAttribute('stroke-dasharray'); route.removeAttribute('stroke-dashoffset'); }
    if (branch) branch.style.opacity = 0;
    [walls, wifi, furn, inet].concat(lates).forEach(function (x) { if (x) x.style.opacity = ''; });
    if (dl) dl.classList.add('paired');
    if (pair) {
      pair.classList.add('done');
      pair.innerHTML = '<span class="sig-dot green" aria-hidden="true"></span><b>Pareado.</b> O Mac gera um QR, o Android lê e confere o certificado, você autoriza. Depois, os dois conversam direto pela sua rede.';
    }
  }

  var explorer = null;
  function boot() {
    layout();
    if (!explorer && window.initFeatureExplorer) {
      explorer = window.initFeatureExplorer({
        isReduced: function () { return reduced; },
        onResize: function () {
          if (!G) return;
          doc.classList.add('settling');
          setTimeout(function () {
            layout();
            if (reduced) renderStatic(); else render();
            if (explorer) explorer.refreshLink();
            doc.classList.remove('settling');
          }, 40);
        }
      });
    } else if (explorer) {
      explorer.refreshLink();
    }
    if (reduced) { renderStatic(); return; }
    observeGlyphs();
    render();
  }

  window.addEventListener('scroll', tick, { passive: true });
  var rz;
  window.addEventListener('resize', function () {
    clearTimeout(rz);
    rz = setTimeout(function () {
      layout();
      if (explorer) explorer.refreshLink();
      if (reduced) renderStatic(); else { observeGlyphs(); render(); }
    }, 150);
  });
  RM.addEventListener('change', function (e) {
    reduced = e.matches;
    doc.classList.toggle('rm', reduced);
    if (heroSculp) heroSculp.setReducedMotion(reduced);
    if (phoneSculp) phoneSculp.setReducedMotion(reduced);
    if (macSculp) macSculp.setReducedMotion(reduced);
    if (bridgeSculp) bridgeSculp.setReducedMotion(reduced);
    boot();
  });

  runDeviceDemo('notice', true);
  applyTheme(theme());
  Promise.all([
    document.fonts ? document.fonts.ready : Promise.resolve(),
    new Promise(function (r) { if (document.readyState === 'complete') r(); else window.addEventListener('load', r); })
  ]).then(boot);
})();
