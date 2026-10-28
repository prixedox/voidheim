// Built pieces drawn in a few calls: every piece of one kind is the same model, so each of its merged static
// parts is drawn for all pieces of that kind by one instanced mesh. A piece's own meshes stay in its model,
// hidden while it is batched, so it can leave the batch to animate (fall, pop in) and come back.
import * as THREE from 'three';

interface Batch {
  mesh: THREE.InstancedMesh;
  /** The piece in each instance slot, in order. */
  owners: object[];
}

export class PieceBatches {
  private readonly batches = new Map<string, Batch>();
  /** Each batched piece's parts and the batches drawing them. */
  private readonly members = new Map<object, { parts: THREE.Mesh[]; batches: Batch[] }>();
  private readonly tmp = new THREE.Matrix4();

  constructor(private readonly scene: THREE.Scene) {}

  has(owner: object): boolean {
    return this.members.has(owner);
  }

  /**
   * Draw `parts` (meshes directly under `obj`, in the same order for every piece of `kind`) through the
   * batches for `kind`, and hide them in the model.
   */
  add(owner: object, kind: string, obj: THREE.Object3D, parts: THREE.Mesh[]): void {
    if (this.members.has(owner)) throw new Error(`A ${kind} piece is already batched`);
    obj.updateMatrixWorld(true);
    const batches = parts.map((part, i) => {
      const key = `${kind}|${i}`;
      let b = this.batches.get(key);
      if (b && b.mesh.geometry.attributes.position.count !== part.geometry.attributes.position.count) {
        throw new Error(`Part ${i} of a ${kind} piece differs from the others of its kind; it can't share their batch`);
      }
      b ??= this.create(key, part);
      if (b.owners.length === b.mesh.instanceMatrix.count) b = this.grow(b);
      b.mesh.setMatrixAt(b.owners.length, obj.matrixWorld);
      b.owners.push(owner);
      this.refresh(b);
      part.visible = false;
      return b;
    });
    this.members.set(owner, { parts, batches });
  }

  /** Stop drawing `owner` through its batches and show its own parts again. */
  remove(owner: object): void {
    const m = this.members.get(owner);
    if (!m) return;
    for (const b of m.batches) {
      const slot = b.owners.indexOf(owner);
      const last = b.owners.length - 1;
      // Swap-remove: the last piece takes the freed slot.
      if (slot !== last) {
        b.owners[slot] = b.owners[last];
        b.mesh.getMatrixAt(last, this.tmp);
        b.mesh.setMatrixAt(slot, this.tmp);
      }
      b.owners.pop();
      this.refresh(b);
    }
    for (const p of m.parts) p.visible = true;
    this.members.delete(owner);
  }

  /** `owner`'s model moved: move its instances with it. */
  move(owner: object, obj: THREE.Object3D): void {
    const m = this.members.get(owner);
    if (!m) return;
    obj.updateMatrixWorld(true);
    for (const b of m.batches) {
      b.mesh.setMatrixAt(b.owners.indexOf(owner), obj.matrixWorld);
      this.refresh(b);
    }
  }

  private create(key: string, part: THREE.Mesh): Batch {
    // Its own copy of the geometry: the first piece's goes away with that piece.
    const mesh = new THREE.InstancedMesh(part.geometry.clone(), part.material, 16);
    mesh.castShadow = part.castShadow;
    mesh.receiveShadow = part.receiveShadow;
    mesh.count = 0;
    this.scene.add(mesh);
    const b = { mesh, owners: [] };
    this.batches.set(key, b);
    return b;
  }

  /** Twice the room, same instances. */
  private grow(b: Batch): Batch {
    const old = b.mesh;
    const mesh = new THREE.InstancedMesh(old.geometry, old.material, old.instanceMatrix.count * 2);
    mesh.castShadow = old.castShadow;
    mesh.receiveShadow = old.receiveShadow;
    (mesh.instanceMatrix.array as Float32Array).set(old.instanceMatrix.array as Float32Array);
    this.scene.remove(old);
    old.dispose();
    this.scene.add(mesh);
    b.mesh = mesh;
    return b;
  }

  private refresh(b: Batch): void {
    b.mesh.count = b.owners.length;
    b.mesh.instanceMatrix.needsUpdate = true;
    b.mesh.computeBoundingSphere();
  }
}
