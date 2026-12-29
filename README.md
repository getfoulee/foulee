# Foulée

> Bouge un peu, chaque jour.

iOS 26 app that helps you keep a daily activity streak going, whatever the sport: every workout in Health counts, and Foulée records walks, runs, hikes, trails, rides, swims, triathlons, days on the slopes, strength, HIIT, yoga and indoor machines itself ([ADR 0018](docs/adr/0018-un-sport-est-une-configuration.md), [ADR 0019](docs/adr/0019-socle-multi-sport.md), French). Reads from HealthKit, reminds you when you ask it to, runs a Live Activity during the session, and ships an Apple Watch companion.

Since the walk/run epic it also **recognises which of the two you are doing** and
records each stretch under its own sport: on the Watch a change of activity ends
one workout and opens the next — the way Apple's own Workouts app does when you
add an activity by hand — so Health ends up with a walk *and* a run rather than
one mislabelled outing. The design, and the HealthKit limit that cost two
releases to find, are written up in
[ADR 0002](docs/adr/0002-detection-marche-course.md) (French).

The **onboarding** is four short screens: every sport counts, your favourite
sports, a goal of days and minutes (no time slot until you choose one in
Réglages), then Santé and your watch. Its last screen asks for Santé (the
weight included) and « Mouvements et forme » with one button, « Autoriser et
terminer »; each row only says « À demander » or « Demandé », once its sheet
was shown; the watch is one folded row, « J'ai une montre ». Nothing is asked between « Démarrer » and the
clock: the position is announced by a « Ta position » screen at the first
outing with a route, the notifications come after the first session, a
sport's own Health types at its first use. The Watch greets its first launch
with one screen before Santé asks: see
[ADR 0024](docs/adr/0024-onboarding-et-autorisations.md) and
[ADR 0035](docs/adr/0035-audit-ux-iphone.md) D8 (French).

**« Démarrer » starts the last sport** in one tap on the iPhone and the Watch;
« Autre sport » opens « Quel sport ? », favourites first. On Garmin, START opens
the sport menu with the last sport on top. The sport
started is the sport recorded: only a walk or a run on the Watch follows the
gait, and a hike never turns into a run. Favourites are ticked in Réglages ›
Objectifs and change nothing about the streak, which counts every activity in
Health. Shortcuts start the last sport or any sport by name, and the ones made
for « Automatique » keep working: see
[ADR 0020](docs/adr/0020-selecteur-de-sport.md) (French).

**Rides and swims** are measured where the sensors are. The Watch records
rides outdoors and indoors, reading the speed, cadence and power a Bluetooth
bike sensor sends, and pauses an outdoor ride by itself at each stop, from the
GPS speed (Réglages › Ta montre › « Pause automatique à vélo » turns it off). The
iPhone records an outdoor ride with the GPS alone and says the Watch brings
the rest. Rides read in km/h, or in mph where the region counts in miles.
Pool and open-water swims are the Watch's only:
it asks for the pool's length first, turns the water lock on, and counts
lengths, strokes and SWOLF; open water draws the route and a pace per 100 m.
See [ADR 0021](docs/adr/0021-velo-et-natation.md) (French).

**Any brand of sensor or watch** works through Health, and a figure says where it
comes from. On an outing recorded by the iPhone alone, a heart-rate strap paired
in iOS shows its heart rate, and a foot pod chosen in Réglages › Ta montre ›
Capteurs gives its pace, cadence and power over Bluetooth. See
[ADR 0045](docs/adr/0045-n-importe-quel-materiel.md) (French).

A **triathlon** on the Watch is one Health workout, `swimBikeRun`: an
open-water swim, a timed transition, a ride, a second transition and a run,
moved through with « Suivant », each discipline measured as itself. **Downhill
skiing, cross-country skiing and snowboarding** are the Watch's too, and a day
on the slopes counts its runs from the barometer. Réglages › Ta montre offers
« Programmer sur ta montre »: a sport, 10 to 60 minutes and a time, handed to
WorkoutKit for the Watch's Workout app, with no training engine of Foulée's
own: see [ADR 0022](docs/adr/0022-seances-avancees.md) (French).

**At the gym**, a strength session on the Watch counts its sets. « Démarrer
Renfo » opens « Premier exercice » (« Sans exercice » first, then the recent
exercises, by muscle, or a new one; the gym above) from a catalogue of
sixty-five; each exercise then asks its
« Objectif », reps and load filled in with last time's. Each set starts on
« Commencer la série », never on its own; after it, what was done and the
next set's objective are two separate entries, and the wrist offers a rest
counted down or another exercise at once. During the rest, « −15 s » and
« +15 s » move its end (a free session keeps the new length for the next
rests) and « Passer » ends it; the next set still waits for the person. Each phase has one main button
pinned at the bottom: « Repos », « Série terminée » or « Commencer la
série ». One clock per phase: nothing runs
while waiting, the set counts from 0:00, the rest counts down, and the
session's time stays small at the top. Reps and load are large figures set
with the Digital Crown or « − » and « + » 44 pt high; VoiceOver names the
exercise and the set to come (« Presse à cuisses, série 3 »). The summary lists each
exercise and its sets. The sets are also written into the Health workout, so
the iPhone finds them even when the transfer never arrived. **Gyms** prepared on the iPhone (Réglages › Ta montre › Salles) know what
their bars and machines weigh empty: the wrist counts the plates added and
records the total. **Custom intervals**, like Garmin's Intervals button,
repeat an effort and a recovery that end after a time, a distance or a press
on « Suivant ». **Routines** prepared on the iPhone (Réglages › Ta montre › Routines) are
guided set by set on the wrist. The iPhone keeps the sets, lets them be
corrected, and shows each exercise's progress, records and the muscles
worked in the Bilan: see
[ADR 0023](docs/adr/0023-renfo-intervalles-routines.md) and
[ADR 0028](docs/adr/0028-renfo-en-salle.md) (French).

An outing recorded on the Watch is **mirrored to the iPhone** — figures and,
when there is a GPS fix, the route on a map, coloured by sport. The phone shows
how old each figure is rather than pretending to be live. The other way
round, an outing started on the iPhone is **shown on the Watch** — figures,
route, and pause / stop buttons — while the iPhone keeps recording it as one
workout: see [ADR 0003](docs/adr/0003-seance-partagee-iphone-watch.md) (French).

In an outing's detail, the map numbers each kilometre along the route and
marks which way it ran — a loop's start and finish meet, its arrows don't.
**The detail shows what the sport measures**: a strength session opens on its
sets, exercises and volume, an interval session on « 10 × 400 m », its effort
time and its best effort; a ride and the slopes show their average and top
speed in km/h or mph, a swim its metres and pace per 100 m, skis and a board their
runs. Nothing reads « 0,0 km » where there is no distance, in the detail, the
Bilan's rows, the shared image or the notification: see
[ADR 0027](docs/adr/0027-chiffres-de-seance-par-sport.md) (French).
On iOS 27, the detail also shows the time spent in each heart-rate zone, as
Santé computed it, and on watchOS 27 the watch and the iPhone mirror show the
current zone beside the heart rate (« bpm · Z2 »): see
[ADR 0017](docs/adr/0017-api-sante-wwdc26.md) D5 (French).
On a walk or a run, the watch's « Séance » page puts the sport above the
session: in its colour, the sport's own time, pace and kilometres over the
whole outing, under a border round the screen that lights up at a change of
sport; in white, the session's duration, kilometres, calories and heart rate,
then the last three minutes of heart rate over the zones. A kilometre shows in
place, each sport's share at its own pace: see
[ADR 0008](docs/adr/0008-interface-montre.md) D5–D8 (French).

**Every screen speaks of the sport being done.**
- The end of a session shows the sport's own figures on the iPhone. The Watch summary adds calories, average heart rate and, for a paced sport, average pace.
- The Watch offers a pace tile, the kilometre's tap and announcement, and the « Carte » page only to sports that use them. It calls a gym or pool session a « séance », never a « sortie ».
- The home's distance reads « À pied ». « Semaine » and « Mois » mean the calendar week and month on every screen.
- When the steps are in but the minutes are not, the home says what the streak still needs.
- The iPhone offers the Watch card and « Programmer sur ta montre » only when they can work. A sport picked in « Quel sport ? » is only selected: the home's buttons then start it on either; the round button at the end of its row starts it at once, on the Watch when one is paired. Routines are listed under the sports only with a Watch, which runs them.
- It asks for motion at setup and announces the location before its sheet, never during a session. Réglages › Autorisations names a permission never asked as « À autoriser ».

