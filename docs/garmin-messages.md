# Messages entre l'app Garmin et l'iPhone

L'app Connect IQ (`FouleeConnectIQ/`) et l'iPhone échangent des dictionnaires Connect IQ, pas du JSON : des clés courtes, des nombres, des chaînes, des booléens et des tableaux de nombres. Le lien BLE tourne autour de 1 ko/s.

Chaque message porte deux clés communes (ADR 0009, D6) :

- `t` : son type. Un type inconnu est ignoré.
- `v` : la version de son schéma. Une version inconnue est rejetée en entier, jamais lue à moitié.

Dans un message accepté, un champ manquant ou mal typé vaut zéro (ou `false`, ou la marche pour le sport). Un message n'est jamais refusé pour un chiffre. Seuls les champs qui datent le message le font rejeter.

Tout ce qui est échangé est métrique, quelles que soient les unités réglées sur la montre ou sur l'iPhone : centimètres, mètres, millilitres. Les clés gardent leur nom (`distanceCm`, `distanceM`, `ascentM`, `descentM`, `ml`, `waterGoalML`, `glassML`). Chaque côté convertit à l'affichage seulement : la montre suit ses propres réglages d'unités (`DisplayUnits.mc`, #1674).

Les tests figent ces clés des deux côtés : `FouleeDomainTests/Garmin*Tests.swift` et `FouleeConnectIQ/source/*Test.mc`.

## Montre → iPhone

### `snapshot` — les chiffres du jour (v2)

Envoyé par le service d'arrière-plan quand les métriques bougent. Lu par `GarminDailySnapshot`, écrit par `DailySnapshot.mc`.

| Clé | Valeur |
|---|---|
| `steps` | pas du jour |
| `distanceCm` | distance du jour, en centimètres |
| `activeMinutes`, `activeMinutesVigorous` | minutes d'intensité Garmin du jour |
| `calories` | kilocalories du jour |
| `ts` | instant de lecture, en secondes epoch |
| `day` | début de la journée locale de la montre, en secondes epoch (#473) |
| `gen` | génération, qui n'avance que si les chiffres ont bougé |

L'iPhone accepte aussi la v1, sans `t` ni `day`. Détails : `FouleeConnectIQ/README.md`, « Instantané transmis ».

### `session` — la séance en cours (v2)

Toutes les 10 s, et à chaque pause, reprise et fin (ADR 0009, D7). Lu par `GarminSessionState`, écrit par `SessionMessage.mc`.

| Clé | Valeur |
|---|---|
| `sport`, `subSport` | le sport (voir plus bas) |
| `sent` | instant de l'état, en secondes epoch |
| `elapsed` | temps enregistré, pauses exclues, en secondes |
| `distanceM` | mètres |
| `steps` | pas depuis le départ |
| `hr` | fréquence cardiaque, 0 sans mesure |
| `paused`, `ended` | 0 ou 1 |

### `summary` — une séance enregistrée (v2)

À la fin, par la file d'envoi, jusqu'à ce que l'iPhone l'ait reçu (ADR 0009, D2). L'iPhone en fait une sortie en attente, jusqu'à ce que Garmin Connect écrive la séance dans Santé. Lu par `GarminSessionSummary`, écrit par `SessionMessage.mc`.

| Clé | Valeur |
|---|---|
| `sport`, `subSport` | le sport (voir plus bas) |
| `start`, `end` | début et fin, en secondes epoch ; le début identifie la séance |
| `duration` | temps enregistré, pauses exclues, en secondes |
| `distanceM`, `ascentM`, `descentM` | distance, montée et descente, en mètres |
| `steps` | pas |
| `route` | tracé, `[lat, lon, lat, lon, …]` en degrés × 100 000, 64 points au plus ; au-delà de 128 points, l'iPhone écarte le tracé entier et garde la sortie (#1454) |

### `water` — un verre bu (v1)

« J'ai bu » sur la montre, par la file d'envoi (ADR 0009, D8). Lu par `GarminWaterGlass`, écrit par `WaterMessage.mc`.

| Clé | Valeur |
|---|---|
| `id` | identifiant unique du verre ; l'iPhone n'écrit jamais deux fois le même |
| `at` | instant, en secondes epoch |
| `ml` | volume, en millilitres |

## iPhone → montre

### `sync` — l'état calculé par l'iPhone (v1)

À chaque changement. Écrit par `GarminPhoneSync`, lu par `PhoneSync.mc`.

| Clé | Valeur |
|---|---|
| `streak` | jours de série |
| `minutesGoal`, `stepsGoal` | objectifs du jour |
| `mode` | `walking`, `running` ou `both` : lu seulement par les versions de l'app Garmin antérieures à #748 |
| `water` | hydratation activée |
| `waterGoalML`, `glassML` | objectif d'eau et volume d'un verre, en millilitres |

### `command` — une demande à la séance en cours (v1)

« Arrêter » sur l'écran miroir de l'iPhone (ADR 0009, D7). Écrit par `GarminSessionCommand`, lu par `SessionCommand.mc`.

| Clé | Valeur |
|---|---|
| `action` | `stop` |

## Le sport d'une séance

Depuis la version 2 de `session` et `summary` (#748), `sport` et `subSport` sont les nombres de Connect IQ (`Activity.Sport`, `Activity.SubSport`), ceux avec lesquels la montre enregistre la séance. Une seule table les relie aux sports de Foulée : `SportDescriptor.garmin` dans FouleeDomain, et `SportCatalog.mc` sur la montre.

| Sport de Foulée | `sport` | `subSport` |
|---|---|---|
| Marche | 11 (walking) | 0 |
| Course | 1 (running) | 0 |
| Randonnée | 17 (hiking) | 0 |
| Trail | 1 (running) | 3 (trail) |
| Renfo | 10 (training) | 20 (strength training) |
| HIIT | 62 (HIIT) | 0 |
| Yoga | 10 (training) | 43 (yoga) |
| Rameur | 15 (rowing) | 14 (indoor rowing) |
| Elliptique | 4 (fitness equipment) | 15 (elliptical) |
| Tapis | 1 (running) | 1 (treadmill) |
| Piscine | 5 (swimming) | 17 (lap swimming) |

Un sous-sport absent de la table compte pour le sport seul (une course sur piste reste une course). Un sport absent compte pour une marche.

La version 1, celle des montres pas encore mises à jour, envoyait `sport` en toutes lettres (`walking` ou `running`) et pas de `subSport`. L'iPhone lit les deux versions. Une version plus ancienne de l'iPhone rejette la version 2 : la séance arrive quand même dans Santé par Garmin Connect, sans passer par la sortie en attente.

La montre écrit aussi le sport de Foulée dans le fichier FIT de la séance, dans le champ développeur `foulee_sport` (sa valeur brute de `SportID`, par exemple `trailRunning`).
