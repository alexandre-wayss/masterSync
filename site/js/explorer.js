/* masterSync — Compact Feature Explorer (34 real features, 7 categories, unified version).
   Fixes the negative count bug when search results <= 8 and supports keyboard + reduced motion. */
(function () {
  'use strict';

  var $ = function (q, c) { return (c || document).querySelector(q); };
  var $$ = function (q, c) { return [].slice.call((c || document).querySelectorAll(q)); };

  window.initFeatureExplorer = function (opts) {
    opts = opts || {};
    var rx = $('#rx');
    if (!rx) return { refreshLink: function () {} };

    var cats = $$('.rx-cat', rx);
    var panels = cats.map(function (c) { return $('#' + c.getAttribute('aria-controls')); });
    var results = $('#rxResults');
    var resList = $('.rx-list', results);
    var empty = $('.rx-empty', results);
    var moreLink = $('.rx-more', results);
    var path = $('#rxPath');
    var input = $('#recFind');
    var count = $('#recCount');
    var cur = 0;
    var q = '';

    var rows = $$('.rx-f', rx).filter(function (r) { return !r.closest('#rxResults'); });
    var fold = function (t) { return t.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase(); };
    var stems = function (s) {
      return s.split(/\s+/).filter(Boolean).map(function (w) {
        var st = w.replace(/(oes|aes|ao|ais|eis|es|s)$/, '');
        return st.length >= 3 ? st : w;
      });
    };
    var safe = function (t) { return t.replace(/&/g, '&amp;').replace(/</g, '&lt;'); };

    rows.forEach(function (r) {
      r._cat = panels.indexOf(r.closest('.rx-panel'));
      r._k = fold(r.textContent);
    });

    var total = rows.length;
    var counts = cats.map(function (c) { return $('.ct b', c); });
    var base = counts.map(function (b) { return b.textContent; });
    var narrow = function () { return window.innerWidth <= 720; };

    function mark(text, ss) {
      var f = fold(text), hits = [];
      ss.forEach(function (st) {
        var i = 0, j;
        while ((j = f.indexOf(st, i)) > -1) {
          hits.push([j, j + st.length]);
          i = j + st.length;
        }
      });
      if (!hits.length) return safe(text);
      hits.sort(function (a, b) { return a[0] - b[0]; });
      var out = '', at = 0;
      hits.forEach(function (h) {
        if (h[0] < at) return;
        out += safe(text.slice(at, h[0])) + '<mark>' + safe(text.slice(h[0], h[1])) + '</mark>';
        at = h[1];
      });
      return out + safe(text.slice(at));
    }

    function rxLink(animate) {
      if (narrow() || !path || !cats[cur]) return;
      var targetPanel = q ? results : panels[cur];
      if (!targetPanel) return;
      var box = rx.getBoundingClientRect();
      var c = cats[cur].getBoundingClientRect();
      var pn = targetPanel.getBoundingClientRect();
      if (!c.width || !pn.width || q) {
        path.setAttribute('d', '');
        return;
      }
      var x1 = c.right - box.left + 10;
      var y1 = c.top + c.height / 2 - box.top;
      var x2 = pn.left - box.left - 14;
      var y2 = pn.top - box.top + 10;
      var mx = (x1 + x2) / 2;
      path.setAttribute('d', 'M' + x1.toFixed(1) + ' ' + y1.toFixed(1) + ' C ' + mx.toFixed(1) + ' ' + y1.toFixed(1) + ', ' + mx.toFixed(1) + ' ' + y2.toFixed(1) + ', ' + x2.toFixed(1) + ' ' + y2.toFixed(1));
      var L = path.getTotalLength();
      var reduced = opts.isReduced ? opts.isReduced() : false;
      path.style.transition = 'none';
      path.style.strokeDasharray = L + ' ' + L;
      path.style.strokeDashoffset = animate && !reduced ? L : 0;
      if (animate && !reduced) {
        path.getBoundingClientRect();
        path.style.transition = 'stroke-dashoffset .55s cubic-bezier(.16,1,.3,1)';
        path.style.strokeDashoffset = 0;
      }
    }

    function show(i, user) {
      var mobileToggle = narrow() && i === cur && cats[i].getAttribute('aria-expanded') === 'true';
      if (q && user) { input.value = ''; apply(); }
      cur = i;
      cats.forEach(function (c, k) {
        var on = k === i && !mobileToggle;
        c.setAttribute('aria-expanded', String(on));
        panels[k].classList.toggle('is-on', on);
      });
      rxLink(true);
    }

    cats.forEach(function (c, i) {
      c.addEventListener('click', function () { show(i, true); });
    });

    rx.addEventListener('keydown', function (e) {
      var i = cats.indexOf(document.activeElement);
      if (i < 0 || narrow()) return;
      var n = e.key === 'ArrowDown' ? i + 1 : e.key === 'ArrowUp' ? i - 1 : e.key === 'Home' ? 0 : e.key === 'End' ? cats.length - 1 : -1;
      if (n < 0 || n >= cats.length || (n === i && e.key.indexOf('Arrow') === 0)) return;
      e.preventDefault();
      cats[n].focus();
      show(n, true);
    });

    function apply() {
      q = fold(input.value.trim());
      var ss = stems(q);
      var hits = [];
      var perCat = cats.map(function () { return 0; });

      rows.forEach(function (r) {
        var hit = !ss.length || ss.every(function (st) { return r._k.indexOf(st) > -1; });
        if (hit && ss.length) {
          hits.push(r);
          perCat[r._cat]++;
        }
      });

      rx.classList.toggle('searching', !!q);
      cats.forEach(function (c, k) {
        counts[k].textContent = q ? String(perCat[k]) : base[k];
        counts[k].classList.toggle('hits', !!q && perCat[k] > 0);
        c.classList.toggle('zero', !!q && !perCat[k]);
      });

      resList.innerHTML = '';
      if (q) {
        hits.slice(0, 8).forEach(function (r, i) {
          var li = r.cloneNode(true);
          li.style.setProperty('--i', i);
          $('.rx-main b', li).innerHTML = mark($('.rx-main b', r).textContent, ss);
          $('.rx-main .dt', li).innerHTML = mark($('.rx-main .dt', r).textContent, ss);
          var tag = document.createElement('span');
          tag.className = 'cat-of';
          tag.textContent = $('.nm', cats[r._cat]).textContent;
          $('.rx-main', li).appendChild(tag);
          var d = $('details', li);
          if (d) d.setAttribute('name', 'rxres');
          resList.appendChild(li);
        });
        empty.hidden = hits.length > 0;
        // Fix negative count bug: only show overflow link when hits > 8
        var extra = hits.length - 8;
        moreLink.hidden = extra <= 0;
        if (extra > 0) {
          moreLink.textContent = 'E mais ' + extra + (extra === 1 ? ' recurso' : ' recursos') + ' no catálogo completo';
          moreLink.href = 'recursos.html?q=' + encodeURIComponent(input.value.trim());
        } else {
          moreLink.textContent = '';
        }
      } else {
        empty.hidden = true;
        moreLink.hidden = true;
      }

      var msg;
      if (q) {
        msg = '<b>' + hits.length + '</b> ' + (hits.length === 1 ? 'recurso encontrado.' : 'recursos encontrados.');
      } else {
        msg = '<b>' + total + '</b> recursos incluídos no masterSync.';
      }
      count.innerHTML = msg;
      rxLink(false);
    }

    input.addEventListener('input', apply);
    input.addEventListener('keydown', function (e) {
      if (e.key === 'Escape') { input.value = ''; apply(); }
    });

    if (narrow()) {
      cats.forEach(function (c, k) {
        c.setAttribute('aria-expanded', 'false');
        panels[k].classList.remove('is-on');
      });
    }

    if ('ResizeObserver' in window && opts.onResize) {
      var lastH = 0, t;
      new ResizeObserver(function () {
        var h = rx.offsetHeight;
        if (!lastH) { lastH = h; return; }
        if (Math.abs(h - lastH) < 2) return;
        lastH = h;
        clearTimeout(t);
        t = setTimeout(function () {
          opts.onResize();
          rxLink(false);
        }, 200);
      }).observe(rx);
    }

    rxLink(false);
    return { refreshLink: function () { rxLink(false); } };
  };
})();
