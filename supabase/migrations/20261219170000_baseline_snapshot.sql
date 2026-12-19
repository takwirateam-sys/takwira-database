-- TAKWIRA DATABASE BASELINE SNAPSHOT
-- Source: live Supabase project Takwira-project (ref: yamfnmlgykmbrqwqatjw)
-- Captured: 2026-12-19
-- IMPORTANT:
--   This file is a reconstruction of the current schema, not an original migration history.
--   Do NOT push it blindly to the existing project: the objects already exist there.
--   For the existing project, validate this snapshot then register this version as applied
--   with: supabase migration repair --status applied 20261219170000
--   Only after that should new migrations be added and pushed.
--   This baseline contains schema/configuration only, never production user rows or secrets.

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

CREATE TABLE public.profiles (
  id uuid NOT NULL,
  full_name text,
  avatar_path text,
  "position" text,
  skill_level text,
  is_player boolean NOT NULL DEFAULT true,
  is_coach boolean NOT NULL DEFAULT false,
  is_admin boolean NOT NULL DEFAULT false,
  created_at timestamp with time zone DEFAULT now(),
  updated_at timestamp with time zone DEFAULT now(),
  is_organizer boolean NOT NULL DEFAULT false,
  matches_played integer NOT NULL DEFAULT 0,
  total_goals integer NOT NULL DEFAULT 0,
  is_active boolean NOT NULL DEFAULT true,
  CONSTRAINT profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE,
  CONSTRAINT profiles_pkey PRIMARY KEY (id),
  CONSTRAINT profiles_position_check CHECK ("position" IS NULL OR ("position" = ANY (ARRAY['goalkeeper'::text, 'defender'::text, 'midfielder'::text, 'attacker'::text]))),
  CONSTRAINT profiles_skill_level_check CHECK (skill_level IS NULL OR (skill_level = ANY (ARRAY['beginner'::text, 'intermediate'::text, 'advanced'::text, 'competitive'::text]))),
  CONSTRAINT profiles_stats_non_negative CHECK (matches_played >= 0 AND total_goals >= 0)
);
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.venues (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  name_fr text NOT NULL,
  created_at timestamp with time zone DEFAULT now(),
  updated_at timestamp with time zone DEFAULT now(),
  name_ar text,
  address_fr text,
  address_ar text,
  governorate_code text,
  delegation_code text,
  CONSTRAINT venues_pkey PRIMARY KEY (id)
);
ALTER TABLE public.venues ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.pitches (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  venue_id uuid NOT NULL,
  name_fr text NOT NULL,
  is_homologated boolean DEFAULT false,
  created_at timestamp with time zone DEFAULT now(),
  updated_at timestamp with time zone DEFAULT now(),
  name_ar text,
  CONSTRAINT pitches_pkey PRIMARY KEY (id),
  CONSTRAINT pitches_venue_id_fkey FOREIGN KEY (venue_id) REFERENCES venues(id)
);
ALTER TABLE public.pitches ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.matches (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  created_by uuid NOT NULL,
  organizer_id uuid,
  pitch_id uuid NOT NULL,
  title_fr text NOT NULL,
  starts_at timestamp with time zone NOT NULL,
  ends_at timestamp with time zone NOT NULL,
  format text NOT NULL,
  capacity integer NOT NULL,
  price_millimes integer NOT NULL DEFAULT 0,
  payment_method text NOT NULL DEFAULT 'on_site'::text,
  status text NOT NULL DEFAULT 'draft'::text,
  created_at timestamp with time zone DEFAULT now(),
  updated_at timestamp with time zone DEFAULT now(),
  title_ar text,
  score_a integer NOT NULL DEFAULT 0,
  score_b integer NOT NULL DEFAULT 0,
  started_at timestamp with time zone,
  finished_at timestamp with time zone,
  paused_at timestamp with time zone,
  resumed_at timestamp with time zone,
  elapsed_seconds integer NOT NULL DEFAULT 0,
  waitlist_capacity integer NOT NULL DEFAULT 0,
  CONSTRAINT matches_capacity_check CHECK (capacity > 0),
  CONSTRAINT matches_created_by_fkey FOREIGN KEY (created_by) REFERENCES profiles(id),
  CONSTRAINT matches_elapsed_seconds_nonnegative CHECK (elapsed_seconds >= 0),
  CONSTRAINT matches_organizer_id_fkey FOREIGN KEY (organizer_id) REFERENCES profiles(id),
  CONSTRAINT matches_payment_method_check CHECK (payment_method = ANY (ARRAY['on_site'::text, 'online'::text])),
  CONSTRAINT matches_pitch_id_fkey FOREIGN KEY (pitch_id) REFERENCES pitches(id),
  CONSTRAINT matches_pkey PRIMARY KEY (id),
  CONSTRAINT matches_price_check CHECK (price_millimes >= 0),
  CONSTRAINT matches_published_requires_organizer_check CHECK (status <> 'published'::text OR organizer_id IS NOT NULL),
  CONSTRAINT matches_score_non_negative CHECK (score_a >= 0 AND score_b >= 0),
  CONSTRAINT matches_status_check CHECK (status = ANY (ARRAY['draft'::text, 'published'::text, 'cancelled'::text, 'completed'::text])),
  CONSTRAINT matches_time_order_check CHECK (ends_at > starts_at),
  CONSTRAINT matches_waitlist_capacity_check CHECK (waitlist_capacity >= 0)
);
ALTER TABLE public.matches ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.reservations (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  match_id uuid NOT NULL,
  player_id uuid NOT NULL,
  status text NOT NULL DEFAULT 'confirmed'::text,
  reference text NOT NULL,
  price_millimes integer NOT NULL,
  created_at timestamp with time zone DEFAULT now(),
  updated_at timestamp with time zone DEFAULT now(),
  CONSTRAINT reservations_match_id_fkey FOREIGN KEY (match_id) REFERENCES matches(id),
  CONSTRAINT reservations_pkey PRIMARY KEY (id),
  CONSTRAINT reservations_player_id_fkey FOREIGN KEY (player_id) REFERENCES profiles(id),
  CONSTRAINT reservations_price_check CHECK (price_millimes >= 0),
  CONSTRAINT reservations_reference_key UNIQUE (reference),
  CONSTRAINT reservations_status_check CHECK (status = ANY (ARRAY['confirmed'::text, 'cancelled'::text, 'waitlisted'::text]))
);
ALTER TABLE public.reservations ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.match_goals (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  match_id uuid NOT NULL,
  player_id uuid NOT NULL,
  side text NOT NULL,
  minute integer NOT NULL,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT match_goals_match_id_fkey FOREIGN KEY (match_id) REFERENCES matches(id) ON DELETE CASCADE,
  CONSTRAINT match_goals_minute_check CHECK (minute >= 0),
  CONSTRAINT match_goals_pkey PRIMARY KEY (id),
  CONSTRAINT match_goals_player_id_fkey FOREIGN KEY (player_id) REFERENCES profiles(id),
  CONSTRAINT match_goals_side_check CHECK (side = ANY (ARRAY['a'::text, 'b'::text]))
);
ALTER TABLE public.match_goals ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.admins (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT admins_pkey PRIMARY KEY (id),
  CONSTRAINT admins_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE,
  CONSTRAINT admins_user_id_key UNIQUE (user_id)
);
ALTER TABLE public.admins ENABLE ROW LEVEL SECURITY;

