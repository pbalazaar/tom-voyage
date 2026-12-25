import { approach, Box, cell, copy, dt, max, min, minus, Pad, plus, vec, wave, type Vec } from './basics';
import { moveBoss, Pavo } from './boss';
import { awake, Foe, foeKinds, moveFoes, moveShots, type Shot } from './foes';
import { Feel, Hero } from './hero';
import { Tile, type LevelMap, type Pickup, type Spawn } from './levelMap';

/** Things that happened during a step, for the picture and the sound to react to. */
export type StageEvent =
  | {
    kind: 'jump' | 'airJump' | 'stomp' | 'spring' | 'clang'
    | 'coin' | 'star' | 'heart' | 'flag' | 'breath'
    | 'hurt' | 'lost' | 'respawn'
    | 'stroke' | 'grab' | 'release'
    | 'crack' | 'crumble' | 'shatter'
    | 'honk' | 'spit' | 'splat' | 'sizzle' | 'tumble'
    | 'key' | 'depart'
    | 'bossFan' | 'bossRise' | 'bossLand' | 'bossBeaten'
    | 'won';
    p: Readonly<Vec>;
  }
  | { kind: 'land' | 'splash'; p: Readonly<Vec>; v: number }
  | { kind: 'bossHit'; p: Readonly<Vec>; left: number }
  | { kind: 'gates' | 'turn' | 'chase' | 'escaped' };

export class Lift {
  static readonly width = 3;
  static readonly radius = 4.2;        // of a big wheel, and how long it takes to go round
  static readonly turn = 11;
  static readonly pace = 4.8;          // of a carriage, and how long it goes on without Tom
  static readonly patience = 3.2;

  moved = vec();
  speed = 0;                           // only a carriage needs to remember these
  idle = 0;

  /** Home is the left end of its upper side. */
  constructor(public home: Vec, public way: Lift.Way, public p: Vec) {}

  /** Where it is at a time, unless it is a carriage. */
  place(time: number): Vec {
    const { home, way } = this;
    switch (way.kind) {
      case 'line': {
        const k = 0.5 - 0.5 * wave(time / way.period + 0.25);
        return vec(home.x + way.travel.x * k, home.y + way.travel.y * k);
      }
      case 'wheel':
        return vec(way.hub.x + (Lift.radius * wave(time / Lift.turn + way.phase) - Lift.width / 2),
          way.hub.y + Lift.radius * wave(time / Lift.turn + way.phase + 0.25));
      case 'ride': return copy(this.p);
    }
  }
}

export namespace Lift {
  export type Way =
    | { kind: 'line'; travel: Vec; period: number }     // there and back, all the time
    | { kind: 'wheel'; hub: Vec; phase: number }        // one of the four seats of a big wheel
    | { kind: 'ride'; until: number };                   // waits for Tom, then takes him as far as the way is clear
}

/** Lava from below, an avalanche or a sandstorm from behind. */
export class Chase {
  at = 0;
  on = false;
  over = false;

  constructor(public from: number, public to: number, public upward: boolean) {}

  /** How far behind it starts, how far it lets him get ahead, and how fast it comes. */
  get start(): number { return this.upward ? 4.6 : 10; }
  get lead(): number { return this.upward ? 6 : 10; }
  get pace(): number { return this.upward ? 1.5 : 4.9; }
}

export class Rope {
  angle = 0;               // radians, 0 hangs straight down
  turning = 0;             // radians per second

  constructor(public anchor: Vec, public length: number, public phase: number) {}

  get period(): number { return 1.7 + this.length * 0.2; }

  point(grip: number): Vec {
    return vec(this.anchor.x + grip * wave(this.angle / 6.283185307179586),
      this.anchor.y - grip * wave(this.angle / 6.283185307179586 + 0.25));
  }

  speed(grip: number): Vec {
    return vec(grip * this.turning * wave(this.angle / 6.283185307179586 + 0.25), grip * this.turning * wave(this.angle / 6.283185307179586));
  }
}

export class Ledge {
  state: Ledge.State = 'whole';
  timer = 0;
}
export namespace Ledge {
  export type State = 'whole' | 'shaking' | 'gone';
}

/** Nothing held down. */
const idle = new Pad();

/**
 * One level being played: everything that moves, and the rules it follows. Unlike in Swift it changes in place, so
 * whoever wants to remember where something was has to copy that. Only events stay as they are.
 */
export class Stage {
  /** How many steps go by before the A and B blocks change places. The old ones linger for a moment. */
  static readonly turn = 204;
  static readonly linger = 46;
  static readonly awake = awake;

