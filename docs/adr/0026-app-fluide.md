# ADR 0026 — Une app fluide : dernier état connu, emplacements réservés, un seul vocabulaire haptique

- **Statut** : acceptée (2026-12). Les retours de la montre (démarrage, enregistrement en fond, eau) : voir [ADR 0034](0034-audit-ux-montre.md).
- **Issues** : épic [#908](https://github.com/getfoulee/foulee/issues/908) — [#909](https://github.com/getfoulee/foulee/issues/909) à [#921](https://github.com/getfoulee/foulee/issues/921)
- **Complète** : ADR 0008 (interface montre), ADR 0014 (fiabilité et diagnostics)

## Contexte

Un audit du code (décembre 2026) montrait où l'app faisait attendre ou sauter l'écran : « Connexion à Santé… » plein écran à chaque lancement à froid, « Démarrer sur ma Watch » sans réponse, la dernière séance à quatre tapes puis derrière un indicateur, le Bilan rechargé à chaque ouverture, des chiffres qui changent sans transition, des retours haptiques inégaux. La mesure de lancement, en mode capture, ne voyait rien de tout ça.

## Décisions

### D1 — Mesurer avant et après

- `FluidityInterval` (FouleeDomain) ouvre un intervalle dans les Points of Interest d'Instruments et écrit sa durée dans le journal `performance` : « Today real data » (première image de l'accueil → premier Aujourd'hui tiré de Santé), « Recap data », « Session detail ».
- Les relevés se font sur un vrai iPhone en Release (#937) : ni la CI ni un simulateur ne voient Santé, le GPS et WeatherKit.

### D2 — Afficher tout de suite ce qu'on sait, puis compléter

- Aujourd'hui dessine sa première image depuis le dernier état donné aux widgets (App Group), marqué `isLastKnown` ; les chiffres de Santé sont publiés dès qu'ils arrivent, la météo se pose ensuite. L'indicateur plein écran ne reste qu'au tout premier lancement.
- L'accueil de la montre lit l'état synchronisé dès sa création : pas de « 0 j » transitoire.
- Le Bilan et la carte d'Aujourd'hui gardent chacun leur store pour la durée du processus ; le Bilan part de ce que la carte a déjà lu, et une deuxième ouverture n'affiche aucun indicateur.
- Les statistiques gardent la dernière lecture de chaque période : changer de période garde l'ancien graphique jusqu'au nouveau.

### D3 — Les emplacements réservés ont la taille de ce qu'ils remplacent

- Ce qui n'est pas encore lu se dessine en `.redacted(reason: .placeholder)`, à la même taille que le contenu final (tuiles de la semaine, tuiles de la montre, en-tête de série du Bilan), et masqué pour VoiceOver. Aucun contenu ne pousse un autre en arrivant.
- Pas d'indicateur plein écran là où un résumé est déjà connu.

### D4 — Chaque action répond dans l'instant

- « Démarrer sur ma Watch » passe à « Démarrage sur ta montre… » avec un retour haptique, ouvre la séance dès que le miroir arrive, et dit au bout de 15 s que la montre ne répond pas.
- Sur la montre, la séance démarre sans attendre le miroir de l'iPhone.
- Choisir un sport sur l'iPhone démarre la séance, avec « Annuler » pendant 10 s ; les routines sont en tête du choix du sport.
- Le détail d'une séance se dessine depuis son résumé, et « Dernière séance » sur Aujourd'hui l'ouvre en une tape.

### D5 — Un seul vocabulaire haptique

- `SessionPhase` (FouleeDomain) nomme les quatre changements d'une séance — départ, pause, reprise, fin — et `FouleeHaptic` (design system) leur donne le même ressenti sur l'iPhone et la montre (`.start`/`.stop` ne jouent que sur la montre : l'iPhone utilise des impacts de même poids).
- Un enregistrement réussi (routine, fusion, rappel reporté) finit sur `.success`, un échec sur `.error`.

### D6 — Animer sans gêner

- Les chiffres roulent (`numericText`), les cartes s'ouvrent en zoom vers leur écran. Avec « Réduire les animations », tout se pose d'un coup et les feuilles montent comme avant.

## Conséquences

- Les écrans à venir suivent D2 à D6 : dernier état connu, emplacement réservé de même taille, réponse immédiate, haptique du vocabulaire.
- Les relevés avant/après sur un vrai iPhone en Release restent à faire (#937), comme les traces Instruments du défilement (verre) et des pages de la montre (#955) : ni la CI ni un simulateur ne les voient.
- Statistiques et Bilan se rafraîchissent en tirant vers le bas, comme Aujourd'hui.
