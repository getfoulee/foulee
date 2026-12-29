// The cues of the Reddit cut, in seconds, read by the film
// (assets/reddit.js) and by the music (tools/music.py). A beat is 0.5 s at
// 120 BPM, a bar 2 s. `cuts` is the edit of the three App Store films: where
// each piece starts here, which film, and the film's own seconds it plays.
window.FouleeTiming = window.FouleeTiming || {};
window.FouleeTiming.reddit = {
  "duration": 42,
  "run": 3.0,
  "later": 6.0,
  "figures": [6.5, 7.0, 7.5],
  "app": 10.0,
  "cuts": [
    [12.0, "commence", 11.0, 14.0],
    [15.0, "commence", 18.0, 22.0],
    [19.0, "bouge", 1.5, 6.5],
    [24.0, "bouge", 10.0, 13.0],
    [27.0, "bouge", 15.5, 18.5],
    [30.0, "bouge", 24.5, 27.5],
    [33.0, "progresse", 6.5, 9.5]
  ],
  "end": 36.0
};