-- Explicit table privileges observed on the live project.
-- RLS policies are evaluated in addition to these SQL privileges.
REVOKE ALL PRIVILEGES ON TABLE public.admins, public.match_goals, public.matches,
  public.pitches, public.profiles, public.reservations, public.venues
FROM PUBLIC, anon, authenticated, service_role;

GRANT REFERENCES, TRIGGER, TRUNCATE ON TABLE public.admins TO anon, service_role;
GRANT REFERENCES, SELECT, TRIGGER, TRUNCATE ON TABLE public.admins TO authenticated;

GRANT SELECT ON TABLE public.match_goals TO authenticated;
GRANT REFERENCES, TRIGGER, TRUNCATE ON TABLE public.match_goals TO service_role;

GRANT DELETE, INSERT, SELECT, UPDATE ON TABLE public.matches TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.matches TO service_role;

GRANT DELETE, INSERT, SELECT, UPDATE ON TABLE public.pitches TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.pitches TO service_role;

GRANT INSERT, SELECT, UPDATE ON TABLE public.profiles TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.profiles TO service_role;

GRANT SELECT ON TABLE public.reservations TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.reservations TO service_role;

GRANT DELETE, INSERT, SELECT, UPDATE ON TABLE public.venues TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON TABLE public.venues TO service_role;

