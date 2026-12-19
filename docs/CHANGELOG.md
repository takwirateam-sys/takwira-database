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
