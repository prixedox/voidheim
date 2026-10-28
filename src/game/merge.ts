// Static models drawn in fewer calls: every mesh under a root that never moves on its own is merged, per
// material, into one mesh directly under the root, in the root's space. Named parts (doors, spinners, lights,
// crops) and anything in `keep` stay separate with their subtrees, since code finds and moves them.
import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';

/** Returns the merged meshes, in the same order for every root built the same way. */
export function mergeStatic(root: THREE.Object3D, keep: ReadonlySet<THREE.Object3D> = new Set()): THREE.Mesh[] {
  root.updateMatrixWorld(true);
  const toRoot = root.matrixWorld.clone().invert();
  const groups = new Map<string, THREE.Mesh[]>();
  const visit = (o: THREE.Object3D) => {
    if (o !== root && (o.name !== '' || keep.has(o))) return;
    if (o instanceof THREE.Mesh && !(o instanceof THREE.SkinnedMesh) && !(o instanceof THREE.InstancedMesh) && !Array.isArray(o.material) && o.visible) {
      const g = o.geometry as THREE.BufferGeometry;
      // Parts merge only with parts that draw the same way and carry the same vertex data.
      const key = [o.material.uuid, o.castShadow, o.receiveShadow, o.renderOrder, Object.keys(g.attributes).sort().join()].join('|');
      const list = groups.get(key);
      if (list) list.push(o);
      else groups.set(key, [o]);
    }
    for (const c of o.children) visit(c);
  };
  visit(root);
  const merged: THREE.Mesh[] = [];
  for (const meshes of groups.values()) {
    const indexed = meshes.every((m) => m.geometry.index !== null);
    const geometries = meshes.map((m) => {
      const g = indexed ? m.geometry.clone() : m.geometry.index ? m.geometry.toNonIndexed() : m.geometry.clone();
      return g.applyMatrix4(new THREE.Matrix4().multiplyMatrices(toRoot, m.matrixWorld));
    });
    const geometry = meshes.length === 1 ? geometries[0] : mergeGeometries(geometries);
    if (!geometry) throw new Error(`Merging ${meshes.length} static meshes failed (attributes ${Object.keys(meshes[0].geometry.attributes).join(', ')})`);
    const first = meshes[0];
    const one = new THREE.Mesh(geometry, first.material);
    one.castShadow = first.castShadow;
    one.receiveShadow = first.receiveShadow;
    one.renderOrder = first.renderOrder;
    for (const m of meshes) m.removeFromParent();
    root.add(one);
    merged.push(one);
  }
  return merged;
}
