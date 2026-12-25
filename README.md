# Tom Voyage

A platformer for iPhone, iPad, Mac and the browser, painted like a set of 1930s travel posters. Tom, a black cat in a straw
boater, travels through five lands to fetch back the sun's golden rays from Emperor Pavo, a vain peacock.

**[Play it in the browser](https://tom-voyage.vercel.app)**

Fifty levels, ten in each land, and a boss. Run, jump, jump again in mid-air, land on heads, climb, swing on ropes and
swim. Ride rafts, cable cars, carpets and big wheels, find keys, step from sun blocks to moon blocks, and outrun lava,
an avalanche and a sandstorm. Three stars hide in every level, some of them behind walls that are not quite what they
seem.

![The title screen, the poster wall and seven of the levels](docs/look.jpg)

There is not a single picture or font file in the game: the code paints everything when it starts. The only pictures in
the project are the app icons, and `Tools/sheets.sh` paints those too. What one hears is real, though. Effects and music
are mixed from recordings of real instruments and things, all of them in the public domain. The app is about 23 MB, most
of it music.

## Playing

Open `TomVoyage.xcodeproj`, pick My Mac or a simulator, and press Run. Your own iPhone or iPad works too, once your team and
a bundle identifier are in `Config/Signing.local.xcconfig`; `Config/Signing.xcconfig` shows how. The project was made with
Xcode 27.2, and older ones are untried.

| | Touch | Keyboard | Controller |
| --- | --- | --- | --- |
| Move | arrows on the left | arrow keys or A D | stick or d-pad |
| Jump, swim up | anywhere on the right | space, Z or X | A or B |
| Ladders, ropes, water | extra arrows appear | up and down, or W S | stick or d-pad |
| Pause | button at the top | Esc or P | Menu |

Hold jump to go higher. Down and jump together drop through boards; on a touch screen, down is enough. Hearts run out,
lives don't: Tom comes back at the last flag.

Levels open one after the other. To look at any of them right away, tap or click the star count at the top right of the
poster wall five times. Five more taps lock them again.

## Finding your way in the code

| Folder | What it does |
| --- | --- |
| `TomVoyage/Core` | The rules of the game, in plain Swift. Knows nothing about graphics and always runs at 120 steps a second. |
| `TomVoyage/Levels` | The levels, drawn in characters: a folder for each land, a file for each level. `Atlas.swift` has them in order. The legend is at the top of `Core/LevelMap.swift`. |
| `TomVoyage/Art` | Paints everything with Core Graphics. `Scheme.swift` holds the colours of each land. |
| `TomVoyage/Audio` | Plays the effects (`Takes`) and the music (`Tunes`). `Tools/Sound` makes both. |
| `TomVoyage/Scenes` | Shows it all with SpriteKit: menus, the level, touch buttons. |
| `TomVoyage/Text.swift` | All words except the postcards, which are with their levels. |

After changing `project.yml`, run `xcodegen`.

## Changing a level

Edit the drawing in `TomVoyage/Levels`, then let the test bot play it. Levels are counted from 0 in the order of
`Atlas.swift`:

```bash
Tools/bot.sh 3
```

The bot plays by the game's own rules. It must reach every star and the way out without losing a heart, and it says
where it got stuck. Without a number it plays everything, in about half a minute.

A level can be possible and still be no fun. This also plays it with unsteady hands, which jump up to a tenth of a
second too early or late, and says how many hearts that costs and where:

```bash
Tools/bot.sh --hands 3
```

One to five hearts is about right, with flags along the way. A place where most tries fail needs a wider ledge.

To see a level without starting the game, whole (level 3, in rows of 60 tiles) or in part (from column 40, 24 tiles
wide):

```bash
Tools/sheets.sh level view.png 3 60 0.3
```

```bash
Tools/sheets.sh scene view.png 3 40 24 1
```

## Changing a sound

The effects are the work of a theatre drummer of the 1930s with a box of props, the music that of a small theatre band.
Both are recipes in Swift, and the instruments are recordings:

| File | What it does |
| --- | --- |
| `Tools/Sound/Drummer.swift` | One recipe for each effect: which recordings, how loud, how high, in how many takes. |
| `Tools/Sound/Tunes.swift` | The programme: 15 famous pieces, which bars, who plays what, how fast. |
| `Tools/Sound/Band.swift` | Reads the old scores, hands out the notes, balances the players and closes the loop. |
| `Tools/Sound/recordings.md` | Where the recordings and scores come from, and their licences. |

```bash
Tools/sound.sh
```

makes everything again, for the app and for the web version, in about a minute. It needs Xcode and `ffmpeg`. The first time
it fetches about 580 MB of recordings into `~/Library/Caches/tom-voyage`. Three more have to be saved by hand;
[recordings.md](Tools/Sound/recordings.md) says which and where. To hear a change quickly, name the part and the sounds, such
as `Tools/sound.sh effects jump coin` or `Tools/sound.sh tunes maple`, and look into `~/Library/Caches/tom-voyage/made`.

Which effect plays when is decided in `PlayScene.react`, which tune plays where in `Audio/Tunes.swift`. The web version
has the same in `web/src/scenes/play.ts` and `web/src/engine/sound.ts`.

## In the browser

`web` holds a second edition of the game that runs in every current browser, on computers, tablets and phones. Its rules
and scenes are written in TypeScript. Pictures, lettering and levels come from the app's own code, sounds and music from the
same recordings, so nothing exists twice that could look or sound different.

```bash
Tools/web.sh
```

makes everything, which takes a few minutes, and leaves a folder of plain files in `build/web`: 95 MB, of which a visitor
loads about 2 MB to begin with and 1 to 3 MB for each level. It needs Xcode, [Bun](https://bun.sh), `cwebp` and `ffmpeg`, and
the recordings from [Changing a sound](#changing-a-sound). Any web server can offer the folder. To try it on your Mac:

```bash
bun web/serve.ts
```

and open http://localhost:4173. It is online at https://tom-voyage.vercel.app; `web/vercel.json` asks search engines to leave
it out. This puts a new version there, if the Vercel project is yours:

```bash
web/online.sh
```

At another address, set `SITE=https://that.address/` for `web/build.sh`, so that messengers find the picture for a link.

| Folder | What it does |
| --- | --- |
| `web/src/core` | The rules, file by file as in `TomVoyage/Core`. |
| `web/src/engine` | Draws with WebGL, plays the sound, reads keys, fingers and controllers. |
| `web/src/scenes` | The same as `TomVoyage/Scenes`. |
| `Tools/Web` | Goes through all scenes of the app and writes down every picture and every text they ask for. |
| `Tools/WebRules` | Writes down the levels, and plays them to compare the two editions of the rules. |

After a change in `Art`, `Levels`, `Text.swift` or `Tools/Sound`, `Tools/web.sh` is all it takes; a new text belongs into `web/src/text.ts`
as well. After a change in `Core` or `Scenes`, change the same place in `web/src`, and let the two editions of the rules play against
each other. Every number has to be the same after every step, to the last bit:

```bash
Tools/web.sh check
```

Progress stays in the visitor's browser. `#test=12` at the end of the address begins with a level, counted from 0.

## Licence

Copyright © 2026 Paolo Miraka. Tom Voyage, the app and the web version alike, is free software under the
[GNU General Public License, version 3](LICENSE). Play it, change it and pass it on; what you pass on has to come with its
source and under the same licence. The recordings and scores behind the sounds are CC0 or in the public domain, and
[recordings.md](Tools/Sound/recordings.md) names them all.
