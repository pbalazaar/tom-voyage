// Plays everything the Swift rules have played, with the rules in web/src/core, and compares every number after every step,
// to the last bit.
//
//     Tools/bot.sh --out <runs>                           what the test bot plays
//     rules trace <runs> <traces>                         Tools/WebRules/main.swift, built by Tools/web.sh
//     bun web/test/rules.ts <traces> <rules> [<level> …]
//
// Where something differs it asks the Swift program what it should have been.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { approach, Box, cell, Dice, length, LevelMap, max, min, minus, Pad, plus, Stage, Tile, times, vec, wave, type Drawing, type Vec } from '../src/core';
import { levels, type Level } from '../src/levels';

const [folder, program, ...chosen] = process.argv.slice(2);
/** Levels nobody would draw, where everything meets everything. */
const jumbles: Level[] = (JSON.parse(readFileSync(`${folder}/jumbles.json`, 'utf8')) as (Omit<Level, 'map'> & { map: Drawing })[])
  .map((l, i) => ({ ...l, id: 100 + i, map: new LevelMap(l.map) }));

// Taking notes, in the same order as in Tools/WebRules/main.swift

/** Names travel as numbers. */
const known = new Map<string, number>();
function code(name: string): number {
  let n = known.get(name);
  if (n === undefined) {
    n = 7;
    for (const c of name) n = n * 31 + c.codePointAt(0)! & 0xffffff;
    known.set(name, n);
  }
  return n;
}

class Notes {
  private values = new Float64Array(1 << 17);
  private words = new Uint32Array(this.values.buffer);
  private topic = '';
  count = 0;
  a = 0;
  b = 0;

  /** Names are only for people. */
  constructor(readonly names: string[] | null = null) {}

  clear(): void { this.count = 0; this.topic = ''; }
  about(what: string, i = -1): void { if (this.names) this.topic = i < 0 ? `${what} ` : `${what} ${i} `; }
  add(name: string, v: number | boolean, part = ''): void {
    this.values[this.count++] = +v;
    this.names?.push(this.topic + name + part);
  }
  vec(name: string, v: Vec): void { this.add(name, v.x, '.x'); this.add(name, v.y, '.y'); }
  box(name: string, b: Box): void { this.add(name, b.x0, '.x0'); this.add(name, b.y0, '.y0'); this.add(name, b.x1, '.x1'); this.add(name, b.y1, '.y1'); }

  /** Two different sums over the exact bits of all the numbers. */
  mark(): void {
    let a = 1, b = 2;
    for (let i = 0; i < this.count * 2; i++) {
      const w = this.words[i];
      a = a + Math.imul(w, 0x85ebca77) | 0;
      a = Math.imul(a << 13 | a >>> 19, 0x9e3779b1);
      b ^= w;
      b = Math.imul(b << 11 | b >>> 21, 0xc2b2ae3d) + 0x27d4eb2f | 0;
    }
    this.a = a >>> 0;
    this.b = b >>> 0;
  }

  /** By name, for people: the number and its bits. */
  lines(): [name: string, v: number, bits: string][] {
    return this.names!.map((name, i) => [name, this.values[i], (BigInt(this.words[i * 2 + 1]) << 32n | BigInt(this.words[i * 2])).toString(16)]);
  }

