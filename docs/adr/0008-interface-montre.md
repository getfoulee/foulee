# ADR 0008 — Interface de la montre : l'action principale à portée, l'ordre d'Exercice

- **Statut** : acceptée (2026-10). La table des pages de D3 (plus de « Jambes », Journée avant Plan), « OK » au résumé, le double tap et « Verrouiller » : voir [ADR 0034](0034-audit-ux-montre.md).
- **Issues** : [#438](https://github.com/getfoulee/foulee/issues/438), épic [#1175](https://github.com/getfoulee/foulee/issues/1175) (D5–D8)

## Contexte

Le premier test sur TestFlight 1.52.0 a relevé trois gênes à la montre :

- **Accueil** : « Démarrer » venait après la série, les quatre tuiles et la carte d'hydratation. L'action pour laquelle on ouvre l'app était la dernière atteinte.
- **« Marche ou course ? »** : « Annuler » restait fixe sous les deux réponses, qui défilaient. Deux comportements sur un même écran.
- **Séance** : sept pages en ligne, dans un ordre propre à Foulée. Journée et Hydratation occupaient deux pages pour une seule question : où en est la journée.

Le résumé de fin de sortie avait le même défaut que l'accueil : avec le plan et les kilomètres, « Terminer » arrivait en dernier.

## Décisions

### D1 — L'action principale d'un écran est fixe en bas

- **« Démarrer » à l'accueil, « Terminer » au résumé** (ou « Réessayer » après un échec d'enregistrement) restent en bas de l'écran ; le reste défile au-dessus (`pinnedAction`).
- **Une surcouche sur la vue défilante, pas un bouton de barre d'outils** : watchOS dessine ses boutons de barre du bas ronds et sans texte, alors que ceux de Foulée sont des capsules pleine largeur. Le contenu défile sous le bouton, et une marge basse de la hauteur du bouton laisse remonter la dernière ligne au-dessus.
- **Pas de `safeAreaInset`** (#440) : il réduisait la vue défilante à l'espace au-dessus du bouton, et l'accueil ne défilait plus sur watchOS.
- **Un fondu vers le noir sur toute la largeur** plutôt qu'un fond opaque : les lignes qui passent dessous restent lisibles jusqu'au bout, et les bords des tuiles ne dépassent pas du fondu. Le bouton garde la taille des autres capsules de l'app (« J'ai bu ») : `controlSize(.small)` n'y change rien sur watchOS.
- **Les captures font défiler l'accueil à la couronne** : un balayage qui part du bas de l'écran commence sur le bouton fixe, hors de la vue défilante, et ne déplace rien.
- **Une seule action fixe par écran.** L'action secondaire (« Terminer » après un échec) reste à la fin du défilement.

### D2 — On quitte un écran de choix par la croix du système

- **« Annuler » est un `ToolbarItem(placement: .cancellationAction)`**, en haut à gauche comme dans toutes les feuilles de watchOS. Il ne prend aucune place aux réponses : sur un 40 mm, Marche et Course tiennent sans défiler.
- **L'écran garde sa vue défilante** pour les plus grandes tailles de texte. La croix, elle, ne défile jamais (`WatchActivityPickerTests`).

### D3 — Les pages d'une séance suivent l'ordre d'Exercice

| Contrôles | **Séance** | Musique | Plan | Jambes | Journée |
| --- | --- | --- | --- | --- | --- |
| Arrêter, Pause | page d'ouverture | « À l'écoute » | parcours | après un changement de sport | série, objectifs, hydratation |

- **Contrôles à gauche, Musique à droite de la page d'ouverture**, comme Exercice. Arrêter et mettre en pause sont à un geste dans un sens, la musique à un geste dans l'autre.
- **Hydratation rejoint Journée.** Six pages au plus, cinq tant que la sortie n'a pas changé de sport.
- **La séance de l'iPhone vue au poignet suit le même ordre** : Contrôles, Séance, Plan.
- **La sélection reste liée aux cas de `WatchSessionPage`**, jamais à un index : Jambes apparaît en cours de route.

### D4 — Les contrôles ont la forme de ceux d'Exercice

