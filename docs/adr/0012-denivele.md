# ADR 0012 — Un dénivelé juste, montée et descente séparées

- **Statut** : acceptée (2026-10)
- **Issues** : [#562](https://github.com/getfoulee/foulee/issues/562), [#563](https://github.com/getfoulee/foulee/issues/563), [#564](https://github.com/getfoulee/foulee/issues/564), [#565](https://github.com/getfoulee/foulee/issues/565), [#566](https://github.com/getfoulee/foulee/issues/566), [#567](https://github.com/getfoulee/foulee/issues/567)

## Contexte

Une sortie affichait 615 m de dénivelé, bien plus que le terrain. `ElevationAccumulator` ajoutait chaque hausse entre deux lectures du baromètre, environ une par seconde. Le baromètre oscille de quelques dizaines de centimètres en permanence : chaque oscillation vers le haut comptait, et une heure de marche montait de plusieurs centaines de mètres, en côte comme sur le plat. La descente n'était mesurée nulle part.

## Décisions

### D1 — Un seuil de 3 m

Un écart ne compte qu'une fois l'altitude éloignée de **3 m** du dernier point retenu, vers le haut comme vers le bas ; il compte alors en entier, et ce point devient le nouveau repère. C'est la méthode des montres de sport : le bruit du baromètre reste sous le seuil, une vraie côte le franchit. Une pente régulière ne perd que ses derniers mètres, moins de 3 m par sortie. Une dérive lente de la pression (la météo) peut encore franchir le seuil sur une très longue sortie : c'est le prix d'un baromètre sans GPS d'altitude.

**Mise à jour (#1287)** : au poignet, une boucle de 55 m a affiché 127 m de D+ et 191 m de D−. Deux erreurs : les lectures brutes oscillent d'un à deux mètres (bras, vent, foulée) et chaque oscillation qui touchait le seuil comptait en entier, dans les deux sens ; et le baromètre a dérivé de 64 m pendant la sortie, compté comme descente. Désormais :

- l'altitude relative passe d'abord par un **lissage** (moyenne exponentielle sur 15 s, à l'heure des lectures) ; le seuil reste à 3 m, bien au-dessus de ce qu'il reste du bruit ;
- un changement de sens compte au seuil, puis chaque mètre dans le même sens compte jusqu'au demi-tour suivant : une côte n'est plus arrondie à 3 m près ;
- là où l'appareil la donne, l'**altitude absolue** d'Apple, corrigée par le GPS, tire lentement l'altitude relative vers elle (constante de 2 min, plus lente si sa précision est moins bonne, ignorée au-delà de 30 m) : elle corrige la dérive sans jamais compter elle-même. Sa première lecture, et tout saut de plus de 25 m (un nouveau point GPS), déplacent le repère sans rien compter. Sans altitude absolue, seul le lissage s'applique et la dérive reste.

### D2 — D+ et D− séparés, jamais additionnés

`Elevation` porte la montée et la descente, mesurées de la même façon et gardées à part. L'iPhone les cumule sur les segments d'une séance, pauses comprises ; la montre donne à chaque portion sa part des deux (`ClimbTrail`) ; la montre Garmin envoie `totalAscent` et `totalDescent`, qu'elle mesure elle-même.

### D3 — Les clés standard de Santé

La montée sous `HKMetadataKeyElevationAscended`, la descente sous `HKMetadataKeyElevationDescended`, que d'autres apps lisent aussi. Moins d'un mètre n'est pas écrit : une clé absente se lit « non mesuré », 0 m se lirait « sortie plate ».

### D4 — Affichées côte à côte, le reste sur la montée

La fiche montre « D+ » et « D− », les lignes du Bilan « ↑ 120 m · ↓ 115 m », la séance en cours et les écrans de fin les deux. Le Bilan, les records et les repères de séance (ADR 0010) restent sur la montée : c'est l'effort, la descente n'en est qu'une partie.

## Conséquences

- Les sorties déjà enregistrées gardent la valeur écrite à l'époque : Santé ne laisse pas modifier une séance.
- Le seuil n'est pas encore éprouvé au poignet (#191) ; il se règle dans `ElevationAccumulator.threshold`.
