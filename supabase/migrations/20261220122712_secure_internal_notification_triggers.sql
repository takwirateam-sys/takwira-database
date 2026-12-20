-- Prevent direct RPC execution of trigger-only SECURITY DEFINER functions.
revoke all on function public.notify_players_match_lifecycle() from public, anon, authenticated;
revoke all on function public.notify_player_waitlist_promotion() from public, anon, authenticated;
revoke all on function public.notify_player_attendance_result() from public, anon, authenticated;
revoke all on function public.notify_players_reliability_on_match_completion() from public, anon, authenticated;

-- Cover the notifications.template_id foreign key for joins and deletes.
create index if not exists notifications_template_id_idx
  on public.notifications (template_id);
