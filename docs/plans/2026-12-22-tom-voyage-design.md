# Tom Voyage: design

A side-scrolling platformer in the spirit of a 2013 PC favourite about a treasure-hunting cat, rebuilt from
nothing in a 1930s travel-poster style. Approved on 2026-12-22: travel-poster look, native Apple app, five worlds and a
boss. It began with two levels in each world; the same day it grew to ten, as in the old game. An App Store release is possible later, so nothing here may come from the old game
except the kind of play: no names, characters, art, music, text or level layouts.

## Who and why

- **Tom Voyage** is a black tuxedo tomcat in a straw boater and a red scarf. He tours the world by balloon.
- **Emperor Pavo** is a vain peacock. He plucked the five golden rays from the sun, keeps one in every land, guarded
  by geese, and wears five golden plumes to match.
- **Aunt Olive**, a retired traveller, leaves postcards along the way. They are the hints.
- Every land is a travel poster with a railway line of ten stops. The last stop ends at its ray; the palace opens once all five are won.

"Tom Voyage" is a working title. It lives in `Text.swift` and the project file. Do a trademark search before release.

## Play

Run, jump, double jump, stomp, climb ladders, swing on ropes, swim with an air meter. Five hearts, no lives:
losing them all returns Tom to the last flag. A fall costs one heart and puts him back where he last stood safely.
Three stars and a trail of coins in every level.

Ten stops in every land. Each is built round one idea, and no two neighbours share it.

| Stop | Coral Bay | Ember Canyon | Mistwood | Mount Hush | Sands of Sol |
| --- | --- | --- | --- | --- | --- |
| 1 | Low Tide: jumping | Dust Road: crumbling ledges | Above the Clouds: caps and wind | Thin Ice: slippery ground | Caravan Road: rope chains |
| 2 | The Promenade: bouncing on heads | Armadillo Flats: living springs | Toad Hollow: hopping toads | Snowball Slope: rolling snowballs | The Bazaar: roofs and awnings |
| 3 | The Long Pier: two storeys | Vulture Pass: rope bridges | Cap to Cap: big bounces | The Cable Car: rides over a chasm | The Oasis: diving |
| 4 | Shipwreck: exploring a hull | The Old Mine: rides over lava | The Canopy: vines and branches | The Frozen Falls: a climb | The Flying Carpet: a long ride |
| 5 | Harbour Lights: ropes and ladders | High Mesa: lifts | Firefly Night: sun and moon blocks | The Crystal Cave: blocks on ice | Stairs of the Sun: boulders |
| 6 | The Lagoon: swimming | Geyser Field: steam | The Old Mill: water wheels | The Ice Fishers: under the ice | The Hall of Keys: three keys |
| 7 | The Big Wheel: a funfair | The Bell Foundry: blocks over lava | Bramble Wind: thorns and wind | The Goose Barracks: keys in a fort | The Sundial: wheels and blocks |
| 8 | Smugglers' Cave: dark, two keys | Rolling Stones: boulders | The Dark Wood: lantern light | The Toboggan Run: a fast ride | Moonlit Dunes: ropes and wind |
| 9 | The Regatta: a raft ride | Up the Chimney: rising lava | The Great Pine: a tall climb | Avalanche: run | The Sandstorm: run |
| 10 | The Lighthouse: a climb | The Furnace: everything, over lava | The Blue Grotto: a long dive | Night Climb: a tall climb | The Buried Court: everything |

Then the palace: Emperor Pavo, five hits while his beak is stuck, one golden plume each.

Rules that keep it fair: nothing spiky or hopping stands on a ledge narrower than five tiles; nothing spits where Tom
has to wait; a carriage comes back to wherever he is stranded; creatures he bounced on return when he falls; blocks that
take turns overlap for a moment; every chase has a flag halfway.

## Build

- `Core/` is the simulation: plain Swift, fixed 120 Hz steps, no frameworks, so a command-line bot can play it.
- `Art/` paints every sprite, landscape and letter with Core Graphics. Light always falls from the upper right; a
  form is its dark tone, with a lit copy slid towards the light and a speckled edge between them.
- `Scenes/` shows it with SpriteKit. `Audio/` plays effects and a small theatre band, which `Tools/Sound` mixes from
  recordings.
- One app target for iPhone, iPad and Mac. Touch, keyboard and controllers. Progress in UserDefaults.

## Checks

1. `Tools/bot.sh`: every star and exit reachable without losing a heart, the boss beatable. With `--hands` it also
   plays like somebody whose timing is a tenth of a second off, to find places that are too hard.
2. `Tools/sheets.sh`: art judged from rendered sheets and level views.
3. The bot's runs replayed in the real app: one level with `-run`, or the whole game from the title to the ending with
   `-tour`, keeping pictures (`Scenes/Debug.swift`).
4. Touch in the iPhone simulator, keys on the Mac.

## Before an App Store release

- Play every level on a real iPhone. The bot can tell whether a level is possible and roughly how hard it is, not
  whether it is fun.
- App Store Connect needs screenshots, a description and a privacy answer. The game collects nothing; the privacy
  manifest is in `TomVoyage/App`.
