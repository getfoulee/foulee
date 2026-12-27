#!/usr/bin/env bash
# Copies what the film borrows from the app into assets/app/ (not versioned):
# the DM Sans faces, the sports' illustrations, the brand mark and the icon.
# The app stays the only source: run this again when one of them changes.
set -euo pipefail
cd "$(dirname "$0")"
app=../../Foulee/Resources
out=assets/app
mkdir -p "$out/fonts" "$out/sports"

cp "$app/Fonts/DMSans-Regular.ttf" "$app/Fonts/DMSans-Bold.ttf" "$app/Fonts/OFL.txt" "$out/fonts/"
for set in "$app"/FouleeSports.xcassets/FouleeSport_*.imageset; do
  sport=$(basename "$set" .imageset)
  sport=${sport#FouleeSport_}
  cp "$set/$sport@3x.jpg" "$out/sports/$sport.jpg"
done
cp "$app/Assets.xcassets/FouleeMark.imageset/"*.svg "$out/"
cp "$app/Assets.xcassets/FouleeMarkOnInk.imageset/"*.svg "$out/"
icon=$(ls "$app"/Assets.xcassets/AppIcon.appiconset/*.png | head -1)
cp "$icon" "$out/app-icon.png"
ls "$out" "$out/sports" | tr '\n' ' '