  tick = 0;
  readonly hero = new Hero();
  foes: Foe[] = [];
  lifts: Lift[] = [];
  ropes: Rope[] = [];
  ledges: Ledge[];
  shots: Shot[] = [];
  taken: boolean[];
  flag = -1;
  boss: Pavo | null = null;
  chase: Chase | null = null;
  events: StageEvent[] = [];
  /** Every key of the level has been found. */
  unlocked = false;
  /** Blocks that would have appeared where Tom is. They wait until he has gone. */
  private held = new Set<number>();

  readonly flags: Vec[];
  readonly bubbles: Vec[];
  readonly postcards: Vec[];
  readonly hubs: Vec[];
  readonly exit: Vec | null;
  readonly keys: number;
  readonly turning: boolean;

  get time(): number { return this.tick * dt; }
  get coins(): number { return this.count('coin'); }
  get stars(): boolean[] { return this.taken.filter((_, i) => this.map.pickups[i].kind === 'star'); }

  constructor(readonly map: LevelMap) {
    const middle = (s: Spawn): Vec => vec(s.x + 0.5, s.y);
    this.taken = map.pickups.map(() => false);
    // In the order Tom gets there: from the left, and in a tall level from below.
    const onTheWay = (kind: string) => map.tall ? map.all(kind).sort((a, b) => a.y - b.y) : map.all(kind);
    this.flags = onTheWay('F').map(middle);
    this.bubbles = map.all('O').map(middle);
    this.postcards = onTheWay('?').map(middle);
    const exit = map.first('E') ?? map.first('Z');
    this.exit = exit && middle(exit);
    this.hubs = map.all('6').map(s => vec(s.x + 0.5, s.y + 0.5));
    this.keys = map.all('K').length;
    this.turning = map.tiles.includes(Tile.beatA) || map.tiles.includes(Tile.beatB);
    for (const { kind, x, y, length } of map.spawns) {
      switch (kind) {
        case '1': case '2': case '3': case '4': {
          const far = kind === '2' || kind === '4', span = far ? 7 : 4;
          const across = kind === '1' || kind === '2';
          this.lifts.push(new Lift(vec(x, y + 1), { kind: 'line', travel: across ? vec(span) : vec(0, span), period: far ? 6.4 : 4.6 }, vec(x, y + 1)));
          break;
        }
        case '5': {
          let until = x;
          while (until + 3 < map.width && !stopsCarriage(map.tile(until + 3, y))) until += 1;
          this.lifts.push(new Lift(vec(x, y + 1), { kind: 'ride', until }, vec(x, y + 1)));
          break;
        }
        case '6':
          for (let k = 0; k < 4; k++) {
            const seat = new Lift(vec(x, y), { kind: 'wheel', hub: vec(x + 0.5, y + 0.5), phase: k / 4 }, vec());
            seat.p = seat.place(0);
            this.lifts.push(seat);
          }
          break;
        case 'R':
          this.ropes.push(new Rope(vec(x + 0.5, y + 0.5), length + 0.5, this.ropes.length % 2 * 0.5));
          break;
      }
    }
    this.ledges = map.ledgeCells.map(() => new Ledge());
    const start = map.first('S');
    this.hero.p = start ? middle(start) : vec(2, map.height);
    this.hero.safe = copy(this.hero.p);
    const marks = map.all('W').map(s => map.tall ? s.y : s.x).sort((a, b) => a - b);
    if (marks.length > 0) this.chase = new Chase(marks[0], marks.length > 1 ? marks[1] : Infinity, map.tall);
    this.populate();
  }

  private populate(): void {
    this.foes = this.nests();
    this.shots = [];
    const throne = this.map.first('P');
    this.boss = throne && new Pavo(vec(throne.x + 0.5, throne.y));
    for (const l of this.ledges) { l.state = 'whole'; l.timer = 0; }
  }

  private nests(): Foe[] {
    return this.map.spawns.flatMap(s => {
      const kind = foeKinds[s.kind];
      return kind ? [new Foe(kind, s.x, s.y)] : [];
    });
  }

  count(kind: Pickup.Kind): number {
    let n = 0;
    for (let i = 0; i < this.taken.length; i++) if (this.taken[i] && this.map.pickups[i].kind === kind) n += 1;
    return n;
  }

  /** The postcard Tom is standing at, if any. */
  get postcard(): number | null {
    const { p } = this.hero;
    const i = this.postcards.findIndex(c => Math.abs(c.x - p.x) < 1.6 && Math.abs(c.y - p.y) < 2.2);
    return i < 0 ? null : i;
  }

  // One step

