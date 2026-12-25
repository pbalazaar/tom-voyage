import { type Chase, cell, Lift, Stage, Tile, vec } from '../core';
import { eased, fadeOut, fadeTo, forever, frames, gone, group, into, moveBy, scaleTo, sequence, sway, wait, call } from '../engine/actions';
import { ink, type Tone } from '../engine/ink';
import { area, Node, Sprite, sprite } from '../engine/node';
import { find } from '../engine/pictures';
import { sound } from '../engine/sound';
import type { PlayScene } from './play';

const t = 64, crest = 256, bank = { w: 620, h: 980 };

/** Lays a picture side by side and lets it slide. */
export function sliding(s: Sprite, across: number, up: number, vx: number, vy: number): Sprite { s.slide = { across, up, vx, vy }; return s; }

/** Everything in a level that moves by itself: lifts, wheels and carriages, blocks that take turns, gates, and whatever comes after Tom. */
export class Machines {
  private readonly lifts: Sprite[] = [];
  private readonly wheels: Sprite[] = [];
  private gates: Sprite[] = [];
  private readonly turners: { node: Sprite; x: number; y: number; there: boolean }[] = [];
  private pursuer: Node | null = null;
  private rumbled = 0;
  private lamp: Node | null = null;
  readonly lights = new Node();

  constructor(private readonly s: PlayScene) {
    const { stage, level, land } = s, realm = level.realm, map = level.map;
    for (const hub of stage.hubs) {
      land.add(sprite(`stand ${realm}`, [165, 452]).at(hub.x * t, hub.y * t, -6));
      this.wheels.push(land.add(sprite(`wheel ${realm}`).at(hub.x * t, hub.y * t, -5)));
    }
    for (const l of stage.lifts) {
      const x = (l.p.x + Lift.width / 2) * t, y = l.p.y * t;
      let p: Sprite;
      if (l.way.kind === 'line') {
        p = sprite(`lift ${realm} 0`, [112, 48]);
        if (realm === 'sol') p.run(forever(frames([0, 1, 2, 3].map(i => () => find(`lift ${realm} ${i}`)!), 0.14)));
      } else if (l.way.kind === 'wheel') p = sprite(`seat ${realm}`, [108, 42]);
      else {
        p = sprite(`carriage ${realm} 0`, [125, 60]);
        p.run(forever(frames([0, 1, 2, 3].map(i => () => find(`carriage ${realm} ${i}`)!), 0.14)));
        if (realm === 'ember' || realm === 'hush') {
          // The cable it hangs from.
          const from = (l.home.x - 1) * t;
          land.add(area(s.place.frame, (l.way.until + Lift.width + 1) * t - from, 4).anchor(0, 0.5).at(from, y + 301, -7));
        }
      }
      // A carriage passes behind the rock.
      this.lifts.push(land.add(p.at(x, y, l.way.kind === 'ride' ? -1 : 9)));
    }
    if (!stage.unlocked) for (const g of map.gates) this.gates.push(land.add(sprite(`gate ${g.high}`, [42, 5]).at((g.x + 0.5) * t, g.y * t, 9)));
    for (let y = 0; y < map.height; y++) for (let x = 0; x < map.width; x++) {
      if (map.tile(x, y) !== Tile.beatA && map.tile(x, y) !== Tile.beatB) continue;
      const there = stage.whole(x, y);
      this.turners.push({ node: land.add(new Sprite(this.block(x, y, there)).anchor(4 / 72, 4 / 72).at(x * t, y * t, 7)), x, y, there });
    }
    if (stage.chase) this.chaser(stage.chase, s.place.dust);
    if (level.dark) this.nightfall();
    if (realm === 'mist' && level.mood === 'night') this.fireflies();
  }

  private block(x: number, y: number, there: boolean) { return find(`block ${this.s.level.map.tile(x, y) === Tile.beatA} ${there}`); }

  show(dt: number) {
    const { stage } = this.s;
    stage.lifts.forEach((l, i) => this.lifts[i].at((l.p.x + 1.5) * t, l.p.y * t, this.lifts[i].z));
    for (const w of this.wheels) w.turn = -stage.time / Lift.turn * 2 * Math.PI;
    this.takeTurns();
    if (stage.chase) this.pursue(stage.chase, dt);
  }
  follow(x: number, y: number) {
    this.lights.x = this.s.land.x;
    this.lights.y = this.s.land.y;
    if (this.lamp) { this.lamp.x = x + this.s.land.x; this.lamp.y = y + this.s.land.y + 46; }
  }

  /** The blocks that are leaving tremble, and those about to come begin to glow. */
  private takeTurns() {
    if (!this.turners.length) return;
    const { stage, level, camera, w, clock } = this.s;
    const phase = stage.tick % Stage.turn, sun = Math.trunc(stage.tick / Stage.turn) % 2 === 0, pulse = 0.5 + 0.5 * Math.sin(clock * 22);
    for (const b of this.turners) {
      if (Math.abs(b.x * 64 - camera.x) >= w / 2 + 100) continue;
      const there = stage.whole(b.x, b.y), own = (level.map.tile(b.x, b.y) === Tile.beatA) === sun;
      if (there !== b.there) {
        b.there = there;
        b.node.picture = this.block(b.x, b.y, there);
        if (there) b.node.run(sequence(scaleTo(1.07, 0.05), scaleTo(1, 0.1)));
      }
      b.node.alpha = there ? (own ? (phase > Stage.turn - 40 ? 0.78 + 0.22 * pulse : 1) : 0.35 + 0.5 * pulse) : (!own && phase > Stage.turn - 60 ? 0.65 + 0.35 * pulse : 0.55);
    }
  }
  turnsNear(x: number, y: number) { return this.turners.some(b => Math.abs(b.x - x) < 13 && Math.abs(b.y - y) < 9); }

