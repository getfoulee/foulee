#!/usr/bin/env bash
# Renders the three films and masters each to App Store Connect's app preview
# specification: 30 fps, H.264 High Profile Level 4.0 at about 11 Mbps, and a
# stereo 256 kbps AAC track at 48 kHz, 30 s.
#
#   ./master.sh                        the three films, French and English
#   ./master.sh fr                     French only
#   FILMS="bouge" ./master.sh en       one film, in English
#   DEVICES="duo ipad" ./master.sh     for the iPhone Duo and the iPad
#
#   iphone   886 x 1920    the 6.9" iPhone (the default)
#   duo      886 x 1920    the iPhone Duo: the app on its inner screen
#   ipad     1200 x 1600   the 13" iPad: the same films in the iPad's frame
#
# The three films share one timeline (index.html): « Commence » from 0,
# « Bouge » from 30, « Progresse » from 60. Each is rendered as its own thirty
# seconds. A film's track (music and sounds) is computed first: tools/music.py
# needs numpy and scipy (PYTHON names the interpreter that has them). The
# track is the same on every device.
set -euo pipefail
cd "$(dirname "$0")"

python=${PYTHON:-python3}
read -r -a films <<< "${FILMS:-commence bouge progresse}"
read -r -a devices <<< "${DEVICES:-iphone}"
if [ "$#" -gt 0 ]; then
  locales=("$@")
else
  locales=(fr en)
fi
mkdir -p renders

./sync-assets.sh >/dev/null

# A track is computed again when its score or its film's cues have changed.
track() {
  local wav="audio/$1-$2.wav"
  if [ ! -f "$wav" ] || [ tools/music.py -nt "$wav" ] || [ "assets/$1.timing.js" -nt "$wav" ]; then
    "$python" tools/music.py "$1" "$2"
  fi
}
# The page itself plays the French tracks: they must be there for every render.
for film in commence bouge progresse; do
  track "$film" fr
done

for device in "${devices[@]}"; do
  # The iPad's frame is another size: the renderer reads it on the root
  # element, so the iPad gets a copy of the page that says 1200 x 1600.
  composition=()
  case "$device" in
    iphone | duo) ;;
    ipad)
      sed -e 's/data-width="886" data-height="1920" data-fps/data-width="1200" data-height="1600" data-fps/' index.html > ipad.html
      grep -q 'data-width="1200" data-height="1600"' ipad.html
      composition=(--composition ipad.html)
      ;;
    *) echo "unknown device: $device" >&2; exit 1 ;;
  esac

  for locale in "${locales[@]}"; do
    for film in "${films[@]}"; do
      case "$film" in
        commence) start=0 ;;
        bouge) start=30 ;;
        progresse) start=60 ;;
        *) echo "unknown film: $film" >&2; exit 1 ;;
      esac
      raw="renders/raw-$device-$film-$locale.mp4"
      out="renders/foulee-$device-$film-$locale.mp4"

      track "$film" "$locale"
      npx --yes hyperframes@0.10.79 render --quality high "${composition[@]}" \
        --start "$start" --end "$((start + 30))" \
        --variables "{\"locale\":\"$locale\",\"device\":\"$device\"}" --strict-variables -o "$raw"

      # The picture from the render, the sound from the track itself: the master
      # does not depend on how the renderer mixed it.
      ffmpeg -y -loglevel error \
        -i "$raw" -i "audio/$film-$locale.wav" \
        -map 0:v:0 -map 1:a:0 -t 30 \
        -c:v libx264 -profile:v high -level:v 4.0 -pix_fmt yuv420p -r 30 \
        -b:v 11M -maxrate 12M -bufsize 24M -preset slow \
        -c:a aac -b:a 256k -ar 48000 -ac 2 \
        -movflags +faststart \
        "$out"
      rm -f "$raw"

      echo "$out"
      ffprobe -v error -show_entries stream=codec_name,profile,level,width,height,r_frame_rate,channels,sample_rate:format=duration,size \
        -of compact "$out"
    done
  done
  rm -f ipad.html
done
