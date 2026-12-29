# Politique de confidentialité — Foulée

_Dernière mise à jour : 25 décembre 2026_

Foulée est une application **locale**. Elle t'aide à enchaîner les jours
d'affilée, quel que soit le sport, à partir de tes données d'activité. **Aucune
donnée n'est envoyée vers un serveur qui nous appartiendrait, et il n'y a aucun
compte à créer.** Tout reste sur tes appareils : ton iPhone, ton Apple Watch, et ta
montre Garmin si tu y installes l'app Connect IQ de Foulée. Seuls tes réglages
et tes fusions de séances passent aussi par **ton iCloud**, chez Apple, pour
suivre tes autres iPhone (voir « iCloud »).

## Données de santé (HealthKit)

Avec ton autorisation, Foulée **lit** depuis l'app Santé : tes pas, ta distance
(à pied, à vélo, à la nage et sur les pistes), tes minutes d'exercice, tes calories actives, ta fréquence
cardiaque, l'eau que tu as bue, ton poids, tes séances et leur parcours. Pendant une sortie
à vélo sur l'Apple Watch, elle enregistre aussi la vitesse, la cadence et la
puissance qu'envoie un capteur Bluetooth, si tu en as un ; pendant une séance
en piscine, tes longueurs et tes mouvements de bras. Ces données servent uniquement à
afficher tes statistiques et tes séances dans l'app, et à compter tes jours d'affilée. Ton
poids sert seulement à estimer les calories d'une séance lancée sur l'iPhone ; sans
lui, l'estimation suppose 70 kg.
Pendant une sortie lancée sur l'iPhone, si tu as jumelé une ceinture, un brassard ou
des écouteurs qui mesurent ta fréquence cardiaque, iOS l'enregistre dans Santé et Foulée
la lit pour l'afficher en direct.
L'écran Hydratation affiche aussi chaque verre du jour avec le nom de l'app qui
l'a enregistré dans Santé.

Foulée **écrit** aussi dans l'app Santé, si tu le souhaites : tes séances
(avec leur parcours quand ce sont des sorties enregistrées sur
l'Apple Watch ou l'iPhone) et l'eau que tu enregistres dans le suivi d'hydratation.
Pendant une séance lancée sur l'**Apple Watch**, la montre y écrit aussi les
mesures prises pendant la séance, selon le sport : fréquence cardiaque,
calories actives, pas, distance (à pied, à vélo, à la nage ou sur les
pistes), et, pour le vélo, la vitesse, la cadence et la puissance d'un
capteur Bluetooth ; pour la nage, tes mouvements de bras. Une séance lancée
sur l'iPhone n'écrit que la séance elle-même et son parcours, pour ne pas compter deux fois
tes pas et ta distance.
Quand tu **annules un verre**, Foulée supprime de Santé l'enregistrement
qu'elle vient d'écrire, et seulement celui-là : Santé ne permet pas à une app
de supprimer les données écrites par une autre.
De même, « Supprimer la séance » dans le détail d'une séance n'existe que
pour une séance que Foulée a écrite, sur l'iPhone ou l'Apple Watch : la
séance elle-même part de Santé et des écrans de Foulée, avec les mesures que
Foulée a écrites pendant (pas, distance, calories, fréquence cardiaque). iOS te
demande alors l'autorisation pour ces mesures ; si tu refuses, seule la séance
part. Les mesures que Santé attribue à ta montre elle-même restent dans Santé :
Foulée n'a pas le droit de les retirer. Une séance annulée sur la montre avant d'être enregistrée n'est
jamais écrite dans Santé.

Quand tu **partages une séance** ou ton Bilan, Foulée dessine l'image sur
ton iPhone et ne l'envoie qu'à qui tu choisis dans la feuille de partage
d'iOS. L'image d'une séance porte son sport, son jour, deux ou trois
chiffres et son parcours sur la carte d'Apple Plans, comme dans le
détail de la séance : on y voit où elle a eu lieu, départ et arrivée
compris. Pour dessiner cette carte, ton iPhone demande à Apple Plans les
tuiles du quartier parcouru, comme pour toute carte de l'app.

