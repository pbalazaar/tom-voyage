import { type StageEvent, approach, cell, type Foe, minus, Pad, plus, Stage, Tile, type Vec, vec } from '../core';
import { type Action, call, eased, fadeIn, fadeOut, fadeTo, forever, frames, gone, group, into, late, moveBy, moveTo, out, scaleTo, scaleXTo, scaleYTo, sequence, sway, turnBy, turnTo, wait } from '../engine/actions';
import { calm, controls, type Key } from '../engine/controls';
import { director } from '../engine/director';
import { d, ink, type Ink, inkOf, mixed, night, tone, type Tone } from '../engine/ink';
import { area, Label, Node, Sprite, sprite } from '../engine/node';
import { ahead, find, keep, pack, type Pack, rest, rush, slice, whole } from '../engine/pictures';
import { Scene } from '../engine/scene';
import { bump, type Effect, sound } from '../engine/sound';
import { icon, PosterButton, settings } from '../engine/widgets';
import { type Level, levels, type Realm } from '../levels';
import { progress } from '../progress';
import { text } from '../text';
import { GalleryScene } from './gallery';
import { HeroNode } from './hero';
import { HUD } from './hud';
import { Machines, sliding } from './machines';
import { Passport, Ticket } from './papers';
import { StoryScene } from './story';

const t = 64, crest = 256, wide = 1920;

/** The colours and the landscape of a place. */
interface Scenery { strips: { width: number; height: number; depth: number; low: number; under: number[] }[]; dust: number[][]; crumble: number[][]; water: number[]; frame: number[] }
/** What was painted for one level: ground in blocks of 8 by 12 tiles, walls that hide something, and where plants and houses stand. */
interface Land { blocks: number[][]; veils: { at: number[]; tiles: number[] }[]; decor: number[][] }

const block = { wide: 8, high: 12 };

/** Which creature is behind a kind depends on the land. */
function skin(kind: Foe['kind'], realm: Realm): string {
  switch (kind) {
    case 'walker': return ({ coral: 'crab', ember: 'beetle', mist: 'snail', hush: 'vole' } as Partial<Record<Realm, string>>)[realm] ?? 'scarab';
    case 'flyer': return ({ coral: 'gull', mist: 'hornet', hush: 'owl' } as Partial<Record<Realm, string>>)[realm] ?? 'vulture';
    case 'bobber': return realm === 'mist' ? 'hornet' : 'owl';
    case 'roller': return 'armadillo';
    case 'hopper': return realm === 'hush' ? 'hare' : 'toad';
    case 'prickly': return 'porcupine';
    case 'spitter': return 'cobra';
    case 'tumbler': return realm === 'hush' ? 'snowball' : 'boulder';
    default: return kind;
  }
}
/** The packs a level needs, the most important first. */
function packs({ id, realm, mood, map }: Level): string[] {
  const skins = new Set(new Stage(map).foes.map(f => skin(f.kind, realm)));
  if (mood === 'cave') skins.add('wisp');       // the torches
  if (realm === 'palace') skins.add('pavo');
  return ['base', `level-${id}`, `scene-${realm}-${mood}`, ...(realm === 'palace' ? [] : [`land-${realm}`]), ...[...skins].map(s => `foe-${s}`)];
}
/** Sends for everything a level needs, because somebody is likely to go there. */
export function soon(level: Level) { for (const name of [`ticket-${level.id}.webp`, ...packs(level)]) ahead(name); }

const sways = (level: Level, kind: number) => kind < 2 && level.mood !== 'cave' && level.realm !== 'palace' && level.realm !== 'ember';
const mod = (a: number, n: number) => ((a % n) + n) % n;
const any = (a: number, b: number) => a + Math.random() * (b - a);

/** For tests: the buttons for a level, one entry for each step. */
export const rehearsal: { run: (level: number) => Uint8Array | null; ended: (scene: PlayScene) => void } = { run: () => null, ended: () => {} };

/** A level on the screen. The rules live in Stage; this only shows what happens there. */
export class PlayScene extends Scene {
  stage: Stage;
  private phase: 'card' | 'playing' | 'paused' | 'over' = 'card';

  private back = new Node(); private front = new Node();
  land = new Node();
  private strips: { node: Node; depth: number; low: number }[] = [];
  private blocks: { i: number; j: number; node: Sprite }[] = [];
  private hero!: HeroNode;
  private foes = new Map<number, Sprite>();
  private shots: Sprite[] = [];
  private ropes: Sprite[] = []; private ledges: Sprite[] = []; private flags: Sprite[] = [];
  private pickups = new Map<number, Sprite>();
  private springs = new Map<string, Sprite>();
  private veils: { node: Sprite; tiles: Set<number> }[] = [];
  private exit: Sprite | null = null;
  private pavo: Sprite | null = null; private fan: Sprite | null = null;
  private machines: Machines | null = null;
  private hud: HUD | null = null;
  place!: { dust: Tone; crumble: Tone; water: Ink; frame: Ink };

  camera = { x: 0, y: 0 }; shake = 0; clock = 0;
  private ahead = 0; private owed = 0; private slow = 0;
  played = 0;
  private readonly recorded: Uint8Array | null;
  private loaded: { scene: Pack<Scenery>; own: Pack<Land> } | null = null;
  private arrived: { stars: boolean[]; coins: number; time: number } | null = null;
  /** Thumbs that were already down when the ticket went away. */
  private readonly early = new Map<number, [number, number]>();

  constructor(readonly level: Level) {
    super();
    this.stage = new Stage(level.map);
    this.recorded = rehearsal.run(level.id);
  }