  step(pad: Pad): void {
    const { hero } = this;
    if (this.events.length > 0) this.events = [];
    this.tick += 1;
    this.moveLifts();
    for (const r of this.ropes) {
      const turns = this.time / r.period + r.phase, swing = 0.74;
      r.angle = swing * wave(turns);
      r.turning = swing * wave(turns + 0.25) * 6.283185307179586 / r.period;
    }
    this.moveLedges();
    if (this.turning) this.takeTurns();

    const press = pad.jump && !hero.heldJump;
    hero.heldJump = pad.jump;
    hero.buffer = press ? Feel.buffer : max(0, hero.buffer - dt);
    hero.shield = max(0, hero.shield - dt);
    hero.grabPause = max(0, hero.grabPause - dt);
    hero.stun = max(0, hero.stun - dt);

    switch (hero.mode) {
      case 'foot': this.onFoot(pad, press); break;
      case 'climb': this.onLadder(pad, press); break;
      case 'rope': this.onRope(pad, press); break;
      case 'swim': this.inWater(pad, press); break;
      case 'lost': this.comeBack(); break;
      case 'won': this.onFoot(idle, false); break;
    }
    moveFoes(this);
    moveShots(this);
    if (this.boss) moveBoss(this, this.boss);
    if (this.chase) this.pursue(this.chase);
    if (hero.playing) this.touch();
  }

  // The ground and what moves in it

  blocks(x: number, y: number): boolean {
    switch (this.map.tile(x, y)) {
      case Tile.ground: case Tile.ice: case Tile.spring: case Tile.timber: return true;
      case Tile.crumble: return this.ledges[this.map.ledge(x, y)].state !== 'gone';
      case Tile.gate: return !this.unlocked;
      case Tile.beatA: case Tile.beatB: return this.whole(x, y);
      default: return false;
    }
  }

  /** Whether one of the blocks that take turns is there now. */
  whole(x: number, y: number): boolean {
    const sun = Math.floor(this.tick / Stage.turn) % 2 === 0;
    return ((this.map.tile(x, y) === Tile.beatA) === sun || this.tick % Stage.turn < Stage.linger) && !this.held.has(y * this.map.width + x);
  }

  private takeTurns(): void {
    const { map } = this, b = this.hero.box;
    const inside = (x: number, y: number) => b.hits(new Box(x, y, x + 1, y + 1));
    if (this.tick % Stage.turn === 0) {
      this.held.clear();
      for (let y = max(0, cell(b.y0)); y <= max(0, cell(b.y1)); y++) for (let x = max(0, cell(b.x0)); x <= max(0, cell(b.x1)); x++) {
        const t = map.tile(x, y);
        if ((t === Tile.beatA || t === Tile.beatB) && inside(x, y)) this.held.add(y * map.width + x);
      }
      this.events.push({ kind: 'turn' });
    } else for (const i of this.held) if (!inside(i % map.width, Math.floor(i / map.width))) this.held.delete(i);
  }

  private moveLifts(): void {
    const { hero } = this;
    for (let i = 0; i < this.lifts.length; i++) {
      const l = this.lifts[i], next = l.place(this.time);
      if (l.way.kind === 'ride') {
        const { until } = l.way;
        const on = hero.lift === i, along = hero.p.x > l.home.x && hero.p.x < until + Lift.width;
        l.idle = on ? 0 : l.idle + dt;
        // It rolls on for a while when Tom hops off. Then it comes to where he waits, or goes home.
        const goal = along ? min(max(hero.p.x - Lift.width / 2, l.home.x), until) : l.home.x, called = l.idle >= Lift.patience;
        if (on && l.speed === 0 && l.p.x < until) this.events.push({ kind: 'depart', p: copy(l.p) });
        const pace = on || (!called && l.p.x > l.home.x) ? Lift.pace : !called || Math.abs(goal - l.p.x) < 0.1 ? 0 : goal < l.p.x ? -9 : 9;
        l.speed = pace === 0 ? 0 : approach(l.speed, pace, 14 * dt);
        // From far away it comes back into the picture at once.
        const x = called ? min(l.p.x, max(hero.p.x, l.home.x) + 17) : l.p.x;
        next.x = min(max(x + l.speed * dt, l.home.x), until);
        if (next.x === l.p.x) l.speed = 0;
      }
      l.moved = minus(next, l.p);
      l.p = next;
    }
  }

  // What comes after him

  private pursue(c: Chase): void {
    const { hero } = this;
    const here = c.upward ? hero.p.y : hero.p.x;
    if (c.on) {
      const gap = here - c.at;
      if (hero.playing) c.at += (c.pace + max(0, gap - c.lead) * 1.6) * dt;
      if (here > c.to) { c.on = false; c.over = true; this.events.push({ kind: 'escaped' }); }
      if (hero.playing && c.on && gap < 0.25) this.lose();
    } else if (!c.over && hero.playing && here > c.from && here < c.to) {
      c.on = true;
      c.at = here - c.start;
      this.events.push({ kind: 'chase' });
    }
  }

