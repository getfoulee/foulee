# ADR 0042 : L'anglais partout : les unités suivent la région, ce qui est stocké reste métrique

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#1667](https://github.com/getfoulee/foulee/issues/1667) ; sous-issues #1668 à #1676 ; décision d'origine dans [#1606](https://github.com/getfoulee/foulee/issues/1606)
- **Pull requests** : #1677 (catalogues en CI), #1678 (Garmin), #1680 (système d'unités), #1684 (iPhone, widgets, Live Activity), #1686 (montre, graphique de distance), #1688 (portions au mile), #1690 (eau et charges), #1691 (relecture de l'anglais)
- **Complète** : ADR 0007 (logique pure dans `FouleeDomain`), ADR 0013 (raccourcis et Siri), ADR 0021 (vélo et natation), ADR 0028 (renfo en salle), ADR 0036 (un mot par idée), ADR 0039 (vérifier sans runner fiable)

## Contexte

Le propriétaire a décidé le 25/12/2026 que l'anglais est une vraie cible : l'app doit être entièrement internationalisée. L'inventaire du même jour, fait par lecture de `main`, a trouvé des catalogues complets à neuf textes près, mais rien qui les vérifie en CI ; des dates, des heures, des décimales et une température qui suivaient déjà la région ; et des distances, des allures, des vitesses, des dénivelés, des charges et des volumes d'eau toujours métriques, annonces vocales comprises, sur un appareil réglé aux États-Unis comme ailleurs.

Cet ADR garde ce que l'épic a décidé, ce qui reste métrique exprès, et ce que seul un appareil peut confirmer : rien de tout cela n'a été vu sur un iPhone ou une montre réglés sur une région qui compte en miles.

## Décisions

### D1 : Le système d'unités suit la région, sans réglage dans l'app (#1669)

`UnitSystem` (`FouleeDomain/Sources/Shared/UnitSystem.swift`) a trois valeurs, lues de `Locale.measurementSystem`. La table est écrite une seule fois :

| Système | Distance, allure, vitesse | Dénivelé | Charge | Eau |
|---|---|---|---|---|
| `metric` | km, /km, km/h | m | kg | ml, L |
| `us` | mi, /mi, mph | ft | lb | fl oz (once liquide américaine) |
| `uk` | mi, /mi, mph | ft | kg | ml, L |

- La ligne du Royaume-Uni est un choix : routes en miles et collines en pieds, salles et bouteilles en kilos et en litres. Elle se change en une ligne.
- `UnitSystem.current` lit `Locale.app`, la région de l'appareil dans la langue des écrans. Le réglage « Système de mesure » d'iOS est respecté : `Locale.current` le porte, `Locale.Components(locale:)` le garde, donc `Locale.app` aussi. Un test l'épingle avec `en_US@measure=metric` et `fr_FR@measure=ussystem`.
- Il n'y a pas de réglage d'unités dans Foulée. C'est une décision ouverte, laissée au propriétaire.
- Un assistant qui prend une `locale` en déduit le système ; les autres lisent `current`. Les tests passent toujours un système ou une locale explicite.
- Les constantes : 1 mi = 1 609,344 m, 1 ft = 0,3048 m, 1 lb = 0,45359237 kg, 1 fl oz = 29,5735295625 ml.

### D2 : Ce qui est stocké ou échangé reste métrique et garde son nom

`distanceKm`, `distanceMeters`, `waterML`, `loadKilograms`, les clés de préférences (`preferences.hydrationGoalML`, `preferences.hydrationGlassML`, `preferences.announcesKilometres`), les métadonnées HealthKit, `WatchSyncPayload`, `SessionSnapshot` et les messages Garmin ne changent ni de nom ni d'échelle. Seul le texte affiché ou dit est converti, au moment où il est écrit, dans le processus qui l'affiche : les widgets, la Live Activity et la montre reçoivent des nombres, jamais un texte déjà formaté pour ces grandeurs.

### D3 : Un formateur par grandeur, le chiffre et son unité ensemble (#1669, #1670, #1671)