  // MARK: Curtain up

  build() {
    const { level } = this, was = this.phase;
    [this.back, this.land, this.front] = [new Node(), new Node(), new Node()];
    [this.strips, this.blocks, this.shots, this.ropes, this.ledges, this.flags, this.veils] = [[], [], [], [], [], [], []];
    this.foes.clear(); this.pickups.clear(); this.springs.clear();
    [this.exit, this.pavo, this.fan, this.machines, this.hud] = [null, null, null, null, null];
    this.add(this.back).z = -100;
    this.add(this.land);
    this.add(this.front).z = 500;

    if (this.loaded) {
      // Only the window has changed.
      this.furnish();
      if (was === 'paused') { this.phase = 'playing'; this.pauseGame(); }
      if (this.arrived) { this.stop(); this.hud!.leave(); this.clearButtons(); this.results(); }
      return;
    }
    const card = this.add(new Ticket(level, this.w, this.h)), sky = this.sky, all = packs(level), [base, own, scene, ...others] = all;
    card.z = 900;
    rush(true);
    // The slow work happens behind the ticket, once that is there.
    const first = this.aim(), load = async () => {
      // Whatever belongs to other places goes first: two levels at once are a lot for a phone.
      await this.onStage();
      keep(['start', 'wall', ...all]);
      rest('wall');
      await Promise.all([
        pack(base).then(p => p.want(key => level.dark || key !== 'lantern')),
        ...others.map(name => pack(name).then(p => p.want())),
        pack(scene).then(p => p.want(key => key === sky || key.startsWith('strip'))),
        pack<Land>(own).then(p => {
          // Of the ground only what shows first.
          const ground = new Set(p.data.blocks.map(b => b[2])), near = new Set(p.data.blocks.filter(b => this.near(b[0], b[1], first, 3, 3)).map(b => b[2]));
          return Promise.all(p.sheets.filter((_, i) => !ground.has(i) || near.has(i)).map(s => s.want()));
        }),
      ]);
    };
    this.when([card.shown.then(load), new Promise(done => setTimeout(done, this.recorded ? 100 : 1500))], async () => {
      this.loaded = { scene: await pack<Scenery>(scene), own: await pack<Land>(own) };
      this.furnish();
      card.run(sequence(wait(0.35), fadeOut(0.3), call(() => card.letGo()), gone));
      this.phase = 'playing';
      for (const [id, [x, y]] of this.early) this.hud!.press(id, x, y);
      this.early.clear();
      sound.music(level.realm, level.mood);
      setTimeout(() => rush(false), 700);
    }, { patience: 2.6, x: this.w - 90, y: 90 });
  }

  private gone = false;
  override left() { this.gone = true; }
  /** Goes on once the scene before has left the screen, and never if this one is not going to be seen. */
  private onStage(): Promise<void> {
    return new Promise(done => {
      const look = () => { if (director.scene === this) done(); else if (!this.gone) setTimeout(look, 30); };
      look();
    });
  }

  /** The sky is painted for the widest and for the tallest window. */
  private get sky() { return this.h < 804 ? 'sky wide' : 'sky tall'; }

