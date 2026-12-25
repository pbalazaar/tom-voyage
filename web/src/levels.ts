import drawn from '../generated/levels.json';
import { LevelMap, type Drawing } from './core';

/** The places Tom visits, in his order. Each has its own posters, creatures and music. */
export const realms = ['coral', 'ember', 'mist', 'hush', 'sol', 'palace'] as const;
export type Realm = (typeof realms)[number];

export const realmName: Record<Realm, string> = {
  coral: 'Coral Bay',
  ember: 'Ember Canyon',
  mist: 'Mistwood',
  hush: 'Mount Hush',
  sol: 'Sands of Sol',
  palace: 'Peacock Palace',
};

/** How a level looks, apart from its realm: the time of day, or a place under a roof. */
export type Mood = 'day' | 'dusk' | 'cave' | 'night';

export interface Level {
  id: number;
  realm: Realm;
  name: string;
  mood: Mood;
  /** Only what is close to Tom can be seen. */
  dark: boolean;
  map: LevelMap;
  /** Aunt Olive's postcards, in the order their ? signs appear from left to right. */
  cards: string[];
}

/** Every level, in the order Tom travels: ten in each land, then the palace. A map is put together when it is needed. */
export const levels: Level[] = (drawn as (Omit<Level, 'id' | 'map'> & { map: Drawing })[]).map((l, id) => {
  let map: LevelMap | undefined;
  return { ...l, id, get map() { return map ??= new LevelMap(l.map); } };
});

export const levelsOf = (realm: Realm): Level[] => levels.filter(l => l.realm === realm);
