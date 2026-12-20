-- TAKWIRA push delivery: token registration, per-device outbox, Expo tickets/receipts,
-- retry scheduling, one-hour reminder idempotency, and outbox retention.

create extension if not exists pg_net;

alter table public.notification_outbox
  add column if not exists device_token_id uuid references public.device_push_tokens(id) on delete set null,
  add column if not exists expo_ticket_id text,
  add column if not exists expo_receipt jsonb,
  add column if not exists receipt_check_after timestamptz,
  add column if not exists receipt_attempts integer not null default 0,
  add column if not exists last_attempt_at timestamptz;

alter table public.notification_outbox
  drop constraint if exists notification_outbox_status_check;
alter table public.notification_outbox
  add constraint notification_outbox_status_check
  check (status in ('pending', 'processing', 'awaiting_receipt', 'processed', 'failed'));

create index if not exists notification_outbox_receipts_idx
  on public.notification_outbox (receipt_check_after, created_at)
  where status = 'awaiting_receipt';

create index if not exists notification_outbox_retention_idx
  on public.notification_outbox (processed_at)
  where status in ('processed', 'failed');

grant select, insert, update, delete on public.notification_outbox to service_role;
grant select, insert, update, delete on public.device_push_tokens to service_role;

create or replace function public.register_device_push_token(
  p_expo_push_token text,
  p_platform text,
  p_device_id text default null
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if p_platform not in ('ios', 'android') then
    raise exception 'Unsupported device platform' using errcode = '22023';
  end if;
  if p_expo_push_token is null
     or p_expo_push_token !~ '^(Expo|Exponent)PushToken\[[[:alnum:]_-]+\]$' then
    raise exception 'Invalid Expo push token' using errcode = '22023';
  end if;

  insert into public.device_push_tokens (
    user_id, expo_push_token, platform, device_id, is_active, last_seen_at
  )
  values (
    v_user_id, p_expo_push_token, p_platform, nullif(p_device_id, ''), true, now()
  )
  on conflict (expo_push_token) do update
    set user_id = excluded.user_id,
        platform = excluded.platform,
        device_id = excluded.device_id,
        is_active = true,
        last_seen_at = now(),
        updated_at = now();
end;
$$;

revoke all on function public.register_device_push_token(text, text, text)
  from public, anon;
grant execute on function public.register_device_push_token(text, text, text)
  to authenticated;

create or replace function public.unregister_device_push_token(p_expo_push_token text)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  update public.device_push_tokens
  set is_active = false, updated_at = now()
  where user_id = auth.uid()
    and expo_push_token = p_expo_push_token;
end;
$$;

revoke all on function public.unregister_device_push_token(text)
  from public, anon;
grant execute on function public.unregister_device_push_token(text)
  to authenticated;

create or replace function private.enqueue_notification_push()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_push_enabled boolean := false;
  v_preference_enabled boolean := true;
begin
  select coalesce(t.push_enabled, false)
    into v_push_enabled
  from public.notification_templates t
  where t.id = new.template_id
    and t.is_active = true;

  if not coalesce(v_push_enabled, false) then
    return new;
  end if;

  select coalesce(np.push_enabled, true)
    into v_preference_enabled
  from (select 1) seed
  left join public.notification_preferences np
    on np.user_id = new.user_id;

  if not coalesce(v_preference_enabled, true) then
    return new;
  end if;

  insert into public.notification_outbox (
    event_key, event_type, payload, device_token_id
  )
  select
    'push:' || new.id::text || ':' || d.id::text,
    new.type,
    jsonb_build_object(
      'notification_id', new.id,
      'user_id', new.user_id,
      'expo_push_token', d.expo_push_token,
      'title', new.title,
      'body', new.body,
      'data', new.data,
      'language_code', new.language_code
    ),
    d.id
  from public.device_push_tokens d
  where d.user_id = new.user_id
    and d.is_active = true
  on conflict (event_key) do nothing;

  return new;
end;
$$;

revoke all on function private.enqueue_notification_push() from public, anon, authenticated;

drop trigger if exists notifications_enqueue_push on public.notifications;
create trigger notifications_enqueue_push
after insert on public.notifications
for each row execute function private.enqueue_notification_push();

create or replace function public.claim_notification_outbox(p_batch_size integer default 100)
returns setof public.notification_outbox
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  return query
  with candidates as (
    select o.id
    from public.notification_outbox o
    where (
      (o.status = 'pending' and o.available_at <= now())
      or
      (o.status = 'awaiting_receipt' and o.receipt_check_after <= now())
    )
    order by coalesce(o.receipt_check_after, o.available_at), o.created_at
    for update skip locked
    limit least(greatest(coalesce(p_batch_size, 100), 1), 200)
  )
  update public.notification_outbox o
  set status = 'processing',
      attempts = o.attempts + case when o.status = 'pending' then 1 else 0 end,
      receipt_attempts = o.receipt_attempts + case when o.status = 'awaiting_receipt' then 1 else 0 end,
      last_attempt_at = now()
  from candidates c
  where o.id = c.id
  returning o.*;
end;
$$;

revoke all on function public.claim_notification_outbox(integer)
  from public, anon, authenticated;
grant execute on function public.claim_notification_outbox(integer)
  to service_role;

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
  v_slot text;
begin
  for v_match in
    select m.id, m.starts_at
    from public.matches m
    where m.status = 'published'
      and m.starts_at > now() + interval '59 minutes'
      and m.starts_at <= now() + interval '60 minutes'
  loop
    v_slot := to_char(v_match.starts_at at time zone 'UTC', 'YYYYMMDD"T"HH24MISS"Z"');

    for v_player in
      select distinct r.player_id
      from public.reservations r
      where r.match_id = v_match.id
        and r.status = 'confirmed'
    loop
      perform public.emit_internal_notification(
        v_player.player_id,
        'match_reminder',
        'match_reminder:' || v_match.id::text || ':' || v_player.player_id::text || ':1h_before:' || v_slot,
        jsonb_build_object('match_starts_at', v_match.starts_at, 'reminder_slot', '1h_before'),
        v_match.id
      );
      v_count := v_count + 1;
    end loop;
  end loop;
  return v_count;
end;
$$;

revoke all on function public.dispatch_match_reminders() from public, anon, authenticated;

do $$
begin
  if exists (select 1 from cron.job where jobname = 'takwira-notification-outbox-retention') then
    perform cron.unschedule(jobid)
    from cron.job
    where jobname = 'takwira-notification-outbox-retention';
  end if;
  perform cron.schedule(
    'takwira-notification-outbox-retention',
    '30 3 * * *',
    $job$
      delete from public.notification_outbox
      where (status = 'processed' and processed_at < now() - interval '30 days')
         or (status = 'failed' and processed_at < now() - interval '90 days');
    $job$
  );
end;
$$;

do $$
begin
  if not exists (select 1 from vault.secrets where name = 'takwira_project_url') then
    perform vault.create_secret('https://yamfnmlgykmbrqwqatjw.supabase.co', 'takwira_project_url');
  end if;
  if not exists (select 1 from vault.secrets where name = 'takwira_publishable_key') then
    perform vault.create_secret('sb_publishable_NvwSWPcnWYs4iCEhrDvHJA_upVXu3CT', 'takwira_publishable_key');
  end if;
  if exists (select 1 from cron.job where jobname = 'takwira-process-push-outbox') then
    perform cron.unschedule(jobid)
    from cron.job
    where jobname = 'takwira-process-push-outbox';
  end if;
  perform cron.schedule(
    'takwira-process-push-outbox',
    '* * * * *',
    $job$
      select net.http_post(
        url := (select decrypted_secret from vault.decrypted_secrets where name = 'takwira_project_url')
          || '/functions/v1/process-notifications',
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'takwira_publishable_key'),
          'apikey', (select decrypted_secret from vault.decrypted_secrets where name = 'takwira_publishable_key')
        ),
        body := '{"source":"cron"}'::jsonb
      );
    $job$
  );
end;
$$;
