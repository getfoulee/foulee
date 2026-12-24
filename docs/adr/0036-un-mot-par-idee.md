# ADR 0036 — Un mot par idée : le vocabulaire de l'app et des messages d'erreur

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#1294](https://github.com/getfoulee/foulee/issues/1294) — [#1295](https://github.com/getfoulee/foulee/issues/1295) à [#1303](https://github.com/getfoulee/foulee/issues/1303)
- **Complète** : ADR 0030 (D2, « sortie » seulement dehors), ADR 0014 (fiabilité et diagnostics), ADR 0034 et ADR 0035 (audit UX de la montre et de l'iPhone)
- **Glossaire** : la table « Words » des Conventions du [README](../../README.md#conventions) est la référence ; cet ADR dit pourquoi et comment elle s'applique, il ne la recopie pas.

## Contexte

L'audit UX/UI du 17/12/2026 sur la 1.71, validé en entier par le propriétaire le même jour, comptait 1 415 textes dans six catalogues, et plusieurs idées y portaient deux ou trois noms :

- « série » voulait dire à la fois la suite de jours et la série de renfo (« Lance ta première série 🔥 » à côté de « Série 3 ») ;
- « séance » et « sortie » s'employaient l'un pour l'autre, contre l'ADR 0030 (D2) ;
- le même écran s'appelait « Récap » ou « Bilan », le créneau avait quatre noms, la fréquence cardiaque cinq ;
- des abréviations restaient (D+, FC, MAJ, Auj., 1RM, FUSION) ;
- quatre écrans affichaient le texte brut d'une erreur système, parfois « com.apple.healthkit error 5 » ;
- « Aucun » et « Story » n'étaient pas traduits, « ml » et « mL » cohabitaient, la température était forcée en °C.

## Décisions

### D1 — Un glossaire, une seule source (#1295)

- Le glossaire vit dans le README, section Conventions, « Words » : une idée, un mot, et les mots qu'il remplace. Il vaut pour l'iPhone, la montre, les widgets, la Live Activity, les notifications, Siri et la Garmin.
- Tout texte nouveau ou modifié le suit ; un mot nouveau entre d'abord dans la table.
- Les identifiants techniques ne changent pas : clés `HKMetadata`, App Group, bundles, kinds de widgets, types d'intentions et clés de réglages gardent leurs anciens noms (le kind du widget de série, par exemple).

### D2 — La suite de jours est « jours d'affilée », « série » reste au renfo (#1296)

- La suite de jours se dit « 12 jours d'affilée », badge « 12 j » ; « série » seul et « j de série » disparaissent, sur tous les appareils, dans VoiceOver, Siri et la complication Garmin (« Foulée : jours d'affilée »).
- « Série » ne désigne plus que la série de renfo. L'anglais garde « streak » pour les jours et « set » pour le renfo.
- L'extension des widgets s'appelle « Foulée » dans Réglages, sans changer d'identifiant.

### D3 — « Séance » par défaut, « sortie » seulement dehors (#1297)

- Un texte qui ne connaît pas le sport dit « séance » (« Commencer une séance », « Ta séance », « Séances de la semaine »).
- Un texte qui connaît le sport suit `SportDescriptor.isOuting`, comme la montre : « Dernière sortie » pour une marche, « Dernière séance » pour du yoga ; une séance multi-sport est une sortie si une de ses portions l'est (`WorkoutSummary.isOuting`).
- Un texte toujours dehors garde « sortie » (le parcours, la position). En anglais : « session » par défaut, « outing » dehors.

### D4 — Un nom par écran, par mesure et par appareil (#1298, #1299)

- Le bilan de la semaine et du mois est le **Bilan**, jamais « récap » ; l'heure préférée est le **créneau** ; la fréquence cardiaque s'écrit en toutes lettres, unité « bpm » ; l'Apple Watch est « ta montre » ; le chemin parcouru est le **parcours**, et sa vue la **carte**.
- Pas d'abréviation ni de jargon dans un texte lu : « Montée » et « Descente » au lieu de « D+ » et « D− », « Il y a 3 min » au lieu de « MAJ », « Max estimé (1 répétition) » au lieu de « 1RM », « Regrouper » au lieu de « FUSION ». Le SWOLF reste, avec une phrase qui l'explique.
- Un verre noté se confirme partout par « Verre noté : +250 ml », depuis le kit.
- **Mise à jour (audit du 23/12/2026, #1474)** : le lien vers l'app Santé est « Ouvrir Santé » partout (« Voir dans Santé » et « Ouvrir dans Santé » ouvraient aussi l'accueil de Santé) ; « Bilan » garde sa majuscule dans les phrases et les indications VoiceOver ; « Démarre ta suite de jours 🔥 » devient « Commence tes jours d'affilée 🔥 » ; l'autorisation de localisation est la **position** (« Position » dans Réglages, « Position refusée », « Autorise la position dans Réglages »). Le glossaire du README le dit.
- **Pluriels lus par VoiceOver (#1474)** : « 1 minute avant ton objectif », « 1 jour, record 3 jours ». Les litres passent par les unités de Foundation (`spokenLitresText`), qui accordent un nombre décimal (« 1,5 litre sur 2,0 litres »), plutôt que par une variante de pluriel du catalogue, qui ne sait pas accorder un argument texte ; la montre, les widgets et la complication lisent la même phrase.

### D5 — Des verbes qui ne se contredisent pas (#1300)

- « Démarrer » part, « Reprendre » repart après une pause, « Arrêter » arrête l'enregistrement, et le résumé se ferme par « OK » ; « Terminer », « Repartir » et « Poursuivre » disparaissent.
- « Annuler la séance » jette une séance pas encore enregistrée ; « Supprimer » est réservé à ce qui part de Santé.
- **Mise à jour (audit du 24/12/2026, #1597)** : quitter l'éditeur d'une routine ou d'une salle avec des modifications se confirme par « Abandonner les modifications ? » (« Abandonner » ou « Continuer ») ; sans modification, « Annuler » ferme tout de suite. La séance envoyée à l'app Exercice de la montre est un **défi**, qu'on **programme** : « planifier » et « planification » disparaissent.
- Un jour réussi est « Objectif atteint » ; « tenu » ne sert qu'à compter des jours (« 4/7 jours tenus »). Une phrase sur l'utilisateur n'a pas de genre (« Ton jour le plus régulier : le mardi »).

### D6 — Un message d'erreur dit quoi faire (#1301)

- Un échec dit ce qui n'a pas eu lieu et ce qu'il faut faire, en une phrase : « Santé n'a pas supprimé la séance. Réessaie, ou supprime-la depuis Santé. »
- Les messages forment une liste fermée dans le kit, `FailureNotice`, sur le modèle de `DegradedState` (ADR 0014) : le message est choisi par l'étape qui a échoué et par le code d'erreur de HealthKit (refus, appareil verrouillé, Santé absente, pas de réponse à temps).
- Le texte du système reste, petit, en dessous, pour un rapport de bug ; il n'est **jamais affiché seul**. Un remède qui passe par Santé ajoute « Ouvrir Santé ».

### D7 — Chaque langue écrit comme elle écrit (#1302)

- Chaque texte visible a sa traduction : « Format story » en français, « Segments » pour les portions en anglais.
- Le pour cent prend une espace fine insécable en français (« 45 % ») et aucune en anglais (« 45% ») ; la température suit l'unité choisie dans les réglages du système.
- Un en-tête en capitales s'écrit en casse normale dans le catalogue et se dessine avec `.textCase(.uppercase)`.
- Un texte que plus rien n'affiche quitte le catalogue ; les échantillons de la galerie du design system s'écrivent en `verbatim:`.

## Règle pour les textes à venir

- **Chercher le mot dans le glossaire avant d'écrire.** S'il n'y est pas, l'y ajouter dans la même PR.
- **« Séance » si on ne sait pas, « sortie » si le sport se fait dehors** (`isOuting`).
- **Aucune abréviation dans un texte lu**, sauf une unité (km, bpm, ml, kcal).
- **Une erreur passe par `FailureNotice`** : jamais de `localizedDescription` affichée seule.
- **Le français d'abord, l'anglais dans le même catalogue**, tutoiement, phrases courtes.

## Conséquences

- Les docs publiques parlent comme l'app (#1303) : `docs/privacy.md`, `docs/privacy.en.md` et `docs/faq-garmin.md` disent « jours d'affilée », « séance », « parcours » et « créneau ». Ils sont copiés vers `foulee-web` (`src/content/`). Les docs gardent les mots des autres apps quand elles les citent (l'« activité » de Garmin Connect, « Apple Health »), et le « Supprimer » du menu pause de la Garmin tant qu'il n'est pas renommé (ADR 0035, Conséquences).
- La fiche App Store française (sous-titre, texte promotionnel, description) et les légendes des captures (`tools/compose_appstore_screenshots.swift`) quittent « ta série » et « ta sortie Watch ». Les captures sont à recomposer à la prochaine prise, déjà prévue par l'ADR 0035 ; l'aperçu iPhone Duo, à redessiner, dira « jours d'affilée » dans sa scène `streak`.
- Les tests, la base de l'audit d'accessibilité et les snapshots citent les nouveaux textes : un texte changé fait échouer le test qui le cite, ce qui est voulu.
- Les anciennes clés de catalogue sont supprimées ; une traduction manquante se voit dans le catalogue au lieu de rester cachée sous un texte orphelin.