  private furnish() {
    const { level, stage, land, sky } = this, { scene, own } = this.loaded!, map = level.map, realm = level.realm, c = scene.data;
    this.place = { dust: { dark: inkOf(c.dust[0]), light: inkOf(c.dust[1]) }, crumble: { dark: inkOf(c.crumble[0]), light: inkOf(c.crumble[1]) }, water: inkOf(c.water), frame: inkOf(c.frame) };

    // The sun stays where it belongs, and the horizon at 300.
    const heaven = new Sprite(scene.pictures.get(sky)).anchor(0, 0);
    heaven.z = -90;
    if (sky === 'sky wide') {
      const k = (this.h - 300) / 420;
      heaven.scale(k).at(0.7 * (this.w - heaven.w * k), 300 - 300 * k, -90);
    }
    this.back.add(heaven);
    c.strips.forEach((s, i) => {
      const node = new Node(), picture = scene.pictures.get(`strip ${i}`);
      for (let k = 0; k <= Math.trunc(this.w / wide) + 1; k++) node.add(new Sprite(picture).size(s.width + 0.6, s.height).anchor(0, 0).at(k * wide, 0));
      node.add(area(inkOf(s.under), wide * 3, 1400).anchor(0, 1).at(0, 1));
      node.z = -80 + i * 5;
      this.back.add(node);
      this.strips.push({ node, depth: s.depth, low: s.low });
    });

    for (const [i, j, sheet, x, y, w, h] of own.data.blocks) this.blocks.push({ i, j, node: land.add(new Sprite(whole(own.sheets[sheet])).size(w, h).anchor(0, 0).at(x, y, (i + j) % 2 * 0.01)) });
    for (const [kind, x, y] of own.data.decor) {
      const s = land.add(sprite(`decor ${realm} ${level.mood} ${kind}`, [165, 14]).at(x, y - 2, -20));
      if (sways(level, kind)) { const time = 1.7 + x / 97 % 1; s.run(sway(turnTo(0.012, time, eased), turnTo(-0.012, time, eased))); }
      if (level.mood === 'cave' && kind === 0 && ['coral', 'ember', 'sol'].includes(realm)) this.flame(x, y + 88);
    }
    for (const r of stage.ropes) {
      const long = r.length * t;
      this.ropes.push(land.add(sprite(`rope ${d(long)} ${realm === 'mist'}`, [28, long + 10]).at(r.anchor.x * t, r.anchor.y * t, 8)));
    }
    this.machines = new Machines(this);
    map.ledgeCells.forEach((at, i) => this.ledges.push(land.add(sprite(`ledge ${realm} ${i % 5}`, [4, 4]).at(at.x * t, at.y * t, 7))));
    for (let y = 0; y < map.height; y++) for (let x = 0; x < map.width; x++) {
      if (map.tile(x, y) === Tile.spring) this.springs.set(`${x} ${y}`, land.add(sprite(`spring ${realm === 'mist'} false`, [52, 4]).at((x + 0.5) * t, y * t, 6)));
    }
    for (const p of stage.postcards) land.add(sprite('sign', [42, 6]).at(p.x * t, p.y * t, 4));
    stage.flags.forEach((p, i) => {
      const s = land.add(sprite('flag 0 false', [18, 6]).at(p.x * t, p.y * t, 4));
      this.flags.push(s);
      this.wave(s, i <= stage.flag);
    });
    if (stage.exit) {
      const e = stage.exit;
      if (map.first('E')) {
        this.exit = land.add(sprite('balloon', [108, 6]).at(e.x * t, e.y * t, 5));
        this.exit.run(sway(turnTo(0.02, 2.1, eased), turnTo(-0.02, 2.1, eased)));
      } else {
        this.exit = land.add(sprite('ray', [80, 80]).at(e.x * t, e.y * t + 78, 5));
        this.exit.run(sway(moveBy(0, 12, 1.1, eased), moveBy(0, -12, 1.1, eased)));
      }
    }
    map.pickups.forEach((p, i) => {
      if (stage.taken[i]) return;
      const s = sprite(p.kind === 'coin' ? 'coin 0' : p.kind);
      if (p.kind === 'star') {
        if (progress.has(level.id, map.pickups.slice(0, i).filter(q => q.kind === 'star').length)) s.alpha = 0.55;
        s.run(sway(scaleTo(1.12, 0.6, eased), scaleTo(0.96, 0.6, eased)));
      } else if (p.kind === 'key') s.run(sway(turnTo(0.16, 0.7, eased), turnTo(-0.16, 0.7, eased)));
      this.pickups.set(i, land.add(s.at(p.p.x * t, p.p.y * t, 10)));
    });
    for (const v of own.data.veils) {
      const [sheet, x, y, w, h] = v.at;
      this.veils.push({ node: land.add(new Sprite(whole(own.sheets[sheet])).size(w, h).anchor(0, 0).at(x, y, 60)), tiles: new Set(v.tiles) });
    }
    this.liquids();
    this.currents();
    if (stage.boss) {
      this.fan = land.add(sprite('fan 5').anchor(0.5, 72 / 300));
      this.pavo = land.add(sprite(`pavo fly1 ${d(-1)}`).anchor(170 / 340, 24 / 250));
      this.fan.z = 18;
      this.pavo.z = 20;
    }
    this.hero = land.add(new HeroNode());
    this.hero.z = 30;
    const paper = find('grain');
    if (paper) this.add(sliding(new Sprite(paper).size(this.w, this.h).anchor(0, 0), this.w / paper.width, this.h / paper.height, 0, 0)).z = 400;

    this.hud = this.front.add(new HUD(level, stage, this.w, this.h));
    this.pauseButton();
    Object.assign(this.camera, this.aim());
    this.show(new Pad(), 0);
    this.track(0);
  }

  private wave(s: Sprite, raised: boolean) { s.run(forever(frames([0, 1, 2, 3].map(i => () => find(`flag ${i} ${raised}`)!), 0.13)), 'wave'); }

  // MARK: Water, lava and wind

