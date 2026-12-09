# ADR 0027 — Les chiffres d'une séance, choisis par son sport

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#901](https://github.com/getfoulee/foulee/issues/901) — [#902](https://github.com/getfoulee/foulee/issues/902) à [#907](https://github.com/getfoulee/foulee/issues/907)
- **Complète** : ADR 0018 (un sport est une configuration), ADR 0023 (renfo, intervalles, routines)

## Contexte

Le détail d'une séance montrait toujours la distance, les pas, les calories et une allure au kilomètre. Une séance de renfo affichait « 0,0 km », « 0 pas » et « — » au-dessus de ses séries, une sortie à vélo une allure en min/km. La ligne de la séance dans le Bilan, la répartition par sport, la carte de partage et la notification de fin de séance supposaient elles aussi une distance. Chaque écran choisissait ses chiffres à la main.

## Décisions

### D1 — Une seule règle, pure, dans FouleeDomain

- `SessionFigures.figures(of:details:steps:maxSpeedKmh:)` rend la liste ordonnée des chiffres d'une séance, à partir du `SportDescriptor` de son sport (`capabilities`, `speedDisplay`) et du détail envoyé par la montre (`SessionDetail`). Chaque chiffre s'écrit de trois façons : une carte (titre et valeur), une ligne de texte, VoiceOver.
- **Un chiffre que le sport ne mesure pas, ou nul, n'est pas proposé** : pas de « 0,0 km » en renfo, pas de « — » pour une allure impossible. La durée n'en fait pas partie : chaque écran la montre à part.
- Un sport ajouté plus tard n'a besoin que de son descripteur. Un sport que Foulée ne sait pas nommer est traité comme une marche.
- `SessionFigures.headline` en garde deux ou trois pour une ligne : la ligne du Bilan et la notification la lisent.

### D2 — Le renfo et les intervalles d'abord par leur contenu

- Renfo : séries, exercices et volume (répétitions × charge, en kg) en tête du détail, au-dessus des exercices. Intervalles : « 10 × 400 m » ou « 8 × 30 s », le temps d'effort et la meilleure répétition, au-dessus des étapes.
- Le format des répétitions se relit dans ce qui a été fait : même durée à la seconde près sur un multiple de 15 s, ou même distance à 3 % près sur un multiple de 50 m (les pas de la montre). Sinon, « 10 répétitions ».
- Une séance de renfo sans séries reçues de la montre le dit en une ligne.

### D3 — Chaque sport avec son unité

- Vitesse moyenne en km/h à vélo et en glisse, et la vitesse maximale lue sur le parcours : la plus haute médiane de trois points GPS consécutifs, pour qu'un saut du GPS ne devienne jamais la vitesse max.
- Natation : la distance en mètres et l'allure aux 100 m, en bassin aussi (`summarySpeedDisplay`). Le résumé de la montre écrit désormais la même unité.
- Ski et snowboard : le nombre de descentes. Santé n'a pas de chiffre pour elles : la montre les inscrit sous une **nouvelle** clé `com.eno33.foulee.workout.runs`. Aucune clé existante n'a changé.
- La carte du parcours n'apparaît que pour un sport qui en a un (`tracksRoute`).

### D4 — Le Bilan, le partage et la notification suivent la même règle

- La ligne d'une séance dans le Bilan montre les chiffres de `headline` (« 18 séries · 4 200 kg · 210 kcal »). La répartition par sport n'affiche une distance que pour un sport qui en mesure une. La comparaison de période compte des « Séances ».
- La carte de partage n'affiche la distance et le dénivelé que si la période en a, et le nombre de séries quand la montre en a compté.
- La notification d'une séance de renfo dit ses séries et son volume, et un record de charge quand il tombe ; celle d'une séance d'intervalles, ses répétitions.

## Conséquences

- **Ce qui ne se vérifie que sur appareil** : la vitesse max sur un vrai parcours à vélo ou à ski, les descentes inscrites par la montre puis relues par l'iPhone, la notification d'une séance de renfo (le détail de la montre peut arriver après la séance : la notification retombe alors sur le texte habituel).
- **Hors périmètre** : zones cardiaques, charge d'entraînement, et l'écran de fin de séance de la montre, déjà adapté par #874.
