# Écran de séance de la montre : maquette de référence

La page « Séance » de la montre, refaite : un liseré dans la couleur du sport, le sport en cours en haut, la séance en bas, la courbe de FC par zones tout en bas, et le kilomètre à cheval sur un changement de sport affiché sur place.

Les images sont des rendus de la maquette, pas des captures de la montre. Les tailles sont celles d'un cadre de 220 × 268 (un 45 mm agrandi d'environ 1,1) : elles donnent les proportions, et les valeurs finales se calent sur la planche de captures (`FouleeWatchScreenshots`).

Le périmètre est la marche et la course (`speedDisplay == .pace`). Les autres sports gardent la page actuelle.

## Marche et course

![Marche et course](01-marche-course.png)

## Anatomie

![Anatomie](03-anatomie.png)

De haut en bas :

| Élément | Contenu | Source | Style (maquette) |
| --- | --- | --- | --- |
| Liseré | Contour de l'écran | `metrics.activity.tint` | trait 3, opacité 0,5, collé au bord de l'écran |
| En-tête du sport | « COURSE · 12:40 » : le sport et **son temps cumulé sur la sortie** | `activity.label`, `activityTotals.elapsed` | légende 11, semi-gras, capitales, espacement 0,06 em, couleur du sport |
| Allure | « 5:32 » et « /km » dessous | `recentPaceFigure` | chiffres 38 semi-gras, unité 11 grise, à gauche |
| Km du sport | « 1,84 » et « km » dessous : **cumul du sport sur la sortie** | `activityTotals.distanceKm` | chiffres 38 semi-gras, unité 11 grise, à droite |
| Séparateur | Filet | | 1, `#2C2C2E` |
| Bloc Séance | « SÉANCE », puis durée · km, puis kcal · ♥ FC | `WatchSessionClock`, `distanceKm`, `activeCalories`, `heartRate` | titre 11 gris en capitales, chiffres 20 semi-gras, unités 12 colorées : km `MetricPalette.distance`, kcal `MetricPalette.calories`, cœur `MetricPalette.heartRate` |
| Courbe FC | FC des 3 dernières minutes sur 5 bandes de zones, et « Z4 » à droite | historique de FC, `heartRateZone`, bornes des zones | hauteur 30, coins 4, trait blanc 1,6 ; bande de la zone en cours à 0,6, les autres à 0,2 ; « Z4 » 11 gras dans la couleur de la zone |

Règles :

- **L'allure n'apparaît qu'une fois.** La ligne « Course · 5:32 » sous l'horloge disparaît.
- **Le sport en haut est cumulé, jamais par portion** : c'est déjà la règle de `WatchActivityTotals` (#250), une valeur par portion repartirait à zéro à chaque changement.
- **La durée reste dessinée par le système** (`Text(timerInterval:)`, #458), jamais par un minuteur de l'app.
- **Le cœur bat** au rythme mesuré : une impulsion toutes les `60 / bpm` s, grossissement à 1,25 puis 1,12.
- **Ce qui est en couleur parle du sport, ce qui est en blanc parle de la séance.**

### Couleurs des zones

Choisies pour ne pas reprendre le cyan de la marche ni l'orange de la course.

| Zone | Couleur |
| --- | --- |
| Z1 | `#7D7AFF` indigo |
| Z2 | `#30D158` vert |
| Z3 | `#FFD60A` jaune |
| Z4 | `#FF6B35` rouge-orangé |
| Z5 | `#FF2D55` rose-rouge |

## Changement de sport

![Transition marche → course](02-transition.png)

Le liseré reste toujours plein, dans la couleur du sport. Il ne se remplit jamais et ne mesure rien.

| | Marche → course | Course → marche |
| --- | --- | --- |
| Trait | Un trait lumineux dans la nouvelle couleur part du haut au centre et fait le tour dans le sens des aiguilles d'une montre, puis s'efface | Le trait se retire dans le même sens en s'effaçant |
| Durée | 0,8 s, courbe `(0.3, 0.7, 0.2, 1)`, effacement sur les derniers 20 % | 1,6 s, ease-in-out |
| Lueur | ombre de la couleur, rayon 5 | idem |
| Couleur du contour | Fondu vers la nouvelle couleur en 0,6 s | idem |
| Haptique | `.directionUp` | `.directionDown` |

- Le trait ne part que sur un changement **confirmé** par `ActivitySwitchDetector`.
- Si l'haptique du sport et celle du kilomètre tombent à moins de 1,5 s l'une de l'autre, la seconde attend.

## Kilomètre

![Kilomètre à cheval](04-kilometre.png)

- **Le déclenchement suit le kilomètre de la sortie**, comme aujourd'hui (`SplitRecorder`).
- **Sur place** : le détail remplace le bloc Séance pendant 8 s, puis le bloc revient. Le sport en cours et la courbe FC restent visibles. Un tap le referme plus tôt.
- **Même hauteur que le bloc Séance**, pour que la courbe ne bouge pas.
- **Transition** : fondu et glissement de 6 en 0,35 s.
- **Pas de plein écran.** Sur une autre page, seulement l'haptique et l'annonce vocale.

Contenu du détail :

- « KILOMÈTRE 4 » en `MetricPalette.distance` ;
- le temps du km (20 semi-gras) et, à droite, « Marche et course » ou le nom du sport ;
- une barre de 6 : une part par sport, en proportion de la distance, dans la couleur du sport, séparées de 2 ;
- sous la barre, chaque part : « 520 m · 5:32 » à gauche dans la couleur de la course, « 480 m · 9:50 » à droite dans celle de la marche. **L'allure de chaque part est la sienne**, pas celle du km entier.
- Un km d'un seul sport : barre pleine, nom du sport, une seule part.

À voix haute, quand l'annonce est activée : « Kilomètre 4 en 7 minutes 48, dont 520 mètres de course à 5 minutes 32 par kilomètre ».

## Tailles

![45 mm et 40 mm](05-tailles.png)

Sur un 40 mm, même contenu, plus petit : chiffres du sport 31, chiffres de la séance 17, légendes 10, courbe de hauteur 18. Rien ne défile à la taille de texte par défaut.

## Accessibilité et modes

- **Réduire les animations** : pas de trait qui fait le tour (fondu de couleur seulement), cœur immobile, détail du km en fondu sans glissement.
- **Écran atténué** (`isLuminanceReduced`) : liseré à 0,3 sans lueur, cœur immobile, courbe figée.
- **Contraste accru** : liseré opaque.
- **VoiceOver** : « Course, 12 minutes 40, allure 5 minutes 32 par kilomètre, 1,84 kilomètre » ; la courbe se lit « Zone 4 ».
- **Jamais la couleur seule** : le sport est nommé, la zone aussi (« Z4 »).
- **Grandes tailles de texte** : la page garde sa vue défilante.
