# ADR 0007 — FouleeDomain : la logique pure dans un framework testé sur macOS

- **Statut** : acceptée (2026-10)
- **Issues** : [#425](https://github.com/getfoulee/foulee/issues/425)
- **Mise à jour** : le framework s'appelait FouleeKit jusqu'à [#725](https://github.com/getfoulee/foulee/issues/725). Les adaptateurs système vivent désormais dans FouleeHealth, l'interface partagée dans FouleeDesignSystem (ADR 0019, D7).

## Contexte

Le job iOS passe environ 7 minutes sur l'étape « Test (iOS) », alors que les tests eux-mêmes tournent en une quinzaine de secondes. Le reste sert à installer et lancer le test host, l'app Foulée entière avec l'app montre embarquée, dans le simulateur iOS 27. Le job watchOS paie le même prix.

La plupart de ces tests portent pourtant sur de la logique pure : modèles, calculs, formats. Cette logique n'a besoin ni d'UIKit, ni de HealthKit, ni d'un simulateur.

Le code partagé entre les cibles était compilé plusieurs fois. Chaque extension et l'app montre listaient, dans `Project.swift`, les fichiers de `Foulee/Shared/` dont elles avaient besoin, avec leurs dépendances transitives. Un oubli dans une liste ne se voyait qu'à la compilation de la cible concernée.

## Décisions

### D1 — Un framework `FouleeDomain`, compilé pour iOS, watchOS et macOS

- **Contenu** : les modèles et la logique pure partagés, sous `FouleeDomain/Sources/`.
- **Consommateurs** : l'app, la montre, les widgets et la Live Activity l'importent (`import FouleeDomain`) au lieu de compiler les mêmes fichiers.
- **macOS ne sert qu'aux tests.** Aucune app Mac n'est prévue.
- **Le framework n'importe que ce qui existe sur les trois plateformes** : Foundation, `os`, CoreLocation. SwiftUI, HealthKit, ActivityKit et AppIntents restent hors du kit.

### D2 — Ses tests tournent sur macOS, sans simulateur

- **`FouleeDomainTests`** (Swift Testing) tourne sur le runner lui-même, dans le job CI « Kit ». Il n'y a ni simulateur à démarrer ni app hôte à installer.
- **`FouleeTests` et `FouleeWatchTests`** gardent ce qui a besoin de l'app : stores, vues, intégrations système.
- **La cible macOS est signée en local** (`CODE_SIGN_IDENTITY = -`). Elle ne demande aucune équipe, ni en CI ni sur un Mac de développeur.
- **La copie montre a son propre identifiant** (`com.eno33.foulee.kit.watch`). L'app iPhone embarque le framework, et l'app montre qu'elle contient aussi : App Store Connect refuse deux bundles du même identifiant sous une app iOS (ITMS-90685).

### D3 — L'API du kit est `public`, et rien de plus

- Ce qu'une autre cible utilise est `public`. Une structure construite hors du kit déclare son initialiseur `public`, car Swift ne rend pas public l'initialiseur memberwise.
- Le reste garde sa visibilité. Les tests du kit utilisent `@testable import FouleeDomain`.
- **Isolation** : le kit n'active pas le main actor par défaut (ADR 0006). Ses types sont `nonisolated`, comme l'exige la règle pour les données et la logique pure.

### D4 — Une migration par étapes

1. **Cette étape** : les fichiers de `Foulee/Shared/` qui ne dépendent que de Foundation, `os` et CoreLocation, avec les fichiers dont ils dépendent (`ActivityMode`, `Coordinate`, `MotionActivityReading`, `HydrationNotification`, `ActiveMinutes`), et leurs tests.
2. **Ensuite** : les calculs de l'app, dossier par dossier, une PR par dossier.
   - **Health** : les modèles et calculs de `Foulee/Health/` qui ne dépendent pas de HealthKit (résumés et détail de sortie, regroupement, déduplication, métriques, surcouche Garmin), avec `GarminDailySnapshot` qu'utilise la surcouche, et `Int.formattedFR`, qui part de `TodayHeroCard` vers `NumberFormatting`. Les clients HealthKit et les extensions qui lisent un `HKWorkout` restent dans l'app.
   - **Recap** : le Bilan (`Recap`, `RecapPeriod`, `RecapWater`, `OutingDay`), avec `Weekday` (Preferences) et `HydrationMath` (Hydration) qu'il utilise. Restent dans l'app le store et la carte de partage, qui dessine en SwiftUI.
   - **Streak** : le calcul de la série (`StreakCalculator`) et son année (`StreakSummary`, `WeekdayStat`), qu'affiche le Bilan (ADR 0004, D12).
   - **Preferences** : `TimeOfDay`, l'heure et les plages horaires des réglages. `UserPreferences` reste dans l'app : c'est un store `@Observable` adossé à `UserDefaults`. `ThemeMode` aussi, qui importe SwiftUI.
   - **Session** : `SessionRecord`, la séance en cours et son estimation d'énergie. Restent dans l'app `ActiveSessionStore`, leurs dépendances swift-dependencies ; les clients CoreMotion `PedometerClient`, `AltitudeClient` et `MotionActivityClient`, communs à l'iPhone et à la montre, vivent dans FouleeHealth (#726) et `WalkActivityAttributes` (ActivityKit).

Les fichiers qui restaient listés dans `Project.swift`, parce qu'ils dépendaient d'un framework absent de macOS ou de l'état de l'app, ont trouvé leur module (ADR 0019, D7) :

| Fichier | Module |
| --- | --- |
| `LogWaterIntent` | FouleeIntents |
| `WalkActivityAttributes`, `SessionActivityAttributes` | FouleeLiveActivityModel |
| `SessionActivity+HealthKit`, `RouteRecorder` | FouleeHealth |
| `ActivityPalette`, `SessionActivity+Tint`, `MetricPalette` | FouleeDesignSystem |
| `ScreenshotSeedCore` | FouleeDomain (Debug seulement) |

Seul `StartOutingIntent` reste compilé par deux cibles : Siri doit trouver son `AppEnum` dans chaque processus.

## Règle pour le code à venir

- **Un modèle, un calcul ou un format qui ne dépend que de Foundation** : dans `FouleeDomain/Sources/`, avec ses tests dans `FouleeDomainTests/`.
- **Un client système partagé (HealthKit, CoreMotion, CoreLocation)** : dans FouleeHealth.
- **Une couleur, une police ou une vue partagée** : dans FouleeDesignSystem.
- **Un store ou un écran propre à un appareil** : dans l'app ou la montre.
- **Avant d'ajouter un fichier à une liste de `Project.swift`**, trouver le module qui l'accueille.
- **En déplaçant un fichier vers le kit** :
  - retirer son `import FouleeDomain`, sinon il s'importe lui-même ;
  - ne rendre `public` que ce que l'app utilise, sinon Periphery le signale ;
  - une valeur par défaut d'une fonction publique ne peut nommer qu'un membre `public` ou `@usableFromInline`, jamais un membre `private`.

## Conséquences

- **Les tests de logique pure ne paient plus le lancement du simulateur.** Le gain sur la durée de la CI grandit à chaque dossier déplacé.
- **Un ajout à l'API partagée demande un `public`.** Le compilateur signale l'oubli dès la première cible qui l'utilise.
- **Periphery indexe aussi le kit et ses tests** (schéma `FouleeDomain`). Le job « Dead code » compile ces tests pour macOS, uniquement pour alimenter l'index (#433).