-- Functions (exact definitions extracted from pg_catalog)
CREATE OR REPLACE FUNCTION public.add_match_goal(p_match_id uuid, p_player_id uuid, p_side text, p_minute integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_goal_id uuid;
BEGIN
  IF p_side NOT IN ('a', 'b') THEN
    RAISE EXCEPTION 'Côté invalide';
  END IF;

  IF p_minute < 0 THEN
    RAISE EXCEPTION 'Minute invalide';
  END IF;

  PERFORM 1
  FROM public.matches
  WHERE id = p_match_id
  FOR UPDATE;

  IF NOT FOUND OR NOT public.organizer_owns_match(p_match_id) THEN
    RAISE EXCEPTION 'Match introuvable ou accès non autorisé';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.matches
    WHERE id = p_match_id
      AND started_at IS NOT NULL
      AND finished_at IS NULL
  ) THEN
    RAISE EXCEPTION 'Le match n''est pas en cours';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.reservations
    WHERE match_id = p_match_id
      AND player_id = p_player_id
      AND status = 'confirmed'
  ) THEN
    RAISE EXCEPTION 'Ce joueur ne possède pas de réservation confirmée';
  END IF;

  INSERT INTO public.match_goals (
    match_id,
    player_id,
    side,
    minute
  )
  VALUES (
    p_match_id,
    p_player_id,
    p_side,
    p_minute
  )
  RETURNING id INTO v_goal_id;

  IF p_side = 'a' THEN
    UPDATE public.matches
    SET score_a = score_a + 1
    WHERE id = p_match_id;
  ELSE
    UPDATE public.matches
    SET score_b = score_b + 1
    WHERE id = p_match_id;
  END IF;

  UPDATE public.profiles
  SET total_goals = total_goals + 1
  WHERE id = p_player_id;

  RETURN v_goal_id;
END;
$function$


CREATE OR REPLACE FUNCTION public.cancel_match_reservation(p_reservation_id uuid)
 RETURNS reservations
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_player_id uuid;
  v_match_id uuid;
  v_match public.matches%ROWTYPE;
  v_reservation public.reservations%ROWTYPE;
  v_next_reservation public.reservations%ROWTYPE;
BEGIN
  v_player_id := auth.uid();

  IF v_player_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required'
      USING ERRCODE = '28000';
  END IF;

  -- Vérifier que la réservation appartient au joueur
  SELECT r.match_id
  INTO v_match_id
  FROM public.reservations AS r
  WHERE r.id = p_reservation_id
    AND r.player_id = v_player_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Reservation not found';
  END IF;

  -- Verrouiller le match
  SELECT m.*
  INTO v_match
  FROM public.matches AS m
  WHERE m.id = v_match_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Match not found';
  END IF;

  -- Verrouiller la réservation
  SELECT r.*
  INTO v_reservation
  FROM public.reservations AS r
  WHERE r.id = p_reservation_id
    AND r.player_id = v_player_id
  FOR UPDATE;

  IF v_reservation.status <> 'confirmed' THEN
    RAISE EXCEPTION 'Reservation cannot be cancelled';
  END IF;

  IF v_match.starts_at <= pg_catalog.now() THEN
    RAISE EXCEPTION 'This match has already started';
  END IF;

  -- Annuler la réservation
  UPDATE public.reservations
  SET status = 'cancelled',
      updated_at = pg_catalog.now()
  WHERE id = p_reservation_id
  RETURNING * INTO v_reservation;

  -- Chercher le premier joueur en attente
  SELECT r.*
  INTO v_next_reservation
  FROM public.reservations AS r
  WHERE r.match_id = v_match_id
    AND r.status = 'waitlisted'
  ORDER BY r.created_at ASC, r.id ASC
  LIMIT 1
  FOR UPDATE;

  -- Promouvoir automatiquement le premier joueur
  IF FOUND THEN
    UPDATE public.reservations
    SET status = 'confirmed',
        updated_at = pg_catalog.now()
    WHERE id = v_next_reservation.id;
  END IF;

  RETURN v_reservation;
END;
$function$


CREATE OR REPLACE FUNCTION public.create_match_reservation(p_match_id uuid)
 RETURNS reservations
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_player_id uuid;
  v_match public.matches%ROWTYPE;
  v_reservation public.reservations%ROWTYPE;
  v_players_count bigint;
  v_waitlist_count bigint;
  v_reservation_status text;
  v_reference text;
