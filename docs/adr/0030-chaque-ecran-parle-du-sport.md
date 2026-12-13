# ADR 0030 — Chaque écran parle du sport qu'on pratique

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#1017](https://github.com/getfoulee/foulee/issues/1017) — [#1018](https://github.com/getfoulee/foulee/issues/1018) à [#1029](https://github.com/getfoulee/foulee/issues/1029), [#1080](https://github.com/getfoulee/foulee/issues/1080) à [#1083](https://github.com/getfoulee/foulee/issues/1083)
- **Complète** : ADR 0018 (un sport est une configuration), ADR 0027 (les chiffres d'une séance, choisis par son sport)

## Contexte

L'ADR 0027 avait réglé le détail d'une séance dans le Bilan. L'audit du 12/12/2026 a trouvé le même défaut ailleurs, sur les écrans qu'on voit pendant et juste après l'effort :

- la fin de séance iPhone montrait les chiffres d'une marche ;
- la montre proposait une alerte au kilomètre et une page Plan à une séance de renfo, et appelait « sortie » une séance en salle ou en piscine ;
- l'accueil appelait « Distance » une distance qui ne compte que la marche et la course ;
- « Semaine » voulait dire « 7 derniers jours » sur un écran et « depuis lundi » sur un autre ;
- l'iPhone parlait d'une montre absente et proposait un défi impossible.

## Décisions

### D1 — La fin de séance suit la règle de l'ADR 0027

- iPhone : le titre dit le sport (« Marche terminée ») et la carte montre jusqu'à quatre chiffres de `SessionFigures`, sans le dénivelé négatif ni la vitesse max.
- Montre : le résumé ajoute les calories, la fréquence cardiaque moyenne (pondérée par le temps de chaque portion) et, pour un sport à allure, l'allure moyenne. Ces chiffres sont aussi lus par VoiceOver.

### D2 — La montre ne propose que ce que le sport mesure

- Une tuile d'allure pour la course et les sports à allure, calculée sur les dernières secondes ; « Allure inconnue » tant qu'il n'y en a pas.
- L'alerte au kilomètre n'existe que pour un sport à allure ; la page Plan, que pour un sport qui trace un parcours (`tracksRoute`).
- Une séance en salle ou en piscine est une « séance », jamais une « sortie » (`SportDescriptor.isOuting`, vrai seulement en extérieur), dans les messages d'enregistrement, d'échec et de batterie faible.
- Le bouton principal du résumé garde toute la largeur, même quand le récapitulatif est court.

### D3 — Les mots ne mentent pas sur ce qui est compté

- Pluriels français pour chaque nom compté (« 1 séance », « 2 séances »), dans les trois catalogues.
- La distance de l'accueil, des widgets et de la complication s'appelle « À pied » ; l'écran de stats dit « Distance à pied ». Additionner vélo et natation aurait demandé de nouvelles lectures Santé et changé les objectifs existants. La distance d'une séance garde « Distance ».
- « Semaine » est la semaine civile depuis lundi, « Mois » le mois civil depuis le 1er, « Année » depuis le 1er janvier, sur tous les écrans (`CalendarPeriod`).
- L'anneau de l'accueil montre l'icône du dernier sport pratiqué.
- Pas atteints mais minutes manquantes : l'accueil dit « Pas atteints · encore 30 min pour la série », car la série compte les minutes. Un jour de repos où l'on bouge quand même est salué plutôt que « profite de ta pause ».

### D4 — L'iPhone ne promet que ce qui peut marcher

- La carte « Lance ta sortie sur ta montre » n'apparaît que si l'app montre est installée.
- « Planifier un défi » n'apparaît que si WorkoutKit peut le transmettre.
- Sur l'iPhone, un sport choisi dans « Quel sport ? » est seulement sélectionné (#1120), comme le voulait l'ADR 0020 (D2) avant #916 : les boutons de l'accueil le lancent ensuite sur l'iPhone ou sur la montre. Il devient aussitôt le dernier sport, que l'iPhone envoie à la montre : les deux nomment le même sport, et un sport lancé sur la montre revient sur l'iPhone (#830). La question « Où lancer ta séance ? » de #1081 n'a donc plus lieu d'être.
- Réglages › Autorisations compte à part une autorisation jamais demandée (« 1 à autoriser ») avec un bouton « Autoriser ». « Tout est autorisé » n'apparaît que si tout a été accordé.
- Une séance iPhone demande Mouvements et forme, et la position pour un sport avec parcours, avant de lancer le chrono : aucune feuille système ne s'ouvre sur une séance en cours.

## Conséquences

- **Ce qui ne se vérifie que sur appareil** :
  - l'allure en course réelle et l'alerte au kilomètre ;
  - la fréquence cardiaque moyenne d'une séance à plusieurs portions ;
  - la détection de l'app montre installée ;
  - la feuille Mouvements et forme, ouverte par une requête d'activité d'une minute dont la réponse n'arrive qu'une fois la feuille fermée.
- **Poids** (#1030, accepté par le propriétaire) : l'iPhone lit le dernier poids de Santé avant le chrono de la séance, et l'estimation de calories (taux fixés pour 70 kg) est multipliée par poids / 70. Sans autorisation ou sans poids enregistré, ou pour un poids hors de 30–250 kg, elle garde 70 kg.
