// Dynamic resolution: the render scale that holds a frame rate. It drops quickly when frames run long and
// climbs back slowly when there's room. A scale that failed isn't tried again for a while, so a display
// capped at the target rate doesn't make it swing up and down every few seconds.

/** Seconds of frames averaged per decision. */
const WINDOW = 1;
/** Seconds at the target before trying a sharper scale. */
const CLIMB_AFTER = 4;
/** Seconds a scale that failed stays off limits. */
const FAILED_FOR = 30;

export class ResolutionGovernor {
  /** Device pixels per CSS pixel to render at. */
  scale: number;
  private frames = 0;
  private seconds = 0;
  private goodFor = 0;
  private clock = 0;
  /** The lowest scale that failed lately, and until when that holds. */
  private failed: { scale: number; until: number } | null = null;

  constructor(
    private readonly min: number,
    private readonly max: number,
    private readonly targetFps: number,
  ) {
    this.scale = max;
  }

  /** Feed one frame's real duration in seconds; returns true when `scale` changed. */
  frame(seconds: number): boolean {
    this.clock += seconds;
    this.frames++;
    this.seconds += seconds;
    if (this.seconds < WINDOW) return false;
    const fps = this.frames / this.seconds;
    this.frames = 0;
    this.seconds = 0;
    if (this.failed && this.clock >= this.failed.until) this.failed = null;
    if (fps < this.targetFps * 0.9) {
      this.goodFor = 0;
      if (this.scale <= this.min) return false;
      this.failed = { scale: Math.min(this.scale, this.failed?.scale ?? Infinity), until: this.clock + FAILED_FOR };
      this.scale = Math.max(this.min, this.scale * 0.85);
      return true;
    }
    if (fps < this.targetFps * 0.97) {
      this.goodFor = 0;
      return false;
    }
    this.goodFor += WINDOW;
    const next = Math.min(this.max, this.scale * 1.1);
    if (this.goodFor < CLIMB_AFTER || next <= this.scale || (this.failed && next >= this.failed.scale)) return false;
    this.goodFor = 0;
    this.scale = next;
    return true;
  }
}
