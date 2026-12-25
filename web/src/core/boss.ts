import { approach, Box, copy, dt, max, min, vec, wave, type Vec } from './basics';
import { Shot } from './foes';
import type { Stage } from './stage';

/** Emperor Pavo. Five stomps while his beak is stuck in the floor, and the sun is whole again. */
export class Pavo {
  p: Vec;
  v = vec();
  facing = -1;
  state: Pavo.State = 'waiting';
  timer = 1.2;
  hits = 5;
  next = 0;                // position in the current pattern
  drop = 0;

  constructor(public home: Vec) { this.p = vec(home.x, home.y + 11); }

  get box(): Box { return Box.on(this.p.x, this.p.y, 1.3, 2); }
  get harmful(): boolean { return this.state === 'strut' || this.state === 'dive' || this.state === 'rain' || this.state === 'hover' || this.state === 'shake'; }
  get anger(): number { return 5 - this.hits; }
  /** What he does before each dive. He adds to it as he loses feathers. */
  get pattern(): readonly Pavo.State[] { return patterns[this.hits]; }
}

export namespace Pavo {
  export type State = 'waiting' | 'arrive' | 'strut' | 'tell' | 'fan' | 'rise' | 'hover' | 'rain' | 'shake' | 'dive' | 'stuck' | 'reel' | 'beaten';
}

/** By the hits he can still take. */
const patterns: readonly (readonly Pavo.State[])[] = [
  ['rain', 'fan', 'fan'], ['rain', 'fan', 'fan'], ['fan', 'rain'], ['rain'], ['fan', 'fan'], ['fan'],
];

export function moveBoss(s: Stage, b: Pavo): void {
  const { hero } = s, floor = b.home.y;
  b.timer = max(0, b.timer - dt);
  const done = b.timer === 0, height = 6.2;
  if (b.state === 'strut' || b.state === 'hover') b.facing = hero.p.x < b.p.x ? -1 : 1;

  switch (b.state) {
    case 'waiting':
      if (done) { b.state = 'arrive'; b.timer = 1.5; s.events.push({ kind: 'bossRise', p: copy(b.p) }); }
      break;
    case 'arrive':
      b.p.y = approach(b.p.y, floor, 9 * dt);
      if (b.p.y === floor && done) { s.events.push({ kind: 'bossLand', p: copy(b.p) }); begin(b); }
      break;
    case 'strut':
      b.p.x = clampX(s, b.p.x + b.facing * (2.3 + 0.35 * b.anger) * dt);
      if (done) {
        if (b.pattern[b.next] === 'fan') {
          b.state = 'tell';
          b.timer = 0.65;
        } else {
          b.state = 'rise';
          s.events.push({ kind: 'bossRise', p: copy(b.p) });
        }
      }
      break;
    case 'tell':
      if (done) {
        b.state = 'fan';
        b.timer = 0.55;
        b.next += 1;
        const n = 4 + b.anger;
        for (let i = 0; i < n; i++) {
          // From nearly flat on one side, over the top, to nearly flat on the other.
          const turn = 0.04 + 0.42 * i / (n - 1);
          s.shots.push(new Shot('feather', vec(b.p.x, b.p.y + 1.4), vec(8 * wave(turn + 0.25), 8 * wave(turn))));
        }
        s.events.push({ kind: 'bossFan', p: copy(b.p) });
      }
      break;
    case 'fan':
      if (done) { b.state = 'strut'; b.timer = 0.7; }
      break;
    case 'rise':
      b.p.y = approach(b.p.y, floor + height, 9 * dt);
      if (b.p.y === floor + height) {
        if (b.pattern[b.next] === 'rain') {
          b.state = 'rain';
          b.facing = b.p.x < s.map.width / 2 ? 1 : -1;
          b.drop = 0.2;
          b.next += 1;
        } else { b.state = 'hover'; b.timer = 1.25 - 0.1 * b.anger; }
      }
      break;
    case 'rain':
      b.p.x += b.facing * 7 * dt;
      b.drop -= dt;
      if (b.drop <= 0) {
        b.drop = 0.36 - 0.02 * b.anger;
        s.shots.push(new Shot('feather', copy(b.p), vec(0, -2.5)));
        s.events.push({ kind: 'spit', p: copy(b.p) });
      }
      if (clampX(s, b.p.x) !== b.p.x) {
        b.p.x = clampX(s, b.p.x);
        if (b.next < b.pattern.length) { b.state = 'dive'; b.v.y = -6; } else { b.state = 'hover'; b.timer = 1.1; }
      }
      break;
    case 'hover':
      b.p.x = clampX(s, approach(b.p.x, hero.p.x, (5.5 + 0.5 * b.anger) * dt));
      if (done) { b.state = 'shake'; b.timer = 0.4; }
      break;
    case 'shake':
      if (done) { b.state = 'dive'; b.v.y = -10; }
      break;
    case 'dive':
      b.v.y = max(b.v.y - 60 * dt, -22);
      b.p.y += b.v.y * dt;
      if (b.p.y <= floor) {
        b.p.y = floor;
        b.v = vec();
        s.events.push({ kind: 'bossLand', p: copy(b.p) });
        if (b.next < b.pattern.length) { b.state = 'strut'; b.timer = 0.6; } else {
          b.state = 'stuck';
          b.timer = 2.4 - 0.15 * b.anger;
          if (b.hits <= 3) for (const side of [-1, 1]) {
            s.shots.push(new Shot('feather', vec(b.p.x + side, b.p.y + 0.35), vec(side * 7.5, 1.6)));
          }
        }
      }
      break;
    case 'stuck':
      if (done) begin(b);
      break;
    case 'reel':
      b.v.y -= 30 * dt;
      b.p.x = clampX(s, b.p.x + b.v.x * dt);
      b.p.y = max(floor, b.p.y + b.v.y * dt);
      if (done && b.p.y === floor) begin(b);
      break;
    case 'beaten':
      b.v.y -= 30 * dt;
      b.p.y = max(floor, b.p.y + b.v.y * dt);
      if (done && hero.playing) { hero.mode = 'won'; hero.shield = 0; s.events.push({ kind: 'won', p: copy(hero.p) }); }
      break;
  }

  if (!hero.playing || b.state === 'beaten' || b.state === 'reel' || b.state === 'waiting' || !hero.box.hits(b.box)) return;
  const above = hero.p.y > b.p.y + 1.35 && hero.v.y < 0 && hero.mode === 'foot';
  if (above && b.state === 'stuck') {
    b.hits -= 1;
    s.bounce(15);
    s.shots = [];
    s.events.push({ kind: 'bossHit', p: vec(b.p.x, b.p.y + 1.6), left: b.hits });
    b.state = b.hits === 0 ? 'beaten' : 'reel';
    b.timer = b.hits === 0 ? 3.2 : 1.1;
    b.v = vec(b.p.x < s.map.width / 2 ? 7 : -7, 13);
    if (b.hits === 0) s.events.push({ kind: 'bossBeaten', p: copy(b.p) });
  } else if (above) {
    s.bounce(14);
    s.events.push({ kind: 'clang', p: vec(b.p.x, b.p.y + 2) });
  } else if (b.harmful) s.hurt(b.p.x);
}

function begin(b: Pavo): void {
  b.state = 'strut';
  b.timer = 1.1 - 0.1 * b.anger;
  b.next = 0;
}

const clampX = (s: Stage, x: number): number => min(max(x, 2.2), s.map.width - 2.2);