BEGIN
  v_player_id := auth.uid();

  IF v_player_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required'
      USING ERRCODE = '28000';
  END IF;

  -- Sérialiser les réservations simultanées du même joueur
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_player_id::text, 0)
  );

  -- Verrouiller le match
  SELECT m.*
  INTO v_match
  FROM public.matches AS m
  WHERE m.id = p_match_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Match not found';
  END IF;

  IF v_match.status <> 'published' THEN
    RAISE EXCEPTION 'This match is not available';
  END IF;

  IF v_match.starts_at <= pg_catalog.now() THEN
    RAISE EXCEPTION 'This match has already started';
  END IF;

  IF v_match.payment_method <> 'on_site' THEN
    RAISE EXCEPTION 'Only on-site payment is supported';
  END IF;

  -- Empêcher une deuxième réservation active
  IF EXISTS (
    SELECT 1
    FROM public.reservations AS r
    WHERE r.match_id = p_match_id
      AND r.player_id = v_player_id
      AND r.status IN ('confirmed', 'waitlisted')
  ) THEN
    RAISE EXCEPTION 'You already have an active reservation for this match';
  END IF;

  -- Vérifier les chevauchements avec les autres matchs confirmés
  IF EXISTS (
    SELECT 1
    FROM public.reservations AS r
    INNER JOIN public.matches AS m ON m.id = r.match_id
    WHERE r.player_id = v_player_id
      AND r.status = 'confirmed'
      AND m.status = 'published'
      AND r.match_id <> p_match_id
      AND m.starts_at < v_match.ends_at
      AND m.ends_at > v_match.starts_at
  ) THEN
    RAISE EXCEPTION 'You already have a reservation during this time slot';
  END IF;

  -- Compter les places confirmées
  SELECT count(*)
  INTO v_players_count
  FROM public.reservations AS r
  WHERE r.match_id = p_match_id
    AND r.status = 'confirmed';

  IF v_players_count < v_match.capacity THEN
    v_reservation_status := 'confirmed';
  ELSE
    -- Le match est complet : vérifier la capacité de la liste d'attente
    SELECT count(*)
    INTO v_waitlist_count
    FROM public.reservations AS r
    WHERE r.match_id = p_match_id
      AND r.status = 'waitlisted';

    IF v_waitlist_count >= v_match.waitlist_capacity THEN
      RAISE EXCEPTION 'This match and its waitlist are full';
    END IF;

    v_reservation_status := 'waitlisted';
  END IF;

  -- Générer une référence unique
  v_reference :=
    'TKW-' ||
    pg_catalog.upper(
      pg_catalog.substr(
        pg_catalog.replace(
          pg_catalog.gen_random_uuid()::text,
          '-',
          ''
        ),
        1,
        16
      )
    );

  INSERT INTO public.reservations (
    match_id,
    player_id,
    status,
    reference,
    price_millimes
  )
  VALUES (
    p_match_id,
    v_player_id,
    v_reservation_status,
    v_reference,
    v_match.price_millimes
  )
  RETURNING * INTO v_reservation;

  RETURN v_reservation;
END;
$function$


CREATE OR REPLACE FUNCTION public.delete_match_goal(p_goal_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_match_id uuid;
  v_player_id uuid;
  v_side text;
BEGIN
  SELECT match_id
  INTO v_match_id
  FROM public.match_goals
  WHERE id = p_goal_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'But introuvable';
  END IF;

  PERFORM 1
  FROM public.matches
  WHERE id = v_match_id
  FOR UPDATE;

  IF NOT public.organizer_owns_match(v_match_id) THEN
    RAISE EXCEPTION 'Accès non autorisé';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.matches
    WHERE id = v_match_id
      AND started_at IS NOT NULL
      AND finished_at IS NULL
  ) THEN
    RAISE EXCEPTION 'Le match n''est pas en cours';
  END IF;

  SELECT player_id, side
  INTO v_player_id, v_side
  FROM public.match_goals
  WHERE id = p_goal_id
    AND match_id = v_match_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Ce but a déjà été supprimé';
  END IF;

  DELETE FROM public.match_goals
  WHERE id = p_goal_id;

  IF v_side = 'a' THEN
    UPDATE public.matches
    SET score_a = score_a - 1
    WHERE id = v_match_id;
  ELSE
    UPDATE public.matches
    SET score_b = score_b - 1
    WHERE id = v_match_id;
  END IF;

  UPDATE public.profiles
  SET total_goals = total_goals - 1
  WHERE id = v_player_id;
END;
$function$


