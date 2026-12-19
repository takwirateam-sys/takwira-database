# TAKWIRA — Fonctionnement fonctionnel des réservations

> Document vivant basé sur le code mobile, le back-office et les fonctions SQL observées le 19 décembre 2026. Les comportements décrits sont ceux du code inspecté ; les tests de bout en bout restent à effectuer.

## 1. Résumé métier

Un match possède deux capacités indépendantes :

- `capacity` : nombre maximal de joueurs dont la réservation est confirmée.
- `waitlist_capacity` : nombre maximal de joueurs autorisés à attendre une place.

Exemple pour un match 8v8 : capacité principale de 16 joueurs, liste d'attente de 5 joueurs. Les 16 premiers obtiennent `confirmed`. Les 5 suivants au maximum peuvent obtenir `waitlisted`. Le 22e joueur est refusé.

La liste d'attente n'est pas une deuxième équipe et ne garantit pas une place. Les joueurs en attente ne sont pas inclus dans le nombre de participants confirmés et ne doivent pas être acceptés au contrôle QR.

## 2. Statuts d'une réservation

| Statut | Signification | Occupe une place principale ? |
|---|---|---:|
| `confirmed` | Place attribuée | Oui |
| `waitlisted` | En attente d'une place | Non |
| `cancelled` | Réservation annulée | Non |

Chaque réservation conserve une référence unique, le prix enregistré au moment de la réservation, le joueur, le match et les dates de création/mise à jour.

## 3. Création d'une réservation

L'application mobile appelle la RPC `create_match_reservation(p_match_id)`. La logique métier est centralisée dans PostgreSQL.

Conditions vérifiées :

1. L'utilisateur doit être authentifié.
2. Le match doit exister, être `published` et ne pas avoir commencé.
3. Le paiement doit être `on_site` dans le code SQL actuel.
4. Le joueur ne doit pas déjà avoir une réservation active (`confirmed` ou `waitlisted`) sur ce match.
5. Le joueur ne doit pas avoir une autre réservation `confirmed` sur un match publié dont les horaires chevauchent ce match.
6. La fonction compte les réservations confirmées.
7. Si le nombre est inférieur à `capacity`, le statut créé est `confirmed`.
8. Sinon, elle compte les réservations en attente. Si ce nombre est inférieur à `waitlist_capacity`, le statut créé est `waitlisted`; sinon la réservation est refusée.

La fonction verrouille le match pendant l'opération et prend un verrou transactionnel par joueur pour réduire les risques de réservations concurrentes et de doublons.

## 4. Liste d'attente et promotion automatique

La file d'attente est ordonnée par `created_at ASC`, puis `id ASC`.

Lorsqu'une réservation confirmée est annulée avant le début du match, la RPC `cancel_match_reservation(p_reservation_id)` :

1. vérifie que la réservation appartient à l'utilisateur connecté ;
2. verrouille le match et la réservation ;
3. vérifie que le statut est `confirmed` et que le match n'a pas commencé ;
4. passe la réservation à `cancelled` ;
5. recherche le premier joueur `waitlisted` ;
6. passe automatiquement ce premier joueur à `confirmed`.

La promotion est effectuée dans la base, sans action manuelle de l'administrateur.

## 5. Parcours mobile observé

- La liste et la fiche du match utilisent `get_match_reservation_counts` pour afficher les nombres confirmés et en attente.
- Si une place principale est disponible, l'action proposée est « rejoindre ».
- Si la capacité principale est atteinte et que la liste d'attente n'est pas pleine, l'action proposée est « rejoindre la liste d'attente ».
- Si la capacité principale et la liste d'attente sont pleines, l'inscription est fermée.
- Après création, `confirmed` ouvre l'écran billet ; `waitlisted` affiche un message d'inscription en attente.
- Le billet contient le format, le match, le lieu, les horaires, le prix, le joueur et un QR code.
- La fiche détaillée présente les participants confirmés et le nombre de joueurs en attente.

## 6. Annulation et accès

- L'écran du billet permet d'annuler une réservation confirmée, après confirmation de l'utilisateur.
- La RPC refuse l'annulation d'une réservation qui n'appartient pas à l'utilisateur, qui n'est pas `confirmed`, ou si le match a déjà commencé.
- Le bouton de l'écran mobile est désactivé pour une réservation `waitlisted`.
- Aucun parcours de retrait volontaire de la liste d'attente n'a été identifié dans le code inspecté.

## 7. « Mes matchs »

La fonction mobile `getMyMatches` filtre actuellement les réservations au statut `confirmed`. Les sections « à venir » et « historique » sont construites à partir de ces réservations.

Conséquence : une réservation `waitlisted` n'apparaît pas dans la liste « Mes matchs ». Le statut en attente peut être retrouvé en revenant sur la fiche du match, qui interroge aussi les réservations `waitlisted`.

## 8. Contrôle QR / présence

La RPC `validate_match_player_qr(p_match_id, p_player_id)` vérifie et enregistre la présence par QR :

- que l'utilisateur connecté est le responsable affecté au match ;
- que le joueur possède une réservation `confirmed` pour ce match.

