# ADR 0019 — Socle multi-sport : un catalogue de métriques, un moteur de séance, des modules par responsabilité

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#798](https://github.com/getfoulee/foulee/issues/798) — [#721](https://github.com/getfoulee/foulee/issues/721), [#722](https://github.com/getfoulee/foulee/issues/722), [#724](https://github.com/getfoulee/foulee/issues/724), [#725](https://github.com/getfoulee/foulee/issues/725), [#726](https://github.com/getfoulee/foulee/issues/726), [#730](https://github.com/getfoulee/foulee/issues/730), [#731](https://github.com/getfoulee/foulee/issues/731), [#732](https://github.com/getfoulee/foulee/issues/732), [#741](https://github.com/getfoulee/foulee/issues/741), [#742](https://github.com/getfoulee/foulee/issues/742), [#811](https://github.com/getfoulee/foulee/issues/811), [#818](https://github.com/getfoulee/foulee/issues/818)
- **Complète** : ADR 0007 (logique pure), ADR 0017 (API Santé de la WWDC26), ADR 0018 (un sport est une configuration)

## Contexte

L'ADR 0018 a fait du sport une donnée : `SportID` et `SportDescriptor`. Le reste du code restait taillé pour la marche :

- chaque métrique du jour avait plusieurs lecteurs HealthKit (l'app, les widgets, la montre, la complication), chacun avec son unité et sa conversion ;
- l'iPhone et la montre avaient chacun leur moteur de séance (`PhoneWorkoutSessionHolder`, `WatchWorkoutHealthKit`) et leur instantané de séance (`PhoneSessionSnapshot`, `WatchSessionSnapshot`) ;
- les types s'appelaient `WalkSession`, `ActiveWalkStore`, `WalkSplit`… et la préférence était un mode marche / course / les deux ;
- FouleeKit mêlait les modèles purs, et des fichiers HealthKit, CoreMotion ou SwiftUI étaient compilés dans plusieurs cibles à la fois ;
- chaque écran dessinait ses chiffres à sa façon.

Ajouter le vélo ou la natation aurait demandé de rouvrir tout cela, sport par sport.

## Décisions

### D1 — La série compte toute séance Santé

- La série lit déjà toutes les séances de Santé, sans filtre de sport (`HealthKitTodaySums.workoutIntervals`). Des tests du domaine le prouvent : une sortie à vélo sans minutes d'exercice Apple complète la journée, et une sortie enregistrée à la fois par Garmin et l'Apple Watch ne compte qu'une fois (#741).
- On le dit : « Ta série compte toutes tes activités » à la prise en main et dans les réglages.

### D2 — Un catalogue de métriques, une source par métrique

- `MetricID` (FouleeDomain) est le catalogue des métriques du jour : titre, unité d'affichage, formats, texte VoiceOver, symbole SF, forme compacte (« 8,2k ») et source HealthKit (quantité et unité, déjà celle de l'affichage) (#721).
- Une seule traduction vers HealthKit (`MetricID` dans `FouleeHealth/Sources/HealthKitTodaySums.swift`). L'app, les séries, les autorisations, le rafraîchissement en arrière-plan, les widgets, la montre et sa complication la lisent. Aucun lecteur ne convertit plus les mètres lui-même.
- Les couleurs des métriques vivent à part, dans FouleeDesignSystem (`MetricID+Style`), pour que le domaine reste sans SwiftUI.
- `StatMetric` et `WatchStatMetric` gardent leur nom et leurs valeurs brutes : les widgets et complications déjà configurés gardent leur métrique.

### D3 — Le descripteur porte les règles d'affichage et de comparaison

- Les métriques en direct d'un sport (`SportDescriptor.liveMetrics`, `showsElevation`) disent ce que la Live Activity et l'écran de séance montrent : les pas si le podomètre les compte, la distance s'il y a un tracé, les calories toujours, le dénivelé si l'altimètre suit (#732). Un sport sans distance n'affiche jamais « 0,00 km ».
- Les règles des repères (`comparesPace`, `leadingRecord`) et les mots du sport dans une phrase (« tu marches », « randonnée ») sont aussi dans le descripteur. `SessionBenchmark` et `SessionHighlight` n'ont plus aucun `if` sur un sport (#742).
- Le Bilan gagne une section « Par sport » quand la période mêle plusieurs sports.

### D4 — Un seul `WorkoutEngine` pour l'iPhone et la montre

- `WorkoutEngine` (FouleeHealth) mène une séance `HKWorkoutSession` + `HKLiveWorkoutBuilder` sur les deux appareils : configuration tirée du descripteur, démarrage, pause, fin, tracé, reprise après un plantage (#730, sur l'API iOS 26 retenue par l'ADR 0017).
- **Les deux appareils ne diffèrent que par ce que leur builder enregistre**, `WorkoutCollection` :
  - `.measured` sur la montre, source de référence pendant une sortie ; les types mesurés viennent des capacités du sport (`WorkoutEngine.collectedTypes(for:)`) ;
  - `.nothing` sur l'iPhone, car iOS écrit déjà les pas et la distance du téléphone : les ajouter compterait la journée deux fois.
- Le changement de sport en cours de sortie (marche ↔ course) est une opération du moteur, `changeSport(of:at:route:to:delegate:)` : il enregistre l'étape en cours jusqu'à la frontière et ouvre la suivante à cet instant. Santé reçoit toujours une séance par sport, car HealthKit refuse une sous-activité d'un autre sport (ADR 0002, D7).
- **Mise à jour du 25/12/2026** (audit du 24/12/2026, ADR 0041) : la signature est `changeSport(of:at:to:delegate:expiringAfter:)` et rend un `SportChange` (#1576). La fermeture de l'étape et l'ouverture de la suivante abandonnent chacune après le délai d'enregistrement. Une étape que Santé n'a pas enregistrée est rendue dans `SportChange.unsaved` et l'étape suivante s'ouvre quand même (ADR 0029 D1 et D3).
- Le moteur est une structure de closures : les machines à états des stores se testent avec des doublures, sans appareil.

### D5 — Un seul `SessionSnapshot` dans tous les sens

- `SessionSnapshot` (FouleeDomain) décrit une sortie en cours : début, phase (`active`, `paused`, `ended`) et chiffres. Il remplace les deux instantanés et circule montre → iPhone (séance miroir), iPhone → montre (WatchConnectivity) et Garmin → iPhone (#730).
- **Compatible dans les deux sens avec les versions précédentes** : il écrit les clés des deux anciens formats et lit l'un comme l'autre. Des tests figent ces formats.

### D6 — Des noms de séance, pas de marche ; des sports favoris, pas un mode

- Les types de séance portent le nom de la séance : `SessionRecord`, `ActiveSessionStore`, `KilometreSplit`, `SessionState`… (#722). Aucune chaîne stockée ne change, et `WalkActivityAttributes` garde son nom : ActivityKit retrouve une Live Activity par le type de ses attributs.
- La préférence devient un ensemble de sports favoris (`preferences.favoriteSports`, version de schéma 1). `FavoriteSportsPreference.migrate` convertit l'ancien mode, de façon idempotente (#731).
- Le mode reste écrit, déduit de l'ensemble, pour ce qui le lit encore : la montre, l'app Garmin, le widget et une version plus ancienne sur un autre iPhone via iCloud. Un sport qu'une version ne connaît pas est ignoré à la lecture et conservé à l'écriture.

### D7 — Des modules par responsabilité

FouleeKit est découpé (#725) ; plus aucun fichier source n'est compilé dans deux cibles, sauf exception nommée (#818).

| Module | Contenu | Plateformes |
| --- | --- | --- |
| **FouleeDomain** (ex-FouleeKit) | modèles et règles pures : sports, métriques, séance, série, Bilan | iOS, watchOS, macOS (tests) |
| **FouleeHealth** | adaptateurs système : HealthKit (`WorkoutEngine`, `SportID+HealthKit`, sommes du jour, `WaterLog`), un client CoreMotion par capteur (`PedometerClient`, `AltitudeClient`, `MotionActivityClient`, #726), `RouteRecorder` | iOS, watchOS |
| **FouleeDesignSystem** | couleurs, polices, icônes, palettes, `MetricTile` | iOS, watchOS |
| **FouleeIntents** | `LogWaterIntent`, enregistré par l'app et le widget via un `AppIntentsPackage` (#724) | iOS |
| **FouleeLiveActivityModel** | les attributs de la Live Activity, liés par l'app et son extension | iOS |

- Les identifiants de bundle ne changent pas : FouleeDomain reste `com.eno33.foulee.kit` et `com.eno33.foulee.kit.watch`.
- **Exceptions assumées** : `StartOutingIntent` reste compilé par l'app et le widget, car l'entraînement de Siri doit trouver son `AppEnum` dans chaque processus ; trois aides de test sont partagées entre cibles de test.
- `StreakEntry` est une donnée simple du domaine ; le widget et la complication le déclarent chacun `TimelineEntry`, pour que le domaine reste sans WidgetKit.

### D8 — Un seul `MetricTile` pour tous les chiffres

- `MetricTile` (FouleeDesignSystem) dessine chaque chiffre : deux formes (`.card`, `.compact`), trois tailles. Il remplace une dizaine de variantes, de l'accueil à la Live Activity et aux complications (#811). Le fond et les marges restent ceux du conteneur.

## Conséquences

- **Ajouter un sport** : un cas de `SportID`, son descripteur (capteurs, métriques en direct, repères, type Santé, nom Garmin), ses libellés. Le moteur, la Live Activity, le Bilan et les repères suivent sans `switch` nouveau. Les épics Premiers sports et Vélo et natation l'ont fait ainsi.
- **Ajouter une métrique du jour** : un cas de `MetricID` avec sa source, sa couleur dans `MetricID+Style` ; tous les lecteurs l'obtiennent.
- **Où va un fichier** : une règle ou un modèle pur dans FouleeDomain (ADR 0007) ; un appel à HealthKit, CoreMotion ou CoreLocation dans FouleeHealth ; une couleur, une police ou une vue partagée dans FouleeDesignSystem. Avant d'ajouter un fichier à une liste de `Project.swift`, trouver le module qui l'accueille.
- **Compatibilité** : les valeurs brutes de `SportID`, `StatMetric` et `WatchStatMetric`, les clés de `SessionSnapshot` et le mode écrit à côté des favoris ne changent jamais : des données d'utilisateurs et des versions plus anciennes en dépendent.
- **Dette datée** : `WalkActivityAttributes` disparaît une version après `SessionActivityAttributes` (retiré par #1598 : une Live Activity vit 12 h au plus, aucune de ce type ne peut encore exister).
- **Reste ouvert** : rejouer de vraies traces de sortie contre la détection (#727), qui attend des enregistrements faits dehors.
