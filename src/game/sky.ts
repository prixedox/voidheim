// What hangs over the planet besides the atmosphere: a ringed gas giant, two moons, the stars, a sun that is a
// little too big and too white, and auroras at night. Bodies are lit by the sun's direction in their own
// shaders (the scene's directional light is clamped above the horizon for shadows, so it can't light them).
import * as THREE from 'three';
import { mulberry32 } from '../sim/rng';

/** How far out the bodies sit: inside the sky dome (2000), beyond the fog and the world. */
const SKY_DISTANCE = 900;
/** Days between the big moon crossing the sun. */
const ECLIPSE_EVERY_DAYS = 5;

/** The sun's direction for a day phase (radians), the same path the world's sun light follows. */
export function sunPath(phase: number, out: THREE.Vector3, tilt = 30): THREE.Vector3 {
  return out.set(Math.sin(phase) * 60, -Math.cos(phase) * 80, tilt).normalize();
}

const BODY_VERTEX = /* glsl */ `
varying vec3 vNormalW;
varying vec3 vViewW;
varying vec2 vUv;
void main() {
  vUv = uv;
  vec4 world = modelMatrix * vec4(position, 1.0);
  vNormalW = normalize(mat3(modelMatrix) * normal);
  vViewW = normalize(cameraPosition - world.xyz);
  gl_Position = projectionMatrix * viewMatrix * world;
}`;

/** Lambert lighting with a soft terminator, a faint night side, and an optional atmospheric rim. */
const BODY_FRAGMENT = /* glsl */ `
uniform sampler2D map;
uniform vec3 sunDir;
uniform vec3 rimColor;
uniform float rimStrength;
uniform float opacity;
varying vec3 vNormalW;
varying vec3 vViewW;
varying vec2 vUv;
void main() {
  vec3 n = normalize(vNormalW);
  float l = smoothstep(-0.08, 0.35, dot(n, sunDir));
  vec3 albedo = texture2D(map, vUv).rgb;
  vec3 col = albedo * (0.025 + 1.35 * l);
  float rim = pow(1.0 - max(dot(n, normalize(vViewW)), 0.0), 3.0);
  col += rimColor * rim * rimStrength * (0.15 + l);
  gl_FragColor = vec4(col, opacity);
}`;

function bodyMaterial(map: THREE.Texture, rim: THREE.Color, rimStrength: number): THREE.ShaderMaterial {
  return new THREE.ShaderMaterial({
    uniforms: { map: { value: map }, sunDir: { value: new THREE.Vector3(0, 1, 0) }, rimColor: { value: rim }, rimStrength: { value: rimStrength }, opacity: { value: 1 } },
    vertexShader: BODY_VERTEX,
    fragmentShader: BODY_FRAGMENT,
    transparent: true,
    // Bodies write depth so the far half of the rings hides behind the planet.
    depthWrite: true,
    fog: false,
  });
}

