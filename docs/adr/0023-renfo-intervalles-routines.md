# ADR 0023 — Renfo en salle, intervalles et routines : Foulée porte son propre moteur de séance

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#874](https://github.com/getfoulee/foulee/issues/874) — [#875](https://github.com/getfoulee/foulee/issues/875) à [#886](https://github.com/getfoulee/foulee/issues/886) ; départ du renfo libre : [#949](https://github.com/getfoulee/foulee/issues/949) (épic [#908](https://github.com/getfoulee/foulee/issues/908))
- **Revient sur** : ADR 0022, D3 (« sans moteur d'entraînement »)
- **Complète** : ADR 0008 (interface montre), ADR 0018 (un sport est une configuration)
- **Remplacée en partie par** : ADR 0028, D6, pour le départ d'un renfo libre (D3)

## Contexte

Le renfo n'était qu'un chrono : ni séries, ni répétitions, ni charge, ni repos. Les montres Garmin proposent la musculation détaillée, un entraînement guidé et des intervalles personnalisés (bouton « Intervalles »). Sans eux, Foulée ne sert pas en salle.

Deux limites des API d'Apple décident de la forme :

- **Santé ne connaît pas les séries.** Un `HKWorkout` n'a ni exercice, ni répétitions, ni charge ; il accepte seulement des événements datés (`HKWorkoutEvent`).
- **WorkoutKit ne connaît pas les répétitions.** Un `CustomWorkout` s'arrête à une durée, une distance ou une énergie, et tourne dans l'app Exercice, pas dans Foulée.

## Décisions

### D1 — Un moteur de séance pur, dans FouleeDomain

- `StrengthSetTracker` rythme le renfo : une série, « Série terminée », un repos décompté, la série suivante. `IntervalProgress` déroule un `IntervalPlan`. `RoutinePlan` guide une routine série par série.
- Tous trois sont purs, sans horloge (chaque appel reçoit sa date ou les totaux de la séance), `Codable` et testés sur macOS (ADR 0007). La montre ne fait que les appeler et les afficher.
- C'est la fin de « sans moteur d'entraînement » (ADR 0022, D3) pour ce qui ne passe pas par WorkoutKit. Les défis planifiés, eux, restent dans l'app Exercice.

### D2 — Santé reçoit des segments, Foulée garde le détail

- Chaque série et chaque étape d'intervalles est écrite dans la séance comme un `HKWorkoutEvent` de type `.segment`. Santé garde le découpage, et une séance relancée après un plantage retrouve ses séries à partir de ces segments.
- Le détail (exercice, répétitions, charge, étapes avec leur distance) part de la montre vers l'iPhone à la fin de la séance par `transferUserInfo`, qui arrive même si l'iPhone est hors de portée. Il est rattaché à la séance par sa jambe de sortie (`OutingLeg`, #316), et non par l'UUID du `HKWorkout`, que la montre ne connaît pas.
- L'iPhone le garde dans ses `UserDefaults` à lui, pas dans l'App Group (qui ne contient que ce que lisent les widgets, #871), ni dans iCloud. Au plus 1 000 séances.
- Aucune clé `HKMetadata` existante n'a changé.

### D3 — La montre d'abord, l'iPhone ensuite

- Sur la montre : « Série terminée », le repos (1 à 3 min, mémorisé), les répétitions et la charge à la couronne pendant le repos (pas de 2,5 kg pour la barre, 0,5 kg pour les haltères), le catalogue d'exercices, les intervalles, la routine guidée.
- *Remplacé par ADR 0028, D6 (« Premier exercice », puis « Objectif ») ; gardé pour l'historique.* Le départ d'un renfo libre (sans routine) n'est plus toujours immédiat (#949) : la montre propose « Planifier » (l'exercice par muscle, puis les répétitions et la charge, préremplies avec la dernière série de cet exercice ; la séance démarre sur cette série) ou « Exercice libre » (un nom dicté facultatif, puis le départ aussitôt). Pendant la séance, rien ne change : le repos permet toujours de changer d'exercice, de répétitions et de charge. Une routine garde son départ guidé, et un départ demandé par l'iPhone ou par Siri (`StartOutingIntent`) démarre en exercice libre, sans attendre devant cet écran.
- Sur l'iPhone : le détail des séries et des étapes, leur correction après coup, les routines (Réglages › Routines) et la progression. Une routine part vers la montre dans le contexte d'application, datée : la plus récente gagne.

### D4 — Un catalogue à identifiants stables

- 60 exercices courants, nommés en français et en anglais, rangés par groupe musculaire et par matériel, ce qui fixe le pas de charge.
- **Les identifiants (`bench-press`, `squat`…) ne changent jamais** : ils sont stockés sur la montre et sur l'iPhone. Un nom peut changer ; un exercice retiré garde son identifiant hors d'usage.
- Les exercices créés sur la montre ont un identifiant `custom-<UUID>`. Leur nom voyage avec le détail de la séance, que l'iPhone ne saurait pas nommer autrement.

### D5 — Les intervalles, comme le bouton « Intervalles » de Garmin

- Un échauffement facultatif, un effort et une récupération répétés de 1 à 99 fois, un retour au calme facultatif. Chaque étape s'arrête au bout d'une durée, d'une distance (seulement pour les sports qui en mesurent une), ou sur « Suivant » (étape ouverte).
- Le moteur suit le temps actif de la séance, si bien qu'une pause met aussi l'étape en pause. Une étape atteinte en retard passe la main là où son objectif a été atteint.
- Proposés aux sports qui avancent à la force du corps : à pied, en salle, à vélo. La natation en bassin, le triathlon et la glisse en sont exclus.

### D6 — La progression se lit dans le détail gardé sur l'iPhone

- Charge maximale, volume (kg × répétitions) et 1RM estimé (formule d'Epley, jusqu'à 12 répétitions) par exercice ; un record quand une séance dépasse la charge la plus lourde des précédentes ; les séries par groupe musculaire dans le Bilan.

## Conséquences

- **Ce qui ne se vérifie que sur appareil** : les vibrations du repos et des intervalles, le décompte poignet baissé, les segments tels que Santé les liste, la livraison du détail et des routines par WatchConnectivity.
- **Hors périmètre** : le comptage automatique des répétitions (l'accéléromètre, sans API publique), et Garmin, dont les montres ont déjà leur app Musculation.
- **Une séance supprimée de Santé perd son détail** (#890). À chaque retour au premier plan, l'iPhone lit les séances ajoutées et supprimées depuis la dernière lecture (`HKAnchoredObjectQuery`, ancre gardée sur l'iPhone). Santé ne nomme une séance supprimée que par son UUID : l'iPhone garde donc le lien entre l'UUID de chaque séance et sa jambe (`WorkoutLegLedger`, au plus 2 000 séances). Une séance qu'il n'a jamais vue, ou dont la jambe est encore portée par une autre séance, ne fait rien oublier.
