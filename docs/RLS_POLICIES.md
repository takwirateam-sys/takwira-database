# Inventaire des politiques RLS — 19 décembre 2026

Les sept tables du schéma `public` ont RLS activée. Les politiques ci-dessous sont celles lues dans `pg_policies` sur le projet live et sont reproduites dans la migration baseline.

## `admins`
- SELECT — `Admins can read their own record`: l'utilisateur authentifié lit uniquement la ligne dont `user_id = auth.uid()`.

## `profiles`
- SELECT — `profiles_select_own`: l'utilisateur lit son propre profil.
- INSERT — `profiles_insert_own`: l'utilisateur peut insérer une ligne dont `id = auth.uid()`.
- UPDATE — `profiles_update_own`: l'utilisateur peut mettre à jour sa propre ligne ; le contrôle RLS vérifie seulement l'identité de la ligne.
- SELECT — `profiles_admin_select_all`: un utilisateur présent dans `public.admins` peut lire tous les profils.
- SELECT — `organizer_select_assigned_match_players`: un organisateur peut lire les profils des joueurs ayant une réservation sur un match qu'il possède.

**Point de sécurité à traiter séparément :** la politique UPDATE de son propre profil ne limite pas les colonnes modifiables. Les colonnes de rôle et de statut (`is_admin`, `is_coach`, `is_organizer`, `is_player`, `is_active`) sont donc concernées par le contrôle à corriger. Aucune correction n'a été appliquée pendant la création de cette documentation.

## `venues`
- SELECT — `venues_select_authenticated`: lecture autorisée aux utilisateurs authentifiés.
- INSERT / UPDATE / DELETE — `venues_admin_insert`, `venues_admin_update`, `venues_admin_delete`: réservées aux utilisateurs présents dans `public.admins`.

## `pitches`
- SELECT — `pitches_select_authenticated`: lecture autorisée aux utilisateurs authentifiés.
- INSERT / UPDATE / DELETE — `pitches_admin_insert`, `pitches_admin_update`, `pitches_admin_delete`: réservées aux utilisateurs présents dans `public.admins`.

## `matches`
- SELECT — `matches_select_visible_to_user`: match publié, match dont l'utilisateur est l'organisateur, ou match pour lequel il a une réservation.
- SELECT / INSERT / UPDATE / DELETE — `matches_admin_all`: accès complet pour un utilisateur présent dans `public.admins`.
- SELECT — `matches_admin_select`, `matches_admin_insert`, `matches_admin_update`, `matches_admin_delete`: politiques admin spécifiques supplémentaires ; INSERT vérifie aussi `created_by = auth.uid()`.

## `reservations`
- SELECT — `reservations_select_own`: l'utilisateur lit ses propres réservations.
- SELECT — `organizer_select_assigned_match_reservations`: l'organisateur lit les réservations des matchs qu'il possède.

## `match_goals`
- SELECT — `match_goals_select_organizer` et `organizer_select_match_goals`: deux politiques permissives observées avec la même condition `organizer_owns_match(match_id)`. Elles semblent redondantes ; ne pas les supprimer sans test.

## Storage — `storage.objects`
- SELECT — `Authenticated users can view avatars`: lecture des objets du bucket `avatars` pour les utilisateurs authentifiés.
- INSERT — `Users can insert their own avatar`: insertion limitée au bucket `avatars` et au chemin `<uid>/avatar`.
- UPDATE — `Users can update their own avatar`: mise à jour limitée au même bucket et chemin.
- Aucune politique DELETE n'a été trouvée lors de cet inventaire.

Le bucket `avatars` est configuré comme public : les URLs publiques peuvent donc être accessibles sans authentification. Confirmer que c'est bien le comportement produit souhaité.

## Alertes et suivi
- Plusieurs politiques permissives en doublon sont signalées sur `matches`, `match_goals`, `profiles` et `reservations`.
- 13 avertissements de performance RLS signalent des appels auth réévalués par ligne ; envisager `(select auth.uid())` dans les politiques concernées après tests.
- Les changements de politique doivent être ajoutés sous forme de nouvelle migration datée. Ne pas modifier une migration déjà appliquée.
