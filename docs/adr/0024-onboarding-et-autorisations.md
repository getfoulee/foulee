# ADR 0024 — Un onboarding court, et chaque autorisation au moment où elle sert

- **Statut** : acceptée (2026-12). Santé, le poids et Mouvements se demandent à l'installation, et la position s'annonce avant sa feuille : voir [ADR 0035](0035-audit-ux-iphone.md) D8.
- **Issues** : épic [#922](https://github.com/getfoulee/foulee/issues/922) — [#923](https://github.com/getfoulee/foulee/issues/923), [#757](https://github.com/getfoulee/foulee/issues/757), [#924](https://github.com/getfoulee/foulee/issues/924), [#925](https://github.com/getfoulee/foulee/issues/925), [#926](https://github.com/getfoulee/foulee/issues/926), [#927](https://github.com/getfoulee/foulee/issues/927)
- **Complète** : ADR 0015 (iPhone Duo), ADR 0016 (une nouvelle installation ne voit pas « Nouveautés »), ADR 0020 (sélecteur de sport)

## Contexte

L'onboarding datait de l'app de marche du midi : « Une sortie par jour ouvré », « Détection auto via ta montre », une fenêtre de marche avec un rappel juste avant, et un écran qui demandait Santé, la position et les notifications d'un coup, à côté d'un interrupteur « Montre » qui ne faisait rien. La montre, elle, ouvrait directement la demande d'accès à Santé.

## Décisions

### D1 — Quatre écrans, une idée chacun

- **Accueil** : chaque sport compte pour la série, la montre enregistre (course, vélo, renfo, intervalles…), un objectif simple.
- **Tes sports** : les favoris (ADR 0020).
- **Ton objectif** : les jours actifs et les minutes par jour. Pas de créneau horaire : une nouvelle installation n'en a pas (#929), il se choisit ensuite dans Réglages. Les clés `walkWindow*` ne changent pas, et une installation existante garde ses rappels.
- **Santé & ta montre** : l'accès à Santé, puis l'Apple Watch (Foulée s'y installe, les séances y démarrent, l'iPhone suit), le guide Garmin, et l'iPhone seul pour qui n'a pas de montre. « Ta montre » est la seconde moitié de ce dernier écran plutôt qu'un cinquième.

### D2 — Chaque autorisation au moment où elle sert

- **Santé** : pendant l'onboarding, seule demande qui y reste ; rien ne marche sans elle. Les types de base seulement (pas, distance à pied, minutes, énergie, fréquence cardiaque, séances, parcours, eau).
- **Position** : au premier départ d'une sortie qui trace un parcours, plus au lancement. La météo de l'accueil attend cette autorisation.
- **Notifications** : après la première séance, enregistrée sur l'iPhone ou trouvée dans Santé (`NotificationPromptGate`, clé `permissions.notificationsAfterFirstSession`, propre à l'appareil). Avant, les rappels ne demandent rien ; « Activer » dans Réglages demande quand on le touche.
- **Distance d'un sport** (vélo, natation, glisse) : la première fois qu'une séance de ce sport apparaît dans le Bilan, qui relit ensuite. Sur la montre, les types d'un sport sont demandés à son premier départ, ceux de la marche et de la course ensemble puisqu'une sortie passe de l'une à l'autre.
- Une installation qui avait déjà tout accordé ne voit aucune nouvelle feuille.

### D3 — La montre dit bonjour une fois

- Au premier lancement, un écran court dit ce que la montre enregistre et que l'iPhone suit ; une tape sur « Continuer » mène à l'accueil, qui demande Santé. Une installation qui avait déjà répondu à Santé ne le voit pas.

### D4 — Les personnes déjà installées ne refont pas l'onboarding

- Elles découvrent le reste par « Nouveautés » (ADR 0016).

## Conséquences

- **Ce qui ne se vérifie que sur appareil** : l'ordre réel des feuilles d'autorisation (position au premier départ, notifications après la première séance), la feuille Santé d'un nouveau sport dans le Bilan, l'accueil de la montre sur une installation neuve.
- **Captures** : la capture de revue `13_onboarding` et les captures App Store sont à refaire à la prochaine version (`tools/capture_screenshots.sh`).