  /** All the keys are found. */
  openGates() {
    sound.play('gate');
    for (const g of this.gates) g.run(sequence(wait(0.35), group(moveBy(0, g.h * 0.8, 1, into), sequence(wait(0.5), fadeOut(0.5))), gone));
    this.gates = [];
  }

  // MARK: What comes after him

  private chaser(c: Chase, dust: Tone) {
    const n = new Node(), map = this.s.level.map;
    n.z = 52;
    n.hidden = true;
    if (c.upward) {
      // Lava, from wall to wall.
      const row = Math.min(map.height - 1, cell(c.from) + 6), open = Array.from({ length: map.width }, (_, x) => x).filter(x => map.tile(x, row) !== Tile.ground && map.tile(x, row) !== Tile.ice);
      const left = (open[0] ?? 0) * t, wide = ((open.at(-1) ?? map.width - 1) + 1) * t - left;
      const body = sprite('lava rising');
      n.add(sliding(body.size(wide, body.h).anchor(0, 1).at(left, -12), wide / crest, 1, 0.02, 0));
      for (const back of [true, false]) {
        const wave = sprite(`lava crest ${back}`);
        n.add(sliding(wave.size(wide, wave.h).anchor(0, 0.5).at(left, back ? -7 : -12, back ? -1 : 1), wide / crest, 1, back ? -0.05 : 0.05, 0));
      }
    } else {
      for (const layer of [1, 0]) {
        // Its furthest bulge is where it catches him.
        const b = n.add(sprite(`bank ${this.s.level.realm} ${layer}`).size(bank.w, bank.h).anchor((440 + layer * 70) / bank.w, 0.5).at(layer ? 16 : 0, 0, layer ? 0 : 1)), time = 0.5 + layer * 0.13, up = layer ? -20 : 22;
        b.run(sway(moveBy(16, up, time, eased), moveBy(-16, -up, time, eased)));
      }
      n.add(area(dust.dark, 2600, 1400).anchor(1, 0.5).at(-412, 0, 2));
    }
    this.pursuer = this.s.land.add(n);
  }

  private pursue(c: Chase, dt: number) {
    const n = this.pursuer, { stage, camera, clock } = this.s;
    if (!n) return;
    if (c.on) {
      n.hidden = false;
      n.alpha = Math.min(1, n.alpha + dt * 4);
      if (c.upward) n.at(0, c.at * t, n.z); else n.at(c.at * t, camera.y, n.z);
      const gap = (c.upward ? stage.hero.p.y : stage.hero.p.x) - c.at, close = Math.max(0, 1 - gap / 14);
      this.s.shake = Math.max(this.s.shake, 1 + close * 3);
      this.rumbled -= dt;
      if (this.rumbled <= 0) { this.rumbled = 0.42; sound.play('rumble', 0.25 + close * 0.6); }
      if (!c.upward && Math.trunc(clock * 20) % 3 === 0) this.s.puff(vec(c.at + 1.2, stage.hero.p.y - 1 + Math.random() * 3), 1, { spread: 120, up: 60, size: 1.6 });
    } else if (!n.hidden) {
      // It has given up, and sinks back.
      if (c.upward) n.y -= dt * 200; else n.at(n.x - dt * 420, camera.y, n.z);
      n.alpha = Math.max(0, n.alpha - dt * 0.7);
      if (n.alpha === 0) n.hidden = true;
    }
  }

  // MARK: Light and dark

  /** Night without a moon: only what the lantern reaches can be seen, and the flags and keys further on. */
  private nightfall() {
    const { s } = this, n = new Node(), dark = ink(0x070b1c), wide = 1500, ring = sprite('lantern').size(wide, wide);
    n.z = 390;
    ring.run(sway(scaleTo(1.02, 0.5, eased), scaleTo(0.985, 0.42, eased)));
    n.add(ring);
    for (const [x, y, w, h] of [[-1, 0, 2000, 5000], [1, 0, 2000, 5000], [0, -1, wide, 2000], [0, 1, wide, 2000]]) n.add(area(dark, w, h).at(x * (wide * 0.49 + w / 2), y * (wide * 0.49 + h / 2)));
    this.lamp = s.add(n);
    this.lights.z = 395;
    s.add(this.lights);
    const { stage, level } = s, seen = stage.flags.map(f => ({ x: f.x, y: f.y + 1 }));
    level.map.pickups.forEach((p, i) => { if (p.kind === 'key' && !stage.taken[i]) seen.push(p.p); });
    if (stage.exit) seen.push({ x: stage.exit.x, y: stage.exit.y + 1.4 });
    for (const p of seen) {
      const g = this.lights.add(sprite('glow small').at(p.x * t, p.y * t));
      g.alpha = 0.5;
      g.run(sway(fadeTo(0.3, 0.8, eased), fadeTo(0.6, 0.8, eased)));
    }
  }

  private fireflies() {
    const { s } = this, n = s.add(new Node()), any = (a: number, b: number) => a + Math.random() * (b - a);
    n.z = 38;
    for (let i = 0; i < 16; i++) {
      const f = n.add(sprite('firefly').at(any(0, s.w), any(160, s.h - 60)));
      f.alpha = 0;
      f.run(sway(wait(i % 5 * 0.4), group(moveBy(any(-90, 90), any(-50, 50), 2.4, eased), sequence(fadeTo(0.95, 0.7), wait(0.6), fadeOut(1.1))), call(() => { f.at(any(0, s.w), any(160, s.h - 60)); })));
    }
  }
}

