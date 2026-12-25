import { approach, Box, cell, copy, dt, length, max, min, minus, vec, wave, type Vec } from './basics';
import { Feel } from './hero';
import { Tile } from './levelMap';
import type { Stage } from './stage';

/** The creatures, by the letter that stands for them in a drawing. */
export const foeKinds: Record<string, Foe.Kind | undefined> = {
  a: 'walker', b: 'flyer', d: 'bobber', g: 'goose', r: 'roller', h: 'hopper', j: 'jelly', p: 'puffer', k: 'prickly',
  s: 'spitter', f: 'wisp', i: 'icicle', t: 'tumbler',
};

/** Each world dresses them differently; how they behave depends only on the kind. */
export class Foe {
  home: Vec;               // where it was drawn: middle of the tile, on its floor
  p: Vec;
  v = vec();
  facing = -1;
  state: Foe.State = 'calm';
  timer = 0;
  phase: number;
  hits = 1;
  size = 0;                // how far a pufferfish has swollen, 0 to 1

  constructor(readonly kind: Foe.Kind, x: number, y: number) {
    this.home = vec(x + 0.5, y + (kind === 'flyer' ? 0.5 : 0));
    this.phase = (x * 37 + y * 11) % 100 / 100;
    if (kind === 'goose') this.hits = 2;
    if (kind === 'icicle') this.home.y += 1 - this.height;
    if (kind === 'tumbler') { this.state = 'hidden'; this.timer = 2.4 * this.phase; }
    this.p = copy(this.home);
  }

  get width(): number {
    switch (this.kind) {
      case 'walker': case 'prickly': return 0.9;
      case 'flyer': case 'bobber': return 0.8;
      case 'goose': return 0.9;
      case 'roller': return 0.9;
      case 'hopper': return 0.8;
      case 'jelly': return 0.7;
      case 'puffer': return 0.7 + 0.7 * this.size;
      case 'spitter': return 0.8;
      case 'wisp': return 0.6;
      case 'icicle': return 0.4;
      case 'tumbler': return 1.1;
    }
  }

  get height(): number {
    switch (this.kind) {
      case 'walker': return 0.65;
      case 'prickly': return 0.75;
      case 'flyer': case 'bobber': return 0.6;
      case 'goose': return 1.25;
      case 'roller': return 0.85;
      case 'hopper': return 0.75;
      case 'jelly': return 0.8;
      case 'puffer': return 0.6 + 0.7 * this.size;
      case 'spitter': return 1;
      case 'wisp': return 0.7;
      case 'icicle': return 0.95;
      case 'tumbler': return 1.2;
    }
  }

  get box(): Box { return Box.on(this.p.x, this.p.y, this.width, this.height); }
  get harmful(): boolean { return this.state !== 'gone' && this.state !== 'hidden' && this.state !== 'dazed'; }

  get stompable(): boolean {
    switch (this.kind) {
      case 'walker': case 'flyer': case 'bobber': case 'goose': case 'roller': case 'hopper': case 'spitter': return this.state !== 'gone';
      case 'jelly': case 'puffer': case 'prickly': case 'wisp': case 'icicle': case 'tumbler': return false;
    }
  }
}

export namespace Foe {
  export type Kind =
    | 'walker'          // walks to and fro
    | 'flyer'           // glides from side to side
    | 'bobber'          // hovers up and down
    | 'goose'           // the emperor's guard: honks, then charges. Two stomps
    | 'roller'          // armadillo, a living spring
    | 'hopper'          // hops after Tom
    | 'jelly'           // drifts in the water, stings
    | 'puffer'          // swells up when Tom comes near
    | 'prickly'         // walks, too spiky to stomp
    | 'spitter'         // stays put and spits
    | 'wisp'            // leaps out of the lava
    | 'icicle'          // drops when Tom passes below
    | 'tumbler';         // a boulder or a snowball: rolls down to the left, again and again
  export type State = 'calm' | 'alert' | 'rush' | 'dazed' | 'hidden' | 'fall' | 'gone';
}

export class Shot {
  life = 5;
  stuck = false;

  constructor(readonly kind: Shot.Kind, public p: Vec, public v: Vec) {}

  get box(): Box { return Box.on(this.p.x, this.p.y - 0.17, 0.34, 0.34); }
}
export namespace Shot {
  export type Kind = 'spit' | 'feather';
}

/** Creatures further away than this stand still until Tom comes closer. */
export const awake = 20;

export function moveFoes(s: Stage): void {
  const { p } = s.hero;
  for (const f of s.foes) {
    if (f.state === 'gone') continue;
    // Boulders come from far away.
    const reach = f.kind === 'tumbler' ? awake * 1.7 : awake;
    if (Math.abs(f.p.x - p.x) < reach && Math.abs(f.p.y - p.y) < reach) moveFoe(s, f);
  }
}

