# ADR 0045 : N'importe quel matériel : Santé d'abord, le Bluetooth pour ce qu'elle ne sait pas

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#1161](https://github.com/getfoulee/foulee/issues/1161), [#1219](https://github.com/getfoulee/foulee/issues/1219) à [#1224](https://github.com/getfoulee/foulee/issues/1224)
- **Complète** : ADR 0009 (compagnon Garmin), ADR 0021 (vélo et natation)

## Contexte

Foulée ne doit dépendre d'aucune marque. Une ceinture, un brassard, un capteur de foulée ou une montre d'une autre marque doivent servir aussi bien que l'Apple Watch, et on doit savoir d'où vient une mesure.

## Décisions

### D1 : Santé est la source commune

Tout ce que Santé reçoit est lu dans Santé, quelle que soit la marque. Aucune API d'un fabricant, aucun compte, aucun serveur. Le compagnon Garmin reste la seule liaison propre à une marque.

### D2 : Une mesure dit d'où elle vient

- Le détail d'une séance dit quel appareil a mesuré la fréquence cardiaque (`HKSample.device`, #1219).
- Il nomme l'app et la montre qui ont enregistré la séance : « Polar Flow · Vantage V3 » (`WorkoutSummary.recordedByText`, #1221). Un nom déjà contenu dans l'autre n'est pas répété, et une séance de Foulée dit seulement « Foulée ».
- Sur la montre, un repère accompagne la fréquence cardiaque quand un capteur jumelé la mesure à la place du poignet, et VoiceOver le dit (#1220). Le collecteur ne donne pas l'appareil : la montre le demande à Santé, une fois par minute au plus.

### D3 : Deux enregistrements d'une même sortie n'en font qu'une

La durée, la distance et le nombre de séances n'étaient déjà comptés qu'une fois (ADR 0011, `WorkoutDeduplication`). Entre deux copies, celle de Foulée est maintenant gardée si elle couvre au moins 80 % de la plus longue : elle a le détail, le parcours et « Supprimer ». Lancée en retard ou arrêtée tôt, elle laisse sa place : deux minutes de Foulée ne remplacent pas une heure de course.

### D4 : La fréquence cardiaque sur l'iPhone passe par iOS

Le propriétaire avait accepté une connexion Bluetooth directe (#1222). Elle est inutile : depuis iOS 26, pendant une séance, iOS lit lui-même une ceinture, un brassard ou des écouteurs jumelés et range les mesures dans Santé. Foulée les y lit, avec l'autorisation qu'elle a déjà. Pas d'écran de jumelage, pas d'autorisation de plus, rien d'écrit deux fois. Une mesure de plus de 30 s n'est plus affichée. Sans capteur, rien ne s'affiche.

### D5 : Le capteur de foulée passe par le Bluetooth

iOS ne lit pas ces capteurs. Foulée se connecte à celui choisi dans Réglages › Ta montre › Capteurs, pendant une marche ou une course seulement (#1223).

- Elle lit deux messages standards : « Running Speed and Cadence » (0x2A53), et la puissance (0x2A63) des capteurs qui la donnent.
- L'allure du capteur remplace celle de l'iPhone ; la cadence et la puissance s'ajoutent. Un capteur muet depuis 10 s rend la main à l'iPhone. La distance reste celle de l'iPhone. Rien n'est enregistré.
- Un capteur compte un pied ou les deux, sans le dire. La longueur de pas tranche : une longueur que personne n'atteint à cette vitesse veut dire un seul pied.
- Les octets viennent d'un appareil inconnu : un message coupé ou une valeur hors de portée est ignoré.
- Le Bluetooth n'est touché, et son autorisation demandée, qu'à la recherche d'un capteur. Le choix reste sur cet iPhone, car iOS donne à chaque iPhone un identifiant différent.

## À vérifier sur du vrai matériel

Rien de tout cela n'a pu être essayé : aucun simulateur n'a de Bluetooth.

- Une ceinture jumelée à l'iPhone : la fréquence cardiaque en direct, écran verrouillé compris.
- Un capteur de foulée : la recherche, l'allure, la cadence, la puissance, la reconnexion.
- Un brassard jumelé à l'Apple Watch : le repère apparaît, puis disparaît sans lui.
- Une montre tierce : le nom qu'elle écrit dans Santé, et une sortie enregistrée en double.