  /** After a fall it gives him a new start. */
  private calm(): void {
    const c = this.chase;
    if (!c || c.over) return;
    const here = c.upward ? this.hero.p.y : this.hero.p.x;
    c.on = here > c.from;
    c.at = here - c.lead;
  }

  private moveLedges(): void {
    for (let i = 0; i < this.ledges.length; i++) {
      const l = this.ledges[i];
      if (l.state === 'whole') continue;
      l.timer -= dt;
      if (l.timer > 0) continue;
      const { x, y } = this.map.ledgeCells[i];
      if (l.state === 'shaking') {
        l.state = 'gone';
        l.timer = 3.2;
        this.events.push({ kind: 'crumble', p: vec(x + 0.5, y + 0.5) });
      } else if (!this.hero.box.hits(new Box(x, y, x + 1, y + 1))) {
        l.state = 'whole';
        l.timer = 0;
      }
    }
  }

  // Tom on his feet

  private onFoot(pad: Pad, press: boolean): void {
    const { hero, map } = this;
    const dir = hero.stun > 0 ? 0 : pad.direction, icy = hero.surface === Tile.ice;
    if (hero.stun === 0) {
      const push = hero.grounded
        ? (dir === 0 ? (icy ? Feel.iceBrake : Feel.brake) : (icy ? Feel.iceAccelerate : Feel.accelerate))
        : (dir === 0 ? Feel.airBrake : Feel.airAccelerate);
      hero.v.x = approach(hero.v.x, dir * Feel.run, push * dt);
    }
    if (dir !== 0) hero.facing = dir;
    if (dir * hero.carry < 0) hero.carry = 0;

    if (hero.grabPause === 0 && hero.stun === 0) {
      const column = cell(hero.p.x), offset = Math.abs(hero.p.x - column - 0.5);
      const within = map.tile(column, cell(hero.p.y + 0.5)) === Tile.ladder;
      const below = hero.grounded && map.tile(column, cell(hero.p.y - 0.1)) === Tile.ladder;
      if (offset < 0.45 && ((pad.up && within) || (pad.down && below))) {
        hero.mode = 'climb';
        hero.lift = -1;
        if (pad.down) hero.p.y -= 0.12;
        hero.grounded = false;
        return this.onLadder(pad, false);
      }
    }

    hero.coyote = hero.grounded ? Feel.coyote : max(0, hero.coyote - dt);
    if (hero.buffer > 0 && hero.stun === 0) {
      if (pad.down && hero.grounded && hero.surface === Tile.plank) {
        this.takeAlong();
        hero.p.y -= 0.06;
        hero.grounded = false;
        hero.coyote = 0;
        hero.buffer = 0;
        hero.lift = -1;
      } else if (hero.coyote > 0) {
        this.leap(Feel.jump);
        this.events.push({ kind: 'jump', p: copy(hero.p) });
      } else if (press && hero.airJump && !this.landingSoon) {
        hero.airJump = false;
        this.leap(Feel.airJump);
        this.events.push({ kind: 'airJump', p: copy(hero.p) });
      }
    }

    if (hero.v.y <= 0) hero.rising = false;
    if (hero.rising && !pad.jump && hero.v.y > Feel.cut) { hero.v.y = Feel.cut; hero.rising = false; }
    if (map.tile(cell(hero.p.x), cell(hero.p.y + 0.5)) === Tile.wind) {
      hero.v.y = approach(hero.v.y, Feel.updraft, Feel.updraftForce * dt);
      hero.airJump = true;
    } else {
      const hang = pad.jump && Math.abs(hero.v.y) < 1.6 ? 0.55 : 1;
      hero.v.y = max(hero.v.y - (hero.v.y > 0 ? Feel.rise : Feel.fall) * hang * dt, -Feel.terminal);
    }
    this.travel();

    if (map.tile(cell(hero.p.x), cell(hero.p.y + 0.65)) === Tile.water) {
      hero.mode = 'swim';
      hero.grounded = false;
      hero.lift = -1;
      hero.carry = 0;
      if (hero.v.y < -3) this.events.push({ kind: 'splash', p: copy(hero.p), v: -hero.v.y });
      hero.v.x *= 0.6;
      hero.v.y = max(hero.v.y * 0.45, -7);
    } else if (!hero.grounded && hero.grabPause === 0 && hero.stun === 0) this.grabRope();
  }

  /** Falling, with ground close enough below that a press of jump should wait for it. */
  private get landingSoon(): boolean {
    const { p, v } = this.hero;
    if (v.y >= 0) return false;
    const x = cell(p.x);
    for (const depth of [0.2, 0.45]) {
      const y = cell(p.y - depth);
      if (this.blocks(x, y) || (this.map.tile(x, y) === Tile.plank && y + 1 <= p.y)) return true;
    }
    return false;
  }

