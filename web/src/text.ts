import type { Device } from './engine/controls';

/** Everything the game says outside of the postcards, word for word as in TomVoyage/Text.swift: the lettering is painted there. */
export const text = {
  start: 'SET OFF', carryOn: 'TRAVEL ON', map: 'ALL DESTINATIONS', next: 'NEXT STOP', again: 'ONCE MORE', resume: 'CARRY ON', paused: 'A SHORT STOP',
  locked: 'Not on your ticket yet', palaceLocked: 'Opens when all five rays are yours',
  opening: [
    'Emperor Pavo has plucked the five golden rays from the sun. He says they suit him.',
    'He keeps one in every land, guarded by geese. Somebody should fetch them.',
    'Your ticket is enclosed. Wear a scarf.   Aunt Olive',
  ],
  ending: [
    'The five rays went back where they belong, and the sun came up on time.',
    'Emperor Pavo now sells postcards at the station. They are quite good.',
    "Come home soon, or don't. There is always another train.   Aunt Olive",
  ],
};

const names: Record<Device, Record<string, string>> = {
  touch: { move: 'the arrows', jump: 'the big button', up: 'up', down: 'down', drop: 'the down arrow' },
  keys: { move: 'the arrow keys', jump: 'space', up: 'the up arrow', down: 'the down arrow', drop: 'the down arrow with space' },
  pad: { move: 'the stick', jump: 'A', up: 'up', down: 'down', drop: 'down with A' },
};

/** Fills in how to move and jump with whatever the player is holding. Every sentence begins with a capital, also when a button's name comes first. */
export function card(words: string, device: Device): string {
  const filled = words.replace(/\{(move|jump|up|down|drop)\}/g, (_, k: string) => names[device][k]);
  let start = true, out = '';
  for (const c of filled) {
    const letter = /\p{L}/u.test(c);
    out += start && letter ? c.toUpperCase() : c;
    if (letter || /\p{N}/u.test(c)) start = false; else if ('.!?'.includes(c)) start = true;
  }
  return out;
}
