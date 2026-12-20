# Catalogue des fonctions PostgreSQL / RPC

Les définitions exactes des fonctions observées sont incluses dans `supabase/migrations/20261219170000_baseline_snapshot.sql`.

## Réservations
- `create_match_reservation(p_match_id uuid)`: crée une réservation pour l'utilisateur connecté ; verrouille le match, vérifie publication et date, paiement sur place, absence de réservation active ou de chevauchement horaire, puis attribue le statut confirmé ou liste d'attente selon les capacités.
- `cancel_match_reservation(p_reservation_id uuid)`: annule uniquement la réservation confirmée de l'utilisateur connecté avant le début du match ; verrouille le match et promeut automatiquement le premier joueur en attente.
- `get_match_reservation_counts(p_match_ids uuid[])`: retourne le nombre de réservations confirmées et en attente pour les matchs publiés ou terminés.

## Lecture des matchs et profils
- `get_match_organizers(p_match_ids uuid[])`: retourne le nom de l'organisateur pour les matchs publiés ou terminés.
- `get_match_participants(p_match_id uuid)`: retourne les profils des joueurs ayant une réservation confirmée sur un match publié.
- `get_my_played_matches_count()`: compte les matchs terminés auxquels l'utilisateur connecté a participé avec une réservation confirmée.
- `get_my_player_reliability()`: retourne les présences, absences et matchs évalués de l'utilisateur connecté, ainsi que son pourcentage de fiabilité. Seuls les matchs terminés, avec réservation confirmée et statut explicite `present` ou `absent`, sont comptés. Le pourcentage reste `NULL` avant trois matchs évalués. Fonction `SECURITY INVOKER`, exécutable uniquement par `authenticated`, sans paramètre d'identifiant joueur.
- `organizer_owns_match(p_match_id uuid)`: vérifie si l'utilisateur connecté est l'organisateur du match.

## Gestion du match en direct
- `start_match(p_match_id uuid)`: démarre un match publié appartenant à l'organisateur connecté.
- `pause_match(p_match_id uuid)`: met en pause le chronomètre et cumule le temps écoulé.
- `resume_match(p_match_id uuid)`: reprend le chronomètre.
- `finish_match(p_match_id uuid)`: termine le match, calcule le temps restant et incrémente `matches_played` uniquement pour les joueurs marqués présents (les matchs déjà commencés avant la migration conservent l'ancien comportement).

## Buts et validation QR
- `add_match_goal(p_match_id uuid, p_player_id uuid, p_side text, p_minute integer)`: ajoute un but si l'organisateur possède le match, que le match est en cours et que le joueur a une réservation confirmée ; met à jour le score et les statistiques.
- `delete_match_goal(p_goal_id uuid)`: supprime un but pendant un match en cours si l'organisateur possède le match ; ajuste le score et les statistiques.
- `validate_match_player_qr(p_match_id uuid, p_player_id uuid)`: vérifie la réservation confirmée d'un joueur pour le match de l'organisateur connecté et enregistre sa présence avec la méthode `qr`.
- `set_match_player_attendance(p_match_id uuid, p_player_id uuid, p_attendance_status text)`: permet à l'organisateur du match de déclarer manuellement un joueur confirmé présent ou absent avant le démarrage.
- `start_match(p_match_id uuid)`: refuse désormais de démarrer tant qu'au moins une réservation confirmée n'a pas été explicitement marquée présente ou absente.

## Fonctions de trigger
- `handle_new_auth_user()`: crée un profil lors de la création d'un utilisateur Auth.
- `set_updated_at()`: actualise `updated_at` lors d'une mise à jour.
- `validate_match_profiles()`: vérifie que le créateur du match est admin et que l'organisateur assigné est coach ; interdit de modifier `created_by`.
- `guard_assigned_coach()`: empêche de retirer le statut coach à un profil encore affecté à un match.

## Autorisations
Les 14 fonctions RPC observées sont exécutables par `authenticated` et sont définies en `SECURITY DEFINER`. La baseline reproduit les définitions et explicite les droits observés.

Cette liste décrit l'état observé, pas une recommandation de conserver indéfiniment tous ces droits. Chaque fonction SECURITY DEFINER doit être revue pour vérifier identité, autorisation métier, validation des paramètres et `search_path`.
