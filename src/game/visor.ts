// Rain on the visor: drops land on the glass while it rains, bead, and now and then run down, leaving a
// trail; when the rain stops they dry off. Drawn on a small canvas over the view (a few hundred drops are
// cheap in 2D, and it never touches the 3D frame).

/** Canvas size as a share of the window: drops are soft, so a small canvas scaled up looks right. */
const SCALE = 0.5;
const MAX_DROPS = 140;

interface Drop {
  x: number;
  y: number;
  r: number;
  /** Speed down the glass (px/s); 0 while it clings. */
  vy: number;
  /** Seconds it has left before drying. */
  life: number;
}

export class VisorRain {
  private readonly canvas = document.createElement('canvas');
  private readonly ctx: CanvasRenderingContext2D;
  private readonly drops: Drop[] = [];
  private spawn = 0;

  constructor(parent: HTMLElement) {
    const ctx = this.canvas.getContext('2d');
    if (!ctx) throw new Error('No 2D canvas for the visor');
    this.ctx = ctx;
    this.canvas.id = 'visor';
    // Under the HUD text: rain is on the glass, the readouts are projected on top of it.
    parent.prepend(this.canvas);
    this.resize();
    addEventListener('resize', () => this.resize());
  }

  private resize(): void {
    this.canvas.width = Math.round(innerWidth * SCALE);
    this.canvas.height = Math.round(innerHeight * SCALE);
  }

  /** `rain` 0 (dry) … 1 (a downpour) on the glass this frame. */
  update(dt: number, rain: number): void {
    const { width: w, height: h } = this.canvas;
    this.spawn += dt * rain * 40;
    while (this.spawn >= 1 && this.drops.length < MAX_DROPS) {
      this.spawn -= 1;
      this.drops.push({ x: Math.random() * w, y: Math.random() * h, r: 1.5 + Math.random() * 3.5, vy: 0, life: 4 + Math.random() * 6 });
    }
    this.spawn = Math.min(this.spawn, 1);
    const c = this.ctx;
    c.clearRect(0, 0, w, h);
    if (this.drops.length === 0) return;
    for (const d of [...this.drops]) {
      // Out of the rain, drops dry three times as fast.
      d.life -= dt * (rain > 0 ? 1 : 3);
      // Big drops break loose and run.
      if (d.vy === 0 && d.r > 3.2 && Math.random() < dt * 0.4) d.vy = 40 + Math.random() * 60;
      if (d.vy > 0) {
        c.strokeStyle = 'rgba(200, 225, 235, 0.12)';
        c.lineWidth = d.r * 0.6;
        c.beginPath();
        c.moveTo(d.x, d.y - d.vy * 0.25);
        c.lineTo(d.x, d.y);
        c.stroke();
        d.y += d.vy * dt;
        d.r = Math.max(1, d.r - dt * 0.6);
      }
      if (d.life <= 0 || d.y - d.r > h) {
        this.drops.splice(this.drops.indexOf(d), 1);
        continue;
      }
      const a = Math.min(1, d.life / 2);
      // A drop is a lens: dark rim, bright catch-light toward the top.
      c.fillStyle = `rgba(20, 30, 40, ${0.18 * a})`;
      c.beginPath();
      c.arc(d.x, d.y, d.r, 0, Math.PI * 2);
      c.fill();
      c.fillStyle = `rgba(220, 240, 250, ${0.35 * a})`;
      c.beginPath();
      c.arc(d.x - d.r * 0.3, d.y - d.r * 0.35, d.r * 0.4, 0, Math.PI * 2);
      c.fill();
    }
  }

  clear(): void {
    this.drops.length = 0;
    this.ctx.clearRect(0, 0, this.canvas.width, this.canvas.height);
  }
}
