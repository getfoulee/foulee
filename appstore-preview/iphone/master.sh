#!/usr/bin/env bash
# Renders the film and masters it to App Store Connect's app preview
# specification: 886 x 1920, 30 fps, H.264 High Profile Level 4.0 at about
# 11 Mbps, and a stereo 256 kbps AAC track at 48 kHz, 30 s.
#
#   ./master.sh          French and English
#   ./master.sh fr       French only
#
# The film's track (music and sounds) is computed first: tools/music.py needs
# numpy and scipy (PYTHON names the interpreter that has them).
set -euo pipefail
cd "$(dirname "$0")"

film=bouge
python=${PYTHON:-python3}
if [ "$#" -gt 0 ]; then
  locales=("$@")
else
  locales=(fr en)
fi
mkdir -p renders

./sync-assets.sh >/dev/null
"$python" tools/music.py "$film"

for locale in "${locales[@]}"; do
  raw="renders/raw-$film-$locale.mp4"
  out="renders/foulee-iphone-$film-$locale.mp4"

  npx --yes hyperframes@0.10.79 render --quality high \
    --variables "{\"locale\":\"$locale\"}" --strict-variables -o "$raw"

  # The picture from the render, the sound from the track itself: the master
  # does not depend on how the renderer mixed it.
  ffmpeg -y -loglevel error \
    -i "$raw" -i "audio/$film.wav" \
    -map 0:v:0 -map 1:a:0 -t 30 \
    -c:v libx264 -profile:v high -level:v 4.0 -pix_fmt yuv420p -r 30 \
    -b:v 11M -maxrate 12M -bufsize 24M -preset slow \
    -c:a aac -b:a 256k -ar 48000 -ac 2 \
    -movflags +faststart \
    "$out"

  echo "$out"
  ffprobe -v error -show_entries stream=codec_name,profile,level,width,height,r_frame_rate,channels,sample_rate:format=duration,size \
    -of compact "$out"
done
