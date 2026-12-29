# ADR 0032 — Les gestes de base d'une séance : annuler, supprimer, mettre en pause, démarrer, partager, entendre

- **Statut** : acceptée (2026-12). « Parcours partagé » est passé dans Réglages › Confidentialité, puis dans Réglages › Affichage : voir [ADR 0035](0035-audit-ux-iphone.md) D9.
- **Issues** : épic [#1045](https://github.com/getfoulee/foulee/issues/1045) — [#1047](https://github.com/getfoulee/foulee/issues/1047) à [#1052](https://github.com/getfoulee/foulee/issues/1052)
- **Complète** : ADR 0003 (séance partagée iPhone ↔ Watch), ADR 0004 (Bilan partagé en image), ADR 0029 (séances fiables)

## Contexte

L'audit du 12/12/2026 a relevé des gestes qu'on attend de toute app de course ou de marche et que Foulée n'avait pas :

- une séance lancée par erreur sur la montre devenait un entraînement définitif ;
- une séance ne pouvait pas être supprimée depuis Foulée ;
- l'iPhone montrait une séance montre sans pouvoir la mettre en pause ;
- rien ne démarrait une séance depuis le cadran ;
- seul le Bilan se partageait, pas une séance ;
- aucune annonce vocale pendant l'effort.

Principe de l'épic : rien sans backend, tout reste sur l'appareil et dans Santé.

## Décisions

### D1 — Annuler une séance montre tant qu'elle n'a rien enregistré (#1047)

- La page des commandes de la montre propose « Annuler la séance » tant que la séance tourne, n'est pas en train d'être enregistrée et n'a fini aucune étape d'un enchaînement multisport.
- Une confirmation (« Annuler la séance ? », « Rien ne sera enregistré dans Santé. ») précède l'abandon : « Poursuivre » revient à la séance.
- L'abandon arrête la séance HealthKit sans l'enregistrer, prévient l'iPhone qui la montrait et rend l'accueil de la montre.
- Après une étape finie, la séance contient déjà un entraînement écrit : elle s'arrête et s'enregistre comme avant.

### D2 — Supprimer seulement ce que Foulée a écrit (#1048)

- « Supprimer la séance » apparaît dans le détail d'une séance dont la source est Foulée, sur l'iPhone ou sur l'Apple Watch (identifiant de bundle `com.eno33.foulee…`). Une séance d'une autre app ou d'une montre Garmin ne se supprime pas depuis Foulée : Santé le refuserait.
- Une confirmation précède la suppression (« Supprimer », « Garder »). Une séance fusionnée (ADR 0011) supprime ses deux moitiés.
- Seule la séance (`HKWorkout`) est supprimée. Les mesures prises pendant (pas, distance, énergie, fréquence cardiaque) restent dans Santé : changé par D8.
- Les détails gardés sur l'iPhone (séries, tracé) partent avec elle. Si Santé refuse, le détail le dit (« Santé n'a pas supprimé la séance. ») et la séance reste.

### D3 — Mettre en pause une séance Apple Watch depuis l'iPhone (#1049)

- L'écran miroir de l'iPhone propose « Mettre en pause » puis « Reprendre la séance » pour une séance lancée sur l'Apple Watch. La demande part dans le canal du miroir (`MirrorCommand.pause` et `.resume`).
- La montre reste le moteur (ADR 0003) : elle applique la demande, et l'écran de l'iPhone suit l'état que la montre lui renvoie.
- Une séance Garmin n'a pas ce bouton : l'iPhone n'a pas de canal pour commander la montre Garmin pendant une activité.

### D4 — Démarrer le dernier sport depuis le cadran (#1050)

- La complication « Démarrer » (circulaire, coin, en ligne) montre le sport choisi en dernier, sur la montre ou l'iPhone, et le démarre d'un appui : elle ouvre `foulee://start`.
- Le lien n'est reconnu que tel quel. Il ne porte aucun paramètre, et ne démarre rien si une séance tourne déjà sur la montre ou si l'iPhone y montre la sienne.
- La complication se recharge quand le sport choisi change.

### D5 — Partager une séance en image (#1052)

