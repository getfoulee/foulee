# ADR 0035 — L'iPhone après l'audit UX : une action, un chemin

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#1304](https://github.com/getfoulee/foulee/issues/1304) — [#1305](https://github.com/getfoulee/foulee/issues/1305) à [#1320](https://github.com/getfoulee/foulee/issues/1320)
- **Complète** : ADR 0005 (hydratation), ADR 0013 (raccourcis et Siri), ADR 0020 (D2, le départ depuis la ligne d'un sport), ADR 0033 (D2 à D4, l'accueil et la sortie en cours)
- **Remplace** : « Santé seule à l'installation » (ADR 0024 D2, voir D8), la page Réglages › Planning (ADR 0025, voir D9), Réglages › Apparence › « Parcours partagé » (ADR 0032 D5, voir D9), « L'année ferme le Bilan » (ADR 0004 D12, voir D10), « Planifier un défi » dans le Bilan (ADR 0022 D3, voir D10)

## Contexte

L'audit UX/UI du 17/12/2026 sur la 1.71, validé en entier par le propriétaire le même jour, relevait 39 points sur l'iPhone. L'app était solide, mais :

- l'accueil annonçait « Sortie terminée » sans sortie, son anneau double n'avait pas de légende et la météo affichait toujours un soleil ;
- six portes menaient au Bilan, sous trois noms, et le détail d'une sortie ouvert depuis l'accueil se refermait sur le Bilan ;
- une sortie suivie depuis la montre ou une Garmin s'arrêtait d'un simple effleurement, et rien ne se mettait en pause depuis l'écran verrouillé ;
- « Quel sport ? » commençait par les routines, une impasse sans montre ;
- un verre ajouté par erreur ne s'annulait pas ;
- les Réglages avaient onze lignes mal regroupées, et l'installation demandait encore des autorisations au premier départ.

Le principe de l'épic : **retoucher dans le design actuel** (ADR 0033), **une action, un chemin**, le même pour tout le monde, et **chaque attente, échec ou succès se voit**.

## Décisions

### D1 — L'accueil dit ce qui s'est passé (#1305, #1309, #1310)

- La puce du haut dit « Objectif atteint » quand l'objectif est atteint sans séance enregistrée aujourd'hui dans Santé (toutes sources), « Sortie terminée » après une sortie dehors, « Séance terminée » après une salle, une piscine ou du yoga. Le calcul est pur (`DayCompletion`, FouleeDomain) et lit les séances du mois déjà chargées : aucune lecture de Santé en plus.
- Le bouton principal et la capsule disent toujours « Démarrer · <sport> » ; « Repartir » disparaît (glossaire du README).
- L'anneau a une légende sous lui, la même que le widget « Ta journée » : « ● 8 240 pas » en violet, « ● 42 min » en vert. VoiceOver lit l'anneau et sa légende comme un seul élément. *Sur l'accueil, l'anneau et sa légende sont remplacés par deux pistes, minutes en Piste et pas en Lilas (ADR 0038, D5).*
- Le badge de série dit « 34 j » (« 30+ j » avec un historique partiel), avec `StreakText.days` des widgets ; VoiceOver le nomme « Jours d'affilée ».
- Le symbole météo suit le temps affiché : la condition WeatherKit est rangée dans un `WeatherSky` (FouleeDomain, valeurs brutes figées), groupé comme le libellé, qui donne le symbole. Orange quand le soleil se montre, bleu pour pluie, neige et orage, gris sinon. Le widget le lit dans l'App Group ; un ancien instantané se lit sans symbole.

### D2 — Un chemin par destination (#1313, #1312)

