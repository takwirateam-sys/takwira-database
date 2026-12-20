-- TAKWIRA — Backoffice notification catalogue privileges
--
-- The backoffice accesses these tables from server-side code using the
-- Supabase service_role key. Keep these privileges off anon/authenticated.
-- RLS remains enabled on both tables; service_role is the trusted server role.

grant select, insert, update
  on table public.notification_templates
  to service_role;

grant select, insert, update
  on table public.notification_translations
  to service_role;
