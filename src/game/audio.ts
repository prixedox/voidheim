// All sound is synthesized with WebAudio — no asset files.

export type SfxName =
  | 'swing' | 'hit' | 'harvest' | 'break' | 'hurt' | 'craft' | 'place' | 'enemy'
  | 'block' | 'dodge' | 'boss' | 'death' | 'pickup' | 'slam' | 'alarm' | 'door'
  | 'parry' | 'shoot' | 'burst' | 'roar' | 'levelup' | 'portal' | 'sleep' | 'tame' | 'eat' | 'heavy' | 'stagger'
  | 'journal' | 'insight' | 'log' | 'reclaim' | 'grow';

interface Tone {
  type: OscillatorType | 'noise';
  from: number;
  to: number;
  dur: number;
  gain: number;
  delay?: number;
}

const SOUNDS: Record<SfxName, Tone[]> = {
  swing: [{ type: 'noise', from: 2400, to: 900, dur: 0.12, gain: 0.12 }],
  hit: [{ type: 'square', from: 220, to: 90, dur: 0.1, gain: 0.18 }, { type: 'noise', from: 1800, to: 600, dur: 0.08, gain: 0.15 }],
  harvest: [{ type: 'triangle', from: 520, to: 380, dur: 0.08, gain: 0.15 }],
  break: [{ type: 'noise', from: 900, to: 200, dur: 0.35, gain: 0.25 }, { type: 'triangle', from: 300, to: 80, dur: 0.3, gain: 0.15 }],
  hurt: [{ type: 'sawtooth', from: 180, to: 70, dur: 0.22, gain: 0.2 }],
  craft: [
    { type: 'sine', from: 660, to: 660, dur: 0.08, gain: 0.15 },
    { type: 'sine', from: 880, to: 880, dur: 0.12, gain: 0.15, delay: 0.08 },
  ],
  place: [{ type: 'square', from: 140, to: 110, dur: 0.12, gain: 0.15 }],
  enemy: [{ type: 'sawtooth', from: 900, to: 1400, dur: 0.12, gain: 0.07 }, { type: 'sawtooth', from: 1300, to: 800, dur: 0.1, gain: 0.06, delay: 0.1 }],
  block: [{ type: 'square', from: 1200, to: 800, dur: 0.07, gain: 0.15 }, { type: 'noise', from: 3000, to: 2000, dur: 0.05, gain: 0.1 }],
  dodge: [{ type: 'noise', from: 600, to: 1600, dur: 0.2, gain: 0.1 }],
  boss: [{ type: 'sawtooth', from: 55, to: 45, dur: 1.4, gain: 0.25 }, { type: 'sawtooth', from: 82, to: 70, dur: 1.4, gain: 0.15 }],
  death: [{ type: 'sine', from: 440, to: 55, dur: 1.2, gain: 0.25 }],
  pickup: [{ type: 'sine', from: 880, to: 1320, dur: 0.1, gain: 0.12 }],
  slam: [{ type: 'noise', from: 400, to: 60, dur: 0.6, gain: 0.35 }, { type: 'sine', from: 70, to: 35, dur: 0.6, gain: 0.35 }],
  alarm: [
    { type: 'square', from: 700, to: 700, dur: 0.18, gain: 0.1 },
    { type: 'square', from: 520, to: 520, dur: 0.18, gain: 0.1, delay: 0.22 },
    { type: 'square', from: 700, to: 700, dur: 0.18, gain: 0.1, delay: 0.44 },
  ],
  door: [{ type: 'triangle', from: 200, to: 320, dur: 0.18, gain: 0.12 }],
  parry: [{ type: 'square', from: 1800, to: 2400, dur: 0.12, gain: 0.15 }, { type: 'sine', from: 1200, to: 1200, dur: 0.25, gain: 0.12, delay: 0.05 }],
  shoot: [{ type: 'noise', from: 3000, to: 1200, dur: 0.1, gain: 0.12 }, { type: 'triangle', from: 600, to: 200, dur: 0.12, gain: 0.08 }],
  burst: [{ type: 'noise', from: 600, to: 120, dur: 0.5, gain: 0.25 }],
  roar: [{ type: 'sawtooth', from: 120, to: 60, dur: 1.0, gain: 0.22 }, { type: 'noise', from: 500, to: 150, dur: 1.0, gain: 0.12 }],
  levelup: [
    { type: 'sine', from: 523, to: 523, dur: 0.1, gain: 0.12 },
    { type: 'sine', from: 659, to: 659, dur: 0.1, gain: 0.12, delay: 0.1 },
    { type: 'sine', from: 784, to: 784, dur: 0.2, gain: 0.12, delay: 0.2 },
  ],
  portal: [{ type: 'sine', from: 200, to: 1600, dur: 0.6, gain: 0.15 }, { type: 'noise', from: 800, to: 3000, dur: 0.6, gain: 0.08 }],
  sleep: [{ type: 'sine', from: 440, to: 330, dur: 0.8, gain: 0.1 }],
  tame: [{ type: 'sine', from: 660, to: 990, dur: 0.15, gain: 0.12 }, { type: 'sine', from: 990, to: 1320, dur: 0.2, gain: 0.12, delay: 0.15 }],
  eat: [{ type: 'noise', from: 900, to: 500, dur: 0.12, gain: 0.12 }, { type: 'noise', from: 900, to: 500, dur: 0.12, gain: 0.12, delay: 0.18 }],
  heavy: [{ type: 'noise', from: 1400, to: 300, dur: 0.3, gain: 0.18 }],
  stagger: [{ type: 'triangle', from: 300, to: 120, dur: 0.3, gain: 0.18 }],
  // A page turns and a soft two-note chime: the journal learned something.
  journal: [
    { type: 'noise', from: 2600, to: 1400, dur: 0.09, gain: 0.05 },
    { type: 'sine', from: 740, to: 740, dur: 0.14, gain: 0.09, delay: 0.06 },
    { type: 'sine', from: 988, to: 988, dur: 0.22, gain: 0.08, delay: 0.16 },
  ],
  // A rising shimmer over a held fifth: something clicked into place.
  insight: [
    { type: 'sine', from: 392, to: 392, dur: 0.9, gain: 0.07 },
    { type: 'sine', from: 587, to: 587, dur: 0.9, gain: 0.06, delay: 0.05 },
    { type: 'triangle', from: 1175, to: 2350, dur: 0.6, gain: 0.04, delay: 0.25 },
  ],
  // Old machinery wakes: a low detuned pair beating slowly, a far-off carrier on top.
  log: [
    { type: 'sine', from: 110, to: 110, dur: 1.6, gain: 0.12 },
    { type: 'sine', from: 113, to: 113, dur: 1.6, gain: 0.1 },
    { type: 'triangle', from: 1661, to: 1568, dur: 1.2, gain: 0.025, delay: 0.3 },
  ],
  // A Reclaimer's slow breath: a soft low swell and the hiss of its vents.
  reclaim: [{ type: 'sine', from: 70, to: 92, dur: 1.1, gain: 0.08 }, { type: 'noise', from: 500, to: 300, dur: 1.1, gain: 0.03 }],
  // Held ground reaches further: an airy rise, then a warm settling note.
  grow: [
    { type: 'noise', from: 400, to: 2200, dur: 0.9, gain: 0.05 },
    { type: 'sine', from: 330, to: 440, dur: 0.9, gain: 0.08, delay: 0.3 },
  ],
};

