import { type Node, Sprite } from '../engine/node';
import { drop, find, type Picture, single } from '../engine/pictures';
import { Scene } from '../engine/scene';
import { settings } from '../engine/widgets';
import { sliding } from './machines';

// The large pictures were painted for a few shapes of window. The nearest one is stretched a little.
const shapes = [[1150, 862], [1152, 720], [1280, 720], [1440, 720], [1560, 720], [1728, 720]], few = shapes.filter(([w]) => w !== 1440 && w !== 1728);

/** A scene in front of one large picture. */
export abstract class PictureScene extends Scene {
  private picture: Picture | null = null;
  private file = '';

  /** Loads the picture for this window; the one before goes as soon as it is there. */
  protected behind(name: string): Promise<void> {
    const far = ([w, h]: number[]) => Math.abs(Math.log(w / h / (this.w / this.h))), [w, h] = [...name.startsWith('story') ? few : shapes].sort((a, b) => far(a) - far(b))[0], file = `${name}-${w}x${h}.webp`;
    if (file !== this.file) {
      const old = this.picture;
      this.file = file;
      this.picture = single(file, w, h);
      if (old) void this.picture.sheet.want().then(() => drop(old));
    }
    return this.picture!.sheet.want();
  }

  /** Puts it up, with the grain of the paper over it. */
  protected hang(z = 0) {
    this.add(new Sprite(this.picture).size(this.w, this.h).anchor(0, 0)).z = z;
    const paper = find('paper');
    if (paper) this.add(sliding(new Sprite(paper).size(this.w, this.h).anchor(0, 0), this.w / paper.width, this.h / paper.height, 0, 0)).z = z + 0.5;
  }

  /** The round buttons for music, sound and the like, in a row. */
  protected row(x: number, y: number, z: number, parent: Node = this) {
    const all = settings();
    all.forEach((b, i) => this.put(b.at(x + (i - (all.length - 1) / 2) * 84, y, z), parent));
  }

  override left() { if (this.picture) drop(this.picture); this.picture = null; this.file = ''; }
}

