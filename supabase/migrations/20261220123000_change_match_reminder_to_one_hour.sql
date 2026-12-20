-- TAKWIRA: send the in-app match reminder one hour before kickoff.
create or replace function public.dispatch_match_reminders()
returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_match record;
  v_player record;
  v_count integer := 0;
begin
  for v_match in
    select m.id, m.starts_at
    from public.matches m
    where m.status = 'published'
      and m.starts_at > now() + interval '59 minutes'
      and m.starts_at <= now() + interval '60 minutes'
  loop
    for v_player in
      select distinct r.player_id
      from public.reservations r
      where r.match_id = v_match.id
        and r.status = 'confirmed'
    loop
      perform public.emit_internal_notification(
        v_player.player_id,
        'match_reminder',
        'match_reminder:' || v_match.id::text || ':' || v_player.player_id::text,
        jsonb_build_object('match_starts_at', v_match.starts_at),
        v_match.id
      );
      v_count := v_count + 1;
    end loop;
  end loop;
  return v_count;
end;
$$;

revoke all on function public.dispatch_match_reminders() from public, anon, authenticated;

update public.notification_translations
set body = 'N’oublie pas ton match prévu dans une heure. Ouvre l’application pour consulter les détails.',
    updated_at = now()
where language_code = 'fr'
  and template_id = (select id from public.notification_templates where code = 'match_reminder');

update public.notification_translations
set body = 'تذكير: مباراتك بعد ساعة واحدة. افتح التطبيق للاطلاع على التفاصيل.',
    updated_at = now()
where language_code = 'ar-TN'
  and template_id = (select id from public.notification_templates where code = 'match_reminder');
