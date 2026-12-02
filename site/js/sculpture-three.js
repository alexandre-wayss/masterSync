/* masterSync — Real-time Three.js PBR Studio Chrome 3D Sculpture Engine
   Decodes canonical geometry from window.masterSyncMesh (assets/brand/escultura-data.js)
   into two independent Three.js Mesh objects (Mac & Android arcs) with procedural PMREM studio softbox lighting,
   optional continuous self-axis spin + automated connection animation cycle (autoCycle). */
import * as THREE from '../assets/vendor/three.module.min.js';

const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
const mix = (a, b, t) => a + (b - a) * t;
const smoothstep = (a, b, x) => {
  const t = clamp((x - a) / ((b - a) || 1), 0, 1);
  return t * t * (3 - 2 * t);
};

let parsedMesh = null;
function decodeCanonicalMesh() {
  if (parsedMesh) return parsedMesh;
  const packed = window.masterSyncMesh;
  if (!packed || !packed.floats) return null;

  const bin = atob(packed.floats);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  const floats = new Float32Array(bytes.buffer);
  const splitV = packed.lengths[0];
  const totalV = floats.length / 7;

  const buildPiece = (startV, countV) => {
    const pos = new Float32Array(countV * 3);
    const norm = new Float32Array(countV * 3);
    const ptList = [];
    for (let i = 0; i < countV; i++) {
      const s = (startV + i) * 7;
      const d = i * 3;
      pos[d] = floats[s];
      pos[d + 1] = floats[s + 1];
      pos[d + 2] = floats[s + 2];
      norm[d] = floats[s + 3];
      norm[d + 1] = floats[s + 4];
      norm[d + 2] = floats[s + 5];
      if (i % 6 === 0) {
        ptList.push(floats[s], floats[s + 1], floats[s + 2]);
      }
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    geo.setAttribute('normal', new THREE.BufferAttribute(norm, 3));
    geo.computeBoundingSphere();

    const pGeo = new THREE.BufferGeometry();
    pGeo.setAttribute('position', new THREE.Float32BufferAttribute(ptList, 3));

    const wGeo = new THREE.WireframeGeometry(geo);
    return { geo, pGeo, wGeo };
  };

  parsedMesh = {
    mac: buildPiece(0, splitV),
    android: buildPiece(splitV, totalV - splitV)
  };
  return parsedMesh;
}

function buildStudioEnvironment(renderer, dark) {
  const pmrem = new THREE.PMREMGenerator(renderer);
  pmrem.compileEquirectangularShader();

  const envScene = new THREE.Scene();
  envScene.background = new THREE.Color(dark ? 0x6b6d74 : 0x9ca0a8);

  const addPanel = (color, w, h, pos, lookAt) => {
    const mat = new THREE.MeshBasicMaterial({ color, side: THREE.DoubleSide });
    const mesh = new THREE.Mesh(new THREE.PlaneGeometry(w, h), mat);
    mesh.position.set(pos[0], pos[1], pos[2]);
    mesh.lookAt(lookAt[0], lookAt[1], lookAt[2]);
    envScene.add(mesh);
  };

  addPanel(0xffffff, 24, 14, [-9, 11, 11], [0, 0, 0]);
  addPanel(0xffffff, 26, 8, [4, 13, 8], [0, 0, 0]);
  addPanel(0xf4f4f5, 10, 22, [14, 2, 9], [0, 0, 0]);
  addPanel(0xe4e4e7, 18, 14, [0, -12, 9], [0, 0, 0]);
  addPanel(0x18181b, 14, 5, [-4, -2, 13], [0, 0, 0]);
  addPanel(0x27272a, 18, 6, [8, -6, -10], [0, 0, 0]);
  addPanel(0xffffff, 16, 16, [-13, 3, -8], [0, 0, 0]);

  const rt = pmrem.fromScene(envScene, 0.04);
  pmrem.dispose();
  return rt;
}

const sharedRendererCheck = () => {
  try {
    const c = document.createElement('canvas');
    return !!(window.WebGLRenderingContext && (c.getContext('webgl2') || c.getContext('webgl')));
  } catch (e) {
    return false;
  }
};

function createThreeSculpture(host, options = {}) {
  const meshData = decodeCanonicalMesh();
  if (!meshData || !sharedRendererCheck()) {
    if (window.createMasterSyncFallbackSculpture) {
      return window.createMasterSyncFallbackSculpture(host, options);
    }
    return {
      isThree: false, isWebGL: false,
      setTheme() {}, setStatus() {}, setMaterial() {}, setMorph() {}, setMorphStyle() {},
      setAutoCycle() {}, setReducedMotion() {}, resetOrbit() {}, pulse() {}, triggerSend() {}, exportPNG() { return ''; }, destroy() {}
    };
  }

  let canvas = host.querySelector('canvas');
  if (!canvas) {
    canvas = document.createElement('canvas');
    host.appendChild(canvas);
  }

  const renderer = new THREE.WebGLRenderer({
    canvas,
    alpha: true,
    antialias: true,
    preserveDrawingBuffer: !!options.preserveDrawingBuffer,
    powerPreference: 'high-performance'
  });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = options.theme === 'light' ? 1.18 : 1.12;
  renderer.outputColorSpace = THREE.SRGBColorSpace;

  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(32, 1, 0.1, 40);
  camera.position.set(0, 0, options.cameraZ || 5.2);

  const keyLight = new THREE.DirectionalLight(0xffffff, 1.35);
  keyLight.position.set(-4, 6, 5);
  scene.add(keyLight);

  const rimLight = new THREE.DirectionalLight(0xe4e4e7, 0.95);
  rimLight.position.set(5, -3, 4);
  scene.add(rimLight);

  const state = {
    theme: options.theme || 'dark',
    status: options.status || 'connected', // disconnected | connecting | connected | transferring
    material: options.material || 'chrome', // chrome | wireframe | particles
    morph: clamp(options.morph || 0, 0, 1),
    morphStyle: options.morphStyle || 'A',
    reduced: !!options.reduced,
    orbit: !!options.orbit,
    autoCycle: !!options.autoCycle
  };

  let envRT = buildStudioEnvironment(renderer, state.theme === 'dark');
  scene.environment = envRT.texture;

  const matChromeMac = new THREE.MeshPhysicalMaterial({
    color: state.theme === 'dark' ? 0xf4f4f5 : 0xe4e4e7,
    metalness: 0.96,
    roughness: 0.16,
    clearcoat: 0.55,
    clearcoatRoughness: 0.10,
    envMapIntensity: 1.45,
    transparent: true,
    opacity: 1
  });
  const matChromeAnd = matChromeMac.clone();

  const wireMat = new THREE.LineBasicMaterial({
    color: state.theme === 'dark' ? 0xe5e7eb : 0x18181b,
    transparent: true,
    opacity: 0
  });
  const partMat = new THREE.PointsMaterial({
    color: state.theme === 'dark' ? 0xf4f4f5 : 0x18181b,
    size: 0.032,
    transparent: true,
    opacity: 0,
    sizeAttenuation: true
  });

  const rootGroup = new THREE.Group();
  const macGroup = new THREE.Group();
  const andGroup = new THREE.Group();

  const meshMac = new THREE.Mesh(meshData.mac.geo, matChromeMac);
  const meshAnd = new THREE.Mesh(meshData.android.geo, matChromeAnd);
  const wireMac = new THREE.LineSegments(meshData.mac.wGeo, wireMat);
  const wireAnd = new THREE.LineSegments(meshData.android.wGeo, wireMat);
  const ptsMac = new THREE.Points(meshData.mac.pGeo, partMat);
  const ptsAnd = new THREE.Points(meshData.android.pGeo, partMat);

  macGroup.add(meshMac, wireMac, ptsMac);
  andGroup.add(meshAnd, wireAnd, ptsAnd);
  rootGroup.add(macGroup, andGroup);

  // Subtle orbital data ring shown during 'transferring' phase
  const ringGeo = new THREE.TorusGeometry(1.42, 0.009, 12, 110);
  const ringMat = new THREE.MeshBasicMaterial({
    color: state.theme === 'dark' ? 0x60a5fa : 0x2563eb,
    transparent: true,
    opacity: 0
  });
  const ringMesh = new THREE.Mesh(ringGeo, ringMat);
  ringMesh.rotation.set(Math.PI * 0.42, 0.25, 0);
  ringMesh.visible = false;
  rootGroup.add(ringMesh);

  scene.add(rootGroup);

  const baseScale = options.scale ? options.scale * 1.48 : 0.88;
  rootGroup.scale.setScalar(baseScale);

  let hover = [0, 0];
  let tilt = [0, 0];
  let dragAngle = [0, 0];
  let dragging = false;
  let dragStart = [0, 0];
  let curGap = state.status === 'disconnected' ? 0.30 : 0.028;
  let curTwist = 0;
  let spinY = 0;
  let cycleTime = 0;
  let lastPublishedPhase = '';
  let ringAlpha = 0;
  let pulseStart = -1;
  const pulseDuration = 950;
  let sendStart = -1;
  let sendKind = 'notice';
  const sendDuration = 1150;
  let raf = 0;
  let lastNow = 0;
  let visible = true;
  let suspended = document.hidden;

  function fit() {
    const rect = host.getBoundingClientRect();
    const w = Math.max(1, Math.round(host.clientWidth || rect.width));
    const h = Math.max(1, Math.round(host.clientHeight || rect.height));
    renderer.setSize(w, h, false);
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
    renderFrame(performance.now());
    schedule();
  }

  function evaluateSend(kind, t) {
    const blueHex = state.theme === 'dark' ? 0x3b82f6 : 0x2563eb;
    const greenHex = 0x22c55e;
    const flashHex = 0xf8fafc;
    const out = { gap: 0, twist: 0, ry: 0, rx: 0, rz: 0, ring: 0, pulse: 0, emissiveHex: blueHex, scaleMul: 1 };

    if (kind === 'sms') {
      out.twist = Math.sin(t * Math.PI * 3) * 0.24 * (1 - t * 0.4);
      out.gap = Math.abs(Math.sin(t * Math.PI * 2)) * 0.11 * (1 - smoothstep(0.82, 1.0, t));
      out.ry = Math.PI * 2 * smoothstep(0.06, 0.90, t);
      out.ring = 0.78 * Math.sin(smoothstep(0.12, 0.88, t) * Math.PI);
      out.emissiveHex = t >= 0.78 ? greenHex : blueHex;
      out.pulse = t >= 0.78 ? (1 - smoothstep(0.78, 1.0, t)) * 0.95 : Math.abs(Math.sin(t * Math.PI * 3)) * 0.65;
      return out;
    }

    if (kind === 'photo') {
      const ap = Math.sin(clamp(t / 0.42, 0, 1) * Math.PI);
      const inFlash = t >= 0.36 && t <= 0.52;
      out.gap = 0.22 * ap;
      out.scaleMul = 1 + 0.10 * ap;
      out.rx = -0.14 * ap;
      out.ry = Math.PI * 2 * smoothstep(0.18, 0.86, t);
      out.ring = 0.76 * Math.sin(smoothstep(0.35, 0.88, t) * Math.PI);
      out.emissiveHex = inFlash ? flashHex : (t >= 0.78 ? greenHex : blueHex);
      out.pulse = inFlash
        ? Math.sin(((t - 0.36) / 0.16) * Math.PI) * 1.05
        : (t >= 0.78 ? (1 - smoothstep(0.78, 1.0, t)) * 0.95 : 0.45 * Math.sin(smoothstep(0.45, 0.80, t) * Math.PI));
      return out;
    }

    if (kind === 'file') {
      const u = clamp((t - 0.10) / 0.72, 0, 1);
      const blk = u > 0 && u < 1 ? Math.pow(Math.abs(Math.sin(u * Math.PI * 5)), 2) : 0;
      const settle = 1 - smoothstep(0.80, 0.96, t);
      out.ry = Math.PI * 2 * smoothstep(0.08, 0.90, t) + blk * 0.14;
      out.gap = (0.04 + blk * 0.085) * settle;
      out.ring = 0.90 * Math.sin(smoothstep(0.10, 0.86, t) * Math.PI);
      out.emissiveHex = t >= 0.80 ? greenHex : blueHex;
      out.pulse = t >= 0.80 ? (1 - smoothstep(0.80, 1.0, t)) * 0.98 : (0.22 + blk * 0.72) * settle;
      return out;
    }

    // Default: notice
    out.rz = Math.sin(t * Math.PI * 4) * 0.16 * (1 - t);
    out.gap = t < 0.28 ? Math.sin((t / 0.28) * Math.PI) * 0.10 : 0;
    out.ry = Math.PI * 2 * smoothstep(0.08, 0.88, t);
    out.ring = 0.84 * Math.sin(smoothstep(0.10, 0.86, t) * Math.PI);
    out.emissiveHex = t >= 0.78 ? greenHex : blueHex;
    out.pulse = t >= 0.78
      ? (1 - smoothstep(0.78, 1.0, t)) * 0.95
      : smoothstep(0.10, 0.45, t) * (1 - smoothstep(0.55, 0.80, t)) * 0.80;
    return out;
  }

  function evaluateAutoCycle(tSec) {
    // 10.5s continuous connection choreography cycle
    const c = tSec % 10.5;
    if (c < 1.8) {
      return { phase: 'disconnected', gap: 0.30, twist: 0.14, ring: 0, pulse: 0 };
    }
    if (c < 3.8) {
      const k = smoothstep(1.8, 3.8, c);
      return { phase: 'connecting', gap: mix(0.30, 0.025, k), twist: mix(0.14, 0.0, k), ring: 0, pulse: 0.12 * Math.sin(k * Math.PI) };
    }
    if (c < 6.4) {
      return { phase: 'connected', gap: 0.025, twist: 0, ring: 0, pulse: 0 };
    }
    if (c < 9.2) {
      const k = smoothstep(6.4, 7.0, c) * (1 - smoothstep(8.6, 9.2, c));
      const wave = 0.5 + 0.5 * Math.sin((c - 6.4) * 4.2);
      return { phase: 'transferring', gap: 0.022, twist: 0, ring: k * 0.72, pulse: k * (0.28 + 0.35 * wave) };
    }
    return { phase: 'connected', gap: 0.025, twist: 0, ring: 0, pulse: 0 };
  }

  function targetGapForStatus(nowSec) {
    if (state.status === 'disconnected') return 0.32;
    if (state.status === 'connecting') return 0.14 + Math.sin(nowSec * 3.2) * 0.065;
    if (state.status === 'transferring') return 0.022;
    return 0.028;
  }

  function renderFrame(now) {
    raf = 0;
    if (suspended || !visible) return;
    const dt = Math.min(64, lastNow ? (now - lastNow) : 16);
    lastNow = now;
    const dtSec = dt * 0.001;
    const nowSec = now * 0.001;
    const smooth = state.reduced ? 1 : 1 - Math.exp(-dt / 120);

    let tg = targetGapForStatus(nowSec);
    let targetTwist = 0;
    let targetRing = state.status === 'transferring' ? 0.55 : 0;
    let cyclePulse = 0;

    let send = null;
    if (sendStart >= 0 && !state.reduced) {
      const st = (now - sendStart) / sendDuration;
      if (st < 1) {
        send = evaluateSend(sendKind, clamp(st, 0, 1));
        targetRing = Math.max(targetRing, send.ring);
      } else {
        sendStart = -1;
      }
    }

    if (state.autoCycle && !state.reduced && !dragging) {
      spinY = (spinY + dtSec * 0.42) % (Math.PI * 2);
      cycleTime += dtSec;
      const cy = evaluateAutoCycle(cycleTime);
      tg = cy.gap;
      targetTwist = cy.twist;
      targetRing = Math.max(targetRing, cy.ring);
      cyclePulse = cy.pulse;
      if (cy.phase !== lastPublishedPhase) {
        lastPublishedPhase = cy.phase;
        if (typeof options.onPhaseChange === 'function') options.onPhaseChange(cy.phase);
      }
    } else if (state.reduced && state.autoCycle && lastPublishedPhase !== 'connected') {
      lastPublishedPhase = 'connected';
      if (typeof options.onPhaseChange === 'function') options.onPhaseChange('connected');
    }

    curGap = mix(curGap, tg, smooth);
    curTwist = mix(curTwist, targetTwist, smooth);
    ringAlpha = mix(ringAlpha, targetRing, smooth);
    tilt[0] = mix(tilt[0], hover[0], smooth);
    tilt[1] = mix(tilt[1], hover[1], smooth);

    const idleRx = state.reduced ? 0 : Math.sin(nowSec * 0.7) * 0.045;
    const idleRy = state.reduced ? 0 : (state.autoCycle ? 0 : Math.cos(nowSec * 0.55) * 0.055);
    const m = state.morph;
    const scaleMul = send ? send.scaleMul : 1;

    let rx = -0.22 + dragAngle[1] + (state.reduced ? 0 : tilt[1] * 0.25) + idleRx + (send ? send.rx : 0);
    let ry = -0.24 + spinY + dragAngle[0] + (state.reduced ? 0 : tilt[0] * 0.30) + idleRy + (send ? send.ry : 0);
    let rz = ((state.status === 'transferring' || targetRing > 0.1) && !state.reduced ? Math.sin(nowSec * 1.4) * 0.035 : 0) + (send ? send.rz : 0);

    if (m > 0.001) {
      if (state.morphStyle === 'A') {
        ry += m * 0.85;
        rz += m * 0.42;
        rootGroup.scale.set(baseScale * scaleMul * mix(1, 0.72, m), baseScale * scaleMul * mix(1, 1.18, m), baseScale * scaleMul * mix(1, 0.55, m));
      } else if (state.morphStyle === 'B') {
        ry += m * 0.6;
        rootGroup.scale.setScalar(baseScale * scaleMul * mix(1, 0.88, m));
      } else {
        rootGroup.scale.set(baseScale * scaleMul * mix(1, 0.45, m), baseScale * scaleMul * mix(1, 1.12, m), baseScale * scaleMul * mix(1, 0.2, m));
      }
    } else {
      rootGroup.scale.setScalar(baseScale * scaleMul);
    }

    rootGroup.rotation.set(rx, ry, rz);
    const sep = curGap + (send ? send.gap : 0) + (m > 0 && state.morphStyle === 'B' ? m * 0.22 : 0);
    const totalTwist = curTwist + (send ? send.twist : 0);
    macGroup.position.set(-sep, -sep * 0.33, 0);
    andGroup.position.set(sep, sep * 0.33, 0);
    macGroup.rotation.z = -totalTwist;
    andGroup.rotation.z = totalTwist;

    ringMesh.visible = ringAlpha > 0.01 && !state.reduced;
    if (ringMesh.visible) {
      ringMat.opacity = ringAlpha;
      ringMesh.rotation.z = nowSec * 1.6;
      ringMesh.rotation.x = Math.PI * 0.42 + Math.sin(nowSec * 0.8) * 0.14;
    }

    let solidOp = state.material === 'chrome' ? 1 : 0;
    let wireOp = state.material === 'wireframe' ? 0.82 : 0;
    let partOp = state.material === 'particles' ? 0.9 : 0;

    if (state.morphStyle === 'B' && m > 0.04 && state.material === 'chrome') {
      solidOp = clamp(1 - smoothstep(0.08, 0.62, m), 0, 1);
      wireOp = smoothstep(0.05, 0.45, m) * (1 - smoothstep(0.7, 1, m)) * 0.75;
      partOp = smoothstep(0.18, 0.65, m) * 0.92;
    }

    matChromeMac.opacity = solidOp;
    matChromeAnd.opacity = solidOp;
    meshMac.visible = solidOp > 0.01;
    meshAnd.visible = solidOp > 0.01;
    wireMat.opacity = wireOp;
    wireMac.visible = wireOp > 0.01;
    wireAnd.visible = wireOp > 0.01;
    partMat.opacity = partOp;
    ptsMac.visible = partOp > 0.01;
    ptsAnd.visible = partOp > 0.01;

    let pulseIntensity = cyclePulse;
    if (pulseStart >= 0 && !state.reduced) {
      const pt = (now - pulseStart) / pulseDuration;
      if (pt <= 1) pulseIntensity = Math.max(pulseIntensity, Math.sin(pt * Math.PI));
      else pulseStart = -1;
    } else if (state.status === 'transferring' && !state.reduced && !state.autoCycle) {
      pulseIntensity = 0.28 + 0.22 * Math.sin(nowSec * 3.5);
    }
    const defaultEmissiveHex = state.theme === 'dark' ? 0x1d4ed8 : 0x2563eb;
    const emissiveHex = send && send.pulse > 0.001 ? send.emissiveHex : defaultEmissiveHex;
    const emissiveIntensity = send ? Math.max(pulseIntensity * 0.45, send.pulse * 0.62) : pulseIntensity * 0.45;
    matChromeMac.emissive.setHex(emissiveHex);
    matChromeAnd.emissive.setHex(emissiveHex);
    matChromeMac.emissiveIntensity = emissiveIntensity;
    matChromeAnd.emissiveIntensity = emissiveIntensity;

    renderer.render(scene, camera);

    const needsNext = !state.reduced && (
      state.autoCycle ||
      state.status === 'connecting' ||
      state.status === 'transferring' ||
      pulseStart >= 0 ||
      sendStart >= 0 ||
      dragging ||
      Math.abs(curGap - tg) > 0.002 ||
      Math.abs(tilt[0] - hover[0]) > 0.002 ||
      Math.abs(tilt[1] - hover[1]) > 0.002 ||
      options.ambientMotion !== false
    );
    if (needsNext) schedule();
    else lastNow = 0;
  }

  function schedule() {
    if (raf || suspended || !visible) return;
    raf = requestAnimationFrame(renderFrame);
  }

  function onPointerMove(e) {
    const rect = host.getBoundingClientRect();
    if (dragging && state.orbit) {
      const dx = (e.clientX - dragStart[0]) / Math.max(120, rect.width);
      const dy = (e.clientY - dragStart[1]) / Math.max(120, rect.height);
      dragStart = [e.clientX, e.clientY];
      dragAngle[0] += dx * 3.2;
      dragAngle[1] = clamp(dragAngle[1] + dy * 2.4, -1.2, 1.2);
      schedule();
      return;
    }
    if (state.reduced || e.pointerType === 'touch') return;
    hover = [
      clamp(((e.clientX - rect.left) / (rect.width || 1)) * 2 - 1, -1, 1),
      clamp(((e.clientY - rect.top) / (rect.height || 1)) * 2 - 1, -1, 1)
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

  const ro = new ResizeObserver(fit);
  ro.observe(host);
  const io = 'IntersectionObserver' in window ? new IntersectionObserver((entries) => {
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
    isThree: true,
    isWebGL: true,
    setTheme(t) {
      if (state.theme === t) return;
      state.theme = t;
      const dark = t === 'dark';
      const oldRT = envRT;
      envRT = buildStudioEnvironment(renderer, dark);
      scene.environment = envRT.texture;
      if (oldRT) oldRT.dispose();
      renderer.toneMappingExposure = dark ? 1.12 : 1.18;
      matChromeMac.color.setHex(dark ? 0xf4f4f5 : 0xe4e4e7);
      matChromeAnd.color.setHex(dark ? 0xf4f4f5 : 0xe4e4e7);
      wireMat.color.setHex(dark ? 0xe5e7eb : 0x18181b);
      partMat.color.setHex(dark ? 0xf4f4f5 : 0x18181b);
      ringMat.color.setHex(dark ? 0x60a5fa : 0x2563eb);
      schedule();
    },
    setStatus(s) { state.status = s; schedule(); },
    setMaterial(m) { state.material = m; schedule(); },
    setMorph(v) { state.morph = clamp(v, 0, 1); schedule(); },
    setMorphStyle(m) { state.morphStyle = m; schedule(); },
    setAutoCycle(v) { state.autoCycle = !!v; if (!v) ringAlpha = 0; schedule(); },
    setReducedMotion(r) { state.reduced = !!r; schedule(); },
    resetOrbit() { dragAngle = [0, 0]; hover = [0, 0]; spinY = 0; cycleTime = 0; schedule(); },
    pulse() {
      if (state.reduced) return;
      pulseStart = performance.now();
      schedule();
    },
    triggerSend(kind) {
      if (state.reduced) return;
      sendKind = kind || 'notice';
      sendStart = performance.now();
      pulseStart = -1;
      schedule();
    },
    exportPNG() {
      renderFrame(performance.now());
      return canvas.toDataURL('image/png');
    },
    destroy() {
      if (raf) cancelAnimationFrame(raf);
      ro.disconnect();
      if (io) io.disconnect();
      host.removeEventListener('pointermove', onPointerMove);
      host.removeEventListener('pointerdown', onPointerDown);
      window.removeEventListener('pointerup', onPointerUp);
      host.removeEventListener('pointerleave', onPointerLeave);
      document.removeEventListener('visibilitychange', onVisChange);
      if (envRT) envRT.dispose();
      ringGeo.dispose();
      ringMat.dispose();
      renderer.dispose();
    }
  };
}

window.createMasterSyncSculpture = createThreeSculpture;
window.dispatchEvent(new CustomEvent('mastersync:sculpture-ready'));