Tu choisis ce que l'image montre, dans Réglages › Affichage › « Parcours
partagé » : la carte complète ; la carte sans les 200 premiers et derniers
mètres, ni aucun passage à moins de 200 m, à vol d'oiseau, du départ ou de
l'arrivée (pour ne pas montrer d'où tu pars, ton domicile par exemple, même
si tu repasses devant) ; ou le parcours seul, sans carte (« Parcours seul »),
et la carte n'est alors pas proposée au moment de partager. Au moment de partager, tu peux aussi mettre une
photo en fond : tu la choisis dans le sélecteur d'iOS, Foulée ne demande
aucun accès à tes photos, ne voit que celle-là et ne la garde pas.

Ces données de santé **ne quittent jamais tes appareils** : elles ne sont
transmises à aucun tiers. Elles vivent dans l'app Santé d'Apple, que tu
contrôles entièrement ; Foulée en garde seulement les copies dont ses écrans
ont besoin, sur tes appareils : la copie des widgets, les sorties Garmin en
attente avec leur parcours, le détail des séances (séries, intervalles) et,
pendant une sortie, la sortie en cours et son parcours. Les trois dernières
sont décrites plus bas.

La **copie des widgets** est ce que l'app range dans son groupe d'apps, sur
ton iPhone, pour que ses widgets l'affichent même écran verrouillé : les
chiffres du jour (pas, minutes, distance, calories actives, eau) et l'heure
de leur relevé, tes jours
d'affilée et les dates de ta pause en cours, tes objectifs et tes réglages d'hydratation, ton choix marche /
course, ton créneau de sortie, le sport que « Démarrer » lance et la dernière
météo affichée (température et ciel, avec son heure, sans ta position). Elle ne quitte pas
ton iPhone ; supprimer Foulée l'efface.

Les sorties Garmin en attente et le détail des séances sont des fichiers de
l'app, chiffrés par iOS jusqu'au premier déverrouillage après un redémarrage,
comme le reste de ses données. Ils font partie de la sauvegarde de ton iPhone,
pour qu'un nouvel iPhone les retrouve.

### Défis programmés

Quand tu programmes un défi depuis Réglages › Ta montre, Foulée demande, la première fois,
l'autorisation de programmer des entraînements. Elle confie alors à **WorkoutKit**,
sur ton iPhone, le sport, la durée et l'heure du défi, pour qu'il apparaisse dans
l'app Exercice de ton Apple Watch. Rien d'autre n'est transmis, et rien ne
quitte tes appareils. Tu peux supprimer un défi à venir au même endroit.

## Montres Garmin

Si tu portes une montre Garmin, tes données arrivent dans Foulée **par l'app
Santé**, comme toutes les autres : c'est Garmin Connect qui les y écrit, et
Foulée les lit sur ton appareil, sans faire de différence de source.

Foulée **ne communique jamais avec les serveurs Garmin** : aucune connexion à
un compte Garmin, aucune API Garmin, aucun échange avec un serveur — ni le
nôtre, ni celui de Garmin. La promesse reste inchangée — tes données de santé
**ne quittent jamais tes appareils**.

### L'app Foulée pour montre Garmin (Connect IQ)

Foulée propose aussi une petite app à installer **sur la montre elle-même**,
depuis le Connect IQ Store. Elle est facultative : sans elle, tout continue de
fonctionner par l'app Santé, comme décrit ci-dessus.

**Ce qu'elle lit sur la montre** — uniquement les compteurs du jour que la
montre tient déjà (`ActivityMonitor`) : tes pas, ta distance, tes minutes
actives, tes minutes actives intenses et tes calories. En dehors d'une
séance, pas de GPS, pas de fréquence cardiaque, aucun capteur allumé pour
l'occasion.

**Pendant une séance que tu lances sur la montre** — la montre enregistre
elle-même l'activité, avec son propre enregistreur, comme ses apps de sport :
le sport choisi, durée, distance, **position GPS** et **fréquence cardiaque**.
Le capteur cardiaque n'est allumé que de « Démarrer » à « Enregistrer » ou
« Supprimer », et le GPS seulement pour un sport en extérieur (marche, course,
randonnée, trail). La montre note aussi le sport de Foulée dans le fichier de
l'activité, pour Garmin Connect. Une séance enregistrée part dans **Garmin Connect** comme
n'importe quelle activité de ta montre, et Garmin Connect l'écrit dans Santé ;
une séance supprimée ne laisse aucune trace. L'app Foulée de la montre ne garde
de la position que le parcours de la séance, allégé, pour ton iPhone (ci-dessous) :
il ne reste sur la montre que le temps que l'iPhone le reçoive.

