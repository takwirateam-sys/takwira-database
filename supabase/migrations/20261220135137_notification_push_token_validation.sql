-- Expo token payloads are opaque; validate the wrapper without restricting token characters.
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
     or p_expo_push_token !~ '^(Expo|Exponent)PushToken\[[^][[:cntrl:]]+\]$' then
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
