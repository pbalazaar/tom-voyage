import type { Key } from './controls';
import { controls } from './controls';
import { director } from './director';
import { eased, fadeIn, moveBy, sequence, sway, wait } from './actions';
import { Node, sprite } from './node';
import type { PosterButton } from './widgets';
import { sound } from './sound';

/** A scene that can be laid out again for another window size, and is worked by touch, mouse, keys or controller. */
export abstract class Scene extends Node {
  buttons: PosterButton[] = [];
  private readonly pressed = new Map<number, PosterButton>();
  private focused: PosterButton | null = null;
  private round = 0;

  get w() { return director.width; }
  get h() { return director.height; }

  rebuild() {
    this.round += 1;
    this.empty();
    this.clearButtons();
    this.build();
  }
  /** Lays everything out for the current size. */
  abstract build(): void;
  update(_dt: number) {}

  /** Goes on once everything is there, unless the scene has been laid out anew by then. A balloon floats by if it takes long. */
  protected when(things: Promise<unknown>[], go: () => void, { patience = 0.7, x = this.w / 2, y = this.h / 2 - 30 } = {}) {
    const round = this.round, balloon = this.add(sprite('balloon').scale(0.4).at(x, y, 2000));
    balloon.alpha = 0;
    balloon.run(sequence(wait(patience), fadeIn(0.4), sway(moveBy(0, 26, 0.9, eased), moveBy(0, -26, 0.9, eased))));
    Promise.all(things).then(() => { if (round === this.round) { balloon.remove(); go(); } })
      .catch(e => { console.error(e); if (round === this.round) this.stranded(); });
  }
  /** Something could not be loaded. */
  protected stranded() { dispatchEvent(new Event('stranded')); }
  /** Something else is on the screen now. */
  left() {}
  interrupted() {}

  private get focus() { return this.focused; }
  private set focus(b: PosterButton | null) {
    if (this.focused) this.focused.focused = false;
    this.focused = b;
    if (b) b.focused = controls.device !== 'touch';
  }
  deviceChanged() { if (this.focused) this.focused.focused = controls.device !== 'touch'; }

  // MARK: Buttons

  /** `first` has the focus to begin with. A button that is only for pointers never gets it. */
  put(b: PosterButton, parent: Node = this, { first = false, focus = true } = {}) {
    parent.add(b);
    this.buttons.push(b);
    if (focus && (first || !this.focus)) this.focus = b;
    return b;
  }
  clearButtons() { this.buttons.forEach(b => b.remove()); this.buttons = []; this.focus = null; this.pressed.clear(); }

  key(k: Key) {
    const now = this.focus;
    if (!now) return;
    const way = { left: [-1, 0], right: [1, 0], up: [0, 1], down: [0, -1], confirm: null, jump: null, back: null }[k];
    if (k === 'confirm') return now.fire();
    if (!way) return;
    const [x, y] = now.spot;
    let best: [PosterButton, number] | null = null;
    for (const b of this.buttons) {
      if (b === now || b.hidden) continue;
      const [bx, by] = b.spot, dx = bx - x, dy = by - y, along = dx * way[0] + dy * way[1], far = along + 2.5 * Math.abs(dx * way[1] - dy * way[0]);
      if (along > 4 && (!best || far < best[1])) best = [b, far];
    }
    if (best) { this.focus = best[0]; sound.play('tick'); }
  }

  // MARK: Pointer

  /** Returns whether a button took it. */
  pointerDown(id: number, x: number, y: number): boolean {
    const b = this.buttons.findLast(b => !b.hidden && b.holds(x, y));
    if (!b) return false;
    this.pressed.set(id, b);
    b.down = true;
    return true;
  }
  pointerMoved(id: number, x: number, y: number) { const b = this.pressed.get(id); if (b) b.down = b.holds(x, y); }
  pointerUp(id: number, x: number, y: number) {
    const b = this.pressed.get(id);
    if (!b) return;
    this.pressed.delete(id);
    if (!b.down) return;
    b.down = false;
    // A touch that the system takes away ends far outside.
    if (b.holds(x, y)) { this.focus = b; b.fire(); }
  }
}
