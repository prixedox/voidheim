// The air between you and everything: one full-screen pass over the rendered scene (linear HDR, before tone
// mapping) that reads depth to add exponential height fog that pools in hollows, the sun's glow through it,
// light shafts toward the sun where the sky shows through (forest canopies), and colour grading per biome and
// hour. Replaces the scene's linear fog outdoors while effects are on.
import * as THREE from 'three';
import { Pass, FullScreenQuad } from 'three/examples/jsm/postprocessing/Pass.js';

/** What the world asks of the air this frame. */
export interface AirState {
  /** Fog colour (linear), the horizon away from the sun. */
  fog: THREE.Color;
  /** Colour the fog takes looking toward the sun. */
  sun: THREE.Color;
  /** World-space direction to the sun (normalised). */
  sunDir: THREE.Vector3;
  /** 0 night … 1 full day: how strong the sun's glow and shafts are. */
  sunlight: number;
  /** Fog density at height 0, per metre. */
  density: number;
  /** How fast fog thins with height, per metre. */
  falloff: number;
  /** Strength of light shafts, 0 … 1. */
  shafts: number;
  /** Colour grade: multiply, then saturation (1 = unchanged), then contrast around mid grey. */
  tint: THREE.Color;
  saturation: number;
  contrast: number;
}

const SHAFT_SAMPLES = 32;

const shader = {
  uniforms: {
    tColor: { value: null as THREE.Texture | null },
    tDepth: { value: null as THREE.Texture | null },
    projInverse: { value: new THREE.Matrix4() },
    cameraWorld: { value: new THREE.Matrix4() },
    cameraPos: { value: new THREE.Vector3() },
    fogColor: { value: new THREE.Color() },
    sunColor: { value: new THREE.Color() },
    sunDir: { value: new THREE.Vector3(0, 1, 0) },
    sunUv: { value: new THREE.Vector2() },
    sunOnScreen: { value: 0 },
    sunlight: { value: 1 },
    density: { value: 0.003 },
    falloff: { value: 0.04 },
    shafts: { value: 0 },
    tint: { value: new THREE.Color(1, 1, 1) },
    saturation: { value: 1 },
    contrast: { value: 1 },
  },
  vertexShader: /* glsl */ `
    varying vec2 vUv;
    void main() { vUv = uv; gl_Position = vec4(position.xy, 0.0, 1.0); }`,
  fragmentShader: /* glsl */ `
    uniform sampler2D tColor;
    uniform sampler2D tDepth;
    uniform mat4 projInverse;
    uniform mat4 cameraWorld;
    uniform vec3 cameraPos;
    uniform vec3 fogColor;
    uniform vec3 sunColor;
    uniform vec3 sunDir;
    uniform vec2 sunUv;
    uniform float sunOnScreen;
    uniform float sunlight;
    uniform float density;
    uniform float falloff;
    uniform float shafts;
    uniform vec3 tint;
    uniform float saturation;
    uniform float contrast;
    varying vec2 vUv;

    vec3 worldAt(vec2 uv, float depth) {
      vec4 view = projInverse * vec4(uv * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
      return (cameraWorld * vec4(view.xyz / view.w, 1.0)).xyz;
    }

    float isSky(vec2 uv) { return step(0.99999, texture2D(tDepth, uv).x); }

    void main() {
      vec3 col = texture2D(tColor, vUv).rgb;
      float depth = texture2D(tDepth, vUv).x;
      bool sky = depth >= 0.99999;
      vec3 far = worldAt(vUv, sky ? 0.9999 : depth);
      vec3 ray = far - cameraPos;
      float dist = length(ray);
      vec3 dir = ray / max(dist, 1e-4);

      // Exponential height fog, integrated along the view ray: thick in hollows, thin on peaks.
      float fogAmount;
      if (sky) {
        // The sky only hazes toward the horizon.
        fogAmount = exp(-max(dir.y, 0.0) * 7.0) * clamp(density * 160.0, 0.0, 0.85);
      } else {
        float dy = ray.y;
        float k = falloff * dy;
        float along = abs(k) > 1e-4 ? (1.0 - exp(-k)) / k : 1.0;
        float optical = density * exp(-falloff * cameraPos.y) * along * dist;
        fogAmount = 1.0 - exp(-max(optical, 0.0));
      }
      // Looking toward the sun, the fog glows with its light.
      float toward = pow(max(dot(dir, sunDir), 0.0), 6.0) * sunlight;
      vec3 scatter = mix(fogColor, sunColor, toward * 0.8);
      col = mix(col, scatter, fogAmount);

      // Light shafts: march toward the sun on screen, gathering open sky; walls of trunks cut it into rays.
      if (shafts > 0.001 && sunOnScreen > 0.001) {
        vec2 step = (sunUv - vUv) / float(${SHAFT_SAMPLES});
        vec2 uv = vUv;
        float decay = 1.0;
        float light = 0.0;
        for (int i = 0; i < ${SHAFT_SAMPLES}; i++) {
          uv += step;
          light += isSky(clamp(uv, 0.0, 1.0)) * decay;
          decay *= 0.94;
        }
        light /= float(${SHAFT_SAMPLES}) * 0.4;
        float near = 1.0 - smoothstep(0.0, 0.9, length((sunUv - vUv) * vec2(1.6, 1.0)));
        col += sunColor * light * near * shafts * sunOnScreen * sunlight * 0.6;
      }

      // Grade: tint, saturation, contrast around a mid grey in linear light.
      col *= tint;
      float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
      col = mix(vec3(luma), col, saturation);
      col = max((col - 0.18) * contrast + 0.18, 0.0);
      gl_FragColor = vec4(col, 1.0);
    }`,
};