- Chaque grandeur a une forme écrite et une forme dite, dans `UnitFormatting.swift`, `SessionFormatting.swift` et `StrengthLoad.swift`. Un écran qui écrit l'unité dans un libellé demande le chiffre nu (`distanceValue`, `paceFigure`, `speedValue`, `elevationCount`, `volumeValue`) et le symbole du système. Plus aucun suffixe n'est retiré d'une chaîne formatée.
- La distance garde le même nombre de décimales en miles qu'en kilomètres ; l'allure est convertie puis arrondie une seule fois ; les livres sont arrondies à la demi-livre ; les onces sont entières.
- Les seuils qui décident d'un texte restent métriques (une allure sous 50 m n'est pas dite, un fait marquant compare des kilomètres) ; seuls les chiffres écrits sont convertis. Les gains d'allure d'un fait marquant sont comptés en secondes par mile là où l'allure l'est.
- Les clés de catalogue qui portaient une unité en dur (« %@ km », « allure /km », « Vitesse · km/h », « kg visés », « %@ L »…) prennent le symbole ou le texte formaté en argument.
- Le graphique de distance de l'iPhone trace les valeurs converties (`MetricID.plotted`), échelle et ligne d'objectif comprises, pour que les graduations tombent sur des nombres ronds de l'unité.

### D4 : Une portion vaut un kilomètre ou un mile, recalculée depuis le parcours (#1672)

- `SplitRecorder` coupe tous les 1 000 m ou tous les 1 609,344 m selon le système de l'appareil qui enregistre. Une portion porte le système dans lequel elle a été coupée (`KilometreSplit.units`) : son titre, son annonce, ses parts et le dernier bout s'écrivent dedans.
- Rien d'une portion n'est stocké. `KilometreSplit` n'est pas `Codable`, n'est écrit ni dans le détail de séance, ni dans les métadonnées HealthKit, ni dans le journal, et n'est pas envoyé par WatchConnectivity. Le détail et les cartes recoupent le parcours stocké à chaque lecture : une ancienne sortie se relit en miles dans une région qui compte en miles. Aucune donnée stockée n'est lue autrement ni réécrite.
- L'iPhone et la montre coupent chacun avec leur région. L'écran miroir de l'iPhone n'affiche pas de portion. Les deux ne diffèrent que si la montre et l'iPhone sont réglés sur des systèmes différents.
- Le réglage s'appelle « Annoncer les kilomètres et les étapes » ou « Annoncer les miles et les étapes » ; sa clé stockée garde son nom.

### D5 : Une valeur saisie se relit exactement comme elle a été saisie (#1673)

