# ADR 0020 — Le sélecteur de sport : le dernier sport en un geste, les autres en une liste

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#799](https://github.com/getfoulee/foulee/issues/799) — [#743](https://github.com/getfoulee/foulee/issues/743), [#744](https://github.com/getfoulee/foulee/issues/744), [#745](https://github.com/getfoulee/foulee/issues/745), [#746](https://github.com/getfoulee/foulee/issues/746), [#747](https://github.com/getfoulee/foulee/issues/747), [#748](https://github.com/getfoulee/foulee/issues/748), [#830](https://github.com/getfoulee/foulee/issues/830), [#831](https://github.com/getfoulee/foulee/issues/831), [#832](https://github.com/getfoulee/foulee/issues/832), [#835](https://github.com/getfoulee/foulee/issues/835)
- **Complète** : ADR 0018 (un sport est une configuration), ADR 0019 (socle multi-sport)
- **Remplace** : la question « Marche ou course ? » de la montre (ADR 0002, D4 et D6 ; ADR 0008), l'« Automatique » de « Commencer une sortie » (ADR 0013, D2 et D5) et le mode qui choisit le sport sur Garmin (ADR 0009, D3). La détection marche / course en cours de sortie sur la montre (ADR 0002, D7) reste en vigueur.

## Contexte

Avec deux sports, un réglage suffisait : « Marche », « Course » ou « Les deux », et la montre posait la question dans le troisième cas. Avec dix sports (randonnée, trail, renfo, HIIT, yoga, rameur, elliptique, tapis, en plus de la marche et de la course), un réglage ne dit plus ce qu'on va faire aujourd'hui, et une question à chaque départ ferait perdre le démarrage en un geste, la promesse de l'app.

## Décisions

### D1 — « Démarrer » lance le dernier sport