  /** Leaving a moving lift, Tom keeps its speed until he lands. */
  private takeAlong(): void { if (this.hero.lift >= 0) this.hero.carry = this.lifts[this.hero.lift].moved.x / dt; }

  private leap(speed: number): void {
    const { hero } = this;
    this.takeAlong();
    hero.v.y = speed;
    hero.rising = true;
    hero.grounded = false;
    hero.coyote = 0;
    hero.buffer = 0;
    hero.lift = -1;
  }

  /** Moves Tom by his speed, first sideways and then up or down, stopping at whatever is solid. */
  private travel(): void {
    const { hero } = this;
    this.slide(hero.lift >= 0 ? this.lifts[hero.lift].moved.x : hero.carry * dt);
    this.slide(hero.v.x * dt);

    const wasGrounded = hero.grounded, impact = -hero.v.y, feet = hero.p.y;
    hero.grounded = false;
    if (hero.lift >= 0) {
      const lift = this.lifts[hero.lift];
      if (hero.v.y <= 0 && hero.p.x > lift.p.x - 0.25 && hero.p.x < lift.p.x + Lift.width + 0.25) {
        hero.p.y = lift.p.y;
        this.stand(Tile.plank);
      } else { this.takeAlong(); hero.lift = -1; }
    }
    if (hero.lift < 0) {
      hero.p.y += hero.v.y * dt;
      if (hero.v.y > 0) this.bumpHead();
      else this.findFloor(feet);
    }
    if (hero.grounded && !wasGrounded && impact > 4) this.events.push({ kind: 'land', p: copy(hero.p), v: impact });
    if (hero.grounded) this.rememberSafeGround();
    if (hero.p.y < -2) this.lose();
  }

  private slide(dx: number): void {
    if (dx === 0) return;
    const { hero } = this;
    hero.p.x += dx;
    const half = Feel.width / 2, side = dx > 0 ? 1 : -1;
    const column = cell(hero.p.x + side * half), top = cell(hero.p.y + Feel.height - 0.02);
    for (let y = cell(hero.p.y + 0.02); y <= top; y++) if (this.blocks(column, y)) {
      hero.p.x = dx > 0 ? column - half - 0.001 : column + 1 + half + 0.001;
      hero.v.x = 0;
      hero.carry = 0;
      return;
    }
  }

  private bumpHead(): void {
    const { hero } = this;
    const half = Feel.width / 2 - 0.02, y = cell(hero.p.y + Feel.height);
    const left = this.blocks(cell(hero.p.x - half), y), right = this.blocks(cell(hero.p.x + half), y);
    if (!left && !right) return;
    // Clip only a corner and Tom slips past it.
    if (left !== right && hero.v.y > 3) {
      const edge = left ? cell(hero.p.x - half) + 1 : cell(hero.p.x + half);
      const overlap = left ? edge - (hero.p.x - half) : (hero.p.x + half) - edge;
      if (overlap < 0.24) { hero.p.x += (left ? overlap : -overlap) * 1.02; return; }
    }
    hero.p.y = y - Feel.height - 0.001;
    hero.v.y = 0;
  }

  private findFloor(feet: number): void {
    const { hero, map } = this;
    const half = Feel.width / 2 - 0.02;
    const last = cell(hero.p.x + half), y = cell(hero.p.y), top = y + 1;
    let found: Tile | null = null;
    for (let x = cell(hero.p.x - half); x <= last; x++) {
      const t = map.tile(x, y);
      if (this.blocks(x, y)) {
        if (t === Tile.spring) {
          hero.p.y = top;
          this.leap(Feel.spring);
          hero.rising = false;
          hero.airJump = true;
          this.events.push({ kind: 'spring', p: vec(x + 0.5, top) });
          return;
        }
        // The tile under his middle decides how the ground feels.
        if (found === null || x === cell(hero.p.x)) found = t;
        if (t === Tile.crumble) this.crack(x, y);
      } else if (feet >= top - 0.001 && (t === Tile.plank || (t === Tile.ladder && map.tile(x, y + 1) !== Tile.ladder))) {
        found ??= Tile.plank;
      }
    }
    if (found !== null) {
      hero.p.y = top;
      this.stand(found === Tile.crumble ? (map.icy ? Tile.ice : Tile.ground) : found);
      return;
    }
    for (let i = 0; i < this.lifts.length; i++) {
      const { p, moved } = this.lifts[i];
      if (hero.p.x > p.x - 0.25 && hero.p.x < p.x + Lift.width + 0.25 && feet >= p.y - moved.y - 0.03 && hero.p.y <= p.y + 0.001) {
        hero.p.y = p.y;
        hero.lift = i;
        this.stand(Tile.plank);
        return;
      }
    }
  }