CREATE OR REPLACE FUNCTION public.finish_match(p_match_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_match RECORD;
  v_now timestamptz := now();
BEGIN
  SELECT
    started_at,
    finished_at,
    paused_at,
    resumed_at,
    elapsed_seconds,
    status
  INTO v_match
  FROM public.matches
  WHERE id = p_match_id
  FOR UPDATE;

  IF NOT FOUND OR NOT public.organizer_owns_match(p_match_id) THEN
    RAISE EXCEPTION 'Match introuvable ou accès non autorisé';
  END IF;

  IF v_match.started_at IS NULL
     OR v_match.finished_at IS NOT NULL
     OR v_match.status <> 'published' THEN
    RAISE EXCEPTION 'Ce match ne peut pas être terminé';
  END IF;

  UPDATE public.matches
  SET
    elapsed_seconds = elapsed_seconds +
      CASE
        WHEN paused_at IS NULL THEN
          GREATEST(
            0,
            FLOOR(
              EXTRACT(
                EPOCH FROM (
                  v_now - COALESCE(resumed_at, started_at)
                )
              )
            )::integer
          )
        ELSE 0
      END,
    finished_at = v_now,
    paused_at = NULL,
    resumed_at = NULL,
    status = 'completed'
  WHERE id = p_match_id;

  UPDATE public.profiles p
  SET matches_played = p.matches_played + 1
  WHERE EXISTS (
    SELECT 1
    FROM public.reservations r
    WHERE r.match_id = p_match_id
      AND r.player_id = p.id
      AND r.status = 'confirmed'
  );
END;
$function$


CREATE OR REPLACE FUNCTION public.get_match_organizers(p_match_ids uuid[])
 RETURNS TABLE(match_id uuid, organizer_name text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT
    m.id AS match_id,
    COALESCE(p.full_name, '') AS organizer_name
  FROM public.matches m
  LEFT JOIN public.profiles p
    ON p.id = m.organizer_id
  WHERE m.id = ANY(COALESCE(p_match_ids, ARRAY[]::uuid[]))
    AND m.status IN ('published', 'completed');
$function$


CREATE OR REPLACE FUNCTION public.get_match_participants(p_match_id uuid)
 RETURNS TABLE(id uuid, full_name text, avatar_path text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT
    p.id,
    p.full_name,
    p.avatar_path
  FROM public.reservations r
  INNER JOIN public.profiles p
    ON p.id = r.player_id
  INNER JOIN public.matches m
    ON m.id = r.match_id
  WHERE r.match_id = p_match_id
    AND r.status = 'confirmed'
    AND m.status = 'published'
  ORDER BY r.created_at ASC;
$function$


CREATE OR REPLACE FUNCTION public.get_match_reservation_counts(p_match_ids uuid[])
 RETURNS TABLE(match_id uuid, confirmed_count integer, waitlisted_count integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT
    m.id AS match_id,
    COUNT(r.id) FILTER (
      WHERE r.status = 'confirmed'
    )::integer AS confirmed_count,
    COUNT(r.id) FILTER (
      WHERE r.status = 'waitlisted'
    )::integer AS waitlisted_count
  FROM public.matches m
  LEFT JOIN public.reservations r
    ON r.match_id = m.id
   AND r.status IN ('confirmed', 'waitlisted')
  WHERE m.id = ANY(COALESCE(p_match_ids, ARRAY[]::uuid[]))
    AND m.status IN ('published', 'completed')
  GROUP BY m.id;
$function$


CREATE OR REPLACE FUNCTION public.get_my_played_matches_count()
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT COUNT(DISTINCT r.match_id)::integer
  FROM public.reservations r
  INNER JOIN public.matches m
    ON m.id = r.match_id
  WHERE r.player_id = auth.uid()
    AND r.status = 'confirmed'
    AND m.status = 'completed';
$function$


CREATE OR REPLACE FUNCTION public.guard_assigned_coach()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF OLD.is_coach
     AND NOT NEW.is_coach
     AND EXISTS (
       SELECT 1
       FROM public.matches AS m
       WHERE m.organizer_id = OLD.id
     ) THEN
    RAISE EXCEPTION 'cannot remove coach status while assigned to a match'
      USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$function$


CREATE OR REPLACE FUNCTION public.handle_new_auth_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  INSERT INTO public.profiles (id, full_name)
  VALUES (NEW.id, NEW.raw_user_meta_data ->> 'full_name');

  RETURN NEW;
END;
$function$


CREATE OR REPLACE FUNCTION public.organizer_owns_match(p_match_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.matches m
    WHERE m.id = p_match_id
      AND m.organizer_id = (SELECT auth.uid())
  );
$function$


CREATE OR REPLACE FUNCTION public.pause_match(p_match_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_match RECORD;
  v_now timestamptz := now();
  v_segment_start timestamptz;
BEGIN
  IF NOT public.organizer_owns_match(p_match_id) THEN
    RAISE EXCEPTION 'Vous ne possédez pas ce match.';
  END IF;

  SELECT started_at, finished_at, paused_at,
         resumed_at, elapsed_seconds
  INTO v_match
  FROM public.matches
  WHERE id = p_match_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Match introuvable.';
  END IF;

  IF v_match.started_at IS NULL THEN
    RAISE EXCEPTION 'Le match n''a pas encore commencé.';
  END IF;

  IF v_match.finished_at IS NOT NULL THEN
    RAISE EXCEPTION 'Le match est déjà terminé.';
  END IF;

  IF v_match.paused_at IS NOT NULL THEN
    RAISE EXCEPTION 'Le match est déjà en pause.';
  END IF;

  v_segment_start := COALESCE(v_match.resumed_at, v_match.started_at);

  UPDATE public.matches
  SET elapsed_seconds = elapsed_seconds
      + GREATEST(0, FLOOR(EXTRACT(EPOCH FROM (v_now - v_segment_start)))::integer),
      paused_at = v_now,
      resumed_at = NULL
  WHERE id = p_match_id;
END;
$function$


CREATE OR REPLACE FUNCTION public.resume_match(p_match_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_match RECORD;
BEGIN
  IF NOT public.organizer_owns_match(p_match_id) THEN
    RAISE EXCEPTION 'Vous ne possédez pas ce match.';
  END IF;

  SELECT started_at, finished_at, paused_at, resumed_at
  INTO v_match
  FROM public.matches
  WHERE id = p_match_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Match introuvable.';
  END IF;

  IF v_match.started_at IS NULL THEN
    RAISE EXCEPTION 'Le match n''a pas encore commencé.';
  END IF;

  IF v_match.finished_at IS NOT NULL THEN
    RAISE EXCEPTION 'Le match est déjà terminé.';
  END IF;

  IF v_match.paused_at IS NULL OR v_match.resumed_at IS NOT NULL THEN
    RAISE EXCEPTION 'Le match n''est pas en pause.';
  END IF;

  UPDATE public.matches
  SET paused_at = NULL,
      resumed_at = now()
  WHERE id = p_match_id;
END;
$function$


CREATE OR REPLACE FUNCTION public.set_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
BEGIN
  NEW.updated_at := pg_catalog.now();
  RETURN NEW;
END;
$function$


CREATE OR REPLACE FUNCTION public.start_match(p_match_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  PERFORM 1
  FROM public.matches
  WHERE id = p_match_id
  FOR UPDATE;

  IF NOT FOUND OR NOT public.organizer_owns_match(p_match_id) THEN
    RAISE EXCEPTION 'Match introuvable ou accès non autorisé';
  END IF;

  UPDATE public.matches
  SET started_at = now()
  WHERE id = p_match_id
    AND status = 'published'
    AND started_at IS NULL
    AND finished_at IS NULL;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Ce match ne peut pas être démarré';
  END IF;
END;
$function$


CREATE OR REPLACE FUNCTION public.validate_match_player_qr(p_match_id uuid, p_player_id uuid)
 RETURNS TABLE(is_valid boolean, player_name text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_player_name text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required'
      USING ERRCODE = '28000';
  END IF;

  -- Vérifier que le responsable est affecté à ce match
  IF NOT EXISTS (
    SELECT 1
    FROM public.matches m
    WHERE m.id = p_match_id
      AND m.organizer_id = auth.uid()
  ) THEN
    RAISE EXCEPTION 'Unauthorized match access';
  END IF;

  -- Vérifier la réservation confirmée du joueur
  SELECT p.full_name
  INTO v_player_name
  FROM public.reservations r
  INNER JOIN public.profiles p ON p.id = r.player_id
  WHERE r.match_id = p_match_id
    AND r.player_id = p_player_id
    AND r.status = 'confirmed'
  LIMIT 1;

  IF v_player_name IS NULL THEN
    RETURN QUERY SELECT false, NULL::text;
  ELSE
    RETURN QUERY SELECT true, v_player_name;
  END IF;
END;
$function$


CREATE OR REPLACE FUNCTION public.validate_match_profiles()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NOT EXISTS (
      SELECT 1
      FROM public.admins AS a
      WHERE a.user_id = NEW.created_by
    ) THEN
      RAISE EXCEPTION 'created_by must reference an admin'
        USING ERRCODE = '23514';
    END IF;

  ELSIF NEW.created_by IS DISTINCT FROM OLD.created_by THEN
    RAISE EXCEPTION 'created_by cannot be changed'
      USING ERRCODE = '23514';
  END IF;

  IF NEW.organizer_id IS NOT NULL
     AND NOT EXISTS (
       SELECT 1
       FROM public.profiles AS p
       WHERE p.id = NEW.organizer_id
         AND p.is_coach
     ) THEN
    RAISE EXCEPTION 'organizer_id must reference a coach profile'
      USING ERRCODE = '23514';
  END IF;

  RETURN NEW;
END;
$function$


-- Restrict default function execution and restore observed authenticated grants.
REVOKE ALL ON FUNCTION public.add_match_goal(uuid,uuid,text,integer) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.cancel_match_reservation(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.create_match_reservation(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.delete_match_goal(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.finish_match(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.get_match_organizers(uuid[]) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.get_match_participants(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.get_match_reservation_counts(uuid[]) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.get_my_played_matches_count() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.guard_assigned_coach() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.handle_new_auth_user() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.organizer_owns_match(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.pause_match(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.resume_match(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.set_updated_at() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.start_match(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.validate_match_player_qr(uuid,uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.validate_match_profiles() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.add_match_goal(uuid,uuid,text,integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.cancel_match_reservation(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.create_match_reservation(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.delete_match_goal(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.finish_match(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_match_organizers(uuid[]) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_match_participants(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_match_reservation_counts(uuid[]) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_played_matches_count() TO authenticated;
GRANT EXECUTE ON FUNCTION public.organizer_owns_match(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.pause_match(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.resume_match(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.start_match(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.validate_match_player_qr(uuid,uuid) TO authenticated;

-- Non-constraint indexes
CREATE INDEX match_goals_match_id_idx ON public.match_goals USING btree (match_id);
CREATE INDEX match_goals_player_id_idx ON public.match_goals USING btree (player_id);
CREATE INDEX matches_created_by_idx ON public.matches USING btree (created_by);
CREATE INDEX matches_organizer_id_idx ON public.matches USING btree (organizer_id);
CREATE INDEX matches_pitch_id_idx ON public.matches USING btree (pitch_id);
CREATE INDEX matches_published_starts_at_idx ON public.matches USING btree (starts_at) WHERE (status = 'published'::text);
CREATE INDEX pitches_venue_id_idx ON public.pitches USING btree (venue_id);
CREATE INDEX reservations_match_id_idx ON public.reservations USING btree (match_id);
CREATE UNIQUE INDEX reservations_one_active_per_player_match ON public.reservations USING btree (match_id, player_id) WHERE (status = ANY (ARRAY['confirmed'::text, 'waitlisted'::text]));
CREATE UNIQUE INDEX reservations_one_active_per_player_match_idx ON public.reservations USING btree (match_id, player_id) WHERE (status = ANY (ARRAY['confirmed'::text, 'waitlisted'::text]));
CREATE INDEX reservations_player_created_at_idx ON public.reservations USING btree (player_id, created_at DESC);

-- Public schema RLS policies
CREATE POLICY "Admins can read their own record" ON public.admins AS PERMISSIVE FOR SELECT TO authenticated USING ((user_id = auth.uid()));
CREATE POLICY match_goals_select_organizer ON public.match_goals AS PERMISSIVE FOR SELECT TO authenticated USING (organizer_owns_match(match_id));
CREATE POLICY organizer_select_match_goals ON public.match_goals AS PERMISSIVE FOR SELECT TO authenticated USING (organizer_owns_match(match_id));
CREATE POLICY matches_admin_all ON public.matches AS PERMISSIVE FOR ALL TO authenticated USING ((EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid())))) WITH CHECK ((EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid()))));
CREATE POLICY matches_admin_delete ON public.matches AS PERMISSIVE FOR DELETE TO authenticated USING ((EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid()))));
CREATE POLICY matches_admin_insert ON public.matches AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((created_by = auth.uid()) AND (EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid())))));
CREATE POLICY matches_admin_select ON public.matches AS PERMISSIVE FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid()))));
CREATE POLICY matches_admin_update ON public.matches AS PERMISSIVE FOR UPDATE TO authenticated USING ((EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid())))) WITH CHECK ((EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid()))));
CREATE POLICY matches_select_visible_to_user ON public.matches AS PERMISSIVE FOR SELECT TO authenticated USING (((status = 'published'::text) OR (organizer_id = ( SELECT auth.uid() AS uid)) OR (EXISTS ( SELECT 1
   FROM reservations r
  WHERE ((r.match_id = matches.id) AND (r.player_id = ( SELECT auth.uid() AS uid)))))));
CREATE POLICY pitches_admin_delete ON public.pitches AS PERMISSIVE FOR DELETE TO authenticated USING ((EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid()))));
CREATE POLICY pitches_admin_insert ON public.pitches AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid()))));
CREATE POLICY pitches_admin_update ON public.pitches AS PERMISSIVE FOR UPDATE TO authenticated USING ((EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid())))) WITH CHECK ((EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid()))));
CREATE POLICY pitches_select_authenticated ON public.pitches AS PERMISSIVE FOR SELECT TO authenticated USING (true);
CREATE POLICY organizer_select_assigned_match_players ON public.profiles AS PERMISSIVE FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM reservations r
  WHERE ((r.player_id = profiles.id) AND organizer_owns_match(r.match_id)))));
