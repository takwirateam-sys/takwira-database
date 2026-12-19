CREATE OR REPLACE FUNCTION public.get_my_waitlist_position(p_match_id uuid)
RETURNS TABLE (
  queue_position integer,
  queue_total integer
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_player_id uuid;
BEGIN
  v_player_id := auth.uid();

  IF v_player_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required'
      USING ERRCODE = '28000';
  END IF;

  RETURN QUERY
  WITH my_reservation AS (
    SELECT r.id, r.created_at
    FROM public.reservations AS r
    WHERE r.match_id = p_match_id
      AND r.player_id = v_player_id
      AND r.status = 'waitlisted'
    LIMIT 1
  ),
  queue AS (
    SELECT r.id, r.created_at
    FROM public.reservations AS r
    WHERE r.match_id = p_match_id
      AND r.status = 'waitlisted'
  )
  SELECT
    (
      SELECT pg_catalog.count(*)::integer
      FROM queue AS q
      CROSS JOIN my_reservation AS mine
      WHERE (q.created_at, q.id) <= (mine.created_at, mine.id)
    ) AS queue_position,
    (SELECT pg_catalog.count(*)::integer FROM queue) AS queue_total
  WHERE EXISTS (SELECT 1 FROM my_reservation);
END;
$function$;

REVOKE ALL ON FUNCTION public.get_my_waitlist_position(uuid) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.get_my_waitlist_position(uuid) FROM anon;
GRANT EXECUTE ON FUNCTION public.get_my_waitlist_position(uuid) TO authenticated;

COMMENT ON FUNCTION public.get_my_waitlist_position(uuid) IS
'Returns the authenticated player position and total size in the FIFO waitlist for a match. Only the caller own waitlist position is exposed.';