  private stand(surface: Tile): void {
    const { hero } = this;
    hero.v.y = 0;
    hero.carry = 0;
    hero.grounded = true;
    hero.airJump = true;
    hero.surface = surface;
  }

  private crack(x: number, y: number): void {
    const { map, ledges } = this;
    if (ledges[map.ledge(x, y)].state !== 'whole') return;
    // Neighbours in the same slab go together.
    for (const step of [-1, 1]) {
      for (let j = step > 0 ? x : x - 1; map.tile(j, y) === Tile.crumble; j += step) {
        const l = ledges[map.ledge(j, y)];
        if (l.state === 'whole') { l.state = 'shaking'; l.timer = 0.55; }
      }
    }
    this.events.push({ kind: 'crack', p: vec(x + 0.5, y + 1) });
  }

  private rememberSafeGround(): void {
    const { hero, map } = this;
    if (hero.lift >= 0) return;
    const y = cell(hero.p.y - 0.1), last = cell(hero.p.x + 1);
    for (let x = cell(hero.p.x - 1); x <= last; x++) {
      const t = map.tile(x, y), above = map.tile(x, y + 1);
      if (t !== Tile.ground && t !== Tile.ice && t !== Tile.plank && t !== Tile.timber) return;
      if (above === Tile.spikes || above === Tile.lava) return;
    }
    hero.safe = copy(hero.p);
  }

  // Ladders, ropes and water

  private onLadder(pad: Pad, press: boolean): void {
    const { hero, map } = this;
    const x = cell(hero.p.x);
    hero.v = vec();
    hero.airJump = true;
    hero.p.x = approach(hero.p.x, x + 0.5, 7 * dt);
    if (press) {
      hero.mode = 'foot';
      hero.grabPause = 0.22;
      hero.v.x = pad.direction * Feel.run * 0.85;
      if (pad.direction !== 0) hero.facing = pad.direction;
      if (pad.down) { hero.buffer = 0; return; }
      this.leap(13);
      this.events.push({ kind: 'jump', p: copy(hero.p) });
      return;
    }
    const dir = (pad.up ? 1 : 0) - (pad.down ? 1 : 0);
    if (dir === 0) return;
    const y = hero.p.y + dir * Feel.climb * dt;
    if (dir > 0) {
      if (map.tile(x, cell(y + 0.02)) !== Tile.ladder) {      // his feet are past the last rung
        hero.p.y = cell(y + 0.02);
        hero.mode = 'foot';
        this.stand(Tile.plank);
      } else if (!this.blocks(x, cell(y + Feel.height))) hero.p.y = y;
    } else if (this.blocks(x, cell(y))) {
      hero.p.y = cell(y) + 1;
      hero.mode = 'foot';
      this.stand(Tile.ground);
    } else {
      hero.p.y = y;
      if (map.tile(x, cell(y + 0.9)) !== Tile.ladder) { hero.mode = 'foot'; hero.grabPause = 0.2; }
    }
  }

  private grabRope(): void {
    const { hero } = this, hands = plus(hero.p, vec(0, Feel.reach));
    for (let i = 0; i < this.ropes.length; i++) {
      const r = this.ropes[i], away = minus(hands, r.anchor);
      if (Math.abs(away.x) >= r.length || away.y >= 0) continue;
      const turns = r.angle / 6.283185307179586, along = vec(wave(turns), -wave(turns + 0.25));
      const grip = away.x * along.x + away.y * along.y, aside = away.x * along.y - away.y * along.x;
      if (Math.abs(aside) >= 0.45 || grip <= 1 || grip >= r.length + 0.35) continue;
      hero.mode = 'rope';
      hero.rope = i;
      hero.lift = -1;
      hero.carry = 0;
      hero.grip = min(grip, r.length);
      hero.airJump = true;
      this.events.push({ kind: 'grab', p: hands });
      return;
    }
  }

