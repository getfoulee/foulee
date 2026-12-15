# App iPhone : maquettes de référence de la refonte UX

Des changements ciblés, écran par écran, sans toucher à la navigation (pas de barre d'onglets), à l'ordre des cartes de l'accueil ni aux gestes. Chaque image montre l'écran tel que le code le dessine aujourd'hui, puis la proposition : ce qui change est entouré de pointillés.

Les images sont des rendus de maquette, pas des captures de l'app. Les tailles sont en points sur un iPhone de 390 × 844, et les couleurs sont celles de `FouleeDesignSystem` (`FouleeColor`, `MetricPalette`, `ActivityPalette`). Les valeurs finales se calent sur les captures (`FouleeScreenshots`).

Deux règles communes à tous les écrans, et à la montre (`docs/design/seance-montre`) :

- **Le violet dit l'objectif, la couleur d'un sport dit le sport** : cyan pour la marche (`ActivityPalette.walk`), orange pour la course (`ActivityPalette.run`).
- **Les zones de FC ont les mêmes couleurs partout** : Z1 `#7D7AFF`, Z2 `#30D158`, Z3 `#FFD60A`, Z4 `#FF6B35`, Z5 `#FF2D55`.

## 1. Accueil

![Accueil](01-accueil.png)

- **Le jour et la semaine ensemble** : dans la carte des stats, le chiffre du jour en grand, et « Semaine 38 912 » en petit dessous (13 pt, secondaire, le chiffre en semi-gras). Le sélecteur Jour / Semaine disparaît. Un tap sur un chiffre ouvre toujours ses statistiques, et ouvre la semaine quand on touche la ligne « Semaine ».
- **« Dernière sortie » devient une carte**, entre les stats et l'hydratation : un aperçu du parcours (64 × 64, coins de 14), le sport, la durée, la barre des portions dans les couleurs des sports, et « Ce matin · 4,2 km · 286 kcal ». Un tap ouvre son détail, comme la ligne #913 qu'elle remplace.
- **Hydratation compacte** : le total et « J'ai bu » sur une ligne, puis les verres en barre segmentée (8 pt de haut). « J'ai bu » garde son menu de contenances.
- **« Démarrer » toujours à portée** : quand la carte du haut sort de l'écran, une capsule en bas reprend son bouton principal, avec l'iPhone à côté. Elle disparaît quand la carte revient.

## 2. Boutons de la carte du haut

![Boutons](02-boutons.png)

Un geste principal sur toute la largeur, les autres en liens dessous :

| Situation | Bouton principal | Dessous |
| --- | --- | --- |
| App Apple Watch installée | « Marche sur ma Watch » | « Sur l'iPhone » · « Autre sport » |
| Rien au poignet | « Démarrer · Marche », avec la cloche à droite | « Autre sport » |
| Garmin seule | « Démarrer · Marche », avec la cloche à droite | « Sur ma Forerunner » · « Autre sport » |
| Apple Watch et Garmin | comme l'Apple Watch | |
| Sortie faite | « Repartir · Marche » | « Voir le bilan » · « Autre sport » |
| Une sortie tourne déjà | « Séance en cours sur … » | rien |

- Les liens : 15 pt semi-gras, violet lisible, 44 pt de haut au moins, séparés par un filet. Aux grandes tailles de texte, l'un sous l'autre.
- « Démarrage sur ta montre… » garde la place du bouton (#911).
- **« Sur ma Forerunner »** (le nom donné à la montre dans Garmin Connect) ouvre une feuille : la montre mesure mieux la sortie, l'iPhone ne peut pas la lancer, et les trois étapes (ouvre Foulée sur ta montre, appuie sur START, la sortie s'affiche ici avec l'heure de sa dernière mise à jour).

## 3. Sortie en cours

![Sortie en cours](03-sortie-en-cours.png)

- **L'anneau dit ce qu'il mesure** : il se remplit déjà avec le temps rapporté à l'objectif de minutes. Son centre affiche « 9 min avant ton objectif » au lieu des pas, puis « Objectif atteint ».
- **Le bloc du sport en cours** : le nom du sport en capitales dans sa couleur, l'allure en direct (« 5:32 », « allure /km ») à gauche et les km à droite, en 40 pt.
- **Les autres chiffres à côté de l'anneau** : pas, kcal, montée, descente, ceux que le sport décide (#1018).
- **La carte en aperçu** (150 pt de haut), le parcours dans la couleur du sport, avec « Agrandir ». Le bouton « Carte » disparaît.
- **Arrêter en maintenant appuyé** environ 1 s : un anneau rouge se remplit autour du bouton. VoiceOver garde une action directe.
- **Le rappel « Lance ta sortie sur ta montre »** quitte cet écran.

La durée en grand, Pause au centre, « Annuler » dans les premières secondes et la disposition côte à côte de l'iPhone Duo ne changent pas.

## 4. Fin de sortie

![Fin de sortie](04-fin-de-sortie.png)

- **En haut** : le sport et l'heure, puis « Course terminée » et la coche.
- **Le parcours** (190 pt), dans la couleur du sport, avec le départ et l'arrivée.
- **Les chiffres en quatre tuiles** au lieu d'une phrase.
- **« Objectif du jour atteint »** : l'anneau des minutes, « 44 / 30 min d'activité, dont 32 min pour cette sortie », et la série.
- **Le record du moment** (#531), inchangé.
- **En bas** : « Voir le détail », « Terminer » en principal, et « Partager ». « Voir le détail » ouvre le Bilan sur cette sortie, comme une notification de séance.

## 5. Détail d'une sortie

![Détail](05-detail.png)

- **Les chiffres clés dans la carte du haut**, sous la durée : ceux du résumé (`SessionFigures.headline`), plus la FC moyenne quand elle a été mesurée. La grille complète reste en bas.
- **Une section « Kilomètres »** après les portions : le numéro, une barre par sport et le temps du km. Un km à cheval sur un changement de sport montre ses deux parts sous la barre, chacune avec sa distance et sa propre allure. Le dernier km entamé est en gris, avec sa distance.
- **Les zones de FC** aux couleurs communes, avec leur temps.
- **Les noms des sports en couleur** dans « Portions ».

## 6. Écran verrouillé et Dynamic Island

![Écran verrouillé](06-ecran-verrouille.png)

- **L'anneau affiche les minutes restantes** (« 9 min ») au lieu du pourcentage.
- **Dans la Dynamic Island**, « 30 min objectif », qui ne bouge jamais, devient « 9 min avant l'objectif ».
- **Pour une course**, l'allure à côté de la distance, à la place des pas.
- **« Ta course » et l'icône** dans la couleur du sport.

Le chrono reste tenu par le système.

## 7. Bilan

![Bilan](07-bilan.png)

- **« Sorties de la semaine »** (ou du mois), sous « Jour par jour » : toutes les sorties de la période, groupées par jour, la plus récente en haut, avec le total. Chaque ligne a l'icône du sport, le nom, la durée, l'heure et les chiffres (#905), et la barre de ses portions.
- **Toucher un anneau** met son jour en avant et fait défiler la liste jusqu'à lui. Le résumé du jour devient l'en-tête de son groupe.
- **Sur un mois**, les 5 dernières sorties, puis « Voir les N sorties ».

## 8. Widget « Ta journée »

![Widget](08-widget.png)

Un widget moyen pour l'écran d'accueil :

- **À gauche**, les deux anneaux et l'heure de la lecture.
- **À droite**, « Encore 18 min d'activité », le compte à rebours du créneau et la météo.
- **En bas**, « Démarrer · Marche », qui passe par la même intention que le Centre de contrôle (`StartOutingIntent`, #606), et la goutte « J'ai bu un verre », seulement si l'hydratation est activée.
- **Après la sortie**, « Bravo, 44 min d'activité » et la série, sans bouton.

## 9. Chaque sport

![Chaque sport](09-chaque-sport.png)

L'anneau reste l'objectif, en violet. Le bloc du haut de la sortie en cours prend la couleur et les chiffres du sport, comme sur la montre :

| Sport (enregistré sur l'iPhone) | Chiffres du haut | Sous l'anneau | En bas |
| --- | --- | --- | --- |
| Marche, course | allure · km | pas, kcal, montée, descente | carte |
| Randonnée, trail | montée · km | allure, descente, pas, kcal | carte |
| Vélo | vitesse · km | montée, descente, kcal, vitesse max | carte |
| Renfo, HIIT, yoga, rameur, elliptique | kcal estimées | rien | une carte « Avec une montre : FC et zones » à la place de la carte |

- **Fin de sortie :** les tuiles prennent les chiffres que le sport décide (#1018). Pas de carte pour une séance en salle.
- **Détail :** « Kilomètres » pour les sports à pied et la course du triathlon seulement. Le vélo et le ski se lisent en vitesse, la natation a ses longueurs. Les zones de FC pour tous les sports.
- **Écran verrouillé :** la couleur et les chiffres du sport (km et km/h pour le vélo, montée pour la randonnée, kcal en salle).
- **Accueil, Bilan, widget :** l'icône et la couleur de chaque sport, « Démarrer · » le dernier sport (#743).

## 10. Renfo

![Détail d'une séance de renfo](10-renfo-detail.png)

- **En haut du détail :** séries, volume (kg), kcal et FC moyenne, les chiffres de `SessionFigures.headline` pour le renfo.
- **Les séries par exercice,** les records et la progression restent comme aujourd'hui (#881, #885).
- **Les zones** aux couleurs communes.
- **Une séance de renfo lancée sur l'iPhone** n'a pas de séries, car la montre seule les compte. Son écran est celui de « Chaque sport ».
