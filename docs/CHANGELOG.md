# Journal des opérations Database TAKWIRA

Ce journal démarre à la reprise de traçabilité du 19 décembre 2026. Les modifications manuelles antérieures ne sont pas datables avec certitude car aucun historique de migration Supabase n'a été trouvé.

## 2026-12-19 — Reprise de traçabilité et baseline
- Projet Supabase `Takwira-project` inspecté en lecture seule.
- Inventaire des 7 tables métier et activation RLS confirmée.
- Export des définitions SQL des fonctions PostgreSQL, triggers, index et politiques RLS.
- Génération des types TypeScript depuis le schéma public.
- Création de `20261219170000_baseline_snapshot.sql` comme photographie de référence.
- Documentation du catalogue RPC, des politiques RLS, du workflow migrations et des règles de sauvegarde.
- Aucun changement n'a été appliqué au projet Supabase pendant cette opération.
- Aucune donnée personnelle de production ni secret n'a été ajouté au dépôt.

## 2026-12-19 — Préparation des formats de match 5v5 à 8v8
- Migration ajoutée : `supabase/migrations/20261219180000_add_match_formats_6v6_8v8.sql`.
- Ajout de la contrainte `matches_format_allowed` autorisant `5v5`, `6v6`, `7v7` et `8v8`.
- Migration préparée dans GitHub ; non appliquée au projet Supabase à cette étape.
- Capacité standard préremplie dans le back-office : 10, 12, 14 ou 16 joueurs selon le format, et reste modifiable.
- Applications mobile et back-office mises à jour pour les nouveaux formats.

## 2026-12-19 — Confirmation des présences par l'organisateur
- Migration ajoutée : `supabase/migrations/20261219210000_add_match_attendance_confirmation.sql`.
- Ajout des champs de présence sur les réservations : statut, méthode, date et organisateur ayant effectué la validation.
- Un scan QR valide enregistre automatiquement le joueur comme présent.
- L'organisateur peut aussi déclarer manuellement un joueur présent ou absent.
- Un joueur non vérifié reste en attente de décision ; il n'est jamais déclaré absent automatiquement.
- La RPC `start_match` refuse le démarrage tant qu'une réservation confirmée n'a pas un statut de présence explicite.
- À la fin du match, seuls les joueurs marqués présents incrémentent désormais `matches_played` ; les matchs déjà commencés avant le déploiement conservent le comportement précédent.
- Migration préparée dans GitHub ; non appliquée au projet Supabase à ce stade.
- Tests fonctionnels et SQL à effectuer après application.

## Convention pour les prochaines entrées
Pour chaque migration, ajouter ici :
- date ;
- nom du fichier de migration ;
- raison fonctionnelle ;
- objets touchés (tables, colonnes, index, RPC, RLS, triggers, Storage) ;
- tests réalisés ;
- résultat de l'application sur Supabase ;
- éventuelle procédure de retour arrière.

Une migration déjà appliquée est immuable. Toute correction se fait dans un nouveau fichier.