  private liquids() {
    const { level, stage, land } = this, map = level.map, wide = map.width, snap = (v: number) => director.snap(v);
    for (const [kind, lava] of [[Tile.water, false], [Tile.lava, true]] as const) {
      const airAbove = (x: number, y: number) => { const above = map.tile(x, y + 1); return above !== kind && above !== Tile.ground && above !== Tile.ice; };
      const left = new Set<number>();
      for (let i = 0; i < wide * map.height; i++) if (map.tile(i % wide, Math.trunc(i / wide)) === kind) left.add(i);
      while (left.size) {
        // One pool: everything joined together.
        const start = Math.min(...left), pool = new Set([start]), queue = [start];
        left.delete(start);
        for (let i = queue.pop(); i !== undefined; i = queue.pop()) for (const j of [i - 1, i + 1, i - wide, i + wide]) {
          if (left.has(j) && Math.abs(j % wide - i % wide) <= 1) { left.delete(j); pool.add(j); queue.push(j); }
        }
        const ys = [...pool].map(i => Math.trunc(i / wide)), low = Math.min(...ys), high = Math.max(...ys) + 1, deep = (high - low) * t, body = find(`liquid ${level.id} ${lava} ${low} ${high}`);
        const rows = new Map<number, [number, number][]>();
        for (let y = low; y < high; y++) {
          const xs = [...pool].filter(i => Math.trunc(i / wide) === y).map(i => i % wide).sort((a, b) => a - b), row: [number, number][] = [];
          let from = xs[0], prior = xs[0];
          for (const x of [...xs.slice(1), Infinity]) {
            if (x !== prior + 1 || airAbove(x, y) !== airAbove(prior, y)) { row.push([from, prior + 1]); from = x; }
            prior = x;
          }
          rows.set(y, row);
        }
        const same = (y: number, [a, b]: [number, number]) => rows.get(y)?.some(r => r[0] === a && r[1] === b) ?? false;
        for (let bottom = low; bottom < high; bottom++) for (const run of rows.get(bottom)!) {
          if (same(bottom - 1, run)) continue;
          // Rows of the same width are one picture, and edges lie on whole pixels: water shows every seam.
          let y = bottom;
          while (same(y + 1, run)) y += 1;
          const open = airAbove(run[0], y), cut = open ? 12 : 0, from = snap(bottom * t), to = snap((y + 1) * t - cut), a = snap(run[0] * t), b = snap(run[1] * t);
          const part = body && slice(body, (bottom - low) * t / deep, ((y + 1 - low) * t - cut) / deep);
          for (const [z, alpha] of lava ? [[50, 1]] : [[-3, 0.8], [50, 0.24]]) land.add(new Sprite(part).size(b - a, to - from).anchor(0, 0).at(a, from, z)).alpha = alpha;
          if (!open) continue;
          for (const [back, z, alpha] of (lava ? [[true, 12, 1], [false, 51, 1]] : [[true, -2, 0.9], [false, 51, 0.62]]) as [boolean, number, number][]) {
            const c = sprite(`crest ${level.id} ${lava} ${back}`), long = (run[1] - run[0]) * t;
            c.size(long, c.h).anchor(0, 0.5).at(run[0] * t, (y + 1) * t - 12 + (back ? 5 : 0), z).alpha = alpha;
            land.add(sliding(c, long / crest, 1, (back ? -1 : 1) * (lava ? 0.05 : 0.12), 0));
          }
        }
      }
    }
    for (const b of stage.bubbles) {
      const source = land.add(new Node().at(b.x * t, b.y * t + 8, 48));
      source.run(sway(call(() => {
        const s = source.add(sprite(`bubble ${d([5, 8, 11][Math.trunc(Math.random() * 3)])}`));
        s.x = any(-16, 16);
        s.run(sequence(group(moveBy(any(-18, 18), 210, 1.9), fadeTo(0, 1.9, late)), gone));
      }), wait(0.17)));
    }
  }

  private currents() {
    const map = this.level.map;
    for (let x = 0; x < map.width; x++) for (let y = 0; y < map.height; y++) {
      if (map.tile(x, y) !== Tile.wind) continue;
      const from = y;
      while (y < map.height && map.tile(x, y) === Tile.wind) y += 1;
      const s = sprite(`draught ${x % 3}`), high = (y - from) * t;
      s.size(s.w, high).anchor(0, 0).at(x * t, from * t, 12).alpha = 0.8;
      this.land.add(sliding(s, 1, high / 256, 0, -0.9 - x % 3 * 0.13));
    }
  }

  private flame(x: number, y: number) {
    const f = this.land.add(sprite(`foe wisp 0 ${d(1)}`, [84, 22]).scale(0.8).at(x, y, -19));
    f.run(sway(group(scaleXTo(0.72, 0.16), scaleYTo(0.95, 0.16)), group(scaleXTo(0.84, 0.14), scaleYTo(0.76, 0.14))));
    const g = this.land.add(sprite('glow').at(x, y + 20, -21));
    g.alpha = 0.7;
    g.run(sway(fadeTo(0.5, 0.3), fadeTo(0.75, 0.24)));
  }

  // MARK: Every frame

  override update(dt: number) {
    if (this.phase !== 'playing' && this.phase !== 'over' || !this.hud) return;
    this.clock += dt;
    let pad = this.phase === 'playing' ? this.hud.pad().or(controls.pad()) : new Pad();
    this.slow = Math.max(0, this.slow - dt);
    const pace = () => this.slow > 0 ? 0.12 : 1;
    this.owed += dt * 120 * pace();
    const steps = Math.min(Math.round(this.owed), 12 * director.speed);
    this.owed = Math.min(Math.max(this.owed - steps, -1), 1);
    for (let i = 0; i < steps; i++) {
      if (this.recorded) pad = Pad.fromBits(this.recorded[this.played++] ?? 0);
      this.stage.step(pad);
      for (const e of this.stage.events) this.react(e);
    }
    this.show(pad, dt * pace());
    this.track(dt);
    if (this.recorded && this.played >= this.recorded.length) rehearsal.ended(this);
  }

  private show(pad: Pad, dt: number) {
    const { stage, hero, land, level, clock } = this, h = stage.hero;
    if (!hero.riding) {
      hero.at(h.p.x * t, h.p.y * t, 30);
      hero.hidden = h.mode === 'lost' && h.timer < (h.fainted ? 0.9 : 0.5);
    }
    hero.show(h, pad, dt, h.rope >= 0 ? h.v.x : 0);
    stage.ropes.forEach((r, i) => { this.ropes[i].turn = r.angle; });
    this.machines!.show(dt);
    stage.ledges.forEach((l, i) => {
      const at = level.map.ledgeCells[i], s = this.ledges[i], shaking = l.state === 'shaking';
      s.at(at.x * t + (shaking ? Math.sin(clock * 70 + i) * 2.4 : 0), at.y * t, 7);
      s.alpha = l.state === 'gone' ? 0 : Math.min(1, s.alpha + dt * 5);
    });
    const spin = find(`coin ${Math.trunc(clock * 9) % 6}`);
    for (const [i, s] of this.pickups) if (level.map.pickups[i].kind === 'coin') s.picture = spin;

    this.creatures();
    while (this.shots.length < stage.shots.length) this.shots.push(land.add(new Sprite().at(0, 0, 34)));
    while (this.shots.length > stage.shots.length) this.shots.pop()!.remove();
    stage.shots.forEach((shot, i) => {
      const s = this.shots[i], spit = shot.kind === 'spit';
      s.wear(find(spit ? 'spit' : 'feather'));
      s.anchor(0.5, spit ? 0.5 : 0.85).at(shot.p.x * t, shot.p.y * t, 34);
      if (spit) s.turn = clock * 6; else if (!shot.stuck) s.turn = Math.atan2(shot.v.y, shot.v.x) - Math.PI / 2;
      s.alpha = Math.min(1, shot.life * 3);
    });
    for (const v of this.veils) {
      const near = h.playing && [0, 1].some(k => v.tiles.has(cell(h.p.y + 0.2 + k * 0.9) * level.map.width + cell(h.p.x)));
      v.node.alpha = approach(v.node.alpha, near ? 0 : 1, dt * 5);
    }
    if (stage.boss) this.emperor(stage.boss);
    // In front of the emperor the hint only shows until the first hit.
    this.hud!.show(stage, stage.boss && stage.boss.hits < 5 || stage.postcard === null ? null : level.cards[stage.postcard]);
    this.hud!.breath(h.underwater ? h.air : 1, hero.x + land.x, hero.y + land.y + 128);
  }

