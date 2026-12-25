#!/bin/zsh
# Makes every sound of the game from recordings of real instruments and things, for the app and for the web version.
#
#     Tools/sound.sh             everything
#     Tools/sound.sh effects     only the effects      (after a change in Sound/Drummer.swift); names after it make only those
#     Tools/sound.sh tunes       only the music        (after a change in Sound/Tunes.swift);   names after it make only those
#     Tools/sound.sh web         packs what is there for the web version
#
# The first time it fetches the recordings and scores listed in Tools/Sound, about 500 MB, into ~/Library/Caches/tom-voyage.
# Three noises have to be saved by hand, see Tools/Sound/recordings.md. Needs Xcode and ffmpeg.
set -e
cd "${0:A:h}/.."
store=~/Library/Caches/tom-voyage
made="$store/made"
mkdir -p "$made" "$store/scores" "$store/recordings" TomVoyage/Audio/Takes TomVoyage/Audio/Tunes web/generated

todo="$made/fetch.txt"
: > "$todo"
while IFS=$'\t' read -r repo file; do
    [[ -s "$store/recordings/${repo:t}/$file" ]] && continue
    print -r -- "url = \"https://raw.githubusercontent.com/$repo/HEAD/${${file// /%20}//\#/%23}\"" >> "$todo"
    print -r -- "output = \"$store/recordings/${repo:t}/$file\"" >> "$todo"
done < Tools/Sound/recordings.tsv
while read -r score; do
    [[ -s "$store/scores/${score:t}" ]] && continue
    print -r -- "url = \"https://www.mutopiaproject.org/ftp/$score\"" >> "$todo"
    print -r -- "output = \"$store/scores/${score:t}\"" >> "$todo"
done < Tools/Sound/scores.txt
if [[ -s "$todo" ]]; then
    echo "fetching $(grep -c '^url' "$todo") files"
    curl --parallel --parallel-max 12 --fail --silent --show-error --create-dirs --retry 3 -K "$todo"
fi
[[ -d "$store/scores/anitra" ]] || unzip -oq "$store/scores/03-anitrasdance-mids.zip" -d "$store/scores/anitra"
# macOS does not read every kind of file.
for f in "$store"/recordings/kenney-*/**/*.ogg(N); do [[ -s "${f:r}.wav" ]] || ffmpeg -nostdin -loglevel error -y -i "$f" -c:a pcm_s16le "${f:r}.wav"; done
for f in splash-small-1529 splash-big-1519 water-bubbles-0150; do
    [[ -s "$store/recordings/bigsoundbank/$f.wav" ]] || { echo "missing: $f.wav, see Tools/Sound/recordings.md"; exit 1 }
done

swiftc -O -wmo -swift-version 5 -o "$made/sound" Tools/Sound/*.swift
what=(${1:-effects tunes web})
[[ $# -gt 0 ]] && shift
if [[ " $what " == *" effects "* ]]; then
    "$made/sound" "$made/effects" effects $@
    for f in "$made"/effects/*.wav; do echo "$f"; done | xargs -P 8 -I{} sh -c 'afconvert -f m4af -d aac -b 256000 -q 127 -s 0 "$1" "TomVoyage/Audio/Takes/$(basename "$1" .wav).m4a"' _ {}
fi
if [[ " $what " == *" tunes "* ]]; then
    "$made/sound" "$made/tunes" tunes $@
    for f in "$made"/tunes/*.wav; do echo "$f"; done | xargs -P 8 -I{} sh -c 'afconvert -f m4af -d aac -b 128000 -q 127 -s 1 "$1" "TomVoyage/Audio/Tunes/$(basename "$1" .wav).m4a"' _ {}
fi
if [[ " $what " == *" web "* ]]; then
    mkdir -p "$made/mp3"
    for f in "$made"/effects/*.wav; do echo "$f"; done | xargs -P 8 -I{} sh -c 'ffmpeg -nostdin -loglevel error -y -i "$1" -af adelay=10:all=1 -c:a libmp3lame -q:a 5 -compression_level 0 -map_metadata -1 "'"$made"'/mp3/$(basename "$1" .wav).mp3"' _ {}
    for f in "$made"/tunes/*.wav; do echo "$f"; done | xargs -P 8 -I{} sh -c 'ffmpeg -nostdin -loglevel error -y -i "$1" -c:a libmp3lame -abr 1 -b:a 104k -compression_level 0 -map_metadata -1 "web/generated/$(basename "$1" .wav).mp3"' _ {}
    "$made/sound" "$made" pack web/generated/sounds.pack
fi
