# Privacy Policy — Foulée

_Last updated: December 25, 2026_

Foulée is a **local** app. It helps you keep up a streak of days in a row, whatever the
sport, from your activity data. **No data is sent to any server of ours, and
there is no account to create.** Everything stays on your devices: your iPhone,
your Apple Watch, and your Garmin watch if you install Foulée's Connect IQ app
on it. Only your settings and your session merges also go through **your
iCloud**, at Apple, to follow your other iPhones (see "iCloud").

## Health data (HealthKit)

With your permission, Foulée **reads** from the Health app: your steps, your
distance (on foot, cycling, swimming and on the slopes), your exercise minutes,
your active calories, your heart rate, the water you drank, your weight, your
workouts and their routes. During a ride on the Apple Watch, it also records
the speed, cadence and power a Bluetooth sensor sends, if you have one; during
a pool session, your lengths and your arm strokes. This data is used
only to show your statistics and your sessions in the app, and to work out your
streak. Your weight is used only to estimate the calories of a session started
on the iPhone; without it, the estimate assumes 70 kg. During an
outing started on the iPhone, if you paired a strap, an armband or earphones that
measure your heart rate, iOS saves it to Health and Foulée reads it to show it live. The
Hydration screen also shows each of the day's glasses with the name of the app
that logged it in Health.

Foulée also **writes** to the Health app, if you want it to: your sessions (as
workouts, with their route when they are outings recorded on the Apple Watch or the iPhone) and the
water you log in the hydration tracker. During a session started on the **Apple
Watch**, the watch also writes the samples taken during it, depending on the
sport: heart rate, active calories, steps, distance (on foot, cycling,
swimming or on the slopes), and, for a ride, the speed, cadence and power of a
Bluetooth sensor; for a swim, your arm strokes. A session started on the
iPhone writes only the workout itself and its route, so your steps and distance are not
counted twice. When you **undo a glass**, Foulée
deletes from Health the entry it has just written, and only that one: Health
does not let an app delete data written by another.
Likewise, "Supprimer la séance" in a session's detail exists only for a
session Foulée wrote, on the iPhone or the Apple Watch: the workout itself
leaves Health and Foulée's screens, with the samples Foulée wrote during it
(steps, distance, calories, heart rate). iOS then asks you for permission over
those samples; if you refuse, only the workout goes. The samples Health credits
to your watch itself stay in Health: Foulée may not remove them. A session
cancelled on the watch before it is saved is never written to Health.

When you **share a session** or your Bilan, Foulée draws the picture on
your iPhone and sends it only to whom you pick in the iOS share sheet. A
session's picture carries its sport, its day, two or three figures and its
route on the Apple Maps map, as in the session's detail: it shows where it
took place, start and finish included. To draw that map, your iPhone asks
Apple Maps for the tiles of the area covered, as for any map in the app.

You choose what the picture shows, in Settings › Display › "Shared route":
the full map; the map without the first and last 200 metres, nor any stretch
within 200 m, as the crow flies, of the start or the finish (so as not to
show where you start from, your home for instance, even if you pass it
again); or the route alone, with no map ("Route only"), and the map is then
not offered when sharing. When sharing, you can also put a photo in the background: you pick it
in the iOS picker, Foulée asks for no access to your photos, sees only that
one and does not keep it.

This health data **never leaves your devices**: it is passed on to no third
party. It lives in Apple's Health app, which you fully control; Foulée keeps
only the copies its screens need, on your devices: the widgets' copy, the
Garmin outings waiting for Health with their route, the sessions' detail
(sets, intervals) and, during an outing, the outing so far and its route. The
last three are described below.

The **widgets' copy** is what the app puts in its app group, on your iPhone,
so that its widgets can show it even with the screen locked: the day's figures
(steps, minutes, distance, active calories, water) and the time they were
read, your streak and the dates of the break under way, your goals
and your hydration settings, your walk / run choice, your outing window, the
sport "Démarrer" starts and the last weather shown (temperature and sky,
with its time, without your location). It does not leave your iPhone; deleting Foulée erases
it.

The Garmin outings waiting for Health and the sessions' detail are files of
the app, encrypted by iOS until the first unlock after a restart, like the
rest of its data. They are part of your iPhone's backup, so that a new iPhone
gets them back.

### Scheduled challenges

When you schedule a challenge from Settings › Your watch, Foulée asks, the first time, for
permission to schedule workouts. It then hands **WorkoutKit**, on your iPhone,
the challenge's sport, duration and time, so that it shows up in your Apple
Watch's Workout app. Nothing else is passed on, and nothing leaves your devices.
You can delete an upcoming challenge in the same place.