  private creatures() {
    const { stage, clock, foes } = this, realm = this.level.realm, reach = this.w / 2 / t + 3, whole = Math.trunc;
    stage.foes.forEach((f, i) => {
      let s = foes.get(i);
      if (f.state === 'gone' || f.state === 'hidden' || Math.abs(f.p.x - this.camera.x / t) >= reach) {
        if (s) { s.remove(); foes.delete(i); }
        return;
      }
      const look = skin(f.kind, realm);
      let frame = 0, facing = f.facing;
      switch (f.kind) {
        case 'walker': case 'prickly': frame = whole(Math.abs(f.p.x) * 4.2) % 4; break;
        case 'flyer': case 'bobber': frame = whole(clock * (look === 'hornet' ? 30 : 8) + f.phase * 4) % (look === 'hornet' ? 2 : 4); break;
        case 'jelly': frame = whole(clock * 5 + f.phase * 4) % 4; facing = 1; break;
        case 'goose':
          frame = f.state === 'alert' ? 4 : f.state === 'rush' ? 5 + whole(clock * 13) % 2 : f.state === 'dazed' ? 7 + whole(clock * 6) % 2 : whole(Math.abs(f.p.x) * 3.6) % 4;
          break;
        case 'tumbler': frame = mod(Math.floor(f.p.x * 2.1 * f.facing), 8); break;
        case 'roller': frame = f.state === 'dazed' ? 8 : mod(Math.floor(f.p.x * 2.9 * f.facing), 8); break;
        case 'hopper': frame = f.v.y !== 0 ? 1 : 0; break;
        case 'puffer': frame = Math.min(3, whole(f.size * 3.4)); break;
        case 'spitter': frame = f.state === 'alert' ? 2 : whole(clock * 2) % 2; break;
        case 'wisp': frame = whole(clock * 12) % 2; facing = 1; break;
        case 'icicle': facing = 1; break;
      }
      if (!s) {
        s = this.land.add(new Sprite().anchor(84 / 176, 22 / 162));
        s.z = f.kind === 'wisp' ? 13 : 20;
        foes.set(i, s);
      }
      s.wear(find(`foe ${look} ${frame} ${d(facing)}`));
      s.x = f.p.x * t + (f.kind === 'icicle' && f.state === 'alert' ? Math.sin(clock * 80) * 3 : 0);
      s.y = f.p.y * t;
      if (f.kind === 'wisp') { s.sy = f.v.y < 0 ? -1 : 1; if (f.v.y < 0) s.y += 44; }
    });
  }

  private emperor(b: NonNullable<Stage['boss']>) {
    const { pavo, fan, clock } = this;
    if (!pavo || !fan) return;
    const flap = (n: number, a: string, b: string) => Math.trunc(clock * n) % 2 === 0 ? a : b;
    let look: string;
    switch (b.state) {
      case 'strut': look = flap(6, 'strut1', 'strut2'); break;
      case 'tell': case 'fan': look = 'call'; break;
      case 'dive': look = 'dive'; break;
      case 'stuck': look = flap(7, 'stuck1', 'stuck2'); break;
      case 'reel': look = 'dizzy'; break;
      case 'beaten': look = 'plucked'; break;
      default: look = flap(9, 'fly1', 'fly2');
    }
    pavo.wear(find(`pavo ${look} ${d(b.facing)}`));
    pavo.at(b.p.x * t + (b.state === 'shake' ? Math.sin(clock * 90) * 4 : 0), b.p.y * t, 20);
    fan.wear(find(`fan ${b.hits}`));
    fan.at(pavo.x - b.facing * 16, pavo.y + 62, 18);
    const open = b.state === 'tell' || b.state === 'fan' || b.state === 'waiting' ? 1 : 0;
    fan.scale(approach(fan.sy, Math.max(0.02, open), 0.14));
    fan.alpha = fan.sy < 0.08 ? 0 : 1;
  }

  // MARK: The camera

  private aim() {
    const h = this.stage.hero, { w, h: tall } = this, map = this.level.map, x = h.p.x * t + this.ahead, y = h.p.y * t + 96;
    return { x: Math.min(Math.max(x, w / 2), Math.max(w / 2, map.width * t - w / 2)), y: Math.min(Math.max(y, tall / 2 + 26), Math.max(tall / 2 + 26, Math.max(map.height * t, tall) - tall / 2)) };
  }