- La ligne sous « Démarrer » est la même toute la journée : l'autre appareil à gauche (« Sur l'iPhone », « Sur ma Forerunner ») quand il y en a un, « Autre sport » à droite ; sans autre appareil, « Autre sport » seul sur toute la largeur. « Voir le bilan » quitte la carte du haut et « Voir le récap du mois » la carte de la semaine.
- Le Bilan s'ouvre par « Ta semaine » (la semaine) et par le badge de série (le mois) ; il passe lui-même de la semaine au mois.
- La cloche reste à côté de « Démarrer » ; une fois l'objectif atteint, son menu n'offre plus « Plus tard », qui relancerait quelqu'un qui a déjà bougé.
  - **Mise à jour (audit du 23/12/2026, épic [#1471](https://github.com/getfoulee/foulee/issues/1471))** : la cloche est à côté du bouton principal dans tous les cas : « Démarrer · <sport> » sur l'iPhone, le départ sur la montre et « Séance en cours sur … ». Avec une Apple Watch, elle disparaissait (#1472). « Départ dans 45 min » avance chaque minute (`TimelineView(.everyMinute)` sur l'horloge de l'app) et « C'est l'heure de bouger » arrive à l'heure ; la carte de la dernière sortie dit quand elle a eu lieu : « Ce matin · 25,4 km · 1 h 08 », « Hier soir », le jour de la semaine, puis la date (`OutingMoment`, #1473). À vérifier sur un appareil : le compte à rebours, accueil ouvert, et la largeur de « Démarrer sur ta montre » à côté de la cloche en grand texte.
- Depuis l'accueil, « Dernière sortie » et « Voir le détail » en fin de sortie ouvrent le détail **dans sa propre feuille** : la fermer ramène à l'accueil, pas au Bilan. Le Bilan, lui, pousse le détail sur sa pile, comme avant.

### D3 — Choisir un sport, puis partir (#1307)

- Chaque ligne de « Quel sport ? » a un bouton rond de départ qui lance le sport là où le lancerait le bouton principal : sur la montre quand l'app Foulée y est installée (`isWatchAppInstalled`), sinon sur l'iPhone. Toucher la ligne reste un simple choix.
- Les routines viennent après les sports, seulement avec une montre ; un appui prolongé propose « Modifier », et « Lance une routine depuis ta montre. » dit où elles se lancent. Elles se créent dans Réglages › Ta montre › Routines. Le détail est dans l'ADR 0020 D2.

### D4 — Arrêter se maintient partout, la pause se fait sans déverrouiller (#1306, #1311, #1317)

- L'écran d'une sortie suivie depuis une Apple Watch ou une Garmin reprend les contrôles de la sortie iPhone (`LiveSessionControls`, une seule rangée partagée) : grand bouton rond « Pause » / « Reprendre », « Arrêter » maintenu environ une seconde, grand titre « Sortie en cours » et × rond. Une Garmin n'a que « Arrêter ».
- Au repos, le bouton dit « Maintiens pour arrêter » ; un toucher bref vibre légèrement et le libellé devient « Maintiens 1 seconde » pendant deux secondes. VoiceOver garde une action directe.
- La Live Activity a un bouton rond **pause / reprise** à côté du chrono, sur l'écran verrouillé et dans la Dynamic Island déployée, pour la sortie iPhone et la sortie de l'Apple Watch suivie. **Pas de bouton d'arrêt** : arrêter reste dans l'app, derrière le geste maintenu. Une sortie Garmin n'a pas de bouton, la montre ne reçoit pas d'ordre de pause.
- Deux intentions, « Mettre ma séance en pause » et « Reprendre ma séance », plutôt qu'une bascule : Siri a une phrase par sens. Elles sont déclarées dans `FouleeLiveActivityModel`, que l'extension lie déjà, et appellent les mêmes `pause()` / `resume()` que les boutons de l'app. Les réponses de Siri disent « séance ». Aucun droit, mode d'arrière-plan ni clé Info.plist en plus.

### D5 — Pendant la sortie, l'anneau compte la journée (#1311)

- L'anneau de la sortie iPhone part des minutes déjà faites dans la journée : avec 20 min sur 30, il dit « 10 min avant ton objectif » et part des deux tiers, comme l'écran de fin. L'écran verrouillé compte depuis le même point (attribut `minutesBefore`, 0 pour une activité d'une version précédente) et dit « 12 min » sur « restantes ». La sortie suivie depuis la montre garde son anneau sur la seule sortie.
- Sans allure ni vitesse, le bloc du sport dit pourquoi : « Calcul… » la première minute, « GPS faible » pour un sport dont la distance vient du GPS (le vélo) après 20 s sans position, « — » sinon.

### D6 — Le détail ne répète pas ses chiffres (#1312)

- La grille « STATS » ne montre que ce que le haut de l'écran n'a pas montré (`SessionFigures.remaining`). La moyenne de fréquence cardiaque n'apparaît qu'en haut ; la carte garde « Min », « Max » et la courbe.
- Si Santé n'a toujours pas la séance après quatre lectures à deux secondes d'écart, la feuille dit « Séance pas encore dans Santé » au lieu d'attendre sans fin. La fusion reste proposée depuis la feuille de l'accueil.

### D7 — Un verre se reprend, l'eau se règle depuis sa feuille (#1308)

- Un verre noté depuis la feuille Hydratation se confirme dans la feuille même : « Verre noté : +250 ml » avec « Annuler » ; l'annulation dit « Verre annulé : −250 ml ».
- Dans « Verre par verre », un balayage à gauche révèle « Supprimer » sur un verre écrit par l'app iPhone ; VoiceOver propose « Supprimer ce verre ». Un verre écrit par une autre source (la montre comprise) n'a pas ce bouton, et la suppression elle-même est restreinte à la source de Foulée dans Santé.
- La feuille finit par « Régler l'objectif, le verre et les rappels », qui ouvre Réglages › Hydratation. Les rappels d'eau gardent un seul interrupteur, là ; Notifications montre « Rappels d'eau » comme une ligne qui y mène.

### D8 — Tout se demande à l'installation, sauf la position, qui s'annonce (#1314)

- Le dernier écran de l'installation demande Santé (types de base et poids) **et** Mouvements et forme, avec un bouton « Autoriser » qui devient « Demandé » une fois la feuille montrée, quelle que soit la réponse : HealthKit ne dit jamais si une lecture est refusée, l'ancien interrupteur vert affirmait un accord inconnu. Depuis #1588, un seul bouton, « Autoriser et terminer », demande les deux et ferme l'installation (« Terminer » quand tout a déjà été demandé) ; les lignes disent seulement « À demander » ou « Demandé ».
- **Le chrono part au toucher** : plus aucune demande entre « Démarrer » et le chrono. Seule exception, la première sortie qui trace un parcours : l'écran dit d'abord « Ta position » avec « Continuer » / « Annuler », puis la feuille système, puis le chrono ; jamais par-dessus une séance en cours.
- Les notifications après la première séance et les types propres à un sport à leur première apparition restent comme dans l'ADR 0024 D2. Une installation faite avant ce changement garde l'ancien comportement au premier départ.
- L'accueil dit « Ton iPhone ou ta montre enregistre tes sorties » ; « Continuer » est grisé tant qu'aucun jour n'est coché ; la montre est une ligne repliée « J'ai une montre » (Apple Watch et guide Garmin).
- Cela remplace « Santé, seule demande qui reste à l'installation » et « la position au premier départ, sans annonce » de l'ADR 0024 D2.

### D9 — Huit lignes dans Réglages (#1315)

| Objectifs | Hydratation | Ta montre | Notifications | Autorisations | Confidentialité | Apparence | À propos |
| --- | --- | --- | --- | --- | --- | --- | --- |
| jours, minutes, pas, « Créneau », favoris | objectif, verre, rappels | pause auto à vélo, annonces, routines, salles, défi, guide Garmin | rappels, heure du rappel du soir | refusées et à autoriser | « Parcours partagé », « Écran verrouillé » | thème | version, liens, « Signaler un problème », « Réinitialiser Foulée » |

- Chaque ligne montre sa valeur (« En semaine · 20 min · 6 000 pas », « Carte complète · chiffres masqués »).
- **La page Planning disparaît** : le créneau facultatif (ADR 0025) vit dans Objectifs sous le nom « Créneau », l'heure du rappel du soir sous son interrupteur dans Notifications.
- **« Ta montre » s'ouvre sans Apple Watch**, parce que le guide Garmin y vit ; seule la section Apple Watch est grisée avec « Avec une Apple Watch. ».
- **Confidentialité** reprend « Parcours partagé » (ADR 0032 D5) et « Écran verrouillé », sortis d'Apparence.
- Autorisations nomme ce qui manque : « Refusé : Localisation et Mouvements », « À autoriser : Mouvements ».
- Aucune clé de réglage ne change : les valeurs de chacun restent les mêmes.
- **Mise à jour (audit du 24/12/2026, #1596)** : le nombre de lignes n'est plus une règle. Réglages a sept lignes : Objectifs, Hydratation, Notifications, Ta montre, Affichage, Autorisations, À propos.
  - **Affichage** réunit Apparence et Confidentialité : le thème, « Parcours partagé », « Écran verrouillé ». Sa ligne dit « Système · Carte complète · chiffres masqués ».
  - **Le créneau quitte Objectifs pour Notifications** : sous l'interrupteur « Rappel de séance », un seul choix, « Le soir » ou « Avant ton créneau », puis l'heure du soir ou les heures du créneau. Le choix reste visible rappel coupé, parce que le créneau règle aussi le compte à rebours et la météo de l'accueil (ADR 0025 D3), et la page le dit. La plage des rappels d'eau s'appelle « Horaires ». Mise à jour (#1731) : rappel coupé, le choix devient un interrupteur, « Ton créneau », avec ce qu'il règle sur l'accueil ; « Moment du rappel » n'y avait pas de sens.
  - **Une seule lecture des autorisations** (`AccessStore`), notifications comprises : la ligne Notifications dit « Coupées dans iOS » ou « À autoriser », et Autorisations nomme alors « Notifications ». La demande d'avant la première séance reste interdite (ADR 0024 D2) ; le bouton « Autoriser » de la page demande.
  - **« Ta montre » dit ce qui manque** : « Avec une Apple Watch jumelée à cet iPhone. » sans montre, « Installe Foulée sur ta montre, depuis l'app Watch de ton iPhone. » quand la montre est là sans l'app.
  - Chaque page poussée a son « × » : fermer Réglages ne demande plus « Retour » d'abord.
  - Restent proposés au propriétaire, non faits (#1596) : les favoris en étoile dans « Quel sport ? », « Parcours partagé » dans la feuille de partage, Routines, Salles et « Programmer sur ta montre » près de « Quel sport ? », Autorisations seulement quand il manque quelque chose.
  - Aucune clé de réglage ne change.

### D10 — Le Bilan s'en tient à la période (#1316)

- « Sur 12 mois » et « Tes jours les plus réguliers » ne ferment plus chaque page : ils s'ouvrent sous la carte de la série, au toucher ou par « Voir tes 12 mois » / « Masquer tes 12 mois », fermés à l'ouverture du Bilan. Cela remplace « L'année le ferme » de l'ADR 0004 D12.
- « Planifier un défi » quitte le Bilan pour Réglages › Ta montre, ligne « Programmer sur ta montre », seulement quand une montre jumelée peut le recevoir ; la feuille et WorkoutKit ne changent pas (ADR 0022 D3).
- La légende dessine les trois anneaux : « Objectif atteint », « Partiel », « Repos ».
- Les statistiques nomment leurs périodes comme le Bilan : « Jour », « Semaine », « Mois », « Année » ; « Voir le bilan » sous les minutes ouvre le Bilan de la semaine, ou du mois quand « Mois » est choisi.

### D11 — Une attente montre la forme de l'écran (#1318)

- Au tout premier lancement, l'accueil se dessine lui-même sur une journée vide, en `.redacted`, sans interaction, au lieu d'une roue plein écran ; VoiceOver lit « Connexion à Santé… ». Les lancements suivants montrent déjà le dernier état connu.
- La première lecture d'une période du Bilan montre les jours et la comparaison en `.redacted` ; VoiceOver lit « Lecture de ton bilan… ».
- Les sous-totaux de la semaine gardent leur dernière valeur pendant une relecture : une lecture échouée ou coupée n'affiche plus « — ».

### D12 — Une seule façon de fermer, moins de texte, un widget de moins (#1319)

- **Une feuille qui ne modifie rien se ferme par le × rond** : « Compris » quitte « Sur ta Forerunner », « C'est noté » quitte « Nouveautés ». Les éditeurs (salle, routine, séries) gardent « Annuler » / « Enregistrer ».
- Le guide Garmin montre son en-tête d'une phrase, les cinq étapes et la carte « Relier l'app Foulée de la montre » ; le reste se replie dans une carte de lignes dépliables.
- « Statistique Foulée » gagne « Pas et minutes d'activité », qui dessine les deux anneaux. « Aujourd'hui Foulée » reste enregistré (kind `com.eno33.foulee.todayWidget` inchangé) pour qu'un widget déjà posé continue de s'afficher, mais il est marqué `disfavoredLocations` : WidgetKit ne sait pas retirer un widget de la galerie sans effacer ceux déjà posés.

## Règle pour les écrans à venir

- **Une destination, un chemin**, le même pour tout le monde : avant d'ajouter un lien vers un écran, chercher celui qui y mène déjà. Une feuille ouverte depuis un écran se referme sur cet écran.
- **Un texte dit ce qui s'est passé**, pas ce qu'on suppose : « Sortie terminée » exige une séance enregistrée, « Demandé » remplace un « accordé » qu'on ne peut pas savoir.
- **Un chiffre apparaît une fois par écran.** Un symbole suit le texte qu'il accompagne.
- **Un geste qui perd une séance se maintient** ; il n'est jamais offert hors de l'app (écran verrouillé, widget, Siri).
- **Aucune demande d'autorisation entre un toucher et le chrono** : on demande à l'installation, ou on annonce d'abord ce qui va être demandé.
- **Une feuille qui ne modifie rien se ferme par le × rond** ; un éditeur par « Annuler » / « Enregistrer ».
- **Réglages garde huit lignes** : un nouveau réglage entre dans une ligne existante, avec sa valeur dans le résumé.
- **Une attente montre la forme de l'écran** (`.redacted`), jamais une roue plein écran ; une valeur déjà connue reste affichée pendant sa relecture.

## Conséquences

- **Toutes les captures App Store iPhone sont à refaire**, en français et en anglais, sur 6.9", iPhone Duo et iPad (`tools/capture_screenshots.sh`, [docs/RELEASE.md](../RELEASE.md#9-screenshots)) : l'accueil (légende, badge, météo, liens), les sorties suivies (`02_watch`, `05_garmin`), la sortie iPhone (`07_session`), le détail (`03_outing`), le Bilan (`04_summary`, `06_streak`), l'hydratation, les statistiques et la météo ont changé, comme les captures de revue `12_settings` et `13_onboarding`. Les étapes de capture et les noms ne changent pas : la liste de la boutique reste la même.
- **L'aperçu iPhone Duo est à redessiner** ([appstore-preview/iphone-duo](../../appstore-preview/iphone-duo/README.md)) : ses scènes `onboarding`, `today`, `goal`, `outing`, `recap`, `detail`, `water` et `settings` montrent des écrans d'avant l'épic (Réglages à l'ancienne, « Voir le bilan » sous « Démarrer », les 12 mois en bas du Bilan).
- `docs/privacy.md` et `docs/privacy.en.md` suivent (« Parcours partagé » et « Réinitialiser Foulée » ont changé de place, le défi se planifie depuis Réglages) ; ils sont copiés sur le site.
- **Restent à vérifier sur appareil** : le bouton pause / reprise de l'écran verrouillé et Siri (D4), la feuille « Ta position » avant la première sortie avec parcours (D8), jusqu'où iOS relègue « Aujourd'hui Foulée » dans la galerie (D12), et le libellé « Supprimer » du menu pause de la Garmin, à renommer « Annuler la séance » s'il tient sur les petits écrans (D4).
