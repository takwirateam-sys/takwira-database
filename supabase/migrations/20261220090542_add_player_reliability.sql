-- Expose the authenticated player's reliability statistics.
-- Only completed matches with confirmed reservations and an explicit
-- present/absent attendance status are included. The percentage is hidden
-- until the player reaches three evaluated matches.
CREATE OR REPLACE FUNCTION public.get_my_player_reliability()
RETURNS TABLE (
  present_count bigint,
  absent_count bigint,
  evaluated_matches bigint,
  reliability_score numeric
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $function$
  SELECT
    count(*) FILTER (WHERE r.attendance_status = 'present')::bigint AS present_count,
    count(*) FILTER (WHERE r.attendance_status = 'absent')::bigint AS absent_count,
    count(*) FILTER (
      WHERE r.attendance_status IN ('present', 'absent')
    )::bigint AS evaluated_matches,
    CASE
      WHEN count(*) FILTER (
        WHERE r.attendance_status IN ('present', 'absent')
      ) >= 3
      THEN round(
        100.0 * count(*) FILTER (WHERE r.attendance_status = 'present')
        / NULLIF(count(*) FILTER (
            WHERE r.attendance_status IN ('present', 'absent')
          ), 0),
        2
      )
      ELSE NULL
    END AS reliability_score
  FROM public.reservations AS r
  INNER JOIN public.matches AS m ON m.id = r.match_id
  WHERE r.player_id = (SELECT auth.uid())
    AND r.status = 'confirmed'
    AND m.status = 'completed'
    AND r.attendance_status IN ('present', 'absent');
$function$;

REVOKE ALL ON FUNCTION public.get_my_player_reliability() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_player_reliability() TO authenticated;

COMMENT ON FUNCTION public.get_my_player_reliability() IS
  'Returns the authenticated player attendance reliability. Only completed matches with confirmed reservations and explicit present/absent attendance are counted. The percentage is NULL until three matches are evaluated.';
