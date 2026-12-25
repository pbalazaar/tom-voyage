import { cell, Feel, Pad, type Stage, Tile } from '../core';
import { fadeIn, fadeOut, gone, group, moveBy, out, scaleTo, sequence } from '../engine/actions';
import { controls, type Key } from '../engine/controls';
import { director } from '../engine/director';
import { d, ink, navy } from '../engine/ink';
import { Band, Count, Label, Node, Sprite, sprite } from '../engine/node';
import { find } from '../engine/pictures';
import { sound } from '../engine/sound';
import { icon } from '../engine/widgets';
import type { Level } from '../levels';
import { card as filled } from '../text';

export type Part = 'hearts' | 'coins' | 'stars' | 'boss';
type Thumb = 'left' | 'right' | 'jump' | 'up' | 'down';

export function pill(width: number, x: number) { return sprite(`pill ${d(width)}`).at(x, 0); }

/** Hearts, coins and stars, the postcards, and the buttons for thumbs. */
export class HUD extends Node {
  private readonly hearts: Sprite[] = [];
  private readonly stars: Sprite[] = [];
  private readonly plumes: Sprite[] = [];
  private readonly locks: Sprite[] = [];
  private readonly coins = new Count('0', 30, { align: 'left', up: 'center' });
  private readonly left = new Node();
  private readonly right = new Node();
  private readonly thumbs = new Node();
  private shown = { hearts: -1, stars: -1, boss: -1 };
  private readonly ring = new Band(ink(0x9ff0ec));
  private readonly ringBack = new Band(ink(0x10182f, 0.75));
  private card: Node | null = null;
  private cardText: string | null = null;
  private readonly touches = new Map<number, Thumb>();
  private readonly keys = {} as Record<Thumb, Node>;
  private vertical = false; private onBoards = false; private drop = false;

  constructor(level: Level, stage: Stage, private readonly w: number, private readonly h: number) {
    super();
    const safe = director.safe, top = h - 48 - safe.top;
    this.add(this.left).at(24 + Math.max(safe.left, 8), top);
    this.add(this.right).at(w - 24 - Math.max(safe.right, 8), top);
    this.left.add(pill(204, 102));
    for (let i = 0; i < Feel.hearts; i++) {
      this.hearts.push(this.left.add(sprite('small heart true').at(30 + i * 36, 0, 1)));
    }
    this.right.add(pill(118, -59));
    this.right.add(sprite('coin 0').at(-94, 0, 1));
    this.right.add(this.coins.at(-70, 1, 1));
    if (level.realm !== 'palace') {
      this.right.add(pill(132, -200));
      for (let i = 0; i < 3; i++) this.stars.push(this.right.add(new Sprite().at(-240 + i * 40, 0, 1)));
      if (stage.keys > 0) {
        const wide = 26 + stage.keys * 38;
        this.right.add(pill(wide, -276 - wide / 2));
        for (let i = 0; i < stage.keys; i++) this.locks.push(this.right.add(sprite('small key').at(-276 - wide + 32 + i * 38, 0, 1)));
      }
    } else {
      this.right.add(pill(196, -232));
      for (let i = 0; i < 5; i++) this.plumes.push(this.right.add(sprite('feather golden').scale(0.42).at(-300 + i * 34, 0, 1)));
    }
    this.ringBack.widths = 4.5;
    this.ringBack.closed = true;
    this.ringBack.points = Array.from({ length: 40 }, (_, i) => [Math.cos(i / 20 * Math.PI) * 17, Math.sin(i / 20 * Math.PI) * 17]).flat();
    this.ring.widths = 3;
    this.add(this.ringBack).hidden = true;
    this.add(this.ring.at(0, 0, 1)).hidden = true;

    // Thumbs: run on the left, jump on the right.
    this.thumbs.alpha = 0.62;
    this.add(this.thumbs);
    const l = Math.max(safe.left, 20), r = w - Math.max(safe.right, 20), b = 92 + safe.bottom * 0.5;
    for (const [key, x, y, k] of [['left', l + 74, b, 58], ['right', l + 210, b, 58], ['jump', r - 92, b + 8, 72], ['up', r - 238, b + 60, 46], ['down', r - 238, b - 42, 46]] as const) {
      const n = this.thumbs.add(new Node().at(x, y));
      n.add(sprite(`thumb ${d(k)}`));
      n.add(icon(key, k * 0.62)).z = 1;
      this.keys[key] = n;
    }
    this.deviceChanged();
    this.show(stage, null);
  }

