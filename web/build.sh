#!/bin/zsh
# Puts the web version together in build/web, from the program here and from what Tools/web.sh has made in web/generated.
set -e
cd "${0:A:h}"
out=../build/web
mkdir -p "$out/art"
# Changes whenever a picture or a sound does, so that no browser shows old ones.
version=$(cat generated/*.pack generated/*.webp generated/*.mp3 | shasum | cut -c1-8)
bun build src/main.ts --outfile "$out/game.js" --target browser --minify --define VERSION="\"$version\""
# Messengers want the whole address of the picture that goes with a link.
sed "s/game\.js/game.js?$(shasum "$out/game.js" | cut -c1-8)/; s|content=\"art/|content=\"${SITE:-https://tom-voyage.vercel.app/}art/|" index.html > "$out/index.html"
cp site.webmanifest vercel.json "$out/"
rsync -a --delete --include='*.pack' --include='*.webp' --include='*.mp3' --exclude='*' generated/ "$out/art/"
icons=../TomVoyage/App/Assets.xcassets/AppIcon.appiconset
for n in 180 192 512; do sips -Z $n "$icons/ios.png" --out "$out/art/icon-$n.png" > /dev/null; done
cp card.jpg "$out/art/"
du -sh "$out" | cut -f1
