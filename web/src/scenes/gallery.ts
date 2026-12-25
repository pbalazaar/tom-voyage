import { fadeTo, group, moveTo, out, scaleTo } from '../engine/actions';
import type { Key } from '../engine/controls';
import { director } from '../engine/director';
import { navy, paper } from '../engine/ink';
import { Count, Label, Node, sprite } from '../engine/node';
import { pack } from '../engine/pictures';
import { sound } from '../engine/sound';
import { icon, PosterButton } from '../engine/widgets';
import { type Level, levels, levelsOf, realms } from '../levels';
import { progress } from '../progress';
import { text } from '../text';
import { pill } from './hud';
import { PictureScene } from './menus';
import { PlayScene, soon } from './play';
import { TitleScene } from './title';

const poster = { w: 316, h: 428 };

/** Six posters on a wall, one for each land. */
export class GalleryScene extends PictureScene {
  private level = progress.latest;
  private wall = new Node(); private tray = new Node();
  private posters: Node[] = [];
  private dragged: { id: number; x: number; y: number; moved: boolean } | null = null;
  private taps = 0;
  private soon = 0;

  build() {
    sound.music('mist');
    this.when([this.behind('wall'), pack('wall').then(p => p.want())], () => this.furnish());
  }

  private furnish() {
    const { w, h } = this, safe = director.safe;
    this.hangWall();
    this.posters = realms.map(r => {
      const n = this.wall.add(new Node()), open = levelsOf(r).some(l => progress.open(l.id));
      n.add(sprite('poster blank', [170, 228]));
      n.add(sprite(`poster ${r} ${open}`)).z = 1;
      if (open && r !== 'palace') {
        // How many of its stars are found.
        const badge = n.add(new Node().at(poster.w / 2 - 78, poster.h / 2 - 36, 3));
        badge.add(pill(138, 0));
        badge.add(sprite('badge star').at(-46, 1, 1));
        badge.add(new Count(`${progress.stars(levelsOf(r))}/${levelsOf(r).length * 3}`, 23, { align: 'left', up: 'center' }).at(-25, 1, 1));
      }
      if (!open) { const lock = n.add(sprite('big lock')); lock.z = 2; lock.add(icon('lock', 46)); }
      return n;
    });

    // What has been won so far.
    const top = h - 46 - safe.top, sun = this.add(new Node().at(w - 372 - safe.right, top));
    realms.slice(0, -1).forEach((r, i) => sun.add(sprite(`small ray ${progress.ray(r)}`).at(i * 26, 0)));
    this.add(sprite('small star true').at(w - 208 - safe.right, top + 1));
    this.add(new Count(`${progress.stars(levels)}/${(levels.length - 1) * 3}`, 30, { align: 'left', up: 'center' }).at(w - 182 - safe.right, top));
    this.put(new PosterButton('', () => director.show(new TitleScene()), { style: 'round', width: 56, height: 56, picture: icon('left', 24) }).at(58 + safe.left, top, 30), this, { focus: false });
    this.add(new Label(text.map, 34, { font: 'heavy' }).at(w / 2, top - 12));
    this.arrange(false);
  }

  private hangWall() {
    this.hang(-10);
    // This one has no paper on it.
    this.children.pop();
    this.wall = this.add(new Node());
    this.tray = this.add(new Node());
    this.tray.z = 20;
  }

  private get land() { return realms.indexOf(levels[this.level].realm); }

