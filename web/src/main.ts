import { director } from './engine/director';
import { learnNumbers } from './engine/node';
import { pack, unpackOn } from './engine/pictures';
import { Screen } from './engine/screen';
import { levels } from './levels';
import { progress } from './progress';
import { GalleryScene } from './scenes/gallery';
import { PlayScene, rehearsal } from './scenes/play';
import { StoryScene } from './scenes/story';
import { TitleScene } from './scenes/title';

const page = document.documentElement;

async function begin() {
  const screen = new Screen(document.querySelector('canvas')!);
  unpackOn(screen);
  const start = await pack('start');
  learnNumbers(start);
  director.begin(screen);
  const art = start.want();
  await art;
  // For tests: #test reaches into the game from outside, #test=12 begins with a level, counted from 0.
  const [, test, level] = location.hash.match(/^#(test)(?:=(\d+))?$/) ?? [];
  if (test) Object.assign(window, { tom: { director, levels, progress, rehearsal, TitleScene, GalleryScene, StoryScene, PlayScene, pack } });
  if (level) director.show(new PlayScene(levels[Number(level)])); else if (!test) director.show(new TitleScene());
  page.classList.add('ready');
}

addEventListener('stranded', () => page.classList.add('stranded'));
begin().catch(e => { console.error(e); page.classList.add(String(e).includes('WebGL') ? 'old' : 'stranded'); });