- « Partager » dans le détail d'une séance propose une image carrée ou au format story. L'image porte le sport, le jour, deux ou trois chiffres du sport (ADR 0027) et la signature Foulée.
- **Mise à jour du 25/12/2026** (audit du 24/12/2026, ADR 0041) : l'image 4:5 s'appelle « Portrait » (#1592). Le réglage « Parcours partagé » est dans Réglages › Affichage (#1596).
- Le parcours est dessiné sans carte (`RouteSketch`) : une ligne nord en haut, ses proportions gardées. Sans tuiles, sans nom de lieu ni coordonnées. Une séance sans parcours montre l'icône de son sport.
- **Mise à jour (#1236, décision du propriétaire du 15/12/2026)** : l'image montre maintenant le parcours sur la carte, comme le détail d'une séance. C'est un instantané d'Apple Plans (`MKMapSnapshotter`), cadré comme le détail (`RouteLine.rect(fitting:)`), avec chaque portion dans la couleur de son sport. Départ et arrivée y figurent par défaut. Sans réseau, l'image retombe sur le tracé seul.
- **Ce que l'image montre se choisit (#1237, #1238, épic #1235)** :
  - Réglages › Apparence › « Parcours partagé » : « Carte complète » (par défaut), « Départ et arrivée masqués » (les 200 premiers et derniers mètres retirés du tracé comme du cadre de la carte, `SharedRoute` ; un rayon depuis l'audit du 23/12/2026, voir plus bas), ou « Tracé seul ».
  - Dans la feuille de partage, le fond se change pour ce partage : « Carte », « Sans carte » ou « Photo ». La photo passe par le sélecteur du système (`PhotosPicker`) : aucune autorisation Photos, l'app ne voit que la photo choisie et ne la garde pas.
  - L'image met la distance en face du titre, puis une rangée : la durée, l'allure ou la vitesse, le dénivelé, les calories (`SessionFigures.share`).
- **Mise à jour (audit du 23/12/2026, épic [#1451](https://github.com/getfoulee/foulee/issues/1451))** :
  - « Départ et arrivée masqués » retire aussi tout point à moins de 200 m à vol d'oiseau du départ ou de l'arrivée, en plus des 200 premiers et derniers mètres du tracé. Une boucle qui repasse devant la porte, des tours de pâté de maisons ou la dérive du GPS sur le seuil ne dessinent plus le domicile. La ligne est coupée là où des points manquent, pour qu'aucun trait ne traverse la zone cachée ; les pastilles des kilomètres suivent la même règle (#1452).
  - Avec « Tracé seul », le fond « Carte » n'est plus proposé dans la feuille de partage : il montrait la carte entière, départ et arrivée compris (#1452).
  - « Photo » sans photo montre « Choisir une photo » à la place de l'aperçu, et « Partager » n'apparaît qu'une fois la photo choisie ; une photo illisible dit « Photo illisible. Choisis-en une autre. » (#1455).
  - À vérifier sur un appareil : une vraie boucle qui repasse devant chez soi.
- L'image est dessinée sur l'iPhone et ne part que par la feuille de partage d'iOS. Le Bilan partagé (ADR 0004) et la séance partagée utilisent le même rendu.

### D6 — Annoncer chaque kilomètre à voix haute, sur la montre (#1051)

- Réglages › Objectifs › « Annonces vocales » › « Annoncer les kilomètres et les étapes » (« Annoncer chaque kilomètre » en 1.66). C'est désactivé par défaut, et le réglage passe à la montre avec les autres.
- À chaque kilomètre de course ou de marche, la montre dit le kilomètre et son temps (« Kilomètre 2 en … »), dans les écouteurs. La musique baisse le temps de l'annonce.
- La montre annonce aussi la pause (« Séance en pause »), la reprise (« Reprise ») et chaque étape d'intervalle, son nom et son but (« Effort, 1 minute et 30 secondes », « Récup, 400 m ») : même réglage (#1143). Une étape ouverte, qui finit sur « Suivant », ne dit que son nom.
- La montre parle elle-même, sans l'iPhone.
- **Une séance iPhone parle aussi** (#1143) : chaque kilomètre, la pause et la reprise, avec les mêmes mots et le même réglage. Le mode d'arrière-plan `audio` laisse entendre les annonces écran verrouillé ; l'app ne joue rien d'autre. Une séance reprise après un relancement de l'app n'annonce pas ses kilomètres, car le début lui manque.
- **Un seul appareil parle** : celui qui enregistre la séance. Pendant une séance de la montre, l'iPhone n'en montre que le miroir et ne parle pas ; pendant une séance de l'iPhone, la montre n'est qu'une télécommande. La voix passe par les écouteurs Bluetooth connectés à cet appareil quand il y en a. Les deux apps partagent la même voix (`SpokenAnnouncer`, dans FouleeHealth), qui rend le son aux autres apps après chaque annonce (#1182).

### D7 : Enregistrer dans Santé le parcours d'une sortie iPhone (#1046, accord du propriétaire du 28/12/2026)

- Foulée demande une autorisation d'écriture de plus, les parcours de séance (`HKSeriesType.workoutRoute()`), dans la même feuille Santé. Une app déjà installée la demande à la prochaine ouverture de l'accueil.
- L'iPhone garde des positions entières (`LocationFix`, comme la montre), et non plus les seules coordonnées. À l'arrêt, le fichier du parcours est copié dans `UnsavedRoute/` à côté de la sortie : les trois chemins (session, enregistrement sans session, sortie gardée reprise au lancement) donnent le même parcours à Santé.
- Un parcours refusé ou trop long à écrire coûte la carte, jamais la sortie. Le délai d'enregistrement de l'iPhone passe de 20 à 40 s : l'écriture du parcours peut en prendre 20 une fois la séance dans Santé, et un abandon à ce moment l'aurait enregistrée deux fois.
- À vérifier sur un appareil : la demande d'autorisation après une mise à jour, la carte dans le détail et dans l'app Forme.

### D8 : Retirer aussi les mesures que Foulée a écrites (#1145, accord du propriétaire du 29/12/2026)

- « Supprimer la séance » lit les pas, la distance, l'énergie et la fréquence cardiaque que Santé rattache à la séance, et ne garde que ceux dont la source est Foulée. S'il y en a, iOS demande l'autorisation d'écrire ces types, à ce moment et nulle part ailleurs.
- Un refus, ou une mesure que Santé garde, n'empêche jamais la séance de partir.
- **Limite** : Foulée n'écrit aucune mesure elle-même. Sur la montre, c'est le collecteur d'Apple (`HKLiveWorkoutBuilder`) qui les range, et la documentation ne dit pas sous quelle source. Si Santé les attribue à l'Apple Watch, une app n'a pas le droit de les supprimer : rien n'est alors demandé, et elles restent. À vérifier sur un appareil.

## Hors de cette épic

- Import vers Strava : impossible (Strava n'importe pas une séance tierce depuis Santé).
- Live Activity pour rafraîchir les widgets : refusée.

## Conséquences

- Une mesure que Santé attribue à la montre elle-même reste après la suppression (D8).
- Ces gestes restent à vérifier sur appareil :
  - l'annonce dans les écouteurs ;
  - l'appui sur la complication ;
  - la suppression depuis l'iPhone d'une séance écrite par la montre ;
  - la pause demandée par l'iPhone pendant une vraie sortie.