export class Sfx {
  private ctx: AudioContext | null = null;
  private master: GainNode | null = null;
  private noise: AudioBuffer | null = null;
  private drone: { osc: OscillatorNode; gain: GainNode } | null = null;
  private music: GainNode | null = null;

  constructor(
    private volume: number,
    private musicVolume: number,
  ) {}

  /** The audio context and the music's own volume bus, once audio is unlocked. */
  musicBus(): { ctx: AudioContext; out: GainNode } | null {
    if (!this.ctx || !this.master) return null;
    if (!this.music) {
      this.music = this.ctx.createGain();
      this.music.gain.value = this.musicVolume;
      this.music.connect(this.master);
    }
    return { ctx: this.ctx, out: this.music };
  }

  setMusicVolume(v: number): void {
    this.musicVolume = v;
    if (this.music) this.music.gain.value = v;
  }

  /** Browsers only allow audio after a user gesture; call from one. */
  unlock(): void {
    if (this.ctx) {
      if (this.ctx.state === 'suspended') void this.ctx.resume();
      return;
    }
    this.ctx = new AudioContext();
    this.master = this.ctx.createGain();
    this.master.gain.value = this.volume;
    this.master.connect(this.ctx.destination);
    const len = this.ctx.sampleRate;
    this.noise = this.ctx.createBuffer(1, len, this.ctx.sampleRate);
    const data = this.noise.getChannelData(0);
    for (let i = 0; i < len; i++) data[i] = Math.random() * 2 - 1;
    const osc = this.ctx.createOscillator();
    const gain = this.ctx.createGain();
    osc.type = 'sine';
    osc.frequency.value = 48;
    gain.gain.value = 0;
    osc.connect(gain).connect(this.master);
    osc.start();
    this.drone = { osc, gain };
  }

  get running(): boolean {
    return this.ctx?.state === 'running';
  }

  setVolume(v: number): void {
    this.volume = v;
    if (this.master) this.master.gain.value = v;
  }

  /** Low drone that swells at night. */
  ambient(night: boolean): void {
    if (!this.ctx || !this.drone) return;
    this.drone.gain.gain.setTargetAtTime(night ? 0.06 : 0.015, this.ctx.currentTime, 2);
  }

  play(name: SfxName): void {
    const { ctx, master, noise } = this;
    if (!ctx || !master || !noise) return;
    const now = ctx.currentTime;
    for (const t of SOUNDS[name]) {
      const start = now + (t.delay ?? 0);
      const gain = ctx.createGain();
      gain.gain.setValueAtTime(t.gain, start);
      gain.gain.exponentialRampToValueAtTime(0.001, start + t.dur);
      gain.connect(master);
      if (t.type === 'noise') {
        const src = ctx.createBufferSource();
        src.buffer = noise;
        const filter = ctx.createBiquadFilter();
        filter.type = 'bandpass';
        filter.frequency.setValueAtTime(t.from, start);
        filter.frequency.exponentialRampToValueAtTime(t.to, start + t.dur);
        src.connect(filter).connect(gain);
        src.start(start, Math.random() * 0.5, t.dur);
      } else {
        const osc = ctx.createOscillator();
        osc.type = t.type;
        osc.frequency.setValueAtTime(t.from, start);
        osc.frequency.exponentialRampToValueAtTime(t.to, start + t.dur);
        osc.connect(gain);
        osc.start(start);
        osc.stop(start + t.dur);
      }
    }
  }
}
