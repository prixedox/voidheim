import { describe, expect, it } from 'vitest';
import * as THREE from 'three';
import { PieceBatches } from './piecebatch';

function piece(x: number): { obj: THREE.Group; part: THREE.Mesh } {
  const obj = new THREE.Group();
  obj.position.set(x, 0, 0);
  const part = new THREE.Mesh(new THREE.BoxGeometry(1, 1, 1), new THREE.MeshStandardMaterial());
  obj.add(part);
  return { obj, part };
}

describe('PieceBatches', () => {
  it('draws pieces of a kind through one instanced mesh, swap-removes, grows, and hands parts back', () => {
    const scene = new THREE.Scene();
    const batches = new PieceBatches(scene);
    const owners = Array.from({ length: 20 }, (_, i) => ({ id: i, ...piece(i * 10) }));
    for (const o of owners) batches.add(o, 'wall', o.obj, [o.part]);

    const meshes = scene.children.filter((c): c is THREE.InstancedMesh => c instanceof THREE.InstancedMesh);
    // 20 pieces outgrew the first 16 slots: still one batch, now with room for 32.
    expect(meshes).toHaveLength(1);
    expect(meshes[0].count).toBe(20);
    expect(owners.every((o) => !o.part.visible)).toBe(true);

    batches.remove(owners[3]);
    expect(meshes[0].count).toBe(19);
    expect(owners[3].part.visible).toBe(true);
    // The last piece (x 190) moved into slot 3.
    const m = new THREE.Matrix4();
    meshes[0].getMatrixAt(3, m);
    expect(new THREE.Vector3().setFromMatrixPosition(m).x).toBe(190);

    owners[19].obj.position.x = 7;
    batches.move(owners[19], owners[19].obj);
    meshes[0].getMatrixAt(3, m);
    expect(new THREE.Vector3().setFromMatrixPosition(m).x).toBe(7);
    expect(() => batches.add(owners[0], 'wall', owners[0].obj, [owners[0].part])).toThrow(/already batched/);
  });
});
