# ADR 0028 — Le renfo en salle : séries lancées à la main, salles, repos ou autre exercice

- **Statut** : acceptée (2026-12)
- **Issues** : [#977](https://github.com/getfoulee/foulee/issues/977), épic [#979](https://github.com/getfoulee/foulee/issues/979) — [#980](https://github.com/getfoulee/foulee/issues/980) à [#985](https://github.com/getfoulee/foulee/issues/985), [#994](https://github.com/getfoulee/foulee/issues/994) à [#997](https://github.com/getfoulee/foulee/issues/997)
- **Complète** : ADR 0023 (renfo, intervalles, routines)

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

## Conséquences

- **Ce qui ne se vérifie qu'en salle** : le geste « Commencer la série » au bon moment, la vibration de fin de repos, la lecture des disques sur une vraie machine.
- **Hors périmètre** : superséries dans une routine, modification d'une salle depuis la montre, détection de la salle par la position.