  /** Everything that can change. */
  take(s: Stage, turners: Vec[]): void {
    this.clear();
    this.add('tick', s.tick); this.add('unlocked', s.unlocked); this.add('flag', s.flag);
    for (const t of s.taken) this.add('taken', t);
    for (const t of turners) this.add('whole', s.whole(t.x, t.y));

    const h = s.hero;
    this.about('hero');
    this.vec('p', h.p); this.vec('v', h.v); this.add('facing', h.facing); this.add('mode', code(h.mode)); this.add('grounded', h.grounded);
    this.add('surface', h.surface); this.add('lift', h.lift); this.add('rope', h.rope); this.add('carry', h.carry); this.add('grip', h.grip);
    this.add('airJump', h.airJump); this.add('coyote', h.coyote); this.add('buffer', h.buffer); this.add('rising', h.rising); this.add('heldJump', h.heldJump);
    this.add('stun', h.stun); this.add('shield', h.shield); this.add('grabPause', h.grabPause); this.add('timer', h.timer); this.add('hearts', h.hearts);
    this.add('air', h.air); this.add('underwater', h.underwater); this.add('fainted', h.fainted); this.vec('safe', h.safe);

    this.about('foes'); this.add('count', s.foes.length);
    s.foes.forEach((f, i) => {
      this.about('foe', i);
      this.add('kind', code(f.kind)); this.vec('home', f.home); this.vec('p', f.p); this.vec('v', f.v); this.add('facing', f.facing);
      this.add('state', code(f.state)); this.add('timer', f.timer); this.add('phase', f.phase); this.add('hits', f.hits); this.add('size', f.size);
    });
    this.about('lifts'); this.add('count', s.lifts.length);
    s.lifts.forEach((l, i) => {
      this.about('lift', i);
      this.vec('home', l.home); this.vec('p', l.p); this.vec('moved', l.moved); this.add('speed', l.speed); this.add('idle', l.idle);
      switch (l.way.kind) {
        case 'line': this.vec('line', l.way.travel); this.add('line', l.way.period); break;
        case 'wheel': this.vec('wheel', l.way.hub); this.add('wheel', l.way.phase); break;
        case 'ride': this.add('ride', l.way.until);
      }
    });
    this.about('ropes'); this.add('count', s.ropes.length);
    s.ropes.forEach((r, i) => { this.about('rope', i); this.vec('anchor', r.anchor); this.add('length', r.length); this.add('phase', r.phase); this.add('angle', r.angle); this.add('turning', r.turning); });
    this.about('ledges'); this.add('count', s.ledges.length);
    s.ledges.forEach((l, i) => { if (l.state !== 'whole' || l.timer !== 0) { this.about('ledge', i); this.add('i', i); this.add('state', code(l.state)); this.add('timer', l.timer); } });
    this.about('shots'); this.add('count', s.shots.length);
    s.shots.forEach((shot, i) => { this.about('shot', i); this.add('kind', code(shot.kind)); this.vec('p', shot.p); this.vec('v', shot.v); this.add('life', shot.life); this.add('stuck', shot.stuck); });
    const b = s.boss, c = s.chase;
    this.about('boss'); this.add('there', b !== null);
    if (b) {
      this.vec('home', b.home); this.vec('p', b.p); this.vec('v', b.v); this.add('facing', b.facing); this.add('state', code(b.state));
      this.add('timer', b.timer); this.add('hits', b.hits); this.add('next', b.next); this.add('drop', b.drop);
    }
    this.about('chase'); this.add('there', c !== null);
    if (c) { this.add('from', c.from); this.add('to', c.to); this.add('upward', c.upward); this.add('at', c.at); this.add('on', c.on); this.add('over', c.over); }

    this.about('events'); this.add('count', s.events.length);
    s.events.forEach((e, i) => {
      this.about('event', i);
      this.add('kind', code(e.kind));
      if ('p' in e) this.vec('p', e.p);
      if ('v' in e) this.add('v', e.v);
      if ('left' in e) this.add('left', e.left);
    });
    if (s.tick % 32 === 0) this.takeRest(s);
  }

