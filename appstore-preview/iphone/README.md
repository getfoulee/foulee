# App preview: iPhone 6.9"

The App Store previews for the 6.9" iPhone, in French and in English, in the
app's new identity (ADR 0038: Encre, Piste, Lilas, Soleil, Ivoire and
DM Sans). Motion design at 886 × 1920, the size App Store Connect takes, with
sound. The iPhone Duo film next door (`../iphone-duo/`) still shows the
earlier look.

**Where it stands: the style frames and twelve seconds of music.** The films
themselves (three of thirty seconds a language: « Commence », « Bouge »,
« Progresse ») come once the look is agreed.

## What is here

| Path | What |
|------|------|
| `styleframes/*.html` | Four stills, each in both languages: the home, the outing on its map (Paris in French, New York in English), the Bilan, the week shared as a story |
| `assets/film.css` | The film's own look: the Encre ground, the captions, the iPhone |
| `assets/app.css` | The app redrawn in CSS at its own sizes, one CSS pixel a point of a 440 × 956 pt screen |
| `assets/icons.js` | The icons, one SVG sprite: they stand in for the app's SF Symbols |
| `assets/i18n.js` | French is written in the HTML, the English sits in `data-en` |
| `assets/maps/` | Each city's map (`.svg`) and outing (`.route.js`), built from OpenStreetMap |
| `tools/` | `fetch_map.py`, `build_map.py`, `music.py`, `styleframes.js` |
| `sync-assets.sh` | Copies DM Sans, the sports' illustrations, the mark and the icon from the app into `assets/app/` (not versioned) |

The screens are redrawn from the SwiftUI code, not captured: sizes, colours
and strings follow `FouleeDesignSystem` and `Foulee/Features`, the English
comes from the string catalogs, and the figures from the screenshots' seed
(Thursday 14 May, 34 days in a row, 42 minutes for a goal of 30). When a
screen changes in the app, its rules change in `assets/app.css`.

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
turned so that the outing climbs the frame; one unit is one metre.

The data is © OpenStreetMap contributors, under the ODbL: every picture of
the map carries « © OpenStreetMap ».

## The music

`tools/music.py extract` writes `audio/extract.wav`: an original track at
120 BPM in D major, computed note by note (nothing sampled, nothing
downloaded), mastered to about -15 LUFS. A beat is 15 frames at 30 fps and a
bar is 2 s, so the films' cuts can sit on the bars.

## Working on it

Node 22 with Playwright, Python 3 with numpy, scipy and shapely, FFmpeg.

```bash
./sync-assets.sh                    # once, and when the app's assets change
node tools/styleframes.js           # renders/styleframes/*.png, both languages
python3 tools/music.py extract      # audio/extract.wav
python3 tools/fetch_map.py paris && python3 tools/build_map.py paris
```

A still opens in a browser as it is; add `?locale=en` for the English.
