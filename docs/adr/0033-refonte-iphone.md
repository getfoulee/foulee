# ADR 0033 — La refonte de l'iPhone : un objectif, un sport, un geste

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#1205](https://github.com/getfoulee/foulee/issues/1205) — [#1206](https://github.com/getfoulee/foulee/issues/1206) à [#1217](https://github.com/getfoulee/foulee/issues/1217), [#1230](https://github.com/getfoulee/foulee/issues/1230)
- **Complète** : ADR 0008 (la séance sur la montre, D5–D8), ADR 0030 (chaque écran parle du sport), ADR 0032 (gestes de base d'une séance)
- **Maquettes** : `docs/design/iphone` (commits 94451b7e et fd55bef9)

## Contexte

L'iPhone avait grandi écran par écran. L'accueil empilait quatre boutons de départ de même poids, l'anneau de la sortie en cours se remplissait avec les minutes mais affichait les pas, l'iPhone ne donnait aucune allure en direct, la fin de sortie disait surtout « c'est fini », le détail rangeait ses chiffres tout en bas et le Bilan ne montrait les sorties que d'un jour à la fois. Le propriétaire a ouvert l'épic #1205 avec ses maquettes ; cet ADR écrit les règles qu'elles fixent.

## Décisions

### D1 — Trois couleurs, trois sens

- **Le violet dit l'objectif** : l'anneau des minutes, les boutons principaux, la progression du jour.
- **La couleur du sport dit le sport** (`SessionActivity.tint`, la table commune à l'iPhone et à la montre, ADR 0030) : le nom du sport en capitales au-dessus de ses chiffres, le parcours, les portions, les barres des kilomètres, le titre de l'écran verrouillé.
- **Les zones de fréquence cardiaque ont leurs couleurs** (`HeartRateZonePalette`, #1178), les mêmes sur la montre et dans le détail : une zone a une seule couleur partout.

Une couleur ne parle jamais seule : chaque sport est aussi nommé ou dessiné, chaque zone numérotée.

*Sur l'iPhone, le violet de l'objectif est remplacé par Piste pour les minutes et l'action principale, et Lilas pour les pas (ADR 0038, D1). La couleur du sport et les zones restent.*

### D2 — Un bouton principal, le reste en liens

- La carte du haut de l'accueil a un seul bouton plein : « Marche sur ma Watch » quand une montre peut lancer la sortie, sinon « Démarrer · Marche » (#1207).
- Les autres départs sont des liens sous lui : « Sur l'iPhone », « Sur ma Forerunner » (une feuille explique que la Garmin se lance sur la montre), « Autre sport ».
- « Démarrer » nomme toujours le sport qu'il lance : le dernier pratiqué (#743), sur l'accueil comme dans le widget « Ta journée » (#1216, #1230).

### D3 — « Démarrer » reste à portée

- Quand la carte du haut sort de l'écran, une capsule reprend son bouton en bas de l'accueil, et disparaît quand la carte revient ; jamais pendant une sortie (#1210).
- Le widget moyen « Ta journée » lance la sortie avec l'intent du Centre de contrôle et enregistre un verre sans ouvrir l'app (#1216).
- Terminer demande un geste volontaire : « Arrêter » se maintient environ une seconde, un anneau rouge se remplit, un tap bref ne fait rien ; VoiceOver garde une action directe (#1211).

### D4 — L'anneau dit ce qu'il mesure

- L'anneau des minutes dit le temps restant : « 9 min avant ton objectif », puis « Objectif atteint » — dans la sortie en cours (#1211), sur l'écran verrouillé et dans la Dynamic Island (#1214).
- Sur l'écran verrouillé, ce compte à rebours est tenu par le système jusqu'à l'heure où l'objectif sera atteint, comme le chrono : aucune mise à jour de la Live Activity en plus, et la pause le fige.
- Les chiffres du sport vont à côté de l'anneau, jamais dedans.

### D5 — Chaque sport mène avec son propre chiffre

Le bloc sous la durée de la sortie en cours mène avec le chiffre qui raconte le sport (`SportDescriptor.liveBlockLead`, testé pour chaque sport de l'iPhone, #1230) :

| Sport | À gauche | À droite |
|---|---|---|
| Marche, course, tapis | allure en direct | km |
| Randonnée, trail | montée | km |
| Vélo | vitesse | km |
| Renfo, HIIT, yoga, rameur, elliptique | kcal estimées | — |

- L'allure en direct de l'iPhone vient du même `PaceEstimator` que la montre, sur les dernières centaines de mètres, arrondie au même pas (`SessionActivity.quantised(pace:)`) ; « — » avant.
- Une séance en salle n'a ni carte ni « 0 km » : à la place de la carte, « Avec une montre : FC et zones ».
- L'écran verrouillé suit la même règle : km et km/h à vélo, km et la ligne de dénivelé en randonnée, kcal en salle, pas et km à la marche, km et allure en course.

### D6 — Les chiffres d'abord, puis le récit

- **Fin de sortie** (#1212) : le sport et ses heures, le parcours avec départ et arrivée, quatre tuiles, l'objectif du jour avec la part de la sortie et la série, le record du moment, puis « Voir le détail », « Terminer » et « Partager ». Les minutes du jour sont relevées au départ, pour ne jamais compter deux fois celles que Santé enregistre pendant la sortie.
- **Détail** (#1213) : les chiffres clés et la FC moyenne sous la durée, puis la carte, les portions et une section « Kilomètres » : chaque kilomètre daté par l'heure des points du parcours, découpé par le même `SplitRecorder` que la montre (#1179), avec les deux parts d'un kilomètre à cheval sur deux sports. Seules les portions à pied comptent : rien pour un vélo, la course seule dans un triathlon.
- **Bilan** (#1215) : sous « Jour par jour », toutes les sorties de la période groupées par jour, la plus récente en haut ; toucher un anneau fait défiler la liste jusqu'à son jour ; un mois montre ses cinq dernières sorties avant « Voir les N sorties ».

## Conséquences

- Les écrans de l'iPhone et de la montre partagent leurs règles dans FouleeDomain (allure, kilomètres, chiffres par sport), testées sur macOS : un écran ne peut plus diverger de l'autre sans casser un test.
- Le widget lit trois champs de plus dans l'instantané du groupe d'apps (créneau, météo, sport de départ), tous facultatifs : un instantané d'une version précédente se lit toujours.
- Les captures App Store et les aperçus vidéo doivent être refaits après la refonte (#1217).
