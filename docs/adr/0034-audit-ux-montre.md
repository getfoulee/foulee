# ADR 0034 — La montre après l'audit UX : chaque geste répond, tout se lit d'un coup d'œil

- **Statut** : acceptée (2026-12)
- **Issues** : épic [#1321](https://github.com/getfoulee/foulee/issues/1321) — [#1322](https://github.com/getfoulee/foulee/issues/1322) à [#1333](https://github.com/getfoulee/foulee/issues/1333)
- **Complète** : ADR 0002 (D12, garder le sport), ADR 0008 (interface de la montre), ADR 0026 (D4 et D5, retours immédiats et vocabulaire haptique)
- **Remplace** : la table des pages de l'ADR 0008 D3 et sa règle « une nouvelle page s'ajoute après Plan » (D3 ci-dessous)

## Contexte

L'audit UX/UI du 17/12/2026 sur la 1.71, validé en entier par le propriétaire le même jour, relevait 38 points sur la montre. Les bases tenaient (contrôles de 52 pt, Always On, VoiceOver, complication « Démarrer »), mais :

- rien ne bougeait entre « Démarrer » et l'écran de séance, et un échec s'affichait trois tours de couronne plus bas ;
- une bascule marche/course n'était ni dite ni annoncée à VoiceOver, et on ne pouvait pas corriger un sport mal détecté ;
- « Enregistrement… » bloquait tous les écrans jusqu'à une minute, et « Terminer » jetait une sortie non enregistrée sans demander ;
- le double tap n'était utilisé nulle part, et rien ne verrouillait l'écran hors natation ;
- la cadence était une moyenne affichée comme du direct, le sport détecté s'écrivait en 10–11 pt ;
- l'eau était à quatre balayages de « Séance », derrière une page « Jambes » qui redisait le récapitulatif.

Le principe de l'épic : **chaque action répond dans l'instant** (ADR 0026 D4), **chaque résultat se sent** (D5), **l'action principale est en bas, épinglée** (ADR 0008 D1), et on retouche dans le design actuel.

## Décisions

### D1 — Un démarrage qui se voit, l'erreur au-dessus du bouton (#1322)

- Pendant que la montre demande Santé et ouvre la séance, le bouton épinglé dit « Démarrage… » avec une roue à côté du sport, ignore un second toucher, et VoiceOver lit « Démarrage : <sport> ». Depuis « Autre sport », le choix reste à l'écran, grisé, sous un titre « Démarrage… ».
- Tout départ vibre (`.start`) dès qu'il commence : accueil, choix du sport, piscine, première série, plan d'intervalles, iPhone ou Siri. L'écran de séance garde sa propre vibration à l'apparition : un départ réussi vibre deux fois à une seconde d'écart, à juger au poignet.
- Un échec s'affiche **juste au-dessus de « Démarrer »**, sur un fond sombre arrondi, trois lignes au plus, avec la vibration `.error`. Un nouveau départ efface l'ancienne erreur.

### D2 — Le résumé tout de suite, l'enregistrement en fond (#1324, #1325)

- « Arrêter » montre le résumé **aussitôt**, avec les chiffres déjà connus. Une ligne sous « Bravo » suit l'enregistrement : « Enregistrement… » avec une roue, puis « Dans Santé », et « 13 j d'affilée » dessous quand l'iPhone a envoyé la série (lu « Série de 13 jours »).
- « OK » (et son double tap) attend la réponse de Santé : un échec ne peut jamais être fermé sans être vu. La vibration `.success` ou `.error` joue quand Santé répond, pas quand le résumé apparaît.
- Après un échec, l'action secondaire dit « Annuler la séance » et demande d'abord : « Annuler la séance ? » · « Elle ne sera pas dans Santé. » · « Annuler la séance » · « Réessayer ». « Réessayer » ne lance qu'un essai à la fois : pendant l'essai, le bouton épinglé affiche une roue et « Enregistrement… », et « Annuler la séance » est grisé.
- **Mise à jour du 25/12/2026** (audit du 24/12/2026, ADR 0041) : après un échec, l'action secondaire dit « Abandonner » et demande « Abandonner cette sortie ? » (« séance » hors extérieur), les mots de l'iPhone ; « Réessayer » porte le rôle d'annulation, pour que watchOS n'ajoute pas son propre « Annuler » (#1580). « Annuler la séance » reste le mot de la page « Contrôles » pendant la séance, et de la ligne grisée décrite plus bas.
- Après un enregistrement réussi, le résumé se ferme par « OK », plus par « Terminer » (glossaire du README). Pendant la séance, « Annuler la séance » affiche « Annulation… » seul.
- Le dernier état part à l'iPhone en même temps que le dénivelé et le détail de la séance, mais toujours avant la fin de la séance HealthKit : l'envoi exige une séance vivante.

### D3 — Cinq pages, l'eau à deux balayages (#1331)

| Contrôles | **Séance** | Musique | Journée | Plan |
| --- | --- | --- | --- | --- |
| Arrêter, Pause, Verrouiller, Garder | page d'ouverture | « À l'écoute » | série, objectifs, « J'ai bu » | parcours, sports avec tracé seulement |

- **La page « Jambes » disparaît.** Le détail par sport reste sur le récapitulatif ; la page redisait en cours de route ce que le résumé et l'iPhone disent mieux.
- **Journée vient juste après Musique** : l'eau est à deux balayages de « Séance » pour tous les sports, au lieu de quatre. Musique reste à un balayage, comme dans Exercice.
- **Plan ferme la rangée**, parce qu'il n'existe que pour les sports qui suivent un parcours. Contrepartie acceptée : pour une marche ou une course avec GPS, le plan passe de deux à trois balayages.
- Cela remplace la table de l'ADR 0008 D3. La séance de l'iPhone vue au poignet garde son ordre (Contrôles, Séance, Plan).

### D4 — Les actions épinglées partout, « Autre sport » en haut (#1330)

- L'accueil a un bouton « Autre sport » dans la barre du haut : les sports sont à un toucher, sans faire défiler les chiffres. Le bouton en fin de défilement reste.
- Avec « Intervalles » activé, les sports qui n'en ont pas (natation en piscine et en eau libre, triathlon, glisse : `IntervalPlan.isOffered`) sont grisés au lieu de démarrer sans intervalles en silence ; VoiceOver dit « Pas d'intervalles pour ce sport ».
- « Démarrer » est épinglé en bas du plan d'intervalles. En renfo, « Prêt » (objectif) et « Valider » (série faite) sont épinglés en bas de la saisie, et « La dernière fois : … » ouvre l'écran, au-dessus des chiffres qu'il a préremplis. Rien ne démarre tout seul.
- En pause pendant un renfo, l'action épinglée devient « Reprendre » dans toutes les phases (série, repos, attente), au lieu de disparaître ou d'être grisée.

### D5 — Le double tap fait l'action épinglée, « Verrouiller » à la demande (#1326)

- **Le double tap des doigts lance l'action épinglée de l'écran** : « Démarrer », « Série terminée », « Commencer la série », « Repos », « Suivant » d'un intervalle ou d'une transition de triathlon, « OK » du résumé, « Réessayer » après un échec. **Un seul raccourci par écran** : les « Suivant » de Contrôles n'en ont pas, celui de « Séance » suffit.
- **« Verrouiller »** est un bouton rond dans Contrôles, **sous** « Arrêter » et « Pause », pour tous les sports : trois boutons de 52 pt ne tiennent pas côte à côte sur un 40 mm, et c'est là qu'Exercice range son verrou. Il pose le même verrou d'eau que la natation ; VoiceOver indique « Tourne la couronne pour déverrouiller ». Il est grisé pendant l'enregistrement.
- Cela complète l'ADR 0008 D4 : la rangée « Arrêter », « Pause » reste la même, le verrou s'ajoute dessous.

### D6 — Le sport détecté se dit, et se garde (#1323, #1329)

- **Une bascule confirmée est dite** par le nom du nouveau sport (« Course », « Marche », ou tout autre sport détecté, étapes de triathlon comprises), après une seconde de tenue : une bascule défaite dans la seconde ne bégaie pas. La vibration reste immédiate.
- **Une seule voix à la fois** : l'annonceur dans les écouteurs si « Annoncer les kilomètres et les étapes » est activé sur l'iPhone, VoiceOver sinon. Les deux ensemble parleraient l'un sur l'autre.
- **« Garder : Course »** (ou « Garder : Marche ») dans Contrôles arrête les bascules jusqu'à la fin de la sortie, **« Détection auto »** rend la main à la montre. La règle et ses limites sont dans l'ADR 0002 D12 ; le choix est vibré et dit (« Course gardée », « Détection auto ») par la même voix.

### D7 — Se lire à bout de bras (#1328)

- Les légendes de « Séance » (sport détecté, unités, « Séance ») passent de 10–11 pt à 13 pt (12 pt en 40/41 mm) ; le chiffre du sport cède 1 à 2 pt (38 → 36 pt, 31 → 30 pt). Le « Z4 » de la courbe suit.
- Après un changement de sport, les km du sport disent « km de course » ou « km de marche » (la portion vélo d'un triathlon garde « km de l'étape »), et VoiceOver lit « 2,4 kilomètres de course ».
- **La cadence (« pas/min ») est celle du podomètre pour la portion en cours** : elle bouge quand on accélère. Sans valeur fraîche, la moyenne de la sortie la remplace, comme avant.
- Sans zones de fréquence cardiaque, la courbe court seule sur une piste pâle, au lieu de cinq bandes grises égales (ADR 0008 D7), et rien n'est dessiné avant deux relevés. Avec un plan d'intervalles sur un 40/41 mm, la courbe est masquée pour que le compte à rebours et le tableau tiennent.

### D8 — L'eau au poignet répond, s'annule, et se note sans ouvrir l'app (#1327)

- « J'ai bu » vibre aussitôt et se grise jusqu'à la réponse de Santé : un second toucher ne note plus un second verre.
- Pendant 5 s, la carte dit « Verre noté : +250 ml » avec « Annuler » **sous** « J'ai bu », jamais à sa place (VoiceOver : « Annuler le verre »). Si Santé refuse, la carte dit « Verre non retiré — retire-le dans Santé ».
- **Deux Contrôles watchOS 26** (Centre de contrôle et Smart Stack) : « J'ai bu » note un verre sans ouvrir l'app, « Démarrer » ouvre Foulée sur le dernier sport. Ils reprennent `LogWaterIntent` et `StartOutingIntent` ; le Contrôle « Démarrer » est statique, pour ne pas recharger son icône à chaque changement de sport. Aucun droit, groupe d'apps ni clé Info.plist en plus.
- Pendant une sortie, le rappel d'eau affiché par la montre est une bannière silencieuse ; au repos, il sonne comme avant. Un rappel relayé par l'iPhone suit les réglages du système.
- La phrase de confirmation partagée par Siri, les Contrôles, l'iPhone et la montre suit le glossaire : « Verre noté : +250 ml ».

### D9 — Les cas limites ont leur mot (#1332)

- **Batterie faible** : à 10 %, une sortie tape le poignet une fois et affiche « Batterie faible : ta sortie s'arrêtera à 5 % » (« ta séance » en salle ou en piscine) par-dessus toutes les pages pendant 5 s ; la phrase est dite par l'annonceur, ou postée à VoiceOver. Une fois par sortie ; une batterie déjà sous 5 % arrête la sortie sans avertissement, comme avant (ADR 0014).
- **« Séance reprise »** s'affiche 5 s après une reprise de séance (app relancée en pleine sortie, ADR 0011), avec la vibration `.success` au lieu de rejouer celle du départ. Un toucher ferme ces deux bandeaux.
- Sur les contrôles de la séance de l'iPhone, une roue (VoiceOver : « Envoi à l'iPhone ») tourne pendant l'envoi d'une commande, et « iPhone injoignable. Rapproche-le de ta montre. » s'affiche aussi sous les boutons qui l'ont envoyée.
- L'accueil de la première ouverture ajoute « Annonces vocales et favoris : dans Foulée sur ton iPhone. » Position et Mouvements sont demandés juste après Santé, sans être attendus : le premier départ ne s'arrête plus pour les demander.
- Une fois une partie de la sortie enregistrée, « Annuler la séance » reste visible mais grisé, avec « Une partie est déjà dans Santé » dessous.

## Règle pour les écrans à venir

- **Une action se voit et se sent dans l'instant** : roue ou texte qui change, vibration au début ; un second toucher pendant l'action ne fait rien.
- **Un résultat se sent quand il est connu** (`.success`, `.error`), pas quand l'écran apparaît. Un échec s'affiche à côté du bouton qui l'a causé.
- **L'action épinglée répond au double tap**, et c'est le seul raccourci de l'écran.
- **Un geste qui perd des données demande d'abord**, et dit ce qui sera perdu (« Elle ne sera pas dans Santé. »).
- **Une nouvelle page de séance s'ajoute en fin de rangée**, jamais entre Contrôles, Séance, Musique et Journée.
- **Une annonce passe par une seule voix** : l'annonceur si les annonces sont activées, VoiceOver sinon.

## Conséquences

- **Le jeu de captures App Store de la montre passe à trois planches** : `watch-01-today`, `watch-02-session`, `watch-04-hydration`. `watch-03-jambes` est retirée de la capture et du composeur ([docs/RELEASE.md](../RELEASE.md)). Les fichiers gardent leurs numéros : l'ordre de la boutique ne change pas.
- **Les captures de test** de « Séance » ont été refaites (#1328), avec une de plus : une course après une marche, avec la fréquence cardiaque et sans zones. Aucune ne montre la page « Jambes ».
- **Restent à vérifier au poignet** : la double vibration d'un départ réussi (D1), le double tap sur appareil (D5), le rappel d'eau silencieux pendant une sortie (D8), l'avertissement batterie (D9).
