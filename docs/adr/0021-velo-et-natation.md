# ADR 0021 — Vélo et natation : la montre mesure, l'iPhone se contente du GPS

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#800](https://github.com/getfoulee/foulee/issues/800) — [#749](https://github.com/getfoulee/foulee/issues/749), [#750](https://github.com/getfoulee/foulee/issues/750), [#751](https://github.com/getfoulee/foulee/issues/751), [#752](https://github.com/getfoulee/foulee/issues/752), [#843](https://github.com/getfoulee/foulee/issues/843), [#846](https://github.com/getfoulee/foulee/issues/846)
- **Complète** : ADR 0017 (API Santé de la WWDC 26, D3 et D4), ADR 0018 (un sport est une configuration), ADR 0019 (socle multi-sport)

## Contexte

Le vélo et la natation ne se mesurent pas comme la marche : pas de pas, une vitesse au lieu d'une allure, des capteurs Bluetooth à vélo, des longueurs et des mouvements de bras dans l'eau. watchOS sait déjà tout cela ; iOS ne connecte à HealthKit que les ceintures cardio (ADR 0017, D4). Il fallait décider ce que chaque appareil promet, et ce qui arrive aux arrêts d'une sortie à vélo.

## Décisions

### D1 — Le vélo sur la montre lit les capteurs ; sur l'iPhone, le GPS seul

- La montre enregistre « Vélo » (dehors, avec tracé et dénivelé) et « Vélo d'intérieur » (sans tracé, marqué par l'étiquette de Foulée). Elle demande les quatre types Santé du vélo (distance, vitesse, cadence, puissance, choix du propriétaire) et affiche puissance et cadence dès qu'un capteur les envoie (#749).
- L'iPhone enregistre « Vélo » avec le GPS seul : la distance est la somme du tracé, un point à plus de 200 m du précédent est écarté comme un saut, et une pause ne compte jamais. Le podomètre n'est pas ouvert (#750).
- **L'iPhone ne promet aucun capteur qu'il ne sait pas lire** : la ligne du cardio dit que la montre apporte le cardio, la puissance et la cadence. « Vélo d'intérieur » reste sur la montre : l'iPhone ne mesure rien en salle.
- Une sortie à vélo se lit en **km/h entiers**, pas en allure : sur l'écran en direct, dans les portions, dans la Live Activity (« KM/H MOY. » sur l'iPhone).

### D2 — Une sortie à vélo se met en pause aux arrêts, sur la montre

- La montre met la sortie en pause après **15 s sans point GPS à 3,6 km/h ou plus**, et la reprend après **deux points de suite à 3,6 km/h ou plus en moins de 15 s**. Le tracé garde un point tous les 8 m : à 4 km/h ils arrivent toutes les 7,2 s, et 15 s laissent une montée raide perdre un point sans se mettre en pause ; un seuil de reprise plus haut que le seuil d'arrêt empêchait une montée de reprendre (#1563). Un tunnel de plus de 15 s met encore la sortie en pause, et elle reprend au deuxième point à la sortie. La pause passe par le même chemin que le bouton : HealthKit, le chronomètre et la détection s'arrêtent ensemble (#843).
- La vitesse vient des points GPS du tracé, pas de la classification `cycling` de CoreMotion, qui met une trentaine de secondes à changer d'avis : la durée d'un feu rouge. Le tracé ne garde un point que tous les 8 m, donc un cycliste arrêté n'en reçoit plus : la règle décide sur l'**absence** de mouvement, à chaque relevé de HealthKit.
- **Une pause faite à la main l'emporte** : repartir ne la lève pas, et une reprise à la main relance l'attente.
- La règle, `AutoPauseRule`, est pure dans FouleeDomain et testée sur macOS. Un sport l'active par la capacité `autoPause` de son descripteur (ADR 0018) : seul le vélo dehors l'a.
- Réglages › Objectifs › « Vélo » › « Pause automatique » la désactive. Activée par défaut (choix du propriétaire), synchronisée par iCloud, envoyée à la montre dans le payload de synchronisation ; une montre qui reçoit le payload d'un iPhone plus ancien la garde activée.
- Pas sur l'iPhone : il n'a pas de pause automatique, pour aucun sport.

### D3 — La natation reste sur la montre

- « Piscine » et « Eau libre » sont des sports de la montre seule (ADR 0017, D3). L'iPhone ne les liste pas et ne les démarre pas.
- **Avant une séance en piscine, la montre demande la longueur du bassin** : 25 m, 50 m, 33 m ou 25 yd, ou toute longueur de 10 à 100 m à la Digital Crown (choix du propriétaire). La dernière choisie est proposée en premier la fois suivante (`PoolLengthPreference`). Le verrouillage de l'eau s'active au départ (#751).
- La piscine compte les longueurs, les mètres, les mouvements de bras et le SWOLF (secondes plus mouvements par longueur, calculé dans FouleeDomain). L'eau libre trace la nage au GPS et donne un rythme au 100 m (#752).

### D4 — Garmin n'enregistre ni vélo ni natation pour l'instant

- Les sports de Connect IQ restent ceux de l'ADR 0020 (D6). La longueur de bassin côté Garmin (#846) attend une vraie montre Garmin pour être testée.

## Conséquences

- **Ajouter un sport qui roule ou qui nage** reprend ces règles par son descripteur : `speedDisplay` pour les km/h ou le rythme au 100 m, `autoPause` pour les arrêts, `countsPoolLengths` pour le bassin.
- **Ce qui ne se vérifie que dehors ou dans l'eau** : les seuils de la pause automatique sur route (`stopDelay`, `stoppedSpeed`, `resumeWindow`, premiers réglages à revoir), une sortie avec capteur de cadence, les longueurs comptées à ±1 sur 20 en piscine réelle.
- **Reste ouvert** : la longueur de bassin sur Garmin (#846).
