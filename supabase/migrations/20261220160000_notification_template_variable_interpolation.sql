-- TAKWIRA: central notification template variable interpolation.
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

CREATE OR REPLACE FUNCTION private.render_notification_template(p_template text, p_variables jsonb)
 RETURNS text
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
AS $function$
declare
  v_key text;
  v_value text;
  v_result text := coalesce(p_template, '');
begin
  for v_key, v_value in
    select key, value from pg_catalog.jsonb_each_text(coalesce(p_variables, '{}'::jsonb))
  loop
    v_result := pg_catalog.replace(v_result, '{{' || v_key || '}}', coalesce(v_value, ''));
  end loop;
  return v_result;
end;
$function$
;

revoke all on function private.render_notification_template(text, jsonb)
  from public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.emit_internal_notification(p_user_id uuid, p_code text, p_event_key text, p_data jsonb DEFAULT '{}'::jsonb, p_match_id uuid DEFAULT NULL::uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_template_id uuid;
  v_language text := 'fr';
  v_title text;
  v_body text;
  v_title_has_match_name boolean := false;
  v_match_name text;
  v_player_name text := '';
  v_match record;
  v_match_found boolean := false;
  v_reservation_id uuid;
  v_reservation_status text;
  v_reservation_created_at timestamptz;
  v_waitlist_position integer;
  v_confirmed_count integer := 0;
  v_available_places integer;
  v_evaluated_count integer := 0;
  v_present_count integer := 0;
  v_absent_count integer := 0;
  v_reliability_score text := '';
  v_previous_starts_at timestamptz;
  v_new_starts_at timestamptz;
  v_previous_ends_at timestamptz;
  v_new_ends_at timestamptz;
  v_changed_fields text := '';
  v_attendance_status text := '';
  v_reservation_status_label text := '';
  v_variables jsonb;
begin
  if p_user_id is null or p_event_key is null then return; end if;
  select id into v_template_id from public.notification_templates
  where code = p_code and is_active = true and internal_enabled = true limit 1;
  if v_template_id is null then return; end if;

  select coalesce(nullif(preferred_language, ''), 'fr'), coalesce(nullif(full_name, ''), '')
    into v_language, v_player_name
  from public.profiles where id = p_user_id;
  v_language := coalesce(v_language, 'fr');
  v_player_name := coalesce(v_player_name, '');

  if p_match_id is not null then
    select m.title_fr, m.title_ar, m.starts_at, m.ends_at, m.format, m.capacity,
      pitch.name_fr as pitch_name_fr, pitch.name_ar as pitch_name_ar,
      venue.name_fr as venue_name_fr, venue.name_ar as venue_name_ar,
      venue.address_fr, venue.address_ar, organizer.full_name as organizer_name
    into v_match
    from public.matches m
    left join public.pitches pitch on pitch.id = m.pitch_id
    left join public.venues venue on venue.id = pitch.venue_id
    left join public.profiles organizer on organizer.id = m.organizer_id
    where m.id = p_match_id;
    v_match_found := found;
  end if;

  if not v_match_found then
    select null::text as title_fr, null::text as title_ar,
      null::timestamptz as starts_at, null::timestamptz as ends_at,
      null::text as format, null::integer as capacity,
      null::text as pitch_name_fr, null::text as pitch_name_ar,
      null::text as venue_name_fr, null::text as venue_name_ar,
      null::text as address_fr, null::text as address_ar,
      null::text as organizer_name
    into v_match;
  else
    if v_language = 'ar-TN' then
      v_match_name := coalesce(nullif(v_match.title_ar, ''), nullif(v_match.title_fr, ''), 'مباراة');
    else
      v_match_name := coalesce(nullif(v_match.title_fr, ''), nullif(v_match.title_ar, ''), 'Match');
    end if;
  end if;

  if nullif(p_data->>'reservation_id', '') is not null then
    v_reservation_id := (p_data->>'reservation_id')::uuid;
  end if;
  if v_reservation_id is not null then
    select r.status, r.created_at into v_reservation_status, v_reservation_created_at
    from public.reservations r where r.id = v_reservation_id and r.player_id = p_user_id limit 1;
  elsif p_match_id is not null then
    select r.id, r.status, r.created_at into v_reservation_id, v_reservation_status, v_reservation_created_at
    from public.reservations r where r.match_id = p_match_id and r.player_id = p_user_id
    order by r.created_at desc limit 1;
  end if;

  if p_match_id is not null then
    select count(*)::integer into v_confirmed_count from public.reservations r
    where r.match_id = p_match_id and r.status = 'confirmed';
    if v_match_found and v_match.capacity is not null then
      v_available_places := greatest(v_match.capacity - v_confirmed_count, 0);
    end if;
  end if;

  if p_code = 'waitlist_promoted' and v_reservation_created_at is not null and p_match_id is not null then
    select (count(*) + 1)::integer into v_waitlist_position from public.reservations r
    where r.match_id = p_match_id and r.status = 'waitlisted'
      and (r.created_at, r.id) < (v_reservation_created_at, v_reservation_id);
  end if;

  select count(*) filter (where r.attendance_status in ('present', 'absent'))::integer,
         count(*) filter (where r.attendance_status = 'present')::integer
    into v_evaluated_count, v_present_count
  from public.reservations r join public.matches m on m.id = r.match_id
  where r.player_id = p_user_id and r.status = 'confirmed'
    and r.attendance_status in ('present', 'absent') and m.status = 'completed';
  v_absent_count := greatest(v_evaluated_count - v_present_count, 0);

  if v_evaluated_count >= 3 then
    v_reliability_score := pg_catalog.to_char(
      coalesce(nullif(p_data->>'reliability_score', '')::numeric,
        100.0 * v_present_count / nullif(v_evaluated_count, 0)),
      'FM990.00'
    ) || '%';
  end if;

  v_previous_starts_at := nullif(p_data->>'previous_starts_at', '')::timestamptz;
  v_new_starts_at := coalesce(nullif(p_data->>'new_starts_at', '')::timestamptz, v_match.starts_at);
  v_previous_ends_at := nullif(p_data->>'previous_ends_at', '')::timestamptz;
  v_new_ends_at := coalesce(nullif(p_data->>'new_ends_at', '')::timestamptz, v_match.ends_at);

  if pg_catalog.jsonb_typeof(p_data->'changed_fields') = 'array' then
    select pg_catalog.string_agg(value, ', ') into v_changed_fields
    from pg_catalog.jsonb_array_elements_text(p_data->'changed_fields');
  else
    v_changed_fields := coalesce(p_data->>'changed_fields', '');
  end if;

  v_attendance_status := coalesce(p_data->>'attendance_status', '');
  if v_language = 'ar-TN' then
    v_attendance_status := case v_attendance_status when 'present' then 'حاضر' when 'absent' then 'غائب' else v_attendance_status end;
    v_reservation_status_label := case coalesce(v_reservation_status, '')
      when 'confirmed' then 'مؤكدة' when 'waitlisted' then 'في قائمة الانتظار'
      when 'cancelled' then 'ملغاة' else coalesce(v_reservation_status, '') end;
  else
    v_attendance_status := case v_attendance_status when 'present' then 'Présent' when 'absent' then 'Absent' else v_attendance_status end;
    v_reservation_status_label := case coalesce(v_reservation_status, '')
      when 'confirmed' then 'Confirmée' when 'waitlisted' then 'En liste d’attente'
      when 'cancelled' then 'Annulée' else coalesce(v_reservation_status, '') end;
  end if;

  select nt.title, nt.body, nt.language_code into v_title, v_body, v_language
  from public.notification_translations nt
  where nt.template_id = v_template_id and nt.language_code in (v_language, 'fr')
  order by (nt.language_code = v_language) desc, (nt.language_code = 'fr') desc limit 1;
  if v_title is null or v_body is null then return; end if;
  v_title_has_match_name := pg_catalog.strpos(v_title, '{{match_name}}') > 0;

  v_variables := pg_catalog.jsonb_build_object(
    'player_name', v_player_name,
    'match_name', coalesce(v_match_name, ''),
    'match_date', case when v_match.starts_at is not null then pg_catalog.to_char(v_match.starts_at at time zone 'Africa/Tunis', 'DD/MM/YYYY') else '' end,
    'match_time', case when v_match.starts_at is not null then pg_catalog.to_char(v_match.starts_at at time zone 'Africa/Tunis', 'HH24:MI') else '' end,
    'match_end_time', case when v_match.ends_at is not null then pg_catalog.to_char(v_match.ends_at at time zone 'Africa/Tunis', 'HH24:MI') else '' end,
    'match_location', case when v_language = 'ar-TN'
      then coalesce(nullif(v_match.pitch_name_ar, ''), nullif(v_match.pitch_name_fr, ''), nullif(v_match.venue_name_ar, ''), nullif(v_match.venue_name_fr, ''), '')
      else coalesce(nullif(v_match.pitch_name_fr, ''), nullif(v_match.pitch_name_ar, ''), nullif(v_match.venue_name_fr, ''), nullif(v_match.venue_name_ar, ''), '') end,
    'match_address', case when v_language = 'ar-TN' then coalesce(nullif(v_match.address_ar, ''), nullif(v_match.address_fr, ''), '')
      else coalesce(nullif(v_match.address_fr, ''), nullif(v_match.address_ar, ''), '') end,
    'match_format', coalesce(v_match.format, ''),
    'organizer_name', coalesce(v_match.organizer_name, ''),
    'confirmed_players_count', coalesce(v_confirmed_count, 0)::text,
    'available_places', coalesce(v_available_places, 0)::text,
    'match_capacity', coalesce(v_match.capacity, 0)::text,
    'reservation_status', coalesce(v_reservation_status_label, ''),
    'waitlist_position', coalesce(v_waitlist_position::text, ''),
    'previous_match_date', case when v_previous_starts_at is not null then pg_catalog.to_char(v_previous_starts_at at time zone 'Africa/Tunis', 'DD/MM/YYYY') else '' end,
    'previous_match_time', case when v_previous_starts_at is not null then pg_catalog.to_char(v_previous_starts_at at time zone 'Africa/Tunis', 'HH24:MI') else '' end,
    'new_match_date', case when v_new_starts_at is not null then pg_catalog.to_char(v_new_starts_at at time zone 'Africa/Tunis', 'DD/MM/YYYY') else '' end,
    'new_match_time', case when v_new_starts_at is not null then pg_catalog.to_char(v_new_starts_at at time zone 'Africa/Tunis', 'HH24:MI') else '' end,
    'previous_match_end_time', case when v_previous_ends_at is not null then pg_catalog.to_char(v_previous_ends_at at time zone 'Africa/Tunis', 'HH24:MI') else '' end,
    'new_match_end_time', case when v_new_ends_at is not null then pg_catalog.to_char(v_new_ends_at at time zone 'Africa/Tunis', 'HH24:MI') else '' end,
    'changed_fields', coalesce(v_changed_fields, ''),
    'attendance_status', coalesce(v_attendance_status, ''),
    'reliability_score', coalesce(v_reliability_score, ''),
    'evaluated_matches_count', v_evaluated_count::text,
    'required_matches_count', '3',
    'present_matches_count', v_present_count::text,
    'absent_matches_count', v_absent_count::text
  );

  v_title := private.render_notification_template(v_title, v_variables);
  v_body := private.render_notification_template(v_body, v_variables);
  if p_match_id is not null and coalesce(v_match_name, '') <> '' and not v_title_has_match_name then
    if v_language = 'ar-TN' then v_title := v_title || ' — ' || v_match_name;
    else v_title := v_title || ' : ' || v_match_name; end if;
  end if;

  insert into public.notifications (user_id, template_id, type, language_code, title, body, data, event_key)
  values (p_user_id, v_template_id, p_code, v_language, v_title, v_body,
    coalesce(p_data, '{}'::jsonb) ||
      case when p_match_id is not null then
        pg_catalog.jsonb_build_object('type', 'match', 'match_id', p_match_id, 'match_name', v_match_name)
      else '{}'::jsonb end,
    p_event_key)
  on conflict (user_id, event_key) do nothing;
end;
$function$
;

revoke all on function public.emit_internal_notification(uuid, text, text, jsonb, uuid)
  from public, anon, authenticated;
