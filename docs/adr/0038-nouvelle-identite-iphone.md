# ADR 0038 — La nouvelle identité de l'iPhone : Encre, Piste, Lilas, Soleil, Ivoire et DM Sans

- **Statut** : acceptée (2026-12)
- **Issues** : épics [#1405](https://github.com/getfoulee/foulee/issues/1405) (identité et composants), [#1406](https://github.com/getfoulee/foulee/issues/1406) (Aujourd'hui, démarrage et Bilan), [#1407](https://github.com/getfoulee/foulee/issues/1407) (séance en direct et résumé), [#1408](https://github.com/getfoulee/foulee/issues/1408) (extensions et recette) — [#1409](https://github.com/getfoulee/foulee/issues/1409) à [#1423](https://github.com/getfoulee/foulee/issues/1423), [#1440](https://github.com/getfoulee/foulee/issues/1440)
- **Remplace** : le violet de l'objectif (ADR 0033 D1), la légende « pas en violet, minutes en vert » de l'anneau (ADR 0035 D1), le gris du texte `.secondary` sur l'iPhone (ADR 0037 D4 et D7)
- **Complète** : ADR 0033 à 0036 (les parcours ne changent pas), ADR 0037 (les jetons et les règles d'accessibilité restent ; coordination avec #1342)
- **Maquettes** : kit local `refonte/Foulee-Refonte-Claude/`, hors Git (huit écrans, palette, intégration des illustrations)

## Contexte

Après les audits de décembre (ADR 0034 à 0037), l'iPhone avait des parcours clairs et des jetons en un seul endroit, mais toujours l'apparence d'avant : un violet pour l'objectif, la police système arrondie, des tuiles en verre, des cartes sans image. Le propriétaire a ouvert le 21/12/2026 quatre épics avec un guide et huit maquettes. Il a fixé dans chacune les mêmes décisions :

- la nouvelle identité (Encre, Piste, Lilas, Soleil, Ivoire, police DM Sans) remplace l'actuelle sur l'iPhone, ses widgets et l'activité en direct ; le gris système `.secondary` laisse place aux tons de la palette, contraste vérifié ;
- les écrans de l'Apple Watch, ses complications et ses widgets ne changent pas ;
- les 18 illustrations sont versionnées dans le dépôt, cible iPhone seulement ; les maquettes restent hors Git ;
- DM Sans 400 et 700 (licence OFL) est embarquée dans l'app iPhone et ses extensions ;
- livraison au fil de l'eau sur main, pas de TestFlight tant que #1405 et #1406 ne sont pas finies ;
- l'icône ne change pas.

Cet ADR écrit les règles qui en sortent, pour garder le design cohérent et pouvoir le reconstruire depuis le dépôt seul.

## Décisions

### D1 — Cinq couleurs, un rôle chacune (#1409)

| Couleur | Valeur | Rôle |
|---|---|---|
| **Encre** | #241731 | Le texte, et les surfaces toujours sombres : la carte d'objectif, l'arrêt, les widgets, l'activité en direct |
| **Piste** | #FF6036 | Démarrer, l'action principale, les minutes d'activité |
| **Lilas** | #C5AFFF | Les pas, un choix sélectionné |
| **Soleil** | #FFE67B | La pause, un objectif atteint dit sur fond sombre, un titre sur une illustration |
| **Ivoire** | #FBF7F0 | Le fond clair des écrans, le texte sur Encre |

- Les couleurs vivent dans `FouleeColor` (`FouleeColor+Identity.swift`), par rôle et jamais par nom de couleur dans un écran : `ink`, `secondaryText`, `background`, `inkSurface`, `action`, `onAction`, `highlight`, `goalReached`, `controlFill`, `minutes`, `minutesText`, `trackOnInk`.
- Chaque rôle a quatre teintes : clair, sombre, et les deux avec « Augmenter le contraste ». Un texte atteint 4,5:1, un anneau ou une barre 3:1, sur Ivoire, sur le verre et sur le fond de nuit (`IdentityPaletteTests`). Piste et Lilas sont foncés en mode clair quand la couleur pure n'y suffit pas.
- Sur Piste et Soleil, le texte est en Encre (`onAction`, 4,8:1 et 13:1). Le blanc sur Piste n'atteint que 3:1 : il n'est jamais utilisé.
- La couleur du sport (`SessionActivity.tint`, ADR 0030) et les zones de fréquence cardiaque (ADR 0033 D1) ne changent pas. L'eau (sarcelle) et la flamme des jours d'affilée (orange) restent aussi : aucun des cinq rôles ne les couvre.
- **Mise à jour (audit du 23/12/2026, #1460)** : un texte sur la sarcelle ou l'orange du système (« J'ai bu », le toast d'hydratation, un verre refusé) prend le rôle `FouleeColor.onSignal`, l'Encre, au lieu du blanc qui tombait vers 2,3:1 en mode clair. Les fonds ne changent pas, ni sur l'iPhone ni sur la montre. En mode clair avec « Augmenter le contraste », iOS fonce les deux fonds et le texte passe en blanc. `IdentityPaletteTests` vérifie 4,5:1 sur `water` et `attention` dans les quatre apparences. Reste sous 4,5:1 en mode clair : le chiffre « 1,2 / 2,0 L » en sarcelle sur le verre de la carte d'hydratation.
- Une couleur ne parle toujours jamais seule (ADR 0037 D5).
- **Mise à jour (audit du 23/12/2026, #1469)** : l'accent d'un petit texte s'appelle par son rôle, `FouleeColor.accentText` : Lilas sur l'iPhone (foncé en mode clair), le violet de toujours sur la montre. `ReadablePalette.purpleText` y renvoie ; aucune couleur n'a bougé à l'écran. Un test garde l'`AccentColor` du catalogue égale à Lilas (`accentMid`) dans les quatre apparences. La puce de tendance du Bilan prend `secondaryText` au lieu d'un gris codé en dur.
- **Mise à jour (#1463)** : l'anneau d'objectif de la fin de séance dessine les minutes en Piste (`activityGradient`), comme la séance et l'activité en direct. Atteint, il passe en Soleil (`goalReached`) en mode sombre seulement ; en mode clair il reste Piste, car Soleil sur Ivoire passe sous le 3:1 d'un anneau.

### D2 — Le texte discret prend `secondaryText` sur l'iPhone, la montre garde `.secondary`

- Sur l'iPhone, ses widgets et l'activité en direct, une unité, une légende, une date ou un petit titre prennent `FouleeColor.secondaryText` : l'Encre adoucie vers l'Ivoire, 6:1 sur le verre en clair, 6,6:1 sur une carte sombre.
- La montre garde le gris système `.secondary`. Une vue partagée par les deux appareils passe par `FouleeColor.quietText`, qui choisit selon la plateforme.
- Sur l'écran verrouillé en une couleur (familles accessoires), les widgets gardent `.primary` et `.secondary`, que le système rend en vibrance.
- Ce point remplace « le gris du texte reste `.secondary` » de l'ADR 0037 (D4 et D7) pour l'iPhone ; le reste de D7 est inchangé (rayons, cinq gris par rôle, `sectionEyebrow`, `touchTarget(drawn:)`).

### D3 — DM Sans embarquée, chiffres tabulaires sans ponctuation élargie (#1409)

- DM Sans, en Regular 400 et Bold 700, est la police de l'iPhone, de ses widgets et de l'activité en direct. Les fichiers sont dans `Foulee/Resources/Fonts`, avec leur licence (SIL Open Font License 1.1, `OFL.txt`). Le README le rappelle dans sa section Licence.
- Chaque cible les déclare dans `UIAppFonts` (`embeddedFonts`, `Tuist/ProjectDescriptionHelpers/InfoPlists.swift`) : l'app, les widgets, l'activité en direct et la cible des captures de tests, car une extension tourne dans son propre processus et enregistre sa propre copie. Aucune cible de la montre ne l'embarque.
- `FouleeFont` garde les styles de texte du système (`largeTitle` … `caption2`) et les dessine en DM Sans, à la taille du style par défaut, puis suit Dynamic Type. Semi-gras et plus gras deviennent Bold, le reste Regular.
- Un texte garde les chiffres proportionnels de DM Sans. Des chiffres qui doivent rester alignés (chrono, compteur, colonne) passent par `tabularFont`, `scaledNumericFont` ou `FouleeFont.numeric` : chiffres tabulaires et ponctuation proportionnelle (jeu stylistique 10 de DM Sans).
- **Jamais `.monospacedDigit()` sur du DM Sans** : il donne aussi à l'espace, à la virgule et aux deux-points la largeur d'un chiffre (« 6 , 1  km »).
- **Mise à jour (audit du 23/12/2026, #1464, #1469)** : deux règles SwiftLint, en erreur, gardent l'iPhone, ses widgets et l'activité en direct : `monospaced_digit_ios` refuse `.monospacedDigit()`, `system_text_style` refuse un style de texte du système (`.font(.body)`…). Un symbole dimensionné par un style de texte s'en exempte sur la ligne d'avant (`swiftlint:disable:next`). La séance suivie depuis la montre ou une Garmin et les puces de jours des Réglages sont passées en DM Sans pour les respecter.
- **Mise à jour (#1468)** : les dates et les listes suivent la langue de l'app (`.locale(.app)`), pas celle de l'appareil : l'image partagée (« mercredi 23 décembre »), les autorisations refusées des Réglages, le défi planifié, l'historique d'un exercice. La bannière de séance et l'en-tête de l'accueil partagent `sentenceDayText`, avec majuscule (« Jeudi 14 mai · 12:05 → 12:47 »).
- Les grands chiffres des widgets et de l'activité en direct gardent leurs tailles fixes (ADR 0037 D3), en `FouleeFont.numeric`. Les images de partage utilisent `FouleeFont.fixed`, en DM Sans aussi (#1440).

### D4 — 18 illustrations de sport, versionnées, cible iPhone seulement (#1412)

- Une illustration par `SportID`, 18 en tout, dans `Foulee/Resources/FouleeSports.xcassets`. L'image `FouleeSport_<rawValue>` mesure 432 × 176 points, en JPEG 1×, 2× et 3×, sans texte ni logo, le sujet à droite.
- `SportPanorama` les dessine : pleine largeur, un dégradé sombre à gauche sous le titre, le titre en blanc ou en Soleil. L'image est décorative : VoiceOver lit le titre, qui nomme le sport.
- Une image manquante ne laisse jamais une carte vide : la carte prend la teinte et le glyphe du sport. Un sport sans nom prend la teinte neutre.
- `SportPanoramaTests` vérifie que chaque `SportID` a son image, à la bonne taille. Ajouter un sport demande donc un jeu d'images, pas de code (voir le README).
- Le panorama remplit toute la carte : en grand texte, la carte grandit et l'image la suit (#1420).
- Le Bilan prend le sport de la séance la plus récente de la période. Une période vide reste en Encre, sans illustration de secours, pour ne jamais varier au hasard (#1416).
- Les originaux PNG et les maquettes restent dans le kit local. Un clone propre compile avec les 18 illustrations et DM Sans, sans le kit.

### D5 — Des composants partagés, un dessin par rôle (#1410, #1411)

Dans `Foulee/DesignSystem/Components`, montrés dans la galerie (`DesignSystemGallery.swift`) en clair, en sombre et aux grandes tailles :

- **Pilules** : `PrimaryButton`, l'action principale en Piste sous Encre (« Démarrer · Course », « Continuer ») ; `SecondaryButton`, l'action d'à côté dans le fond discret (« Annuler », « Voir le détail ») ; `Chip`, un petit état. États communs : enfoncé, indisponible (dit à VoiceOver), en cours. Le titre passe à la ligne au lieu de rétrécir.
- **Mise à jour du 25/12/2026** (audit du 24/12/2026, ADR 0041) : `Chip` et `InkCard` (le modificateur `inkCard`) ne servaient qu'à la galerie et sont retirés (#1601). La carte d'objectif est `GoalTrackCard` (`GoalTracks.swift`). Trois composants s'ajoutent à la liste : `FigureRowCell`, `IconSquare` et `ProgressCapsule` ; `SheetBackground` et `SheetRoundButton` cèdent la place à `Wallpaper` et `RoundActionButton` (#1603).
- **Actions rondes** : `RoundActionButton`, un dessin par rôle : démarrer (Piste), pause (Soleil), arrêt (Encre, glyphe Piste), un autre sport, discret (« × », rappel, partage). `RoundActionCircle` est son cercle seul, pour un contrôle qui n'est pas un simple bouton, comme le menu des rappels à côté de « Démarrer ». La zone de toucher fait toujours 44 × 44 pt au moins.
- **`InkCard`** : la carte d'objectif, en Encre dans tous les modes, au rayon `hero`. Ce qui est posé dessus prend les teintes du mode sombre.
- **`GoalTracks`** : les deux pistes de la carte d'objectif, les minutes en Piste, les pas en Lilas (« 18 / 30 min », « 8 250 / 8 000 pas »). Elles remplacent l'anneau double et sa légende sur l'accueil.
- **`FigureColumns`** : des chiffres en rangée, chacun au-dessus de sa légende, alignés à gauche, l'un sous l'autre aux tailles d'accessibilité. La même rangée sert aux totaux du Bilan et aux chiffres d'une séance (#1416, #1420).
- **`SessionBanner`** : la tête d'une séance, en fin de séance et dans le détail. Le panorama du sport, son nom en Soleil (« Course terminée », « Course »), la durée en grand, puis « Aujourd'hui · 12:10 → 12:42 ». C'est la bannière du Bilan appliquée à une séance (#1420).
- **Mise à jour (audit du 23/12/2026, épic [#1462](https://github.com/getfoulee/foulee/issues/1462))** :
  - **`EmptyState`** : un état vide ou manquant, en DM Sans, aux couleurs de l'app (Bilan vide, « Séance pas encore dans Santé », « Pas encore de données », « Aucune routine », « Aucune salle »), montré dans la galerie (#1465).
  - Le détail d'une séance n'a plus de barre système : sa bannière fait office de titre, « Partager » et le « × » rond sont dans le coin, et un bouton rond « Retour » le précède quand il vient du Bilan. L'éditeur « Séries » garde sa barre système, comme une page de Réglages (#1465).
  - « Partager » sous une image partagée est `PrimaryButton` (56 pt, sans l'ombre de l'ancienne pilule). « Autoriser » de l'accueil prend une taille `.compact` (36 pt dessinés, 44 pt au toucher). « Choisir une photo » et « Changer de photo » sont `SecondaryButton`, comme « Voir le parcours » de la séance suivie depuis la montre. `ActionPillLabel` porte les styles `.primary` / `.secondary` et les tailles `.regular` / `.compact` pour un contrôle qui n'est pas un simple bouton (#1464, #1466).
  - « Quel sport ? » et « Sur ta Forerunner » s'ouvrent dans le thème choisi, comme les autres feuilles de l'accueil (#1467).
- Ces composants partent des jetons de l'ADR 0037 (`FouleeRadius`, `sectionEyebrow`, `touchTarget(drawn:)`, `motionAnimation`) au lieu d'en créer de concurrents. Un besoin nouveau étend un composant existant.

### D6 — Widgets et activité en direct sur Encre (#1421)

- Les widgets de l'écran d'accueil gardent leur fond de nuit (`nightGradient`), désormais en Encre dans tous les modes.
- L'activité en direct prend un fond Encre (`activityBackgroundTint`) dans les deux apparences, texte en Ivoire, légendes en `secondaryText`. La Dynamic Island a une bordure Piste.
- Le bouton de l'écran verrouillé et de la Dynamic Island est un disque Soleil, glyphe Encre : « Pause » ou « Reprendre », comme dans la séance (#1419). Il n'y a toujours pas d'arrêt hors de l'app (ADR 0035).
- En pause, le glyphe et « Ta marche · En pause » passent en Soleil. En cours, la couleur du sport reste. L'anneau des minutes restantes est en Piste.
- Les références de captures des widgets sont rendues avec DM Sans : la cible de tests de captures embarque la police.

### D7 — Les images de partage en DM Sans, contenu inchangé (#1420, #1440)

- Les images de partage d'une séance (`SessionShareImage`) et du Bilan (`RecapShareImage`) sont en DM Sans. Le format carré du Bilan a été resserré pour qu'un mois de six semaines tienne avec la signature.
- **Mise à jour du 25/12/2026** (audit du 24/12/2026, ADR 0041) : ce format s'appelle « Portrait » (#1592), et « Parcours partagé » se règle dans Réglages › Affichage (#1596).
- Le contenu et les réglages de confidentialité ne changent pas : pas de fréquence cardiaque, la photo seulement si elle est choisie, la carte selon Réglages › Confidentialité › « Parcours partagé » (ADR 0032 D5).
- **Les calories restent dans le partage par défaut** (décision du propriétaire, 23/12/2026).

### D8 — La montre ne change pas (décision du propriétaire, 21/12/2026)

- Les écrans de l'Apple Watch, ses complications et ses widgets gardent leur apparence : police système (arrondie pour les chiffres), couleurs d'avant, `.secondary`. Aucun fichier `FouleeWatch*` n'est touché par la refonte ; les tests et captures de la montre n'ont pas bougé.
- Les jetons partagés le garantissent : sur watchOS, `FouleeColor.minutes` reste le vert, `quietText` reste `.secondary`, `FouleeFont` reste la police système.
- La montre n'embarque ni DM Sans, ni les illustrations, ni la nouvelle palette.

### D9 — Ce que la refonte n'a pas changé

- Les parcours des ADR 0033 à 0036 restent : un bouton principal, « Démarrer » nomme le sport, l'arrêt maintenu, le chemin vers le Bilan, le vocabulaire du README.
- L'icône de l'app ne change pas, et il n'y a pas de logo en plus. (Remplacé le 24/12/2026 par l'[ADR 0040](0040-le-symbole.md) : un symbole, une nouvelle icône.)
- Le moteur de séance, le protocole avec la montre et le format des données ne changent pas.
- Laissés de côté volontairement (#1417, #1422) : les titres de la barre de navigation des Réglages (police système, il faudrait un réglage global de `UINavigationBar`) ; les carrés colorés des lignes de Réglages ; le sélecteur Semaine / Mois du Bilan, contrôle segmenté du système ; les boutons `.borderedProminent` des listes vides de routines et de salles (toujours là dans `EmptyState`, audit du 23/12/2026) ; le fond clair de la séance suivie depuis la montre ou une Garmin, laissé au propriétaire.

### D10 — La procédure de livraison

- **Un ticket, une PR, fusionnée sur main dès qu'elle est verte.** Les épics avancent au fil de l'eau, sans branche de refonte longue.
- **Pas de TestFlight tant que #1405 et #1406 ne sont pas finies** : un testeur ne voit jamais un iPhone à moitié refait.
- **Quand les runners macOS de GitHub sont en panne, les tests complets locaux font foi** (décision du propriétaire, 22/12/2026) : `tools/check_build.sh` avec Periphery (SwiftLint, tests FouleeDomain, builds iPhone et montre), puis les tests iPhone, les captures et les tests de la montre. La PR donne les résultats (nombre de tests) ; le job `Lint` sous Linux reste exigé. Depuis l'audit du 23/12/2026, `tools/check_build.sh --periphery --tests` fait tout cela d'une commande (ADR 0039 D3).
- **Le tag suit la validation du propriétaire.** La préparation tient dans le dépôt : les tickets fusionnés, la recette (#1422), les notes de version 1.73.0 écrites (#1441). Le propriétaire a essayé la version Release sur son iPhone le 23/12/2026 et l'a validée ; le tag `v1.73.0`, qui envoie la version sur TestFlight (ADR 0016, `docs/RELEASE.md`), est posé une fois l'épic #1408 terminée. La soumission à l'App Store, les captures et l'aperçu vidéo de la fiche restent au propriétaire.
- Chaque PR a vérifié son index Git : chemins ajoutés un par un, jamais `refonte/`, `CLAUDE.md`, ni clés ou certificats.

## Bilan de la recette (#1422, #1443)

- Tests complets locaux au vert sur la tête finale : 586 tests iPhone, 13 captures, 374 tests de la montre, Periphery propre. Projet régénéré par `tuist install` et `tuist generate` : les 18 illustrations sont dans la cible iPhone, aucune maquette dans les changements.
- Matrice de captures en mode capture (horloge figée, données fictives) : iPhone 18 Pro Max (FR et EN, clair et sombre, grande taille d'accessibilité), iPhone SE (dont XXXL), écran extérieur de l'iPhone Duo. Temps de lancement dans le budget.
- La base de l'audit d'accessibilité datait d'avant les écrans refaits. Elle a été réenregistrée après la refonte (#1444), une fois les constats examinés.
- **Écarts connus** : la séance suivie depuis la montre ou une Garmin garde le fond clair, alors que la séance sur iPhone est sombre (incohérence à trancher) ; « Sports », « Vélo » et l'accueil vélo ne sont pas couverts par la capture automatique.
- **Note du 24/12/2026 (#1590)** : l'écart de la séance suivie depuis la montre est tranché dans le sens de l'audit du 24/12/2026 : un seul écran de séance. L'écran miroir (Apple Watch ou Garmin) est composé des vues de la séance iPhone (`LiveSessionHeader`, `LiveSportLabel`, `LiveClock`, `LiveMainFigures`, `LiveSecondaryFigures`, `LiveRoutePreview`), sur le même fond sombre, avec les chiffres que le sport mesure (`LiveFigures`). Il n'ajoute que la ligne de fraîcheur (« Il y a 2 min »). Restent différents les comportements : pas d'« Annuler » des dix premières secondes, une croix qui ferme l'écran sans toucher à la séance, des boutons qui commandent la montre. Passé la borne de silence (`MirrorSilence`, pendant de l'ADR 0029 D5 : 10 min en séance, 15 min en pause), l'accueil n'annonce plus la séance et l'écran dit « Montre injoignable » avec « Fermer ».
- **Reste à vérifier sur un appareil avant distribution** : VoiceOver sur chaque écran, Contraste renforcé, Réduire les animations ; premier lancement, refus de Santé, aucune séance, objectif dépassé ; sorties réelles Course, Vélo et un sport en intérieur, avec et sans montre (Apple Watch et Garmin) ; les 18 illustrations dans « Quel sport ? » et le Bilan ; l'iPhone Duo déplié ; le fond Encre de l'activité en direct en StandBy et dans la Smart Stack de la montre ; les widgets teintés ; la fin de séance avec sa carte ; défilement et mémoire dans Instruments.

## Règle pour les écrans à venir

- **Une couleur par rôle, prise dans `FouleeColor`** ; Encre sur Piste et Soleil, jamais du blanc.
- **Texte discret en `secondaryText` sur l'iPhone**, `quietText` dans une vue partagée avec la montre.
- **Un style de `FouleeFont`** ; des chiffres alignés par `tabularFont`, `scaledNumericFont` ou `numeric`, jamais `.monospacedDigit()`.
- **Une illustration, c'est un jeu d'images `FouleeSport_<rawValue>`** de 432 × 176 points, jamais du code par sport.
- **Un bouton, une carte ou une rangée de chiffres vient des composants partagés** ; un besoin nouveau les étend.
- **La montre ne bouge pas** sans une décision du propriétaire.

## Conséquences

- La galerie du design system montre les composants dans toutes leurs variantes ; les captures iPhone et widgets ont été réenregistrées en DM Sans.
- Une valeur de couleur ou une police nouvelle passe par `FouleeColor` ou `FouleeFont`, testée pour le contraste dans `IdentityPaletteTests`.
- Les captures App Store et l'aperçu vidéo sont à refaire avant la publication de la 1.73.0 ; les planches du script de composition gardent le dégradé de marque de l'icône.
