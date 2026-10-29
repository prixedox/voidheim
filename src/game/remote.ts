// Other co-op players as you see them: a pilot each, easing toward where they last said they were, playing
// the loop they reported, with their name floating above.
import * as THREE from 'three';
import type { RemotePlayer } from '../net/protocol';
import { makePilot, type PilotParts } from './pilot';

interface Remote {
  parts: PilotParts;
  tag: THREE.Sprite;
  latest: RemotePlayer;
}

function nameTag(name: string): THREE.Sprite {
  const canvas = document.createElement('canvas');
  canvas.width = 256;
  canvas.height = 48;
  const c = canvas.getContext('2d');
  if (!c) throw new Error('No 2D canvas for name tags');
  c.font = '600 26px "IBM Plex Mono", ui-monospace, monospace';
  c.textAlign = 'center';
  c.textBaseline = 'middle';
  c.lineWidth = 5;
  c.strokeStyle = 'rgba(0, 0, 0, 0.7)';
  c.strokeText(name, 128, 24);
  c.fillStyle = '#e6f4f6';
  c.fillText(name, 128, 24);
  const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: new THREE.CanvasTexture(canvas), depthWrite: false }));
  sprite.scale.set(1.6, 0.3, 1);
  sprite.position.y = 2.3;
  return sprite;
}

export class RemotePlayers {
  private readonly remotes = new Map<number, Remote>();

  constructor(private readonly scene: THREE.Scene) {}

  /** Show `players` (everyone else); anyone missing has left. */
  set(players: RemotePlayer[]): void {
    const seen = new Set<number>();
    for (const p of players) {
      seen.add(p.id);
      let r = this.remotes.get(p.id);
      if (!r) {
        const parts = makePilot();
        parts.root.position.set(p.x, p.y, p.z);
        const tag = nameTag(p.name);
        parts.root.add(tag);
        this.scene.add(parts.root);
        r = { parts, tag, latest: p };
        this.remotes.set(p.id, r);
      }
      r.latest = p;
    }
    for (const id of [...this.remotes.keys()]) if (!seen.has(id)) this.drop(id);
  }

  drop(id: number): void {
    const r = this.remotes.get(id);
    if (!r) return;
    this.scene.remove(r.parts.root);
    r.tag.material.map?.dispose();
    r.tag.material.dispose();
    this.remotes.delete(id);
  }

  update(dt: number): void {
    const k = Math.min(1, dt * 12);
    for (const { parts, latest } of this.remotes.values()) {
      const root = parts.root;
      root.visible = latest.alive;
      root.position.x += (latest.x - root.position.x) * k;
      root.position.y += (latest.y - root.position.y) * k;
      root.position.z += (latest.z - root.position.z) * k;
      root.rotation.y += Math.atan2(Math.sin(latest.facing - root.rotation.y), Math.cos(latest.facing - root.rotation.y)) * k;
      parts.animator.setLoop(latest.clip);
      parts.animator.update(dt);
    }
  }

  clear(): void {
    for (const id of [...this.remotes.keys()]) this.drop(id);
  }
}
