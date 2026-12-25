import { eased, forever, frames, group, moveBy, sequence, sway, turnTo } from '../engine/actions';
import { director } from '../engine/director';
import { Sprite, sprite } from '../engine/node';
import { find, pack } from '../engine/pictures';
import { sound } from '../engine/sound';
import { PosterButton } from '../engine/widgets';
import { levels } from '../levels';
import { progress } from '../progress';
import { text } from '../text';
import { GalleryScene } from './gallery';
import { PictureScene } from './menus';
import { soon } from './play';
import { StoryScene } from './story';

const pose = (i: number) => () => find(`big tom ${i}`)!;

export class TitleScene extends PictureScene {
  build() {
    sound.music('coral');
    this.when([this.behind('title')], () => {
      this.hang();
      this.furnish();
      // What comes next can be on its way already.
      sound.load();
      void pack(progress.started ? 'wall' : 'story').then(() => soon(levels[progress.latest])).catch(() => {});
    });
  }

  private furnish() {
    const { w, h } = this, balloon = this.add(sprite('balloon', [108, 180]).scale(0.62).at(w * 0.14, h * 0.74, 1));
    balloon.run(sway(group(moveBy(-46, 26, 4.4, eased), turnTo(0.03, 4.4, eased)), group(moveBy(46, -26, 4.4, eased), turnTo(-0.03, 4.4, eased))));
    const tom = this.add(new Sprite(pose(0)()).anchor(75 / 150, 26 / 150).at(w * 0.3, h * 0.2 - 2, 2));
    tom.run(forever(sequence(frames([0, 1, 2, 2, 4, 5].map(pose), 0.22), frames([0, 1, 3, 2, 4, 5].map(pose), 0.22))));

    const x = w * 0.66, voyage = sprite('word voyage'), fit = Math.min(1, w * 0.6 / voyage.w);
    for (const [n, y] of [[sprite('word tom'), 0.86], [voyage, 0.67], [sprite('motto'), 0.5]] as const) this.add(n.scale(fit).at(x, h * y, 5));

    const { started } = progress;
    this.put(new PosterButton(started ? text.carryOn : text.start, () => director.show(started ? new GalleryScene() : new StoryScene(false)), { style: 'main', width: 300, height: 72 }).at(x, h * 0.3, 6), this, { first: true });
    this.row(x, h * 0.3 - 92, 6);
  }
}
