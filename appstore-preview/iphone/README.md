# App previews, boards and store artwork: iPhone, iPhone Duo, iPad, Apple Watch

The App Store previews for the 6.9" iPhone, the iPhone Duo and the iPad,
boards to go with them, boards for the Apple Watch tab, and the two
artworks of the search results and of the product page's header, in French
and in English, in the app's new identity (ADR 0038: Encre, Piste, Lilas,
Soleil, Ivoire and DM Sans). Motion design at the sizes App Store Connect
takes, with music and sounds. It is a
[HyperFrames](https://hyperframes.heygen.com) project: HTML and GSAP,
rendered frame by frame to MP4. The iPhone Duo film next door
(`../iphone-duo/`) still shows the earlier look.

App Store Connect takes three previews a language: these are three films of
thirty seconds, one story in three parts.

| Film | What it tells |
|------|---------------|
| « Commence » | The setup's four screens, the home, the eighteen sports |
| « Bouge » | An outing: started on the wrist, a walk through town, a run in a park, the goal, the summary |
| « Progresse » | Foulée on the Home Screen and on the wrist, the week's Bilan, its picture shared as a story |

Each film is fifteen bars at 120 BPM: a bar is 2 s, a beat 15 frames. A
film's cues are in `assets/<film>.timing.js`, read by the film and by its
music alike.

## The three films

### « Commence »

| Time | Caption | What happens |
|------|---------|--------------|
| 0 – 2 s | (the title) | The icon, the name, « Bouge un peu, chaque jour. » |
| 2 – 10 s | Prêt en quatre écrans. | The cover, the favourite sports, the goal (20 to 30 minutes), the permissions |
| 10 – 16 s | Ton objectif, d'un coup d'œil. | The home, « 33 jours plus tard »: the goal's two tracks, the week |
| 16 – 24 s | 18 sports, un seul geste. | « Quel sport ? », then the eighteen illustrations |
| 24 – 30 s | Lance ta première sortie. | The home again: the button waits |

### « Bouge »

| Time | Caption | What happens |
|------|---------|--------------|
| 0 – 3.5 s | Lance ta sortie, au poignet. | A press on « Marche sur ta montre », the watch takes the outing |
| 4 – 10 s | Marche en ville. | The map follows the walk; the first kilometre |
| 10 – 14 s | Tu cours ? Ta montre suit. | The watch tells the run by itself: its border turns to the run's colour |
| 14 – 16.5 s | Course en forêt. | Round the lake |
| 16.5 – 21.5 s | Objectif atteint. | The day's 30 minutes are done; the camera draws back to the whole route |
| 22 – 24 s | 4,2 km en 38 min. | The outing ends |
| 24 – 30 s | Chaque portion compte. | The outing's detail: the route, the portions, the kilometres, the heart rate |

### « Progresse »

| Time | Caption | What happens |
|------|---------|--------------|
| 0 – 4 s | Toujours sous les yeux. | The widgets on the Home Screen, the complications on a watch face |
| 4 – 12 s | Ta semaine, du lundi au dimanche. | The app opens from its icon; « Ta semaine » opens the Bilan, down to the comparison with the week before |
| 12 – 22 s | Ta semaine, en story. | The share sheet, « Format story », « Partager »: the picture lands in a story |
| 22 – 30 s | (the last card) | The icon, the name, iPhone · Apple Watch · Garmin, « Sans compte, sans publicité. » |

## Three devices, the same films

The films are drawn once, on a stage of 886 × 1920, and shown on three
devices (`assets/setup.js`, `tools/devices.js`):

| Device | Preview | Boards | What changes |
|--------|---------|--------|--------------|
| `iphone` | 886 × 1920 | 1320 × 2868 | Nothing: the 6.9" iPhone is the stage |
| `duo` | 886 × 1920 | 2007 × 2853 | The app is laid out on the Duo's inner screen, 669 × 951 points (`assets/duo.css`) |
| `ipad` | 1200 × 1600 | 2064 × 2752 | The same stage, scaled to the frame's height and centred; the map and the grounds run to the frame's edges |

On the **iPhone Duo** the app follows ADR 0015: every screen keeps its
content in the reading column (640 points at most, 20 of gutter), a sheet is
a card set in from the sides and the top over the dimmed screen, and the
outing's detail has a wider route card. The Home Screen has six columns.
Nothing in a film's timeline names a place by hand: where a finger lands,
how far a sheet scrolls and where the watch comes to rest are read from the
page (`FouleeStage.spot`, `scrollTo`), so the same timeline plays on both
screens. App Store Connect takes the 6.9" iPhone's size for a Duo preview,
so the Duo is drawn inside it, like the film next door.

On an **iPad** Foulée is the iPhone app in compatibility mode
(`destinations: [.iPhone]`): there is no iPad layout to show. The iPad's
films and boards are therefore the iPhone's, in the iPad's frames, as the
captured iPad boards of `appstore-screenshots/` are the iPhone's captures
on the iPad's canvas (docs/RELEASE.md, section 9).

## The Reddit cut

`./reddit.sh` writes `renders/foulee-reddit-en.mp4`: 42 s in English at
1080 × 1350 (4:5, which fills a phone's feed), for a post on r/iosapps. It
is not an App Store preview: it opens on the maker's own story, plays
pieces of the three films and ends on the site's address. The edit is the
`cuts` table of `assets/reddit.timing.js`; `assets/reddit.js` moves the
films' playheads along it, and the track is its own (`tools/music.py
reddit en`). Its first frame is readable, since it is the post's picture.

## The boards

`node tools/boards.js` writes nine store boards a language, as PNG without
transparency: `renders/boards/<locale>/` at 1320 × 2868 for the 6.9"
iPhone, `renders/boards-duo/<locale>/` at 2007 × 2853 with `duo`,
`renders/boards-ipad/<locale>/` at 2064 × 2752 with `ipad`. A board is a
still of one of the films at a moment where the picture has settled, under a
caption of its own (the table at the top of the script): the films and the
boards show the same screens, drawn once. The numbers are the store's order.

| Board | Caption | Taken from |
|-------|---------|------------|
| `01_home` | Tes jours d'affilée, d'un coup d'œil. | « Progresse », the home after the outing |
| `02_live` | Ton parcours, ta sortie en direct. | « Bouge », the run on the map |
| `03_watch` | Tu cours ? Ta montre suit. | « Bouge », the change of sport |
| `04_outing` | Marche et course, chacune comptée. | « Bouge », the outing's detail |
| `05_summary` | Ta semaine, en un bilan. | « Progresse », the Bilan |
| `06_sports` | 18 sports, un seul geste. | « Commence », the illustrations |
| `07_story` | Ta semaine, en story. | « Progresse », the story |
| `08_widgets` | Toujours sous les yeux. | « Progresse », the Home Screen and the wrist |
| `09_goal` | Un objectif à ta mesure. | « Commence », the goal |

These boards are **not** the ones of `appstore-screenshots/`, which
`tools/compose_appstore_screenshots.swift` composes from real captures of
the app on a simulator (docs/RELEASE.md, section 9): they are drawn, like the
films, and written elsewhere so that neither set overwrites the other. For
the iPhone Duo, App Review asks for boards taken on the device or its
simulator (ADR 0015, D7): the drawn Duo boards do not replace the captured
ones.

## The search results' asset and the product page's header

From iOS 27 the App Store shows an artwork beside an app in the search
results and another at the top of its product page. `node tools/creative.js`
writes both, a language, into `renders/creative/<locale>/`, from
`creative.html`:

| File | Size | What it shows |
|------|------|---------------|
| `search-results.png` | 3840 × 2560 (3:2) | The promise beside the home's goal card: Apple asks this one to show the experience itself |
| `header.png` | 3840 × 1646 (21:9) | The mark and the promise, one idea |

The store crops both to the device and its orientation. What must be read
stays inside the art safe area of Apple's specification (2168 × 1030,
centred, for the search results; 1646 × 661 for the header); the sun and
the two tracks may be cut. Both are PNG without transparency, and one
artwork serves the iPhone and the iPad. They are uploaded in App Store
Connect under Product Page Information, « Header and Search Results », a
language at a time, and can be checked there in the preview for each device
and in Dark Mode before they are sent.

## The Apple Watch boards

`node tools/watch_boards.js` writes eight boards a language into
`renders/boards-watch/<locale>/`, 416 × 496, the size of a 46 mm watch
(Series 10 to 12) and the one `appstore-screenshots/watch/` already uses.
App Store Connect takes no preview video for the Apple Watch: its tab holds
boards only. The films show the watch on the iPhone's tab.

The boards are the blocks of `watch-boards.html`: a caption, and under it
the watch's screen at 1.4615 pixels a point, where the store's composer puts
its capture. The screens are redrawn from `FouleeWatch` and
`FouleeWatchWidget` (`assets/watch-app.css`, and `assets/watch.css` for the
« Séance » page). The watch keeps its own look: black, the system's rounded
figures, its purple accent, the minutes in green.

| Board | Caption | Screen |
|-------|---------|--------|
| `watch-01-today` | Tes jours d'affilée au poignet | The home: the streak, the day's tiles, « Démarrer » |
| `watch-02-session` | Ta sortie en direct | The « Séance » page on a walk |
| `watch-03-switch` | Tu cours ? Ta montre suit | The same page once the watch has told the run |
| `watch-04-map` | Ton parcours au poignet | The « Carte » page, the walk and the run in their colours |
| `watch-05-summary` | Marche et course, chacune comptée | The end of the session, scrolled to its line a sport |
| `watch-06-sports` | 18 sports, un seul geste | The sport list, scrolled to the sports |
| `watch-07-hydration` | Bois, d'un tap | The « Journée » page and its « J'ai bu » |
| `watch-08-face` | Toujours sous les yeux | The streak and the steps as complications |

What these boards cannot be sure of is what watchOS itself draws: the top
bar (the hour, the round buttons), the prominent buttons, the progress bars,
the page dots, the map and a complication's frame on a face are the
system's, redrawn here by eye. The face of `watch-08-face` is a plain one,
none of Apple's. Like the iPhone boards, they are kept apart from
`appstore-screenshots/`, whose captured set stays the reference.

## Where the films follow the app, and where they do not

The screens are redrawn from the SwiftUI code, not captured: sizes, colours
and strings follow `FouleeDesignSystem`, `Foulee/Features`, `FouleeWatch`
and `FouleeWidget`, the English comes from the string catalogs, and the day
is the screenshots' seed (Thursday 14 May, a goal of 30 minutes). When a
screen changes in the app, its rules change in `assets/app.css`.

Three things in « Bouge » follow the app rather than a storyboard. An outing
that changes sport is recorded by the Apple Watch (the iPhone shows it), so
the film starts on the wrist. The watch tells walking from running by
itself: nobody presses anything. And the live screen is dark and has no
ring: its goal is a line of text, « 5 min avant ton objectif ».

What is the film's own, not the app's:

- the figures under the map in « Bouge » are the live screen's (the sport,
  the duration, pace and distance, the goal line), set under a map that
  fills the frame; in the app they sit above a 210-point map card;
- one screen of the setup leaves to the left as the next arrives from the
  right; the app moves both on the trailing edge;
- the Home Screen, the watch face and the story of « Progresse » are drawn
  generic: a wallpaper in the app's colours and plain tiles where other apps
  would be, a plain face that is none of Apple's, a story with no network's
  name, mark or colours. The widgets are Foulée's, with the film's figures,
  and the complications are drawn as `FouleeWatchWidget` builds them (the
  streak, the steps' gauge);
- the SF Symbols are replaced by the sprite's icons (`assets/icons.js`) and
  the watch's rounded system face by DM Sans: only Apple's platforms carry
  them;
- on the iPhone Duo the screens follow ADR 0015's rules (the column, the
  sheets as cards), not captures of the Duo: the status bar's height, the
  camera in the glass, the route card's taller map and the Home Screen's six
  columns are drawn by eye.

## What is here

| Path | What |
|------|------|
| `index.html` | The three films' pictures, one section a film, on one timeline of 90 s |
| `assets/main.js` | Places each film's timeline: « Commence » from 0, « Bouge » from 30, « Progresse » from 60 |
| `assets/<film>.js`, `.timing.js`, `.css` | A film's timeline, its cues, its own styles |
| `assets/outing.js`, `outing.css` | The outing on its map: camera, route, markers, live figures |
| `assets/watch.css`, `story.css` | The Apple Watch; a story as any social app shows one |
| `assets/film.css` | The films' own look: the Encre ground, the captions, the iPhone, the stage |
| `assets/setup.js` | The frame and the device, set before a film builds its timeline; what a timeline reads from the page |
| `assets/duo.css` | The iPhone Duo: the device and the app on its inner screen |
| `assets/app.css` | The app redrawn in CSS at its own sizes, one CSS pixel a point of a 440 × 956 pt screen |
| `assets/icons.js` | The icons, one SVG sprite |
| `assets/i18n.js` | French is written in the HTML, the English sits in `data-en` |
| `assets/maps/` | Each city's map (`.svg`) and outing (`.route.js`), built from OpenStreetMap |
| `styleframes/*.html` | The four stills the look was agreed on |
| `watch-boards.html`, `assets/watch-app.css` | The Apple Watch boards and the watch app's screens |
| `reddit.sh`, `assets/reddit.*` | The cut made for Reddit |
| `creative.html` | The search results' asset and the product page's header |
| `tools/` | `fetch_map.py`, `build_map.py`, `music.py`, `devices.js`, `boards.js`, `watch_boards.js`, `creative.js`, `frames.js`, `styleframes.js` |
| `sync-assets.sh` | Copies DM Sans, the sports' illustrations, the mark and the icon from the app into `assets/app/` (not versioned) |
| `master.sh` | Computes the tracks, renders the films, writes the App Store masters |

## How a frame is made

What only moves or fades (a phone rising, a caption) is a GSAP tween. What
must be computed (the outing's clock, the camera, the watch's figures) is a
function of the film's time alone, called by the one tween that carries that
time (`assets/bouge.js`, `frame`). Nothing reads a clock or keeps a state
between two frames, so a frame is the same however the timeline reaches it.

The outing's clock runs in real time on the wrist and many times faster on
the map; it is laid out so that each kilometre, the change of sport and the
goal fall on a beat.

A film is shown only during its own thirty seconds: its section is hidden
outside them, and nothing inside sets itself visible.

## Two languages

French is written in the HTML. An element that reads differently in English
carries its English markup in `data-en`; `assets/i18n.js` swaps it in when
the root's `locale` variable is `en`. « Bouge » also changes its city, its
units and its cues: Paris and kilometres in French, New York and miles in
English.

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

`tools/music.py <film> <fr|en>` writes `audio/<film>-<locale>.wav`: an
original track at 120 BPM in D major, computed note by note (nothing
sampled, nothing downloaded), with the app's sounds on the film's cues: a
press, the wrist's tap, a bell at each kilometre, the goal's chime. The
three films share their instruments, their hook and their ending. About
-15 LUFS, the true peak under -1 dB. `tools/music.py extract` is the twelve
seconds the direction was agreed on.

App Store previews play muted until someone turns the sound on: the
captions carry the films without it.

## Working on it

Node 22, Python 3 with numpy, scipy and shapely, FFmpeg. Playwright for the
two preview tools.

```bash
./sync-assets.sh                               # once, and when the app's assets change
npx hyperframes@0.10.79 preview --background   # Studio, to watch and edit
npm run check                                  # lint, runtime, layout and timing checks
npx hyperframes@0.10.79 snapshot --at 6,42,78  # frames of the 90 s timeline
node tools/frames.js bouge 6,12,18 en          # a film's own seconds, quicker, in renders/frames/
node tools/frames.js bouge 6,12,18 fr duo      # the same on the iPhone Duo (or ipad)
node tools/boards.js                           # the store boards, in renders/boards/
node tools/boards.js duo                       # the iPhone Duo's, in renders/boards-duo/ (or ipad)
node tools/watch_boards.js                     # the Apple Watch boards, in renders/boards-watch/
node tools/creative.js                         # the store's two artworks, in renders/creative/
./master.sh                                    # the 6.9" iPhone's six masters, in renders/
FILMS="bouge" ./master.sh en                   # one of them
DEVICES="duo ipad" ./master.sh                 # the iPhone Duo's and the iPad's
```

`tools/frames.js` seeks the timeline in a plain browser and needs GSAP in
`cache/gsap.min.js` (the file the page's `<head>` names).

`check` passes. It still warns of what comes with the brief: the screens are
the app's size, under the film's reading floor.

The masters are not versioned, like `appstore-screenshots/`:
`renders/foulee-<device>-<film>-<locale>.mp4`, 886 × 1920 (1200 × 1600 for
the iPad), 30 fps, H.264 High Profile Level 4.0 at about 11 Mbps, stereo AAC
at 256 kbps and 48 kHz, 30 s. In Studio the device is the `device` variable;
`check` and `snapshot` look at the 6.9" iPhone.
The whole timeline rendered in one go (`npx hyperframes@0.10.79 render`) is
the three films end to end, 90 s.