export class AtmospherePass extends Pass {
  private readonly material = new THREE.ShaderMaterial({ ...shader, uniforms: THREE.UniformsUtils.clone(shader.uniforms), depthTest: false, depthWrite: false });
  private readonly quad = new FullScreenQuad(this.material);
  private readonly sunPoint = new THREE.Vector3();


  /** Read this frame's camera and the world's air. */
  update(camera: THREE.PerspectiveCamera, air: AirState): void {
    const u = this.material.uniforms;
    u.projInverse.value.copy(camera.projectionMatrixInverse);
    u.cameraWorld.value.copy(camera.matrixWorld);
    u.cameraPos.value.setFromMatrixPosition(camera.matrixWorld);
    u.fogColor.value.copy(air.fog);
    u.sunColor.value.copy(air.sun);
    u.sunDir.value.copy(air.sunDir);
    u.sunlight.value = air.sunlight;
    u.density.value = air.density;
    u.falloff.value = air.falloff;
    u.shafts.value = air.shafts;
    u.tint.value.copy(air.tint);
    u.saturation.value = air.saturation;
    u.contrast.value = air.contrast;
    // Where the sun sits on screen, and how far in front of the camera it is (shafts fade as it leaves the view).
    this.sunPoint.copy(u.cameraPos.value).addScaledVector(air.sunDir, 1000).project(camera);
    u.sunUv.value.set(this.sunPoint.x * 0.5 + 0.5, this.sunPoint.y * 0.5 + 0.5);
    const forward = new THREE.Vector3(0, 0, -1).applyQuaternion(camera.quaternion);
    u.sunOnScreen.value = THREE.MathUtils.smoothstep(forward.dot(air.sunDir), 0.2, 0.7);
  }

  override render(renderer: THREE.WebGLRenderer, writeBuffer: THREE.WebGLRenderTarget, readBuffer: THREE.WebGLRenderTarget): void {
    this.material.uniforms.tColor.value = readBuffer.texture;
    // The scene was just drawn into readBuffer, depth and all.
    if (!readBuffer.depthTexture) throw new Error('AtmospherePass needs the scene drawn into a target with a depth texture');
    this.material.uniforms.tDepth.value = readBuffer.depthTexture;
    renderer.setRenderTarget(this.renderToScreen ? null : writeBuffer);
    this.quad.render(renderer);
  }

  override dispose(): void {
    this.material.dispose();
    this.quad.dispose();
  }
}
