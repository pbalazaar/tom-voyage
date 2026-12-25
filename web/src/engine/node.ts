import type { Action } from './actions';
import { clear, d, type Ink, paper } from './ink';
import { find, measure, type Pack, type Picture } from './pictures';

/** Something in a scene. Distances are game units, y points up, and a larger z lies on top. */
export class Node {
  name = '';
  x = 0; y = 0; z = 0;
  sx = 1; sy = 1;
  turn = 0;
  alpha = 1;
  hidden = false;
  parent: Node | null = null;
  readonly children: Node[] = [];
  private doing: { act: (t: number) => void; time: number; t: number; key?: string }[] = [];

  add<T extends Node>(n: T): T {
    n.remove();
    n.parent = this;
    this.children.push(n);
    return n;
  }
  remove() {
    if (!this.parent) return;
    this.parent.children.splice(this.parent.children.indexOf(this), 1);
    this.parent = null;
  }
  empty() { for (const n of this.children) n.parent = null; this.children.length = 0; }
  child(name: string) { return this.children.find(n => n.name === name); }

  at(x: number, y: number, z = 0): this { this.x = x; this.y = y; this.z = z; return this; }
  scale(k: number): this { this.sx = k; this.sy = k; return this; }

  run(a: Action, key?: string) {
    if (key) this.stop(key);
    this.doing.push({ act: a.start(this), time: a.time, t: 0, key });
  }
  stop(key?: string) { this.doing = key ? this.doing.filter(a => a.key !== key) : []; }

  /** Lets time pass for this node and everything in it. */
  pass(dt: number) {
    if (this.doing.length) {
      for (const a of [...this.doing]) {
        if (!this.doing.includes(a)) continue;
        a.t += dt;
        a.act(Math.min(a.t, a.time));
      }
      this.doing = this.doing.filter(a => a.t < a.time);
    }
    if (this.children.length) for (const n of [...this.children]) if (n.parent === this) n.pass(dt);
  }

  /** Shows another picture, if this is something that shows pictures. */
  wear(_: Picture | null) {}

  /** Where a point of the scene lies as seen from this node. */
  from(x: number, y: number): [number, number] {
    if (!this.parent) return [x, y];
    const [px, py] = this.parent.from(x, y), dx = px - this.x, dy = py - this.y, c = Math.cos(this.turn), s = Math.sin(this.turn);
    return [(dx * c + dy * s) / this.sx, (dy * c - dx * s) / this.sy];
  }
  /** Where this node lies in the scene. */
  get spot(): [number, number] {
    let x = 0, y = 0;
    for (let n: Node = this; n.parent; n = n.parent) {
      const c = Math.cos(n.turn), s = Math.sin(n.turn);
      [x, y] = [n.x + (x * c * n.sx - y * s * n.sy), n.y + (x * s * n.sx + y * c * n.sy)];
    }
    return [x, y];
  }

  // Where the screen notes down what it worked out for this frame.
  readonly m = new Float64Array(6);
  drawnAlpha = 0; drawnZ = 0; drawnAfter = 0;
}

/** A picture, or an area of one colour. */
export class Sprite extends Node {
  w = 0; h = 0;
  /** The point of the picture that lies on the node's position, as shares of its size. */
  ax = 0.5; ay = 0.5;
  /** The colour of an area without a picture, and what white turns into in a picture that has one. */
  tint: Ink | null = null;
  /** How often the picture is laid side by side, and how many of its lengths it slides in a second. */
  slide: { across: number; up: number; vx: number; vy: number } | null = null;

  constructor(public picture: Picture | null = null) { super(); this.fit(); }

  /** Takes the size its picture was painted for, whatever the scale. */
  fit(): this {
    if (this.picture) { this.w = this.picture.width / Math.abs(this.sx || 1); this.h = this.picture.height / Math.abs(this.sy || 1); }
    return this;
  }
  /** Changes to another picture of any size. */
  override wear(p: Picture | null) {
    if (p === this.picture) return;
    this.picture = p;
    if (p) { this.w = p.width; this.h = p.height; }
  }
  size(w: number, h: number): this { this.w = w; this.h = h; return this; }
  anchor(x: number, y: number): this { this.ax = x; this.ay = y; return this; }
}

/** A painted picture standing on `foot`, or centred when there is none. */
export function sprite(key: string, foot?: [number, number]): Sprite {
  const s = new Sprite(find(key));
  if (foot && s.picture) s.anchor(foot[0] / s.w, foot[1] / s.h);
  return s;
}
export function area(ink: Ink, w: number, h: number): Sprite {
  const s = new Sprite().size(w, h);
  s.tint = ink;
  return s;
}

/** A smooth band whose width may change along the way: a scarf, a ring round a button. */
export class Band extends Node {
  points: number[] = [];
  /** Half the thickness, everywhere or point by point. */
  widths: number | number[] = 1;
  closed = false;
  constructor(public ink: Ink = clear) { super(); }
}

type Font = 'heavy' | 'bold' | 'plain';
type Align = 'left' | 'center' | 'right';
interface Style { ink?: Ink; font?: Font; align?: Align; up?: 'baseline' | 'center' | 'top'; width?: number }

/** A text. The lines are pictures as well, for the lettering belongs to the look and not every device has it. */
export class Label extends Sprite {
  /** Of the text as a whole, with its lines. */
  readonly tall: number;
  constructor(text: string, size: number, { ink = paper, font = 'bold', align = 'center', up = 'baseline', width = 0 }: Style = {}) {
    const key = `${font} ${d(size)} ${align} ${up} ${d(width)} ${text}`, [left, bottom, , tall] = measure(key) ?? [0, 0, 0, 0];
    super(find('words ' + key));
    this.tint = ink;
    this.tall = tall;
    if (this.picture) this.anchor(-left / this.w, -bottom / this.h);
  }
}

interface Signs { signs: Record<string, number[]>; pairs: Record<string, number>; drop: number; dropSlash: number; shift: Record<Align, number> }
let signs: Record<string, Signs> = {};
export const learnNumbers = (p: Pack) => { signs = p.data.numbers as Record<string, Signs>; };

/** Numbers are put together from single characters, because they change all the time. */
export class Count extends Node {
  private shown = '';
  constructor(text: string, private readonly size: number, private readonly style: Style = {}) { super(); this.text = text; }

  set text(text: string) {
    if (text === this.shown) return;
    this.shown = text;
    this.empty();
    const { ink = paper, font = 'bold', align = 'center', up = 'baseline' } = this.style, name = `${font} ${d(this.size)}`, all = signs[name];
    const step = (i: number) => all.signs[text[i]][0] + (all.pairs[text.slice(i, i + 2)] ?? 0), wide = [...text].reduce((sum, _, i) => sum + step(i), 0), y = up === 'center' ? (text.includes('/') ? all.dropSlash : all.drop) : 0;
    let pen = all.shift[align] + (align === 'left' ? 0 : align === 'right' ? -wide : -wide / 2);
    for (let i = 0; i < text.length; i++) {
      const c = text[i], [, left, bottom] = all.signs[c];
      if (left !== undefined) {
        const s = this.add(sprite(`sign ${name} ${c}`).anchor(0, 0).at(pen + left, y + bottom));
        s.tint = ink;
      }
      pen += step(i);
    }
  }
}
