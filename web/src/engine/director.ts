import { clear, night } from './ink';
import { controls } from './controls';
import type { Scene } from './scene';
import { density, rush, serve } from './pictures';
import type { Screen } from './screen';

/** Knows the window, and which scene comes next. */
class Director {
  scene: Scene | null = null;
  private next: Scene | null = null;
  private fade = 0;
  private last = 0;
  private screen!: Screen;
  /** The visible area in game units: at least 720 up and 1150 across. Tall and very wide windows get bars. */
  width = 1280; height = 720;
  /** Screen pixels in a unit. */
  scale = 2;
  safe = { left: 0, right: 0, top: 0, bottom: 0 };
  private room = '';
  /** How fast time passes. For tests. */
  speed = 1;

  begin(screen: Screen) {
    this.screen = screen;
    this.layOut();
    let due = 0;
    const settle = () => {
      if (!this.layOut()) return;
      clearTimeout(due);
      due = window.setTimeout(() => this.scene?.rebuild(), 200);
    };
    // Safari begins with a wrong size of the window and never says so. The page itself knows better.
    new ResizeObserver(settle).observe(document.body);
    addEventListener('resize', settle);
    addEventListener('blur', () => this.interrupted());
    document.addEventListener('visibilitychange', () => { if (document.hidden) this.interrupted(); });
    const c = screen.canvas, at = (e: PointerEvent): [number, number] => {
      const r = c.getBoundingClientRect();
      return [(e.clientX - r.left) / r.width * this.width, (1 - (e.clientY - r.top) / r.height) * this.height];
    };
    c.addEventListener('pointerdown', e => {
      e.preventDefault();
      // Inside another page the keys only arrive here once this one has the focus.
      window.focus();
      c.setPointerCapture(e.pointerId);
      if (e.pointerType === 'touch') controls.use('touch');
      this.active?.pointerDown(e.pointerId, ...at(e));
    });
    c.addEventListener('pointermove', e => { if (e.buttons || e.pointerType === 'touch') this.active?.pointerMoved(e.pointerId, ...at(e)); });
    c.addEventListener('pointerup', e => this.active?.pointerUp(e.pointerId, ...at(e)));
    c.addEventListener('pointercancel', e => this.active?.pointerUp(e.pointerId, -9999, -9999));
    c.addEventListener('contextmenu', e => e.preventDefault());
    controls.onPress = k => this.active?.key(k);
    controls.onChange = () => this.scene?.deviceChanged();
    requestAnimationFrame(this.frame);
  }

  /** While one scene gives way to another, nobody can press anything. */
  private get active() { return this.next ? null : this.scene; }

  /** Returns whether anything has changed. */
  private layOut(): boolean {
    const { clientWidth: w, clientHeight: h } = document.body, now = `${w} ${h} ${devicePixelRatio}`;
    if (now === this.room || !w || !h) return false;
    this.room = now;
    const shape = Math.min(Math.max(w / h, 1.25), 2.4), tall = Math.max(720, 1150 / shape), unit = Math.min(h / tall, w / (tall * shape));
    const c = this.screen.canvas, [across, up] = [tall * shape * unit, tall * unit];
    // More pixels than the pictures have would only cost time.
    this.scale = Math.min(unit * (devicePixelRatio || 1), density);
    [this.width, this.height] = [tall * shape, tall];
    c.width = Math.round(this.width * this.scale);
    c.height = Math.round(this.height * this.scale);
    c.style.width = `${across}px`;
    c.style.height = `${up}px`;
    const edge = getComputedStyle(document.documentElement), inset = (side: string) => (parseFloat(edge.getPropertyValue(`--${side}`)) || 0);
    const bar = { x: (w - across) / 2, y: (h - up) / 2 };
    this.safe = {
      left: Math.max(0, inset('left') - bar.x) / unit, right: Math.max(0, inset('right') - bar.x) / unit,
      top: Math.max(0, inset('top') - bar.y) / unit, bottom: Math.max(0, inset('bottom') - bar.y) / unit,
    };
    return true;
  }

  /** Moves a distance to the nearest pixel. */
  snap(v: number) { return Math.round(v * this.scale) / this.scale; }

  show(s: Scene) {
    controls.letGo();
    rush(true);
    s.rebuild();
    if (!this.scene) { this.scene = s; return; }
    if (this.next) this.next.left();
    this.next = s;
    this.fade = 0;
  }

  /** The page is about to lose the attention. */
  interrupted() { controls.letGo(); this.scene?.interrupted(); }

  private static readonly half = 0.275;

  private readonly frame = (now: number) => {
    requestAnimationFrame(this.frame);
    now /= 1000;
    const dt = this.last ? Math.min(now - this.last, 0.1) : 1 / 60;
    this.last = now;
    this.step(dt, now);
  };

  /** One picture. */
  step(dt: number, now: number) {
    controls.ask();
    serve();
    let cover = clear;
    if (this.next) {
      // Out through the colour of night, and in again. What gives way stands still.
      this.fade += dt;
      if (this.fade >= Director.half && this.scene !== this.next) { this.scene?.left(); this.scene = this.next; }
      cover = { ...night, a: Math.max(0, 1 - Math.abs(this.fade - Director.half) / Director.half) };
      if (this.fade >= Director.half * 2) { this.next = null; cover = clear; }
    }
    const s = this.scene;
    if (!s) return;
    if (!this.next || s === this.next) { s.update(dt * this.speed); s.pass(dt * this.speed); }
    this.screen.draw(s, this.width, this.height, 1 / this.scale, night, cover, now);
  }
}

export const director = new Director();
