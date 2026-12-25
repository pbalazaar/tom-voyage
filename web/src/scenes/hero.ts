import { type Hero, type Pad } from '../core';
import { d, tone } from '../engine/ink';
import { Band, Node, Sprite, sprite } from '../engine/node';
import { find } from '../engine/pictures';

const feet = [75, 26], sheet = 150, knot = [-8, 47], red = tone(0x9f2029, 0xec4a2f);

/** A smooth line through the points whose width follows `widths`: x, y and half the thickness, 12 steps from point to point. */
function limb(points: number[], widths: number[]): { line: number[]; wide: number[] } {
  const x: number[] = [], y: number[] = [], w: number[] = [], n = widths.length - 1;
  for (let i = 0; i < n; i++) for (let k = 0; k < 12; k++) {
    const t = k / 12;
    x.push(points[i * 2] + (points[i * 2 + 2] - points[i * 2]) * t);
    y.push(points[i * 2 + 1] + (points[i * 2 + 3] - points[i * 2 + 1]) * t);
    w.push(widths[i] + (widths[i + 1] - widths[i]) * t);
  }
  x.push(points[n * 2]); y.push(points[n * 2 + 1]); w.push(widths[n]);
  for (let r = 0; r < 9; r++) for (let i = 1; i < x.length - 1; i++) {
    x[i] = (x[i - 1] + x[i] * 2 + x[i + 1]) / 4;
    y[i] = (y[i - 1] + y[i] * 2 + y[i + 1]) / 4;
  }
  return { line: x.flatMap((v, i) => [v, y[i]]), wide: w };
}

/** Tom on the screen: picks the picture that fits what he is doing, and lets his scarf fly. */
export class HeroNode extends Node {
  private readonly body = new Sprite();
  private readonly ribbon = new Band(red.light);
  private readonly shade = new Band(red.dark);
  private readonly shadow = sprite('shadow');
  private stride = 0; private clock = 0; private landed = 0; private spin = 0;
  private readonly chain = Array.from({ length: 7 }, () => ({ x: 0, y: 0 }));
  private readonly before = Array.from({ length: 7 }, () => ({ x: 0, y: 0 }));
  private fresh = true;
  riding = false;       // in the balloon

  constructor() {
    super();
    this.add(this.shade).z = -2;
    this.add(this.ribbon).z = -1.9;
    this.add(this.shadow).z = -3;
    this.add(this.body).anchor(feet[0] / sheet, feet[1] / sheet);
  }

  landedHard(speed: number) { this.landed = speed > 11 ? 0.14 : 0.07; }
  somersault() { this.spin = 0.34; }

