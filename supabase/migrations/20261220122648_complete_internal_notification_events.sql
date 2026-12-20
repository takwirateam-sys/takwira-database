-- TAKWIRA: connect all internal notification events to their business events.
-- Push delivery remains disabled; this migration only creates in-app notifications.

create or replace function public.emit_internal_notification(
  p_user_id uuid,
  p_code text,
  p_event_key text,
  p_data jsonb default '{}'::jsonb,
  p_match_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_template_id uuid;
  v_language text;
  v_title text;
  v_body text;
  v_match_name text;
begin
  if p_user_id is null or p_event_key is null then return; end if;

  select id into v_template_id
  from public.notification_templates
  where code = p_code and is_active = true and internal_enabled = true
  limit 1;
  if v_template_id is null then return; end if;

  select coalesce(preferred_language, 'fr') into v_language
  from public.profiles where id = p_user_id;
  v_language := coalesce(v_language, 'fr');

  select coalesce(nullif(title_fr, ''), nullif(title_ar, ''), 'Match')
    into v_match_name
  from public.matches where id = p_match_id;

  if v_language = 'ar-TN' and p_match_id is not null then
    select coalesce(nullif(title_ar, ''), nullif(title_fr, ''), 'مباراة')
      into v_match_name
    from public.matches where id = p_match_id;
  end if;

  select nt.title, nt.body, nt.language_code
    into v_title, v_body, v_language
  from public.notification_translations nt
  where nt.template_id = v_template_id
    and nt.language_code in (v_language, 'fr')
  order by (nt.language_code = v_language) desc, (nt.language_code = 'fr') desc
  limit 1;

  if v_title is null or v_body is null then return; end if;

  if p_match_id is not null and v_match_name is not null then
    if v_language = 'ar-TN' then
      v_title := v_title || ' — ' || v_match_name;
    else
      v_title := v_title || ' : ' || v_match_name;
    end if;
  end if;

  insert into public.notifications (
    user_id, template_id, type, language_code, title, body, data, event_key
  )
  values (
    p_user_id, v_template_id, p_code, v_language, v_title, v_body,
    coalesce(p_data, '{}'::jsonb) ||
      case when p_match_id is not null then
        jsonb_build_object('type','match','match_id',p_match_id,'match_name',v_match_name)
      else '{}'::jsonb end,
    p_event_key
  )
  on conflict (user_id, event_key) do nothing;
end;
$$;

revoke all on function public.emit_internal_notification(uuid, text, text, jsonb, uuid)
  from public, anon, authenticated;

create or replace function public.notify_players_match_lifecycle()
returns trigger language plpgsql security definer
set search_path = public, pg_temp
as $$
declare
  v_code text;
  v_player record;
  v_event_key text;
  v_payload jsonb;
begin
  if old.status = 'published' and new.status = 'cancelled' then
    v_code := 'match_cancelled';
  elsif old.starts_at is distinct from new.starts_at
     or old.ends_at is distinct from new.ends_at then
    if new.status <> 'published' then return new; end if;
    if new.starts_at > old.starts_at then v_code := 'match_postponed';
    else v_code := 'match_updated'; end if;
  else
    return new;
  end if;

  v_event_key := v_code || ':' || new.id::text || ':' || new.updated_at::text;
  v_payload := jsonb_build_object(
    'previous_starts_at',old.starts_at,'new_starts_at',new.starts_at,
    'previous_ends_at',old.ends_at,'new_ends_at',new.ends_at,
    'previous_status',old.status,'new_status',new.status
  );

  for v_player in
    select distinct r.player_id from public.reservations r
    where r.match_id = new.id and r.status in ('confirmed','waitlisted')
  loop
    perform public.emit_internal_notification(
      v_player.player_id,v_code,v_event_key,v_payload,new.id
    );
  end loop;
  return new;
end;
$$;

drop trigger if exists matches_notify_players_updated on public.matches;
create trigger matches_notify_players_lifecycle
after update of status, starts_at, ends_at on public.matches
for each row execute function public.notify_players_match_lifecycle();

create or replace function public.notify_player_waitlist_promotion()
returns trigger language plpgsql security definer
set search_path = public, pg_temp
as $$
declare v_match public.matches%rowtype;
begin
  if old.status is distinct from 'waitlisted'
     or new.status is distinct from 'confirmed' then return new; end if;

  select * into v_match from public.matches where id = new.match_id;
  if not found or v_match.status <> 'published' then return new; end if;

  perform public.emit_internal_notification(
    new.player_id,'waitlist_promoted',
    'waitlist_promoted:' || new.id::text || ':' || new.updated_at::text,
    jsonb_build_object('reservation_id',new.id),new.match_id
  );
  return new;
end;
$$;

drop trigger if exists reservations_notify_waitlist_promotion on public.reservations;
create trigger reservations_notify_waitlist_promotion
after update of status on public.reservations
for each row when (old.status is distinct from new.status)
execute function public.notify_player_waitlist_promotion();

create or replace function public.notify_player_attendance_result()
returns trigger language plpgsql security definer
set search_path = public, pg_temp
as $$
declare v_code text;
begin
  if new.status <> 'confirmed' or new.attendance_status is null
     or old.attendance_status is not distinct from new.attendance_status then
    return new;
  end if;

  v_code := case new.attendance_status
    when 'present' then 'attendance_present'
    when 'absent' then 'attendance_absent'
    else null end;

  if v_code is not null then
    perform public.emit_internal_notification(
      new.player_id,v_code,
      v_code || ':' || new.id::text || ':' || new.attendance_marked_at::text,
      jsonb_build_object(
        'reservation_id',new.id,'attendance_status',new.attendance_status,
        'attendance_method',new.attendance_method,
        'attendance_marked_at',new.attendance_marked_at
      ),
      new.match_id
    );
  end if;
  return new;
end;
$$;

drop trigger if exists reservations_notify_attendance on public.reservations;
create trigger reservations_notify_attendance
after update of attendance_status on public.reservations
for each row when (old.attendance_status is distinct from new.attendance_status)
execute function public.notify_player_attendance_result();

create or replace function public.notify_players_reliability_on_match_completion()
returns trigger language plpgsql security definer
set search_path = public, pg_temp
as $$
declare
  v_player record;
  v_count bigint;
  v_present bigint;
  v_previous_count bigint;
  v_previous_present bigint;
  v_previous_score numeric;
  v_new_score numeric;
  v_code text;
begin
  if old.status = 'completed' or new.status <> 'completed' then return new; end if;

  for v_player in
    select r.player_id,
      count(*) filter (where r.attendance_status in ('present','absent')) as evaluated_count,
      count(*) filter (where r.attendance_status = 'present') as present_count
    from public.reservations r
    join public.matches m on m.id = r.match_id
    where r.player_id in (
      select r2.player_id from public.reservations r2
      where r2.match_id = new.id and r2.status = 'confirmed'
        and r2.attendance_status in ('present','absent')
    )
      and r.status = 'confirmed'
      and r.attendance_status in ('present','absent')
      and m.status = 'completed'
    group by r.player_id
  loop
    v_count := v_player.evaluated_count;
    v_present := v_player.present_count;
    v_previous_count := v_count - 1;

    select count(*) filter (where r.attendance_status = 'present')
      into v_previous_present
    from public.reservations r
    join public.matches m on m.id = r.match_id
    where r.player_id = v_player.player_id
      and r.status = 'confirmed'
      and r.attendance_status in ('present','absent')
      and m.status = 'completed'
      and m.id <> new.id;

    v_previous_score := case when v_previous_count >= 3
      then round(100.0 * v_previous_present / nullif(v_previous_count,0),2)
      else null end;
    v_new_score := case when v_count >= 3
      then round(100.0 * v_present / nullif(v_count,0),2)
      else null end;

    if v_previous_count < 3 and v_count >= 3 then v_code := 'reliability_unlocked';
    elsif v_previous_count >= 3 and v_previous_score is distinct from v_new_score
      then v_code := 'reliability_updated';
    else v_code := null;
    end if;

    if v_code is not null then
      perform public.emit_internal_notification(
        v_player.player_id,v_code,
        v_code || ':' || new.id::text || ':' || v_player.player_id::text,
        jsonb_build_object(
          'evaluated_matches',v_count,'present_count',v_present,
          'absent_count',v_count-v_present,'reliability_score',v_new_score
        ),
        new.id
      );
    end if;
  end loop;
  return new;
end;
$$;

drop trigger if exists matches_notify_reliability_completed on public.matches;
create trigger matches_notify_reliability_completed
after update of status on public.matches
for each row when (old.status is distinct from new.status and new.status = 'completed')
execute function public.notify_players_reliability_on_match_completion();

create or replace function public.dispatch_match_reminders()
returns integer language plpgsql security definer
set search_path = public, pg_temp
as $$
declare
  v_match record;
  v_player record;
  v_count integer := 0;
begin
  for v_match in
    select m.id,m.starts_at from public.matches m
    where m.status = 'published'
      and m.starts_at > now() + interval '23 hours 59 minutes'
      and m.starts_at <= now() + interval '24 hours'
  loop
    for v_player in
      select distinct r.player_id from public.reservations r
      where r.match_id = v_match.id and r.status = 'confirmed'
    loop
      perform public.emit_internal_notification(
        v_player.player_id,'match_reminder',
        'match_reminder:' || v_match.id::text || ':' || v_player.player_id::text,
        jsonb_build_object('match_starts_at',v_match.starts_at),v_match.id
      );
      v_count := v_count + 1;
    end loop;
  end loop;
  return v_count;
end;
$$;

revoke all on function public.dispatch_match_reminders() from public, anon, authenticated;

create extension if not exists pg_cron with schema pg_catalog;
grant usage on schema cron to postgres;
grant all privileges on all tables in schema cron to postgres;

do $$
begin
  if exists (select 1 from cron.job where jobname = 'takwira-match-reminders') then
    perform cron.unschedule(jobid) from cron.job where jobname = 'takwira-match-reminders';
  end if;
end;
$$;

select cron.schedule('takwira-match-reminders','* * * * *',
  'select public.dispatch_match_reminders();');

insert into public.notification_translations (template_id,language_code,title,body)
select t.id,'ar-TN',v.title,v.body
from public.notification_templates t
join (values
 ('waitlist_promoted','تم تأكيد مكانك!','تمت ترقيتك من قائمة الانتظار وأصبح مكانك مؤكداً في المباراة.'),
 ('match_cancelled','تم إلغاء المباراة','تم إلغاء المباراة التي سجلت فيها من قبل المنظم.'),
 ('match_postponed','تم تأجيل المباراة','تم تأجيل مباراتك. يرجى الاطلاع على الموعد الجديد والتفاصيل.'),
 ('match_reminder','مباراتك تقترب!','تذكير: مباراتك بعد 24 ساعة. افتح التطبيق للاطلاع على التفاصيل.'),
 ('match_updated','تم تعديل المباراة','تم تغيير معلومات المباراة. يرجى الاطلاع على التفاصيل الجديدة.'),
 ('attendance_present','تم تسجيل حضورك','تم تأكيد حضورك في المباراة.'),
 ('attendance_absent','تم تسجيل غيابك','تم تسجيل غيابك عن المباراة.'),
 ('reliability_unlocked','أصبحت نسبة موثوقيتك متاحة!','لقد أكملت العدد المطلوب من المباريات وأصبحت نسبة موثوقيتك متاحة.'),
 ('reliability_updated','تم تحديث نسبة موثوقيتك','تم تحديث نسبة موثوقيتك بعد تقييم مبارياتك الأخيرة.')
) as v(code,title,body) on v.code=t.code
on conflict (template_id,language_code)
do update set title=excluded.title,body=excluded.body,updated_at=now();

update public.notification_translations
set body='N’oublie pas ton match prévu dans 24 heures. Ouvre l’application pour consulter les détails.',
    updated_at=now()
where language_code='fr'
  and template_id=(select id from public.notification_templates where code='match_reminder');