  private onRope(pad: Pad, press: boolean): void {
    const { hero } = this;
    const r = this.ropes[hero.rope];
    hero.grip = min(max(hero.grip + ((pad.down ? 1 : 0) - (pad.up ? 1 : 0)) * Feel.ropeClimb * dt, 1.2), r.length);
    hero.p = r.point(hero.grip);
    hero.p.y -= Feel.reach;
    hero.v = r.speed(hero.grip);
    if (pad.direction !== 0) hero.facing = pad.direction;
    const b = hero.box;
    const walled = this.blocks(cell(b.x0), cell(b.y0 + 0.1)) || this.blocks(cell(b.x1), cell(b.y0 + 0.1))
      || this.blocks(cell(b.x0), cell(b.y1)) || this.blocks(cell(b.x1), cell(b.y1));
    if (!press && !walled) return;
    hero.mode = 'foot';
    hero.rope = -1;
    hero.grabPause = 0.4;
    if (press) {
      this.leap(Feel.ropeUp + max(0, hero.v.y) * 0.5);
      hero.v.x = min(max(hero.v.x * 1.1 + pad.direction * Feel.ropeAcross, -11), 11);
      this.events.push({ kind: 'release', p: copy(hero.p) });
    } else hero.v = vec();
  }

  private inWater(pad: Pad, press: boolean): void {
    const { hero, map } = this;
    const dir = hero.stun > 0 ? 0 : pad.direction;
    hero.airJump = true;
    hero.v.x = approach(hero.v.x, dir * Feel.swim, Feel.swimForce * (dir === 0 ? 0.45 : 1) * dt);
    if (dir !== 0) hero.facing = dir;
    const surface = map.tile(cell(hero.p.x), cell(hero.p.y + 1.1)) !== Tile.water;
    if (surface && hero.buffer > 0) {
      hero.mode = 'foot';
      this.leap(Feel.leap);
      this.events.push({ kind: 'splash', p: vec(hero.p.x, hero.p.y + 0.6), v: 6 });
    } else if (press) {
      hero.v.y = max(hero.v.y, Feel.stroke);
      this.events.push({ kind: 'stroke', p: copy(hero.p) });
    } else if (pad.up !== pad.down) {
      hero.v.y = approach(hero.v.y, pad.up ? Feel.swim : -Feel.swim, Feel.swimForce * dt);
    } else if (surface) {
      // Float with his head out.
      const line = cell(hero.p.y + 1.1);
      hero.v.y = approach(hero.v.y, (line - 0.92 - hero.p.y) * 7, Feel.swimForce * dt);
    } else {
      hero.v.y = approach(hero.v.y, -Feel.sink, 13 * dt);
    }
    if (surface && hero.mode === 'swim') hero.v.y = min(hero.v.y, 2);
    this.travel();
    hero.coyote = 0;

    hero.underwater = map.tile(cell(hero.p.x), cell(hero.p.y + 1.1)) === Tile.water;
    if (hero.underwater) {
      hero.air -= dt / Feel.breath;
      if (hero.air <= 0) {
        hero.air = 0.12;
        hero.shield = 0;
        this.hurt(hero.p.x + hero.facing);
      }
    } else hero.air = min(1, hero.air + dt * 1.6);
    if (hero.mode === 'swim' && map.tile(cell(hero.p.x), cell(hero.p.y + 0.65)) !== Tile.water) {
      hero.mode = 'foot';
      hero.underwater = false;
    }
    if (hero.mode !== 'swim') { hero.air = 1; hero.underwater = false; }
  }

  // Getting hurt and coming back

  /** Takes a heart unless Tom is still blinking from the last one. */
  hurt(from: number): boolean {
    const { hero } = this;
    if (!hero.playing || hero.shield !== 0) return false;
    hero.hearts -= 1;
    this.events.push({ kind: 'hurt', p: copy(hero.p) });
    hero.shield = Feel.shield;
    if (hero.mode === 'climb' || hero.mode === 'rope') { hero.mode = 'foot'; hero.rope = -1; hero.grabPause = 0.4; }
    hero.v = vec(hero.p.x < from ? -6.5 : 6.5, hero.mode === 'swim' ? 2.5 : 9.5);
    hero.stun = 0.28;
    hero.rising = false;
    hero.grounded = false;
    hero.lift = -1;
    hero.carry = 0;
    hero.coyote = 0;
    if (hero.hearts <= 0) this.vanish(true);
    return true;
  }

  /** Fell into a pit or the lava: a heart gone, then back to where he last stood safely. */
  private lose(): void {
    const { hero } = this;
    if (!hero.playing) return;
    hero.hearts -= 1;
    this.vanish(hero.hearts <= 0);
  }

  private vanish(fainted: boolean): void {
    const { hero } = this;
    hero.mode = 'lost';
    hero.fainted = fainted;
    hero.timer = fainted ? 1.3 : 0.75;
    hero.rope = -1;
    hero.lift = -1;
    hero.carry = 0;
    hero.v = vec();
    this.events.push({ kind: 'lost', p: copy(hero.p) });
  }