- Le bouton de l'accueil nomme le sport qu'il lance : « Démarrer · Course », « Repartir · Course », « Course sur ma Watch » sur l'iPhone ; « Démarrer » au-dessus de « Course » sur la montre (VoiceOver : « Démarrer : Course »).
- C'est le **dernier sport démarré**. Sans dernier sport, le premier favori ; sans favori, la marche.
- L'iPhone et la montre retiennent chacun leur dernier sport avec sa date et s'envoient le leur (dans le payload de synchronisation vers la montre, par `transferUserInfo` vers l'iPhone). Chacun garde **le plus récent des deux** : `LastSportPreference.newest(_:in:)` et `keep(_:in:)`, dans FouleeDomain (#830).
- Le dernier sport ne passe pas par iCloud : c'est une habitude de l'appareil, pas un réglage.

### D2 — « Autre sport » ouvre une liste, favoris en tête

- « Autre sport » ouvre « Quel sport ? » : « Favoris », puis « Autres sports ». Sur l'iPhone, c'est une ligne sous les boutons qui ouvre une feuille ; sur la montre, il remplace « Marche ou course ? ».
- **Sur l'iPhone, choisir ne démarre pas** : le choix change le sport que les boutons nomment, pour pouvoir ensuite démarrer sur l'iPhone ou sur la montre (#832). Depuis #1120, il devient aussitôt le dernier sport, pour que la montre nomme le même (choix du propriétaire) ; #916 l'avait fait démarrer aussitôt, #1120 revient au simple choix. **Sur la montre, choisir démarre** : il n'y a qu'un endroit où lancer la séance.
- **Sur l'iPhone, chaque ligne a aussi son bouton de départ** (#1307) : il lance ce sport là où le lancerait le bouton principal de l'accueil, sur la montre quand elle est jumelée avec Foulée, sinon sur l'iPhone. Un sport se lance ainsi en deux gestes depuis l'accueil. Toucher la ligne reste un simple choix.
- **Les routines viennent après les sports, et seulement avec une montre** (#1307) : seule la montre les lance. Sans montre, la feuille ne montre que des sports. Dans la feuille, un appui prolongé sur une routine la modifie ; les créer, les renommer, les ranger et les supprimer se fait dans Réglages › Routines.
- Les favoris remplacent le mode (ADR 0019, D6). Ils se cochent dans Réglages › Activité, « Sports favoris », et dès la première ouverture (« Quels sont tes sports ? », la marche cochée par défaut, choix du propriétaire). Il en reste toujours au moins un. L'iPhone les envoie à la montre (#831).
- Les favoris ne changent rien à la série : elle compte toutes les activités de Santé, quel que soit ce choix.

### D3 — Le sport démarré est le sport enregistré

- « Les deux » ne pose plus de question sur la montre, et l'iPhone ne devine plus le sport à la fin d'après l'historique de mouvement. Ce qu'on a démarré est ce que Santé reçoit.
- L'historique de mouvement de l'iPhone sert encore à **chiffrer** une sortie mixte, au taux de chaque portion (ADR 0002, D5, #247).
- Sur la montre, une marche ou une course suit toujours l'allure : la détection coupe la sortie en une marche et une course (ADR 0002, D7). Un sport qui ne suit pas l'allure (`followsGaitChanges` à faux : tous les autres) reste **un seul sport du début à la fin** : une randonnée ne devient jamais une course.

### D4 — Chaque séance porte son sport dans Santé

- Santé n'a pas de type pour le trail ni pour le tapis : un trail s'enregistre comme une course, un tapis comme une course en salle. Chaque séance de Foulée porte donc son sport dans une nouvelle clé de métadonnées, `com.eno33.foulee.workout.sport`, écrite à l'ouverture de la session, reprise après plantage comprise (#744). Les séances d'autres apps, et celles que Foulée écrivait avant, se lisent par leur type Santé.
- Le résumé liste exactement les sports que Foulée sait nommer (ADR 0018) : les séances de renfo, de HIIT, de yoga, de rameur et d'elliptique d'autres apps y apparaissent aussi.

### D5 — Les raccourcis lancent le dernier sport, et chaque sport par son nom

- Le paramètre « Sport » de « Commencer une sortie » liste « Dernier sport », puis chaque sport, sur l'iPhone et sur la montre. Laissé vide, il lance le dernier sport, comme le bouton de l'accueil.
- **Les raccourcis existants continuent de marcher** : « Automatique » devient « Dernier sport » en gardant sa valeur brute (`automatic` sur l'iPhone, `last` sur la montre), `walking` et `running` ne changent pas, et chaque nouveau cas prend la valeur brute de son `SportID` (#747).
- Le bouton Action de l'Apple Watch Ultra propose « Dernier sport » en premier, puis chaque sport. La commande du Centre de contrôle porte le titre et le glyphe de son sport.

### D6 — Sur Garmin, START ouvre le menu des sports

- START ouvre toujours « Activité » : le dernier sport en tête, puis chaque sport que la montre sait enregistrer. Le mode « Les deux » ne décide plus rien au poignet (#748).
- La séance est enregistrée sous le `Activity.Sport` / `Activity.SubSport` de Connect IQ, pour que Garmin Connect la range au bon sport, et le sport de Foulée est écrit dans un champ développeur FIT, `foulee_sport` (permission `FitContributor`, approuvée par le propriétaire).
- Une seule table, `SportDescriptor.garmin` dans FouleeDomain, relie les numéros de Connect IQ aux sports de Foulée. Les messages `session` et `summary` passent en version 2 ; l'iPhone lit les deux versions ([format des messages](https://github.com/getfoulee/garmin/blob/main/contract/messages.md)).

## Conséquences

- **Ajouter un sport** l'ajoute aux deux sélecteurs, aux favoris, aux raccourcis et au menu Garmin sans toucher aux vues : son descripteur suffit (ADR 0018, ADR 0019).
- **Compatibilité** : le mode reste écrit à côté des favoris pour la montre, Garmin, les widgets et les versions plus anciennes (ADR 0019, D6) ; les valeurs brutes des raccourcis et la clé `com.eno33.foulee.workout.sport` ne changent jamais.
- **Ce qui ne se vérifie que sur appareil** : le bouton Action de la montre, le départ iPhone → montre avec le sport choisi, la lecture de « Trail » et de « Tapis » dans Santé, et chaque couple sport / sous-sport tel que Garmin Connect l'écrit dans Santé.
- **Reste ouvert** : des traces réelles de randonnée et de trail pour la détection (#834).