  /** What follows from the rest, now and then. */
  private takeRest(s: Stage): void {
    this.about('all');
    this.add('time', s.time); this.add('coins', s.coins); this.add('keys', s.count('key')); this.add('postcard', s.postcard ?? -1);
    for (const star of s.stars) this.add('star', star);
    this.box('hero box', s.hero.box); this.add('playing', s.hero.playing);
    for (const f of s.foes) { this.box('foe box', f.box); this.add('harmful', f.harmful); this.add('stompable', f.stompable); }
    for (const shot of s.shots) this.box('shot box', shot.box);
    for (const l of s.lifts) this.vec('place', l.place(s.time));
    for (const r of s.ropes) { this.vec('point', r.point(2)); this.vec('speed', r.speed(2)); this.add('period', r.period); }
    if (s.boss) { this.box('boss box', s.boss.box); this.add('harmful', s.boss.harmful); this.add('anger', s.boss.anger); for (const p of s.boss.pattern) this.add('pattern', code(p)); }
    if (s.chase) { this.add('start', s.chase.start); this.add('lead', s.chase.lead); this.add('pace', s.chase.pace); }
  }

  /** What stays as it is while a level is played. */
  takeLevel(l: Level, s: Stage): void {
    const m = l.map;
    this.clear();
    this.add('id', l.id); this.add('dark', l.dark); this.add('width', m.width); this.add('height', m.height); this.add('tall', m.tall); this.add('icy', m.icy); this.add('tiles', m.tiles.length);
    for (const word of [l.realm, l.name, l.mood, ...l.cards]) this.add('word', code(word));
    for (let y = -3; y < m.height + 3; y++) for (let x = -2; x < m.width + 2; x++) this.add('tile', m.tile(x, y));
    for (let y = 0; y < m.height; y++) for (let x = 0; x < m.width; x++) this.add('ledge', m.ledge(x, y));
    for (const c of m.ledgeCells) this.vec('ledge', c);
    for (const g of m.gates) { this.vec('gate', g); this.add('gate', g.high); }
    for (const spawn of m.spawns) { this.add('spawn', code(spawn.kind)); this.vec('spawn', spawn); this.add('spawn', spawn.length); }
    for (const p of m.pickups) { this.add('pickup', code(p.kind)); this.vec('pickup', p.p); }
    for (const kind of 'SEZPFK6O?W') { this.add('first', m.first(kind)?.x ?? -1); this.add('all', m.all(kind).length); }
    for (const places of [s.flags, s.bubbles, s.postcards, s.hubs, s.exit ? [s.exit] : []]) { this.add('places', places.length); for (const p of places) this.vec('place', p); }
    this.add('keys', s.keys); this.add('turning', s.turning);
  }
}

/** The small pieces by themselves, also where no level takes them. */
function pieces(): number[] {
  const v: number[] = [];
  for (let seed = -20; seed <= 200; seed++) {
    const dice = new Dice(seed * 7919);
    for (let n = 1; n <= 20; n++) v.push(dice.roll(), dice.roll(-3, n), dice.pick(n));
  }
  for (let k = -640; k <= 640; k++) v.push(wave(k / 64), wave(k / 7), cell(k / 8), approach(k / 8, 3, 0.7), approach(k / 8, 0, 0.125));
  for (let k = 0; k < 50; k++) {
    const a = vec(wave(k / 9), k - 20.3), b = vec(1.7, -0.6), box = Box.on(a.x, a.y, 2, 21);
    for (const r of [plus(a, b), minus(a, b), times(a, 0.37)]) v.push(r.x, r.y, length(r));
    v.push(box.x0, box.y0, box.x1, box.y1, box.hits(new Box(0, 0, 1, 1)) ? 1 : 0);
  }
  for (let bits = 0; bits < 32; bits++) { const p = Pad.fromBits(bits); v.push(p.bits, p.direction, p.or(new Pad({ left: true, down: true })).bits); }
  for (const a of [0, -0, 1]) for (const b of [0, -0, 1]) v.push(min(a, b), max(a, b));
  return v;
}

// What has come about, and how often

const seen = new Map<string, number>();
const see = (what: string) => seen.set(what, (seen.get(what) ?? 0) + 1);

/** Notices when anybody starts to do something else. */
class Onlooker {
  private readonly was: string[] = [];