  show(h: Hero, pad: Pad, dt: number, swing: number) {
    this.clock += dt;
    this.landed = Math.max(0, this.landed - dt);
    this.spin = h.grounded || h.mode !== 'foot' ? 0 : Math.max(0, this.spin - dt);
    this.stride += Math.abs(h.v.x) * dt * 2.7;
    const clock = this.clock, still = Math.trunc;

    let name = 'idle', i = 0, turn = 0;
    switch (h.mode) {
      case 'won': name = 'cheer'; i = still(clock * 6) % 2; break;
      case 'lost': name = 'hurt'; break;
      case 'climb': name = 'climb'; i = Math.floor(h.p.y * 2.4) & 1; break;
      case 'rope': name = 'rope'; i = swing * h.facing > 2.6 ? 2 : swing * h.facing < -2.6 ? 0 : 1; break;
      case 'swim': name = 'swim'; i = still(clock * (Math.abs(h.v.x) + Math.abs(h.v.y) > 1.6 ? 9 : 4)) % 4; break;
      case 'foot':
        if (h.stun > 0) name = 'hurt';
        else if (!h.grounded) {
          if (this.spin > 0) { name = 'tuck'; turn = -h.facing * (1 - this.spin / 0.34) * 2 * Math.PI; }
          else if (h.v.y > 0.5) { name = 'jump'; i = h.v.y > 8 ? 0 : 1; }
          else { name = 'fall'; i = still(clock * 9) % 2; }
        } else if (this.landed > 0 && Math.abs(h.v.x) < 2) name = 'land';
        else if (Math.abs(h.v.x) > 0.7) {
          if (pad.direction * h.v.x < 0 || (pad.direction === 0 && Math.abs(h.v.x) > 4.5)) name = 'skid';
          else { name = 'run'; i = still(this.stride) % 8; }
        } else { i = still(clock * 5) % 6; if (i === 3 && still(clock / 1.2) % 3 !== 0) i = 2; }
    }
    const facing = name === 'skid' ? (h.v.x < 0 ? -1 : 1) : h.facing, body = this.body;
    body.wear(find(`tom ${name} ${i} ${d(facing)}`));

    // Squash and stretch, turning about his middle.
    const stretch = h.mode === 'foot' && !h.grounded && this.spin === 0 ? Math.min(0.1, Math.abs(h.v.y) * 0.006) : this.landed > 0 && Math.abs(h.v.x) >= 2 ? -0.08 : 0;
    body.sx = 1 - stretch * 0.7;
    body.sy = 1 + stretch;
    body.turn = turn;
    if (turn === 0) body.at(0, 0); else body.at(Math.sin(turn) * 40, 40 - Math.cos(turn) * 40);
    this.shadow.hidden = !h.grounded || this.riding;
    this.alpha = h.shield > 0 && h.playing && still(clock * 14) % 2 === 0 ? 0.35 : 1;
    this.scarf(h, facing, dt, this.spin > 0, name);
  }

  private scarf(h: Hero, facing: number, dt: number, tucked: boolean, name: string) {
    // The ribbon lives in the level, not on Tom, so that it trails behind him.
    const me = this, chain = this.chain, before = this.before, k = { x: me.x + knot[0] * facing, y: me.y + knot[1] };
    if (name === 'swim') { k.x = me.x + 4 * facing; k.y = me.y + 40; }
    if (name === 'land') k.y -= 9;
    if (name === 'rope') k.x -= 6 * facing;
    if (tucked) { k.x = me.x; k.y = me.y + 44; }
    if (this.fresh || Math.hypot(chain[0].x - k.x, chain[0].y - k.y) > 240) {
      this.fresh = false;
      chain.forEach((c, i) => { c.x = before[i].x = k.x - i * 7 * facing; c.y = before[i].y = k.y; });
    }
    const wet = h.mode === 'swim', s = Math.min(dt, 1 / 30), hold = wet ? 0.86 : 0.93;
    for (let i = 1; i < chain.length; i++) {
      const c = chain[i], b = before[i], vx = (c.x - b.x) * hold, vy = (c.y - b.y) * hold;
      b.x = c.x; b.y = c.y;
      c.x += vx + (-facing * 250 + Math.sin(this.clock * 5 + i * 0.9) * 210) * s * s;
      c.y += vy + ((wet ? 30 : -330) + Math.sin(this.clock * 6.3 + i * 1.1) * 330) * s * s;
    }
    chain[0].x = k.x; chain[0].y = k.y;
    for (let r = 0; r < 4; r++) for (let i = 1; i < chain.length; i++) {
      const a = chain[i - 1], c = chain[i], dx = c.x - a.x, dy = c.y - a.y, far = Math.max(Math.hypot(dx, dy), 0.01), pull = (far - 7) / far;
      if (i === 1) { c.x -= dx * pull; c.y -= dy * pull; } else {
        c.x -= dx * pull / 2; c.y -= dy * pull / 2;
        a.x += dx * pull / 2; a.y += dy * pull / 2;
      }
    }
    const widths = [3.6, 4.6, 5.4, 5.6, 5.2, 4.4, 3.4], line = chain.flatMap(c => [c.x - me.x, c.y - me.y]);
    ({ line: this.shade.points, wide: this.shade.widths } = limb(line, widths));
    ({ line: this.ribbon.points, wide: this.ribbon.widths } = limb(line.map((v, i) => v + (i % 2 ? 1.2 : 0.7)), widths.map(w => w * 0.74)));
  }
}