## Garmin watches

If you wear a Garmin watch, your data reaches Foulée **through the Health
app**, like all the rest: Garmin Connect writes it there, and Foulée reads it on
your device, whatever its source.

Foulée **never talks to Garmin's servers**: no Garmin account sign-in, no
Garmin API, no exchange with any server — neither ours nor Garmin's. The
promise stays the same — your health data **never leaves your devices**.

### The Foulée app for Garmin watches (Connect IQ)

Foulée also offers a small app to install **on the watch itself**, from the
Connect IQ Store. It is optional: without it, everything keeps working through
the Health app, as described above.

**What it reads on the watch** — only the day's counters the watch already
keeps (`ActivityMonitor`): your steps, your distance, your active minutes, your
vigorous active minutes and your calories. Outside a session, no GPS, no heart
rate, no sensor switched on for the occasion.

**During a session you start on the watch** — the watch records the activity
itself, with its own recorder, like its sports apps: the sport you chose,
duration, distance, **GPS position** and **heart rate**. The heart rate sensor
is only on from "Start" to "Save" or "Discard", and GPS only for an outdoor
sport (walk, run, hike, trail). The watch also notes Foulée's sport in the
activity's file, for Garmin Connect. A saved session goes to **Garmin Connect** like
any other activity from your watch, and Garmin Connect writes it to Health; a
discarded session leaves no trace. Of your position, Foulée's watch app keeps
only the session's route, thinned out, for your iPhone (see below): it stays on
the watch only until the iPhone receives it.

**During the session**, when your iPhone is in range, it also sends it, every
ten seconds as well as on pause, resume and finish, where the session stands:
the sport, time of the reading, duration, distance, steps, **current heart
rate**, paused or not, finished or not. The iPhone shows it on its session
screen and does not keep it once the session is over. Only the "finished" state
waits until the iPhone has received it, so that its screen does not stay open.

**What it sends** — a snapshot of these **five values**, plus the time of the
reading, the time your day starts on the watch (to count the values on the
right day when the watch and the phone are not in the same time zone), the
message type, the format's version number and a send number that lets the
iPhone ignore a snapshot it has already received. All of it goes **straight to
your iPhone over Bluetooth**, at most once every five minutes, and **only if
these values have changed** since the last send. When the phone is out of
range, the watch sends nothing and simply waits for the next chance.

**At the end of a saved session**, it also sends its summary: the sport, start
and end time, duration, distance, ascent and descent, steps and **the session's
route**, reduced to 64 points at most. The iPhone uses it to show the session and
its map until Garmin Connect writes it to Health, which receives it without a
route. The summary waits on the watch until the iPhone has received it (along
with session ends and glasses, the last thirty-two messages at most); heart rate
is not part of it. The iPhone keeps the route with the pending session, and
forgets it along with it.

**When you tap "Log a glass"** in the watch's menu, it sends the glass: its
time, its amount and an identifier. The watch cannot write to Health: the
iPhone writes it there, with that identifier, so that a glass received twice
only counts once.

**On your watch face**, if you add the "Foulee streak" complication, the watch
shows your streak. The complication is public, like the watch's own: any
installed watch face can read it. It does not leave the watch.

**What it receives** — from your iPhone, over the same Bluetooth link: your
streak, your step and minute goals, your walk / run choice and your hydration
settings (on or off, goal, glass size). That is what the Apple Watch already
receives. During a session, if you tap "Stop the session" on the iPhone, the
watch also receives the order to save it. The watch keeps the last state it
received to show it when the phone is out of range.

**What it does not send** — nothing goes to Garmin's servers, nor to ours (we
have none). There is no account to create in this app, no setting, and nothing
is stored anywhere but on the watch and on your iPhone.

Once on the iPhone, these values follow exactly the same path as the others:
they are used to show your statistics and work out your streak, and stay on
your device.

**It is of no use without the iPhone app.** Installed on its own, it only shows
your day's counters on the watch.

## Foot pod

If you choose a foot pod in Settings › Your watch › Sensors, your iPhone connects to it
**over Bluetooth**, directly, during your walks and runs. Foulée reads your speed, cadence
and power from it to show them; they are neither saved nor sent. Foulée keeps only the
sensor's name and its identifier on this iPhone, until you tap "Forget". Without a chosen
sensor, it looks for none.

## Location