  look(s: Stage): void {
    const { hero, chase } = s;
    let i = 0;
    const starts = (who: string, does: string): boolean => {
      const news = this.was[i] !== does;
      if (news) see(`${who} ${does}`);
      this.was[i++] = does;
      return news;
    };
    for (const e of s.events) see(`event ${e.kind}`);
    for (const f of s.foes) starts(f.kind, f.state);
    for (const l of s.ledges) starts('ledge', l.state);
    if (s.boss) starts('pavo', s.boss.state);
    starts('tom on', hero.lift >= 0 ? s.lifts[hero.lift].way.kind : 'none');
    if (starts('tom', hero.mode) && hero.mode === 'lost') {
      const caught = chase?.on && (chase.upward ? hero.p.y : hero.p.x) - chase.at < 0.3;
      see(`lost ${s.events.some(e => e.kind === 'hurt') ? 'to a creature or a spike' : caught ? 'to what came after him' : hero.p.y < -2 ? 'in a pit' : 'in lava'}`);
      if (hero.fainted) see(`lost the last heart, ${s.flag < 0 ? 'before any flag' : 'after a flag'}`);
    }
    if (hero.underwater && hero.air === 0.12) see('tom breathless');
    if (s.shots.some(shot => shot.stuck && shot.life === 0.8)) see('feather stuck');
  }
}

/** Everything there is to see. */
const possible = [
  ...Object.entries({
    event: 'jump airJump land stomp spring clang coin star heart flag breath hurt lost respawn splash stroke grab release crack crumble '
      + 'shatter honk spit splat sizzle tumble key gates turn depart chase escaped bossFan bossRise bossLand bossHit bossBeaten won',
    walker: 'calm gone', flyer: 'calm gone', bobber: 'calm gone', goose: 'calm alert rush dazed gone', roller: 'calm dazed',
    hopper: 'calm gone', jelly: 'calm', puffer: 'calm', prickly: 'calm', spitter: 'calm alert gone', wisp: 'calm hidden',
    icicle: 'calm alert fall hidden', tumbler: 'calm hidden',
    pavo: 'waiting arrive strut tell fan rise hover rain shake dive stuck reel beaten', feather: 'stuck',
    ledge: 'whole shaking gone', tom: 'foot climb rope swim lost won breathless', 'tom on': 'line wheel ride',
  }).flatMap(([who, all]) => all.split(' ').map(does => `${who} ${does}`)),
  'lost to a creature or a spike', 'lost to what came after him', 'lost in a pit', 'lost in lava',
  'lost the last heart, before any flag', 'lost the last heart, after a flag',
];

// Comparing

const show = (v: number, bits: string) => `${v} (${bits})`;

/** Both states where they differ. */
function explain(file: string, part: number, step: number, notes: Notes): void {
  const ours = notes.lines();
  const theirs = execFileSync(program, ['state', file, `${part}`, `${step}`], { encoding: 'utf8', maxBuffer: 1 << 28 }).trimEnd().split('\n').map(l => l.split('\t'));
  const bits = new BigUint64Array(1), value = new Float64Array(bits.buffer);
  let told = 0;
  for (let i = 0; i < Math.max(ours.length, theirs.length) && told < 30; i++) {
    const [name, v, b] = ours[i] ?? ['nothing', NaN, '-'], [swift, s] = theirs[i] ?? ['nothing', '0'];
    if (name === swift && b === s) continue;
    bits[0] = BigInt(`0x${s}`);
    console.log(`       ${swift}: ${show(value[0], s)} in Swift, ${name === swift ? '' : `${name}: `}${show(v, b)} here`);
    told += 1;
  }
  if (told === 0) console.log('       the notes are the same, but not their marks');
}

const places = (m: LevelMap): Vec[] => [...m.tiles].flatMap((t, i) => t === Tile.beatA || t === Tile.beatB ? [{ x: i % m.width, y: Math.floor(i / m.width) }] : []);

let steps = 0, partsPlayed = 0, wrong = 0;

