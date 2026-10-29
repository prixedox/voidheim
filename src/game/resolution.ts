// Dynamic resolution: the render scale that holds a frame rate. It drops quickly when frames run long and
// climbs back when there's room, fast with lots of room and slowly near the target. A scale that failed
// right after climbing to it isn't tried again for a while, so a display capped at the target rate doesn't
// make it swing up and down every few seconds.

/** Seconds of frames averaged per decision. */
const WINDOW = 1;
/** Seconds ignored at the start: shaders compile and the world settles, and those hitches mean nothing. */
const WARM_UP = 4;
/** Seconds at the target before trying a sharper scale, when there's only a little room. */
const CLIMB_AFTER = 4;
/** This much over the target is plenty of room: climb at once. */
const ROOMY = 1.25;
/** A drop this soon after a climb means the climb was too far. */
const CLIMB_FAILS_WITHIN = 8;
/** Seconds a scale that failed stays off limits. */
const FAILED_FOR = 30;

export class ResolutionGovernor {
  /** Device pixels per CSS pixel to render at. */
  scale: number;
  private frames = 0;
  private seconds = 0;
  private goodFor = 0;
  private clock = 0;
  private climbedAt = -Infinity;
  /** A scale that failed right after a climb, and until when that holds. */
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
    if (this.clock < WARM_UP) return false;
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
      if (this.clock - this.climbedAt < CLIMB_FAILS_WITHIN) this.failed = { scale: this.scale, until: this.clock + FAILED_FOR };
      this.scale = Math.max(this.min, this.scale * 0.85);
      return true;
    }
    if (fps < this.targetFps * 0.97) {
      this.goodFor = 0;
      return false;
    }
    this.goodFor += WINDOW;
    const next = Math.min(this.max, this.scale * 1.1);
    const ready = fps >= this.targetFps * ROOMY || this.goodFor >= CLIMB_AFTER;
    if (!ready || next <= this.scale || (this.failed && next >= this.failed.scale)) return false;
    this.goodFor = 0;
    this.climbedAt = this.clock;
    this.scale = next;
    return true;
  }
}
