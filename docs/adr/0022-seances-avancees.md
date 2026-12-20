# ADR 0022 — Séances avancées : un triathlon est une seule séance, la glisse compte ses descentes, les défis passent par WorkoutKit

- **Statut** : acceptée (2026-12). Le défi se programme depuis Réglages › Ta montre, plus depuis le Bilan : voir [ADR 0035](0035-audit-ux-iphone.md) D10.
- **Issues** : épic [#801](https://github.com/getfoulee/foulee/issues/801) — [#754](https://github.com/getfoulee/foulee/issues/754), [#755](https://github.com/getfoulee/foulee/issues/755), [#756](https://github.com/getfoulee/foulee/issues/756)
- **Complète** : ADR 0018 (un sport est une configuration), ADR 0019 (socle multi-sport), ADR 0021 (vélo et natation)

## Contexte

Les derniers sports s'appuient sur le vélo et la natation : le triathlon les enchaîne, la glisse vit du baromètre, et les défis veulent planifier des séances. Trois questions se posaient : comment Santé reçoit un triathlon, ce qu'une journée de ski mesure, et s'il fallait écrire un moteur d'entraînement.

## Décisions

### D1 — Un triathlon est une seule séance `swimBikeRun`

- Une marche qui devient course enregistre deux séances (ADR 0002, D7). Un triathlon, non : la montre ouvre **une** session `swimBikeRun` et y fait commencer, au fil de la course, une activité par étape (`beginNewActivity`, `endCurrentActivity`). Santé garde un seul triathlon, ses disciplines à l'intérieur (#754).
- L'ordre est fixe : natation en **eau libre**, « Transition 1 », « Vélo », « Transition 2 », « Course » (choix du propriétaire). Les transitions sont chronométrées et enregistrées comme telles, comme dans l'app Exercice.
- On passe à l'étape suivante par « Suivant » (page « Contrôles ») ou, pendant une transition, par le bouton de la discipline suivante. Une course en pause reprend d'abord.
- L'écran nomme et mesure la discipline en cours : rythme au 100 m, km/h, allure ; verrouillage de l'eau pour la natation ; pause automatique pour le vélo seul (ADR 0021, D2). La distance est celle de la course entière, les trois types de distance additionnés.
- Un triathlon repris après une relance retrouve son étape d'après le nombre d'activités déjà commencées, sans en recommencer une.
- La montre seule : l'iPhone lit un triathlon dans le résumé, d'où qu'il vienne, mais n'en démarre pas.

### D2 — La glisse compte ses descentes, sur la montre

- « Ski alpin », « Ski de fond » et « Snowboard » sont des sports de la **montre seule** (choix du propriétaire), enregistrés sous les types Santé `downhillSkiing`, `crossCountrySkiing` et `snowboarding`, avec la vitesse en km/h, le tracé et le dénivelé (#755).
- Une journée de ski alpin ou de snowboard compte ses **descentes** : `SkiRunCounter`, pur dans FouleeDomain, lit la montée et la descente cumulées du baromètre. Une descente fait au moins 30 m vers le bas, une remontée au moins 30 m vers le haut ; les bosses d'une descente ne la coupent jamais en deux. Le ski de fond n'en compte pas (capacité `runs` du descripteur).
- Chaque sport de glisse additionne sa distance sous son type Santé (`distanceDownhillSnowSports`, `distanceCrossCountrySkiing`), que la montre collecte et que l'iPhone lit.

### D3 — Les défis passent par WorkoutKit, sans moteur d'entraînement

- Le Bilan propose « Planifier un défi » sous la série (choix du propriétaire) : un sport (favoris d'abord), de 10 à 60 min, un jour et une heure (#756).
- Foulée ne chronomètre rien elle-même : WorkoutKit place un `CustomWorkout` d'une étape chronométrée, nommé « Vélo · 20 min », dans l'**app Exercice** de la montre à l'heure choisie. La séance faite compte pour la série comme toute séance de Santé.
- La permission de planifier n'est demandée qu'au premier « Planifier ». Ni la natation (WorkoutKit ne demande pas le bassin) ni le triathlon (un plan à part) ne sont proposés.
- La règle (`StreakChallenge`) est dans FouleeDomain ; WorkoutKit est derrière un client de dépendance, testé sans montre.

## Conséquences

- **Ce qui ne se vérifie que sur appareil** : les activités d'un triathlon telles que Santé les liste et le GPS en eau libre ; les seuils de descente et la descente cumulée sur une vraie journée ; un défi qui apparaît dans l'app Exercice.
- **Permissions** : deux types de distance de glisse s'ajoutent aux demandes Santé de la montre et de l'iPhone ; la planification WorkoutKit est une nouvelle permission, demandée à l'usage.
