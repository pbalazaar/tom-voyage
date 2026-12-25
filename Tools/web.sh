#!/bin/zsh
# Makes the web version: build/web is a folder of plain files that any web server can offer.
#
#     Tools/web.sh             everything
#     Tools/web.sh pictures    only the pictures, words and scenery      (after a change in Art or Scenes)
#     Tools/web.sh levels      only the levels                           (after a change in Levels or Ground)
#     Tools/web.sh sound       only the music and the sounds             (the same as Tools/sound.sh)
#     Tools/web.sh code        only the program                          (after a change in web)
#     Tools/web.sh check       lets the rules of the app and of the web play against each other
#
# Needs Xcode, bun, cwebp and ffmpeg.
set -e
cd "${0:A:h}/.."
work="${TMPDIR:-/tmp}/tom-voyage-web"
made=web/generated
out=build/web
what=(${@:-pictures levels sound code})
mkdir -p "$work" "$made" "$out"

if [[ " $what " == *" pictures "* || " $what " == *" levels "* || " $what " == *" check "* ]]; then
    # The scenes as they are, only without secrets, so that every picture can be asked for.
    for f in PlayScene Menus Widgets HUD; do
        sed -E 's/private\(set\) //; s/private //; s/recorded == nil \? 1\.5 : 0\.1/0.0/' TomVoyage/Scenes/$f.swift > "$work/$f.swift"
    done
    sed -i '' 's/        let l = SKLabelNode(fontNamed: font)$/        let l = SKLabelNode(fontNamed: font); Paint.shared.labels.append(l)/' "$work/Widgets.swift"
    # The paper on the large pictures is laid over them in the browser: speckles are most of what would have to be loaded.
    sed -i '' 's/^        c\.paper()$/        if scale < 1 { c.paper() }/' "$work/Menus.swift"
    sed -n '/^extension SKSpriteNode/,$p' TomVoyage/Scenes/Paint.swift | { echo "import SpriteKit"; cat; } > "$work/Sprites.swift"
    game=($(find TomVoyage -name '*.swift' -not -name App.swift -not -name Sound.swift -not -name Paint.swift -not -name PlayScene.swift -not -name Menus.swift -not -name Widgets.swift -not -name HUD.swift))
    swiftc -O -wmo -swift-version 5 -o "$work/web" $game Tools/Web/*.swift "$work"/{PlayScene,Menus,Widgets,HUD,Sprites}.swift
    swiftc -O -wmo -swift-version 5 -o "$work/rules" TomVoyage/Core/*.swift TomVoyage/Levels/**/*.swift Tools/WebRules/main.swift
    "$work/rules" levels "$made/levels.json"
fi
[[ " $what " == *" sound "* ]] && Tools/sound.sh
[[ " $what " == *" pictures "* ]] && "$work/web" "$made" pictures
if [[ " $what " == *" levels "* ]]; then
    for part in "0 17" "17 34" "34 51"; do "$work/web" "$made" levels ${=part} & done
    wait
fi
if [[ " $what " == *" check "* ]]; then
    mkdir -p "$work/runs" "$work/traces"
    Tools/bot.sh --out "$work/runs" > /dev/null
    "$work/rules" trace "$work/runs" "$work/traces"
    bun web/test/rules.ts "$work/traces" "$work/rules"
fi
[[ " $what " == *" code "* ]] && web/build.sh
exit 0