function moveFoe(s: Stage, f: Foe): void {
  const { hero } = s;
  f.timer = max(0, f.timer - dt);
  const t = s.time, toHero = hero.p.x - f.p.x;
  switch (f.kind) {
    case 'walker': patrol(s, f, 1.7); break;
    case 'prickly': patrol(s, f, 1.1); break;
    case 'roller':
      if (f.state !== 'dazed') patrol(s, f, 4.4);
      else if (f.timer === 0) f.state = 'calm';
      break;
    case 'flyer':
      glide(f, 3.4 * wave(t / 5.2 + f.phase), 0.35 * wave(t / 1.7));
      break;
    case 'bobber':
      glide(f, 0, 1.9 * wave(t / 3 + f.phase));
      f.facing = toHero < 0 ? -1 : 1;
      break;
    case 'jelly':
      glide(f, 0.3 * wave(t / 5 + f.phase), 1.5 * wave(t / 4.2 + f.phase));
      break;
    case 'puffer': {
      glide(f, 2.4 * wave(t / 6.5 + f.phase), 0.2 * wave(t / 2.3));
      const near = length(minus(hero.p, f.p)) < 3.2;
      f.size = approach(f.size, near ? 1 : 0, dt * (near ? 3 : 1));
      break;
    }
    case 'hopper': hop(s, f, toHero); break;
    case 'goose': guardPost(s, f, toHero); break;
    case 'spitter':
      f.facing = toHero < 0 ? -1 : 1;
      if (f.state === 'calm') {
        if (f.timer === 0 && Math.abs(toHero) < 10 && Math.abs(hero.p.y - f.p.y) < 7) { f.state = 'alert'; f.timer = 0.5; }
      } else if (f.timer === 0) {
        f.state = 'calm';
        f.timer = 1.9;
        const reach = min(8, max(3, Math.abs(toHero)));
        s.shots.push(new Shot('spit', vec(f.p.x + f.facing * 0.45, f.p.y + 0.95), vec(f.facing * reach * 1.05, 5.6)));
        s.events.push({ kind: 'spit', p: copy(f.p) });
      }
      break;
    case 'wisp': {
      // In the lava for a moment, then a leap of about five tiles.
      const cycle = (t / 2.9 + f.phase) % 1 * 2.9;
      const up = 1.35, wasHidden = f.state === 'hidden';
      f.state = cycle < up ? 'calm' : 'hidden';
      const k = cycle / up;
      f.v.y = cycle < up ? 1 - 2 * k : 0;
      f.p.y = f.home.y + (cycle < up ? 5.2 * 4 * k * (1 - k) : -1);
      if (wasHidden && f.state === 'calm') s.events.push({ kind: 'sizzle', p: copy(f.p) });
      break;
    }
    case 'icicle': drip(s, f, toHero); break;
    case 'tumbler':
      if (f.state === 'hidden') {
        if (f.timer === 0) { f.state = 'calm'; f.p = copy(f.home); f.v = vec(); s.events.push({ kind: 'tumble', p: copy(f.p) }); }
      } else {
        f.v.x = f.facing * 5.2;
        if (walk(s, f, false) || f.state === 'gone') {
          if (f.p.y > -2) s.events.push({ kind: 'crumble', p: vec(f.p.x, f.p.y + 0.5) });
          f.state = 'hidden';
          f.timer = 1.8;
        }
      }
      break;
  }
}

function glide(f: Foe, x: number, y: number): void {
  const { p, v } = f;
  x += f.home.x;
  y += f.home.y;
  if (x !== p.x) f.facing = x < p.x ? -1 : 1;
  v.x = (x - p.x) * (1 / dt);
  v.y = (y - p.y) * (1 / dt);
  p.x = x;
  p.y = y;
}

function floor(s: Stage, x: number, y: number): boolean {
  const i = cell(x), j = cell(y), t = s.map.tile(i, j);
  return s.blocks(i, j) || t === Tile.plank || (t === Tile.ladder && s.map.tile(i, j + 1) !== Tile.ladder);
}

/** Moves a walking creature with its speed, and reports whether the way ahead is blocked. */
function walk(s: Stage, f: Foe, stopAtEdge = true): boolean {
  f.v.y = max(f.v.y - Feel.fall * dt, -Feel.terminal);
  const ahead = f.p.x + f.v.x * dt + (f.v.x < 0 ? -1 : 1) * f.width / 2;
  let blocked = false;
  if (f.v.x !== 0) {
    const grounded = floor(s, f.p.x, f.p.y - 0.05);
    const wall = s.blocks(cell(ahead), cell(f.p.y + 0.1)) || s.blocks(cell(ahead), cell(f.p.y + f.height - 0.1))
      || hazard(s, cell(ahead), cell(f.p.y + 0.1));
    blocked = wall || (stopAtEdge && grounded && !floor(s, ahead, f.p.y - 0.05));
    if (!blocked) f.p.x += f.v.x * dt;
  }
  const y = f.p.y + f.v.y * dt;
  if (f.v.y <= 0 && floor(s, f.p.x, y) && cell(y) + 1 <= f.p.y + 0.02) {
    f.p.y = cell(y) + 1;
    f.v.y = 0;
  } else {
    f.p.y = y;
    if (y < -4) f.state = 'gone';
  }
  return blocked;
}

