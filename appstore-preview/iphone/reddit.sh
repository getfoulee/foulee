#!/usr/bin/env bash
# Renders the cut made for Reddit (r/iosapps): the maker's story, pieces of
# the three App Store films, a last card. 1080 x 1350 (4:5, which fills a
# phone's feed), 42 s, English, with its own track.
#
#   ./reddit.sh          renders/foulee-reddit-en.mp4
#   ./reddit.sh page     only writes reddit.html, to look at it
#
# reddit.html is the films' page (index.html) with another frame, another
# length and assets/reddit.js in main.js's place.
set -euo pipefail
cd "$(dirname "$0")"
python=${PYTHON:-python3}

./sync-assets.sh >/dev/null
sed -e 's/data-duration="90" data-width="886" data-height="1920"/data-duration="42" data-width="1080" data-height="1350"/' \
  -e '/<audio id="track-/d' \
  -e 's#<link rel="stylesheet" href="assets/duo.css" />#&<link rel="stylesheet" href="assets/reddit.css" />#' \
  -e 's#<script src="assets/progresse.timing.js"></script>#&<script src="assets/reddit.timing.js"></script>#' \
  -e 's#assets/main.js#assets/reddit.js#' index.html > reddit.html
for word in 'data-duration="42"' 'assets/reddit.css' 'assets/reddit.timing.js' 'assets/reddit.js'; do
  grep -q "$word" reddit.html || { echo "reddit.html: $word is missing" >&2; exit 1; }
done
[ "${1:-}" = page ] && exit 0

mkdir -p renders
"$python" tools/music.py reddit en
npx --yes hyperframes@0.10.79 render --quality high --composition reddit.html \
  --variables '{"locale":"en"}' --strict-variables -o renders/raw-reddit.mp4
ffmpeg -y -loglevel error -i renders/raw-reddit.mp4 -i audio/reddit-en.wav \
  -map 0:v:0 -map 1:a:0 -t 42 \
  -c:v libx264 -profile:v high -pix_fmt yuv420p -r 30 -crf 17 -maxrate 14M -bufsize 28M -preset slow \
  -c:a aac -b:a 256k -ar 48000 -ac 2 -movflags +faststart renders/foulee-reddit-en.mp4
rm -f renders/raw-reddit.mp4 reddit.html
echo renders/foulee-reddit-en.mp4
