import type { Node } from './node';
import type { Picture } from './pictures';

/** Something that happens to a node over some time. `start` hands back what has to be done at a moment from 0 to `time`. */
export interface Action {
  time: number;
  start(n: Node): (t: number) => void;
}

/** How a movement gathers and loses speed: SpriteKit's own curves, so that everything moves as it does in the app. */
export type Ease = (u: number) => number;
const even: Ease = u => u;
export const eased: Ease = u => u * u * (3 - 2 * u);
export const into: Ease = u => u * u * (2 - u);
export const out: Ease = u => 1 - into(1 - u);
/** Only at the end of its time. */
export const late: Ease = u => Math.max(0, u * 3 - 2);

/** From one value to another. */
function change(time: number, ease: Ease, begin: (n: Node) => (u: number) => void): Action {
  return { time, start(n) { const f = begin(n); return t => f(ease(time > 0 ? t / time : 1)); } };
}

/** Several of these add up when they run side by side. */
export const moveBy = (x: number, y: number, time: number, ease = even) => change(time, ease, n => {
  let last = 0;
  return u => { n.x += x * (u - last); n.y += y * (u - last); last = u; };
});
export const moveTo = (x: number, y: number, time: number, ease = even) => change(time, ease, n => {
  const x0 = n.x, y0 = n.y;
  return u => { n.x = x0 + (x - x0) * u; n.y = y0 + (y - y0) * u; };
});
export const turnBy = (a: number, time: number, ease = even) => change(time, ease, n => {
  let last = 0;
  return u => { n.turn += a * (u - last); last = u; };
});
export const turnTo = (a: number, time: number, ease = even) => change(time, ease, n => {
  const from = n.turn;
  return u => { n.turn = from + (a - from) * u; };
});
export const scaleXTo = (k: number, time: number, ease = even) => change(time, ease, n => {
  const from = n.sx;
  return u => { n.sx = from + (k - from) * u; };
});
export const scaleYTo = (k: number, time: number, ease = even) => change(time, ease, n => {
  const from = n.sy;
  return u => { n.sy = from + (k - from) * u; };
});
export const scaleTo = (k: number, time: number, ease = even) => group(scaleXTo(k, time, ease), scaleYTo(k, time, ease));
export const fadeTo = (alpha: number, time: number, ease = even) => change(time, ease, n => {
  const from = n.alpha;
  return u => { n.alpha = from + (alpha - from) * u; };
});
export const fadeIn = (time: number) => fadeTo(1, time);
export const fadeOut = (time: number) => fadeTo(0, time);

export const wait = (time: number): Action => ({ time, start: () => () => {} });
export const call = (f: (n: Node) => void): Action => ({ time: 0, start: n => () => f(n) });
export const gone = call(n => n.remove());
/** One picture after the other. */
export const frames = (pictures: (() => Picture)[], each: number): Action => ({
  time: pictures.length * each,
  start: n => t => n.wear(pictures[Math.min(pictures.length - 1, Math.floor(t / each))]()),
});

export function sequence(...parts: Action[]): Action {
  return {
    time: parts.reduce((sum, a) => sum + a.time, 0),
    start(n) {
      let i = 0, began = 0, run = parts[0].start(n);
      return t => {
        while (i < parts.length) {
          const long = parts[i].time;
          run(Math.min(t - began, long));
          if (t - began < long) return;
          began += long;
          i += 1;
          if (i < parts.length) run = parts[i].start(n);
        }
      };
    },
  };
}

export function group(...parts: Action[]): Action {
  return {
    time: Math.max(...parts.map(a => a.time)),
    start(n) {
      const runs = parts.map(a => a.start(n)), over = parts.map(() => false);
      return t => parts.forEach((a, i) => {
        if (over[i]) return;
        runs[i](Math.min(t, a.time));
        over[i] = t >= a.time;
      });
    },
  };
}

export function forever(a: Action): Action {
  return {
    time: Infinity,
    start(n) {
      let began = 0, run = a.start(n);
      return t => {
        while (t - began >= a.time) { run(a.time); began += a.time; run = a.start(n); }
        run(t - began);
      };
    },
  };
}

/** To and fro without end. */
export const sway = (...parts: Action[]) => forever(sequence(...parts));