  show(stage: Stage, card: string | null) {
    const h = stage.hero, shown = this.shown;
    if (shown.hearts !== h.hearts) {
      shown.hearts = h.hearts;
      this.hearts.forEach((s, i) => { s.picture = find(`small heart ${i < Math.max(0, h.hearts)}`); });
    }
    this.coins.text = `${stage.coins}`;
    const found = stage.stars, code = found.reduce((sum, got, i) => sum + (got ? 1 << i : 0), 0);
    if (shown.stars !== code) {
      shown.stars = code;
      this.stars.forEach((s, i) => { if (i < found.length) s.wear(find(`small star ${found[i]}`)); });
    }
    const keys = this.locks.length ? stage.count('key') : 0;
    this.locks.forEach((k, i) => { k.alpha = i < keys ? 1 : 0.24; });
    if (stage.boss && shown.boss !== stage.boss.hits) {
      const hits = shown.boss = stage.boss.hits;
      this.plumes.forEach((p, i) => { p.alpha = i < hits ? 1 : 0.16; });
    }
    const x = cell(h.p.x), below = stage.map.tile(x, cell(h.p.y - 0.1));
    this.vertical = h.mode === 'climb' || h.mode === 'rope' || h.mode === 'swim' || stage.map.tile(x, cell(h.p.y + 0.5)) === Tile.ladder || below === Tile.ladder;
    this.onBoards = h.mode === 'foot' && h.grounded && h.lift < 0 && below === Tile.plank;
    if (!this.onBoards) this.drop = false;
    this.keys.up.hidden = !this.vertical;
    this.keys.down.hidden = !this.vertical && !this.onBoards;
    this.showCard(card);
  }

  breath(air: number, x: number, y: number) {
    const hide = air > 0.985, { ring, ringBack } = this;
    ring.hidden = ringBack.hidden = hide;
    if (hide) return;
    ringBack.at(x, y);
    ring.at(x, y, 1);
    const share = Math.max(air, 0.02), n = Math.max(3, Math.ceil(share * 40));
    ring.points = Array.from({ length: n }, (_, i) => { const a = Math.PI / 2 - i / (n - 1) * share * 2 * Math.PI; return [Math.cos(a) * 17, Math.sin(a) * 17]; }).flat();
    ring.ink = air < 0.3 ? ink(0xff5a38) : ink(0x9ff0ec);
  }

  bump(part: Part) {
    const n = part === 'hearts' ? this.left : part === 'coins' ? this.coins : this.right;
    n.run(sequence(scaleTo(part === 'coins' ? 1.25 : 1.08, 0.05), scaleTo(1, 0.16)), 'bump');
  }

  leave() { this.run(fadeOut(0.3)); this.touches.clear(); this.paintThumbs(); }

  // MARK: Postcards

  private showCard(text: string | null) {
    if (text === this.cardText) return;
    this.cardText = text;
    this.card?.run(sequence(group(moveBy(0, 60, 0.18), fadeOut(0.18)), gone));
    this.card = null;
    if (!text) return;
    const n = new Node(), words = new Label(filled(text, controls.device), 25, { ink: navy, font: 'plain', align: 'left', up: 'center', width: 420 }), high = Math.max(118, words.tall + 48);
    n.add(sprite(`postcard ${Math.trunc(high)}`));
    n.add(words.at(-274, 0, 1));
    n.at(this.w / 2, this.h - 100 - high / 2 - director.safe.top + 70, 20);
    n.turn = -0.012;
    n.alpha = 0;
    this.add(n);
    n.run(group(moveBy(0, -70, 0.24, out), fadeIn(0.16)));
    this.card = n;
    sound.play('tick');
  }

  // MARK: Thumbs

  deviceChanged() { this.thumbs.hidden = controls.device !== 'touch'; }

  press(id: number, x: number, y: number) {
    if (this.thumbs.hidden) return;
    const key = this.key(x, y);
    this.touches.set(id, key);
    if (key === 'down') this.drop = this.onBoards;
    this.paintThumbs();
  }
  move(id: number, x: number, y: number) {
    // A thumb on the left may slide between the arrows; one that jumps stays a jump.
    const now = this.touches.get(id);
    if (!now || now === 'jump') return;
    const next = this.key(x, y);
    if (next !== 'jump' && next !== now) { this.touches.set(id, next); this.paintThumbs(); }
  }
  release(id: number) { if (this.touches.delete(id)) this.paintThumbs(); }
  letGo() { this.touches.clear(); this.paintThumbs(); }

  private key(x: number, y: number): Thumb {
    const k = this.keys;
    if (x < this.w * 0.45) return x < (k.left.x + k.right.x) / 2 ? 'left' : 'right';
    for (const name of ['up', 'down'] as const) if (!k[name].hidden && Math.hypot(x - k[name].x, y - k[name].y) < 60) return name;
    return 'jump';
  }

  private paintThumbs() {
    const down = new Set(this.touches.values());
    for (const [k, n] of Object.entries(this.keys)) { n.scale(down.has(k as Thumb) ? 0.9 : 1); n.alpha = down.has(k as Thumb) ? 1.5 : 1; }
  }

  pad(): Pad {
    const t = new Set<Key | Thumb>(this.touches.values());
    // One thumb cannot press down and jump together, so on boards down is enough, once for each press.
    return new Pad({ left: t.has('left'), right: t.has('right'), up: t.has('up'), down: t.has('down'), jump: t.has('jump') || (this.drop && t.has('down')) });
  }
}
