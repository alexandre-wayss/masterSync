// masterSync — full feature catalog (unified single version, 34 real features): theme and instant search.
(function () {
  'use strict';
  var doc = document.documentElement;
  var $ = function (q, c) { return (c || document).querySelector(q); };
  var $$ = function (q, c) { return [].slice.call((c || document).querySelectorAll(q)); };

  // theme
  var ICON_SUN = 'M12 17a5 5 0 1 0 0-10 5 5 0 0 0 0 10zM12 1v2M12 21v2M4.2 4.2l1.4 1.4M18.4 18.4l1.4 1.4M1 12h2M21 12h2M4.2 19.8l1.4-1.4M18.4 5.6l1.4-1.4';
  var ICON_MOON = 'M21 12.8A9 9 0 1 1 11.2 3a7 7 0 0 0 9.8 9.8z';
  var theme = function () { return doc.dataset.theme === 'light' ? 'light' : 'dark'; };
  function paint() {
    var dark = theme() === 'dark', btn = $('#themeBtn');
    btn.setAttribute('aria-label', dark ? 'Mudar para tema claro' : 'Mudar para tema escuro'); btn.title = btn.getAttribute('aria-label');
    $('#themeIcon').setAttribute('d', dark ? ICON_SUN : ICON_MOON);
  }
  $('#themeBtn').addEventListener('click', function () {
    var next = theme() === 'dark' ? 'light' : 'dark';
    doc.dataset.theme = next;
    try { localStorage.setItem('mastersync-theme', next); } catch (e) {}
    paint();
  });
  paint();

  // instant search: unmatched rows dim while the table preserves structure
  var sec = $('.rec'), rows = $$('tr.f', sec), input = $('#recFind'), count = $('#recCount'), none = $('#recNone');
  var fold = function (t) { return t.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase(); };
  var stems = function (s) { return s.split(/\s+/).filter(Boolean).map(function (w) { var st = w.replace(/(oes|aes|ao|ais|eis|es|s)$/, ''); return st.length >= 3 ? st : w; }); };
  var safe = function (t) { return t.replace(/&/g, '&amp;').replace(/</g, '&lt;'); };
  rows.forEach(function (r) { r._b = $('b', r); r._d = $('.dt', r); r._bt = r._b.textContent; r._dt = r._d.textContent; r._k = fold(r.textContent); });
  var total = rows.length;
  function mark(text, ss) {
    var f = fold(text), hits = [];
    ss.forEach(function (st) { var i = 0, j; while ((j = f.indexOf(st, i)) > -1) { hits.push([j, j + st.length]); i = j + st.length; } });
    if (!hits.length) return safe(text);
    hits.sort(function (a, b) { return a[0] - b[0]; });
    var out = '', at = 0;
    hits.forEach(function (h) { if (h[0] < at) return; out += safe(text.slice(at, h[0])) + '<mark>' + safe(text.slice(h[0], h[1])) + '</mark>'; at = h[1]; });
    return out + safe(text.slice(at));
  }
  function apply() {
    var q = fold(input.value.trim()), ss = stems(q), hits = 0, first = null;
    rows.forEach(function (r) {
      var hit = ss.every(function (st) { return r._k.indexOf(st) > -1; });
      r.classList.toggle('miss', !hit);
      r._b.innerHTML = mark(r._bt, ss); r._d.innerHTML = mark(r._dt, ss);
      if (hit) { hits++; if (!first && q) first = r; }
    });
    none.hidden = !q || hits > 0;
    count.innerHTML = q
      ? '<b>' + hits + '</b> ' + (hits === 1 ? 'recurso encontrado.' : 'recursos encontrados.')
      : '<b>' + total + '</b> recursos incluídos no masterSync.';
    return first;
  }
  input.addEventListener('input', apply);
  input.addEventListener('keydown', function (e) { if (e.key === 'Escape') { input.value = ''; apply(); } });
  // arriving from the landing's search: ?q=… fills the search and scrolls to the first match
  var q0 = new URLSearchParams(location.search).get('q');
  if (q0) {
    input.value = q0;
    var first = apply();
    if (first) first.scrollIntoView({ block: 'center' });
  }
})();