Un joueur `waitlisted` ou `cancelled` ne satisfait pas cette vérification.

## 9. Confirmation des présences par l'organisateur

Chaque réservation confirmée possède un état de présence :
- `NULL` : à vérifier ; le joueur n'a pas encore été scanné ou décidé manuellement.
- `present` : présent.
- `absent` : absent.

La méthode de validation est enregistrée séparément :
- `qr` : le QR code du joueur a été scanné et validé.
- `manual` : l'organisateur a confirmé manuellement la présence ou l'absence.

Règles :
1. Un scan QR valide marque automatiquement le joueur présent.
2. L'organisateur peut marquer manuellement un joueur présent (par exemple s'il a oublié son téléphone) ou absent.
3. Un joueur non scanné n'est jamais considéré absent automatiquement.
4. Le statut peut être corrigé manuellement avant le démarrage.
5. Le démarrage du match est refusé tant que toutes les réservations confirmées n'ont pas un statut explicite.
6. La validation de présence est verrouillée dès que le match a démarré.
7. À la fin du match, seuls les joueurs marqués présents incrémentent leur compteur `matches_played`. Pour un match déjà commencé avant le déploiement de cette évolution, le comportement précédent est conservé.
8. Les réservations en liste d'attente ne font pas partie du contrôle de présence.
7. Les réservations en liste d'attente ne font pas partie du contrôle de présence.

Cette première version constitue une trace de présence pour préparer le futur système de fiabilité. Elle ne modifie pas encore le calcul du score de fiabilité.

## 10. Formats

| Format | Capacité standard suggérée |
|---|---:|
| 5v5 | 10 |
| 6v6 | 12 |
| 7v7 | 14 |
| 8v8 | 16 |

Le format et la capacité sont deux champs distincts dans `matches`. Le back-office préremplit la capacité standard, mais permet de la modifier. Le mobile lit `format` et `capacity` depuis le match et calcule les compteurs à partir des données : aucun changement d'écran spécifique au 8v8 n'est requis tant que ces champs sont correctement renseignés.

## 11. Écarts observés à arbitrer

Ces points sont des constats, pas des corrections déjà déployées.

1. **Retrait de liste d'attente** : aucun moyen identifié pour que le joueur quitte volontairement sa file d'attente.
2. **Notification de promotion** : la base promeut automatiquement le premier joueur, mais aucun envoi push/SMS/e-mail de promotion n'a été identifié dans le parcours inspecté.
3. **Mes listes d'attente** : `getMyMatches` ne retourne que les réservations `confirmed`; il n'existe pas de section dédiée aux réservations `waitlisted` dans ce parcours.
4. **Paiement en ligne incohérent** : le back-office propose `online`, mais la RPC de réservation refuse explicitement les matchs dont `payment_method <> 'on_site'`. De plus, l'écran de détails mobile affiche actuellement le texte « paiement sur place ». L'option en ligne ne doit donc pas être considérée comme opérationnelle.
5. **Actualisation après promotion** : l'utilisateur promu n'est pas nécessairement informé immédiatement sur son appareil. Une actualisation ou une notification est à prévoir si l'expérience doit être immédiate.
6. **Capacité personnalisée** : le format peut être 8v8 alors que la capacité est modifiée manuellement. Il faut décider si cette liberté est souhaitée ou si la capacité doit toujours être strictement égale à deux fois le nombre de joueurs par équipe.

## 12. Scénarios de test indispensables

- 5v5 : 10 confirmés, puis 11e en attente si la liste est activée.
- 6v6 : 12 confirmés, puis 13e en attente.
- 7v7 : 14 confirmés, puis 15e en attente.
- 8v8 : 16 confirmés, puis 17e en attente.
- `waitlist_capacity = 0` : aucun joueur ne peut rejoindre la file.
- Liste d'attente limitée à 2 : 2 joueurs en attente maximum, le suivant est refusé.
- Annulation d'un confirmé : le plus ancien `waitlisted` devient `confirmed`.
- Un joueur ne peut pas annuler la réservation d'un autre.
- Un joueur ne peut pas annuler après le début du match.
- Un joueur ne peut pas réserver deux matchs qui se chevauchent.
- Un joueur en attente ne reçoit pas de billet confirmé et échoue au contrôle QR.
- Le joueur promu doit retrouver un statut confirmé et accéder au billet après actualisation.
- Un match configuré en paiement `online` est actuellement refusé par la RPC : confirmer que ce comportement est voulu jusqu'à l'intégration du paiement.

## 13. Fonctions SQL impliquées

- `create_match_reservation(p_match_id)`
- `cancel_match_reservation(p_reservation_id)`
- `get_match_reservation_counts(p_match_ids)`
- `get_match_participants(p_match_id)`
- `validate_match_player_qr(p_match_id, p_player_id)`

## 14. Règle de traçabilité

Toute évolution future du système de réservation doit être accompagnée de :
1. une règle métier décrite ici ;
2. une migration SQL datée si le schéma ou une fonction change ;
3. une mise à jour des types et services mobile/back-office concernés ;
4. des scénarios de test ;
5. une mise à jour de ce document et du changelog.