See [ADR 0030](docs/adr/0030-chaque-ecran-parle-du-sport.md) (French).

The **Bilan** opens on the streak and its record, then reviews the week or
the month in progress — minutes, steps, distance, sessions, the days the goal
was met, the change from the period before, and the water drunk when hydration
is on — and pages back a week or a month at a time over twelve months. The
year's totals and most regular weekdays open under the streak card, with a
tap on it or on « Voir tes 12 mois ». A tap on a day lays out its outings
on a timeline. « Ta semaine » on the home opens the Bilan on the week, the
streak badge (« 34 j ») on the month. The Bilan can be shared as an image —
« Portrait » (4:5) or story — with the period's headline figures and nothing that says
where or when you go out. A notification announces it every Sunday
evening and every 1st of the month: see
[ADR 0004](docs/adr/0004-recap-semaine-mois.md) (French).
When Santé shares only part of the history (iOS 27), a streak that reaches
back to its first day reads « au moins », the record is the best of what is
shared, and the Bilan says so with « Ouvrir Santé ». The widgets, the
complications and the watch write such a streak « 30+ »: see
[ADR 0017](docs/adr/0017-api-sante-wwdc26.md) D7 (French).

**Hydration** is logged to Santé one glass per tap, or another amount with a
long press. The home card draws the goal as a row of glasses filling up, and
says where the day stands against the hydration window set in Réglages — on
track, a glass behind, ahead. A tap on the card opens the day glass by glass
and the week so far: see [ADR 0005](docs/adr/0005-hydratation.md) (French).
A glass logged there is confirmed in the sheet with « Annuler »; a glass the
iPhone wrote can be deleted with a swipe, and « Régler l'objectif, le verre et
les rappels » opens Réglages › Hydratation ([ADR 0035](docs/adr/0035-audit-ux-iphone.md) D7).

The **time slot** is optional ([ADR 0025](docs/adr/0025-plage-horaire-facultative.md),
French). Without one — the default for a new install — the home speaks of
the day's goal, the weather is the current one, and a single evening reminder
(18:00 by default) comes on an active day only
while the goal is not reached. With one, the home counts down to it and the
reminder comes 10 minutes before it; an install from before keeps its slot.
Réglages › Notifications holds the choice, « Le soir » or « Avant ton
créneau », under the switch of « Rappel de séance », with the evening's hour
or the slot's hours; with that reminder off, « Ton créneau » has a switch of
its own.

Nothing is read, resent or measured for nothing ([ADR 0031](docs/adr/0031-sobriete.md),
French): the weather is fetched at most once per half hour and place, the home
refreshes once per burst of Santé changes and publishes only what changed,
the widgets reload every 20 minutes in the day (the streak widget and the
« Série » complication at midnight, and the complication at 18:00 too while the
streak is in danger), a background Santé wake reloads only
the widgets it moved and only when they changed, the weather reuses a position
less than 15 minutes old, the Connect IQ SDK starts at launch only once a Garmin
watch was chosen, the watch reloads its
complications only when the iPhone's data changed, a
session's sets are decoded once, and the watch opens CoreMotion and the
barometer only for the sports that read them — none at the gym.

**Réglages** opens from the gear on the home screen: seven rows: Objectifs
(days, goals, favourite sports), Hydratation, Notifications (every reminder,
and the optional time slot as the choice of when the session's reminder
comes), « Ta montre » (Apple Watch settings, routines, gyms, the challenge,
the Garmin guide; it says whether the watch or Foulée on it is missing),
Affichage (the theme, « Parcours partagé », « Écran verrouillé »),
Autorisations and *À propos* (« Réinitialiser Foulée » at
its foot), each showing its current value, and a tap away from its page,
which closes Réglages with its own « × »
([ADR 0035](docs/adr/0035-audit-ux-iphone.md) D9). The notifications page gathers every reminder, and says so, with a way to
fix it, when iOS blocks Foulée's notifications or was never asked;
Autorisations names the notifications with the other permissions, from the
same reading.

**After an outing** from a watch or another app, one notification says it
arrived, with what it has best against the six months before — a record, a
pace better than usual, a trend, the week or the month — and opens it in the
Bilan. An outing recorded on the iPhone shows the same on its end screen: see
[ADR 0010](docs/adr/0010-notification-de-seance.md) (French).

An outing **cut in two** — the watch app relaunched mid-walk, a stop pressed
by mistake — is merged back from its detail in the Bilan, with the outing
right before or after it, an hour apart at most. Santé is not rewritten: the
merge is kept on the iPhone and can be undone. The watch now picks up a
session that outlived its app rather than finishing it: see
[ADR 0011](docs/adr/0011-fusion-de-sorties.md) (French).

**An outing is saved once and loses nothing.** A second « Arrêter » while the
iPhone saves does nothing; a stop during a change of sport waits for it. If the
watch app crashes mid-outing, the session it picks up keeps its strength sets
and its route, kept on the watch until the summary is left. Every call the save
waits on is given up after a deadline, sets that no longer decode are set aside
rather than overwritten, and a pause, a resume or an end that comes from the
watch itself reaches the screen. A watch showing an iPhone outing gives its
home back after a minute without news (fifteen when paused), or at once with
« Masquer »: see [ADR 0029](docs/adr/0029-seances-fiables.md) (French).

**The everyday gestures of a session** ([ADR 0032](docs/adr/0032-gestes-de-base-d-une-seance.md), French):
- A Watch session started by mistake is dropped with « Annuler la séance »: nothing reaches Santé.
- A session Foulée wrote, on the iPhone or the Watch, is deleted from its detail with « Supprimer la séance ». The samples taken during it stay in Santé.
- The iPhone pauses and resumes an Apple Watch session it mirrors.
- The « Démarrer » complication starts the last sport picked, from the watch face.
- « Partager » in a session's detail makes a « Portrait » (4:5) or story picture: sport, day and distance at the top, the route on its map like the detail (each leg in its sport's colour, a pastille at each kilometre), then the duration, pace or speed, climb and calories. Réglages › Affichage › « Parcours partagé » shows the full map, hides the start and the finish (the first and last 200 m, and every point within 200 m of either as the crow flies, with the line split where points are left out), or draws the route alone, in which case the share sheet offers no « Carte »; the share sheet can put a photo in the map's place, through the system picker, with no access to Photos, and asks « Choisir une photo » before « Partager » appears ([ADR 0032](docs/adr/0032-gestes-de-base-d-une-seance.md) D5).
- With « Annoncer les kilomètres et les étapes » (off by default), the device that records the session says in the earphones each kilometre and its time, running or walking, the pause and the resume, and on the Watch each interval step. Only that device speaks: the iPhone never talks over a Watch session, nor the Watch over an iPhone one.

**The iPhone, redesigned** ([ADR 0033](docs/adr/0033-refonte-iphone.md), French): one colour says the goal, the sport's colour the sport, the heart-rate zones their own colours on both devices.
- The home's top card has one main button and the other starts as links; when it scrolls away, a capsule keeps « Démarrer » at the bottom. The « Ta journée » widget starts the last sport and logs a glass.
- During an outing, the ring counts down to the goal (« 9 min avant ton objectif »), on the Lock Screen too, and the block under the duration leads with the sport's own figure: the live pace on foot, the climb on a hike, the speed on a bike, the estimated calories in a gym. « Arrêter » is held about a second.
- The end of an outing shows its route, four figures, the day's goal and streak, then « Voir le détail », « OK » and « Partager ». The detail puts its figures first and gives each kilometre on foot its time; the Bilan lists every session of the week or the month.