function canvasTexture(w: number, h: number, paint: (img: ImageData) => void): THREE.CanvasTexture {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  const ctx = c.getContext('2d');
  if (!ctx) throw new Error('2D canvas context unavailable; cannot paint sky textures');
  const img = ctx.createImageData(w, h);
  paint(img);
  ctx.putImageData(img, 0, 0);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

/** Smooth 1D value noise over a seeded lattice. */
function noise1(rand: () => number, n: number): (x: number) => number {
  const lattice = Array.from({ length: n }, () => rand());
  return (x) => {
    const i = Math.floor(x);
    const f = x - i;
    const a = lattice[((i % n) + n) % n];
    const b = lattice[(((i + 1) % n) + n) % n];
    return a + (b - a) * f * f * (3 - 2 * f);
  };
}

/** Banded cloud belts in rust, cream and violet, swirled sideways, with one great storm. */
function giantTexture(seed: number): THREE.CanvasTexture {
  const rand = mulberry32(seed);
  const band = noise1(rand, 64);
  const swirl = noise1(rand, 64);
  const palette = [[0.86, 0.72, 0.58], [0.66, 0.42, 0.33], [0.93, 0.86, 0.76], [0.55, 0.45, 0.62], [0.78, 0.55, 0.42]];
  return canvasTexture(512, 256, (img) => {
    for (let y = 0; y < 256; y++) {
      for (let x = 0; x < 512; x++) {
        const lat = y / 256;
        const warp = (swirl(x / 40 + lat * 30) - 0.5) * 0.05;
        const t = band((lat + warp) * 22) * (palette.length - 1);
        const i = Math.floor(t);
        const f = t - i;
        const a = palette[i];
        const b = palette[Math.min(palette.length - 1, i + 1)];
        // The storm: an oval eddy south of the equator.
        const dx = (x - 330) / 46;
        const dy = (y - 160) / 16;
        const storm = Math.max(0, 1 - Math.hypot(dx, dy));
        const k = (y * 512 + x) * 4;
        for (let c = 0; c < 3; c++) {
          const base = a[c] + (b[c] - a[c]) * f;
          const v = base * (1 - storm * 0.35) + storm * [0.75, 0.35, 0.25][c] * 0.35;
          img.data[k + c] = Math.round(255 * Math.min(1, v));
        }
        img.data[k + 3] = 255;
      }
    }
  });
}

/** Grey regolith with craters: dark floors, bright rims. */
function moonTexture(seed: number, tint: [number, number, number]): THREE.CanvasTexture {
  const rand = mulberry32(seed);
  const craters = Array.from({ length: 40 }, () => ({ x: rand() * 256, y: rand() * 128, r: 2 + rand() * rand() * 18 }));
  const mottle = noise1(rand, 97);
  return canvasTexture(256, 128, (img) => {
    for (let y = 0; y < 128; y++) {
      for (let x = 0; x < 256; x++) {
        let v = 0.55 + 0.25 * (mottle(x / 9 + y * 0.37) - 0.5) + 0.1 * (mottle(x / 3 + y * 1.7) - 0.5);
        for (const c of craters) {
          const d = Math.hypot(x - c.x, y - c.y) / c.r;
          if (d < 0.85) v *= 0.78;
          else if (d < 1.1) v *= 1.18;
        }
        const k = (y * 256 + x) * 4;
        for (let ch = 0; ch < 3; ch++) img.data[k + ch] = Math.round(255 * Math.min(1, v * tint[ch]));
        img.data[k + 3] = 255;
      }
    }
  });
}

/** Rings: thin bands with gaps, alpha in the texture's red channel's partner. One row, sampled by radius. */
function ringTexture(seed: number): THREE.CanvasTexture {
  const rand = mulberry32(seed);
  const n = noise1(rand, 128);
  const t = canvasTexture(512, 1, (img) => {
    for (let x = 0; x < 512; x++) {
      const r = x / 511;
      const gap = r > 0.62 && r < 0.67 ? 0.05 : r > 0.3 && r < 0.32 ? 0.2 : 1;
      const density = (0.35 + 0.65 * n(r * 70)) * gap * Math.min(1, r * 8) * Math.min(1, (1 - r) * 8);
      const v = 0.8 + 0.2 * n(r * 23 + 50);
      img.data[x * 4] = Math.round(255 * v);
      img.data[x * 4 + 1] = Math.round(255 * v * 0.92);
      img.data[x * 4 + 2] = Math.round(255 * v * 0.82);
      img.data[x * 4 + 3] = Math.round(255 * density);
    }
  });
  return t;
}

const RING_FRAGMENT = /* glsl */ `
uniform sampler2D map;
uniform vec3 sunDir;
uniform float inner;
uniform float outer;
uniform float opacity;
varying vec3 vPos;
varying vec3 vNormalW;
void main() {
  float r = (length(vPos.xy) - inner) / (outer - inner);
  vec4 t = texture2D(map, vec2(r, 0.5));
  // Rings are thin ice: lit from either face, a little brighter facing the sun.
  float l = 0.35 + 0.65 * abs(dot(normalize(vNormalW), sunDir));
  gl_FragColor = vec4(t.rgb * l, t.a * opacity);
}`;

const AURORA_VERTEX = /* glsl */ `
varying vec2 vUv;
void main() {
  vUv = uv;
  gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
}`;

/** Vertical curtains that ripple sideways: green at the hem, violet higher up, fading to nothing at the top. */
const AURORA_FRAGMENT = /* glsl */ `
uniform float time;
uniform float strength;
uniform float seed;
varying vec2 vUv;
float wave(float x) { return sin(x) * 0.5 + 0.5; }
void main() {
  float x = vUv.x * 40.0 + seed;
  float folds = wave(x * 0.9 + time * 0.35) * wave(x * 2.3 - time * 0.6 + 1.7) * wave(x * 5.1 + time * 0.2);
  float rays = 0.6 + 0.4 * wave(x * 23.0 + time * 1.3);
  float hem = smoothstep(0.0, 0.12, vUv.y) * (1.0 - smoothstep(0.25, 1.0, vUv.y));
  float edge = smoothstep(0.0, 0.08, vUv.x) * smoothstep(1.0, 0.92, vUv.x);
  vec3 col = mix(vec3(0.15, 1.0, 0.55), vec3(0.6, 0.25, 1.0), smoothstep(0.2, 0.8, vUv.y));
  float a = folds * rays * hem * edge * strength;
  gl_FragColor = vec4(col * a * 1.6, a);
}`;

export class Heavens {
  readonly root = new THREE.Group();
  private readonly giant: THREE.Group;
  private readonly giantMat: THREE.ShaderMaterial;
  private readonly ringMat: THREE.ShaderMaterial;
  private readonly moons: { mesh: THREE.Mesh; mat: THREE.ShaderMaterial; period: number; offset: number; tilt: number }[] = [];
  private readonly stars: THREE.Points;
  private readonly sunGlow: THREE.Sprite;
  private readonly auroras: THREE.ShaderMaterial[] = [];
  private readonly v = new THREE.Vector3();
  /** 0..1: how much of the sun the big moon covers right now. */
  eclipse = 0;

  constructor(seed: number) {
    // The gas giant: low in the north-west, tilted, with its rings.
    this.giantMat = bodyMaterial(giantTexture(seed + 5), new THREE.Color(0.95, 0.75, 0.6), 0.9);
    const planet = new THREE.Mesh(new THREE.SphereGeometry(150, 48, 32), this.giantMat);
    const inner = 190;
    const outer = 330;
    this.ringMat = new THREE.ShaderMaterial({
      uniforms: { map: { value: ringTexture(seed + 6) }, sunDir: { value: new THREE.Vector3() }, inner: { value: inner }, outer: { value: outer }, opacity: { value: 1 } },
      vertexShader: /* glsl */ `
        varying vec3 vPos;
        varying vec3 vNormalW;
        void main() {
          vPos = position;
          vNormalW = normalize(mat3(modelMatrix) * normal);
          gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
        }`,
      fragmentShader: RING_FRAGMENT,
      transparent: true,
      depthWrite: false,
      side: THREE.DoubleSide,
      fog: false,
    });
    const ring = new THREE.Mesh(new THREE.RingGeometry(inner, outer, 128, 1), this.ringMat);
    ring.rotation.x = Math.PI / 2 - 0.22;
    this.giant = new THREE.Group();
    this.giant.add(planet, ring);
    this.giant.rotation.z = 0.32;
    this.giant.position.copy(new THREE.Vector3(-0.55, 0.32, -0.77).normalize().multiplyScalar(SKY_DISTANCE));
    // Planet first, then its rings over it.
    planet.renderOrder = -2;
    ring.renderOrder = -1;
    this.root.add(this.giant);

    // Two moons: a big grey one that crosses the sun every few days, and a small fast rust-coloured one.
    const moonDefs = [
      { radius: 34, tint: [0.92, 0.92, 0.95] as [number, number, number], period: ECLIPSE_EVERY_DAYS / (ECLIPSE_EVERY_DAYS - 1), offset: 0.5, tilt: 30 },
      { radius: 13, tint: [1, 0.72, 0.55] as [number, number, number], period: 0.62, offset: 1.9, tilt: -45 },
    ];
    moonDefs.forEach((d, i) => {
      const mat = bodyMaterial(moonTexture(seed + 11 + i, d.tint), new THREE.Color(0.6, 0.65, 0.8), 0.15);
      const mesh = new THREE.Mesh(new THREE.SphereGeometry(d.radius, 32, 20), mat);
      mesh.renderOrder = -2;
      this.root.add(mesh);
      this.moons.push({ mesh, mat, period: d.period, offset: d.offset, tilt: d.tilt });
    });

    this.stars = this.makeStars(seed);
    this.root.add(this.stars);

    this.sunGlow = new THREE.Sprite(new THREE.SpriteMaterial({ map: glowTexture(), color: 0xfff8f0, blending: THREE.AdditiveBlending, depthWrite: false, transparent: true, fog: false }));
    this.sunGlow.scale.setScalar(150);
    this.root.add(this.sunGlow);

    // Aurora curtains: arcs high in the southern sky.
    for (let i = 0; i < 3; i++) {
      const mat = new THREE.ShaderMaterial({
        uniforms: { time: { value: 0 }, strength: { value: 0 }, seed: { value: i * 17.3 } },
        vertexShader: AURORA_VERTEX,
        fragmentShader: AURORA_FRAGMENT,
        transparent: true,
        depthWrite: false,
        blending: THREE.AdditiveBlending,
        side: THREE.DoubleSide,
        fog: false,
      });
      const geo = new THREE.PlaneGeometry(1, 1, 96, 1);
      const pos = geo.attributes.position as THREE.BufferAttribute;
      const start = -1.2 + i * 0.5;
      for (let k = 0; k < pos.count; k++) {
        const u = pos.getX(k) + 0.5;
        const h = pos.getY(k) + 0.5;
        const a = start + u * 1.6;
        const r = 620 + i * 60 + Math.sin(u * 7 + i) * 40;
        pos.setXYZ(k, Math.sin(a) * r, 170 + i * 25 + h * (160 + i * 30), Math.cos(a) * r);
      }
      geo.computeVertexNormals();
      const mesh = new THREE.Mesh(geo, mat);
      mesh.frustumCulled = false;
      this.auroras.push(mat);
      this.root.add(mesh);
    }
  }

  /**
   * `day` is time in days; `daylight` 0 (night) … 1 (day); `aurora` 0 … 1 how strongly this biome shows them
   * at night; `haze` 0 … 1 how much weather hides the sky. Read `eclipse` afterwards to dim the sun.
   */
  update(time: number, day: number, focus: THREE.Vector3, sunDir: THREE.Vector3, daylight: number, aurora: number, haze: number): void {
    this.root.position.copy(focus);

    this.giantMat.uniforms.sunDir.value.copy(sunDir);
    this.ringMat.uniforms.sunDir.value.copy(sunDir);
    // Daylight washes the bodies out, haze and fog hide them.
    const clear = 1 - haze;
    this.giantMat.uniforms.opacity.value = (1 - 0.55 * daylight) * clear;
    this.ringMat.uniforms.opacity.value = (0.9 - 0.5 * daylight) * clear;

    this.eclipse = 0;
    for (const [i, m] of this.moons.entries()) {
      const phase = (day / m.period + m.offset) * Math.PI * 2;
      sunPath(phase, this.v, m.tilt);
      m.mesh.position.copy(this.v).multiplyScalar(SKY_DISTANCE * 0.95);
      m.mat.uniforms.sunDir.value.copy(sunDir);
      m.mat.uniforms.opacity.value = (1 - 0.5 * daylight) * clear * (this.v.y > -0.1 ? 1 : 0);
      if (i === 0) {
        const apart = this.v.angleTo(sunDir);
        const size = 34 / (SKY_DISTANCE * 0.95);
        this.eclipse = sunDir.y > -0.05 ? 1 - THREE.MathUtils.smoothstep(apart, size * 0.3, size * 1.6) : 0;
      }
    }

    this.sunGlow.position.copy(sunDir).multiplyScalar(SKY_DISTANCE);
    (this.sunGlow.material as THREE.SpriteMaterial).opacity = THREE.MathUtils.smoothstep(sunDir.y, -0.08, 0.05) * (1 - this.eclipse * 0.6) * clear;

    // A few stars stay visible through the thin daytime sky; the rest come out as twilight deepens (not while
    // the sky is still light), and an eclipse brings them all out.
    (this.stars.material as THREE.PointsMaterial).opacity = Math.max(0.12, (1 - daylight) ** 3, this.eclipse) * clear;

    const night = 1 - daylight;
    for (const a of this.auroras) {
      a.uniforms.time.value = time;
      a.uniforms.strength.value = night * night * aurora * clear;
    }
  }

  setVisible(on: boolean): void {
    this.root.visible = on;
  }

  private makeStars(seed: number): THREE.Points {
    const rand = mulberry32(seed + 99);
    const n = 3000;
    const arr = new Float32Array(n * 3);
    const col = new Float32Array(n * 3);
    for (let i = 0; i < n; i++) {
      const u = rand() * 2 - 1;
      const theta = rand() * Math.PI * 2;
      const s = Math.sqrt(1 - u * u);
      arr.set([Math.cos(theta) * s * 950, Math.abs(u) * 950, Math.sin(theta) * s * 950], i * 3);
      // Mostly white, some blue giants and red dwarfs.
      const kind = rand();
      col.set(kind < 0.15 ? [0.7, 0.8, 1] : kind < 0.3 ? [1, 0.75, 0.6] : [1, 1, 1], i * 3);
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.BufferAttribute(arr, 3));
    geo.setAttribute('color', new THREE.BufferAttribute(col, 3));
    const pts = new THREE.Points(geo, new THREE.PointsMaterial({ size: 2, sizeAttenuation: false, vertexColors: true, transparent: true, fog: false, depthWrite: false }));
    pts.renderOrder = -3;
    return pts;
  }
}

function glowTexture(): THREE.Texture {
  const c = document.createElement('canvas');
  c.width = c.height = 128;
  const ctx = c.getContext('2d') as CanvasRenderingContext2D;
  const g = ctx.createRadialGradient(64, 64, 0, 64, 64, 64);
  g.addColorStop(0, 'rgba(255,255,255,1)');
  g.addColorStop(0.12, 'rgba(255,252,245,0.95)');
  g.addColorStop(0.2, 'rgba(255,245,230,0.35)');
  g.addColorStop(1, 'rgba(255,240,220,0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 128, 128);
  return new THREE.CanvasTexture(c);
}
