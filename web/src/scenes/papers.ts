import { call, fadeIn, group, into, moveBy, out, scaleTo, sequence, wait } from '../engine/actions';
import { navy, night } from '../engine/ink';
import { area, Count, Label, Node, Sprite, sprite } from '../engine/node';
import { drop, type Picture, single } from '../engine/pictures';
import { bump, sound } from '../engine/sound';
import { type Level, realmName } from '../levels';

/** The ticket that covers the screen while a level is being loaded. It has a small file of its own, so that there is something to look at first. */
export class Ticket extends Node {
  readonly shown: Promise<void>;
  private readonly picture: Picture;

  constructor(level: Level, w: number, h: number) {
    super();
    this.picture = single(`ticket-${level.id}.webp`, 820, 330);
    this.add(area(night, w, h).anchor(0, 0));
    const t = this.add(new Sprite(this.picture).at(w / 2, h / 2 + 14, 1).scale(0.94));
    t.turn = 0.02;
    t.alpha = 0;
    // Without it the journey goes on all the same.
    const there = this.picture.sheet.want().then(() => t.run(group(fadeIn(0.12), scaleTo(1, 0.5, out))), () => {});
    this.shown = Promise.race([there, new Promise<void>(done => setTimeout(done, 3000))]);
  }
  letGo() { drop(this.picture); }
}

/** A page of Tom's passport, stamped when he arrives. */
export class Passport extends Node {
  private readonly stars: [Sprite, boolean][] = [];
  private readonly stamp: Sprite;

  constructor(level: Level, found: boolean[], coins: number, all: number, time: number) {
    super();
    const land = realmName[level.realm];
    this.add(sprite(`passport ${level.realm}`));
    this.add(sprite('arrived').at(-186, 132, 1));
    this.add(new Label(level.name === land ? level.name : `${level.name}\n${land}`, 25, { ink: navy, up: 'top', width: 330 }).at(-186, 84, 1));
    found.forEach((got, i) => {
      const x = -186 + (i - 1) * 92, s = sprite('star').at(x, -22, 2);
      this.add(sprite('star outline').at(x, -22, 1));
      s.alpha = 0;
      this.stars.push([this.add(s), got]);
    });
    if (all > 0) {
      this.add(sprite('coin 0').at(-300, -112, 1));
      this.add(new Count(`${coins} of ${all}`, 28, { ink: navy, align: 'left' }).at(-272, -122, 1));
    }
    const seconds = Math.trunc(time);
    this.add(new Count(`${Math.trunc(seconds / 60)}:${`${seconds % 60}`.padStart(2, '0')}`, 28, { ink: navy, align: 'right' }).at(-70, -122, 1));
    this.stamp = this.add(sprite(`stamp ${level.id}`).at(190, 0, 3));
    this.stamp.turn = 0.2;
    this.stamp.alpha = 0;
  }

  reveal() {
    this.stars.forEach(([s, got], i) => {
      if (got) s.scale(2.2).run(sequence(wait(0.35 + i * 0.22), group(fadeIn(0.08), scaleTo(1.16, 0.18, into)), call(() => sound.play('shine', 1, i))));
    });
    this.stamp.scale(2.4).run(sequence(wait(1.15), group(fadeIn(0.06), scaleTo(1, 0.12, into)), call(() => {
      sound.play('stamp');
      bump(1);
      this.run(sequence(moveBy(0, -8, 0.04), moveBy(0, 8, 0.1)));
    })));
  }
}