  private track(dt: number) {
    const { stage, camera, land, hero, clock } = this, h = stage.hero;
    this.ahead += ((h.mode === 'foot' || h.mode === 'swim' ? h.facing * 120 + h.v.x * 10 : 0) - this.ahead) * Math.min(1, dt * 1.9);
    const goal = this.aim();
    // Up and down only once he has landed, or is about to leave the picture.
    const steady = h.grounded || h.mode !== 'foot', off = Math.abs(goal.y - camera.y);
    camera.x += (goal.x - camera.x) * Math.min(1, dt * 9);
    camera.y += (goal.y - camera.y) * Math.min(1, dt * (steady ? 5 : off > 150 ? 7 : 1.1));
    this.shake = calm.matches ? 0 : Math.max(0, this.shake - dt * 26);
    land.x = director.snap(this.w / 2 - camera.x + Math.sin(clock * 91) * this.shake);
    land.y = director.snap(this.h / 2 - camera.y + Math.sin(clock * 77) * this.shake);
    this.machines!.follow(hero.x, hero.y);
    const floor = this.h / 2 + 26;
    for (const s of this.strips) {
      s.node.x = director.snap(-(camera.x * s.depth % wide));
      s.node.y = director.snap(300 + s.low - (camera.y - floor) * s.depth);
    }
    // The ground is unpacked well before it comes into view, and put away once it is far behind.
    for (const b of this.blocks) {
      const sheet = b.node.picture!.sheet;
      if (this.near(b.i, b.j, camera, 10, 8)) void sheet.want(); else if (!this.near(b.i, b.j, camera, 18, 16)) sheet.sleep();
    }
  }

  /** Whether a block of ground touches the picture when the camera is at a point, or a few tiles beyond it. */
  private near(i: number, j: number, p: { x: number; y: number }, across: number, up: number) {
    const x = p.x / t, y = p.y / t, w = this.w / 2 / t + across, h = this.h / 2 / t + up;
    return (i + 1) * block.wide > x - w && i * block.wide < x + w && (j + 1) * block.high > y - h && j * block.high < y + h;
  }

  // MARK: What happened

  puff(p: Vec, n: number, { of = this.place.dust, spread = 60, up = 40, size = 1 }: { of?: Tone; spread?: number; up?: number; size?: number } = {}) {
    for (let i = 0; i < n; i++) {
      const s = this.land.add(sprite(`puff ${i % 3} ${d(of.light.r)} ${d(of.light.g)}`).at(p.x * 64 + any(-10, 10), p.y * 64 + 6, 45).scale(0.5 * size)), time = any(0.3, 0.55);
      s.run(sequence(group(moveBy(any(-spread, spread), any(4, up), time, out), scaleTo(0.1, time), turnBy(any(-2, 2), time)), gone));
    }
  }

  private burst(p: Vec, c: Ink, n = 10, reach = 70) {
    for (let i = 0; i < n; i++) {
      const s = this.land.add(sprite(`spark ${d(c.r)} ${d(c.g)} ${d(c.b)}`).at(p.x * 64, p.y * 64, 46)), a = i / n * 2 * Math.PI;
      s.run(sequence(group(moveBy(Math.cos(a) * reach, Math.sin(a) * reach, 0.45, out), scaleTo(0.2, 0.45), turnBy(3, 0.45)), gone));
    }
  }

  /** What it sounds like when Tom comes down where he is now. */
  private get floor(): Effect {
    const { realm, mood } = this.level;
    switch (this.stage.hero.surface) {
      case Tile.ice: return 'landIce';
      case Tile.plank: case Tile.timber: case Tile.beatA: case Tile.beatB: return 'landWood';
    }
    if (realm === 'hush') return 'landSnow';
    if (mood === 'cave') return 'landStone';
    return realm === 'mist' ? 'landLeaf' : realm === 'coral' || realm === 'sol' ? 'landSand' : 'landStone';
  }

