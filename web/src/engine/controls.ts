import { Pad } from '../core';

export type Key = 'left' | 'right' | 'up' | 'down' | 'jump' | 'confirm' | 'back';
export type Device = 'touch' | 'keys' | 'pad';

const keyboard: Record<string, Key[]> = {
  ArrowLeft: ['left'], KeyA: ['left'], ArrowRight: ['right'], KeyD: ['right'], ArrowUp: ['up'], KeyW: ['up'], ArrowDown: ['down'], KeyS: ['down'],
  Space: ['jump', 'confirm'], KeyZ: ['jump'], KeyX: ['jump'], Enter: ['confirm'], NumpadEnter: ['confirm'], Escape: ['back'], KeyP: ['back'],
};
// The buttons of a controller, in the order every browser gives them.
const buttons: [number, Key[]][] = [[0, ['jump', 'confirm']], [1, ['jump']], [9, ['back']], [12, ['up']], [13, ['down']], [14, ['left']], [15, ['right']]];

/** Keyboard, touch and game controllers, all turned into the same few buttons. */
class Controls {
  device: Device = matchMedia('(hover: none) and (pointer: coarse)').matches ? 'touch' : 'keys';
  private readonly held = new Set<Key>();
  private readonly pads = new Set<string>();
  private tapped = false;
  onPress: (k: Key) => void = () => {};
  onChange: () => void = () => {};

  constructor() {
    addEventListener('keydown', e => {
      const keys = keyboard[e.code];
      if (!keys || e.metaKey || e.ctrlKey || e.altKey) return;
      e.preventDefault();
      if (!e.repeat) keys.forEach(k => this.press(k, true, 'keys'));
    });
    addEventListener('keyup', e => keyboard[e.code]?.forEach(k => this.press(k, false, 'keys')));
  }

  /** Controllers have to be asked. */
  ask() {
    for (const p of navigator.getGamepads?.() ?? []) {
      if (!p) continue;
      const [x = 0, y = 0] = p.axes;
      for (const [name, down, keys] of [
        ...buttons.map(([i, keys]) => [`b${i}`, p.buttons[i]?.pressed ?? false, keys] as const),
        ['x-', x < -0.45, ['left']], ['x+', x > 0.45, ['right']], ['y-', y < -0.5, ['up']], ['y+', y > 0.5, ['down']],
      ] as (readonly [string, boolean, Key[]])[]) {
        const id = `${p.index} ${name}`;
        if (down === this.pads.has(id)) continue;
        if (down) this.pads.add(id); else this.pads.delete(id);
        keys.forEach(k => this.press(k, down, 'pad'));
      }
    }
  }

  press(k: Key, down: boolean, from: Device) {
    this.use(from);
    if (!down) { this.held.delete(k); return; }
    if (this.held.has(k)) return;
    this.held.add(k);
    if (k === 'jump') this.tapped = true;
    this.onPress(k);
  }

  use(d: Device) {
    if (this.device === d) return;
    this.device = d;
    this.onChange();
  }

  letGo() { this.held.clear(); this.tapped = false; }

  /** What Tom should do now. A tap shorter than a frame still counts once. */
  pad(): Pad {
    const h = this.held, jump = h.has('jump') || this.tapped;
    this.tapped = false;
    return new Pad({ left: h.has('left'), right: h.has('right'), up: h.has('up'), down: h.has('down'), jump });
  }
}

export const controls = new Controls();

/** Phones that can tremble do so when something big happens. */
export const canBuzz = 'vibrate' in navigator && matchMedia('(pointer: coarse)').matches;

/** People who ask their device for less movement get no shaking and no flashes. */
export const calm = matchMedia('(prefers-reduced-motion: reduce)');