**Pendant la séance**, quand ton iPhone est à portée, elle lui envoie aussi
toutes les dix secondes, ainsi qu'à la pause, à la reprise et à la fin, où en
est la séance : le sport, heure du relevé, durée, distance, pas,
**fréquence cardiaque du moment**, en pause ou non, terminée ou non. L'iPhone
l'affiche sur son écran de séance en cours et ne la garde pas une fois la
séance finie. Seul l'état « terminée » attend que l'iPhone l'ait reçu, pour
que son écran ne reste pas ouvert.

**Ce qu'elle envoie** — un instantané de ces **cinq valeurs**, plus l'heure de
la mesure, l'heure de début de ta journée sur la montre (pour compter les
valeurs sur le bon jour quand montre et téléphone ne sont pas dans le même
fuseau horaire), le type de message, le numéro de version du format et un
numéro d'envoi qui permet à l'iPhone d'ignorer un instantané qu'il a déjà
reçu. Le tout part **directement
vers ton iPhone par Bluetooth**, au plus une fois toutes les cinq minutes, et
**seulement si ces valeurs ont changé** depuis le dernier envoi. Quand le
téléphone n'est pas à portée, la montre n'envoie rien et attend simplement le
prochain passage.

**À la fin d'une séance enregistrée**, elle envoie aussi son résumé : le
sport, heure de début et de fin, durée, distance, montée et descente, pas et **le parcours de la
séance**, réduit à 64 points au plus. Il sert à l'iPhone à afficher la sortie
et sa carte en attendant que Garmin Connect l'écrive dans Santé, qui la reçoit
sans parcours. Le résumé attend sur la montre que l'iPhone l'ait reçu (avec les
fins de séance et les verres, les trente-deux derniers messages au plus) ; la
fréquence cardiaque n'en fait pas partie. L'iPhone garde le parcours avec la
séance en attente, et l'oublie avec elle.

**Quand tu touches « J'ai bu »** dans le menu de la montre, elle envoie le
verre : son heure, sa quantité et un identifiant. La montre ne peut pas
écrire dans Santé : c'est l'iPhone qui l'y écrit, avec cet identifiant, pour
qu'un verre reçu deux fois ne compte qu'une fois.

**Sur ton cadran**, si tu y ajoutes la complication « Foulée : jours d'affilée »,
la montre affiche tes jours d'affilée. La complication est publique, comme celles de la
montre : tout cadran installé peut la lire. Elle ne quitte pas la montre.

**Ce qu'elle reçoit** — de ton iPhone, et par le même lien Bluetooth : tes
jours d'affilée, tes objectifs de pas et de minutes, ton choix marche / course et tes
réglages d'hydratation (activée ou non, objectif, taille d'un verre). C'est ce
que l'Apple Watch reçoit déjà. Pendant une séance, si tu touches « Arrêter la
séance » sur l'iPhone, la montre reçoit aussi l'ordre de l'enregistrer. La montre garde le dernier état reçu pour
l'afficher hors de portée du téléphone.