  private comeBack(): void {
    const { hero } = this;
    hero.timer -= dt;
    if (hero.timer > 0) return;
    if (hero.fainted) {
      hero.hearts = Feel.hearts;
      const start = this.map.first('S');
      if (this.flag >= 0) hero.safe = copy(this.flags[this.flag]);
      else if (start) hero.safe = vec(start.x + 0.5, start.y);
      this.populate();
    } else {
      // Whoever he bounced on may be the only way across.
      this.nests().forEach((foe, i) => { if (this.foes[i].state === 'gone' && Math.abs(foe.p.x - hero.safe.x) < 30) this.foes[i] = foe; });
    }
    hero.p = copy(hero.safe);
    hero.v = vec();
    hero.mode = 'foot';
    hero.fainted = false;
    hero.shield = Feel.shield;
    hero.air = 1;
    hero.airJump = true;
    hero.stun = 0;
    for (const l of this.lifts) l.idle = Lift.patience;
    this.calm();
    this.events.push({ kind: 'respawn', p: copy(hero.p) });
  }

  // Everything Tom can touch

  private touch(): void {
    const { hero, map } = this;
    const box = hero.box;
    const top = cell(box.y1 - 0.1), last = cell(box.x1 - 0.08);
    for (let y = cell(box.y0 + 0.08); y <= top; y++) {
      for (let x = cell(box.x0 + 0.08); x <= last; x++) {
        const t = map.tile(x, y);
        if (t === Tile.lava && box.y0 < y + 0.7) return this.lose();
        const spiky = t === Tile.spikes ? new Box(x + 0.12, y, x + 0.88, y + 0.5)
          : t === Tile.fangs ? new Box(x + 0.2, y + 0.45, x + 0.8, y + 1) : null;
        if (spiky && box.hits(spiky)) this.hurt(x + 0.5);
      }
    }
    for (let i = 0; i < this.taken.length; i++) {
      if (this.taken[i]) continue;
      const { kind, p } = map.pickups[i];
      if (Math.abs(p.x - hero.p.x) >= 0.75 || Math.abs(p.y - (hero.p.y + 0.65)) >= 0.95) continue;
      if (kind === 'heart') {
        if (hero.hearts === Feel.hearts) continue;
        hero.hearts += 1;
      }
      this.events.push({ kind, p });
      this.taken[i] = true;
      if (kind === 'key' && this.count('key') === this.keys) { this.unlocked = true; this.events.push({ kind: 'gates' }); }
    }
    for (let i = this.flag + 1; i < this.flags.length; i++) {
      const p = this.flags[i];
      if (Math.abs(p.x - hero.p.x) >= 0.8 || Math.abs(p.y - hero.p.y) >= 1.5) continue;
      this.flag = i;
      this.events.push({ kind: 'flag', p });
    }
    if (hero.mode === 'swim' && hero.air < 0.97) {
      if (this.bubbles.some(b => Math.abs(b.x - hero.p.x) < 0.9 && hero.p.y > b.y - 1 && hero.p.y < b.y + 3)) {
        hero.air = 1;
        this.events.push({ kind: 'breath', p: copy(hero.p) });
      }
    }
    for (const f of this.foes) if (hero.playing) this.meet(f);
    if (hero.playing && this.exit && box.hits(Box.on(this.exit.x, this.exit.y, 1.5, 2))) {
      hero.mode = 'won';
      hero.shield = 0;
      this.events.push({ kind: 'won', p: this.exit });
    }
  }

  private meet(f: Foe): void {
    const { hero } = this;
    if (Math.abs(f.p.x - hero.p.x) >= 2 || f.state === 'gone' || f.state === 'hidden' || !hero.box.hits(f.box)) return;
    const above = hero.p.y > f.p.y + f.height - 0.42 && hero.v.y < f.v.y + 1 && hero.mode === 'foot' && !hero.grounded;
    if (!f.stompable || !above) {
      if (f.harmful) this.hurt(f.p.x);
      return;
    }
    if (f.kind === 'roller') {
      this.bounce(Feel.armadillo);
      f.state = 'dazed';
      f.timer = 1.2;
    } else {
      this.bounce(hero.heldJump ? Feel.stompHeld : Feel.stomp);
      hero.rising = hero.heldJump;
      f.hits -= 1;
      if (f.hits <= 0) f.state = 'gone';
      else { f.state = 'dazed'; f.timer = 1.6; }
    }
    this.events.push({ kind: 'stomp', p: vec(f.p.x, f.p.y + f.height) });
  }

  bounce(speed: number): void {
    const { hero } = this;
    hero.v.y = speed;
    hero.rising = false;
    hero.grounded = false;
    hero.airJump = true;
    hero.coyote = 0;
    hero.buffer = 0;
  }
}

const stopsCarriage = (t: Tile): boolean =>
  t === Tile.ground || t === Tile.ice || t === Tile.plank || t === Tile.gate || t === Tile.timber;
