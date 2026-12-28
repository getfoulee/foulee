# ADR 0029 — Des séances fiables : un seul arrêt, rien de perdu, tout borné

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#1002](https://github.com/getfoulee/foulee/issues/1002) — [#1003](https://github.com/getfoulee/foulee/issues/1003) à [#1016](https://github.com/getfoulee/foulee/issues/1016), [#1096](https://github.com/getfoulee/foulee/issues/1096) ; D9 : épic [#1447](https://github.com/getfoulee/foulee/issues/1447) — [#1448](https://github.com/getfoulee/foulee/issues/1448), [#1449](https://github.com/getfoulee/foulee/issues/1449) ; D10 : épic [#1570](https://github.com/getfoulee/foulee/issues/1570), [#1572](https://github.com/getfoulee/foulee/issues/1572)
- **Complète** : ADR 0003 (séance partagée iPhone et montre), ADR 0011 (sorties coupées en deux, reprise de la séance), ADR 0014 (fiabilité et diagnostics), ADR 0028 (renfo en salle)

## Contexte

L'audit du 12 décembre 2026 a relevé, dans le moteur des séances, des chemins où une sortie pouvait être enregistrée deux fois, perdre une partie de ce qu'elle avait mesuré, ou rester bloquée. Un double appui sur « Arrêter » sur l'iPhone lançait deux enregistrements. Un crash de la montre perdait les séries de renfo et le parcours. Un arrêt pendant un changement de sport pouvait laisser une seconde séance HealthKit ouverte. Une écriture de métadonnées sans réponse retenait l'écran « Enregistrement… ». Enfin, plusieurs replis silencieux (`try?`) ne laissaient aucune trace.

## Décisions

### D1 — Une séance ne s'arrête qu'une fois (#1003, #1007)

