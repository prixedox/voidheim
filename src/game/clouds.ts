// Clouds: a drifting layer of soft cumulus high over you, and their shadows sliding across the ground under
// them. One noise field serves both: the cloud layer draws it, and the terrain shader reads it again where
// the sun's ray from a ground point meets the layer, so every shadow sits under its own cloud.
import * as THREE from 'three';

/** Height of the cloud layer above the ground, in metres. */
export const CLOUD_ALTITUDE = 260;
/** Width of the cloud plane; it follows you, and its edge fades into the haze. */
const SPAN = 9000;
/** The layer curves down with distance like a dome, so far clouds sit toward the horizon (metres). */
const CURVE_RADIUS = 5200;

export const cloudUniforms = {
  /** How far the field has drifted (metres), so clouds move with the wind. */
  cloudOffset: { value: new THREE.Vector2() },
  /** 0 a clear sky … 1 overcast. */
  cloudCover: { value: 0.45 },
  /** Ground-to-layer shift along the sun's ray (metres, xz). */
  cloudSunShift: { value: new THREE.Vector2() },
  /** How much the clouds dim direct sunlight on the ground: 0 at night. */
  cloudShade: { value: 0.4 },
};

/** GLSL: the cloud field's density (0 … 1) at a point of the layer, given the shared uniforms. */
export const CLOUD_GLSL = /* glsl */ `
uniform vec2 cloudOffset;
uniform float cloudCover;
uniform vec2 cloudSunShift;
uniform float cloudShade;
float cHash( vec2 p ) { return fract( sin( dot( p, vec2( 41.7, 289.3 ) ) ) * 43758.5453 ); }
float cNoise( vec2 p ) {
  vec2 i = floor( p ); vec2 f = fract( p ); f = f * f * ( 3.0 - 2.0 * f );
  return mix( mix( cHash( i ), cHash( i + vec2( 1, 0 ) ), f.x ), mix( cHash( i + vec2( 0, 1 ) ), cHash( i + vec2( 1, 1 ) ), f.x ), f.y );
}
float cloudDensity( vec2 xz ) {
  vec2 p = ( xz + cloudOffset ) / 420.0;
  float n = cNoise( p ) * 0.55 + cNoise( p * 2.1 + 3.7 ) * 0.28 + cNoise( p * 4.3 - 1.9 ) * 0.17;
  return smoothstep( 1.0 - cloudCover, 1.0 - cloudCover + 0.22, n );
}
/** 0 in full sun … 1 under the thickest cloud, for a point on the ground. */
float cloudShadow( vec2 groundXZ ) {
  return cloudDensity( groundXZ + cloudSunShift ) * cloudShade;
}
`;

export class Clouds {
  private readonly mesh: THREE.Mesh;
  private readonly material: THREE.ShaderMaterial;

  constructor(scene: THREE.Scene) {
    this.material = new THREE.ShaderMaterial({
      uniforms: {
        ...cloudUniforms,
        sunDir: { value: new THREE.Vector3(0, 1, 0) },
        daylight: { value: 1 },
        lit: { value: new THREE.Color(1, 1, 1) },
        shade: { value: new THREE.Color(0.5, 0.5, 0.6) },
        focus: { value: new THREE.Vector2() },
      },
      vertexShader: /* glsl */ `
        uniform vec2 focus;
        varying vec2 vXZ;
        void main() {
          vec4 w = modelMatrix * vec4( position, 1.0 );
          vXZ = w.xz;
          float d = distance( w.xz, focus );
          w.y -= d * d / ${(2 * CURVE_RADIUS).toFixed(1)};
          gl_Position = projectionMatrix * viewMatrix * w;
        }`,
      fragmentShader: /* glsl */ `
        ${CLOUD_GLSL}
        uniform vec3 sunDir;
        uniform float daylight;
        uniform vec3 lit;
        uniform vec3 shade;
        uniform vec2 focus;
        varying vec2 vXZ;
        void main() {
          float d = cloudDensity( vXZ );
          if ( d < 0.01 ) discard;
          // Lit from the sun's side: thinner cloud toward the sun reads brighter.
          float toward = cloudDensity( vXZ + normalize( sunDir.xz + 1e-4 ) * 60.0 );
          vec3 col = mix( lit, shade, clamp( toward * 0.55 + d * 0.25, 0.0, 1.0 ) );
          // Far cloud fades into the haze at the horizon.
          float edge = 1.0 - smoothstep( ${(SPAN * 0.25).toFixed(1)}, ${(SPAN * 0.48).toFixed(1)}, distance( vXZ, focus ) );
          gl_FragColor = vec4( col, d * 0.9 * edge );
        }`,
      transparent: true,
      depthWrite: false,
      side: THREE.DoubleSide,
      fog: false,
    });
    // Enough vertices for the dome's curve to read smooth.
    const geo = new THREE.PlaneGeometry(SPAN, SPAN, 48, 48);
    geo.rotateX(Math.PI / 2);
    this.mesh = new THREE.Mesh(geo, this.material);
    this.mesh.frustumCulled = false;
    // Behind everything else that's see-through, in front of the sky.
    this.mesh.renderOrder = -1;
    scene.add(this.mesh);
  }

  /**
   * Drift with the wind, gather with the weather, and colour with the hour. `cover` 0 … 1; `daylight` 0 … 1;
   * `visible` is false underground and in orbit.
   */
  update(dt: number, focus: THREE.Vector3, sunDir: THREE.Vector3, daylight: number, wind: number, cover: number, sky: THREE.Color, visible: boolean): void {
    this.mesh.visible = visible;
    const u = cloudUniforms;
    u.cloudOffset.value.x += dt * (3 + wind * 14);
    u.cloudOffset.value.y += dt * (1.2 + wind * 5);
    u.cloudCover.value += (cover - u.cloudCover.value) * Math.min(1, dt * 0.2);
    // The layer's point straight up the sun's ray from a ground point; flat at a low sun, to keep it sane.
    const k = CLOUD_ALTITUDE / Math.max(0.25, sunDir.y);
    u.cloudSunShift.value.set(sunDir.x * k, sunDir.z * k);
    u.cloudShade.value = visible ? 0.45 * daylight : 0;
    this.mesh.position.set(focus.x, focus.y + CLOUD_ALTITUDE, focus.z);
    const m = this.material.uniforms;
    (m.sunDir.value as THREE.Vector3).copy(sunDir);
    m.daylight.value = daylight;
    (m.focus.value as THREE.Vector2).set(focus.x, focus.z);
    // Bright and warm by day, taking the sky's colour toward dusk, dim slate at night.
    (m.lit.value as THREE.Color).setRGB(1.7, 1.65, 1.55).multiplyScalar(0.12 + 0.88 * daylight).lerp(sky, 0.15);
    (m.shade.value as THREE.Color).setRGB(0.95, 0.97, 1.08).multiplyScalar(0.1 + 0.9 * daylight).lerp(sky, 0.3);
  }
}