**Ce qu'elle n'envoie pas** — rien ne part vers les serveurs de Garmin, ni vers
les nôtres (nous n'en avons pas). Il n'y a aucun compte à créer dans cette app,
aucun réglage, et rien n'est enregistré ailleurs que sur la montre et sur ton
iPhone.

Une fois arrivées sur l'iPhone, ces valeurs suivent exactement le même chemin
que les autres : elles servent à afficher tes statistiques et à calculer ta
série, et restent sur ton appareil.

**Elle ne sert à rien sans l'app iPhone.** Installée seule, elle se contente
d'afficher tes compteurs du jour sur la montre.

## Capteur de foulée

Si tu choisis un capteur de foulée dans Réglages › Ta montre › Capteurs, ton iPhone s'y
connecte **en Bluetooth**, directement, pendant tes marches et tes courses. Foulée y lit
ta vitesse, ta cadence et ta puissance pour les afficher ; elles ne sont ni enregistrées
ni envoyées. Foulée ne garde que le nom du capteur et son identifiant sur cet iPhone,
jusqu'à ce que tu touches « Oublier ». Sans capteur choisi, elle n'en cherche aucun.

## Localisation

Avec ton autorisation (« lorsque l'app est active »), Foulée utilise ta
position pour deux usages, et jamais en dehors. Elle ne la demande pas à
l'installation, mais au premier départ d'une sortie qui trace un parcours :

- afficher la **météo** à ton endroit, sur l'iPhone ;
- tracer le **parcours** de ta sortie sur une carte, sur l'iPhone ou sur
  l'Apple Watch — **pendant la sortie seulement**. Sur la montre, la position
  n'est demandée qu'au démarrage d'une sortie et n'est plus lue une fois la
  sortie terminée. Il en va de même sur une **montre Garmin** : le GPS n'y
  est allumé que pendant une séance, et le parcours reste dans l'activité
  enregistrée par la montre (voir « Montres Garmin »).
  Pendant une sortie lancée sur la montre, son parcours est aussi envoyé à
  **ton iPhone**, directement entre tes deux appareils, pour l'afficher sur la
  carte de la séance.
  À l'inverse, pendant une sortie lancée sur l'iPhone, son parcours et ses
  chiffres (durée, pas, distance, calories) sont envoyés à **ton Apple Watch**,
  directement entre tes deux appareils, pour l'afficher au poignet.

Pour la météo, ta position **arrondie au centième de degré** (un kilomètre
environ) est transmise à **Apple WeatherKit**, qui
renvoie les conditions locales (voir la
[politique de confidentialité d'Apple](https://www.apple.com/legal/privacy/)).

Le parcours d'une sortie faite avec l'**Apple Watch** ou avec
l'**iPhone** est enregistré **dans
l'app Santé**, avec la séance, comme le fait l'app Forme d'Apple : c'est ce qui
permet de le revoir sur une carte dans Foulée, dans Forme ou dans toute app à
laquelle tu donnes accès à Santé. Il reste sur tes appareils, dans Santé, que
tu contrôles entièrement, et n'est envoyé à personne. Pendant la sortie, la
montre en garde aussi une copie dans un fichier de l'app, sur la montre
seulement, pour retrouver le parcours si l'app s'arrête en cours de route :
ce fichier est effacé quand tu quittes le résumé de la sortie ou que tu en
démarres une autre. Pendant une sortie lancée sur l'iPhone, l'app garde de la
même façon, dans un fichier de l'app sur l'iPhone, ce que la sortie a mesuré
jusque-là (heure de début, sport, durée, distance, dénivelé, pas, pauses et
parcours, et ton poids lu au départ pour estimer les calories), pour le retrouver si l'app s'arrête en cours de route. Ce fichier est
effacé quand la sortie est enregistrée dans Santé, annulée ou abandonnée ; si
Santé refuse la sortie, elle y attend, avec son parcours, jusqu'à ce que Santé
l'ait. Si tu refuses à Foulée d'écrire les parcours dans Santé, la sortie y est
enregistrée sans carte, et son parcours n'est conservé nulle part.

## Mouvement et forme

Foulée utilise le **podomètre** (CoreMotion) pour compter tes pas en direct
pendant ta sortie et, sur l'**Apple Watch**, pour lire ta cadence et ton allure
du moment : elles s'affichent au poignet et aident à reconnaître si tu marches
ou si tu cours. Ces données sont traitées localement, en temps réel.

Avec ton autorisation, Foulée lit aussi la **détection de mouvement** du
système pour reconnaître toute seule si tu marches ou si tu cours :

- sur l'**Apple Watch**, pendant la séance, pour afficher le sport en cours ;
- sur l'**iPhone**, une seule fois **à l'arrêt de la séance**, en relisant
  l'historique de la sortie qui vient de se terminer — rien n'est lu pendant
  que tu marches, et rien ne tourne en arrière-plan.

Dans les deux cas, la lecture sert à enregistrer ta sortie sous le bon sport
dans Santé. Rien n'est transmis, rien n'est conservé en dehors de la séance
elle-même, sauf si tu actives les traces de détection (voir « Diagnostics »).

Pendant une séance, le **baromètre** de l'iPhone et de l'Apple Watch mesure le
dénivelé que tu gravis et celui que tu descends, recalé sur l'altitude que
l'appareil déduit du GPS quand il la connaît. Seuls ces deux totaux sont
gardés : ils sont enregistrés avec la séance dans Santé, comme sa distance.

## Ce que Foulée ne fait pas

- ❌ Aucun compte, aucune inscription, aucune adresse e-mail collectée.
- ❌ Aucun outil d'analyse, aucun traceur tiers, aucune publicité.
- ❌ Aucune vente ni aucun partage de tes données.

## Préférences

Tes réglages (objectif, minutes d'activité, créneau, thème, rappels) sont enregistrés
sur ton appareil, et suivent tes autres iPhone par ton iCloud (voir
« iCloud »).

Foulée ne demande à t'envoyer des notifications qu'**après ta première
séance**, jamais à l'installation.

Le **bilan** des 7 derniers jours et du mois est calculé sur ton iPhone, à partir des
données Santé que Foulée lit déjà. Sa notification est programmée localement :
rien n'est envoyé nulle part pour la produire.

La **notification qui suit une séance** arrivée d'une montre ou d'une autre
app se calcule de la
même façon : ton iPhone compare la séance à celles des six derniers mois, lues
dans Santé, et programme lui-même la notification. Rien ne quitte ton iPhone
pour l'écrire.

Quand tu **fusionnes deux séances**, Foulée retient sur ton iPhone quelles
séances n'en font qu'une, et rien d'autre : Santé n'est pas modifié. La fusion
suit tes autres iPhone par ton iCloud (voir « iCloud »). Séparer les séances
efface ce lien, partout.

Les **séries de renfo** (exercice et son nom, répétitions, charge) et les
**étapes de tes intervalles** que tu notes sur l'Apple Watch passent de ta
montre à ton iPhone, directement, à la fin de la séance. Ton iPhone les
conserve pour le détail de la séance, sans les envoyer ailleurs ni dans le
stockage iCloud de Foulée. La montre les inscrit aussi **dans la séance
enregistrée dans Santé**, parmi ses métadonnées : c'est ce qui permet de les
retrouver sur un nouvel iPhone ou après une réinstallation. Elles suivent
donc la séance : elles passent par la synchronisation iCloud de Santé, toute
app à qui tu ouvres la lecture de tes séances peut les lire, et elles restent
dans Santé si tu supprimes Foulée. « Supprimer la séance » les efface avec
elle ; sur ton iPhone, supprimer Foulée efface sa propre copie.

Tes **salles** (leur nom et le poids à vide de leurs machines) et tes
**routines** restent sur ton iPhone et passent directement à ta montre, sans
iCloud ni serveur. Supprimer Foulée les efface.

## iCloud

Pour qu'un nouvel iPhone, ou une réinstallation, retrouve tes réglages, Foulée
les range aussi dans **ton iCloud**, avec le stockage clé-valeur d'Apple. Ils
sont chez **Apple**, dans ton compte, **jamais chez nous** : nous n'avons pas
de serveur et ne pouvons pas les lire. Seuls tes appareils connectés au même
compte iCloud les reçoivent.

**Ce qui passe par iCloud** :

- tes **réglages** : jours actifs, dates de tes pauses (jamais leur raison,
  que Foulée ne demande pas), créneau, objectifs de pas et de
  minutes, choix marche / course, sports favoris, thème, notifications
  (rappels, bilan, séance), hydratation (activée ou non, objectif, taille d'un
  verre, rappels et leurs horaires), « Parcours partagé », la pause automatique
  du vélo aux arrêts et l'annonce des kilomètres ;
- tes **fusions de séances** : les identifiants des séances de Santé qui n'en
  font qu'une, et l'heure de début de la séance, qui sert à oublier la fusion
  quand elle devient trop ancienne.

**Ce qui n'y passe pas** : tes données de santé — pas, distance, fréquence
cardiaque, eau, séances, parcours — et ta position. Elles restent dans Santé,
qui a sa propre synchronisation iCloud, gérée par Apple et non par Foulée.

**Pour le désactiver** : Réglages iOS → ton nom → iCloud, puis coupe Foulée
dans la liste des apps qui utilisent iCloud. Tes réglages restent alors sur
cet iPhone seulement.

**Pour tout effacer** : Réglages › À propos › « Réinitialiser Foulée » remet chaque
réglage par défaut et défait chaque fusion, sur cet iPhone et, par iCloud, sur
les autres. Rien n'est touché dans Santé.

## Diagnostics

Sur l'iPhone, Foulée reçoit d'iOS (MetricKit) les rapports de ses propres
plantages, gels et lancements trop lents. Elle en garde au plus dix, pas plus
d'un mois, **sur ton iPhone**. Ces rapports décrivent le fonctionnement de
l'app — version, modèle d'appareil, version d'iOS, traces techniques — et ne
contiennent **aucune donnée de santé ni aucune position**.

**Rien ne part tout seul.** Dans Réglages › À propos, « Signaler un problème »
te montre le résumé avant tout envoi :

- « Ouvrir un signalement » ouvre une issue sur GitHub, **publique**, avec le
  résumé (version, appareil, date et type de chaque incident) si tu laisses
  « Joindre le résumé » activé. Tu relis et tu envoies toi-même, depuis ton
  compte GitHub.
- « Partager le rapport complet » ouvre la feuille de partage d'iOS avec le
  résumé et les traces techniques : tu choisis à qui l'envoyer, en privé.

Supprimer l'app efface ces rapports.

**Traces de détection** — une option cachée, destinée aux tests : sept appuis
sur la version, dans Réglages › À propos, l'activent ou la coupent. Tant
qu'elle est active, l'Apple Watch note pendant chaque sortie les relevés de
ses capteurs (podomètre, détection de mouvement, altitude, précision du GPS
sans la position elle-même, pauses et reprises) et envoie la trace à ton
iPhone, directement, à la fin de la sortie. L'iPhone garde **les vingt
dernières, trois mois au plus**, ou jusqu'à ce que tu touches
« Supprimer les traces » au même endroit ; supprimer l'app les efface aussi.
Rien ne part tout seul.

## Manifeste de confidentialité Apple

L'app et ses extensions (widgets, app Watch) embarquent un **manifeste de
confidentialité** (`PrivacyInfo.xcprivacy`), le format standard d'Apple pour
déclarer ce qu'une app fait de tes données. Celui de Foulée déclare :

- **aucun pistage** et aucun domaine de pistage ;
- **aucune donnée collectée** — rien ne quitte ton appareil ;
- un seul accès à une API dite « à raison obligatoire » : les **préférences
  locales** (UserDefaults), utilisées pour tes réglages et partagées entre
  l'app et ses widgets via un groupe d'apps, sur ton appareil.

Le passage de tes réglages par ton iCloud n'est pas une collecte : ils vont
dans ton compte Apple, pas chez nous.

## Tes choix

Tu gardes le contrôle à tout moment via les **Réglages iOS** :

- **Confidentialité et sécurité → Santé → Foulée** pour l'accès aux données de santé ;
- **Confidentialité et sécurité → Service de localisation → Foulée** pour la localisation, sur l'iPhone comme sur l'Apple Watch ;
- **Notifications → Foulée** pour les rappels ;
- **ton nom → iCloud → Foulée** pour le passage de tes réglages par iCloud.

Supprimer l'application efface les préférences qu'elle a stockées sur
l'appareil ; celles rangées dans ton iCloud y restent pour ta prochaine
installation, sauf si tu passes d'abord par « Réinitialiser Foulée ». Les
données dans l'app Santé restent gérées par Santé.

## Et ce site ?

getfoulee.app est hébergé par **Cloudflare**. Pour savoir combien de personnes
le visitent, il utilise **Cloudflare Web Analytics**, une mesure d'audience
**sans cookie** :

- rien n'est enregistré dans ton navigateur, ni cookie ni stockage local ;
- ni ton adresse IP ni ton navigateur ne servent à te reconnaître d'une visite
  à l'autre ;
- seuls des totaux sont gardés : pages vues, site d'où tu arrives, pays, type
  d'appareil et de navigateur, temps de chargement.

Ce que tu fais sur le site n'est jamais relié à l'app, qui n'envoie toujours
rien.

## Contact

Une question sur cette politique ? Écris à **contact@getfoulee.app**.

_Cette politique existe aussi [en anglais](privacy.en.md)._
