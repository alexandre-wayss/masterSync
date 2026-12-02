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
const hashNum = (n) => {
  const s = Math.sin(n * 127.1 + 311.7) * 43758.5453123;
  return s - Math.floor(s);
};

function buildLoomGeometry(srcGeo, pieceSign) {
  const geo = srcGeo.clone();
  const posAttr = geo.getAttribute('position');
  const count = posAttr.count;
  const centers = new Float32Array(count * 3);
  const meta = new Float32Array(count * 4);

  for (let i = 0; i + 2 < count; i += 3) {
    const i0 = i * 3, i1 = (i + 1) * 3, i2 = (i + 2) * 3;
    const cx = (posAttr.array[i0] + posAttr.array[i1] + posAttr.array[i2]) / 3;
    const cy = (posAttr.array[i0 + 1] + posAttr.array[i1 + 1] + posAttr.array[i2 + 1]) / 3;
    const cz = (posAttr.array[i0 + 2] + posAttr.array[i1 + 2] + posAttr.array[i2 + 2]) / 3;

    const phi = Math.atan2(cy, cx);
    const arcOrder = clamp((phi / (Math.PI * 2) + 0.5), 0, 1);
    const seed = hashNum(i * 0.37 + (pieceSign > 0 ? 19.1 : 3.7));
    const strandIdx = Math.min(8, Math.floor((arcOrder * 0.72 + seed * 0.28) * 9));
    const strandNorm = strandIdx / 8;

    for (let v = 0; v < 3; v++) {
      const idx = i + v;
      const cOff = idx * 3;
      centers[cOff] = cx;
      centers[cOff + 1] = cy;
      centers[cOff + 2] = cz;

      const mOff = idx * 4;
      meta[mOff] = strandNorm;
      meta[mOff + 1] = arcOrder;
      meta[mOff + 2] = pieceSign;
      meta[mOff + 3] = seed;
    }
  }

  geo.setAttribute('aTriCenter', new THREE.BufferAttribute(centers, 3));
  geo.setAttribute('aLoomMeta', new THREE.BufferAttribute(meta, 4));
  return geo;
}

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
      setTheme() {}, setStatus() {}, setMaterial() {}, setMorph() {}, setLoomProgress() {}, setMorphStyle() {},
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

  const sweepLight = new THREE.DirectionalLight(0xffffff, 0);
  sweepLight.position.set(-6, 4, 5);
  scene.add(sweepLight);

  const state = {
    theme: options.theme || 'dark',
    status: options.status || 'connected', // disconnected | connecting | connected | transferring
    material: options.material || 'chrome', // chrome | wireframe | particles
    morph: clamp(options.morph || 0, 0, 1),
    morphStyle: options.morphStyle || 'A',
    reduced: !!options.reduced,
    orbit: !!options.orbit,
    autoCycle: !!options.autoCycle,
    loomMode: !!options.loomMode,
    loomProgress: clamp(options.loomProgress !== undefined ? options.loomProgress : 1, 0, 1)
  };

  let envRT = buildStudioEnvironment(renderer, state.theme === 'dark');
  scene.environment = envRT.texture;

  const loomUniforms = {
    uAssemble: { value: state.loomMode ? (state.reduced ? 1 : state.loomProgress) : 1 },
    uTime: { value: 0 },
    uFlightTint: { value: new THREE.Color(state.theme === 'dark' ? 0xd4d4d8 : 0x3f3f46) },
    uPixelRatio: { value: Math.min(window.devicePixelRatio || 1, 2) }
  };

  const LOOM_EVAL_GLSL = `
uniform float uAssemble;
uniform float uTime;
attribute vec3 aTriCenter;
attribute vec4 aLoomMeta;
varying float vLoomFlight;
void evalLoom(in vec3 pos, in vec3 tc, in vec4 meta, out vec3 outPos, out float flight) {
  float strand = meta.x;
  float arcOrd = meta.y;
  float pSign = meta.z;
  float seed = meta.w;
  float lag = strand * 0.22 + (1.0 - arcOrd) * 0.14 + seed * 0.08;
  float localP = clamp((uAssemble - lag) / (1.0 - 0.44), 0.0, 1.0);
  float easeP = localP * localP * (3.0 - 2.0 * localP);
  float k = 1.0 - easeP;
  flight = k;
  if (k <= 0.0001) {
    outPos = pos;
    return;
  }
  float laneY = (strand - 0.5) * 1.45 + pSign * 0.36 * sin(k * 3.14159265);
  float laneZ = sin(strand * 12.56637 + k * 4.2) * 0.72 * k + cos(k * 2.4 + seed * 6.28318) * 0.28 * sin(k * 3.14159265);
  float swirlAng = k * (2.6 + strand * 1.2) * pSign;
  float cs = cos(swirlAng), sn = sin(swirlAng);
  vec3 target = vec3(
    mix(tc.x, -4.35 - seed * 0.8, pow(k, 1.15)),
    mix(tc.y, laneY, pow(k, 0.85)),
    mix(tc.z, laneZ, pow(k, 0.90))
  );
  target.y += sin(k * 6.28318 + strand * 9.0 + uTime * 1.15) * 0.10 * sin(k * 3.14159265);
  vec3 rel = pos - tc;
  vec3 rotRel = vec3(rel.x * cs - rel.y * sn, rel.x * sn + rel.y * cs, rel.z);
  float facetScale = mix(1.0, 0.22, smoothstep(0.0, 0.75, k));
  rotRel.x *= mix(1.0, 1.9, sin(k * 3.14159265));
  rotRel.yz *= facetScale;
  outPos = target + rotRel;
}
`;

  function patchLoomMaterial(mat) {
    mat.customProgramCacheKey = () => 'mastersync-loom-v1';
    mat.onBeforeCompile = (shader) => {
      shader.uniforms.uAssemble = loomUniforms.uAssemble;
      shader.uniforms.uTime = loomUniforms.uTime;
      shader.uniforms.uFlightTint = loomUniforms.uFlightTint;
      shader.vertexShader = shader.vertexShader
        .replace('#include <common>', `#include <common>\n${LOOM_EVAL_GLSL}`)
        .replace('#include <begin_vertex>', `
          vec3 _loomPos;
          float _loomFl;
          evalLoom(position, aTriCenter, aLoomMeta, _loomPos, _loomFl);
          vec3 transformed = _loomPos;
          vLoomFlight = _loomFl;
        `);
      shader.fragmentShader = shader.fragmentShader
        .replace('#include <common>', `#include <common>\nuniform vec3 uFlightTint;\nvarying float vLoomFlight;`)
        .replace('#include <emissivemap_fragment>', `
          #include <emissivemap_fragment>
          totalEmissiveRadiance += uFlightTint * (sin(clamp(vLoomFlight, 0.0, 1.0) * 3.14159265) * 0.42);
        `);
    };
    mat.needsUpdate = true;
  }

  const matChromeMac = new THREE.MeshPhysicalMaterial({
    color: state.theme === 'dark' ? 0xf4f4f5 : (state.loomMode ? 0xd4d4d8 : 0xe4e4e7),
    metalness: state.loomMode ? 0.98 : 0.96,
    roughness: state.loomMode ? 0.13 : 0.16,
    clearcoat: state.loomMode ? 0.85 : 0.55,
    clearcoatRoughness: state.loomMode ? 0.08 : 0.10,
    envMapIntensity: state.loomMode ? (state.theme === 'dark' ? 1.62 : 1.75) : 1.45,
    transparent: true,
    opacity: 1
  });
  const matChromeAnd = matChromeMac.clone();
  if (state.loomMode) {
    patchLoomMaterial(matChromeMac);
    patchLoomMaterial(matChromeAnd);
  }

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

  const macGeo = state.loomMode ? buildLoomGeometry(meshData.mac.geo, -1) : meshData.mac.geo;
  const andGeo = state.loomMode ? buildLoomGeometry(meshData.android.geo, +1) : meshData.android.geo;
  const meshMac = new THREE.Mesh(macGeo, matChromeMac);
  const meshAnd = new THREE.Mesh(andGeo, matChromeAnd);
  const wireMac = new THREE.LineSegments(meshData.mac.wGeo, wireMat);
  const wireAnd = new THREE.LineSegments(meshData.android.wGeo, wireMat);
  const ptsMac = new THREE.Points(meshData.mac.pGeo, partMat);
  const ptsAnd = new THREE.Points(meshData.android.pGeo, partMat);

  let loomSparksMac = null, loomSparksAnd = null, loomSparkMat = null;
  if (state.loomMode) {
    meshMac.frustumCulled = false;
    meshAnd.frustumCulled = false;
    const makeSparks = (geo) => {
      const tc = geo.getAttribute('aTriCenter');
      const lm = geo.getAttribute('aLoomMeta');
      const posArr = [], cArr = [], mArr = [];
      for (let i = 0; i < tc.count; i += 15) { // every 5th triangle
        posArr.push(tc.getX(i), tc.getY(i), tc.getZ(i));
        cArr.push(tc.getX(i), tc.getY(i), tc.getZ(i));
        mArr.push(lm.getX(i), lm.getY(i), lm.getZ(i), lm.getW(i));
      }
      const sGeo = new THREE.BufferGeometry();
      sGeo.setAttribute('position', new THREE.Float32BufferAttribute(posArr, 3));
      sGeo.setAttribute('aTriCenter', new THREE.Float32BufferAttribute(cArr, 3));
      sGeo.setAttribute('aLoomMeta', new THREE.Float32BufferAttribute(mArr, 4));
      return sGeo;
    };
    loomSparkMat = new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      blending: state.theme === 'dark' ? THREE.AdditiveBlending : THREE.NormalBlending,
      uniforms: {
        uAssemble: loomUniforms.uAssemble,
        uTime: loomUniforms.uTime,
        uPointColor: loomUniforms.uFlightTint,
        uPixelRatio: loomUniforms.uPixelRatio
      },
      vertexShader: `
        ${LOOM_EVAL_GLSL}
        uniform float uPixelRatio;
        void main() {
          vec3 p;
          float fl;
          evalLoom(position, aTriCenter, aLoomMeta, p, fl);
          vLoomFlight = fl;
          vec4 mv = modelViewMatrix * vec4(p, 1.0);
          gl_Position = projectionMatrix * mv;
          float crest = sin(clamp(fl, 0.0, 1.0) * 3.14159265);
          gl_PointSize = clamp((2.8 * crest + 1.0) * uPixelRatio, 0.0, 5.5);
        }
      `,
      fragmentShader: `
        uniform vec3 uPointColor;
        varying float vLoomFlight;
        void main() {
          vec2 d = gl_PointCoord - vec2(0.5);
          if (dot(d, d) > 0.25) discard;
          float a = sin(clamp(vLoomFlight, 0.0, 1.0) * 3.14159265) * 0.78;
          if (a < 0.02) discard;
          gl_FragColor = vec4(uPointColor, a);
        }
      `
    });
    loomSparksMac = new THREE.Points(makeSparks(macGeo), loomSparkMat);
    loomSparksAnd = new THREE.Points(makeSparks(andGeo), loomSparkMat);
    loomSparksMac.frustumCulled = false;
    loomSparksAnd.frustumCulled = false;
    macGroup.add(loomSparksMac);
    andGroup.add(loomSparksAnd);
  }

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
  let curLoom = state.loomMode ? (state.reduced ? 1 : state.loomProgress) : 1;
  let loomSpinPhase = 0;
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

    let loomTarget = 1;
    let loomSettled = 1;
    let rx, ry, rz;

    if (state.loomMode) {
      loomTarget = state.reduced ? 1 : state.loomProgress;
      const sLoom = state.reduced ? 1 : 1 - Math.exp(-dt / 42);
      curLoom = mix(curLoom, loomTarget, sLoom);
      loomUniforms.uAssemble.value = curLoom;
      loomUniforms.uTime.value = nowSec;
      loomSettled = state.reduced ? 1 : smoothstep(0.84, 1.0, curLoom);

      if (!state.reduced && !dragging) {
        if (loomSettled > 0.04) {
          loomSpinPhase += dtSec * 0.36 * loomSettled;
        } else if (curLoom < 0.80) {
          const nearestTurn = Math.round(loomSpinPhase / (Math.PI * 2)) * Math.PI * 2;
          loomSpinPhase = mix(loomSpinPhase, nearestTurn, smooth * 0.75);
        }
      }

      const loomBlend = smoothstep(0.05, 0.88, curLoom);
      rx = mix(-0.34, -0.22, loomBlend) + dragAngle[1] + (state.reduced ? 0 : tilt[1] * 0.24 + Math.sin(nowSec * 0.65) * 0.065 * loomSettled);
      ry = mix(-0.56, -0.24, loomBlend) + loomSpinPhase + dragAngle[0] + (state.reduced ? 0 : tilt[0] * 0.28 + Math.sin(nowSec * 0.42) * 0.085 * loomSettled);
      rz = state.reduced ? 0 : Math.cos(nowSec * 0.52) * 0.038 * loomSettled;

      sweepLight.position.set(Math.cos(nowSec * 0.68) * 6.0, 2.8 + Math.sin(nowSec * 0.45) * 2.2, 4.6);
      sweepLight.intensity = state.reduced ? 0.55 : (0.35 + 1.15 * loomSettled);
      rootGroup.scale.setScalar(baseScale);
    } else {
      rx = -0.22 + dragAngle[1] + (state.reduced ? 0 : tilt[1] * 0.25) + idleRx + (send ? send.rx : 0);
      ry = -0.24 + spinY + dragAngle[0] + (state.reduced ? 0 : tilt[0] * 0.30) + idleRy + (send ? send.ry : 0);
      rz = ((state.status === 'transferring' || targetRing > 0.1) && !state.reduced ? Math.sin(nowSec * 1.4) * 0.035 : 0) + (send ? send.rz : 0);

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

    if (state.loomMode) {
      solidOp = state.reduced ? 1 : smoothstep(0.015, 0.14, curLoom);
      wireOp = 0;
      partOp = 0;
    } else if (state.morphStyle === 'B' && m > 0.04 && state.material === 'chrome') {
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

    if (loomSparksMac && loomSparksAnd) {
      const spVis = !state.reduced && curLoom > 0.015 && curLoom < 0.96;
      loomSparksMac.visible = spVis;
      loomSparksAnd.visible = spVis;
    }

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
    const emissiveIntensity = state.loomMode
      ? 0
      : (send ? Math.max(pulseIntensity * 0.45, send.pulse * 0.62) : pulseIntensity * 0.45);
    matChromeMac.emissive.setHex(emissiveHex);
    matChromeAnd.emissive.setHex(emissiveHex);
    matChromeMac.emissiveIntensity = emissiveIntensity;
    matChromeAnd.emissiveIntensity = emissiveIntensity;

    renderer.render(scene, camera);

    const needsNext = state.loomMode
      ? (!state.reduced && (Math.abs(curLoom - loomTarget) > 0.001 || curLoom > 0.015 || dragging || Math.abs(tilt[0] - hover[0]) > 0.002 || Math.abs(tilt[1] - hover[1]) > 0.002))
      : (!state.reduced && (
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
      ));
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
      matChromeMac.color.setHex(dark ? 0xf4f4f5 : (state.loomMode ? 0xd4d4d8 : 0xe4e4e7));
      matChromeAnd.color.setHex(dark ? 0xf4f4f5 : (state.loomMode ? 0xd4d4d8 : 0xe4e4e7));
      if (state.loomMode) {
        loomUniforms.uFlightTint.value.setHex(dark ? 0xd4d4d8 : 0x3f3f46);
        if (loomSparkMat) {
          loomSparkMat.blending = dark ? THREE.AdditiveBlending : THREE.NormalBlending;
          loomSparkMat.needsUpdate = true;
        }
      }
      wireMat.color.setHex(dark ? 0xe5e7eb : 0x18181b);
      partMat.color.setHex(dark ? 0xf4f4f5 : 0x18181b);
      ringMat.color.setHex(dark ? 0x60a5fa : 0x2563eb);
      schedule();
    },
    setStatus(s) { state.status = s; schedule(); },
    setMaterial(m) { state.material = m; schedule(); },
    setMorph(v) { state.morph = clamp(v, 0, 1); schedule(); },
    setLoomProgress(v) {
      const next = clamp(v, 0, 1);
      if (Math.abs(next - state.loomProgress) < 0.0005 && !state.reduced) return;
      state.loomProgress = next;
      schedule();
    },
    setMorphStyle(m) { state.morphStyle = m; schedule(); },
    setAutoCycle(v) { state.autoCycle = !!v; if (!v) ringAlpha = 0; schedule(); },
    setReducedMotion(r) {
      state.reduced = !!r;
      if (state.loomMode && state.reduced) {
        curLoom = 1;
        loomSpinPhase = 0;
        loomUniforms.uAssemble.value = 1;
        renderFrame(performance.now());
      }
      schedule();
    },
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
      if (state.loomMode) {
        macGeo.dispose();
        andGeo.dispose();
        if (loomSparksMac) loomSparksMac.geometry.dispose();
        if (loomSparksAnd) loomSparksAnd.geometry.dispose();
        if (loomSparkMat) loomSparkMat.dispose();
      }
      ringGeo.dispose();
      ringMat.dispose();
      renderer.dispose();
    }
  };
}

window.createMasterSyncSculpture = createThreeSculpture;
window.dispatchEvent(new CustomEvent('mastersync:sculpture-ready'));
