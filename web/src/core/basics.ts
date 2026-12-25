// Small shared pieces of the simulation. This folder is TomVoyage/Core once more, line by line, and plays the same to
// the last bit; web/test/rules.ts proves it. A change of the rules has to be made in both.

/** One step of the simulation. The game always advances in these, whatever the screen's refresh rate. */
export const dt = 1 / 120;

export interface Vec { x: number; y: number }

export const vec = (x = 0, y = 0): Vec => ({ x, y });
export const copy = (a: Vec): Vec => ({ x: a.x, y: a.y });
export const plus = (a: Vec, b: Vec): Vec => ({ x: a.x + b.x, y: a.y + b.y });
export const minus = (a: Vec, b: Vec): Vec => ({ x: a.x - b.x, y: a.y - b.y });
export const times = (a: Vec, k: number): Vec => ({ x: a.x * k, y: a.y * k });
export const length = (a: Vec): number => Math.sqrt(a.x * a.x + a.y * a.y);

/** Swift's own. Math.min and Math.max treat a negative zero differently. */
export const min = (a: number, b: number): number => b < a ? b : a;
export const max = (a: number, b: number): number => b >= a ? b : a;

/** An upright rectangle, in tiles, with y pointing up. */
export class Box {
  constructor(public x0: number, public y0: number, public x1: number, public y1: number) {}

  /** Box(center:bottom:width:height:) */
  static on(center: number, bottom: number, width: number, height: number): Box {
    return new Box(center - width / 2, bottom, center + width / 2, bottom + height);
  }

  hits(o: Box): boolean { return this.x0 < o.x1 && this.x1 > o.x0 && this.y0 < o.y1 && this.y1 > o.y0; }
}

/** The column or row a coordinate falls in. */
export const cell = (v: number): number => Math.floor(v) | 0;

export const approach = (v: number, target: number, step: number): number =>
  v < target ? min(v + step, target) : max(v - step, target);

/** The sine of a number of whole turns. Plain arithmetic, so every device agrees to the last bit. */
export function wave(turns: number): number {
  let t = turns - Math.round(turns);       // Swift rounds -0.5 the other way, but the sine is 0 either way
  if (t > 0.25) t = 0.5 - t;
  else if (t < -0.25) t = -0.5 - t;
  const x = t * 6.283185307179586, q = x * x;
  return x * (1 + q * (-1 / 6 + q * (1 / 120 + q * (-1 / 5040 + q / 362880))));
}

/** What the player holds down. */
export class Pad {
  left: boolean;
  right: boolean;
  up: boolean;
  down: boolean;
  jump: boolean;

  constructor(held: { left?: boolean; right?: boolean; up?: boolean; down?: boolean; jump?: boolean } = {}) {
    this.left = held.left ?? false;
    this.right = held.right ?? false;
    this.up = held.up ?? false;
    this.down = held.down ?? false;
    this.jump = held.jump ?? false;
  }

  static fromBits(n: number): Pad {
    return new Pad({ left: (n & 1) !== 0, right: (n & 2) !== 0, up: (n & 4) !== 0, down: (n & 8) !== 0, jump: (n & 16) !== 0 });
  }

  get bits(): number { return (this.left ? 1 : 0) | (this.right ? 2 : 0) | (this.up ? 4 : 0) | (this.down ? 8 : 0) | (this.jump ? 16 : 0); }
  get direction(): number { return (this.right ? 1 : 0) - (this.left ? 1 : 0); }

  or(other: Pad): Pad { return Pad.fromBits(this.bits | other.bits); }
}

/** A seeded random generator, so scenery and grain come out the same every time. */
export class Dice {
  private state: bigint;
  constructor(seed: number) { this.state = BigInt.asUintN(64, BigInt(seed) * 0x9E3779B97F4A7C15n + 0x1234567n); }

  next(): bigint {
    this.state = BigInt.asUintN(64, this.state + 0x9E3779B97F4A7C15n);
    let z = this.state;
    z = BigInt.asUintN(64, (z ^ (z >> 30n)) * 0xBF58476D1CE4E5B9n);
    z = BigInt.asUintN(64, (z ^ (z >> 27n)) * 0x94D049BB133111EBn);
    return z ^ (z >> 31n);
  }

  /** 0 up to 1, or a up to b */
  roll(a = 0, b = 1): number { return a + (b - a) * (Number(this.next() >> 11n) / 9007199254740992); }
  pick(n: number): number { return Number(this.next() % BigInt(n)); }
}
