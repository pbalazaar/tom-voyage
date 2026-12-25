import { type Level, type Realm, levels, levelsOf } from './levels';

/** What the player has done so far. It stays in this browser. */
class Progress {
  private kept: { levels: Record<string, [stars: number, best: number]>; coins: number; everything: boolean; settings: Record<string, boolean> };
  private static readonly place = 'tom-voyage';

  constructor() {
    let kept = {};
    // Some pages may not keep anything; the game goes on without.
    try { kept = JSON.parse(localStorage.getItem(Progress.place) ?? '{}'); } catch { /* starts from the beginning */ }
    this.kept = { levels: {}, coins: 0, everything: false, settings: {}, ...kept };
  }
  private write() { try { localStorage.setItem(Progress.place, JSON.stringify(this.kept)); } catch { /* as above */ } }

  // Written down by name, so that the order of the journey can change.
  private log(level: number) { return this.kept.levels[levels[level].name] ?? [0, 0]; }

  finish(level: number, found: boolean[], coins: number, time: number) {
    const [stars, best] = this.log(level);
    this.kept.levels[levels[level].name] = [found.reduce((sum, got, i) => got ? sum | 1 << i : sum, stars), best > 0 ? Math.min(best, time) : Math.max(time, 0.01)];
    this.kept.coins += coins;
    this.write();
  }

  done(level: number) { return this.log(level)[1] > 0; }
  has(level: number, star: number) { return (this.log(level)[0] >> star & 1) === 1; }
  stars(some: Level[]) { return some.reduce((sum, l) => sum + [0, 1, 2].filter(k => this.has(l.id, k)).length, 0); }

  /** A level opens when the one before it is finished. */
  open(level: number) { return level === 0 || this.done(level - 1) || this.done(level) || this.everything; }

  /** A ticket for every train, to look at levels without playing up to them. Five taps on the star count switch it. */
  get everything() { return this.kept.everything; }
  set everything(on) { this.kept.everything = on; this.write(); }

  /** The first level that still has to be finished. */
  get latest() { return Math.max(0, levels.findIndex(l => !this.done(l.id))); }
  get started() { return levels.some(l => this.done(l.id)); }

  /** A land's ray is won in its last level. */
  ray(realm: Realm) { return this.done(levelsOf(realm).at(-1)!.id); }

  setting(key: string) { return this.kept.settings[key] ?? true; }
  set(key: string, on: boolean) { this.kept.settings[key] = on; this.write(); }
}

export const progress = new Progress();
