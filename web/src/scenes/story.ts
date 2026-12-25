import { call, fadeIn, sequence } from '../engine/actions';
import { director } from '../engine/director';
import { navy, night } from '../engine/ink';
import { area, Label, sprite } from '../engine/node';
import { pack } from '../engine/pictures';
import { sound } from '../engine/sound';
import { icon, PosterButton } from '../engine/widgets';
import { levels } from '../levels';
import { text } from '../text';
import { PictureScene } from './menus';
import { PlayScene, soon } from './play';
import { TitleScene } from './title';

/** Three pages from Aunt Olive, before the journey and after it. */
export class StoryScene extends PictureScene {
  constructor(private readonly ending: boolean, private page = 0) { super(); }

  private get words() { return this.ending ? text.ending : text.opening; }

  build() {
    if (this.ending) sound.music('coral'); else sound.music('palace', 'dusk');
    this.when([this.behind(`story-${this.ending}-${this.page}`), pack('story').then(p => p.want())], () => {
      this.hang();
      this.furnish();
      if (!this.ending) soon(levels[0]);
    });
  }

  private furnish() {
    const { w, h, page } = this, words = new Label(this.words[page], 30, { ink: navy, font: 'plain', up: 'center', width: Math.min(820, w - 200) });
    const high = words.tall + 56, wide = Math.min(900, w - 120);
    this.add(sprite(`page ${Math.trunc(high)} ${Math.trunc(wide)}`).at(w / 2, 52 + high / 2, 5));
    this.add(words.at(w / 2, 52 + high / 2, 6));
    if (this.ending && page === 2) {
      const bon = sprite('bon voyage');
      this.add(bon.scale(Math.min(1, w * 0.8 / bon.w)).at(w / 2, h * 0.8, 6));
    }
    this.put(new PosterButton('', () => this.turnOver(), { style: 'round', width: 72, height: 72, picture: icon('right', 30) }).at(w - 76 - director.safe.right, 88, 10), this, { first: true });
  }

  private turnOver() {
    if (this.page === this.words.length - 1) return director.show(this.ending ? new TitleScene() : new PlayScene(levels[0]));
    this.clearButtons();
    this.page += 1;
    const cover = this.add(area(night, this.w, this.h).anchor(0, 0).at(0, 0, 100));
    cover.alpha = 0;
    cover.run(sequence(fadeIn(0.2), call(() => this.rebuild())));
  }

  override pointerDown(id: number, x: number, y: number) {
    if (!super.pointerDown(id, x, y)) this.buttons[0]?.fire();
    return true;
  }
}
