// Impostors: a far-off tree drawn as one camera-facing card with a picture of the tree, baked once from its
// real parts. Forests of hundreds of distant fungi then cost two triangles each instead of hundreds.
import * as THREE from 'three';
import type { NodePart } from './models';

const BAKE_PX = 256;

export interface Impostor {
  texture: THREE.Texture;
  /** Card size at node scale 1, in metres, standing on its base. */
  width: number;
  height: number;
}

/** Photograph `parts` from the side, lit from above and the front, onto a transparent card. */
export function bakeImpostor(renderer: THREE.WebGLRenderer, parts: NodePart[]): Impostor {
  const scene = new THREE.Scene();
  const group = new THREE.Group();
  for (const p of parts) {
    const m = new THREE.Mesh(p.geometry, p.material);
    m.applyMatrix4(p.matrix);
    group.add(m);
  }
  scene.add(group);
  scene.add(new THREE.HemisphereLight(0xdfe8ff, 0x4a4050, 1.6));
  const sun = new THREE.DirectionalLight(0xfff2e0, 2.2);
  sun.position.set(0.6, 1, 1);
  scene.add(sun);
  const box = new THREE.Box3().setFromObject(group);
  const width = Math.max(box.max.x - box.min.x, box.max.z - box.min.z);
  const height = box.max.y;
  const target = new THREE.WebGLRenderTarget(BAKE_PX, BAKE_PX * 2, { colorSpace: THREE.SRGBColorSpace });
  target.texture.generateMipmaps = true;
  target.texture.minFilter = THREE.LinearMipmapLinearFilter;
  const cam = new THREE.OrthographicCamera(-width / 2, width / 2, height, 0, -100, 100);
  cam.position.set(0, 0, 10);
  cam.lookAt(0, 0, 0);
  const before = { target: renderer.getRenderTarget(), color: renderer.getClearColor(new THREE.Color()), alpha: renderer.getClearAlpha(), tone: renderer.toneMapping };
  renderer.setRenderTarget(target);
  renderer.setClearColor(0x000000, 0);
  renderer.toneMapping = THREE.NoToneMapping;
  renderer.clear();
  renderer.render(scene, cam);
  renderer.setRenderTarget(before.target);
  renderer.setClearColor(before.color, before.alpha);
  renderer.toneMapping = before.tone;
  return { texture: target.texture, width, height };
}

/** Room for `capacity` cards that turn about their vertical axis to face the camera. */
export function impostorMesh(imp: Impostor, capacity: number): THREE.InstancedMesh {
  const geo = new THREE.PlaneGeometry(imp.width, imp.height);
  geo.translate(0, imp.height / 2, 0);
  const mat = new THREE.MeshBasicMaterial({ map: imp.texture, alphaTest: 0.45, side: THREE.DoubleSide });
  mat.onBeforeCompile = (shader) => {
    // The card's own x runs along the camera's right, flattened to the ground, so it stands upright.
    shader.vertexShader = shader.vertexShader.replace('#include <project_vertex>', `
      vec3 iCentre = instanceMatrix[3].xyz;
      float iScale = length( instanceMatrix[0].xyz );
      vec3 iRight = normalize( vec3( viewMatrix[0][0], 0.0, viewMatrix[2][0] ) + 1e-5 );
      vec3 iWorld = iCentre + iRight * position.x * iScale + vec3( 0.0, position.y * iScale, 0.0 );
      vec4 mvPosition = viewMatrix * vec4( iWorld, 1.0 );
      gl_Position = projectionMatrix * mvPosition;`);
    if (!shader.vertexShader.includes('iRight')) throw new Error('Impostor patch failed: three.js project_vertex chunk changed');
  };
  mat.customProgramCacheKey = () => 'impostor';
  const mesh = new THREE.InstancedMesh(geo, mat, capacity);
  mesh.count = 0;
  mesh.frustumCulled = false;
  return mesh;
}