  private react(e: StageEvent) {
    const { hero, place, stage } = this, hud = this.hud!, up = (p: Vec, y: number, x = 0) => plus(p, vec(x, y)), gold = ink(0xffd25e);
    switch (e.kind) {
      case 'jump': this.puff(e.p, 3, { spread: 26, up: 12 }); sound.play('jump'); break;
      case 'airJump': hero.somersault(); this.puff(e.p, 5, { spread: 44, up: 8 }); sound.play('airJump'); break;
      case 'land': hero.landedHard(e.v); this.puff(e.p, e.v > 11 ? 5 : 2, { spread: 50, up: 14 }); sound.play(this.floor, Math.min(1, 0.45 + e.v / 30)); break;
      case 'stomp': this.puff(e.p, 6); this.burst(e.p, ink(0xfff6dc), 8, 54); sound.play('stomp'); bump(0.8); this.felled(); break;
      case 'spring': {
        sound.play('spring'); bump(0.6);
        const pad = this.springs.get(`${cell(e.p.x)} ${cell(e.p.y - 0.5)}`), look = (pressed: boolean): Action => call(n => n.wear(find(`spring ${this.level.realm === 'mist'} ${pressed}`)));
        pad?.run(sequence(look(true), wait(0.1), look(false), scaleYTo(1.16, 0.05), scaleYTo(1, 0.14)));
        break;
      }
      case 'clang': this.burst(e.p, gold, 6, 44); sound.play('clang'); break;
      case 'coin': this.take(e.p); this.burst(e.p, gold, 5, 30); sound.play('coin'); hud.bump('coins'); break;
      case 'star': this.take(e.p); this.burst(e.p, ink(0xffe27a), 16, 120); sound.play('star', 1, stage.count('star') - 1); hud.bump('stars'); bump(1); this.slow = 0.16; break;
      case 'heart': this.take(e.p); this.burst(e.p, ink(0xff7a5a), 10); sound.play('heart'); break;
      case 'flag': this.flags.forEach((f, i) => { if (i <= stage.flag) this.wave(f, true); }); this.burst(up(e.p, 1.4, 0.4), ink(0xec4a2f), 12); sound.play('flag'); break;
      case 'breath': this.burst(up(e.p, 0.8), ink(0xe6fbf6), 8, 40); sound.play('breath'); break;
      case 'hurt': this.puff(up(e.p, 0.6), 5); sound.play('hurt'); this.shake = 9; this.slow = 0.1; bump(1); hud.bump('hearts'); break;
      case 'lost': this.puff(up(e.p, 0.4), 8, { spread: 80, up: 90 }); sound.play('lost'); hud.bump('hearts'); break;
      case 'respawn': this.puff(e.p, 6, { up: 70 }); sound.play('grab'); break;
      case 'splash': this.puff(up(e.p, 0.7), Math.min(9, 3 + Math.trunc(e.v / 2)), { of: { dark: place.water, light: mixed(place.water, ink(0xffffff), 0.7) }, spread: 60, up: 90 }); sound.play('splash'); break;
      case 'stroke':
        sound.play('stroke');
        for (let i = 0; i < 3; i++) this.land.add(sprite(`bubble ${d(5)}`).at(e.p.x * 64 + any(-20, 20), e.p.y * 64 + any(0, 40), 48)).run(sequence(group(moveBy(0, 70, 0.8), fadeOut(0.8)), gone));
        break;
      case 'grab': sound.play('grab'); break;
      case 'release': hero.somersault(); sound.play('jump'); break;
      case 'crack': sound.play(this.level.map.icy ? 'iceCrack' : 'crack'); break;
      case 'crumble': this.puff(e.p, 3, { of: place.crumble, spread: 30, up: 6 }); sound.play('crumble'); break;
      case 'shatter': this.puff(e.p, 5, { of: tone(0x8fc4e0, 0xf2fcff) }); sound.play('shatter'); break;
      case 'honk': sound.play('honk'); break;
      case 'spit': sound.play('spit'); break;
      case 'splat': this.puff(e.p, 3, { of: tone(0x4a7a2c, 0xc3e05a), spread: 24, up: 14, size: 0.7 }); break;
      case 'sizzle': sound.play('sizzle', this.loud(e.p)); break;
      case 'tumble': sound.play('rumble', this.loud(e.p) * 0.6); break;
      case 'key': this.take(e.p); this.burst(e.p, gold, 14, 90); sound.play('key'); hud.bump('stars'); bump(0.8); break;
      case 'gates': this.machines!.openGates(); break;
      case 'turn': if (this.machines!.turnsNear(stage.hero.p.x, stage.hero.p.y)) sound.play('turn'); break;
      case 'depart': sound.play('depart'); break;
      case 'chase': sound.play('rumble'); this.shake = 14; bump(1); break;
      case 'escaped': sound.play('flag'); break;
      case 'bossFan': sound.play('fan'); this.shake = 5; break;
      case 'bossRise': sound.play('rise'); break;
      case 'bossLand': this.shake = 16; this.puff(e.p, 9, { spread: 130, up: 40 }); sound.play('slam'); bump(1); break;
      case 'bossHit':
        this.shake = 12; this.slow = 0.22; this.burst(e.p, ink(0xffe27a), 18, 150); sound.play('hit'); bump(1); hud.bump('boss');
        this.plume(e.p);
        if (e.left === 0) sound.music(null);
        break;
      case 'bossBeaten': sound.play('ray'); break;
      case 'won': this.arrive(e.p); break;
    }
  }

  private loud(p: Vec) { return Math.max(0, 1 - Math.abs(p.x - this.stage.hero.p.x) / 16) * 0.8; }

  private take(p: Vec) {
    for (const [i, s] of this.pickups) {
      const at = minus(this.level.map.pickups[i].p, p);
      if (at.x !== 0 || at.y !== 0) continue;
      this.pickups.delete(i);
      s.stop();
      s.run(sequence(group(moveBy(0, 40, 0.18, out), scaleTo(1.4, 0.18), fadeOut(0.2)), gone));
      return;
    }
  }

  /** A creature that has been stomped tumbles out of the picture. */
  private felled() {
    const { facing } = this.stage.hero;
    this.stage.foes.forEach((f, i) => {
      const s = this.foes.get(i);
      if (f.state !== 'gone' || !s) return;
      this.foes.delete(i);
      s.z = 52;
      s.run(sequence(group(sequence(moveBy(0, 50, 0.16, out), moveBy(0, -900, 0.75, into)), moveBy(facing * 90, 0, 0.9), turnBy(-facing * 5, 0.9), scaleYTo(0.7, 0.08)), gone));
    });
  }

  /** A golden plume flies back to the sun. */
  private plume(p: Vec) {
    const s = this.front.add(sprite('feather golden').at(p.x * 64 + this.land.x, p.y * 64 + this.land.y, 300));
    s.run(sequence(group(moveTo(this.w * 0.7, 300 + (this.h - 300) * 0.55, 1, into), turnBy(9, 1), scaleTo(0.5, 1)), gone));
    if (calm.matches) return;
    const flash = this.front.add(area(ink(0xffe9a0), this.w, this.h).anchor(0, 0).at(0, 0, 290));
    flash.alpha = 0;
    flash.run(sequence(wait(0.95), fadeTo(0.55, 0.08), fadeOut(0.5), gone));
  }

