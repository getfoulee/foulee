# ADR 0044 : Faire une pause : les jours d'affilée se gèlent, sans joker ni quota

- **Statut** : acceptée (2026-12)
- **Issue** : [#753](https://github.com/getfoulee/foulee/issues/753)

## Contexte

Une grippe ou un voyage cassait les jours d'affilée. L'issue proposait un joker mensuel. Le propriétaire l'a refusé le 28/12/2026 : un stock se compte, s'économise et finit par manquer au mauvais moment.

## Décisions

### D1 : Une pause est déclarée, sans motif et sans quota

Dans le Bilan, sous les jours d'affilée, « Faire une pause » propose « Aujourd'hui », « 3 jours », « Une semaine » ou « Jusqu'à ce que je revienne ». Aucune raison n'est demandée ni stockée. Une pause dure au plus 30 jours. Si l'objectif du jour est déjà atteint, elle commence demain.

### D2 : Un jour en pause se lit comme un jour de repos

Un jour en pause sans objectif atteint ne compte pas et ne casse rien : ni les jours d'affilée, ni le record, ni les taux du Bilan, ni « 4/7 jours tenus ». La règle est pure, dans `StreakCalculator` (paramètre `paused`), `Recap` et `WeekStrip`.

### D3 : Le premier objectif atteint met fin à la pause

`[StreakPause].settled` coupe la pause la veille du premier jour où l'objectif est atteint. L'accueil enregistre la pause ainsi close : baisser son objectif plus tard ne la raccourcit pas après coup. Un réveil en arrière-plan fait le même calcul sans rien écrire dans les réglages.

### D4 : Le rattrapage est proposé une fois

Quand hier ou avant-hier vient de casser au moins deux jours d'affilée, l'accueil demande « Tu étais en pause ? ». « Oui » enregistre une pause close sur les jours manqués ; « Non » retient le jour et la question ne revient pas pour lui. Elle passe après l'erreur de lecture de Santé et le rappel Garmin, car un jour pas encore synchronisé peut sembler manqué.

### D5 : Les rappels de sortie se taisent

iOS n'a pas de répétition hebdomadaire qui commence plus tard. Un jour de semaine couvert par la pause reçoit donc des rappels datés après elle, une à quatre semaines selon la place : douze demandes au plus, l'eau pouvant en prendre 48 sur les 64 d'iOS. La synchronisation suivante remet les répétitions. Les rappels d'hydratation ne changent pas.

### D6 : Des jours de calendrier, pas des instants

Une pause est un texte, « 2026-12-28/2027-01-03 », suivi de « /over » une fois close. Elle couvre les mêmes jours dans un autre fuseau. Elle suit les autres iPhone par iCloud comme les réglages, et part vers les widgets et l'Apple Watch, qui affichent « En pause ».

## Conséquences

- Rien n'empêche d'enchaîner les pauses. C'est voulu : les jours d'affilée ne servent qu'à la personne qui les tient.
- Une montre Garmin affiche les jours d'affilée gelés, sans la mention « En pause ».
- Après une pause, sans rouvrir l'app, les rappels datés s'arrêtent au bout d'une à quatre semaines.