With your permission ("while using the app"), Foulée uses your location for two
things, and never anything else. It does not ask for it at install time, but
when you first start an outing that traces a route:

- showing the **weather** where you are, on the iPhone;
- drawing your outing's **route** on a map, on the iPhone or on the Apple
  Watch — **during the outing only**. On the watch, your location is only asked
  for when an outing starts and is no longer read once the outing is over. The
  same goes for a **Garmin watch**: GPS is only on during a session, and the
  route stays in the activity recorded by the watch (see "Garmin watches").
  During an outing started on the watch, its route is also sent to **your
  iPhone**, directly between your two devices, to show it on the session's map.
  The other way round, during an outing started on the iPhone, its route and
  figures (duration, steps, distance, calories) are sent to **your Apple
  Watch**, directly between your two devices, to show them on your wrist.

For the weather, your location **rounded to the hundredth of a degree** (about
a kilometre) is sent to **Apple WeatherKit**, which
returns the local conditions (see
[Apple's privacy policy](https://www.apple.com/legal/privacy/)).

The route of an outing made with the **Apple Watch** or the **iPhone** is saved
**in the Health app**, with the workout, as Apple's Fitness app does: that is what lets you see
it again on a map in Foulée, in Fitness or in any app you give access to Health.
It stays on your devices, in Health, which you fully control, and is sent to no
one. During the outing, the watch also keeps a copy in a file of the app, on the
watch only, to recover the route if the app stops along the way: this file is
erased when you leave the outing's summary or start another one. During an
outing started on the iPhone, the app keeps in the same way, in a file of the app on
the iPhone, what the outing has measured so far (start time, sport, duration,
distance, elevation, steps, pauses and route, and your weight read at the
start to estimate the calories), to recover it if the app stops
along the way. This file is erased when the outing is saved in Health,
cancelled or abandoned; if Health refuses the outing, it waits there until
Health has it, with its route. If you don't allow Foulée to write routes to
Health, the outing is saved there without a map, and its route is kept nowhere.

## Motion and fitness

Foulée uses the **pedometer** (CoreMotion) to count your steps live during your
outing and, on the **Apple Watch**, to read your current cadence and pace: they
are shown on your wrist and help tell whether you are walking or running. This
data is processed locally, in real time.

With your permission, Foulée also reads the system's **motion detection** to
tell on its own whether you are walking or running:

- on the **Apple Watch**, during the session, to show the current sport;
- on the **iPhone**, once only, **when the session stops**, by reading back the
  history of the outing that has just ended — nothing is read while you walk,
  and nothing runs in the background.

In both cases, the reading is used to save your outing under the right sport in
Health. Nothing is sent, nothing is kept outside the session itself, unless you
turn on detection traces (see "Diagnostics").

During a session, the **barometer** of the iPhone and the Apple Watch measures
the elevation you climb and the elevation you descend, kept in line with the
altitude the device derives from GPS when it knows it. Only these two totals
are kept: they are saved with the session in Health, like its distance.

## What Foulée does not do

- ❌ No account, no sign-up, no email address collected.
- ❌ No analytics tool, no third-party tracker, no advertising.
- ❌ No selling or sharing of your data.

## Preferences

Your settings (goal, activity minutes, time slot, theme, reminders) are stored on your
device, and follow your other iPhones through your iCloud (see "iCloud").

Foulée only asks to send you notifications **after your first session**, never
at install time.

The **summary** of the last 7 days and of the month is worked out on your
iPhone, from the Health data Foulée already reads. Its notification is
scheduled locally: nothing is sent anywhere to produce it.

The **notification that follows a session** arriving from a watch or another
app is worked out
the same way: your iPhone compares the session with those of the last six months,
read from Health, and schedules the notification itself. Nothing leaves your
iPhone to write it.

When you **merge two sessions**, Foulée remembers on your iPhone which workouts
make up one, and nothing else: Health is not changed. The merge follows your
other iPhones through your iCloud (see "iCloud"). Splitting the sessions erases
that link, everywhere.

The **strength sets** (exercise and its name, reps, load) and the **interval
steps** you note on the Apple Watch go from your watch to your iPhone,
directly, when the session ends. Your iPhone keeps them for the session's
detail, without sending them anywhere else nor to Foulée's iCloud storage.
The watch also writes them **into the workout saved in Health**, among its
metadata: that is how a new iPhone, or a reinstall, gets them back. So they
follow the workout: they go through Health's iCloud sync, any app you let
read your workouts can read them, and they stay in Health if you delete
Foulée. "Supprimer la séance" erases them with it; on your iPhone, deleting
Foulée erases its own copy.

Your **gyms** (their name and what their machines weigh empty) and your
**routines** stay on your iPhone and go straight to your watch, with no
iCloud and no server. Deleting Foulée erases them.

## iCloud

So that a new iPhone, or a reinstall, gets your settings back, Foulée also
keeps them in **your iCloud**, with Apple's key-value storage. They are at
**Apple**, in your account, **never with us**: we have no server and cannot
read them. Only your devices signed in to the same iCloud account receive
them.

**What goes through iCloud**:

- your **settings**: active days, the dates of your breaks (never their
  reason, which Foulée does not ask for), time slot, step and minute goals, walk / run
  choice, favourite sports, theme, notifications (reminders, summary, session),
  hydration (on or off, goal, glass size, reminders and their hours),
  "Shared route", the ride's automatic pause at stops and the kilometre
  announcements;
- your **session merges**: the identifiers of the Health workouts that make up
  one, and the session's start time, used to forget the merge once it is too
  old.

**What does not**: your health data — steps, distance, heart rate, water,
workouts, routes — and your location. They stay in Health, which has its own
iCloud sync, run by Apple and not by Foulée.

**To turn it off**: iOS Settings → your name → iCloud, then turn Foulée off in
the list of apps using iCloud. Your settings then stay on this iPhone only.

**To erase everything**: Settings › About › "Reset Foulée" puts every setting back to
its default and undoes every merge, on this iPhone and, through iCloud, on the
others. Nothing in Health is touched.

## Diagnostics

On the iPhone, Foulée receives from iOS (MetricKit) the reports of its own
crashes, hangs and slow launches. It keeps ten at most, for a month at most,
**on your iPhone**. These reports describe how the app runs — version, device
model, iOS version, technical traces — and contain **no health data and no
location**.

**Nothing leaves on its own.** In Settings › About, "Report a problem" shows
you the summary before anything is sent:

- "Open a report" opens an issue on GitHub, which is **public**, with the
  summary (version, device, date and type of each incident) if you leave
  "Attach the summary" on. You review it and send it yourself, from your
  GitHub account.
- "Share the full report" opens the iOS share sheet with the summary and the
  technical traces: you choose whom to send it to, privately.

Uninstalling the app deletes these reports.

**Detection traces** — a hidden option, meant for testing: seven taps on the
version, in Settings › About, turn it on or off. While it is on, the Apple
Watch notes during each outing the readings of its sensors (pedometer, motion
detection, altitude, GPS accuracy without the location itself, pauses and
resumes) and sends the trace to your iPhone, directly, when the outing ends.
The iPhone keeps **the last twenty, three months at most**, or until you
tap "Supprimer les traces" in the same place; deleting the app erases them
too.
Nothing leaves on its own.

## Apple privacy manifest

The app and its extensions (widgets, Watch app) ship a **privacy manifest**
(`PrivacyInfo.xcprivacy`), Apple's standard format for declaring what an app
does with your data. Foulée's declares:

- **no tracking** and no tracking domain;
- **no data collected** — nothing leaves your device;
- a single use of a so-called "required reason" API: **local preferences**
  (UserDefaults), used for your settings and shared between the app and its
  widgets through an app group, on your device.

Your settings going through your iCloud is not collection: they go to your
Apple account, not to us.

## Your choices

You stay in control at any time from **iOS Settings**:

- **Privacy & Security → Health → Foulée** for access to health data;
- **Privacy & Security → Location Services → Foulée** for location, on the iPhone as on the Apple Watch;
- **Notifications → Foulée** for reminders;
- **your name → iCloud → Foulée** for your settings going through iCloud.

Deleting the app erases the preferences it stored on the device; those kept in
your iCloud stay there for your next install, unless you first use "Reset
Foulée". The data in the Health app remains managed by Health.

## And this website?

getfoulee.app is hosted by **Cloudflare**. To know how many people visit it, it
uses **Cloudflare Web Analytics**, an audience measurement **without
cookies**:

- nothing is stored in your browser, neither cookies nor local storage;
- neither your IP address nor your browser is used to recognize you from one
  visit to the next;
- only totals are kept: page views, the site you came from, country, type of
  device and browser, load time.

What you do on the website is never linked to the app, which still sends
nothing.

## Contact

A question about this policy? Write to **contact@getfoulee.app**.

_This policy is also available [in French](privacy.md)._
