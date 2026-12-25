# ADR 0039 — Vérifier sans runner fiable : main en entier, tests bornés et déterministes, zéro avertissement

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#1487](https://github.com/getfoulee/foulee/issues/1487) — [#1488](https://github.com/getfoulee/foulee/issues/1488) à [#1496](https://github.com/getfoulee/foulee/issues/1496)
- **Complète** : ADR 0007 (tests déterministes, outils), ADR 0016 (parcours d'une version), ADR 0038 D10 (les tests complets locaux font foi quand les runners macOS sont en panne)

## Contexte

L'audit du 23/12/2026 (sur v1.73.0) a relevé que la vérification elle-même n'était pas sûre :

- un test bloqué ou un `xcresulttool` figé retenaient un runner macOS jusqu'à la limite de GitHub, sans dire quel test ;
- sur `main`, un merge annulait la vérification du précédent : un commit pouvait n'avoir jamais été vérifié en entier ; le job « iPhone Duo » prenait un second runner macOS à côté de « Apple » ;
- le repli de l'ADR 0038 D10 (« les tests complets locaux font foi ») n'avait pas de script : chacun lançait les tests à sa façon ;
- SwiftLint ne voyait pas les cibles de tests UI, de captures ni de temps de lancement, et le cache des paquets n'était pas là où la CI les résout ;
- une quarantaine de fichiers de tests lisaient encore la vraie horloge, chacun avec sa propre boucle d'attente ;
- le build sortait des avertissements Swift 6 et d'API dépréciée, qui en masquaient de nouveaux ;
- `WatchWorkoutStore` touchait la limite de longueur de fichier.

## Décisions

### D1 — `main` est vérifié en entier, un runner macOS à la fois (#1489)

- Sur `main`, une exécution en cours n'est plus annulée par le merge suivant : les pushes faits entre-temps attendent, et seul le plus récent tourne (`cancel-in-progress` sur les pull requests seulement).
- « iPhone Duo » tourne après « Apple », quel que soit son résultat, au lieu d'à côté. Les trois jobs de la nightly s'enchaînent de la même façon. Un push sur `main` ne tient qu'un runner macOS à la fois. Aucun job n'est renommé : `Lint` et `Build & Test` restent les vérifications exigées.
- **Mise à jour (#1604)** : la nightly est un seul job, « Nightly checks ». L'app est compilée une fois (`build-for-testing`), puis l'audit d'accessibilité, le temps de lancement et le parcours iPhone Duo tournent sur ce build (`test-without-building`), chacun quel que soit le résultat du précédent ; la dernière étape fait échouer le job si l'un a échoué. Trois jobs compilaient trois fois l'app, 18 min de build pour 5 min de tests. Une exécution planifiée qui échoue ouvre l'issue « La vérification de nuit a échoué » (label `ci`), sauf si elle est déjà ouverte.

### D2 — Tout ce qui peut bloquer a une limite de temps (#1488)

- Un test qui ne rend pas la main échoue par son nom après 2 min (5 au plus) : `tools/ci_test_without_building.sh` passe `-test-timeouts-enabled YES`, `-default-test-execution-time-allowance 120` et `-maximum-test-execution-time-allowance 300`.
- Le rapport d'échec (`report-test-failure`) s'arrête après 10 min. Un result bundle sans résumé est signalé incomplet, et ses pièces jointes ne sont plus exportées, car c'est là que `xcresulttool` se figeait.
- Chaque étape de la nightly qui prépare le projet ou lance une vérification a sa propre limite.

### D3 — Un script pour les tests complets en local (#1490)

- `tools/check_build.sh --tests` lance, sur ce que le script vient de construire, les tests iPhone (FouleeTests, FouleeSnapshotTests) puis ceux de la montre, par `tools/ci_test_without_building.sh` comme la CI, et donne le nombre de tests de chaque suite. `--periphery --tests` vérifie ce que vérifie le job « Apple » : c'est le repli de l'ADR 0038 D10.
- Les simulateurs sont choisis comme en CI (OS le plus récent, un simulateur démarré de préférence) ou nommés par `IOS_SIMULATOR` et `WATCH_SIMULATOR`. Aucun n'est créé. Une nouvelle tentative ne redémarre que son propre simulateur.
- Periphery garde son propre index (`FouleeCheck-periphery`) : sur un Mac partagé, vider l'index de `FouleeCheck` casserait les builds d'autres branches, et un index partagé fausserait l'analyse. Regagner cette place disque reste un choix du propriétaire.

### D4 — SwiftLint voit toutes les cibles (#1491)

- `FouleeLiveActivityModel`, `FouleeScreenshots`, `FouleeWatchScreenshots`, `FouleeSmoke`, `FouleeAccessibilityAudit`, `FouleeSnapshotTests` et `FouleeLaunchTime` sont lintés comme le reste.
- Le cache de la CI garde `build/dd/SourcePackages`, là où « Apple » résout ses paquets, avec `.package.resolved` dans sa clé.

### D5 — Une seule attente, jamais la vraie horloge (#1492, #1493)

- Une seule aide, `waitUntil` (`FouleeTests/WaitUntil.swift`), compilée dans les tests du téléphone et de la montre, attend une condition 30 s au plus, en temps et non en nombre de tours, et signale un problème si la condition n'arrive jamais. Elle remplace `yieldUntil`, les `settle(until:)`, `waitFor` et les boucles écrites à la main. Vérifier que quelque chose n'arrive pas passe par `drainMainActor()`.
- Les tests tournent à un instant fixe : `referenceNoon` (midi dans le fuseau du Mac, partagé avec les tests du kit) ou `ManualClock.origin` sur la montre. Une vingtaine de lectures réelles ont été remplacées ; la plupart des fichiers relevés lisaient déjà une heure injectée.
- La règle SwiftLint `real_clock_in_tests` refuse `Date.now`, `Date()` ou un `.now` nu dans un dossier `*Tests/`. Passent les instants injectés (`Self.now`, `clock.now`, `$0.date.now`) et `ContinuousClock.now`, une échéance mesurée et jamais une date. Seule exception : l'horodatage « Il y a » du widget, que le système dessine avec sa propre horloge, signalé par `swiftlint:disable:next`.
- Le flake « Bilan never appeared » : la page du Bilan porte l'identifiant `recap.screen` ; `openWeekRecap` attend 5 s après « Ta semaine », touche une seconde fois si la feuille ne s'est pas ouverte, puis échoue avec « Bilan sheet never appeared ». Une feuille jamais ouverte et une lecture jamais finie n'ont plus le même message.

### D6 — Zéro avertissement, en Debug seulement (#1494)

- Les builds Debug (CI et `tools/check_build.sh`) traitent les avertissements Swift comme des erreurs (`SWIFT_TREAT_WARNINGS_AS_ERRORS[config=Debug]`), cibles de tests UI comprises.
- Les builds Release ne le font pas : un avertissement venu d'un Xcode plus récent ne bloque jamais une publication le jour même.
- L'initialiseur déprécié de `HKWorkout`, dont les tests ont besoin, est appelé à travers un protocole : c'est la seule façon d'obtenir un `HKWorkout` sans appareil.

### D7 — `WatchWorkoutStore` découpé (#1495)

Un découpage partiel, sans changement de comportement : les écrans de la montre, les clés enregistrées (`session.strength`, `session.routinePlan`, `session.intervalRun`) et leur format ne bougent pas.

- Sortent du store, avec leur propre état privé : `WatchStrengthSession` (séries, routine, références, sauvegarde pour la reprise) et `WatchTraceRecorder` (l'enregistreur caché de traces de détection, #727).
- Passent en logique pure dans FouleeDomain, testée sur macOS : `IntervalRun` (passage d'étape, « Suivant », statut) et `MirrorSendSchedule` (quand un instantané part vers l'iPhone, ADR 0031 D8). Trois propriétés du store n'en font plus qu'une.
- Découpés aussi : `WorkoutEngine+Configuration.swift` et `RecapScreen+Chrome.swift`. `WatchWorkoutStore.swift` passe de 497 à 478 lignes, `WorkoutEngine.swift` de 479 à 361, `RecapScreen.swift` de 463 à 415.
- Le store reste proche de la limite de 500 lignes : un nouveau rôle de la séance montre part dans son propre type plutôt que dans une extension du store.
- **Mise à jour du 25/12/2026** (audit du 24/12/2026, ADR 0041) : `WatchWorkoutStore.swift` fait 461 lignes, `ActiveSessionStore.swift` 487, `WorkoutEngine.swift` 390, `RecapScreen.swift` 426. L'horloge, l'étape en cours, la détection et les annonces sont sorties des deux stores vers des types purs (`SessionClock`, `LegInFlight`, `GaitTracking`, `SessionCues`, #1578), et la fermeture de la séance vers `WatchWorkoutStore+Closing.swift` (#1575).

## Conséquences

- Une PR donne les résultats de `tools/check_build.sh --periphery --tests` (nombre de tests iPhone, captures, montre) quand les runners macOS manquent ; le job `Lint` sous Linux reste exigé (ADR 0038 D10).
- Un nouvel avertissement fait échouer le build Debug : il se corrige dans la PR qui l'introduit.
- Un nouveau test lit une heure injectée et attend par `waitUntil` ; la règle `real_clock_in_tests` le rappelle.
