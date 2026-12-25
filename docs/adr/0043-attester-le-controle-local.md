# ADR 0043 : Attester le contrôle local : une version part d'un commit vérifié sur un Mac ou par la CI

- **Statut** : acceptée (2026-12)
- **Issue** : [#1696](https://github.com/getfoulee/foulee/issues/1696)
- **Complète** : ADR 0039 (vérifier sans runner fiable)

## Contexte

Depuis le 24/12/2026 le job macOS « Apple » ne rend plus de verdict régulier sur `main`. Les mesures prises sur ses runs :

- Le runner hébergé (3 cœurs, 7 Go) met environ dix minutes à lancer l'hôte de test avant le premier test, sur l'iPhone comme sur la montre.
- Une étape de test coupée par son délai laisse un simulateur en vie, et les étapes suivantes dépassent leurs propres délais.
- Le job n'obtient parfois aucun runner.

Les versions 1.75.0 et 1.76.0 sont parties avec la dérogation de l'ADR 0039, sur la foi de `tools/check_build.sh --periphery --tests` passé sur le Mac du propriétaire. La dérogation dit pourquoi on se passe de la CI ; elle ne dit pas, sur le commit, ce qui a été vérifié.

## Décisions

### D1 : Le contrôle local s'atteste sur le commit

`tools/attest_local_check.sh` lance `tools/check_build.sh --periphery --tests` sur le commit extrait et, si tout passe, pose sur ce commit le statut GitHub « Local check », avec la version de Xcode et le nombre de tests. GitHub garde qui l'a posé et quand.

Le script refuse d'attester ce qu'il n'a pas vérifié : les fichiers suivis doivent être ceux du commit, avant et après le contrôle, et le commit doit être sur GitHub.

### D2 : La garde de release accepte l'attestation comme le job « Apple »

`tools/release_gate.sh` lit, pour le commit du tag puis pour les précédents quand le job a été sauté, d'abord le statut « Local check », ensuite le job « Apple ». Un commit attesté passe sans attendre la CI. Un commit ni attesté ni vert est refusé, comme avant, et la garde ne remonte pas au-delà d'un commit dont le job a échoué.

La liste vérifiée est la même des deux côtés : SwiftLint, les tests du domaine, les deux builds, les textes des Info.plist, les catalogues, Periphery, les tests iPhone, les instantanés et les tests de la montre. L'essai de fumée n'en fait pas partie, ni d'un côté ni de l'autre.

### D3 : La dérogation reste, pour le reste

`-f derogation="…"` sert encore quand ni la CI ni un Mac n'ont pu vérifier, avec son motif dans le résumé du run. Elle ne devrait plus servir pour un runner en panne.

### D4 : Le job hébergé est rendu plus tolérant, sans en attendre la fiabilité

Spotlight est arrêté sur le runner, l'horloge de test des suites y passe la main quatre fois au lieu de vingt (`TASK_MEGA_YIELD_COUNT`, en CI seulement), les étapes de test ont 50 et 45 minutes, et les simulateurs sont éteints avant les étapes qui n'en ont pas besoin.

## Conséquences

- Qui peut pousser sur le dépôt peut poser le statut. Les tags de version restent réservés aux administrateurs (ruleset « Release tags ») : l'attestation ne donne pas le droit de publier.
- L'attestation vaut pour un commit exact. Un commit de plus sur `main`, même de documentation, se lit comme avant : la garde remonte au commit précédent quand le job « Apple » a été sauté, et demande une attestation ou un job vert sinon.
- Un runner auto-hébergé sur le Mac du propriétaire rendrait à la CI son verdict à chaque fusion. Ce n'est pas fait : c'est un service installé sur sa machine, à décider par lui.
