import { describe, expect, it } from 'vitest';
import * as THREE from 'three';
import { mergeStatic } from './merge';

describe('mergeStatic', () => {
  it('merges same-material meshes into the root space and leaves named and kept parts alone', () => {
    const mat = new THREE.MeshStandardMaterial();
    const root = new THREE.Group();
    root.position.set(10, 0, 0);
    const a = new THREE.Mesh(new THREE.BoxGeometry(1, 1, 1), mat);
    a.position.set(0, 2, 0);
    const holder = new THREE.Group();
    holder.position.set(0, 0, 3);
    const b = new THREE.Mesh(new THREE.BoxGeometry(1, 1, 1), mat);
    holder.add(b);
    const named = new THREE.Mesh(new THREE.BoxGeometry(1, 1, 1), mat);
    named.name = 'spin';
    const kept = new THREE.Mesh(new THREE.BoxGeometry(1, 1, 1), mat);
    root.add(a, holder, named, kept);

    const merged = mergeStatic(root, new Set([kept]));

    const meshes: THREE.Mesh[] = [];
    root.traverse((o) => { if (o instanceof THREE.Mesh) meshes.push(o); });
    expect(meshes).toHaveLength(3);
    expect(meshes).toContain(named);
    expect(meshes).toContain(kept);
    expect(merged).toHaveLength(1);
    expect(merged[0].parent).toBe(root);
    merged[0].geometry.computeBoundingBox();
    const box = merged[0].geometry.boundingBox as THREE.Box3;
    // a spans y 1.5..2.5 at z 0, b spans z 2.5..3.5, both in the root's own space.
    expect(box.max.y).toBeCloseTo(2.5);
    expect(box.max.z).toBeCloseTo(3.5);
    expect(box.min.x).toBeCloseTo(-0.5);
  });
});
