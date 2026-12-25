# ADR 0025 — La plage horaire devient facultative

- **Statut** : acceptée (2026-12). La page Réglages › Planning a disparu : le créneau et l'heure du rappel du soir sont dans Notifications, sous « Rappel de séance » : voir [ADR 0035](0035-audit-ux-iphone.md) D9.
- **Issues** : épic [#928](https://github.com/getfoulee/foulee/issues/928) — [#929](https://github.com/getfoulee/foulee/issues/929) à [#933](https://github.com/getfoulee/foulee/issues/933)
- **Rejoint** : [#757](https://github.com/getfoulee/foulee/issues/757) (notifications au bon moment), [#924](https://github.com/getfoulee/foulee/issues/924) (onboarding)

## Contexte

Foulée demandait une plage horaire (« Fenêtre », 12:00–13:30 par défaut), héritée de la marche du midi. Elle réglait le rappel (10 min avant son début), l'accueil (« Départ dans 25 min », « C'est l'heure de bouger », « Fenêtre à 12:00 ») et l'heure de la météo affichée.

Beaucoup de personnes bougent quand elles veulent, et la série compte toutes les séances, à toute heure. La plage reste utile à celles qui aiment un rendez-vous fixe.

## Décisions

### D1 — Une préférence de plus, aucune clé changée

- `preferences.timeSlotEnabled` dit s'il y a une plage. `preferences.walkWindowStart` et `preferences.walkWindowEnd` gardent leur nom et leurs heures quand la plage est coupée : la rallumer retrouve les heures d'avant.
- Les écrans et les rappels lisent une seule valeur dérivée, `UserPreferences.timeSlot` (`ClosedRange<TimeOfDay>?`), jamais la clé.
- La clé suit les réglages dans iCloud et revient à sa valeur de nouvelle installation avec « Réinitialiser ».

### D2 — Sans plage pour une nouvelle installation, rien ne change pour les autres

- Nouvelle installation (onboarding pas terminé, clé absente) : pas de plage. La clé est écrite à `false` à la fin de l'onboarding, comme l'hydratation (#329), pour que cette fin ne la fasse pas passer pour une installation existante. Depuis #1584, rien n'est écrit à la lecture des réglages.
- Installation existante (onboarding terminé, clé absente) : la plage est active. La clé est écrite à `true` à la première synchronisation des réglages (#1584), jamais à la lecture.

### D3 — Sans plage, chaque écran parle d'autre chose

- Réglages › Planning : un interrupteur « Plage horaire » ; les heures n'apparaissent que s'il est actif. Le résumé dit « En semaine · quand tu veux » ou « En semaine · 12:00–13:30 ».
- L'accueil parle de l'objectif du jour (« Objectif du jour », « Encore 20 min d'activité »), sans compte à rebours ni « Fenêtre à ».
- La météo est celle de maintenant (« Météo actuelle », « Prévision actuelle à ton emplacement »).

### D4 — Un rappel du soir, seulement si l'objectif n'est pas atteint

Décision du propriétaire (#932, option c) :

- Sans plage, un seul rappel, le soir (18:00 par défaut, réglable dans Réglages › Planning), un jour actif, seulement si l'objectif du jour n'est pas atteint.
- Une notification locale ne peut pas vérifier l'objectif au moment où elle part. Le rappel reste donc une répétition hebdomadaire par jour actif, et celui du jour passe à la même heure la semaine suivante dès que l'objectif est vu atteint : par l'accueil, par la synchro au premier plan (instantané partagé avec les widgets) ou par le réveil Santé en arrière-plan, une fois par jour au plus. La synchro suivante le remet en répétition.
- Les rappels restent des notifications locales, calculées sur l'iPhone : `docs/privacy.md` ne change pas.
- Avec plage, les rappels sont exactement les mêmes qu'avant.

## Conséquences

- Les rappels d'hydratation gardent leur propre plage ; la cadence des widgets (journée 6 h – 22 h) ne dépend pas de la plage.
- Si l'app n'est jamais ouverte et qu'aucun réveil Santé n'arrive, un rappel du soir peut partir alors que l'objectif est atteint : c'est la limite des notifications locales.
- L'onboarding (#924) propose « sans plage » par défaut.
