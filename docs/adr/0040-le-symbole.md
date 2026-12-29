# ADR 0040 : Le symbole : une chaussure, une vague, un soleil

- **Statut** : acceptée (2026-12)
- **Issues** : [#1550](https://github.com/getfoulee/foulee/issues/1550)
- **Remplace** : ADR 0038 D9, « L'icône de l'app ne change pas, et il n'y a pas de logo en plus »
- **Complète** : ADR 0038 (les cinq couleurs et DM Sans)
- **Maquettes** : kit local `Foulee-Collection.zip`, hors Git (symbole, signature, six déclinaisons de l'icône, accueil clair et sombre)

## Contexte

La refonte de décembre (ADR 0038) a donné à l'iPhone ses couleurs et sa police, mais l'icône était restée celle d'avant : un marcheur blanc, symbole du système, sur un dégradé violet que l'app n'utilise plus. Elle disait « marche » pour une app de dix-huit sports. L'app n'avait pas de logo : l'accueil des premiers pas montrait une étincelle sur une carte Encre.

Le propriétaire a fourni le 24/12/2026 un symbole, « Élan II », et ses déclinaisons.

## Décisions

### D1 : Un symbole en trois formes

- Une chaussure de course (Piste), une vague dessous (Lilas), un soleil dessus (Soleil). Trois aplats, sans dégradé ni contour.
- Son tracé est écrit une seule fois, dans `tools/generate_app_icon.swift`. Le script produit l'icône et les images vectorielles de l'app ; les fichiers produits sont versionnés pour qu'un build n'ait pas à le lancer.

### D2 : L'icône : le symbole sur Encre

- iPhone et Apple Watch ont la même icône : le symbole centré sur un carré Encre plein, 1024 × 1024, sans canal alpha. Le système arrondit les coins ; la montre découpe un cercle dont le symbole ne sort pas.
- Pas de variante sombre ni teintée : l'icône est déjà sombre, et iOS teinte lui-même.
- Les cinq autres déclinaisons du kit (Ivoire, Calanque, Lavande, Piste, Soleil) ne remplacent pas l'icône : elles se choisissent (D5).

### D3 : Dans l'app : la signature de l'accueil, la carte des premiers pas

- Accueil : le symbole et « Foulée » en DM Sans Bold, au-dessus de la date, à gauche de la météo et des Réglages. C'est un décor : VoiceOver lit toujours « Aujourd'hui » et la date comme titre de l'écran.
- Sur le fond de l'écran, le symbole a deux jeux de couleurs, portés par le catalogue d'images : en clair le soleil et la vague sont foncés pour se détacher d'Ivoire (`#FFAD1F`, `#805CCE`) ; en sombre ce sont Soleil et Lilas.
- Premiers pas : le symbole sur la carte Encre, aux couleurs de l'icône quelle que soit l'apparence. La carte n'est plus penchée.
- Deux composants, `BrandMark` et `BrandSignature` (`Foulee/DesignSystem/Components/BrandMark.swift`), visibles dans la galerie. Aucun écran ne charge l'image lui-même.
- La montre ne montre pas le symbole dans ses écrans (ADR 0038 D8) : seule son icône change.

### D4 : Garmin suit l'icône

- [`tools/render_icons.py`](https://github.com/getfoulee/garmin/blob/main/tools/render_icons.py), dans `getfoulee/garmin`, part toujours de l'icône de l'iPhone : icônes de lancement des 73 montres, icônes du store, image d'en-tête.
- L'icône des écrans à 64 couleurs n'est plus un motif blanc sur une couleur : chaque aplat prend la couleur la plus proche de la palette, sans tramage. Encre n'y a pas de voisin (le plus proche est un bleu marine) : le fond est noir.

### D5 : L'icône se choisit dans les Réglages (#1663)

- Réglages → Affichage → « Icône » propose les six déclinaisons du kit : Encre, Ivoire, Calanque, Lavande, Piste, Soleil. Celle en service est entourée et cochée ; VoiceOver lit son nom et son état.
- Encre reste l'icône livrée, celle de la fiche du store et celle de la montre : watchOS n'a pas d'icône alternative, et le pied de la section le dit.
- Les six icônes sortent du même tracé, dans `tools/generate_app_icon.swift` : cinq jeux `AppIcon-<Nom>` dans le catalogue de l'iPhone, et un aperçu vectoriel `AppIconPreview<Nom>` par icône pour l'écran de choix. La cible iPhone les embarque toutes (`ASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS`).
- Le choix n'est pas une préférence de Foulée : iOS le garde (`UIApplication.alternateIconName`) et l'app le relit. Il ne passe donc ni par iCloud ni par la montre, et une réinstallation revient à Encre.
- Le changement passe par `AppIconClient`, injectable. iOS affiche sa propre confirmation ; s'il refuse, la coche ne bouge pas.
- Un test vérifie que chaque icône proposée a son aperçu et qu'elle est déclarée dans l'`Info.plist` du bundle.

## Conséquences

- Changer le symbole ou une de ses couleurs : modifier `tools/generate_app_icon.swift`, le relancer, versionner, puis recopier l'icône dans `getfoulee/garmin` et y relancer `tools/render_icons.py`.
- L'image d'en-tête du store Garmin garde les couleurs de la carte du site : elle changera avec lui.
- Restent à l'ancienne icône, hors de ce dépôt ou hors périmètre : le site (`getfoulee/web`), la fiche et les captures de l'App Store, l'aperçu vidéo (`appstore-preview/`).
- Rien n'a été vérifié sur un appareil : l'icône sur l'écran d'accueil de l'iPhone et dans la grille de la montre, la signature aux tailles de texte d'accessibilité, le changement d'icône et le retour à Encre.
- Ajouter une icône : une ligne dans `IconTheme.all` du script, un cas dans `AppIconTheme`, son nom traduit.
