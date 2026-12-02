/* masterSync — hex glyph field renderer (fixed async unmount safety + functional monochrome palette). */
(function () {
  'use strict';
  var HEX = '0123456789abcdef';
  function hash(i, j) {
    var h = Math.sin(i * 127.1 + j * 311.7) * 43758.5453;
    return h - Math.floor(h);
  }

  window.Glyph = function (canvas, src, o) {
    o = o || {};
    var cell = o.cell || 6.4;
    var ink = o.ink || [210, 214, 220];
    var accent = o.accent || [59, 130, 246];
    var ctx = canvas ? canvas.getContext('2d') : null;
    if (!ctx) return;

    var img = new Image();
    img.decoding = 'async';
    img.onload = function () {
      // Fix for site/js/glyph.js:14 — guard against canvas removed during rapid theme switch
      var box = canvas.parentNode;
      if (!canvas.isConnected || !box) return;
      var W = box.clientWidth;
      var H = box.clientHeight;
      if (!W || !H) return;

      var dpr = Math.min(2, window.devicePixelRatio || 1);
      var ch = cell * 1.55;
      var cols = Math.ceil(W / cell);
      var rows = Math.ceil(H / ch);
      canvas.width = Math.round(W * dpr);
      canvas.height = Math.round(H * dpr);
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

      var off = document.createElement('canvas');
      off.width = cols;
      off.height = rows;
      var oc = off.getContext('2d');
      oc.drawImage(img, 0, 0, cols, rows);

      var data;
      try {
        data = oc.getImageData(0, 0, cols, rows).data;
      } catch (e) {
        return;
      }

      ctx.clearRect(0, 0, W, H);
      ctx.font = (cell * 1.16) + 'px "Geist Mono", ui-monospace, monospace';
      ctx.textBaseline = 'top';

      for (var j = 0; j < rows; j++) {
        for (var i = 0; i < cols; i++) {
          var k = (j * cols + i) * 4;
          var r = data[k], g = data[k + 1], b = data[k + 2];
          var L = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255;
          // Preserve functional signal highlights only in rare high-luminance active pixels
          var signal = (g > r + 28 && g > 110) || (b > r + 35 && b > 130);
          var c = signal ? accent : ink;
          var a = signal ? 0.72 : (o.light ? Math.min(0.75, 0.1 + (1 - L) * 0.92) : Math.min(0.82, 0.08 + L * 0.95));
          ctx.fillStyle = 'rgba(' + c[0] + ',' + c[1] + ',' + c[2] + ',' + a.toFixed(3) + ')';
          ctx.fillText(HEX[Math.floor(hash(i, j) * 16)], i * cell, j * ch);
        }
      }
      canvas.classList.add('ready');
      if (o.done) o.done();
    };
    img.src = src;
  };
})();
