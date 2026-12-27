// The cues of the film « Bouge », in seconds from its start. The film
// (assets/bouge.js) places its pictures on them and the music (tools/music.py)
// its sounds: a beat is 0.5 s at 120 BPM, a bar 2 s.
//
// `marks` is when each kilometre is passed in French (Paris: one on the
// walk, three on the run) and each mile in English (New York: both on the run).
window.FouleeTiming = window.FouleeTiming || {};
window.FouleeTiming.bouge = {
  "duration": 30,
  "tap": 1.0,
  "wrist": 2.0,
  "map": 3.5,
  "walk": [4.0, 10.0],
  "watch": 10.0,
  "change": 11.0,
  "run": [14.0, 21.0],
  "marks": { "fr": [7.5, 15.0, 18.0, 20.5], "en": [14.25, 18.5] },
  "goal": 16.5,
  "stop": 22.0,
  "summary": 23.6,
  "scroll": 26.5,
  "end": 28.0
};
