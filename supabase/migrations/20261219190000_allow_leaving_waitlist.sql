CREATE OR REPLACE FUNCTION public.cancel_match_reservation(p_reservation_id uuid)
RETURNS public.reservations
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
  v_was_confirmed boolean;
BEGIN
  v_player_id := auth.uid();

  IF v_player_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required'
      USING ERRCODE = '28000';
  END IF;

  -- Vérifier que la réservation appartient au joueur.
  SELECT r.match_id
  INTO v_match_id
  FROM public.reservations AS r
  WHERE r.id = p_reservation_id
    AND r.player_id = v_player_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Reservation not found';
  END IF;

  -- Verrouiller le match pour préserver l'ordre et la promotion FIFO.
  SELECT m.*
  INTO v_match
  FROM public.matches AS m
  WHERE m.id = v_match_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Match not found';
  END IF;

  -- Verrouiller la réservation du joueur.
  SELECT r.*
  INTO v_reservation
  FROM public.reservations AS r
  WHERE r.id = p_reservation_id
    AND r.player_id = v_player_id
  FOR UPDATE;

  IF v_reservation.status NOT IN ('confirmed', 'waitlisted') THEN
    RAISE EXCEPTION 'Reservation cannot be cancelled';
  END IF;

  IF v_match.starts_at <= pg_catalog.now() THEN
    RAISE EXCEPTION 'This match has already started';
  END IF;

  v_was_confirmed := v_reservation.status = 'confirmed';

  -- Dans les deux cas, seule la réservation ciblée est annulée.
  UPDATE public.reservations
  SET status = 'cancelled',
      updated_at = pg_catalog.now()
  WHERE id = p_reservation_id
  RETURNING * INTO v_reservation;

  -- Une place confirmée libérée déclenche la promotion FIFO.
  -- Quitter la liste d'attente ne doit promouvoir personne.
  IF v_was_confirmed THEN
    SELECT r.*
    INTO v_next_reservation
    FROM public.reservations AS r
    WHERE r.match_id = v_match_id
      AND r.status = 'waitlisted'
    ORDER BY r.created_at ASC, r.id ASC
    LIMIT 1
    FOR UPDATE;

    IF FOUND THEN
      UPDATE public.reservations
      SET status = 'confirmed',
          updated_at = pg_catalog.now()
      WHERE id = v_next_reservation.id;
    END IF;
  END IF;

  RETURN v_reservation;
END;
$function$;

COMMENT ON FUNCTION public.cancel_match_reservation(uuid) IS
'Annule une réservation confirmée ou permet au joueur de quitter sa liste d’attente. La promotion FIFO est déclenchée uniquement lorsqu’une réservation confirmée est annulée.';