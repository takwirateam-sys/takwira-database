# TAKWIRA — Database

Dépôt de référence de la base de données Supabase de TAKWIRA.

## Objectif

Ce dépôt conserve dans Git l'état de la base et chaque changement SQL :
- tables, colonnes, contraintes, relations et index ;
- politiques RLS et permissions ;
- fonctions PostgreSQL / RPC et triggers ;
- configuration Storage (sans fichiers utilisateurs) ;
- types TypeScript générés ;
- historique chronologique des migrations à partir de la date de reprise.

## Projet lié

- Supabase : `Takwira-project`
- Project ref : `yamfnmlgykmbrqwqatjw`
- Région : `eu-west-1`
- PostgreSQL : `17.12`

## Structure

```text
supabase/
  config.toml
  migrations/
    20261219170000_baseline_snapshot.sql
    20261219180000_add_match_formats_6v6_8v8.sql
  seed.sql
src/
  database.types.ts
docs/
  CURRENT_STATE.md
  CRON_JOBS.md
  MIGRATIONS.md
  DATA_AND_SECRETS.md
```

## Tâches planifiées

Les tâches PostgreSQL `pg_cron` (rappels de matchs, traitement de la file push et nettoyage de rétention) sont décrites dans [`docs/CRON_JOBS.md`](docs/CRON_JOBS.md).

## Important : baseline historique

L'historique de migrations Supabase était vide lors de l'audit du 19/12/2026 et la table `supabase_migrations.schema_migrations` n'existait pas. Les anciennes modifications manuelles ne peuvent donc pas être reconstituées comme une chronologie exacte.

Le fichier `20261219170000_baseline_snapshot.sql` est une photographie reconstructible de l'état observé, pas la preuve des dates auxquelles les objets ont été créés. Ne l'exécute pas sur la base existante. Après revue, enregistre cette baseline comme déjà appliquée avec la commande documentée dans `docs/MIGRATIONS.md`.

## Règle de travail à partir de maintenant

1. Toute modification SQL passe d'abord dans un nouveau fichier daté de `supabase/migrations/`.
2. Relire le SQL et vérifier son impact RLS / données.
3. Appliquer la migration à Supabase via le workflow contrôlé.
4. Committer le fichier SQL et noter le résultat.
5. Ne jamais modifier rétroactivement une migration déjà appliquée ; créer une nouvelle migration corrective.

## Formats de match

Les formats football supportés par l'application sont `5v5`, `6v6`, `7v7` et `8v8`. La migration correspondante est versionnée, mais reste à déployer sur Supabase après l'enregistrement de la baseline historique.

## Données et secrets

Le dépôt ne doit pas contenir de données personnelles de joueurs, d'exports Auth, de mots de passe, de clés Supabase privées ou de fichiers Storage. Voir `docs/DATA_AND_SECRETS.md`.
