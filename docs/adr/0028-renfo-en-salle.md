# ADR 0028 — Le renfo en salle : séries lancées à la main, salles, repos ou autre exercice

- **Statut** : acceptée (2026-12)
- **Issues** : [#977](https://github.com/getfoulee/foulee/issues/977), épic [#979](https://github.com/getfoulee/foulee/issues/979) — [#980](https://github.com/getfoulee/foulee/issues/980) à [#985](https://github.com/getfoulee/foulee/issues/985), [#994](https://github.com/getfoulee/foulee/issues/994) à [#997](https://github.com/getfoulee/foulee/issues/997) ; parcours à la montre : épic [#1032](https://github.com/getfoulee/foulee/issues/1032) — [#1033](https://github.com/getfoulee/foulee/issues/1033) à [#1036](https://github.com/getfoulee/foulee/issues/1036)
- **Complète** : ADR 0023 (renfo, intervalles, routines) ; **remplace** ADR 0023, D3, pour le départ d'un renfo libre (« Planifier » et « Exercice libre »)

## Contexte

Une vraie séance en salle a montré quatre défauts. La série démarrait toute seule, au début de la séance et à la fin de chaque repos : le trajet jusqu'à la machine comptait comme effort. Il manquait des machines courantes (leg curl allongé ou assis, machine à squat, squat à la barre guidée). Le poids à vide d'une barre ou d'un plateau change d'une salle à l'autre, et il fallait calculer le total de tête. Enfin « Série terminée » lançait toujours un repos, alors que certaines séances alternent deux exercices sans pause, le dos reposant les pecs.

## Décisions

### D1 — Une série ne démarre jamais toute seule (#977)

- `StrengthSetTracker` a une phase `ready` : la séance attend « Commencer la série » au début, à la fin d'un repos et après une reprise de l'app. Rien n'est supposé en cours.
- À la fin du repos, la montre vibre puis compte le temps écoulé depuis la fin du repos (« Repos terminé »). Pendant le repos, le même bouton coupe le repos et lance la série (il remplace « Passer »).
- Le temps d'effort d'une série ne contient donc plus le trajet entre deux machines.

### D2 — Repos ou autre exercice, une fois la série terminée (#981)

- Dans une séance libre, « Série terminée » mène à un choix : « Repos 1:30 » (le repos choisi) ou « Autre exercice ». Pas le mot « enchaîner ».
- Le repos compte depuis la fin de la série, pas depuis le geste.
- « Autre exercice » choisit l'exercice de la série suivante, qui attend « Commencer la série » sans repos. Un exercice déjà fait dans la séance reprend les répétitions et la charge de sa dernière série ; sinon, celles de sa dernière séance.
- Une routine garde son propre repos, sans question : les superséries écrites dans une routine sont hors périmètre.

### D3 — Les salles se préparent sur l'iPhone (#982, #983)

- Une salle porte un nom et un **poids à vide par exercice** (le plateau de la presse à 50 kg, la barre guidée à 15 kg). Réglages › Salles.
- Le carnet des salles part vers la montre dans le contexte d'application, à côté des routines, daté et versionné ; la montre garde le plus récent. Routines et salles partagent un protocole `WatchBook` et un même store côté iPhone.
- **Synchro à sens unique** : on ne modifie pas une salle depuis la montre, comme une routine.
- Clés nouvelles : `gyms` (contexte), `gyms.book` et `strength.gym` (préférences). Aucune clé existante n'a changé.

### D4 — On saisit les disques, on enregistre le total (#984)

- Avant une séance libre, la montre propose « Salle » ; le choix est gardé pour les séances suivantes, routines comprises.
- Quand la salle connaît le poids à vide de l'exercice, la couronne compte les disques ajoutés (« À vide 50 kg », « + 40 kg ») et la série enregistre le **total** (« Total 90 kg ») : progrès, records et volume restent comparables d'une séance à l'autre.
- Sans salle, ou pour une machine qu'elle ne connaît pas, on saisit le total, comme avant.

### D5 — Le catalogue gagne les machines manquantes (#980)

- Leg curl allongé, leg curl assis, machine à squat, squat à la barre guidée, butterfly, sous de nouveaux identifiants. Les identifiants existants ne changent jamais.

### D6 — Une séance libre se déroule de la première machine au récap (#994, #997)

- « Démarrer Renfo » ouvre « Premier exercice » (la salle, les récents, par muscle, un nouvel exercice, « Sans exercice ») ; « Planifier » et « Exercice libre » disparaissent.
- Chaque exercice choisi ouvre « Objectif » : répétitions visées et charge (les disques si la salle connaît le poids à vide), préremplies avec la dernière fois. Pareil après « Autre exercice ».
- Un chrono par phase : en attente, rien ne défile ; pendant la série, son propre chrono depuis 0:00 ; pendant le repos, le compte à rebours. La durée de la séance reste en petit et en gris.
- Après une série, « Fait » (ce qui a été fait, corrigible) et l'objectif de la suivante sont deux boutons distincts. Les chiffres se règlent en grand, à la couronne ou avec « − » et « + ».
- Le récap de fin liste chaque exercice et ses séries.
- La montre inscrit aussi le détail dans la séance Santé (`com.eno33.foulee.workout.sessionDetail`, #995) : l'iPhone le relit si le transfert n'est jamais arrivé, sans écraser une correction faite sur l'iPhone.

### D7 — Une action principale par phase, épinglée en bas ; le chemin le plus fréquent en premier (#1033 à #1036)

- Chaque phase a un seul bouton principal, épinglé en bas de la page comme le veut l'ADR 0008 : « Repos » une fois une série d'une séance libre terminée, « Série terminée » pendant une série, « Commencer la série » pendant un repos ou l'attente d'une série. « Autre exercice », « Fait » et « Objectif » restent dans la page, au-dessus.
- La liste des exercices commence par « Sans exercice », puis les exercices récents, puis « Par muscle » et « Nouvel exercice ». « Sans exercice » est le même libellé partout où il est proposé ; la série qu'il laisse sans nom se lit « Exercice libre ».
- VoiceOver lit l'en-tête de série « Presse à cuisses, série 3 » (« Série 3 » sans exercice), et non le nombre de séries terminées.
- Les boutons « − » et « + » des chiffres font 44 pt de haut, assez pour un doigt ganté.
- La bibliothèque d'exercices, les dernières séries, les salles et le repos choisi sont lus une fois par séance, et relus après une écriture de la montre ou une synchro de l'iPhone, plutôt qu'à chaque mise à jour de Santé.
- Le mot « enchaîner » n'apparaît pas.

### D8 — Le repos en cours se règle et se passe (#1362)

- Pendant le repos, « −15 s » et « +15 s », du même style que les « − » et « + » des charges, déplacent la fin du repos ; le compte à rebours, la vibration des 10 s et celle de la fin suivent. Un repos ne dépasse jamais 10 min après la série.
- « −15 s » qui ramène le repos à zéro, ou « Passer », termine le repos : la séance attend « Commencer la série », rien ne démarre seul (D1). « Passer » ne vibre pas : c'est un geste, pas une fin qu'on ne voit pas venir.
- Dans une séance libre, la nouvelle durée devient le repos des séries suivantes, gardée par pas de 15 s comme tout repos ; la liste « Repos » l'affiche parmi les crans. Une routine garde ses propres repos : le réglage ne vaut que pour le repos en cours.
- « Passer » revient, mais sans lancer la série : D1 reste vrai, le bouton épinglé « Commencer la série » coupe toujours le repos et lance la série.

## Conséquences

- **Ce qui ne se vérifie qu'en salle** : le geste « Commencer la série » au bon moment, la vibration de fin de repos, la lecture des disques sur une vraie machine, les boutons épinglés et « − » / « + » avec des gants, sur un écran de 40 mm.
- **Hors périmètre** : superséries dans une routine, modification d'une salle depuis la montre, détection de la salle par la position.
