import { scaleTo } from './actions';
import { canBuzz } from './controls';
import { d, ink } from './ink';
import { Band, Label, Node, sprite } from './node';
import { progress } from '../progress';
import { sound } from './sound';

/** The outline of a rectangle with round corners, about the middle. */
export function rounded(w: number, h: number, r: number): number[] {
  const points: number[] = [];
  for (const [x, y, from] of [[1, 1, 0], [-1, 1, 1], [-1, -1, 2], [1, -1, 3]]) for (let k = 0; k <= 8; k++) {
    const a = (from + k / 8) * Math.PI / 2;
    points.push(x * (w / 2 - r) + Math.cos(a) * r, y * (h / 2 - r) + Math.sin(a) * r);
  }
  return points;
}

/** A label, a picture or both, on a pill of ink. */
export class PosterButton extends Node {
  private readonly ring = new Band(ink(0xffd25e));
  private readonly area: [number, number];
  private held = false;

  constructor(title: string, private readonly action: () => void,
    { style = 'plain', width = 300, height = 64, picture }: { style?: 'main' | 'plain' | 'round'; width?: number; height?: number; picture?: Node } = {}) {
    super();
    this.area = [width, height];
    this.add(sprite(`button ${style} ${d(width)} ${d(height)}`));
    this.ring.points = rounded(width + 10, height + 10, style === 'round' ? height / 2 + 5 : 20);
    this.ring.widths = 2;
    this.ring.closed = true;
    this.ring.hidden = true;
    this.add(this.ring.at(0, 1, 1));
    if (picture) this.add(picture).z = 2;
    if (title) this.add(new Label(title, Math.min(30, height * 0.44), { font: 'heavy', up: 'center' }).at(0, 1, 2));
  }

  set focused(on: boolean) { this.ring.hidden = !on; }
  get down() { return this.held; }
  set down(on: boolean) { if (on !== this.held) { this.held = on; this.run(scaleTo(on ? 0.94 : 1, 0.07)); } }

  holds(x: number, y: number) {
    const [px, py] = this.from(x, y);
    return Math.abs(px) < this.area[0] / 2 + 10 && Math.abs(py) < this.area[1] / 2 + 10;
  }
  fire() { sound.play('select'); this.action(); }
}

export const icon = (name: string, size = 30) => sprite(`icon ${name} ${d(size)} 1.0`);

/** A round button that switches a setting on and off. */
function toggle(setting: string): PosterButton {
  const picture = new Node(), off = icon('off');
  picture.add(icon(setting));
  picture.add(off).z = 1;
  off.hidden = progress.setting(setting);
  return new PosterButton('', () => {
    progress.set(setting, !progress.setting(setting));
    off.hidden = progress.setting(setting);
    sound.settingsChanged();
  }, { style: 'round', width: 62, height: 62, picture });
}

/** The whole screen for the game, where the browser can do that: an iPhone cannot, but the page can live on its home screen. */
const canFill = document.fullscreenEnabled === true;
export function fillScreen() {
  if (!canFill) return;
  if (document.fullscreenElement) void document.exitFullscreen();
  else void document.documentElement.requestFullscreen({ navigationUI: 'hide' }).then(() => (screen.orientation as { lock?: (o: string) => Promise<void> }).lock?.('landscape')).catch(() => {});
}
addEventListener('keydown', e => { if (e.code === 'KeyF' && !e.repeat && !e.metaKey && !e.ctrlKey) fillScreen(); });

export function settings(): PosterButton[] {
  const all = [toggle('music'), toggle('sound')];
  if (canBuzz) all.push(toggle('haptics'));
  if (canFill) all.push(new PosterButton('', fillScreen, { style: 'round', width: 62, height: 62, picture: icon('full') }));
  return all;
}

