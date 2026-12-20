-- TAKWIRA — Notification foundation
-- Additive schema only. Apply after the existing Supabase migration history has
-- been reconciled with the baseline documented in docs/MIGRATIONS.md.

alter table public.profiles
  add column if not exists preferred_language text not null default 'fr';

alter table public.profiles
  drop constraint if exists profiles_preferred_language_check;

alter table public.profiles
  add constraint profiles_preferred_language_check
  check (preferred_language in ('fr', 'ar-TN'));

create table if not exists public.notification_templates (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  description text not null,
  is_active boolean not null default true,
  internal_enabled boolean not null default true,
  push_enabled boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint notification_templates_code_check check (
    code in (
      'waitlist_promoted',
      'match_cancelled',
      'match_postponed',
      'match_reminder',
      'match_updated',
      'attendance_present',
      'attendance_absent',
      'reliability_unlocked',
      'reliability_updated'
    )
  )
);

create table if not exists public.notification_translations (
  id uuid primary key default gen_random_uuid(),
  template_id uuid not null references public.notification_templates(id) on delete cascade,
  language_code text not null,
  title text not null,
  body text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint notification_translations_language_check
    check (language_code in ('fr', 'ar-TN')),
  constraint notification_translations_template_language_key
    unique (template_id, language_code)
);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  template_id uuid references public.notification_templates(id) on delete set null,
  type text not null,
  language_code text not null default 'fr',
  title text not null,
  body text not null,
  data jsonb not null default '{}'::jsonb,
  event_key text not null,
  is_read boolean not null default false,
  read_at timestamptz,
  created_at timestamptz not null default now(),
  constraint notifications_language_check
    check (language_code in ('fr', 'ar-TN')),
  constraint notifications_type_check check (
    type in (
      'waitlist_promoted',
      'match_cancelled',
      'match_postponed',
      'match_reminder',
      'match_updated',
      'attendance_present',
      'attendance_absent',
      'reliability_unlocked',
      'reliability_updated'
    )
  ),
  constraint notifications_read_at_consistency check (
    (is_read = false and read_at is null)
    or (is_read = true and read_at is not null)
  ),
  constraint notifications_user_event_key unique (user_id, event_key)
);

create index if not exists notifications_user_created_at_idx
  on public.notifications (user_id, created_at desc);

create index if not exists notifications_user_unread_idx
  on public.notifications (user_id, created_at desc)
  where is_read = false;

create table if not exists public.device_push_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  expo_push_token text not null unique,
  platform text not null,
  device_id text,
  is_active boolean not null default true,
  last_seen_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint device_push_tokens_platform_check
    check (platform in ('ios', 'android'))
);

create index if not exists device_push_tokens_user_active_idx
  on public.device_push_tokens (user_id)
  where is_active = true;

