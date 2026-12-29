// The frames the films and the boards are drawn in, a device.
//
// `film` is the App Store's preview size; `board` the screenshot's. A board
// is photographed from a `view` in CSS pixels, and `shown` is how much of
// the stage's 1920 pixels of height it shows (assets/setup.js): down to the
// device's foot for a board with a device, the whole stage (`shownMap`) for
// one whose picture is the map.
module.exports = {
  iphone: {
    film: { width: 886, height: 1920 },
    board: { width: 1320, height: 2868, view: { width: 886, height: 1925 }, shown: 1925, shownMap: 1925 },
  },
  // The iPhone Duo's previews take the 6.9" iPhone's size; its boards are the
  // inner screen's, 2007 x 2853.
  duo: {
    film: { width: 886, height: 1920 },
    board: { width: 2007, height: 2853, view: { width: 1338, height: 1902 }, shown: 1680, shownMap: 1920 },
  },
  // On an iPad Foulée is the iPhone app: the same films and the same phone,
  // in the 13" iPad's frames.
  ipad: {
    film: { width: 1200, height: 1600 },
    board: { width: 2064, height: 2752, view: { width: 1440, height: 1920 }, shown: 1920, shownMap: 1920 },
  },
};
