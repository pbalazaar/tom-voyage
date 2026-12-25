#!/bin/zsh
# Puts what is in build/web online at https://tom-voyage.vercel.app, for everyone who has the link.
# Needs the Vercel command line tool, signed in. Run Tools/web.sh first if pictures, sounds or levels have changed.
set -e
cd "${0:A:h}"
./build.sh
cd ../build/web
[[ -d .vercel ]] || vercel link --project tom-voyage --yes
# Linking leaves a key for the project next to the pages. It must never go along.
rm -f .env.local
vercel deploy --prod --yes
