-- Track explicit player attendance before a match starts.
ALTER TABLE public.reservations
  ADD COLUMN attendance_status text,
  ADD COLUMN attendance_method text,
  ADD COLUMN attendance_marked_at timestamptz,
  ADD COLUMN attendance_marked_by uuid REFERENCES auth.users(id);

ALTER TABLE public.reservations
  ADD CONSTRAINT reservations_attendance_status_check
    CHECK (attendance_status IS NULL OR attendance_status IN ('present', 'absent')),
  ADD CONSTRAINT reservations_attendance_method_check
    CHECK (attendance_method IS NULL OR attendance_method IN ('qr', 'manual')),
  ADD CONSTRAINT reservations_attendance_consistency_check
    CHECK (
      (attendance_status IS NULL AND attendance_method IS NULL AND attendance_marked_at IS NULL AND attendance_marked_by IS NULL)
      OR
      (attendance_status IS NOT NULL AND attendance_method IS NOT NULL AND attendance_marked_at IS NOT NULL AND attendance_marked_by IS NOT NULL)
    );

COMMENT ON COLUMN public.reservations.attendance_status IS
  'Organizer-confirmed attendance: present, absent, or NULL when not checked yet.';
COMMENT ON COLUMN public.reservations.attendance_method IS
  'How the organizer confirmed attendance: QR scan or manual review.';

CREATE OR REPLACE FUNCTION public.set_match_player_attendance(
  p_match_id uuid,
  p_player_id uuid,
  p_attendance_status text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_organizer_id uuid := auth.uid();
BEGIN
  IF v_organizer_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;

  IF p_attendance_status IS NULL OR p_attendance_status NOT IN ('present', 'absent') THEN
    RAISE EXCEPTION 'Invalid attendance status';
  END IF;

  PERFORM 1
  FROM public.matches AS m
  WHERE m.id = p_match_id
    AND m.organizer_id = v_organizer_id
    AND m.started_at IS NULL
    AND m.finished_at IS NULL
    AND m.status = 'published'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Match introuvable, non autorisé ou déjà démarré';
  END IF;

  UPDATE public.reservations AS r
  SET attendance_status = p_attendance_status,
      attendance_method = 'manual',
      attendance_marked_at = pg_catalog.now(),
      attendance_marked_by = v_organizer_id,
      updated_at = pg_catalog.now()
  WHERE r.match_id = p_match_id
    AND r.player_id = p_player_id
    AND r.status = 'confirmed';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Aucune réservation confirmée pour ce joueur';
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.validate_match_player_qr(
  p_match_id uuid,
  p_player_id uuid
)
RETURNS TABLE(is_valid boolean, player_name text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_player_name text;
  v_organizer_id uuid := auth.uid();
BEGIN
  IF v_organizer_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;

  PERFORM 1
  FROM public.matches AS m
  WHERE m.id = p_match_id
    AND m.organizer_id = v_organizer_id
    AND m.started_at IS NULL
    AND m.finished_at IS NULL
    AND m.status = 'published'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Match introuvable, non autorisé ou déjà démarré';
  END IF;

  UPDATE public.reservations AS r
  SET attendance_status = 'present',
      attendance_method = 'qr',
      attendance_marked_at = pg_catalog.now(),
      attendance_marked_by = v_organizer_id,
      updated_at = pg_catalog.now()
  FROM public.profiles AS p
  WHERE r.match_id = p_match_id
    AND r.player_id = p_player_id
    AND r.status = 'confirmed'
    AND p.id = r.player_id
  RETURNING p.full_name INTO v_player_name;

  IF v_player_name IS NULL THEN
    RETURN QUERY SELECT false, NULL::text;
  ELSE
    RETURN QUERY SELECT true, v_player_name;
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.start_match(p_match_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_unchecked_count integer;
BEGIN
  PERFORM 1
  FROM public.matches
  WHERE id = p_match_id
  FOR UPDATE;

  IF NOT FOUND OR NOT public.organizer_owns_match(p_match_id) THEN
    RAISE EXCEPTION 'Match introuvable ou accès non autorisé';
  END IF;

  SELECT pg_catalog.count(*)::integer
  INTO v_unchecked_count
  FROM public.reservations AS r
  WHERE r.match_id = p_match_id
    AND r.status = 'confirmed'
    AND r.attendance_status IS NULL;

  IF v_unchecked_count > 0 THEN
    RAISE EXCEPTION 'Présence à vérifier pour % joueur(s) avant de démarrer le match', v_unchecked_count;
  END IF;

  UPDATE public.matches
  SET started_at = pg_catalog.now()
  WHERE id = p_match_id
    AND status = 'published'
    AND started_at IS NULL
    AND finished_at IS NULL;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Ce match ne peut pas être démarré';
  END IF;
END;
$function$;

REVOKE ALL ON FUNCTION public.set_match_player_attendance(uuid, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_match_player_attendance(uuid, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION public.validate_match_player_qr(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.validate_match_player_qr(uuid, uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.start_match(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.start_match(uuid) TO authenticated;


-- Count only players explicitly marked present for newly tracked matches.
-- NULL remains treated as present for matches that were already in progress
-- when this migration is deployed, preserving their previous behavior.
CREATE OR REPLACE FUNCTION public.finish_match(p_match_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_match RECORD;
  v_now timestamptz := pg_catalog.now();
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

  UPDATE public.profiles AS p
  SET matches_played = p.matches_played + 1
  WHERE EXISTS (
    SELECT 1
    FROM public.reservations AS r
    WHERE r.match_id = p_match_id
      AND r.player_id = p.id
      AND r.status = 'confirmed'
      AND COALESCE(r.attendance_status, 'present') = 'present'
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.finish_match(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.finish_match(uuid) TO authenticated;
