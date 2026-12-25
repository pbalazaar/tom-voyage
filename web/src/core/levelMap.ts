import { vec, type Vec } from './basics';

/** The legend of the drawings is at the top of TomVoyage/Core/LevelMap.swift. */
export const Tile = {
  air: 0, ground: 1, ice: 2, plank: 3, ladder: 4, water: 5, lava: 6, spikes: 7, fangs: 8, wind: 9, crumble: 10,
  spring: 11, veil: 12, gate: 13, beatA: 14, beatB: 15, timber: 16,
} as const;
export type Tile = (typeof Tile)[keyof typeof Tile];

/** The characters Tools/WebRules writes for them, in the same order. */
const marks = '.#=-H~L^VwcM%DABT';

export interface Spawn {
  kind: string;
  x: number;
  y: number;
  /** Rope length in tiles, otherwise 0. */
  length: number;
}

/** Something Tom can collect. */
export interface Pickup { kind: Pickup.Kind; p: Vec }
export namespace Pickup {
  export type Kind = 'coin' | 'star' | 'heart' | 'key';
}
const pickupKinds: Record<string, Pickup.Kind | undefined> = { 'o': 'coin', '*': 'star', '+': 'heart', 'K': 'key' };

/** A level as Tools/WebRules writes it: a character per tile, and the spawns as in "S3,1 R20,9,5", from left to right. */
export interface Drawing { width: number; height: number; tall: boolean; icy: boolean; tiles: string; spawns: string }

export class LevelMap {
  readonly width: number;
  readonly height: number;
  /** Made for climbing rather than running. */
  readonly tall: boolean;
  /** Row by row from the bottom. */
  readonly tiles: Uint8Array;
  readonly spawns: Spawn[];
  readonly pickups: Pickup[] = [];
  /** Crumbling ledges here are thin ice, so they are slippery too. */
  readonly icy: boolean;
  private readonly ledges: Int32Array;
  readonly ledgeCells: { x: number; y: number }[] = [];
  /** Gates, by their lowest tile. */
  readonly gates: { x: number; y: number; high: number }[] = [];

  constructor(d: Drawing) {
    const { width, height } = d;
    this.width = width;
    this.height = height;
    this.tall = d.tall;
    this.icy = d.icy;
    this.tiles = new Uint8Array(width * height);
    this.ledges = new Int32Array(width * height).fill(-1);
    for (let i = 0; i < this.tiles.length; i++) {
      this.tiles[i] = marks.indexOf(d.tiles[i]);
      if (this.tiles[i] !== Tile.crumble) continue;
      this.ledges[i] = this.ledgeCells.length;
      this.ledgeCells.push({ x: i % width, y: Math.floor(i / width) });
    }
    this.spawns = d.spawns.split(' ').map(s => {
      const [x, y, length = 0] = s.slice(1).split(',').map(Number);
      return { kind: s[0], x, y, length };
    });
    for (let x = 0; x < width; x++) for (let y = 0; y < height; y++) {
      if (this.tiles[y * width + x] !== Tile.gate) continue;
      const last = this.gates.at(-1);
      if (last && last.x === x && last.y + last.high === y) last.high += 1;
      else this.gates.push({ x, y, high: 1 });
    }
    for (const s of this.spawns) {
      const kind = pickupKinds[s.kind];
      if (kind) this.pickups.push({ kind, p: vec(s.x + 0.5, s.y + 0.5) });
    }
  }

  /** Which crumbling ledge fills a tile. */
  ledge(x: number, y: number): number { return this.ledges[y * this.width + x]; }

  /** The sides of a level are walls; above and below it there is only air. */
  tile(x: number, y: number): Tile {
    if (x < 0 || x >= this.width) return Tile.ground;
    if (y < 0) return this.tiles[x] === Tile.water ? Tile.ground : Tile.air;     // the sea has a bed
    if (y >= this.height) return Tile.air;
    return this.tiles[y * this.width + x] as Tile;
  }

  first(kind: string): Spawn | null { return this.spawns.find(s => s.kind === kind) ?? null; }
  all(kind: string): Spawn[] { return this.spawns.filter(s => s.kind === kind); }
}
