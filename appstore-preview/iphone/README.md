# App preview: iPhone 6.9"

The App Store previews for the 6.9" iPhone, in French and in English, in the
app's new identity (ADR 0038: Encre, Piste, Lilas, Soleil, Ivoire and
DM Sans). Motion design at 886 × 1920, the size App Store Connect takes, with
music and sounds. It is a [HyperFrames](https://hyperframes.heygen.com)
project: HTML and GSAP, rendered frame by frame to MP4. The iPhone Duo film
next door (`../iphone-duo/`) still shows the earlier look.

Three films of thirty seconds are planned, one story in three parts:
« Commence » (the setup, the home, the sports), « Bouge » (an outing) and
« Progresse » (the week and its story).

**Where it stands: « Bouge » is made, in French.** Its English cut, and the
two other films, come next.

## « Bouge »

Fifteen bars at 120 BPM: a bar is 2 s, a beat 15 frames. The cues are in
`assets/bouge.timing.js`, read by the film and by the music alike.

| Time | Caption | What happens |
|------|---------|--------------|
| 0 – 3.5 s | Lance ta sortie, au poignet. | The home, a press on « Marche sur ta montre », the watch takes the outing |
| 4 – 10 s | Marche en ville. | The map follows the walk down avenue Daumesnil; the first kilometre |
| 10 – 14 s | Tu cours ? Ta montre suit. | The watch tells the run by itself: its border turns to the run's colour |
| 14 – 16.5 s | Course en forêt. | Round the lac Daumesnil |
| 16.5 – 21.5 s | Objectif atteint. | The day's 30 minutes are done; the camera draws back to the whole route |
| 22 – 24 s | 4,2 km en 38 min. | The outing ends |
| 24 – 30 s | Chaque portion compte. | The outing's detail: the route, the portions, the kilometres |

Three things in it follow the app rather than the first storyboard. An
outing that changes sport is recorded by the Apple Watch (the iPhone shows
it), so the film starts on the wrist. The watch tells walking from running
by itself: nobody presses anything. And the live screen is dark and has no
ring: its goal is a line of text, « 5 min avant ton objectif ».

The figures on the map are the live screen's own (the sport, the duration,
pace and distance, the goal line), set under the map for the film; in the
app they sit above a 210-point map card.

## What is here

| Path | What |
|------|------|
| `index.html` | « Bouge »: its pictures |
| `assets/bouge.js` | Its timeline |
| `assets/bouge.timing.js` | Its cues, in seconds |
| `assets/outing.js`, `outing.css` | The outing on its map: camera, route, markers, live figures |
| `assets/watch.css` | The Apple Watch and its « Séance » page |
| `assets/film.css` | The film's own look: the Encre ground, the captions, the iPhone |
| `assets/app.css` | The app redrawn in CSS at its own sizes, one CSS pixel a point of a 440 × 956 pt screen |
| `assets/icons.js` | The icons, one SVG sprite: they stand in for the app's SF Symbols |
| `assets/i18n.js` | French is written in the HTML, the English sits in `data-en` |
| `assets/maps/` | Each city's map (`.svg`) and outing (`.route.js`), built from OpenStreetMap |
| `styleframes/*.html` | The four stills the look was agreed on |
| `tools/` | `fetch_map.py`, `build_map.py`, `music.py`, `frames.js`, `styleframes.js` |
| `sync-assets.sh` | Copies DM Sans, the sports' illustrations, the mark and the icon from the app into `assets/app/` (not versioned) |
| `master.sh` | Computes the track, renders the film, writes the App Store master |

The screens are redrawn from the SwiftUI code, not captured: sizes, colours
and strings follow `FouleeDesignSystem`, `Foulee/Features` and `FouleeWatch`,
the English comes from the string catalogs, and the day is the screenshots'
seed (Thursday 14 May, 30 minutes to do, 4 already done). When a screen
changes in the app, its rules change in `assets/app.css`.

Two things only Apple's platforms carry are replaced: the SF Symbols by the
sprite's icons, and the watch's rounded system face by DM Sans.

## How a frame is made

What only moves or fades (a phone rising, a caption) is a GSAP tween. What
must be computed (the outing's clock, the camera, the watch's figures) is a
function of the film's time alone, called by the one tween that carries that
time (`assets/bouge.js`, `frame`). Nothing reads a clock or keeps a state
between two frames, so a frame is the same however the timeline reaches it.

The outing's clock runs in real time on the wrist and many times faster on
the map; it is laid out so that each kilometre, the change of sport and the
goal fall on a beat.

## The maps

Both outings are a walk through town, then a run in a park, 4.2 km (2.6 mi)
each, on real streets and paths:

- **Paris**: avenue Daumesnil to the Porte Dorée, then once round the lac
  Daumesnil in the bois de Vincennes.
- **New York**: up Broadway and along West 90th Street, then round the
  Central Park reservoir.

`tools/fetch_map.py <city>` downloads the area from the OpenStreetMap API
into `cache/`. `tools/build_map.py <city>` finds the way between the
waypoints on OpenStreetMap's own network, fits the film's portrait frame
around the route, and writes the picture and the route. Each picture is
turned so that the outing climbs the frame; one unit is one metre. The
summary's route card turns it back, north at the top, as the app shows it.

The data is © OpenStreetMap contributors, under the ODbL: every picture of
the map carries « © OpenStreetMap ».

## The music and the sounds

`tools/music.py bouge` writes `audio/bouge.wav`: an original track at
120 BPM in D major, computed note by note (nothing sampled, nothing
downloaded), with the app's sounds on the film's cues: a press, the wrist's
tap, a bell at each kilometre, the goal's chime. About -15 LUFS, the true
peak under -1 dB. `tools/music.py extract` is the twelve seconds the
direction was agreed on.

App Store previews play muted until someone turns the sound on: the
captions carry the film without it.

## Working on it

Node 22, Python 3 with numpy, scipy and shapely, FFmpeg. Playwright for the
two preview tools.

```bash
./sync-assets.sh                         # once, and when the app's assets change
npx hyperframes@0.10.79 preview --background   # Studio, to watch and edit
npm run check                            # lint, runtime, layout and timing checks
npx hyperframes@0.10.79 snapshot --at 6,12,18  # frames to look at
node tools/frames.js bouge 6,12,18       # the same, quicker, in renders/frames/
./master.sh fr                           # renders/foulee-iphone-bouge-fr.mp4
```

`tools/frames.js` seeks the timeline in a plain browser and needs GSAP in
`cache/gsap.min.js` (the file the film's `<head>` names).

`check` still reports what comes with the brief: the screens are the app's
size, under the film's reading floor, and the scenes that wait off the
frame (the summary, the watch) count as overflow.

The masters are not versioned, like `appstore-screenshots/`: 886 × 1920,
30 fps, H.264 High Profile Level 4.0 at about 11 Mbps, stereo AAC at
256 kbps and 48 kHz, 30 s.