- **Deux boutons ronds côte à côte, nommés dessous** (`WatchControlButton`) : « Arrêter » à gauche, « Pause » ou « Reprendre » à droite. Même forme pour la séance de l'iPhone (« Terminer », « Pause »).
- **Le bouton porte son nom pour VoiceOver**, la légende est masquée : le contrôle se lit une fois, et un test d'interface le trouve par ce nom.

### D5 — Couleur = sport, blanc = séance (#1176)

Pour la marche et la course, la page « Séance » suit la maquette de référence ([`docs/design/seance-montre`](https://github.com/getfoulee/foulee/blob/d335856904203b63606f3696716e2436ae847dbc/docs/design/seance-montre/README.md)).

- **En haut, le sport en cours**, dans sa couleur : « COURSE · 12:40 », son temps, son allure et ses km, **cumulés sur la sortie**. Ils ne repartent pas à zéro au changement de sport (#250).
- **En bas, la séance**, en blanc : la durée (toujours un `Text(timerInterval:)`, #458) · les km, les kcal · la FC avec un cœur qui bat au rythme mesuré.
- **L'allure n'apparaît qu'une fois.** La ligne « Course · 5:32 » sous l'horloge a disparu.
- Les autres sports gardent la page d'avant.

### D6 — Le liseré du sport (#1177)

- Un contour de 3 pt fait le tour entier de l'écran, dans la couleur du sport à 50 %. **Il est toujours entier** : il ne part pas d'un point, ne s'allonge pas, ne se remplit pas et ne mesure rien. Il dit seulement quel sport la montre a compris.
- Au changement de sport confirmé, il passe à la nouvelle couleur en 0,6 s et s'illumine une fois. L'haptique monte vers la course et descend vers la marche.
- Deux haptiques de séance (sport, kilomètre) sont jouées à au moins 1,5 s d'écart (`WatchHaptics`).
- « Réduire les animations » garde le fondu sans éclat. L'écran atténué le baisse à 30 %. « Contraste accru » le rend opaque.

### D7 — La FC des 3 dernières minutes sur les zones (#1178)

- En bas de la page, 5 bandes à la hauteur des bornes des zones de HealthKit, celle en cours allumée, et « Z4 » à côté. Sans zones (avant watchOS 27), les bandes sont grises et égales, sans « Z ».
- Couleurs des zones (`HeartRateZonePalette`) : Z1 indigo, Z2 vert, Z3 jaune, Z4 rouge-orangé, Z5 rose-rouge. Elles ne reprennent ni le cyan de la marche ni l'orange de la course.
- Les bornes sont lues une seule fois pour l'iPhone et la montre (`HeartRateZones.Zone.zones(of:)`, FouleeHealth).

### D8 — Le kilomètre sur place (#1179, #1180)

- Chaque kilomètre garde la part de chaque sport, chacune avec sa propre allure. L'annonce d'un kilomètre mixte ajoute la part du sport en cours.
- Pour la marche et la course, le détail du kilomètre se pose sur le bloc Séance pendant 8 s. Le sport et la courbe ne bougent pas, et un tap le referme. **Plus de plein écran.** Sur les autres pages, il ne reste que l'haptique et la voix. Les autres sports gardent l'alerte plein écran.

## Règle pour les écrans à venir

- **Un écran a au plus une action principale, et elle est fixe en bas** (`pinnedAction`).
- **Un écran de choix se ferme par la croix du système** (`.cancellationAction`), pas par un bouton dans le contenu.
- **Une nouvelle page de séance s'ajoute après Plan**, jamais entre Contrôles, Séance et Musique.
- **Ce qui est en couleur parle du sport, ce qui est en blanc parle de la séance.** La couleur seule ne dit jamais rien : le sport et la zone sont toujours nommés.
- **Sur un 40 mm, rien ne défile à la taille de texte par défaut** ; aux grandes tailles, la page garde sa vue défilante.
- **Toute mise en page se vérifie sur la sonde 40 mm** (`tools/capture_screenshots.sh --watch "Apple Watch SE 3 (40mm)" probe-40`).

## Conséquences

- **Les captures App Store de la montre changent** : l'accueil montre « Démarrer » dès la première image, et la carte d'hydratation au-dessus du bouton.
- **La capture « Jambes » passe par trois pages au lieu de quatre** (Musique, Plan, Jambes), Contrôles étant de l'autre côté.
