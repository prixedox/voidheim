// Gamepad support (the browser's standard mapping): sticks move and look, triggers attack and block, and the
// buttons press the same actions the keyboard binds. Polled once a frame.
import type { Action } from '../sim/settings';

const DEADZONE = 0.3;
/** Radians per second at full right-stick deflection. */
const LOOK_SPEED = 2.6;

/** Standard-mapping button index → the action it presses. */
const PRESS: Partial<Record<number, Action>> = {
  0: 'jump', 1: 'dodge', 2: 'interact', 3: 'inventory', 4: 'scan', 5: 'heavy', 8: 'map', 11: 'crouch', 12: 'build', 13: 'medkit', 14: 'grapple',
};
const START = 9;
const RT = 7;
const LT = 6;
const L3 = 10;
const DPAD_RIGHT = 15;

/** What the game needs from the pad each frame. */
export interface PadTarget {
  onAction(action: Action): void;
  look(dx: number, dy: number): void;
  setAttack(down: boolean): void;
  setBlock(down: boolean): void;
  nextHotbar(): void;
  pause(): void;
}

export class Pad {
  private prev: boolean[] = [];
  private readonly holding = new Set<Action>();
  /** True once any pad has been touched, so keyboard-and-mouse players never see pad side effects. */
  active = false;

  held(action: Action): boolean {
    return this.holding.has(action);
  }

  update(dt: number, t: PadTarget, sensitivity: number, invertY: boolean): void {
    const pad = navigator.getGamepads?.().find((p) => p && p.mapping === 'standard');
    if (!pad) return;
    const pressed = pad.buttons.map((b) => b.pressed);
    if (!this.active && (pressed.some(Boolean) || pad.axes.some((a) => Math.abs(a) > DEADZONE))) this.active = true;
    if (!this.active) return;
    const [lx, ly, rx, ry] = pad.axes;
    this.holding.clear();
    if (ly < -DEADZONE) this.holding.add('forward');
    if (ly > DEADZONE) this.holding.add('back');
    if (lx < -DEADZONE) this.holding.add('left');
    if (lx > DEADZONE) this.holding.add('right');
    if (pressed[L3]) this.holding.add('sprint');
    if (pressed[0]) this.holding.add('jump');
    const look = (v: number) => (Math.abs(v) > DEADZONE ? v : 0);
    if (look(rx) || look(ry)) t.look(look(rx) * LOOK_SPEED * sensitivity * dt, look(ry) * LOOK_SPEED * 0.7 * sensitivity * dt * (invertY ? -1 : 1));
    t.setAttack(pressed[RT]);
    t.setBlock(pressed[LT]);
    // Presses fire once, on the way down.
    pressed.forEach((down, i) => {
      if (!down || this.prev[i]) return;
      if (i === START) return t.pause();
      if (i === DPAD_RIGHT) return t.nextHotbar();
      const action = PRESS[i];
      if (action) t.onAction(action);
    });
    this.prev = pressed;
  }
}
