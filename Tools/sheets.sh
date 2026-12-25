#!/bin/zsh
# Builds the sheet painter when the art has changed, then paints. Arguments: see Tools/Sheets/main.swift.
set -e
cd "${0:A:h}/.."
build="${TMPDIR:-/tmp}/tom-voyage-tools"
mkdir -p "$build"
sources=(TomVoyage/Core/*.swift TomVoyage/Levels/**/*.swift TomVoyage/Art/*.swift Tools/Sheets/main.swift)
if [[ ! -x "$build/sheets" || -n "$(find $sources -newer "$build/sheets")" ]]; then
    swiftc -O -wmo -swift-version 5 -o "$build/sheets" $sources
fi
exec "$build/sheets" "$@"
