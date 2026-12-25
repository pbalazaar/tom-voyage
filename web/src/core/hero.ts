import { Box, vec } from './basics';
import { Tile } from './levelMap';

/** How Tom moves. Speeds are in tiles per second, forces in tiles per second squared. */
export const Feel = {
  run: 7.6, accelerate: 56, brake: 64,
  airAccelerate: 44, airBrake: 20,
  iceAccelerate: 15, iceBrake: 5,
  rise: 44, fall: 60, terminal: 20,
  jump: 16.6, airJump: 14.2, cut: 6,
  stomp: 12.5, stompHeld: 17, spring: 24.5, armadillo: 21.5,
  coyote: 0.10, buffer: 0.13,
  climb: 4.2, ropeClimb: 3, ropeUp: 12, ropeAcross: 3.2,
  swim: 4.8, swimForce: 26, sink: 1.3, stroke: 6.4, leap: 14.5,
  updraft: 8, updraftForce: 85,
  hearts: 5, shield: 1.8, breath: 20,
  width: 0.62, height: 1.3,
  /** From Tom's feet to his paws when he hangs on a rope. */
  reach: 1.2,
} as const;

export class Hero {
  p = vec();               // middle of the feet
  v = vec();
  facing = 1;
  mode: Hero.Mode = 'foot';
  grounded = false;
  surface: Tile = Tile.air;
  lift = -1;
  rope = -1;
  carry = 0;               // speed he took along from a moving lift
  grip = 0;                // distance from the rope's anchor
  airJump = true;
  coyote = 0;
  buffer = 0;
  rising = false;          // letting go of jump now would cut the jump short
  heldJump = false;
  stun = 0;
  shield = 0;
  grabPause = 0;
  timer = 0;
  hearts: number = Feel.hearts;
  air = 1;                 // breath left, 0 to 1
  underwater = false;
  fainted = false;
  safe = vec();

  get box(): Box { return Box.on(this.p.x, this.p.y, Feel.width, Feel.height); }
  get playing(): boolean { return this.mode !== 'lost' && this.mode !== 'won'; }
}

export namespace Hero {
  export type Mode = 'foot' | 'climb' | 'rope' | 'swim' | 'lost' | 'won';
}
