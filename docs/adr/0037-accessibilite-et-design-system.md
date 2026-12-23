# ADR 0037 — Accessibilité et design system : des règles écrites, des jetons en un seul endroit

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#1334](https://github.com/getfoulee/foulee/issues/1334) — [#1335](https://github.com/getfoulee/foulee/issues/1335) à [#1342](https://github.com/getfoulee/foulee/issues/1342)
- **Complète** : ADR 0007 (D5, couleurs et icônes nommées), ADR 0008 (« Réduire les animations » sur la montre), ADR 0026 (D4, animations), ADR 0035 (l'iPhone après l'audit UX)
- **Remplacée en partie** : sur l'iPhone, le gris du texte n'est plus `.secondary` mais `FouleeColor.secondaryText` (ADR 0038, D2) ; la montre garde `.secondary`
- **Suite annoncée** : les épics de refonte visuelle [#1405](https://github.com/getfoulee/foulee/issues/1405) à [#1408](https://github.com/getfoulee/foulee/issues/1408), ouvertes par le propriétaire le 21/12/2026, changent la palette et la police de l'iPhone (voir Conséquences)

## Contexte

L'audit UX/UI du 17/12/2026 sur la 1.71, validé en entier par le propriétaire le même jour, trouvait une base mûre (« Réduire les animations » suivi presque partout, libellés VoiceOver, couleurs presque toutes en jetons), mais :

- la base de l'audit d'accessibilité acceptait 103 problèmes de contraste, 28 de taille de texte et 7 textes coupés ;
- les widgets étaient entièrement en tailles fixes, jusqu'à 9 pt ;
- des boutons n'offraient que 34 ou 40 pt au doigt ;
- une douzaine d'animations glissaient ou grandissaient malgré « Réduire les animations » ;
- les portions d'une sortie multi-sport ne se distinguaient que par leur couleur ;
- un même petit titre était recopié 15 fois, avec un espacement entre 0,8 et 1,2 ; 24 gris employaient 10 opacités ; 14 rayons d'angle différents ;
- des vues refaisaient des calculs lourds à chaque dessin, et des éditeurs enregistraient sans aucun retour.

Le principe de l'épic : pas de nouvelle identité, on factorise et on corrige. Le gris système `.secondary` reste, par choix du propriétaire.

## Décisions

### D1 — Une cible fait 44 pt, même quand le dessin est plus petit (#1335)

- Tout contrôle répond sur 44 × 44 pt au moins. Un bouton dessiné plus petit (le « × » d'une feuille, « Partager le bilan », les flèches de période du Bilan, les puces de jour) garde son dessin et prend `touchTarget(drawn:)` de FouleeDesignSystem : la zone de toucher grandit, rien ne bouge à l'écran.
- La montre garde ses contrôles de 52 pt (ADR 0034).

### D2 — Avec « Réduire les animations », rien ne voyage (#1335)

- Une animation liée à une valeur passe par `motionAnimation`, une transition par `motionTransition`, tous deux dans FouleeDesignSystem, sur l'iPhone comme sur la montre.
- Réglage actif : une transition qui glisse ou grandit devient un fondu ; un changement d'état (page, période, sélection, défilement) se pose d'un coup ; plus de rebond.
- Un `withAnimation` ou une liaison animée qui ne peut pas passer par eux lit `accessibilityReduceMotion` et n'anime rien quand le réglage est actif (`reduceMotion ? nil : .snappy`).

### D3 — Le texte suit la taille choisie, et rien n'est sous 11 pt (#1336)

- Un texte courant prend un style de texte de `FouleeFont` (`caption2`, `caption`, `footnote`, `subheadline`…), y compris dans les widgets, la Live Activity et les complications.
- Un chiffre d'affichage ou un texte à taille de départ fixe passe par `scaledSystemFont` ou `scaledNumericFont`, qui le font grandir avec le réglage ; sur la montre, ils suivent la taille de l'environnement.
- Les grands chiffres des widgets gardent leur taille fixe : la place manque, et ils se lisent déjà.
- Aucun texte n'est dessiné sous 11 pt, widgets et complications compris.
- Les snapshots ont une variante XXL (`-xxl`) pour les widgets et le tableau de séance de la montre ; elle prouve que le texte grandit.
- **Mise à jour (audit du 23/12/2026, épic [#1457](https://github.com/getfoulee/foulee/issues/1457))** : en grand texte, rien n'est caché ni coupé sur l'iPhone.
  - La capsule « Démarrer » réserve sa vraie hauteur en bas de l'accueil : la dernière carte et la mention d'Apple Météo ne passent plus dessous. « Sur ta Forerunner » défile et peut prendre toute la hauteur. Les deux feuilles de partage défilent ; l'aperçu y prend 55 % de la hauteur visible et « Partager » reste épinglé en bas (#1458).
  - Une rangée de chiffres (`FigureColumns` : détail, fin de séance, totaux du Bilan) prend une seule taille pour tous ses chiffres, la plus grande où tous tiennent (title2, title3 puis headline), puis passe à deux chiffres par ligne. Aucun chiffre n'est retiré. « Démarrer · Marche » garde son point sur la première ligne (espace insécable). Aux tailles d'accessibilité, la fin de séance met « OK » sur toute la largeur, « Voir le détail » et « Partager » dessous (#1459).
  - À vérifier sur un appareil, en très grande taille de texte.

### D4 — Un petit texte de couleur prend sa teinte lisible (#1337)

- Le gris système `.secondary` reste, même sous 4,5:1 sur le verre. *Remplacé sur l'iPhone par `FouleeColor.secondaryText` (ADR 0038, D2).*
- Un petit texte dans une couleur de marque prend sa teinte de texte : `ReadablePalette.*Text` (dont `cyanText`), `MetricID.labelTint`, `SessionActivity.labelTint`, `RecordedActivity.labelTint`. La couleur pleine reste aux anneaux, barres et grands chiffres.
- Un texte qui ne tient pas passe à la ligne ; il ne rétrécit pas jusqu'à être coupé.

### D5 — Jamais la couleur seule (#1338)

- Une information dite par une couleur l'est aussi par une forme ou un mot. Chaque portion d'une sortie multi-sport porte le glyphe de son sport sur la barre (`OutingLegsBar`, partagée par l'accueil et le Bilan) et sur la carte, avec son nom, comme sur la montre.

### D6 — La base de l'audit d'accessibilité ne garde que l'accepté (#1337)

- `AccessibilityAuditBaseline.json` ne contient plus que quatre familles, listées dans le README (section CI) : le contraste du gris système, les contrastes mal lus par l'audit, la taille de texte des chiffres d'affichage (que l'audit ne reconnaît pas sous `@ScaledMetric`) et les textes « coupés » qui ne le sont pas.
- Toute autre ligne ajoutée à la base est une régression acceptée : elle se justifie dans la PR.

### D7 — Un jeton par rôle (#1339)

- **Petit titre de section** : `sectionEyebrow` (FouleeDesignSystem), capitales semi-grasses, espacement 1,2 sur l'iPhone (taille `footnote`) et 0,6 sur la montre (`sectionEyebrow(wristSize:)`), en gris ou dans la couleur de ce qui suit ; `SheetHeader` s'en sert. Aucun écran ne recompose ce style.
- **Gris** : cinq jetons de `FouleeColor`, un par rôle — `faint` (surface à peine là), `subtleFill` (fond d'un petit contrôle), `track` (partie vide d'un anneau ou d'une barre), `hairline` (filet, contour de puce), `muted` (repère laissé de côté : objectif manqué, jour de repos). Aucun `Color.gray.opacity` hors du design system ; le gris du texte reste `.secondary`. *Remplacé sur l'iPhone par `FouleeColor.secondaryText` (ADR 0038, D2) ; la montre garde `.secondary`.*
- **Rayons** : cinq crans de `FouleeRadius` — `hero` 28, `card` 22, `inner` 16, `chip` 12, `icon` 9. Une surface prend le cran de son rôle, jamais un rayon à elle ; `fouleeGlass` prend `card` par défaut.
- **Tuiles de chiffre** : `MetricTile` dessine les chiffres de l'écran de fin et ceux à côté de l'anneau en direct, avec une forme `.legend` (chiffre sur sa légende, à gauche, sans largeur imposée). Trois formes, trois tailles, rien d'autre ne varie.
- **Icônes** : l'eau a un seul nom partout, `WaterGlyph` dans FouleeDomain, que `FouleeIcon.water` réexporte ; la cloche des rappels est `FouleeIcon.bellOutline`.

### D8 — Rien de lourd dans une vue, chaque enregistrement se sent (#1340, #1341)

- Un calcul sur un parcours ou une liste de séances se fait une fois, quand la donnée arrive, dans le store ou hors de l'acteur principal (ADR 0006) ; jamais dans `body`.
- Un enregistrement réussi joue le retour haptique de succès ; un écran qui attend Santé garde la place de sa section, grisée et vide, au lieu de la faire apparaître d'un coup ; un état sans assez de données le dit par une phrase.

## Règle pour les écrans à venir

- **44 pt au doigt** : `touchTarget(drawn:)` si le dessin est plus petit.
- **`motionAnimation` et `motionTransition`**, sinon `reduceMotion ? nil : …` ; jamais une animation qui ignore le réglage.
- **Un style de texte, ou `scaledSystemFont` / `scaledNumericFont`** ; rien sous 11 pt.
- **Une couleur de marque sur un petit texte prend sa teinte `*Text` ou `labelTint`.**
- **Une couleur ne parle jamais seule** : glyphe ou mot à côté.
- **Petit titre `sectionEyebrow`, gris `FouleeColor`, rayon `FouleeRadius`, chiffre `MetricTile`.** Un besoin nouveau étend le jeton existant au lieu d'en créer un à côté.

## Conséquences

- La galerie du design system (`Foulee/DesignSystem/DesignSystemGallery.swift`) montre les jetons ; la règle SwiftLint des couleurs et icônes nommées (ADR 0007, D5) s'applique toujours.
- Quelques gris et rayons ont bougé de quelques centièmes ou points en passant au cran le plus proche (la piste d'un anneau des widgets de 0,25 à 0,18, les rayons 24 et 20 à 22) ; les snapshots ont été réenregistrés.
- **La refonte visuelle vient ensuite.** Les épics #1405 à #1408 (21/12/2026) remplacent sur l'iPhone, ses widgets et l'activité en direct la palette et la police (palette Encre, Piste, Lilas, Soleil, Ivoire ; DM Sans) et remplacent le gris système `.secondary` par des tons de la palette, contraste vérifié : D4 changera alors de premier point. Elles partent des jetons de cet ADR (`FouleeColor`, `FouleeRadius`, `sectionEyebrow`, `MetricTile`) au lieu d'en recréer de concurrents ; les règles d'accessibilité (D1 à D3, D5, D6) restent.
- **La montre garde son apparence** : ses écrans, complications et widgets ne changent pas avec la refonte ; ils gardent les jetons et règles ci-dessus.