CREATE POLICY profiles_admin_select_all ON public.profiles AS PERMISSIVE FOR SELECT TO authenticated USING ((EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid()))));
CREATE POLICY profiles_insert_own ON public.profiles AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((id = ( SELECT auth.uid() AS uid)));
CREATE POLICY profiles_select_own ON public.profiles AS PERMISSIVE FOR SELECT TO authenticated USING ((id = ( SELECT auth.uid() AS uid)));
CREATE POLICY profiles_update_own ON public.profiles AS PERMISSIVE FOR UPDATE TO authenticated USING ((id = ( SELECT auth.uid() AS uid))) WITH CHECK ((id = ( SELECT auth.uid() AS uid)));
CREATE POLICY organizer_select_assigned_match_reservations ON public.reservations AS PERMISSIVE FOR SELECT TO authenticated USING (organizer_owns_match(match_id));
CREATE POLICY reservations_select_own ON public.reservations AS PERMISSIVE FOR SELECT TO authenticated USING ((player_id = ( SELECT auth.uid() AS uid)));
CREATE POLICY venues_admin_delete ON public.venues AS PERMISSIVE FOR DELETE TO authenticated USING ((EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid()))));
CREATE POLICY venues_admin_insert ON public.venues AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid()))));
CREATE POLICY venues_admin_update ON public.venues AS PERMISSIVE FOR UPDATE TO authenticated USING ((EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid())))) WITH CHECK ((EXISTS ( SELECT 1
   FROM admins
  WHERE (admins.user_id = auth.uid()))));
