/* masterSync — Real-time WebGL 3D Chrome Sculpture + Scroll Morph Engine
   Consumes canonical geometry from window.masterSyncMesh (assets/brand/escultura-data.js).
   Supports 4 states (disconnected, connecting, connected, transferring), 3 materials (chrome, wireframe, particles),
   3 morph styles (A: filament ribbon, B: kinetic particles, C: optical hairline), pointer reaction, drag orbit,
   theme-adaptive studio chrome shading, optical transfer pulse, reduced-motion, visibility pause, and Canvas2D fallback. */
(function () {
  'use strict';

  var clamp = function (v, lo, hi) { return Math.max(lo, Math.min(hi, v)); };
  var mix = function (a, b, t) { return a + (b - a) * t; };
  var smoothstep = function (a, b, x) { var t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };

  var parsedCache = null;
  function getGeometryData() {
    if (parsedCache) return parsedCache;
    var packed = window.masterSyncMesh;
    if (!packed || !packed.floats) return null;
    var bin = atob(packed.floats);
    var bytes = new Uint8Array(bin.length);
    for (var i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
    var floats = new Float32Array(bytes.buffer);
    var vCount = floats.length / 7;
    var splitVertex = packed.lengths[0];

    // Pack 8 floats per vertex: px, py, pz, nx, ny, nz, t_path, side (0 or 1)
    var verts = new Float32Array(vCount * 8);
    // Also build wireframe line buffer (sample every triangle's 3 edges) and particle subset
    var wireVerts = [];
    var partVerts = [];
    for (var v = 0; v < vCount; v++) {
      var s = v * 7, d = v * 8;
      var side = v < splitVertex ? 0.0 : 1.0;
      verts[d] = floats[s];
      verts[d + 1] = floats[s + 1];
      verts[d + 2] = floats[s + 2];
      verts[d + 3] = floats[s + 3];
      verts[d + 4] = floats[s + 4];
      verts[d + 5] = floats[s + 5];
      verts[d + 6] = floats[s + 6];
      verts[d + 7] = side;
      if (v % 5 === 0) {
        for (var k = 0; k < 8; k++) partVerts.push(verts[d + k]);
      }
    }
    // Extract triangle edges (stride 3 vertices)
    for (var t = 0; t + 2 < vCount; t += 3) {
      if ((t % 6) !== 0) continue; // clean architectural wireframe density without moire
      var idxs = [t, t + 1, t + 1, t + 2, t + 2, t];
      for (var e = 0; e < idxs.length; e++) {
        var base = idxs[e] * 8;
        for (var c = 0; c < 8; c++) wireVerts.push(verts[base + c]);
      }
    }
    parsedCache = {
      verts: verts,
      vCount: vCount,
      wire: new Float32Array(wireVerts),
      wireCount: wireVerts.length / 8,
      particles: new Float32Array(partVerts),
      partCount: partVerts.length / 8,
      guide: packed.guide || [[], []]
    };
    return parsedCache;
  }

  var VS_SOURCE = [
    'precision highp float;',
    'attribute vec3 aPos;',
    'attribute vec3 aNormal;',
    'attribute float aPath;',
    'attribute float aSide;',
    'uniform float uAspect;',
    'uniform float uPitch;',
    'uniform float uYaw;',
    'uniform float uRoll;',
    'uniform float uGap;',
    'uniform float uScale;',
    'uniform float uMorph;',
    'uniform float uMorphMode;', // 0=A (filament), 1=B (kinetic particles), 2=C (hairline)
    'uniform float uTime;',
    'uniform float uPointSize;',
    'varying vec3 vNormal;',
    'varying float vPath;',
    'varying float vSide;',
    'varying float vDepth;',
    'varying float vMorph;',
    'vec3 rotXYZ(vec3 p, float rx, float ry, float rz) {',
    '  float cp = cos(rx), sp = sin(rx);',
    '  float cy = cos(ry), sy = sin(ry);',
    '  float cr = cos(rz), sr = sin(rz);',
    '  vec3 p1 = vec3(p.x, p.y * cp - p.z * sp, p.y * sp + p.z * cp);',
    '  vec3 p2 = vec3(p1.x * cy + p1.z * sy, p1.y, -p1.x * sy + p1.z * cy);',
    '  return vec3(p2.x * cr - p2.y * sr, p2.x * sr + p2.y * cr, p2.z);',
    '}',
    'void main() {',
    '  float dir = aSide < 0.5 ? -1.0 : 1.0;',
    '  vec3 p = aPos + vec3(dir * uGap, dir * uGap * 0.33, 0.0);',
    '  vec3 n = aNormal;',
    '  float m = clamp(uMorph, 0.0, 1.0);',
    '  if (m > 0.001) {',
    '    if (uMorphMode < 0.5) {',
    '      // Mode A: Sculptural twist & elongation into continuous chrome filament downward',
    '      float spin = m * 1.38;',
    '      p = rotXYZ(p, 0.0, spin * dir * 0.6, m * 0.92);',
    '      n = rotXYZ(n, 0.0, spin * dir * 0.6, m * 0.92);',
    '      float ribbonY = mix(p.y, -aPath * 2.4 - aSide * 0.9 + 0.55 - m * 1.4, m * 0.88);',
    '      float ribbonX = mix(p.x, sin(aPath * 5.2 + aSide * 3.14159) * 0.14 * (1.0 - m * 0.65), m * 0.92);',
    '      p = vec3(ribbonX, ribbonY, p.z * mix(1.0, 0.28, m));',
    '    } else if (uMorphMode < 1.5) {',
    '      // Mode B: Kinetic particle dispersion along generative vertical vector',
    '      float h = fract(sin(aPath * 91.7 + aPos.x * 13.3 + aPos.y * 7.1) * 43758.5);',
    '      float streamY = mix(p.y, -m * (1.8 + h * 1.9) + (0.5 - aPath) * 1.3, m);',
    '      float streamX = mix(p.x, (h - 0.5) * 0.42 * (1.0 - m * 0.5) + sin(uTime * 1.4 + aPath * 8.0) * 0.06 * m, m);',
    '      p = vec3(streamX, streamY, p.z * mix(1.0, 0.15, m));',
    '    } else {',
    '      // Mode C: Invisible Continuity — optical Z/width compression into surgical hairline',
    '      float pinch = mix(1.0, 0.035, smoothstep(0.0, 1.0, m));',
    '      p = vec3(p.x * pinch + dir * (1.0 - m) * uGap * 0.1, p.y * mix(1.0, 1.65, m) - m * 0.75, p.z * pinch);',
    '    }',
    '  }',
    '  vec3 wp = rotXYZ(p, uPitch, uYaw, uRoll);',
    '  vec3 wn = normalize(rotXYZ(n, uPitch, uYaw, uRoll));',
    '  float persp = 5.4 / (5.4 - wp.z);',
    '  vec2 fit = vec2(min(1.0, 1.0 / uAspect), min(1.0, uAspect));',
    '  vec2 ndc = wp.xy * fit * uScale * persp;',
    '  gl_Position = vec4(ndc, clamp(-wp.z * 0.22, -0.95, 0.95), 1.0);',
    '  gl_PointSize = uPointSize * persp * mix(1.0, 0.65, m);',
    '  vNormal = wn;',
    '  vPath = aPath;',
    '  vSide = aSide;',
    '  vDepth = wp.z;',
    '  vMorph = m;',
    '}'
  ].join('\n');

  var FS_CHROME = [
    'precision highp float;',
    'uniform float uDark;',
    'uniform float uPulse;', // -1 idle, 0..1 active wave
    'uniform float uPulseDir;', // 0=Mac->Android, 1=Android->Mac, 2=both
    'uniform float uAlpha;',
    'uniform float uWireMode;', // 0=chrome, 1=wireframe, 2=particles
    'varying vec3 vNormal;',
    'varying float vPath;',
    'varying float vSide;',
    'varying float vDepth;',
    'varying float vMorph;',
    'void main() {',
    '  if (uWireMode > 1.5) {',
    '    vec2 c = gl_PointCoord - 0.5;',
    '    float d = dot(c, c);',
    '    if (d > 0.25) discard;',
    '    float soft = 1.0 - smoothstep(0.06, 0.25, d);',
    '    vec3 pCol = uDark > 0.5 ? vec3(0.92, 0.94, 0.97) : vec3(0.09, 0.10, 0.12);',
    '    if (uPulse >= 0.0 && uPulse <= 1.0) {',
    '      float prog = vSide < 0.5 ? (1.0 - uPulse) : uPulse;',
    '      float wave = exp(-pow(vPath - prog, 2.0) / 0.018);',
    '      pCol = mix(pCol, vec3(0.23, 0.51, 0.96), wave * 0.85);',
    '    }',
    '    gl_FragColor = vec4(pCol, soft * uAlpha * (0.68 + 0.32 * (1.0 - vMorph * 0.35)));',
    '    return;',
    '  }',
    '  if (uWireMode > 0.5) {',
    '    vec3 wCol = uDark > 0.5 ? vec3(0.84, 0.86, 0.90) : vec3(0.11, 0.12, 0.14);',
    '    if (uPulse >= 0.0 && uPulse <= 1.0) {',
    '      float prog = vSide < 0.5 ? (1.0 - uPulse) : uPulse;',
    '      float wave = exp(-pow(vPath - prog, 2.0) / 0.015);',
    '      wCol = mix(wCol, vec3(0.23, 0.51, 0.96), wave);',
    '    }',
    '    gl_FragColor = vec4(wCol, uAlpha * 0.55);',
    '    return;',
    '  }',
    '  vec3 N = normalize(vNormal);',
    '  if (!gl_FrontFacing) N = -N;',
    '  vec3 V = vec3(0.0, 0.0, 1.0);',
    '  vec3 R = reflect(-V, N);',
    '  // Studio softbox reflection panels + horizon gradient + grazing Fresnel chrome',
    '  float broad = exp(-pow(R.y - 0.15 - R.x * 0.42, 2.0) / 0.052);',
    '  float strip = exp(-pow(R.y + 0.64 - R.x * 0.16, 2.0) / 0.014);',
    '  float horizon = smoothstep(-0.35, 0.45, R.y) * 0.32;',
    '  float crown = pow(max(0.0, dot(R, normalize(vec3(-0.48, 0.46, 0.73)))), 18.0);',
    '  float rim = pow(1.0 - max(0.0, dot(N, V)), 2.8);',
    '  float baseL = uDark > 0.5 ? 0.06 : 0.11;',
    '  float lum = baseL + 0.11 * max(0.0, N.y) + horizon + 0.54 * broad + 0.28 * strip + 0.42 * crown + 0.24 * rim;',
    '  lum = clamp(mix(lum, 0.82, vMorph * 0.32), 0.035, 0.985);',
    '  vec3 col = vec3(lum);',
    '  // Functional blue optical pulse during transfer demonstration',
    '  if (uPulse >= 0.0 && uPulse <= 1.0) {',
    '    float activeSide = (uPulseDir > 1.5) ? 1.0 : ((uPulseDir > 0.5 && vSide > 0.5) || (uPulseDir < 0.5 && vSide < 0.5) ? 1.0 : 0.45);',
    '    float targetT = vSide < 0.5 ? (1.0 - uPulse) : uPulse;',
    '    float wave = exp(-pow(vPath - targetT, 2.0) / 0.014) * activeSide;',
    '    vec3 blueSignal = uDark > 0.5 ? vec3(0.38, 0.65, 0.99) : vec3(0.15, 0.39, 0.92);',
    '    col = mix(col, blueSignal + vec3(0.22), wave * 0.78);',
    '  }',
    '  gl_FragColor = vec4(col, uAlpha);',
    '}'
  ].join('\n');

  function compileShader(gl, type, src) {
    var s = gl.createShader(type);
    gl.shaderSource(s, src);
    gl.compileShader(s);
    if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) {
      gl.deleteShader(s);
      return null;
    }
    return s;
  }

  function createProgram(gl, vsSrc, fsSrc) {
    var vs = compileShader(gl, gl.VERTEX_SHADER, vsSrc);
    var fs = compileShader(gl, gl.FRAGMENT_SHADER, fsSrc);
    if (!vs || !fs) return null;
    var prog = gl.createProgram();
    gl.attachShader(prog, vs);
    gl.attachShader(prog, fs);
    gl.linkProgram(prog);
    if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) return null;
    return prog;
  }

  // Fallback renderer (Canvas 2D software rasterizer) if WebGL is disabled/unavailable
  function createFallback2D(host, canvas, opts) {
    var ctx = canvas.getContext('2d', { alpha: true });
    var geom = getGeometryData();
    var state = {
      theme: opts.theme || 'dark',
      status: opts.status || 'connected',
      material: opts.material || 'chrome',
      morph: opts.morph || 0,
      morphStyle: opts.morphStyle || 'A',
      reduced: !!opts.reduced
    };
    function render2D() {
      if (!ctx || !geom) return;
      var rect = host.getBoundingClientRect();
      var dpr = Math.min(window.devicePixelRatio || 1, 1.5);
      var w = Math.max(1, Math.round(rect.width * dpr));
      var h = Math.max(1, Math.round(rect.height * dpr));
      if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; }
      ctx.clearRect(0, 0, w, h);
      var dark = state.theme === 'dark';
      var stroke = dark ? '#E5E7EB' : '#18181B';
      var scale = Math.min(w, h) * 0.25;
      var cx = w * 0.5, cy = h * 0.5;
      var gap = state.status === 'disconnected' ? 0.30 : 0.035;
      ctx.save();
      ctx.translate(cx, cy);
      ctx.lineWidth = Math.max(1.2, scale * 0.025);
      for (var s = 0; s < 2; s++) {
        var guide = geom.guide[s];
        if (!guide || !guide.length) continue;
        var dir = s === 0 ? -1 : 1;
        ctx.beginPath();
        for (var i = 0; i < guide.length; i++) {
          var gx = (guide[i][0] + dir * gap) * scale;
          var gy = -(guide[i][1] + dir * gap * 0.33) * scale;
          if (i === 0) ctx.moveTo(gx, gy); else ctx.lineTo(gx, gy);
        }
        ctx.strokeStyle = stroke;
        ctx.stroke();
      }
      ctx.restore();
    }
    var ro = new ResizeObserver(render2D);
    ro.observe(host);
    render2D();
    return {
      isWebGL: false,
      setTheme: function (t) { state.theme = t; render2D(); },
      setStatus: function (s) { state.status = s; render2D(); },
      setMaterial: function (m) { state.material = m; render2D(); },
      setMorph: function (v) { state.morph = v; render2D(); },
      setMorphStyle: function (m) { state.morphStyle = m; render2D(); },
      setReducedMotion: function (r) { state.reduced = r; render2D(); },
      pulse: function () {},
      exportPNG: function () { return canvas.toDataURL('image/png'); },
      destroy: function () { ro.disconnect(); }
    };
  }

  window.createMasterSyncFallbackSculpture = function (host, options) {
    options = options || {};
    var canvas = host.querySelector('canvas');
    if (!canvas) {
      canvas = document.createElement('canvas');
      host.appendChild(canvas);
    }
    var geom = getGeometryData();
    var gl = canvas.getContext('webgl', { alpha: true, antialias: true, preserveDrawingBuffer: !!options.preserveDrawingBuffer, powerPreference: 'high-performance' });
    if (!gl || !geom) {
      return createFallback2D(host, canvas, options);
    }

    var prog = createProgram(gl, VS_SOURCE, FS_CHROME);
    if (!prog) return createFallback2D(host, canvas, options);
    gl.useProgram(prog);

    function makeVBO(data) {
      var buf = gl.createBuffer();
      gl.bindBuffer(gl.ARRAY_BUFFER, buf);
      gl.bufferData(gl.ARRAY_BUFFER, data, gl.STATIC_DRAW);
      return buf;
    }

    var meshBuf = makeVBO(geom.verts);
    var wireBuf = makeVBO(geom.wire);
    var partBuf = makeVBO(geom.particles);

    var loc = {
      aPos: gl.getAttribLocation(prog, 'aPos'),
      aNormal: gl.getAttribLocation(prog, 'aNormal'),
      aPath: gl.getAttribLocation(prog, 'aPath'),
      aSide: gl.getAttribLocation(prog, 'aSide'),
      uAspect: gl.getUniformLocation(prog, 'uAspect'),
      uPitch: gl.getUniformLocation(prog, 'uPitch'),
      uYaw: gl.getUniformLocation(prog, 'uYaw'),
      uRoll: gl.getUniformLocation(prog, 'uRoll'),
      uGap: gl.getUniformLocation(prog, 'uGap'),
      uScale: gl.getUniformLocation(prog, 'uScale'),
      uMorph: gl.getUniformLocation(prog, 'uMorph'),
      uMorphMode: gl.getUniformLocation(prog, 'uMorphMode'),
      uTime: gl.getUniformLocation(prog, 'uTime'),
      uPointSize: gl.getUniformLocation(prog, 'uPointSize'),
      uDark: gl.getUniformLocation(prog, 'uDark'),
      uPulse: gl.getUniformLocation(prog, 'uPulse'),
      uPulseDir: gl.getUniformLocation(prog, 'uPulseDir'),
      uAlpha: gl.getUniformLocation(prog, 'uAlpha'),
      uWireMode: gl.getUniformLocation(prog, 'uWireMode')
    };

    function bindVBO(buf) {
      gl.bindBuffer(gl.ARRAY_BUFFER, buf);
      var stride = 8 * 4;
      gl.enableVertexAttribArray(loc.aPos);
      gl.vertexAttribPointer(loc.aPos, 3, gl.FLOAT, false, stride, 0);
      gl.enableVertexAttribArray(loc.aNormal);
      gl.vertexAttribPointer(loc.aNormal, 3, gl.FLOAT, false, stride, 12);
      gl.enableVertexAttribArray(loc.aPath);
      gl.vertexAttribPointer(loc.aPath, 1, gl.FLOAT, false, stride, 24);
      gl.enableVertexAttribArray(loc.aSide);
      gl.vertexAttribPointer(loc.aSide, 1, gl.FLOAT, false, stride, 28);
    }

    var state = {
      theme: options.theme || 'dark',
      status: options.status || 'connected', // disconnected | connecting | connected | transferring
      material: options.material || 'chrome', // chrome | wireframe | particles
      morph: clamp(options.morph || 0, 0, 1),
      morphStyle: options.morphStyle || 'A', // A | B | C
      reduced: !!options.reduced,
      orbit: !!options.orbit,
      baseScale: options.scale || 0.44
    };

    var hover = [0, 0];
    var tilt = [0, 0];
    var dragAngle = [0, 0];
    var dragging = false;
    var dragStart = [0, 0];
    var curGap = state.status === 'disconnected' ? 0.34 : 0.03;
    var pulseStart = -1;
    var pulseDir = 2;
    var pulseDuration = 950;
    var raf = 0;
    var lastNow = 0;
    var w = 1, h = 1;
    var visible = true;
    var suspended = document.hidden;

    function fit() {
      var rect = host.getBoundingClientRect();
      var dpr = Math.min(window.devicePixelRatio || 1, 2);
      w = Math.max(1, Math.round(rect.width * dpr));
      h = Math.max(1, Math.round(rect.height * dpr));
      if (canvas.width !== w || canvas.height !== h) {
        canvas.width = w;
        canvas.height = h;
      }
      gl.viewport(0, 0, w, h);
      schedule();
    }

    function targetGapForStatus(nowSec) {
      if (state.status === 'disconnected') return 0.34;
      if (state.status === 'connecting') return 0.13 + Math.sin(nowSec * 3.4) * 0.065;
      if (state.status === 'transferring') return 0.024;
      return 0.032;
    }

    function drawFrame(now) {
      raf = 0;
      if (!w || !h || suspended || !visible) return;
      var dt = Math.min(64, lastNow ? (now - lastNow) : 16);
      lastNow = now;
      var nowSec = now * 0.001;
      var smooth = state.reduced ? 1 : 1 - Math.exp(-dt / 120);

      var tg = targetGapForStatus(nowSec);
      curGap = mix(curGap, tg, smooth);
      tilt[0] = mix(tilt[0], hover[0], smooth);
      tilt[1] = mix(tilt[1], hover[1], smooth);

      var idlePitch = state.reduced ? 0 : Math.sin(nowSec * 0.75) * 0.035;
      var idleYaw = state.reduced ? 0 : Math.cos(nowSec * 0.55) * 0.045;
      var pitch = -0.22 + dragAngle[1] + (state.reduced ? 0 : tilt[1] * 0.24) + idlePitch;
      var yaw = -0.24 + dragAngle[0] + (state.reduced ? 0 : tilt[0] * 0.28) + idleYaw;
      var roll = state.status === 'transferring' && !state.reduced ? Math.sin(nowSec * 1.4) * 0.03 : 0.0;

      var pulseVal = -1.0;
      if (pulseStart >= 0 && !state.reduced) {
        var pt = (now - pulseStart) / pulseDuration;
        if (pt <= 1.0) pulseVal = pt;
        else pulseStart = -1;
      } else if (state.status === 'transferring' && !state.reduced) {
        pulseVal = (nowSec * 0.78) % 1.0;
      }

      gl.clearColor(0, 0, 0, 0);
      gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
      gl.enable(gl.DEPTH_TEST);
      gl.enable(gl.BLEND);
      gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);

      gl.uniform1f(loc.uAspect, w / h);
      gl.uniform1f(loc.uPitch, pitch);
      gl.uniform1f(loc.uYaw, yaw);
      gl.uniform1f(loc.uRoll, roll);
      gl.uniform1f(loc.uGap, curGap);
      gl.uniform1f(loc.uScale, state.baseScale);
      gl.uniform1f(loc.uMorph, state.morph);
      gl.uniform1f(loc.uMorphMode, state.morphStyle === 'B' ? 1.0 : state.morphStyle === 'C' ? 2.0 : 0.0);
      gl.uniform1f(loc.uTime, state.reduced ? 0.0 : nowSec);
      gl.uniform1f(loc.uPointSize, Math.max(2.0, Math.min(w, h) * 0.0068));
      gl.uniform1f(loc.uDark, state.theme === 'dark' ? 1.0 : 0.0);
      gl.uniform1f(loc.uPulse, pulseVal);
      gl.uniform1f(loc.uPulseDir, pulseDir);

      // Blend material smoothly during morph if Mode B (solid -> wireframe + particles)
      var solidAlpha = state.material === 'chrome' ? 1.0 : 0.0;
      if (state.morphStyle === 'B' && state.morph > 0.05 && state.material === 'chrome') {
        solidAlpha = clamp(1.0 - smoothstep(0.08, 0.52, state.morph), 0, 1);
      }

      if (solidAlpha > 0.01) {
        bindVBO(meshBuf);
        gl.uniform1f(loc.uWireMode, 0.0);
        gl.uniform1f(loc.uAlpha, solidAlpha * (state.morphStyle === 'C' ? clamp(1.0 - state.morph * 0.35, 0.55, 1.0) : 1.0));
        gl.drawArrays(gl.TRIANGLES, 0, geom.vCount);
      }

      var wireAlpha = state.material === 'wireframe' ? 1.0 : (state.morphStyle === 'B' ? smoothstep(0.05, 0.45, state.morph) * (1.0 - smoothstep(0.65, 1.0, state.morph)) : 0.0);
      if (wireAlpha > 0.01) {
        bindVBO(wireBuf);
        gl.uniform1f(loc.uWireMode, 1.0);
        gl.uniform1f(loc.uAlpha, wireAlpha);
        gl.drawArrays(gl.LINES, 0, geom.wireCount);
      }

      var partAlpha = state.material === 'particles' ? 1.0 : (state.morphStyle === 'B' ? smoothstep(0.18, 0.6, state.morph) : (state.status === 'transferring' ? 0.38 : 0.0));
      if (partAlpha > 0.01) {
        bindVBO(partBuf);
        gl.uniform1f(loc.uWireMode, 2.0);
        gl.uniform1f(loc.uAlpha, partAlpha);
        gl.drawArrays(gl.POINTS, 0, geom.partCount);
      }

      var needsAnim = !state.reduced && (
        state.status === 'connecting' ||
        state.status === 'transferring' ||
        pulseStart >= 0 ||
        dragging ||
        Math.abs(curGap - tg) > 0.002 ||
        Math.abs(tilt[0] - hover[0]) > 0.002 ||
        Math.abs(tilt[1] - hover[1]) > 0.002 ||
        state.morph < 0.99
      );
      if (needsAnim) schedule();
      else lastNow = 0;
    }

    function schedule() {
      if (raf || suspended || !visible) return;
      raf = requestAnimationFrame(drawFrame);
    }

    function onPointerMove(e) {
      var rect = host.getBoundingClientRect();
      if (dragging && state.orbit) {
        var dx = (e.clientX - dragStart[0]) / Math.max(120, rect.width);
        var dy = (e.clientY - dragStart[1]) / Math.max(120, rect.height);
        dragStart = [e.clientX, e.clientY];
        dragAngle[0] += dx * 3.2;
        dragAngle[1] = clamp(dragAngle[1] + dy * 2.4, -1.2, 1.2);
        schedule();
        return;
      }
      if (state.reduced || e.pointerType === 'touch') return;
      hover = [
        clamp(((e.clientX - rect.left) / rect.width) * 2 - 1, -1, 1),
        clamp(((e.clientY - rect.top) / rect.height) * 2 - 1, -1, 1)
      ];
      schedule();
    }
    function onPointerDown(e) {
      if (!state.orbit) return;
      dragging = true;
      dragStart = [e.clientX, e.clientY];
      host.setPointerCapture && host.setPointerCapture(e.pointerId);
    }
    function onPointerUp() { dragging = false; }
    function onPointerLeave() { dragging = false; hover = [0, 0]; schedule(); }
    function onVisChange() {
      suspended = document.hidden;
      if (suspended && raf) { cancelAnimationFrame(raf); raf = 0; lastNow = 0; }
      else if (!suspended) schedule();
    }

    var ro = new ResizeObserver(fit);
    ro.observe(host);
    var io = 'IntersectionObserver' in window ? new IntersectionObserver(function (entries) {
      visible = entries[0].isIntersecting;
      if (visible) schedule();
    }, { rootMargin: '120px 0px' }) : null;
    if (io) io.observe(host);

    host.addEventListener('pointermove', onPointerMove);
    host.addEventListener('pointerdown', onPointerDown);
    window.addEventListener('pointerup', onPointerUp);
    host.addEventListener('pointerleave', onPointerLeave);
    document.addEventListener('visibilitychange', onVisChange);
    fit();

    return {
      isWebGL: true,
      setTheme: function (t) { state.theme = t; schedule(); },
      setStatus: function (s) { state.status = s; schedule(); },
      setMaterial: function (m) { state.material = m; schedule(); },
      setMorph: function (v) { state.morph = clamp(v, 0, 1); schedule(); },
      setLoomProgress: function () {},
      setMorphStyle: function (m) { state.morphStyle = m; schedule(); },
      setReducedMotion: function (r) { state.reduced = !!r; schedule(); },
      resetOrbit: function () { dragAngle = [0, 0]; hover = [0, 0]; schedule(); },
      pulse: function (dir) {
        if (state.reduced) return;
        pulseStart = performance.now();
        pulseDir = dir === 'mac' ? 0 : dir === 'android' ? 1 : 2;
        schedule();
      },
      exportPNG: function () {
        drawFrame(performance.now());
        return canvas.toDataURL('image/png');
      },
      destroy: function () {
        if (raf) cancelAnimationFrame(raf);
        ro.disconnect();
        if (io) io.disconnect();
        host.removeEventListener('pointermove', onPointerMove);
        host.removeEventListener('pointerdown', onPointerDown);
        window.removeEventListener('pointerup', onPointerUp);
        host.removeEventListener('pointerleave', onPointerLeave);
        document.removeEventListener('visibilitychange', onVisChange);
      }
    };
  };
  if (!window.createMasterSyncSculpture) {
    window.createMasterSyncSculpture = window.createMasterSyncFallbackSculpture;
  }
})();
