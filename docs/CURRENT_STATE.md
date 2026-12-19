# État de référence — 19 décembre 2026

## Projet
- Nom : Takwira-project
- Ref : `yamfnmlgykmbrqwqatjw`
- Région : `eu-west-1`
- État pendant l'audit : `ACTIVE_HEALTHY`
- PostgreSQL : `17.12`

## Objets inventoriés
Tables publiques :
- `profiles`
- `venues`
- `pitches`
- `matches`
- `reservations`
- `match_goals`
- `admins`

Toutes les sept tables ont Row Level Security activée.

Autres objets :
- 18 fonctions PostgreSQL dans `public` (dont RPC et fonctions de triggers).
- Triggers sur `auth.users` et les tables métier.
- Bucket Storage `avatars`, public.
- Extensions : `pg_stat_statements`, `pgcrypto`, `plpgsql`, `supabase_vault`, `uuid-ossp`.

## Volume observé
Comptages effectués en lecture seule le 19/12/2026 :
- Auth users : 13
- profiles : 13
- admins : 1
- venues : 4
- pitches : 7
- matches : 16
- reservations : 64
- match_goals : 8

Ces nombres sont des instantanés indicatifs, ils évolueront. Aucune ligne réelle n'est exportée dans ce dépôt.

## Migrations
- L'API Supabase a retourné une liste de migrations vide.
- `supabase_migrations.schema_migrations` n'existait pas au moment du contrôle.
- Les changements SQL historiques faits manuellement ne sont donc pas retraçables depuis le journal de migrations.
- Le fichier baseline capture le schéma présent au moment de l'audit ; il ne reconstitue pas l'historique passé.

## Formats de match
- État observé avant cette évolution : les lignes existantes utilisent `5v5` et `7v7`.
- Formats prévus par la migration versionnée : `5v5`, `6v6`, `7v7`, `8v8`.
- La capacité totale suggérée par le back-office est respectivement de 10, 12, 14 et 16 joueurs ; elle reste éditable.
- La migration `20261219180000_add_match_formats_6v6_8v8.sql` est versionnée dans GitHub et reste à appliquer après l'enregistrement de la baseline historique.

## RLS et points à suivre
- Les politiques RLS observées sont reproduites dans la baseline.
- `profiles_update_own` autorise actuellement un utilisateur à modifier sa ligne complète, y compris les champs de rôle et `is_active`. C'est un sujet de sécurité identifié, volontairement non corrigé pendant cette phase de documentation.
- Plusieurs politiques permissives en doublon existent sur `matches`, `match_goals`, `profiles` et `reservations`.
- Un index partiel unique en double existe sur `reservations`.
- La protection Auth contre les mots de passe compromis est désactivée selon l'advisor Supabase.
- Les fonctions `SECURITY DEFINER` ont été inventoriées et leurs droits d'exécution explicités dans la baseline.

## Limites de l'instantané
Cet inventaire couvre les objets SQL exposés par le schéma public, les politiques Storage, le bucket avatars, les triggers et les extensions observés. Les paramètres Auth du dashboard, secrets, clés, configurations externes et fichiers Storage ne sont pas exportés.
