# ADR 0031 — Sobriété : ne rien relire, renvoyer ni mesurer pour rien

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#1038](https://github.com/getfoulee/foulee/issues/1038) — [#1039](https://github.com/getfoulee/foulee/issues/1039) à [#1043](https://github.com/getfoulee/foulee/issues/1043), [#783](https://github.com/getfoulee/foulee/issues/783), [#787](https://github.com/getfoulee/foulee/issues/787) ; D8 : épic [#1476](https://github.com/getfoulee/foulee/issues/1476) — [#1477](https://github.com/getfoulee/foulee/issues/1477) à [#1485](https://github.com/getfoulee/foulee/issues/1485)
- **Complète** : ADR 0026 (une app fluide), ADR 0003 (miroir de séance)

## Contexte

L'audit du 12/12/2026 a relevé du travail fait sans que rien n'ait changé :

- pendant une séance iPhone, le contexte WatchConnectivity était renvoyé en entier toutes les 3 s ; la montre réécrivait ses réglages, prévenait ses écrans et rechargeait toutes ses complications à chaque fois ;
- chaque rafraîchissement de l'accueil demandait à WeatherKit la prévision complète (minutes, jours, alertes) pour en lire une heure ;
- le Bilan et le détail d'une séance redécodaient jusqu'à 1 000 détails de séance par ligne affichée, et chaque lecture de Santé réécrivait la liste même sans nouveauté ;
- le détail d'une séance attendait 300 ms avant de lire Santé ;
- la montre ouvrait la détection d'activité, le podomètre et l'altimètre pour toute séance, renfo, yoga et piscine compris ;
- l'accueil se rafraîchissait environ cinq fois de suite au lancement, et chaque passe réécrivait l'instantané des widgets, les rechargeait tous et renvoyait le même payload aux montres, Garmin comprises ;
- les widgets demandaient 72 rechargements par jour, au-dessus des quelque 40 que WidgetKit accorde, et se figeaient le soir.

## Décisions

### D1 — Une séance iPhone se raconte à la montre par message, son contexte change avec sa phase (#1039)

- Le rappel toutes les 3 s part en message direct (`sendMessage`) seulement ; le contexte d'application ne change qu'au départ, à la pause, à la reprise et à la fin.
- Une montre qui ouvre l'app en pleine séance attend le message suivant (3 s au plus) : un instantané du contexte plus vieux que 60 s n'est pas montré.
- La montre ne garde un payload que s'il diffère de celui qu'elle a (`WatchSyncStore.keep`), et ne recharge ses complications que dans ce cas. De nouvelles routines ou salles seules préviennent aussi les écrans.

### D2 — La météo une fois par demi-heure et par lieu (#1040)

- La réponse de WeatherKit est gardée en mémoire 30 min par heure de prévision et par lieu, la coordonnée arrondie au centième de degré (environ 1 km) : `ForecastCache`.
- La requête ne demande que la météo actuelle et la prévision horaire. Un échec n'est pas gardé.

### D3 — Les détails de séance décodés une fois (#1041)

- `SessionDetailStore` garde la liste décodée avec les octets dont elle vient, et ne la redécode que si ces octets changent. Aucun corps de vue ne décode plus le stockage.
- Rien n'est écrit quand rien ne change : les détails retrouvés dans Santé (#995), proposés à chaque lecture, ne réécrivent plus la liste.

### D4 — Pas d'attente fixe avant une lecture (#1042)

- Le détail d'une séance lit Santé dès son ouverture ; les requêtes tournent hors du main actor et le résumé est dessiné pendant ce temps (ADR 0026).

### D5 — Un capteur ne s'ouvre que pour le sport qui le lit (#1043)

- La détection d'activité et le podomètre : pour un sport qui suit le passage marche ↔ course ou compte les pas (`readsMotion`), ou quand l'enregistreur de traces est actif.
- L'altimètre : pour un sport avec un parcours, un dénivelé ou des descentes (`readsAltitude`).
- En renfo, yoga, piscine, rameur ou vélo d'appartement, aucun flux CoreMotion n'est ouvert.

### D6 — Un rafraîchissement par changement, une publication par nouveauté (#783)

- L'appel de départ de chaque `HKObserverQuery` est ignoré : l'accueil vient de tout lire. Une rafale de changements Santé donne un seul rafraîchissement, une seconde après le premier ; seul le plus récent attend.
- Un instantané identique à celui écrit aujourd'hui n'est ni réécrit ni rechargé (`WidgetSnapshot.isUnchanged`).
- Un payload identique au dernier envoyé ne repart pas vers les montres pendant 15 min ; passé ce délai il repart, pour une montre Garmin restée hors de portée.
- L'historique est encore relu à chaque passe : les minutes du jour, dont dépend la série, en font partie.

### D7 — Les widgets tiennent dans leur budget (#787)

- Un créneau toutes les 20 min entre 8 h et 20 h, soit 36 rechargements par jour.
- Un verre d'eau ne recharge que le widget d'eau ; une séance enregistrée sur l'iPhone, les compteurs et la série. Les réveils en arrière-plan rechargent toujours tout.

### D8 — Ce que l'audit du 23/12/2026 a retiré (épic [#1476](https://github.com/getfoulee/foulee/issues/1476))