**The watch answers every gesture** ([ADR 0034](docs/adr/0034-audit-ux-montre.md), French):
- « Démarrer » turns into « Démarrage… » with a spinner and a tap on the wrist; a failed start says why just above the button.
- « Arrêter » shows the summary at once while the save runs behind it (« Enregistrement… », then « Dans Santé »); « OK » waits for Santé. After a failed save, « Abandonner » asks first (« Abandonner cette sortie ? », « séance » indoors, the iPhone's words) and « Réessayer » runs one try at a time.
- A session has five pages at most: « Contrôles », « Séance », « Musique », « Journée » (with « J'ai bu », two swipes from « Séance ») and « Carte » for the sports with a route. The « Jambes » page is gone; the recap keeps the breakdown by sport.
- A double tap of the fingers runs the screen's pinned action. « Contrôles » adds « Verrouiller » under « Arrêter » and « Pause », and on a walk or a run « Garder : Course » (or « Marche ») to stop the switches until the end, « Détection auto » to hand them back.
- A confirmed switch is said by the sport's name, in the earphones when announcements are on, to VoiceOver otherwise. The « Séance » page's captions are larger, the cadence is live, and the sport's kilometres read « km de course » or « km de marche ».
- The home has « Autre sport » in its top bar; the interval plan and strength entry pin their action at the bottom, and a paused strength session shows « Reprendre ».
- « J'ai bu » answers at the tap and can be taken back for five seconds with « Annuler »; two Controls (« J'ai bu », « Démarrer ») sit in Control Center and the Smart Stack.
- At 10 % battery an outing warns « Batterie faible : ta sortie s'arrêtera à 5 % »; a session picked up after a crash says « Séance reprise ».

**The iPhone: one action, one path** ([ADR 0035](docs/adr/0035-audit-ux-iphone.md), French):
- The home's chip says « Objectif atteint » until a session is in Santé today, then « Sortie terminée » (« Séance terminée » at the gym, the pool or yoga); the main button always says « Démarrer · <sport> ». The ring has a legend (« ● 8 240 pas », « ● 42 min »), the streak badge reads « 34 j », and the weather draws the forecast's own sky.
- The row under « Démarrer » stays the same all day: the other device (« Sur l'iPhone », « Sur ma Forerunner ») and « Autre sport ». The Bilan opens from « Ta semaine » and the streak badge only. « Dernière sortie » and « Voir le détail » open the detail in its own sheet, which closes back to the home.
- An outing followed from an Apple Watch or a Garmin stops with the held « Arrêter », like the iPhone's own (« Maintiens pour arrêter »). The Lock Screen and the Dynamic Island pause and resume the outing without unlocking; stopping stays in the app.
- During an iPhone outing the ring counts the day's minutes, and a missing pace says « Calcul… » or « GPS faible ». The detail shows each figure once, and says « Séance pas encore dans Santé » rather than waiting forever.
- On the very first launch, the home and the Bilan draw their own outline while Santé is read, instead of a spinner.
- A sheet that edits nothing closes with the round « × »; the Garmin guide folds what is not a step; « Statistique Foulée » offers « Pas et minutes d'activité », and « Aujourd'hui Foulée » is no longer put forward in the gallery (widgets already placed keep working).

**The iPhone's new look** ([ADR 0038](docs/adr/0038-nouvelle-identite-iphone.md), French): Encre, Piste, Lilas, Soleil and Ivoire, the DM Sans font and an illustration for each sport, on the iPhone, its widgets and the Live Activity. The watch keeps its look.
- The home's goal card is Encre, with the minutes in Piste and the steps in Lilas as two tracks, « Démarrer » right under it, then the week's days and the last outing over its sport's illustration.
- A session shows its duration first, « Pause » in Soleil on the left and the held « Arrêter » apart on the right. Its end and its detail open on the sport's illustration with the duration large, like the Bilan's banner.
- The widgets and the Live Activity sit on Encre; the Lock Screen's « Pause » / « Reprendre » is a Soleil disc. The shared pictures are set in DM Sans, with the same content and privacy settings.

**The audit of 23/12/2026** (on v1.73.0):
- When Santé refuses an iPhone outing, the end screen keeps it: « Réessayer » becomes the main button, the celebration, the goal card and « Voir le détail » are hidden until Santé has it, and « OK » asks « Abandonner cette sortie ? » (« séance » indoors) first. While the outing is being saved the title says « Enregistrement… » and « OK » waits, as on the watch ([ADR 0029](docs/adr/0029-seances-fiables.md) D9).
- A glass Santé refused says so on the home card (« Verre non enregistré dans Santé. ») with « Ouvrir Santé », and the reason goes to the `background` log category for a diagnostics report.
- « Départ et arrivée masqués » hides a radius, not only a length of route: a loop passing the door again no longer shows the home. « Tracé seul » offers no map in the share sheet. A photo that cannot be read says « Photo illisible. Choisis-en une autre. » ([ADR 0032](docs/adr/0032-gestes-de-base-d-une-seance.md) D5).
- A Garmin summary whose route holds more than 128 points keeps its outing but drops its route ([docs/garmin-messages.md](docs/garmin-messages.md)). The privacy policy now matches the code: what the watch writes into Santé, the copies kept on the devices, iCloud settings and the hidden detection traces.
- The home keeps its landmarks: the reminders' bell sits beside the main button in every case, an Apple Watch's start and « Séance en cours sur … » included; « Départ dans 45 min » counts down every minute; the last outing's card says when it was (« Ce matin · 25,4 km · 1 h 08 », « Hier soir », the weekday, then the date) ([ADR 0035](docs/adr/0035-audit-ux-iphone.md) D2).
- The words follow the glossary: « Ouvrir Santé » everywhere, « Bilan » with its capital, « Commence tes jours d'affilée 🔥 », « Position » for the permission; VoiceOver agrees its plurals (« 1 minute avant ton objectif », « 1,5 litre sur 2,0 litres ») ([ADR 0036](docs/adr/0036-un-mot-par-idee.md)).
- Less work for the same screens: a background Santé wake reloads only the widgets it moved, and only when the snapshot changed; the weather reuses a position under 15 minutes old; the streak widget and complication wake at midnight only; the home rests during an iPhone outing and in the background; the session screen redraws the clock each second and the rest every five seconds; the mirror's snapshot is built only when someone may hear it; the watch's route journal is written five fixes at a time off the main actor; the Connect IQ SDK starts at launch only with a known Garmin watch ([ADR 0031](docs/adr/0031-sobriete.md) D8).
- The checks themselves: `main` is verified in full, one macOS runner at a time; a hanging test fails by name after two minutes; `tools/check_build.sh --periphery --tests` runs the full local tests; SwiftLint covers every target and refuses the real clock in tests (`real_clock_in_tests`); one `waitUntil` helper; Debug builds fail on any Swift warning; `WatchWorkoutStore` gives its strength session, trace recorder, interval steps and mirror pacing to their own types ([ADR 0039](docs/adr/0039-verifier-sans-runner-fiable.md)).
- The last screens outside the identity joined it: the end screen's goal ring is Piste (Soleil once reached, in dark mode), the session followed from a watch and the day chips are in DM Sans, every empty state is an `EmptyState`, a session's detail has the round « × » and « Partager » in its corner instead of a system bar, « Partager », « Autoriser » and the photo picker are the shared pills, « Quel sport ? » and « Sur ta Forerunner » follow the chosen theme, and dates and lists are in the app's language (« Jeudi 14 mai · 12:05 → 12:47 »). The accent on small text is `FouleeColor.accentText`, and SwiftLint now refuses `.monospacedDigit()` and system text styles on the iPhone ([ADR 0038](docs/adr/0038-nouvelle-identite-iphone.md)).
- At large text sizes nothing hides under the start capsule, « Sur ta Forerunner » and both share sheets scroll (the preview keeps 55 % of the height, « Partager » stays pinned), a row of figures takes one size or goes two to a row, « Démarrer · Marche » keeps its dot on the first line, and at the accessibility sizes the end of a session puts « OK » on the whole width. « J'ai bu » and the hydration toast are written in Encre on the teal and orange (`FouleeColor.onSignal`) ([ADR 0037](docs/adr/0037-accessibilite-et-design-system.md) D3, [ADR 0038](docs/adr/0038-nouvelle-identite-iphone.md) D1).

**The audit of 24/12/2026** (on v1.74.1, [ADR 0041](docs/adr/0041-audit-du-24-12.md), French):
- An iPhone outing belongs to the process (`SessionOwner`), not to a screen: it is written to disk every ten seconds, taken back at launch after a kill, and everything « Arrêter » waits for has a deadline. A session started on the watch meanwhile stops and saves it first.
- On the watch, a stopped session and one that died close the same way; a change of sport gives up after 60 s and a leg Santé did not take is saved at the end of the outing.
- Days are walked through each day's start, so a clock change at midnight no longer breaks the streak; a session across midnight credits each day its own minutes.
- The home presents through one `HomeRouter` and reads its data in one pass, two days on a Santé signal instead of the whole history. A shortcut's start that waited more than 10 s under a sheet is dropped.
- A setting is one row of a table; iCloud gets the changed key only. Strength sets, the deletion ledger and pending Garmin outings moved from UserDefaults to protected files, the old key removed only once the file is proven equal.
- Widgets show measured figures with the measurement's age, never a projection; a Live Activity left without news for ten minutes says so. A watch silent for 10 minutes (15 when paused) is no longer shown as recording, and its session is drawn on the iPhone's own session screen.
- A pull request runs the Linux jobs and gives the result of `tools/check_build.sh --periphery --tests`; `main` runs the macOS job; a release refuses a tag whose commit it did not pass, signs in a `release` environment, and builds with pinned tools.
- What was left to the owner is on [#1606](https://github.com/getfoulee/foulee/issues/1606); what only a device can confirm is listed at the end of the ADR.

**English everywhere** (epic #1667, [ADR 0042](docs/adr/0042-l-anglais-partout.md), French):
- Units follow the device's region, with no setting in the app: kilometres, metres, kilograms and litres; miles, feet, pounds and US fluid ounces in a region on the US system; miles and feet with kilograms and litres in the UK. iOS's own « Measurement System » setting is honoured.
- Every distance, pace, speed, climb, load and volume of water is written and said in those units on the iPhone, the widgets, the Live Activity, the watch and its complications; the Garmin app follows the watch's own unit settings.
- What is stored or exchanged stays metric and keeps its name (`distanceKm`, `waterML`, `loadKilograms`, HealthKit, WatchConnectivity, Garmin messages). A value entered in ounces or pounds reads back as exactly what was entered.
- A split is a kilometre or a mile, cut again from the stored route each time it is read; the setting reads « Annoncer les kilomètres et les étapes » or « Annoncer les miles et les étapes ».
- Kept metric on purpose: interval goals (« 400 m », « 1 km »), pool lengths, a swim's metres and its pace per 100 m. The week stays Monday to Sunday.
- An announcement is said by a voice of the app's language, even where the region has none of its own (English in France).
- Nothing was seen on a device in a region that counts in miles: the list is at the end of the ADR, the owner's open decisions in a comment on [#1667](https://github.com/getfoulee/foulee/issues/1667).

When something is **missing** — Santé unreadable, location or motion refused,
no weather — the screen says what is missing and how to fix it, with
« Ouvrir Santé » or « Ouvrir les réglages ». A watch outing warns at 10 %
battery, then under 5 % stops itself and is saved rather than lost. Réglages › À propos ›
« Signaler un problème » opens a report with a summary of the crashes and
hangs the iPhone kept, only if you choose to attach it: see
[ADR 0014](docs/adr/0014-fiabilite-et-diagnostics.md) (French).

## Supported devices

- **iPhone** on iOS 26 or later, in portrait.
- **iPhone Duo**, on both screens: the outer one is a phone; on the inner one
  every screen keeps a reading column of 640 pt at most, and the outing in
  progress puts its map beside its figures when the window is wider than tall.
  Layout follows the space the window gives, never the device or its posture,
  so Split View and resizing work the same way. Hinge APIs and whole-screen
  rearrangements are out of scope:
  see [ADR 0015](docs/adr/0015-iphone-duo.md) (French).
- **iPad** runs the iPhone app in compatibility mode; there is no iPad layout.
- **Apple Watch** on watchOS 26 or later, and Garmin watches (below).

## Compatible watches

- **Apple Watch** — native support (companion app, complications, live workouts).
- **Garmin** — via the **Garmin Connect → Apple Health** sync:
  steps, distance, workouts and water intake flow into HealthKit, which Foulée
  already reads. The streak's active-minutes metric uses the
  source-agnostic fallback shipped in
  [#181](https://github.com/getfoulee/foulee/issues/181). Architecture
  decision: [ADR 0001](docs/adr/0001-garmin-integration.md) (French).
  Troubleshooting: [Garmin FAQ](docs/faq-garmin.en.md) ([French](docs/faq-garmin.md)).
- **Garmin Connect IQ app** — [on the Connect IQ Store](https://apps.garmin.com/apps/8c11aa2c-7fc7-4e3d-8441-b2771626cbc7):
  the streak and the day's counters on the wrist, sessions started from the
  watch (walk, run, hike, trail, strength, HIIT, yoga, rower, elliptical,
  treadmill; messages in [docs/garmin-messages.md](docs/garmin-messages.md)), and direct watch↔iPhone sync (freshness + Garmin-native intensity
  minutes, ingested without double counting —
  [#189](https://github.com/getfoulee/foulee/issues/189)). The Monkey C side
  lives in [`FouleeConnectIQ/`](FouleeConnectIQ/README.md), outside the
  Tuist build.

## Stack

- **Swift 6.4** (Swift 6 language mode, complete strict concurrency), **SwiftUI**, iOS 26 + watchOS 26
- **HealthKit** — steps, distance, calories, workouts (every sport)
- **CoreMotion** — pedometer during a session (live cadence and pace on the
  Watch), and activity recognition to tell a walk from a run (live on the
  Watch, post-hoc on the iPhone)
- **ActivityKit** — Live Activity for the session in progress (Dynamic Island + Lock Screen); it also fits the watch's Smart Stack (`.small`) and, on iOS 27, a Dynamic Island narrowed in landscape: see [ADR 0017](docs/adr/0017-api-sante-wwdc26.md) D6 (French)
- **WeatherKit** — local weather card
- **WidgetKit** — iPhone + Watch streak widgets and complications; Control Center and Action button controls (start an outing, log a glass)
- **UserNotifications** — pre-walk reminder, weekly and monthly recap, the
  outing just landed
- **CoreLocation / MapKit** — walk route recording + map
- **UserDefaults** — on-device preferences (goal, walk window, theme). Walk
  history isn't stored locally — it's read live from HealthKit.
  Each setting is one row of `PreferencesSnapshot.fields`. The session data
  the iPhone keeps (strength sets, pending Garmin outings, the outing under
  way) is in protected files under Application Support, not in UserDefaults.
- **Tuist** — project generation (no `.xcodeproj` churn in git)
- **swift-dependencies** ([Point-Free](https://github.com/pointfreeco/swift-dependencies)) — testable wrappers around system frameworks

## Prerequisites

- macOS Tahoe 26.6+ on Apple silicon, with Xcode 27.2+ (Swift 6.4, iOS 27.2 SDK)
- [Tuist](https://tuist.dev) (`brew install --cask tuist`)
- [SwiftLint](https://github.com/realm/SwiftLint) (`brew install swiftlint`)

## Run locally

```sh
tuist install        # fetch SPM dependencies
tuist generate       # generate Foulee.xcworkspace
open Foulee.xcworkspace
```

Then pick the **Foulee** scheme and run on an iOS 26 simulator.

Before pushing, `tools/check_build.sh` compiles what CI compiles — SwiftLint,
the FouleeDomain tests on macOS, the iPhone app with its extensions and tests, the
watch app with its tests — and prints only the errors. With `--periphery` it
also runs CI's dead-code scan, when Periphery is installed, from an index of
its own. With `--tests` it then runs the iPhone and watch tests on what it
built, through the script CI uses, and prints how many ran: on the first
simulator each scheme accepts (newest OS, a booted one preferred), or on the
ones `IOS_SIMULATOR` and `WATCH_SIMULATOR` name. `--periphery --tests` is
what CI's « Apple » job checks, for when its runners are down (ADR 0038, D10).
`tools/attest_local_check.sh` runs that list on the commit checked out and,
when it passes, posts the commit status « Local check »: the release gate
accepts it as it accepts a green « Apple » job
([ADR 0043](docs/adr/0043-attester-le-controle-local.md), French).

### Signing (required for WeatherKit)

Code signing with your Apple Developer team is required for **WeatherKit** to authenticate. Without it the midday weather card falls back to `—`.

```sh
cp Local.xcconfig.template Local.xcconfig
# Edit Local.xcconfig — set DEVELOPMENT_TEAM to your 10-char team ID
tuist generate   # picks up the new xcconfig
```

Your **Team ID** is at <https://developer.apple.com/account> (top-right) or in Xcode → Settings → Accounts → your account → Team. The file is gitignored, so each developer (and CI) gets their own.

For the first WeatherKit build to succeed you also need the App ID `com.eno33.foulee` registered in the [Apple Developer portal](https://developer.apple.com/account/resources/identifiers/list) with the **WeatherKit** capability enabled (Xcode does this automatically the first time you build with "Automatically manage signing").

## Layout

```
.
├── Project.swift          # Tuist manifest (targets, deps, settings)
├── Tuist.swift            # Tuist global config
├── FouleeDomain/          # Shared models and pure logic (iOS, watchOS, macOS)
├── FouleeDomainTests/     # Their tests, on macOS — no simulator
├── FouleeHealth/          # HealthKit, CoreMotion and location clients, WorkoutEngine (iOS, watchOS)
├── FouleeDesignSystem/    # Colors, greys, radii, fonts, icons, palettes, section title, MetricTile, native glass (iOS, watchOS)
├── FouleeIntents/         # App Intents shared by the app and the widget
├── FouleeLiveActivityModel/ # Live Activity attributes (app + extension)
├── Foulee/                # iPhone app sources
│   ├── App/               # Entry point + root view
│   ├── DesignSystem/      # iPhone-only components, gallery
│   ├── Features/          # Home, SportPicker, Weather, SessionDetail, SessionShare, ActiveSession, Recap, Stats, Settings…
│   └── Resources/         # Assets, the 18 sport illustrations, DM Sans and its licence, Info.plist
├── FouleeTests/           # Unit tests that need the app
├── FouleeAccessibilityAudit/ # Accessibility audit (UI tests) + its baseline
├── FouleeLaunchTime/      # Launch time (UI test) + its budget
├── FouleeSmoke/           # Walk through the app on the iPhone Duo (UI tests)
├── FouleeConnectIQ/       # Garmin Connect IQ app (Monkey C) — not part of the Tuist build
├── .github/actions/       # Shared CI steps (project setup, failure reports)
└── .github/workflows/     # CI (lint + build)
```

## CI

A first job, **Changes** (`dorny/paths-filter`), sorts the change into the
app side and the Garmin side, and each job below runs only when its side is
touched (a change to a workflow or a shared action counts as every side).
GitHub Free runs about five macOS jobs at a time for the whole organisation,
and a pull request's macOS job often never got a runner. So a pull request
runs the Linux jobs only, and its proof is `tools/check_build.sh --periphery
--tests` on a Mac, with the result in its description; the macOS job runs on
every push to `main`, and a release refuses a tag whose commit it did not
pass (#1566, #1567).

- **Lint**, on Linux: SwiftLint, strict, on every target (UI test, snapshot
  and launch-time targets included), from its official image at the
  version `mise.toml` pins (the job fails when the two drift), the
  Info.plist string catalogs, and every other catalog's English
  (`tools/check_string_catalogs.py`: a key without a translated English
  value fails; a string of the code never extracted into a catalog is not
  seen, Xcode adds it at the next build on a Mac).
- **Apple**, the only macOS job, on a push to `main`, in the order of `tools/check_build.sh`, with
  one DerivedData: the release scripts in `tools/` type-checked; the
  FouleeDomain tests on macOS with their line coverage (#718: the figure in
  the job's summary, the report in the `kit-coverage` artifact, a failure
  under the floor `tools/domain_coverage.sh` sets, a couple of points under
  the coverage measured — raise it when the coverage rises for good); the
  iPhone app (embedding the watch app) and the watch app built once
  (`build-for-testing`) and the Info.plist strings of the bundles built; the
  iPhone tests (FouleeTests, FouleeSnapshotTests) and the watch tests run on
  that build (`test-without-building`), each only when the change can move
  it; Periphery's dead-code scan on the builds' index; the Release
  configuration of the iPhone app, compiled unsigned. Every
  step whose inputs succeeded runs even after another failed, so one red
  test does not hide the rest; a test that hangs fails by name after two
  minutes (five at most), and the failure report stops after ten; the failures, crash reports and result bundles
  (snapshot pictures included) go to the log and the `test-results-apple`
  artifact.
- **Connect IQ** and **Connect IQ build**, on Linux, for the Garmin side;
  **Store listing** for the App Store metadata.

Debug builds treat Swift warnings as errors (`SWIFT_TREAT_WARNINGS_AS_ERRORS`),
in CI and in `tools/check_build.sh`, so the count stays at zero; Release builds
are spared, so a newer Xcode never blocks a release (#1494). The packages are
cached where the « Apple » job resolves them (`build/dd/SourcePackages`, keyed
on `.package.resolved`).

**Build & Test** waits for every job, allows the ones the change did not need
to skip, and is the required check on `main`, with **Lint**. A push to `main`
runs **Apple**, dead-code scan included, and then the **iPhone Duo** walk,
after **Apple** rather than beside it. On `main` a run in progress is
never cancelled: a push made meanwhile waits, and only the newest one waiting
runs (#1489).

Two slow checks run once a night on `main`, and by hand before a release
(Actions › Nightly › Run workflow), rather than on every pull request (#1202):
each took 25 to 35 minutes of a macOS runner, and neither had failed on a
finding, only on the simulator. The **iPhone Duo** walk runs there too, and on
a push to `main`, but no longer on pull requests (#1388). The nightly is one
job, **Nightly checks**: the app is built once for testing, then the three
checks run on that build, each whatever the previous one's outcome, and the
job fails when any of them did (#1604). A scheduled run that fails opens the
issue « La vérification de nuit a échoué », label `ci`, unless one is already
open. The cron is 02:00 UTC; GitHub starts it late, around 08:00 UTC.

**Accessibility audit** (nightly) runs Xcode's accessibility audit (labels, contrast,
hit regions, clipped text, Dynamic Type) on eleven screens of the iPhone app,
in capture mode so every run sees the same day. A finding fails it unless
`FouleeAccessibilityAudit/AccessibilityAuditBaseline.json` lists it: that file
is the known debt, screen by screen, like Periphery's baseline. After fixing a
finding, `tools/accessibility_audit.sh --record` rewrites it — or take the
`accessibility-audit` artifact of the CI run, recorded on CI's simulator; read
the diff before committing, since a line added there is a regression accepted.
`tools/accessibility_audit.sh` alone runs the same check as CI.

What the baseline still accepts is known and kept on purpose (#1337,
[ADR 0037](docs/adr/0037-accessibilite-et-design-system.md), D6):

- **Contrast misread by the audit**: text on a sheet still sliding in,
  measured against the screen behind it (the hydration's « 250 ml » and
  « Verre », the weather's advice, an outing's source and portions, the
  onboarding's lines while it fades in); Encre on Piste's gradient
  (« Commencer », 4.8:1 and more); « Agrandir » on the material over the map.
  The iPhone's quieter text takes `FouleeColor.secondaryText`, 6:1 on the
  glass, and a brand colour on small text its `ReadablePalette.*Text` shade (the accent: `FouleeColor.accentText`);
  text over an illustration sits on `SportPanorama`'s dark gradient (#1444).
- **Dynamic Type the audit does not see.** `scaledNumericFont` grows display
  figures through `@ScaledMetric`, which the audit does not recognise; the
  days still to come in the Bilan's month grow in a text style inside their
  ring, which it reads as fixed; the controls' labels (« Pause », « Maintiens
  pour arrêter ») are capped on purpose and show the large content viewer.

No clipped text is accepted any more: a label wraps, or a row of days takes
its initials at the accessibility sizes (#1444).

**Launch time** (nightly) launches the iPhone app seven times, cold and in capture mode,
and measures each launch until its home is on screen. It fails when the
fastest launch is more than `tolerancePercent` above the one
`FouleeLaunchTime/LaunchTimeBudget.json` records (the fastest, because a busy
runner only adds time). Capture mode exists only in
Debug, so the figure is a Debug launch, meaningful only against itself. After
a change that is slower on purpose, take the `launch-time` artifact of the CI
run — recorded on CI's simulator, not on a faster Mac — or run
`tools/launch_time.sh --record`; `tools/launch_time.sh` alone runs the same
check as CI.

**iPhone Duo** walks through the iPhone app on the iPhone Duo simulator's
inner screen, in capture mode: the home, the Bilan, the settings and back, then
an outing started and ended. A button out of reach in one posture is a
rejection under Guideline 2.1(a). Neither `simctl` nor XCTest can fold the
simulator, so the outer screen is checked by hand. The same job runs
« J'ai bu un verre » and « Où j'en suis aujourd'hui » through AppIntentsTesting,
the way Siri and the widgets do: an intent renamed or dropped fails there.
`tools/smoke_test.sh` runs the same test as CI.

Dependencies update themselves: Dependabot for the GitHub Actions, and the
**Swift packages** workflow for the packages in `Project.swift` — every Monday,
or by hand from the Actions tab, it resolves them afresh on the CI image and
opens a pull request when `.package.resolved` changes. That pull request starts
no CI by itself (GitHub's rule for pull requests opened with the workflow
token): push to it, or close and reopen it, to run the checks.

## Design system

The iPhone, its widgets and its Live Activity share one identity
([ADR 0038](docs/adr/0038-nouvelle-identite-iphone.md), French). The watch's
screens, complications and widgets keep the system font and their colours.

**Colours.** Five colours, one role each, named by role in `FouleeColor`
(`FouleeDesignSystem/Sources/FouleeColor+Identity.swift`), never spelled in a
screen:

| Colour | Value | Role | Tokens |
|---|---|---|---|
| Encre | `#241731` | Text, and the surfaces that stay dark | `ink`, `inkSurface`, `onAction` |
| Piste | `#FF6036` | Starting, the main action, the minutes | `action`, `minutes`, `minutesText` |
| Lilas | `#C5AFFF` | The steps, a selected choice | `accentGradient`, `onAccent` |
| Soleil | `#FFE67B` | A pause, a goal reached on a dark surface, a title over an illustration | `highlight`, `goalReached` |
| Ivoire | `#FBF7F0` | The screens' light background, text on Encre | `background` |

Each role has four shades — light, dark, and both with « Augmenter le
contraste » — and `IdentityPaletteTests` checks 4.5:1 for text and 3:1 for a
ring or a bar. Text on Piste or Soleil is Encre: white on Piste is only 3:1.
Quieter text is `FouleeColor.secondaryText`. The sport's colour, the
heart-rate zones, water's teal and the streak's flame keep their own colours;
text on the teal or the system orange is `FouleeColor.onSignal`, Encre, which
turns white in light mode with « Augmenter le contraste ».

**Picking a text style.** Take a `FouleeFont` style (`largeTitle` …
`caption2`): it is DM Sans at the system style's size and follows Dynamic
Type; semibold and heavier map to Bold, the rest to Regular. Figures that must
line up — a timer, a counter, a column — use `tabularFont(_:weight:)`,
`scaledNumericFont(size:weight:)` or, at a fixed size in a widget,
`FouleeFont.numeric(size:)`: tabular digits with DM Sans's proportional
punctuation. **Never put `.monospacedDigit()` on DM Sans**: it widens the
space, the comma and the colon too (« 6 , 1  km »). A picture drawn off screen
at a fixed size, like a shared image, uses `FouleeFont.fixed(size:)`.

**The embedded font.** DM Sans Regular 400 and Bold 700 sit in
`Foulee/Resources/Fonts` with their licence, the SIL Open Font License 1.1
(`OFL.txt`, see [License](#license)). Each iPhone target lists them in
`UIAppFonts` (`embeddedFonts` in `Tuist/ProjectDescriptionHelpers/InfoPlists.swift`)
and copies them (`embeddedFontsGlob`): the app, the widgets, the Live
Activity and the snapshot tests, since an extension runs in its own process
and registers its own copy. No watch target embeds them.

**Adding an illustration.** Each `SportID` has one in
`Foulee/Resources/FouleeSports.xcassets`, drawn by `SportPanorama`. For a new
sport, add an image set named `FouleeSport_<rawValue>` with three JPEGs of
432 × 176, 864 × 352 and 1296 × 528 pixels (1×, 2×, 3×), no text or logo, the
subject on the right, since a title sits on the left over a dark gradient. No
code changes: `SportPanoramaTests` fails until every sport has its image at
the right size, and a missing image falls back to the sport's tint and glyph.
The PNG originals and the mockups stay out of Git; a clean clone builds with
the 18 illustrations and DM Sans.

**Shared components** live in `Foulee/DesignSystem/Components` and show in the
gallery (`DesignSystemGallery.swift`): the pills `PrimaryButton`
and `SecondaryButton`; the round actions `RoundActionButton` (start,
pause, stop, other sport, quiet) and its bare `RoundActionCircle`;
`GoalTracks`, the goal's Encre card; `EmptyState` for an empty or
missing state; `FigureColumns` for a row of figures
over their captions, all at one size (the largest every figure fits at, then
two to a row); `SportPanorama`; and `SessionBanner` (in
`Foulee/Features/SessionDetail`) for the head of a session. A new screen extends them
rather than drawing its own.

## App icon and symbol

The symbol is a running shoe over a wave, under a sun
([ADR 0040](docs/adr/0040-le-symbole.md), French). Its outline is written
once, in a small Swift script, so the icon and the images the app shows are
reproducible from source:

```sh
swift tools/generate_app_icon.swift
```

It writes the icon (the symbol on Encre, 1024×1024, no alpha) to both the iOS
and watchOS targets' `AppIcon.appiconset/AppIcon.png`, and the symbol alone,
as vector images, to `FouleeMark.imageset` (deepened in light mode, bright in
dark mode) and `FouleeMarkOnInk.imageset` (the icon's colours) in the iPhone's
asset catalogue. It also writes the five other icons the user can choose in
Réglages → Affichage → « Icône » (Ivoire, Calanque, Lavande, Piste, Soleil:
`AppIcon-<Name>.appiconset`) and a vector preview of each of the six
(`AppIconPreview<Name>.imageset`); `AppIconTheme` lists the same names, and
the watch keeps Encre. The outputs are committed so contributors don't have to run
the script every time. The screens show the symbol through `BrandMark` and
`BrandSignature` (`Foulee/DesignSystem/Components/BrandMark.swift`): the
signature at the top of the home, the symbol on the welcome screen's card.

The Garmin launcher and store icons are rendered from the iPhone icon:
re-run `FouleeConnectIQ/tools/render_icons.py` after the script.

## App Store screenshots

Same idea, one step further out: raw simulator captures go in
`appstore-screenshots/raw/`, and

```sh
swift tools/compose_appstore_screenshots.swift
```

turns them into the final boards at the exact sizes App Store Connect
demands. Captions live in the script's `shots` table. Neither the raws nor
the boards are versioned — the capture and upload procedure is, in
[`docs/RELEASE.md`](docs/RELEASE.md#9-screenshots).

## Shortcuts and Siri

Five App Intents carry the gestures made without looking at the screen.
Each one only calls the existing stores ([ADR 0013](docs/adr/0013-raccourcis-et-siri.md),
[ADR 0035](docs/adr/0035-audit-ux-iphone.md) D4).

| Intent | Does | Appears in | Code |
|---|---|---|---|
| « Commencer une sortie » | Opens Foulée and starts an outing: the last sport, or any sport by name | Siri, Raccourcis, Spotlight, Control Center, Lock Screen, Action button (iPhone and Apple Watch Ultra), Siri on the watch, watch Control Center and Smart Stack | `Foulee/Shared/StartOutingIntent.swift`, `FouleeWatch/Shared/StartOutingIntent.swift` |
| « Où j'en suis aujourd'hui » | Answers with the streak, minutes and steps, without opening the app; unlocked iPhone only | Siri, Raccourcis, Spotlight | `Foulee/App/TodayStatusIntent.swift` |
| « J'ai bu un verre » | Logs a glass of water to Santé, without opening the app; on the iPhone the system's « Annuler » takes it back out | Siri, Raccourcis, Spotlight, hydration widget, Control Center, Action button, Siri on the watch, watch Control Center and Smart Stack | `FouleeIntents/Sources/LogWaterIntent.swift`, `FouleeWatch/Shared/LogWaterIntent.swift` |
| « Mettre ma séance en pause », « Reprendre ma séance » | Pause or resume the iPhone outing, or the Apple Watch outing it mirrors, without unlocking; a Garmin outing answers « Mets ta séance en pause depuis ta Garmin. ». No stop: that stays in the app | Siri, Raccourcis, Spotlight, the Live Activity's button on the Lock Screen and in the Dynamic Island | `FouleeLiveActivityModel/Sources/OutingPauseIntents.swift` |

- Siri phrases and Raccourcis tiles: `Foulee/App/FouleeShortcuts.swift`
  and `FouleeWatch/App/FouleeWatchShortcuts.swift`.
- Control Center and Action button controls:
  `FouleeWidget/FouleeControls.swift`.
- A start asked for by a shortcut is parked in `SessionStartRouter`
  (iPhone) or `WatchPendingStart` (watch); the home takes it and starts the
  session as its own button does.
- Every sheet and full screen of the iPhone home goes through `HomeRouter`
  (`Foulee/Navigation/HomeRouter.swift`): one at a time, and what is asked
  meanwhile (a link, a notification, a shortcut's start) waits for the one
  on screen to close. A start that waited more than 10 s is dropped.

## Reliability and diagnostics

There is no server, so nothing is collected unless the user sends it
([ADR 0014](docs/adr/0014-fiabilite-et-diagnostics.md)). What is measured, and
where to read it:

| What | Where it is kept | How to read it |
|---|---|---|
| Crashes, hangs, slow launches, CPU and disk-write exceptions (MetricKit, iPhone only) | On the iPhone, ten payloads and a month at most (`Foulee/Diagnostics/DiagnosticsCollector.swift`) | Réglages › À propos › « Signaler un problème »: the summary in a GitHub issue, or the full report through the share sheet |
| Background wakes (Health observers, app refresh, Garmin snapshot, watch water observer) | Unified log, `background` category | Console.app or `log stream`: see [docs/BACKGROUND.md](docs/BACKGROUND.md) |
| Launch time | Nightly workflow, **Launch time** step, `launch-time` artifact | Fails the night's run when the fastest of seven launches exceeds `FouleeLaunchTime/LaunchTimeBudget.json` by more than its tolerance (see [CI](#ci)) |
| Watch outing stopped on low battery | Unified log, `session` category | « batterie critique, sortie arrêtée » |
| A fallback taken during an iPhone outing (no workout session, no re-read, no notice) | Unified log, `session` category (`Logger.fallback`) | The step that failed and the system's reason: see [ADR 0029](docs/adr/0029-seances-fiables.md) |
| Watch sets that no longer decode | The watch's preferences, `watch.sessionDetails.unreadable` | Kept once, never overwritten; the `session` category logs it |
| Wait for real data (Today, Bilan, a session's detail) | Signposts in Instruments' Points of Interest, and the unified log, `performance` category (`FluidityInterval`) | `log stream --subsystem com.eno33.foulee --predicate 'category == "performance"'` on a device in Release: see [ADR 0026](docs/adr/0026-app-fluide.md) |

- Every degraded state is a case of `DegradedState` (`FouleeDomain`), shown by
  `DegradedBanner`; Réglages › « Autorisations » lists the refused ones.
- No log line and no report holds a health value or a position.

## Localization

Strings are localized via **String Catalogs** (`.xcstrings`) — one per target:
- `Foulee/Resources/Localizable.xcstrings` (iPhone app, French and English)
- `FouleeDomain/Resources/Localizable.xcstrings` (text the kit writes itself — activity names, highlights — French and English)
- `FouleeWatch/Resources/Localizable.xcstrings` (Watch app)
- `FouleeWatchWidget/Resources/Localizable.xcstrings` (Watch widget)
- `FouleeWidget/Resources/Localizable.xcstrings` and `FouleeLiveActivity/Resources/Localizable.xcstrings` (iPhone widgets and Live Activity, French and English), with an `InfoPlist.xcstrings` each for the extension's name

`Project.swift` enables:
- `SWIFT_EMIT_LOC_STRINGS` — the compiler extracts every localizable literal (`Text("…")`, `String(localized:)`, a `LocalizedStringResource` argument).
- `STRING_CATALOG_GENERATE_SYMBOLS` — generates type-safe accessors (`Text(.welcomeTitle)` works once a key is in the catalog).
- `LOCALIZATION_PREFERS_STRING_CATALOGS` — makes `.xcstrings` the canonical store.

Source language is **French**. The rules that keep a string translatable:

- A component takes its text as `LocalizedStringResource`, never `String`: `Text(someString)` is shown verbatim. Text already in the screen's language (a figure, a label the kit wrote) goes through `.verbatim(_:)`.
- Text built outside a view is `String(localized: "…")` in the apps, `kitText("…")` in FouleeDomain. `kitText` reads the kit's catalog in `Locale.app`, the language of the app showing it, so an English iPhone and a French-only watch never mix.
- One literal per sentence: `"a " + "b"` is never extracted. Counts are plural variations in the catalog (`%lld jours` → « 1 jour », "1 day"), not `count > 1 ? "s" : ""`.
- `Locale.app` follows the languages whose `Localizable` table the app actually ships, plus French, the source: a target speaks English once its catalog does.
- A key carries no unit: « km », « kg », « L » and « /km » come from the formatters of `FouleeDomain` as an argument (`Distance · %@`, `%@ visés`), so the same sentence reads in miles and pounds ([ADR 0042](docs/adr/0042-l-anglais-partout.md) D3).
- Every key has an English value in the « translated » state, or Lint fails (`tools/check_string_catalogs.py`).

To refresh the catalogs from the code: `xcodebuild -exportLocalizations -project Foulee.xcodeproj -localizationPath <dir> -exportLanguage en`, then translate the new keys in Xcode.

## Release

Foulée ships to **TestFlight automatically** when you push a version tag:

```sh
git tag v0.1.0
git push origin v0.1.0
```

The version comes from the tag, the build number from the commit count. The
tag needs the version's notes in `docs/releases/`; the App Store submission is
a workflow run by hand, approved, then released in phases. See
[docs/RELEASE.md](docs/RELEASE.md#a-versions-journey-from-the-tag-to-the-app-store)
for the whole journey, the one-time App Store Connect setup and the GitHub
secrets the workflows need.

## Conventions

- **Commits** — [Conventional Commits](https://www.conventionalcommits.org/) (`feat:`, `fix:`, `chore:`, `refactor:`, `test:`, `docs:`, `ci:`)
- **PRs** — small, focused, one PR per task
- **Style** — SwiftLint enforces every rule, in CI and in `tools/check_build.sh`; `.swift-format` only lays code out (Xcode's « Format File »), at SwiftLint's 140 columns, with its own rules off so no rule is applied by both
- **Errors** — no `try`/`catch` blocks; use `throws` + propagation, `Result`, or `do { try await … }` at the highest sensible boundary only
- **Shared code** — models and pure logic go in `FouleeDomain`, tested on macOS; what other targets use is `public` ([ADR 0007](docs/adr/0007-fouleekit-logique-pure.md))
- **Sports and metrics** — a sport is a `SportDescriptor`, a day metric a `MetricID`, both in `FouleeDomain`; adding one never adds a `switch` to a view. System clients go in `FouleeHealth` (one `WorkoutEngine` for the iPhone and the watch), shared UI in `FouleeDesignSystem` ([ADR 0018](docs/adr/0018-un-sport-est-une-configuration.md), [ADR 0019](docs/adr/0019-socle-multi-sport.md))
- **Concurrency** — the iPhone and watch apps are main-actor by default: data types, pure logic and system clients are `nonisolated`, heavy async work is `@concurrent` ([ADR 0006](docs/adr/0006-isolation-main-actor-par-defaut.md))
- **Watch screens** — one main action per screen, pinned at the bottom and run by a double tap; a choice closes with the system's close button; session pages follow the Exercice app's order, a new page goes at the end of the row; every action answers at once and its result is felt when known ([ADR 0008](docs/adr/0008-interface-montre.md), [ADR 0034](docs/adr/0034-audit-ux-montre.md)). On Garmin, the same content with the native activity app's buttons and system components ([ADR 0009](docs/adr/0009-app-garmin-seance.md))
- **Tests** — never read the real clock: inject it with `@Dependency(\.date)` / `\.continuousClock`, on the phone and the watch alike, and run at `referenceNoon` or `ManualClock.origin`; SwiftLint's `real_clock_in_tests` fails a test file that reads `Date.now`, `Date()` or a bare `.now` (`ContinuousClock.now`, a measured deadline, passes). A precondition is `try #require(…)`, not a `guard` that records an issue and returns; nothing sleeps: a test waits for the condition it checks with the shared `waitUntil` (`FouleeTests/WaitUntil.swift`, bounded at 30 s, compiled into the phone and watch tests), and checks that something did not happen after `drainMainActor()`
- **Icons and colours** — named in `FouleeIcon` and `FouleeColor`, never spelled in a screen: a SwiftLint rule refuses it, App Intents and App Shortcuts aside ([ADR 0007](docs/adr/0007-fouleekit-logique-pure.md), D5)
- **iPhone fonts** — in the iPhone app, its widgets and the Live Activity, SwiftLint fails on `.monospacedDigit()` (rule `monospaced_digit_ios`: use `tabularFont`, `scaledNumericFont` or `FouleeFont.numeric`) and on a system text style such as `.font(.body)` (rule `system_text_style`: text takes `FouleeFont`). A symbol sized by a text style opts out with `// swiftlint:disable:next system_text_style` ([ADR 0038](docs/adr/0038-nouvelle-identite-iphone.md) D3)
- **Design system** — one token per role, in `FouleeDesignSystem`, never rebuilt in a screen: the small section title is `sectionEyebrow` (`sectionEyebrow(wristSize:)` on the watch, also used by `SheetHeader`); greys are `FouleeColor.faint`, `.subtleFill`, `.track`, `.hairline` and `.muted`, no `Color.gray.opacity` elsewhere; quieter text is `FouleeColor.secondaryText` on the iPhone (`quietText` in a view the watch shares) and `.secondary` on the watch; corner radii are `FouleeRadius.hero` 28, `.card` 22, `.inner` 16, `.chip` 12, `.icon` 9; figures are `MetricTile` (`.legend` beside a ring); water's symbols are `WaterGlyph` in `FouleeDomain`. A new need extends a token instead of adding one beside it ([ADR 0037](docs/adr/0037-accessibilite-et-design-system.md), D7). The iPhone's palette, font, illustrations and shared components are in [Design system](#design-system) ([ADR 0038](docs/adr/0038-nouvelle-identite-iphone.md)); the watch keeps its look
- **Accessibility** — every control answers on 44 × 44 pt (`touchTarget(drawn:)` when drawn smaller); animations go through `motionAnimation` / `motionTransition`, so nothing travels under Reduce Motion; text uses a `FouleeFont` text style or `scaledSystemFont` / `scaledNumericFont`, widgets included, and nothing is drawn under 11 pt; brand-coloured small text takes its `ReadablePalette.*Text` or `labelTint` shade, and the accent on small text is `FouleeColor.accentText` on the iPhone; colour never speaks alone (a glyph or a word beside it); a VoiceOver label on every figure; a line added to the accessibility audit's baseline is justified in its PR ([ADR 0037](docs/adr/0037-accessibilite-et-design-system.md))
- **Words** — one French word per idea, on the iPhone, the watch, widgets, the Live Activity, notifications and Garmin alike. New text follows this glossary (the audit of 17/12/2026, epic #1294, [ADR 0036](docs/adr/0036-un-mot-par-idee.md), French):

  | Idea | Word | Never |
  |---|---|---|
  | Any recorded workout | **séance** | « activité » |
  | A workout outdoors (`descriptor.isOuting`) | **sortie** | « sortie » for a gym, pool or yoga session ([ADR 0030](docs/adr/0030-chaque-ecran-parle-du-sport.md), D2) |
  | Days in a row with the goal met | **N jours d'affilée**, badge « N j » | « série » on its own, « j de série » |
  | Days off the count, asked for ([ADR 0044](docs/adr/0044-faire-une-pause.md)) | **pause** | « joker », « gel » |
  | A strength set | **série** (strength screens only) | — |
  | The week or month summary | **Bilan** | « récap » |
  | One sport's part of a multi-sport outing | **portion** (EN « segment ») | « frise », « parts » |
  | A step of an interval plan or a triathlon | **étape** | — |
  | Goal reached today | **objectif atteint**; « tenu » only in a count of days (« 4/7 jours tenus ») | — |
  | Activity minutes | **minutes d'activité**, « min d'activité » | « min actives », « Activité » alone |
  | Preferred time of day | **créneau** | « fenêtre », « plage horaire » |
  | The hours between which water reminders come | **horaires** | « créneau » |
  | Heart rate | **fréquence cardiaque**, unit **bpm** | « rythme cardiaque », « FC », « cardio », « BPM » |
  | The path walked | **parcours**; its map view is the **carte** | « plan », « tracé » |
  | Climb and descent | **montée**, **descente** | « D+ », « D− » |
  | The Apple Watch | **ta montre** | « ta Watch » |
  | The location permission | **position**, as in iOS Settings | « localisation » |
  | The link to the Health app | **Ouvrir Santé** (it opens Santé's home, not the session) | « Voir dans Santé », « Ouvrir dans Santé » |
  | Go on after a pause | **Reprendre** | « Repartir », « Poursuivre » |
  | Start | **Démarrer** | « Repartir » |
  | Stop recording | **Arrêter**; the summary closes with **OK** | « Terminer » after stopping |
  | Drop a session not yet saved | **Annuler la séance** while it runs; an outing Santé refused is dropped with **Abandonner**, on the iPhone and on the watch | « Supprimer » (reserved for deleting from Santé) |
  | Leave an editor with unsaved changes (a routine, a gym) | **Abandonner**: « Abandonner les modifications ? », then « Abandonner » or « Continuer » | « Annuler » that closes without asking |
  | A session sent to the watch's Exercice app for a chosen time | a **défi**, that one **programme** (« Programmer sur ta montre ») | « planifier », « planification » |
  | A glass logged | **Verre noté : +250 ml** | « C'est noté », « Verre enregistré », « mL » |
  | How fresh a figure is | **il y a 3 min** | « MAJ », « Relevé il y a » |
  | Statistics | **Statistiques** | « STATS », « Auj. » |

  An error message names what to do, in one sentence, from the kit's closed list `FailureNotice`; the system's own text is never shown alone.
- **Units**: a figure with a unit goes through a formatter of `FouleeDomain` that takes a `UnitSystem` (`distanceText`, `paceText`, `elevationText`, `loadText`, `volumeText`…), never a hand-written « km », « kg » or « L »; what is stored or exchanged is metric and named after its unit; a value the user enters has a scale per unit with round steps and a round-trip test; `units: .metric` marks what stays metric on purpose ([ADR 0042](docs/adr/0042-l-anglais-partout.md))
- **Positive code** — guard-based early returns, declarative SwiftUI, no flag-based branches when a value-based one will do

## License

MIT — see [LICENSE](LICENSE).

The DM Sans font in `Foulee/Resources/Fonts` is © The DM Sans Project Authors, under the SIL Open Font License 1.1 — see [OFL.txt](Foulee/Resources/Fonts/OFL.txt).
