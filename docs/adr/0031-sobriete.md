# ADR 0031 — Sobriété : ne rien relire, renvoyer ni mesurer pour rien

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#1038](https://github.com/getfoulee/foulee/issues/1038) — [#1039](https://github.com/getfoulee/foulee/issues/1039) à [#1043](https://github.com/getfoulee/foulee/issues/1043)
- **Complète** : ADR 0026 (une app fluide), ADR 0003 (miroir de séance)

## Contexte

L'audit du 12/12/2026 a relevé du travail fait sans que rien n'ait changé :

- pendant une séance iPhone, le contexte WatchConnectivity était renvoyé en entier toutes les 3 s ; la montre réécrivait ses réglages, prévenait ses écrans et rechargeait toutes ses complications à chaque fois ;
- chaque rafraîchissement de l'accueil demandait à WeatherKit la prévision complète (minutes, jours, alertes) pour en lire une heure ;
- le Bilan et le détail d'une séance redécodaient jusqu'à 1 000 détails de séance par ligne affichée, et chaque lecture de Santé réécrivait la liste même sans nouveauté ;
- le détail d'une séance attendait 300 ms avant de lire Santé ;
- la montre ouvrait la détection d'activité, le podomètre et l'altimètre pour toute séance, renfo, yoga et piscine compris.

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

## Conséquences

- **À mesurer sur appareil** : la batterie de la montre pendant une séance iPhone et pendant un renfo, avant et après.
- **Reste dans l'épic** : #783 (rafraîchissements de l'accueil regroupés), #786 (décodage hors main actor), #787 (budget des widgets), #739 (énergie de la montre en séance), #740 (requêtes agrégées de Santé).
- Le client `@Dependency` des détails de séance et le `CodableDefaultsStore` de #790 restent à faire.
