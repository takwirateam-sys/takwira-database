-- Include the localized match title in internal match_updated notifications.
-- The title is selected in the same language as the translation actually used.

create or replace function public.notify_players_match_updated()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_template_id uuid;
  v_event_key text;
  v_changed_fields text[] := array[]::text[];
  v_match_name text;
begin
  if old.starts_at is not distinct from new.starts_at
     and old.ends_at is not distinct from new.ends_at then
    return new;
  end if;

  if new.status <> 'published' then
    return new;
  end if;

  if old.starts_at is distinct from new.starts_at then
    v_changed_fields := array_append(v_changed_fields, 'starts_at');
  end if;

  if old.ends_at is distinct from new.ends_at then
    v_changed_fields := array_append(v_changed_fields, 'ends_at');
  end if;

  select id
    into v_template_id
  from public.notification_templates
  where code = 'match_updated'
    and is_active = true
    and internal_enabled = true
  limit 1;

  if v_template_id is null then
    return new;
  end if;

  v_event_key := 'match_updated:' || new.id::text || ':' || new.updated_at::text;

  insert into public.notifications (
    user_id, template_id, type, language_code, title, body, data, event_key
  )
  select
    r.player_id,
    v_template_id,
    'match_updated',
    coalesce(tr.language_code, 'fr'),
    case
      when coalesce(tr.language_code, 'fr') = 'ar-TN'
        then 'تم تعديل المباراة: ' || coalesce(nullif(new.title_ar, ''), nullif(new.title_fr, ''), 'مباراة')
      else 'Match modifié : ' || coalesce(nullif(new.title_fr, ''), nullif(new.title_ar, ''), 'Match')
    end,
    tr.body,
    jsonb_build_object(
      'type', 'match',
      'match_id', new.id,
      'match_name', case
        when coalesce(tr.language_code, 'fr') = 'ar-TN'
          then coalesce(nullif(new.title_ar, ''), nullif(new.title_fr, ''), 'مباراة')
        else coalesce(nullif(new.title_fr, ''), nullif(new.title_ar, ''), 'Match')
      end,
      'changed_fields', to_jsonb(v_changed_fields),
      'previous_starts_at', old.starts_at,
      'new_starts_at', new.starts_at,
      'previous_ends_at', old.ends_at,
      'new_ends_at', new.ends_at
    ),
    v_event_key
  from public.reservations r
  join public.profiles p on p.id = r.player_id
  left join lateral (
    select nt.language_code, nt.title, nt.body
    from public.notification_translations nt
    where nt.template_id = v_template_id
      and nt.language_code in (p.preferred_language, 'fr')
    order by
      (nt.language_code = p.preferred_language) desc,
      (nt.language_code = 'fr') desc
    limit 1
  ) tr on true
  where r.match_id = new.id
    and r.status = 'confirmed'
    and tr.title is not null
    and tr.body is not null
  on conflict (user_id, event_key) do nothing;

  return new;
end;
$$;

revoke all on function public.notify_players_match_updated() from public, anon, authenticated;