function hazard(s: Stage, x: number, y: number): boolean {
  const t = s.map.tile(x, y);
  return t === Tile.spikes || t === Tile.water || t === Tile.lava;
}

function patrol(s: Stage, f: Foe, speed: number): void {
  f.v.x = f.facing * speed;
  if (walk(s, f)) f.facing = -f.facing;
}

function hop(s: Stage, f: Foe, toHero: number): void {
  const grounded = f.v.y === 0 && floor(s, f.p.x, f.p.y - 0.05);
  if (grounded) {
    f.v.x = 0;
    if (f.timer === 0) {
      f.timer = 1.25;
      if (Math.abs(toHero) < 9) f.facing = toHero < 0 ? -1 : 1;
      const landing = f.p.x + f.facing * 1.5;
      if (floor(s, landing, f.p.y - 0.05) && !hazard(s, cell(landing), cell(f.p.y + 0.1))) f.v.x = f.facing * 3;
      f.v.y = 11.5;
      f.p.y += 0.01;
    }
  }
  if (walk(s, f, false)) f.v.x = 0;
}

function guardPost(s: Stage, f: Foe, toHero: number): void {
  const { hero } = s;
  switch (f.state) {
    case 'calm':
      patrol(s, f, 1.3);
      if (Math.abs(hero.p.y - f.p.y) < 1.3 && Math.abs(toHero) < 7 && hero.playing && clear(s, f.p.x, hero.p.x, f.p.y + 0.6)) {
        f.state = 'alert';
        f.timer = 0.5;
        f.facing = toHero < 0 ? -1 : 1;
        s.events.push({ kind: 'honk', p: copy(f.p) });
      }
      break;
    case 'alert':
      f.v.x = 0;
      walk(s, f);
      if (f.timer === 0) { f.state = 'rush'; f.timer = 1.5; }
      break;
    case 'rush':
      f.v.x = f.facing * 8;
      if (walk(s, f) || f.timer === 0) { f.state = 'dazed'; f.timer = 1.3; }
      break;
    default:
      f.v.x = 0;
      walk(s, f);
      if (f.timer === 0) f.state = 'calm';
  }
}

function drip(s: Stage, f: Foe, toHero: number): void {
  const { hero } = s;
  switch (f.state) {
    case 'calm':
      if (Math.abs(toHero) < 1.5 && hero.p.y < f.p.y && f.p.y - hero.p.y < 9) { f.state = 'alert'; f.timer = 0.35; }
      break;
    case 'alert':
      if (f.timer === 0) { f.state = 'fall'; f.v.y = 0; }
      break;
    case 'fall':
      f.v.y = max(f.v.y - 42 * dt, -18);
      f.p.y += f.v.y * dt;
      if (floor(s, f.p.x, f.p.y) || s.map.tile(cell(f.p.x), cell(f.p.y)) === Tile.water || f.p.y < -2) {
        s.events.push({ kind: 'shatter', p: copy(f.p) });
        f.state = 'hidden';
        f.timer = 3;
        f.p = copy(f.home);
      }
      break;
    default:
      if (f.timer === 0) f.state = 'calm';
  }
}

/** True when no wall stands between two columns at a height. */
function clear(s: Stage, a: number, b: number, y: number): boolean {
  const last = cell(max(a, b)), row = cell(y);
  for (let x = cell(min(a, b)); x <= last; x++) if (s.blocks(x, row)) return false;
  return true;
}

export function moveShots(s: Stage): void {
  const { hero } = s;
  for (let i = 0; i < s.shots.length;) {
    const shot = s.shots[i], { p, v } = shot;
    shot.life -= dt;
    if (!shot.stuck) {
      v.y -= (shot.kind === 'spit' ? 15 : 5) * dt;
      p.x += v.x * dt;
      p.y += v.y * dt;
      if (s.blocks(cell(p.x), cell(p.y))) {
        if (shot.kind === 'spit') { s.events.push({ kind: 'splat', p: copy(p) }); shot.life = 0; }
        else { shot.stuck = true; shot.life = 0.8; }
      }
      if (hero.playing && hero.box.hits(shot.box) && s.hurt(p.x)) shot.life = 0;
    }
    if (shot.life <= 0 || p.y < -3) s.shots.splice(i, 1);
    else i += 1;
  }
}
