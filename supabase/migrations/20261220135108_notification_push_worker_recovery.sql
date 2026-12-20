-- Recover outbox rows left in processing if an Edge Function invocation terminates.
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
      or
      (o.status = 'processing' and o.last_attempt_at < now() - interval '10 minutes')
    )
    order by coalesce(o.receipt_check_after, o.available_at, o.last_attempt_at), o.created_at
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