CREATE POLICY venues_select_authenticated ON public.venues AS PERMISSIVE FOR SELECT TO authenticated USING (true);

-- Public schema triggers
CREATE TRIGGER matches_set_updated_at BEFORE UPDATE ON public.matches FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER matches_validate_profiles BEFORE INSERT OR UPDATE ON public.matches FOR EACH ROW EXECUTE FUNCTION public.validate_match_profiles();
CREATE TRIGGER pitches_set_updated_at BEFORE UPDATE ON public.pitches FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER profiles_guard_assigned_coach BEFORE UPDATE OF is_coach ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.guard_assigned_coach();
CREATE TRIGGER profiles_set_updated_at BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER reservations_set_updated_at BEFORE UPDATE ON public.reservations FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER venues_set_updated_at BEFORE UPDATE ON public.venues FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Auth signup trigger
CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_auth_user();

-- Storage bucket configuration (storage schema itself is Supabase-managed)
INSERT INTO storage.buckets (id, name, public)
VALUES ('avatars', 'avatars', true)
ON CONFLICT (id) DO UPDATE SET name = EXCLUDED.name, public = EXCLUDED.public;

-- Storage policies
CREATE POLICY "Authenticated users can view avatars" ON storage.objects AS PERMISSIVE FOR SELECT TO authenticated USING ((bucket_id = 'avatars'::text));
CREATE POLICY "Users can insert their own avatar" ON storage.objects AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((bucket_id = 'avatars'::text) AND (name = ((( SELECT auth.uid() AS uid))::text || '/avatar'::text))));
CREATE POLICY "Users can update their own avatar" ON storage.objects AS PERMISSIVE FOR UPDATE TO authenticated USING (((bucket_id = 'avatars'::text) AND (name = ((( SELECT auth.uid() AS uid))::text || '/avatar'::text)))) WITH CHECK (((bucket_id = 'avatars'::text) AND (name = ((( SELECT auth.uid() AS uid))::text || '/avatar'::text))));