function compare(l: Level): void {
  const file = `${folder}/${l.id}.trace`, bytes = readFileSync(file), data = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const turners = places(l.map), notes = new Notes();
  const same = (at: number) => { notes.mark(); return data.getUint32(at, true) === notes.a && data.getUint32(at + 4, true) === notes.b; };

  notes.takeLevel(l, new Stage(l.map));
  if (!same(0)) {
    wrong += 1;
    console.log(`WRONG  ${l.id} ${l.name}: the level itself`);
    const named = new Notes([]);
    named.takeLevel(l, new Stage(l.map));
    explain(file, -1, 0, named);
    return;
  }
  const run = bytes.subarray(20);
  let at = 12;
  for (let part = 0; part < data.getUint32(8, true); part++) {
    const start = data.getUint32(at, true), count = data.getUint32(at + 4, true), pads = bytes.subarray(at + 8, at + 8 + count);
    const marks = at + 8 + count;
    at = marks + (count + 1) * 8;
    const stage = new Stage(l.map), onlooker = new Onlooker();
    for (let i = 0; i < start; i++) stage.step(Pad.fromBits(run[i]));
    partsPlayed += 1;
    for (let i = 0; ; i++) {
      notes.take(stage, turners);
      if (!same(marks + i * 8)) {
        wrong += 1;
        if (wrong > 5) break;
        const { mode, p } = stage.hero;
        console.log(`WRONG  ${l.id} ${l.name}: part ${part}, from step ${start} of the way on, after ${i} steps, with buttons ${pads[i - 1] ?? 'not yet pressed'}. Tom (${mode}) at ${p.x.toFixed(2)}, ${p.y.toFixed(2)}`);
        const named = new Notes([]);
        named.take(stage, turners);
        explain(file, part, i, named);
        break;
      }
      if (i === count) break;
      stage.step(Pad.fromBits(pads[i]));
      if (l.id < 100) onlooker.look(stage);
      steps += 1;
    }
  }
}

const theirs = readFileSync(`${folder}/pieces.trace`), ours = new Uint8Array(Float64Array.from(pieces()).buffer);
if (theirs.length !== ours.length || ours.some((b, i) => b !== theirs[i])) {
  wrong += 1;
  const at = ours.findIndex((b, i) => b !== theirs[i]);
  console.log(`WRONG  the small pieces, from number ${Math.floor(at / 8)} of ${ours.length / 8} on`);
}
const asked = (l: Level) => chosen.length === 0 || chosen.includes(`${l.id}`), played = levels.filter(asked), jumbled = jumbles.filter(asked);
for (const l of [...played, ...jumbled]) compare(l);

// How long a step takes, without the notes
let time = 0, counted = 0;
for (let round = 0; round < 3; round++) for (const l of played) {
  const bytes = readFileSync(`${folder}/${l.id}.trace`), pads = Array.from(bytes.subarray(20, 20 + bytes.readUInt32LE(16)), b => Pad.fromBits(b));
  const stage = new Stage(l.map), began = performance.now();
  for (const pad of pads) stage.step(pad);
  if (round > 0) { time += performance.now() - began; counted += pads.length; }
}

console.log(`${wrong === 0 ? 'ok' : `${wrong} WRONG`}: ${played.length} levels and ${jumbled.length} jumbles, ${partsPlayed} parts, ${steps} steps compared, ${(time / counted * 1000).toFixed(2)} µs per step`);
const counts = [...seen].sort(([a], [b]) => a < b ? -1 : 1);
for (const who of new Set(counts.map(([what]) => what.split(' ')[0]))) {
  console.log(`  ${who}: ${counts.filter(([what]) => what.startsWith(`${who} `)).map(([what, n]) => `${what.slice(who.length + 1)} ${n}`).join(', ')}`);
}
if (chosen.length === 0) console.log(`never seen: ${possible.filter(p => !seen.has(p)).join(', ') || 'nothing'}`);
process.exit(wrong === 0 ? 0 : 1);