create table if not exists public.notification_preferences (
  user_id uuid primary key references auth.users(id) on delete cascade,
  push_enabled boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.notification_outbox (
  id uuid primary key default gen_random_uuid(),
  event_key text not null unique,
  event_type text not null,
  payload jsonb not null default '{}'::jsonb,
  status text not null default 'pending',
  attempts integer not null default 0,
  available_at timestamptz not null default now(),
  processed_at timestamptz,
  last_error text,
  created_at timestamptz not null default now(),
  constraint notification_outbox_status_check
    check (status in ('pending', 'processing', 'processed', 'failed')),
  constraint notification_outbox_attempts_check
    check (attempts >= 0)
);

create index if not exists notification_outbox_pending_idx
  on public.notification_outbox (available_at, created_at)
  where status in ('pending', 'processing');

-- Keep updated_at consistent with the existing project trigger helper.
drop trigger if exists notification_templates_set_updated_at on public.notification_templates;
create trigger notification_templates_set_updated_at
  before update on public.notification_templates
  for each row execute function public.set_updated_at();

drop trigger if exists notification_translations_set_updated_at on public.notification_translations;
create trigger notification_translations_set_updated_at
  before update on public.notification_translations
  for each row execute function public.set_updated_at();

drop trigger if exists device_push_tokens_set_updated_at on public.device_push_tokens;
create trigger device_push_tokens_set_updated_at
  before update on public.device_push_tokens
  for each row execute function public.set_updated_at();

drop trigger if exists notification_preferences_set_updated_at on public.notification_preferences;
create trigger notification_preferences_set_updated_at
  before update on public.notification_preferences
  for each row execute function public.set_updated_at();

-- Seed the stable notification catalogue. Text is stored in translations.
insert into public.notification_templates (code, description)
values
  ('waitlist_promoted', 'A player is promoted from the waitlist'),
  ('match_cancelled', 'A match is cancelled'),
  ('match_postponed', 'A match is postponed'),
  ('match_reminder', 'A reminder is sent before a match'),
  ('match_updated', 'Important match information is changed'),
  ('attendance_present', 'A player attendance is recorded as present'),
  ('attendance_absent', 'A player attendance is recorded as absent'),
  ('reliability_unlocked', 'A player reliability score becomes available'),
  ('reliability_updated', 'A player reliability score changes')
on conflict (code) do nothing;

insert into public.notification_translations (template_id, language_code, title, body)
select t.id, 'fr', v.title, v.body
from (values
  ('waitlist_promoted', 'Une place s''est libérée !', 'Tu as été promu depuis la liste d''attente. Ta participation au match est confirmée.'),
  ('match_cancelled', 'Match annulé', 'Le match auquel tu étais inscrit a été annulé par l''organisateur.'),
  ('match_postponed', 'Match reporté', 'Ton match a été reporté. Consulte les nouvelles informations.'),
  ('match_reminder', 'Ton match approche !', 'N''oublie pas ton match prévu {{match_date}} à {{match_time}}.'),
  ('match_updated', 'Match modifié', 'Les informations de ton match ont été modifiées. Consulte les nouveaux détails.'),
  ('attendance_present', 'Présence enregistrée', 'Ta présence au match a été enregistrée.'),
  ('attendance_absent', 'Absence enregistrée', 'Ton absence au match a été enregistrée.'),
  ('reliability_unlocked', 'Ton score est disponible !', 'Tu as atteint le nombre de matchs nécessaires pour débloquer ton score de fiabilité.'),
  ('reliability_updated', 'Score de fiabilité mis à jour', 'Ton score de fiabilité a été mis à jour après l''évaluation de tes derniers matchs.')
) as v(code, title, body)
join public.notification_templates t on t.code = v.code
on conflict (template_id, language_code) do nothing;

alter table public.notification_templates enable row level security;
alter table public.notification_translations enable row level security;
alter table public.notifications enable row level security;
alter table public.device_push_tokens enable row level security;
alter table public.notification_preferences enable row level security;
alter table public.notification_outbox enable row level security;

-- Remove default access before granting the minimal client permissions.
revoke all on public.notification_templates from anon, authenticated;
revoke all on public.notification_translations from anon, authenticated;
revoke all on public.notifications from anon, authenticated;
revoke all on public.device_push_tokens from anon, authenticated;
revoke all on public.notification_preferences from anon, authenticated;
revoke all on public.notification_outbox from anon, authenticated;

grant select, insert, update, delete on public.notification_templates to authenticated;
grant select, insert, update, delete on public.notification_translations to authenticated;
grant select on public.notifications to authenticated;
grant update (is_read, read_at) on public.notifications to authenticated;
grant select, insert, update on public.notification_preferences to authenticated;

-- Only administrators can manage notification catalogue and translations.
drop policy if exists notification_templates_admin_all on public.notification_templates;
create policy notification_templates_admin_all
  on public.notification_templates for all to authenticated
  using (exists (select 1 from public.admins a where a.user_id = auth.uid()))
  with check (exists (select 1 from public.admins a where a.user_id = auth.uid()));

drop policy if exists notification_translations_admin_all on public.notification_translations;
create policy notification_translations_admin_all
  on public.notification_translations for all to authenticated
  using (exists (select 1 from public.admins a where a.user_id = auth.uid()))
  with check (exists (select 1 from public.admins a where a.user_id = auth.uid()));

-- Players can only read their own notifications and update the read state.
drop policy if exists notifications_select_own on public.notifications;
create policy notifications_select_own
  on public.notifications for select to authenticated
  using (user_id = auth.uid());

drop policy if exists notifications_update_own_read_state on public.notifications;
create policy notifications_update_own_read_state
  on public.notifications for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- Players can manage only their own push preference.
drop policy if exists notification_preferences_select_own on public.notification_preferences;
create policy notification_preferences_select_own
  on public.notification_preferences for select to authenticated
  using (user_id = auth.uid());

drop policy if exists notification_preferences_insert_own on public.notification_preferences;
create policy notification_preferences_insert_own
  on public.notification_preferences for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists notification_preferences_update_own on public.notification_preferences;
create policy notification_preferences_update_own
  on public.notification_preferences for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- device_push_tokens and notification_outbox are server-managed only.
-- No authenticated policies or grants are intentionally created.