- L'eau saisie en onces est stockée au millilitre le plus proche, une charge saisie en livres en kilogrammes exacts. Les deux se relisent comme saisies : c'est testé pour chaque once entière jusqu'à 400, chaque demi-livre jusqu'à 1 100 lb et chaque pas de chaque échelle.
- Les pas sont ronds dans l'unité affichée. Objectif d'eau : 200 ml de 1 à 4 L, ou 8 fl oz de 40 à 128. Verre : 50 ml de 50 à 500 ml, plus 330 ml, la canette (#1731), ou 2 fl oz de 4 à 16 (le maximum stocké de 500 ml borne le verre à 16 fl oz). Charges : les pas de l'équipement en kilos, ou 5 lb pour une barre, une machine, une poulie et un kettlebell, 2,5 lb pour les haltères et le reste, 1 lb pour un poids à vide ; la couronne de la montre propose 1, 2,5, 5 et 10 lb. Une barre vaut 45 lb par défaut, 20 kg ailleurs.
- Les plages en onces et en livres tiennent dans les plages stockées (1 100 lb font 499 kg).
- Une charge saisie d'abord en kilos rejoint la grille des livres au premier appui (20 kg se lit « 44 lb », puis « 50 lb »).

### D6 : Ce qui reste métrique, exprès

- Les objectifs d'intervalles (« 400 m », « 1 km ») : un plan se garde tel qu'il a été saisi, et « 1 km » n'est pas « 1 mi ».
- La longueur d'un bassin (« 25 m », « 50 m », « 25 yd », une longueur libre en mètres) et la distance d'une nage, en mètres : un bassin se mesure ainsi.
- L'allure de nage aux 100 m, dans toutes les régions : elle suit le bassin, pas la région.
- Les anciens assistants nommés d'après leur unité (`kmValue`, `litres`) rendent le chiffre métrique ; les écrans demandent `distanceValue` et `volumeValue`.

### D7 : La semaine reste du lundi au dimanche

Elle porte les statistiques, la série et le Bilan. Le premier jour de la semaine pour un utilisateur américain est une décision ouverte, laissée au propriétaire.

### D8 : Garmin suit les réglages de la montre (#1674)

L'app Connect IQ lit `System.getDeviceSettings()` : la distance, l'allure et le dénivelé suivent chacun leur réglage sur la montre, l'alerte de portion tombe au mile, un bassin libre se choisit au yard. Connect IQ n'a pas de réglage de volume : l'eau reste en millilitres. Rien de ce qui est échangé avec l'iPhone ne change ([format des messages](https://github.com/getfoulee/garmin/blob/main/contract/messages.md)). La fiche du store dit que l'app iPhone est en anglais et en français.

### D9 : Les catalogues sont vérifiés par Lint (#1668)

`tools/check_string_catalogs.py` fait échouer Lint, et `tools/check_build.sh`, quand une clé d'un `Localizable.xcstrings` ou d'un `AppShortcuts.xcstrings` n'a pas de valeur anglaise à l'état « translated », sauf `shouldTranslate: false` (un chiffre, une unité, un nom). Ce qu'il ne voit pas : un texte du code jamais extrait dans un catalogue.

### D10 : Des phrases entières, et une voix de la langue de l'app (#1675)

- Aucune phrase n'est assemblée d'un chiffre et d'un libellé mis en minuscules : le message d'une image partagée est bâti sur le nom du sport dans une phrase (« Ma marche avec Foulée. », "My ride with Foulée."), la part d'une portion est une phrase du catalogue, et VoiceOver entend ses mètres en toutes lettres. Le message français change avec cela (« Ma séance de marche » devient « Ma marche ») : décision ouverte.
- Les deux phrases Siri qui nomment un sport n'ont plus d'article en anglais ("Start ${activity} with Foulée"), pour ne plus dire « a elliptical session ».
- Une annonce est dite par une voix de la langue de l'app (`SpokenVoice`) : celle de la locale, puis une voix de la même langue (la région préférée de la personne, puis la région habituelle de la langue), et la voix par défaut du système seulement quand l'appareil n'en a aucune. L'anglais dans une région française (« en-FR ») n'est plus lu par la voix française.
- L'anglais des écrans a été relu : « Recap » pour le Bilan partout, « outing » pour une sortie, « in progress », « Calculating… ».

### D11 : Le lien du Bilan partagé reste français tant que le site n'a pas sa page anglaise (#1676)

Le message partagé du Bilan se termine par `https://getfoulee.app/bilan`, un lien universel. Le site a des pages anglaises sous `/en/…`, mais pas `/en/bilan`, et son fichier `apple-app-site-association` ne déclare que `/ouvrir`, `/bilan` et `/hydratation`. Envoyer `/en/bilan` aujourd'hui mènerait à une page absente. L'app reconnaît donc déjà `/en/bilan` quand un tel lien l'ouvre, et continue d'envoyer `/bilan`. Le reste se fait dans le dépôt du site : créer la page, déclarer le chemin, puis changer une ligne de `AppLinks.swift`.

### D12 : Les captures et les instantanés en anglais (#1676)

- `tools/capture_screenshots.sh --language en` lance l'app avec `-AppleLocale en_US` : les captures anglaises sont dans la région des États-Unis, donc en miles, en livres et en onces. `--pseudo` double chaque texte pour voir ce qu'une traduction plus longue tronque.
- Les instantanés restent en `fr_FR`. Deux images `en_US` montrent les chiffres qu'un widget écrit avec une unité, sur la ligne de l'écran verrouillé : la distance de « Statistique » (« 2.6 mi ») et l'eau de « Hydratation » (« 30 / 68 fl oz »). Les formats qui portent une phrase n'en ont pas : les images sont dessinées dans l'app hôte des tests, qui n'a pas le catalogue anglais des widgets, et une phrase y resterait française à côté de chiffres américains. Ces deux vues prennent pour cela une `locale`, celle de l'app par défaut. La Live Activity n'a pas d'image `en_US` : ses textes viennent de `SessionActivityState`, qui lit `Locale.app` sans paramètre.
- Les captures anglaises du 25/12 (iPhone 17 Pro Max, Apple Watch Series 11 46 mm) ont été regardées une à une : miles, pieds, onces, degrés Fahrenheit et heures sur 12 h partout où un chiffre a une unité. Un seul texte restait français, le repère « Position » de la carte d'une séance en cours, corrigé. La marche de capture en pseudo-langue échoue sur l'iPhone (« Hydration screen never appeared ») : elle cherche des libellés exacts, que le doublement change.

## Ce qui a été demandé et qui n'est pas fait

- Un réglage manuel des unités, le premier jour de la semaine, le dénivelé en pieds au Royaume-Uni : décisions du propriétaire, listées dans un commentaire de #1667.
- L'allure de nage aux 100 yards, citée par #1669 : écartée par D6.
- La page anglaise du Bilan sur le site (D11).

## Ce que seul un appareil peut confirmer

Rien n'a été vu sur un iPhone ou une montre réglés sur une région qui compte en miles. Les captures anglaises (D12) montrent les écrans du parcours de capture, pas une sortie réelle.

### iPhone

- Les libellés plus longs de l'écran de séance (« Allure moyenne · min/mi »), les cellules étendues de la Live Activity (« allure /mi »), le widget Statistique sur l'écran verrouillé, les phrases des faits marquants en anglais (#1684).
- Le graphique de distance en miles : ses graduations et sa ligne d'objectif (#1686).
- La section « Miles » du détail, les marques au mile de la carte et de l'image partagée (#1688).
- Le curseur de l'objectif d'eau et le pas du verre en onces, l'éditeur de salle en livres, « 30 / 68 fl oz » dans les petits widgets (#1690).
- Les textes anglais relus, là où ils sont plus longs (« Elevation gain », « Your challenge will be waiting in the Workout app on your watch at the time you chose. ») (#1691).
- Les deux phrases Siri sans article, dites à Siri (#1691).
- Un appareil dont le système de mesure est changé dans les réglages d'iOS : testé par des identifiants de locale et des arguments de lancement sur macOS, pas sur un iPhone (#1684).

### Montre

- La troncature sur une 40 mm : « allure moy. /mi » et « mi de course » sous les chiffres du haut, « mph moy. » à vélo, « ft de descente » à ski, « mi » à côté de l'horloge (#1686). Aucun test ne mesure une largeur sur la montre.
- L'alerte au mile, l'annonce dans les écouteurs (« Mile 2 en … », « dont 0,3 mile de course à … par mile »), la liste « mi 3 · 09:11 » de l'écran de fin (#1688).
- La saisie d'une série en livres : la couronne, « Par crans de », « À vide », « Disques ajoutés », « Total ». Avec un poids à vide saisi en kilos, « Total » peut différer d'une demi-livre de la somme des deux lignes, chacune étant arrondie (#1690).
- Une annonce en anglais sur un appareil en région française : la voix choisie, et le temps que prend la liste des voix avant une ligne (#1691).

### Garmin

- Rien n'a tourné sur une montre ni dans le simulateur : l'accueil, la séance, le résumé, l'alerte au mile, le choix d'un bassin au yard, et la tenue de « D+ 1234 ft · D- 1234 ft » sur les plus petits écrans ronds (#1678).

## Conséquences

- Un nouveau chiffre avec une unité passe par un formateur de `FouleeDomain` et prend un `UnitSystem` ; un écran n'écrit jamais « km », « kg » ou « L » à la main. Chercher `units: .metric` donne les endroits qui restent métriques exprès (D6).
- Une nouvelle valeur saisie a une échelle par unité, des pas ronds dans chacune, et un test d'aller-retour.
- Un nouveau texte a sa valeur anglaise à l'état « translated », ou Lint échoue.
- Un nouveau champ stocké ou échangé est métrique et nommé d'après son unité.
- La fiche Connect IQ Store est à recoller au prochain envoi (#1678). `docs/privacy.md` et `docs/faq-garmin.md` n'ont pas changé.