  private arrange(animated: boolean) {
    const { w, h, tray, land } = this, x = w / 2, y = h / 2 + 46;
    this.posters.forEach((p, i) => {
      const far = i - land, px = x + far * 336 + Math.sign(far) * 18, py = y + (far ? 8 : 0), k = far ? 0.86 : 1;
      p.z = far ? 5 - Math.abs(far) : 10;
      if (animated) p.run(group(moveTo(px, py, 0.26, out), scaleTo(k, 0.26, out)), 'move'); else p.at(px, py, p.z).scale(k);
      p.run(fadeTo(far ? 0.72 : 1, 0.2), 'fade');
    });
    tray.empty();
    const chosen = levels[this.level], stops = levelsOf(chosen.realm), palace = chosen.realm === 'palace', low = 54 + director.safe.bottom * 0.4, ready = progress.open(this.level);
    // Where to go next: press it to set off.
    const plate = tray.add(new Node().at(x, palace ? 78 : low + 74));
    plate.name = 'go';
    plate.add(sprite(`plate ${ready}`));
    plate.add(new Label(ready ? chosen.name : palace ? text.palaceLocked : text.locked, ready ? 25 : 18, { up: 'center' }).at(ready ? -12 : 0, 2, 1));
    if (ready) plate.add(icon('right', 17).at(200, 2, 1));
    this.prepare(chosen);
    if (palace) return;

    // The stops along the line.
    const step = Math.min(104, (w - 190) / stops.length), long = step * (stops.length - 1), line = sprite('line 936');
    tray.add(line.size(line.w * long / 936, line.h).at(x, low));
    stops.forEach((l, i) => {
      const open = progress.open(l.id), done = progress.done(l.id), here = l.id === this.level, r = here ? 29 : 23;
      const stop = tray.add(new Node().at(x + (i - (stops.length - 1) / 2) * step, low, 1));
      stop.name = `${l.id}`;
      stop.add(sprite(`stop ${open} ${done} ${here}`, [38, 36]));
      stop.add(new Count(`${i + 1}`, here ? 25 : 20, { ink: here || !open ? { ...paper, a: open ? 1 : 0.4 } : navy, font: 'heavy', up: 'center' })).z = 1;
      if (done) for (let k = 0; k < 3; k++) stop.add(sprite(`speck ${progress.has(l.id, k)}`).at((k - 1) * 18, -r - 11, 1));
    });
  }

  /** Whoever stops at a place for a moment is likely to go there. */
  private prepare(l: Level) {
    clearTimeout(this.soon);
    if (!progress.open(l.id)) return;
    this.soon = window.setTimeout(() => soon(l), 600);
  }
  override left() { clearTimeout(this.soon); super.left(); }

  /** Another land, at the furthest place Tom has seen there. */
  private travel(by: number) {
    const r = realms[this.land + by];
    if (!r) return;
    const all = levelsOf(r);
    this.choose((all.find(l => !progress.done(l.id) && progress.open(l.id)) ?? all.findLast(l => progress.done(l.id)) ?? all[0]).id);
  }

  private choose(n: number) {
    if (!levels[n] || n === this.level) return;
    this.level = n;
    sound.play('tick');
    this.arrange(true);
  }

  private go() {
    if (!progress.open(this.level)) { sound.play('clang'); return; }
    sound.play('select');
    director.show(new PlayScene(levels[this.level]));
  }

  override key(k: Key) {
    if (!this.posters.length) return;
    switch (k) {
      case 'left': this.choose(this.level - 1); break;
      case 'right': this.choose(this.level + 1); break;
      case 'up': this.travel(-1); break;
      case 'down': this.travel(1); break;
      case 'confirm': this.go(); break;
      case 'back': director.show(new TitleScene()); break;
    }
  }

  override pointerDown(id: number, x: number, y: number) {
    if (super.pointerDown(id, x, y)) return true;
    this.dragged = { id, x, y, moved: false };
    if (x > this.w - 240 - director.safe.right && y > this.h - 90 - director.safe.top) {
      this.taps += 1;
      if (this.taps === 5) {
        this.taps = 0;
        progress.everything = !progress.everything;
        sound.play('gate');
        this.rebuild();
      }
    }
    return false;
  }

  override pointerMoved(id: number, x: number, y: number) {
    super.pointerMoved(id, x, y);
    const m = this.dragged;
    if (!m || m.id !== id || m.moved || Math.abs(x - m.x) <= 60) return;
    m.moved = true;
    this.travel(x < m.x ? 1 : -1);
  }

  override pointerUp(id: number, x: number, y: number) {
    super.pointerUp(id, x, y);
    const m = this.dragged;
    this.dragged = null;
    if (!m || m.id !== id || m.moved) return;
    const plate = this.tray.child('go');
    if (plate && Math.abs(plate.x - x) < 232 && Math.abs(plate.y - y) < 34) return this.go();
    const stop = this.tray.children.find(n => n.name !== 'go' && n.name && Math.hypot(n.x - x, n.y - y) < 46);
    if (stop) return Number(stop.name) === this.level ? this.go() : this.choose(Number(stop.name));
    const i = this.posters.map((p, i) => ({ p, i })).sort((a, b) => b.p.z - a.p.z).find(({ p }) => Math.abs(p.x - x) < 150 && Math.abs(p.y - y) < 210)?.i;
    if (i === undefined) return;
    if (i === this.land) this.go(); else this.travel(i - this.land);
  }
}

