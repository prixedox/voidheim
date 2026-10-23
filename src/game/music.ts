// Generative music, synthesized like the sound effects: slow pad chords and sparse plucked notes in a scale
// that fits where you are, with a pulse under it when something big is happening. No audio files.
import type { Sfx } from './audio';

export type Mood = 'plains' | 'forest' | 'marsh' | 'frost' | 'wastes' | 'edge' | 'night' | 'dungeon' | 'orbit' | 'event' | 'boss';

interface MoodDef {
  /** Root note, Hz. */
  root: number;
  /** Scale as semitones above the root. */
  scale: number[];
  /** Seconds between possible lead notes. */
  beat: number;
  /** Chance a beat sounds a note. */
  density: number;
  /** Lowpass on the pads: darker moods sit lower. */
  cutoff: number;
  /** A bass pulse on every beat (tension). */
  pulse: boolean;
}

const MOODS: Record<Mood, MoodDef> = {
  plains: { root: 196, scale: [0, 2, 4, 7, 9], beat: 0.9, density: 0.35, cutoff: 1600, pulse: false },
  forest: { root: 174.6, scale: [0, 2, 3, 7, 9], beat: 1.1, density: 0.3, cutoff: 1200, pulse: false },
  marsh: { root: 155.6, scale: [0, 1, 5, 7, 8], beat: 1.3, density: 0.25, cutoff: 900, pulse: false },
  frost: { root: 220, scale: [0, 2, 7, 9, 14], beat: 1.4, density: 0.22, cutoff: 2400, pulse: false },
  wastes: { root: 146.8, scale: [0, 1, 4, 5, 7, 8], beat: 1, density: 0.3, cutoff: 1100, pulse: false },
  edge: { root: 130.8, scale: [0, 1, 6, 7], beat: 1.6, density: 0.2, cutoff: 700, pulse: false },
  night: { root: 164.8, scale: [0, 3, 5, 7, 10], beat: 1.5, density: 0.2, cutoff: 800, pulse: false },
  dungeon: { root: 110, scale: [0, 1, 3, 6, 7], beat: 1.2, density: 0.25, cutoff: 600, pulse: false },
  orbit: { root: 261.6, scale: [0, 4, 7, 11, 14], beat: 1.6, density: 0.25, cutoff: 3000, pulse: false },
  event: { root: 146.8, scale: [0, 3, 5, 6, 7, 10], beat: 0.5, density: 0.4, cutoff: 1400, pulse: true },
  boss: { root: 110, scale: [0, 1, 3, 5, 6, 8], beat: 0.4, density: 0.45, cutoff: 1300, pulse: true },
};

/** A new pad chord every this many seconds; each rings a little longer so they overlap. */
const CHORD_EVERY = 8;
const LOOKAHEAD = 0.3;

const note = (root: number, semis: number) => root * 2 ** (semis / 12);

export class Music {
  private mood: Mood = 'plains';
  private nextBeat = 0;
  private nextChord = 0;
  private echo: { input: GainNode } | null = null;

  constructor(private readonly sfx: Sfx) {}

  /** Call every frame with the mood that fits the moment; changes land on the next chord and beat. */
  update(mood: Mood): void {
    const bus = this.sfx.musicBus();
    if (!bus) return;
    const { ctx, out } = bus;
    this.mood = mood;
    const def = MOODS[this.mood];
    this.echo ??= this.makeEcho(ctx, out);
    const now = ctx.currentTime;
    if (this.nextChord < now) this.nextChord = now;
    while (this.nextChord < now + LOOKAHEAD) {
      this.chord(ctx, out, def, this.nextChord);
      this.nextChord += CHORD_EVERY;
    }
    if (this.nextBeat < now) this.nextBeat = now;
    while (this.nextBeat < now + LOOKAHEAD) {
      if (Math.random() < def.density) this.pluck(ctx, this.echo.input, def, this.nextBeat);
      if (def.pulse) this.pulse(ctx, out, def, this.nextBeat);
      this.nextBeat += def.beat;
    }
  }

  /** A feedback delay that gives the plucks space. */
  private makeEcho(ctx: AudioContext, out: GainNode): { input: GainNode } {
    const input = ctx.createGain();
    const delay = ctx.createDelay(2);
    delay.delayTime.value = 0.42;
    const feedback = ctx.createGain();
    feedback.gain.value = 0.38;
    const wet = ctx.createGain();
    wet.gain.value = 0.5;
    input.connect(out);
    input.connect(delay);
    delay.connect(feedback).connect(delay);
    delay.connect(wet).connect(out);
    return { input };
  }

  /** Three soft sines on scale degrees a third apart, swelling in and out under a lowpass. */
  private chord(ctx: AudioContext, out: GainNode, def: MoodDef, at: number): void {
    const degree = Math.floor(Math.random() * def.scale.length);
    const filter = ctx.createBiquadFilter();
    filter.type = 'lowpass';
    filter.frequency.value = def.cutoff;
    const gain = ctx.createGain();
    const len = CHORD_EVERY + 3;
    gain.gain.setValueAtTime(0, at);
    gain.gain.linearRampToValueAtTime(0.05, at + 3);
    gain.gain.setValueAtTime(0.05, at + len - 3);
    gain.gain.linearRampToValueAtTime(0, at + len);
    filter.connect(gain).connect(out);
    for (const step of [0, 2, 4]) {
      const d = degree + step;
      const semis = def.scale[d % def.scale.length] + 12 * Math.floor(d / def.scale.length) - 12;
      for (const detune of [-6, 6]) {
        const osc = ctx.createOscillator();
        osc.type = 'sine';
        osc.frequency.value = note(def.root, semis);
        osc.detune.value = detune;
        osc.connect(filter);
        osc.start(at);
        osc.stop(at + len);
      }
    }
  }

  /** A short plucked note an octave up. */
  private pluck(ctx: AudioContext, out: GainNode, def: MoodDef, at: number): void {
    const semis = def.scale[Math.floor(Math.random() * def.scale.length)] + 12;
    const osc = ctx.createOscillator();
    osc.type = 'triangle';
    osc.frequency.value = note(def.root, semis);
    const gain = ctx.createGain();
    gain.gain.setValueAtTime(0.0001, at);
    gain.gain.exponentialRampToValueAtTime(0.06, at + 0.02);
    gain.gain.exponentialRampToValueAtTime(0.0001, at + 1.4);
    osc.connect(gain).connect(out);
    osc.start(at);
    osc.stop(at + 1.5);
  }

  /** A low throb on the root, for events and Apex fights. */
  private pulse(ctx: AudioContext, out: GainNode, def: MoodDef, at: number): void {
    const osc = ctx.createOscillator();
    osc.type = 'sawtooth';
    osc.frequency.value = def.root / 2;
    const filter = ctx.createBiquadFilter();
    filter.type = 'lowpass';
    filter.frequency.value = 260;
    const gain = ctx.createGain();
    gain.gain.setValueAtTime(0.0001, at);
    gain.gain.exponentialRampToValueAtTime(0.09, at + 0.02);
    gain.gain.exponentialRampToValueAtTime(0.0001, at + def.beat * 0.8);
    osc.connect(filter).connect(gain).connect(out);
    osc.start(at);
    osc.stop(at + def.beat);
  }
}