- Sur l'iPhone, `ActiveSessionStore` passe à l'état `stopping` avant tout `await` de `stop()`. Un second « Arrêter », une pause ou une annulation pendant l'enregistrement ne font rien. L'écran reste celui de la sortie, désactivé, jusqu'au résumé.
- Sur la montre, `stop()` attend la fin d'un changement de sport en cours (`legChange`) avant de fermer la séance. Aucun changement de sport ne démarre pendant l'enregistrement. Une sortie ne laisse jamais deux séances HealthKit ouvertes.
- **Mise à jour du 25/12/2026** (audit du 24/12/2026, ADR 0041) : cette attente est bornée par le délai d'enregistrement, 60 s (#1576). Une étape que Santé n'a pas enregistrée au changement de sport garde son builder jusqu'à la fin de la sortie : « Arrêter » l'enregistre avec le reste, et « Réessayer » la reprend si Santé refuse encore. `stop()` et l'échec d'une séance passent par la même séquence de fermeture, `WatchWorkoutStore+Closing.swift` (#1575). Sur l'iPhone, la séance appartient à `SessionOwner`, créé au lancement du processus, et plus à l'écran (#1571).

### D2 — Ce qui est mesuré survit à un crash de la montre (#1004, #1005, #1015)

- La série en cours quand on touche « Arrêter » est une série : elle est fermée et comptée (`StrengthSetTracker.close(at:)`).
- Les séries d'une séance de renfo sont enregistrées à chaque changement, sous la clé `session.strength`, avec la date de début de la portion. Une séance reprise après un crash retrouve ses séries quand cette date correspond.
- Chaque point du parcours est ajouté à un fichier de la sortie (`RouteJournal`, un fichier JSONL dans Application Support, protégé). La reprise le relit. Le fichier est effacé quand une nouvelle sortie démarre ou quand le résumé est quitté. La politique de confidentialité le dit.
- Aucune clé existante n'a changé.

### D3 — Tout ce qui attend le système est borné (#1006, #1007)

- Les métadonnées de fin de séance (dénivelé, détail des séries, descentes) passent par `bounded(sideDeadline)`, comme le dernier instantané vers l'iPhone (ADR 0014, #972). L'offre de miroir aussi. Une réponse qui n'arrive jamais ne bloque plus l'enregistrement.
- **Mise à jour du 25/12/2026** (audit du 24/12/2026, ADR 0041) : le changement de sport de la montre est borné lui aussi, à la fermeture de l'étape comme à l'ouverture de la suivante ; une séance qui s'ouvre après son délai est abandonnée (#1576). Sur l'iPhone, tout ce que « Arrêter » attend a une limite : 5 s pour les pas par activité, la fin de la Live Activity et la relecture du record, 20 s pour la `HKWorkoutSession` et pour l'enregistrement, 10 s pour une commande qui attend la reprise du lancement (#1573).

### D4 — Les données illisibles ne sont jamais écrasées (#1011)

- Si les séries enregistrées sur la montre ne se décodent plus, `SessionDetailStore` en copie une fois les octets bruts sous `watch.sessionDetails.unreadable`, journalise l'échec et n'écrit rien par-dessus.

### D5 — Une montre n'est pas retenue par un iPhone silencieux (#1008, #1009)

- Une séance iPhone affichée sur la montre cède l'accueil après 60 s sans nouvelles, ou après 15 min si elle est en pause, car l'iPhone n'annonce une pause qu'une seule fois. Le bouton « Masquer » ramène tout de suite à l'accueil.
- Dans l'autre sens (#1590, 24/12/2026), l'iPhone ne retient pas non plus une séance que la montre ne raconte plus : `MirrorSilence` (`FouleeDomain`) la tient pour silencieuse après 10 min sans instantané, 15 min en pause. La borne est plus longue que les 60 s de la montre, parce que HealthKit livre les instantanés par lots, à plusieurs minutes d'écart, et elle est celle de la date de péremption de la Live Activity miroir. L'accueil n'annonce plus la séance, l'écran miroir dit « Montre injoignable » et propose « Fermer », la Live Activity est terminée si l'app est au premier plan et se dit périmée sinon. Le premier mot de la montre ramène tout.
- La vibration de fin de repos part quelle que soit la page affichée : le compte à rebours est porté par le pager, plus par la page du repos.

### D6 — La montre suit ce que HealthKit fait de la séance (#1010)

- Une pause ou une reprise venue de la montre elle-même est appliquée au store, donc à l'horloge et à l'écran. Les propres appels du store reviennent aussi par ce chemin et ne changent rien.
- Une fin que rien n'a demandée termine la sortie sur le résumé, avec « Réessayer » (« Séance arrêtée par la montre. »). Ne sont pas concernées la fin d'une portion fermée par un changement de sport ni la fin due à notre propre arrêt.
- L'altimètre s'arrête après un échec de séance et au `reset()`.

### D7 — Les jours sont des jours du calendrier (#1012, #1013)

- « Les N derniers jours » se calcule avec `Calendar.recentDays(_:endingOn:)` (`FouleeDomain`), en jours du calendrier et non en paquets de 24 h. Un passage à l'heure d'été ou d'hiver ne fait plus perdre ou gagner une heure de données.
- Quand l'iPhone enregistre lui-même la séance, il passe par `WorkoutEngine.configuration(for:)`, comme la montre. Un sport d'intérieur est donc enregistré « intérieur ».

### D8 — Un repli laisse une trace (#1014)

- `Logger.fallback(_:_:)` remplace les `try?` du store de séance iPhone et des annonces de sortie. Il rend `nil` comme avant, mais écrit dans la catégorie `session` quelle étape a échoué et pourquoi. Aucune valeur de santé ni position n'est journalisée (ADR 0014).

### D9 — L'iPhone garde une sortie que Santé a refusée (audit du 23/12/2026, épic [#1447](https://github.com/getfoulee/foulee/issues/1447))

- `ActiveSessionStore` garde le `SessionRecord` tant que Santé ne l'a pas. Sur l'écran de fin, « Réessayer » devient le bouton principal et réécrit la sortie, une tentative à la fois, avec les mêmes mots que la montre (#1448).
- Tant que Santé n'a pas la sortie, la célébration, la carte d'objectif et « Voir le détail » sont masqués : l'écran ne félicite pas et ne mène pas au détail « Séance pas encore dans Santé ».
- « OK » après un échec demande d'abord « Abandonner cette sortie ? » (« séance » hors extérieur), « Elle ne sera pas dans Santé. », avec « Abandonner » et « Réessayer ». Pendant l'enregistrement, « OK » et « Voir le détail » attendent, comme « OK » sur la montre ; le titre dit « Enregistrement… » au lieu de « En pause », et la pause et « × » sont masqués.
- Un verre que Santé refuse a sa propre étape, `FailureNotice.Step.logWater` (« Verre non enregistré dans Santé. »), avec « Ouvrir Santé » ; la cause HealthKit est journalisée dans la catégorie `background` (#1449). Les mots de la montre et de Siri ne changent pas.
- À vérifier sur un appareil : un vrai refus de Santé (accès retiré), puis « Réessayer » une fois l'accès rendu.

### D10 : La sortie de l'iPhone est écrite sur disque pendant qu'elle se déroule (audit du 24/12/2026, épic [#1570](https://github.com/getfoulee/foulee/issues/1570), [#1572](https://github.com/getfoulee/foulee/issues/1572))

- `RouteJournal` vit dans FouleeDomain et sert aux deux appareils : les deux y écrivent des positions complètes (`LocationFix` ; l'iPhone n'écrivait que des coordonnées avant #1046). Le fichier de la montre n'a changé ni de place ni de format.
- `OutingJournal` (FouleeDomain) écrit la sortie de l'iPhone dans `Application Support/OutingJournal/` : `underway.json` (début, sport, totaux, pauses), `Route/` (le parcours) et `Unsaved/` (une sortie terminée par fichier). Chaque fichier porte une version ; un fichier abîmé est supprimé, avec une ligne de log sans chiffre de santé. Un fichier écrit par une autre version est lu tel quel, les champs absents prenant leur valeur par défaut ; s'il ne se décode pas, il reste sur le disque (#1721, 26/12/2026). Aucune clé `UserDefaults` n'a changé.
- `OutingJournalWriter` écrit toutes les 10 secondes, et tout de suite au départ, à chaque pause, à chaque reprise et à l'arrêt. Un kill perd donc au plus dix secondes de distance, de dénivelé et de parcours. L'écriture se fait là où elle est appelée : une écriture en retard ne peut pas faire réapparaître une sortie rangée.
- À la reprise (`adopt`), la distance, le dénivelé, le poids et le parcours viennent du journal quand sa date de début est celle de la session, à la seconde près. La durée et l'état de pause restent ceux de la session HealthKit ; les pas restent ceux du podomètre, et ceux du journal seulement s'il ne répond pas.
- Une sortie en cours qu'aucune session ne reprend (iPhone redémarré, session refusée) devient une sortie terminée à sa dernière écriture.
- Une sortie terminée reste dans `Unsaved/` jusqu'à ce que Santé l'ait. Au lancement, `saveKeptOutings()` l'enregistre sans écran, après avoir vérifié que Santé n'a pas déjà une sortie avec le même début et la même fin ; si Santé ne peut pas être lu, rien n'est tenté. « Abandonner » sur l'écran de fin efface le fichier : la sortie n'est pas enregistrée au lancement suivant.
- À vérifier sur un appareil : un vrai kill en pleine sortie, puis la reprise ; l'écriture écran verrouillé ; un iPhone redémarré en pleine sortie.

## Conséquences

- Les tests couvrent chaque décision avec des stubs et une horloge injectée. Les cas d'arrêt concurrent retiennent l'appel système à l'aide de verrous de test (`finishHold`, `metadataHold`).
- `Deadline.run` reprend l'appelant depuis la tâche qui exécute l'appel. Cette tâche garde le handle de séance un instant de plus. Les tests attendent donc sa libération en quelques tours au lieu de la vérifier aussitôt (#1096).
- **Rien n'a été vérifié sur un vrai appareil** au moment de la décision : crash de la montre en pleine séance, vibration avec le poignet baissé, arrêt pendant un changement de sport, app iPhone tuée en cours de séance, pause par les boutons de la montre, et changement d'heure réel.
