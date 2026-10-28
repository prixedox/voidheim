// Wind: one set of uniforms every swaying material reads, and the vertex patch that bends a mesh by its height
// above its own base. Each instance takes its phase from where it stands, so a forest moves in gusts rather
// than in lockstep. The world sets the time and strength each frame.
import * as THREE from 'three';

export const windUniforms = {
  windTime: { value: 0 },
  /** 0 still air … 1 a storm. */
  windStrength: { value: 0.35 },
};

/**
 * Make `material` sway: vertices bend sideways by up to `amplitude` metres at `height` above the mesh's base,
 * growing with the square of their height (stiff at the root, loose at the top).
 */
export function addWind(material: THREE.Material, height: number, amplitude: number): THREE.Material {
  const previous = material.onBeforeCompile;
  material.onBeforeCompile = (shader, renderer) => {
    previous.call(material, shader, renderer);
    Object.assign(shader.uniforms, windUniforms);
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nuniform float windTime;\nuniform float windStrength;')
      .replace('#include <begin_vertex>', `#include <begin_vertex>
        #ifdef USE_INSTANCING
          vec2 windRoot = instanceMatrix[3].xz;
        #else
          vec2 windRoot = modelMatrix[3].xz;
        #endif
        float windBend = pow(clamp(transformed.y / ${height.toFixed(2)}, 0.0, 1.5), 2.0) * ${amplitude.toFixed(3)};
        float windGust = 0.6 + 0.4 * sin(windTime * 0.35 + windRoot.x * 0.013 + windRoot.y * 0.017);
        float windWave = sin(windTime * 1.4 + windRoot.x * 0.11 + windRoot.y * 0.07) + 0.35 * sin(windTime * 3.1 + windRoot.x * 0.37);
        transformed.xz += vec2(windWave, windWave * 0.55 + 0.3) * windBend * windGust * (0.3 + windStrength * 1.7);`);
    if (!shader.vertexShader.includes('windBend')) throw new Error('Wind patch failed: three.js begin_vertex chunk changed');
  };
  // Materials sharing a program would otherwise skip the patch.
  material.customProgramCacheKey = () => `wind-${height}-${amplitude}`;
  return material;
}