  // MARK: Arriving

  private arrive(p: Vec) {
    const { stage, level, hero, exit } = this, { stars, coins, time } = stage;
    this.phase = 'over';
    this.arrived = { stars, coins, time };
    controls.letGo();
    sound.music(null);
    this.hud!.leave();
    this.buttons.forEach(b => { b.hidden = true; });
    progress.finish(level.id, stars, coins, time);
    let pause = 1.6;
    if (level.map.first('E') && exit) {
      // Into the basket and away.
      sound.play('win');
      hero.riding = true;
      exit.z = 31;
      hero.run(sequence(moveTo(p.x * 64, p.y * 64 + 30, 0.35, out), wait(0.25), moveBy(60, 900, 3.4, into)));
      exit.stop();
      exit.run(sequence(wait(0.6), moveBy(60, 900, 3.4, into)));
      pause = 1.9;
    } else if (exit) {
      sound.play('ray');
      this.shine(p.x * 64, p.y * 64 + 80);
      exit.stop();
      exit.run(sequence(group(moveTo(p.x * 64, p.y * 64 + 190, 0.7, out), scaleTo(1.5, 0.7)), forever(turnBy(1, 1))));
      pause = 2.2;
    } else sound.play('win');
    this.run(sequence(wait(pause), call(() => { this.clearButtons(); this.results(); })));
    // The next place can be on its way in the meantime.
    const next = levels[level.id + 1];
    if (next) soon(next);
  }

  private shine(x: number, y: number) {
    const r = this.land.add(sprite('sunburst').size(900, 900).scale(0.1).at(x, y, 28));
    r.run(group(scaleTo(1.5, 0.8, out), forever(turnBy(0.5, 1))));
  }

  private results() {
    const { level } = this, { stars, coins, time } = this.arrived!, page = new Passport(level, stars, coins, level.map.pickups.filter(p => p.kind === 'coin').length, time);
    this.add(page.at(this.w / 2, this.h / 2 + 30, 600).scale(0.9));
    page.alpha = 0;
    page.run(group(fadeIn(0.25), scaleTo(1, 0.25, out)));
    page.reveal();
    const row = this.add(new Node().at(this.w / 2, this.h / 2 - 268, 610)), last = level.realm === 'palace';
    const go = new PosterButton(last ? text.carryOn : text.next, () => director.show(last ? new StoryScene(true) : new PlayScene(levels[level.id + 1])), { style: 'main', width: 250 });
    this.put(new PosterButton(text.again, () => director.show(new PlayScene(level)), { width: 220 }), row).x = -290;
    this.put(go, row, { first: true }).x = -40;
    this.put(new PosterButton(text.map, () => director.show(new GalleryScene()), { width: 300 }), row).x = 250;
  }

  // MARK: Pausing

  private pauseGame() {
    if (this.phase !== 'playing' || this.recorded) return;
    this.phase = 'paused';
    controls.letGo();
    this.hud!.letGo();
    const veil = this.add(area({ ...night, a: 0.62 }, this.w, this.h).anchor(0, 0).at(0, 0, 700));
    veil.name = 'pause';
    veil.add(new Label(text.paused, 62, { font: 'heavy' }).at(this.w / 2, this.h / 2 + 178, 1));
    this.clearButtons();
    const rows = [
      new PosterButton(text.resume, () => this.resume(), { style: 'main', width: 330 }),
      new PosterButton(text.again, () => director.show(new PlayScene(this.level)), { width: 330 }),
      new PosterButton(text.map, () => director.show(new GalleryScene()), { width: 330 }),
    ];
    rows.forEach((b, i) => this.put(b.at(this.w / 2, this.h / 2 + 100 - i * 80, 2), veil, { first: i === 0 }));
    const all = settings();
    all.forEach((b, i) => this.put(b.at(this.w / 2 + (i - (all.length - 1) / 2) * 84, this.h / 2 - 158, 2), veil));
  }

  private pauseButton() {
    this.put(new PosterButton('', () => this.pauseGame(), { style: 'round', width: 56, height: 56, picture: icon('pause', 26) }).at(this.w / 2, this.h - 48 - director.safe.top), this.front, { focus: false });
  }

  private resume() {
    this.child('pause')?.remove();
    this.clearButtons();
    this.pauseButton();
    this.phase = 'playing';
  }

  override interrupted() { this.pauseGame(); }

  // MARK: Input

  override key(k: Key) {
    if (this.phase === 'playing') { if (k === 'back') this.pauseGame(); }
    else if (this.phase === 'paused' && k === 'back') this.resume();
    else super.key(k);
  }
  override deviceChanged() { super.deviceChanged(); this.hud?.deviceChanged(); }

  override pointerDown(id: number, x: number, y: number) {
    if (super.pointerDown(id, x, y)) return true;
    if (this.phase === 'playing') this.hud!.press(id, x, y); else if (this.phase === 'card') this.early.set(id, [x, y]);
    return false;
  }
  override pointerMoved(id: number, x: number, y: number) { super.pointerMoved(id, x, y); if (this.phase === 'playing') this.hud!.move(id, x, y); }
  override pointerUp(id: number, x: number, y: number) { this.early.delete(id); this.hud?.release(id); super.pointerUp(id, x, y); }
}