Rien ne change à l'écran ; D6 et D7 sont désormais tenues aussi en arrière-plan.

- **Widgets (#1477)** : un réveil Santé en arrière-plan compare l'instantané qu'il construit à celui enregistré ; identique, il n'est ni écrit ni rechargé (D6). Changé, un réveil d'eau ne recharge que le widget d'eau, un réveil de pas ou de séance les compteurs et la série (`WidgetKind.activity`), au lieu de tous les widgets (D7, qui disait « les réveils en arrière-plan rechargent toujours tout »). Au premier plan, l'accueil lit et publie déjà le même lot : l'observateur laisse l'instantané, mais annonce toujours la séance arrivée et décale les rappels d'eau. Le rafraîchissement d'arrière-plan (`BGAppRefresh`) ne recharge que si l'instantané a changé.
- **Série (#1482)** : le widget de série de l'iPhone et la complication « Série » de la montre ne demandent une nouvelle chronologie qu'à minuit, au lieu de toutes les 20 min ; l'app les recharge déjà quand la série change.
- **Série à sauver (#758, 28/12/2026)** : à partir de 18 h, un jour actif dont l'objectif de minutes n'est pas atteint, le widget de série et la complication « Série » montrent une flamme vide et « à sauver », et demandent à remonter dans la Smart Stack. Un jour de repos ne l'affiche jamais : les jours actifs voyagent dans l'instantané des widgets et le payload de la montre (absents d'un iPhone plus ancien, la série n'est alors jamais dite en danger). L'iPhone dessine la soirée d'avance, sans rechargement de plus. La montre demande une chronologie de plus par jour, à 18 h, et lit alors ses propres minutes : une sortie faite sans l'iPhone sauve la série avant qu'il ne le sache. Le créneau habituel de sortie n'entre pas en compte.
- **Position (#1478)** : la carte météo réutilise une position de moins de 15 min (`manager.location`) au lieu de demander une nouvelle position à chaque rafraîchissement de l'accueil. La prévision garde son cache de 30 min (D2).
- **Accueil et séance iPhone (#1479)** : pendant une séance iPhone et hors de `scenePhase == .active`, l'observateur Santé de l'accueil note un changement sans relire ; une seule relecture au retour. Le chrono de la séance est une sous-vue `TimelineView`, une fois par seconde ; le reste de l'écran se redessine toutes les 5 s au plus. Un relevé d'altimètre immobile ou un point GPS qui ne change pas « GPS faible » ne redessinent rien. La carte lit le parcours dans sa propre vue, aminci à un point tous les 10 m (1 500 au plus), comme un parcours miroir.
- **Miroir (#1480)** : sur la montre, une portion dont iOS a refusé le miroir ne construit plus d'instantané périodique ; après un envoi que personne n'a entendu, le suivant attend 60 s au lieu de 8 s. Sur l'iPhone, une sortie sans montre joignable ne construit plus d'instantané toutes les 3 s, et un lot d'instantanés de la montre ne décode que le plus récent. La fin de sortie et le changement de sport partent toujours.
- **Montre (#1481)** : le journal du tracé (ADR 0029 D2) écrit ses points par lots de cinq, dans une fonction `@concurrent` (ADR 0006), sans garder le fichier ouvert ; un plantage perd au plus les quatre derniers points du journal, jamais ceux du parcours ni de Santé. L'altimètre livre ses relevés sur sa propre file série, et le dénivelé ne garde pas un relevé identique au précédent.
- **Rendu (#1483, #1484)** : une police tabulaire est construite une fois par fichier et par demi-point ; le nom de la montre Garmin est lu par `TodayStore` à chaque rafraîchissement, plus décodé à chaque rendu ; la courbe cardiaque du détail garde 60 relevés au plus.
- **Connect IQ (#1485)** : au lancement, le SDK Connect IQ et sa restauration Bluetooth ne démarrent que si une montre Garmin a été choisie. « Choisir ma montre » démarre le SDK à la demande.
- **Laissé pour #740** : une seule lecture Santé pour les minutes et les séances du Bilan (PERF-14) et la requête statistique de la courbe cardiaque (PERF-15), qui changerait la moyenne, le maximum et l'appareil nommé.

## Conséquences

- **À mesurer sur appareil** : la batterie de la montre pendant une séance iPhone et pendant un renfo, avant et après.
- **À mesurer sur appareil** aussi : le nombre de rechargements de widgets par jour (moins de 40) et des widgets à jour le soir (#787).
- **Reste dans l'épic**, chacune demandant une mesure Instruments ou de batterie sur appareil : #786 (décodage hors main actor), #739 (énergie de la montre en séance), #740 (requêtes agrégées de Santé).
- **À mesurer sur appareil (D8)** : le nombre de rechargements de widgets par jour, la localisation qui ne s'allume plus à chaque rafraîchissement, la batterie et le CPU d'une sortie iPhone d'une heure, le coût d'une sortie montre sans iPhone, la reprise du journal après un plantage, et une Garmin choisie qui se reconnecte au lancement.
- Le client `@Dependency` des détails de séance et le `CodableDefaultsStore` de #790 restent à faire.
