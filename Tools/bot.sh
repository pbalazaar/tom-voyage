#!/bin/zsh
# Builds the test bot when the rules or levels have changed, then lets it play. Arguments: see Tools/Bot/main.swift.
set -e
cd "${0:A:h}/.."
build="${TMPDIR:-/tmp}/tom-voyage-tools"
mkdir -p "$build"
sources=(TomVoyage/Core/*.swift TomVoyage/Levels/**/*.swift Tools/Bot/main.swift)
if [[ ! -x "$build/bot" || -n "$(find $sources -newer "$build/bot")" ]]; then
    swiftc -O -wmo -swift-version 5 -o "$build/bot" $sources
fi
exec "$build/bot" "$@"
