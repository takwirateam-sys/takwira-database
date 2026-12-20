import { createClient } from "npm:@supabase/supabase-js@2";

type OutboxJob = {
  id: string;
  payload: { user_id?: string; expo_push_token?: string; title?: string; body?: string; data?: Record<string, unknown> };
  attempts: number;
  receipt_attempts: number;
  expo_ticket_id: string | null;
  device_token_id: string | null;
};

const url = Deno.env.get("SUPABASE_URL");
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
if (!url || !serviceKey) throw new Error("Missing Supabase environment variables");

const db = createClient(url, serviceKey, { auth: { autoRefreshToken: false, persistSession: false } });
const SEND = "https://exp.host/--/api/v2/push/send";
const RECEIPTS = "https://exp.host/--/api/v2/push/getReceipts";
const BACKOFF = [60, 300, 900, 3600];
const MAX_SEND_ATTEMPTS = 5;

const responseJson = (data: unknown, status = 200) =>
  new Response(JSON.stringify(data), { status, headers: { "content-type": "application/json" } });

const retryTime = (attempt: number) =>
  new Date(Date.now() + BACKOFF[Math.min(Math.max(attempt - 1, 0), BACKOFF.length - 1)] * 1000).toISOString();

async function update(id: string, values: Record<string, unknown>) {
  const { error } = await db.from("notification_outbox").update(values).eq("id", id);
  if (error) throw error;
}

async function disableToken(id: string | null) {
  if (!id) return;
  const { error } = await db.from("device_push_tokens")
    .update({ is_active: false, updated_at: new Date().toISOString() }).eq("id", id);
  if (error) throw error;
}

async function finish(job: OutboxJob, extra: Record<string, unknown> = {}) {
  await update(job.id, {
    status: "processed",
    processed_at: new Date().toISOString(),
    receipt_check_after: null,
    last_error: null,
    ...extra,
  });
}

async function retryOrFail(job: OutboxJob, reason: string) {
  if (job.attempts >= MAX_SEND_ATTEMPTS) {
    await update(job.id, {
      status: "failed",
      processed_at: new Date().toISOString(),
      receipt_check_after: null,
      last_error: reason.slice(0, 2000),
    });
    return "failed";
  }
  await update(job.id, {
    status: "pending",
    available_at: retryTime(job.attempts),
    expo_ticket_id: null,
    expo_receipt: null,
    receipt_check_after: null,
    last_error: reason.slice(0, 2000),
  });
  return "retry";
}

async function checkReceipt(job: OutboxJob) {
  const ticketId = job.expo_ticket_id;
  if (!ticketId) return await retryOrFail(job, "Missing Expo ticket identifier");

  const res = await fetch(RECEIPTS, {
    method: "POST",
    headers: { Accept: "application/json", "Accept-Encoding": "gzip, deflate", "Content-Type": "application/json" },
    body: JSON.stringify({ ids: [ticketId] }),
  });

  if (!res.ok) {
    if ((res.status === 429 || res.status >= 500) && job.receipt_attempts < 5) {
      await update(job.id, {
        status: "awaiting_receipt",
        receipt_check_after: new Date(Date.now() + 15 * 60_000).toISOString(),
        last_error: "Expo receipts temporarily unavailable (" + res.status + ")",
      });
      return "waiting";
    }
    await update(job.id, {
      status: "failed",
      processed_at: new Date().toISOString(),
      receipt_check_after: null,
      last_error: "Expo receipts HTTP " + res.status,
    });
    return "failed";
  }

  const body = await res.json();
  const receipt = body?.data?.[ticketId];
  if (!receipt) {
    if (job.receipt_attempts >= 5) {
      await update(job.id, {
        status: "failed",
        processed_at: new Date().toISOString(),
        receipt_check_after: null,
        last_error: "Expo receipt unavailable after repeated checks",
      });
      return "failed";
    }
    await update(job.id, {
      status: "awaiting_receipt",
      receipt_check_after: new Date(Date.now() + 15 * 60_000).toISOString(),
      last_error: null,
    });
    return "waiting";
  }

  if (receipt.status === "ok") {
    await finish(job, { expo_receipt: receipt });
    return "processed";
  }

  const code = receipt.details?.error ?? "ExpoReceiptError";
  if (code === "DeviceNotRegistered") {
    await disableToken(job.device_token_id);
    await finish(job, { expo_receipt: receipt, last_error: "DeviceNotRegistered: token deactivated" });
    return "invalid_token";
  }
  if (["MessageRateExceeded", "ServiceUnavailable", "InternalServerError", "TooManyRequests"].includes(code)) {
    return await retryOrFail(job, code + ": " + (receipt.message ?? "Expo receipt error"));
  }

  await update(job.id, {
    status: "failed",
    processed_at: new Date().toISOString(),
    receipt_check_after: null,
    expo_receipt: receipt,
    last_error: (code + ": " + (receipt.message ?? "Expo receipt error")).slice(0, 2000),
  });
  return "failed";
}

async function sendPush(job: OutboxJob) {
  const userId = job.payload?.user_id;
  if (userId) {
    const { data: preference, error } = await db
      .from("notification_preferences")
      .select("push_enabled")
      .eq("user_id", userId)
      .maybeSingle();
    if (error) throw error;
    if (preference?.push_enabled === false) {
      await finish(job, { last_error: "Skipped: push notifications disabled by user" });
      return "skipped";
    }
  }

  const token = job.payload?.expo_push_token;
  if (!token) {
    await finish(job, { last_error: "No Expo push token in outbox payload" });
    return "skipped";
  }

  if (job.device_token_id) {
    const { data: device, error } = await db.from("device_push_tokens")
      .select("is_active").eq("id", job.device_token_id).maybeSingle();
    if (error) throw error;
    if (!device?.is_active) {
      await finish(job, { last_error: "Device token is no longer active" });
      return "skipped";
    }
  }

  const message = {
    to: token,
    sound: "default",
    title: job.payload.title ?? "TAKWIRA",
    body: job.payload.body ?? "",
    data: job.payload.data ?? {},
    priority: "high",
    channelId: "default",
  };

  const res = await fetch(SEND, {
    method: "POST",
    headers: { Accept: "application/json", "Accept-Encoding": "gzip, deflate", "Content-Type": "application/json" },
    body: JSON.stringify([message]),
  });

  if (!res.ok) {
    const reason = "Expo push HTTP " + res.status;
    if (res.status === 429 || res.status >= 500) return await retryOrFail(job, reason);
    await update(job.id, { status: "failed", processed_at: new Date().toISOString(), last_error: reason });
    return "failed";
  }

  const body = await res.json();
  const ticket = Array.isArray(body?.data) ? body.data[0] : body?.data;
  if (ticket?.status === "ok" && ticket.id) {
    await update(job.id, {
      status: "awaiting_receipt",
      expo_ticket_id: ticket.id,
      expo_receipt: null,
      receipt_check_after: new Date(Date.now() + 15 * 60_000).toISOString(),
      last_error: null,
    });
    return "ticketed";
  }

  const code = ticket?.details?.error ?? ticket?.message ?? "ExpoTicketError";
  if (code === "DeviceNotRegistered") {
    await disableToken(job.device_token_id);
    await finish(job, { last_error: "DeviceNotRegistered: token deactivated" });
    return "invalid_token";
  }
  if (["MessageRateExceeded", "ServiceUnavailable", "InternalServerError", "TooManyRequests"].includes(code)) {
    return await retryOrFail(job, code + ": " + (ticket?.message ?? "Expo ticket error"));
  }
  await update(job.id, {
    status: "failed",
    processed_at: new Date().toISOString(),
    last_error: (code + ": " + (ticket?.message ?? "Expo ticket error")).slice(0, 2000),
  });
  return "failed";
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return responseJson({ error: "Method not allowed" }, 405);
  try {
    const { data, error } = await db.rpc("claim_notification_outbox", { p_batch_size: 100 });
    if (error) throw error;
    const jobs = (data ?? []) as OutboxJob[];
    const stats = { claimed: jobs.length, ticketed: 0, processed: 0, waiting: 0, retried: 0, failed: 0, invalidTokens: 0, skipped: 0 };

    for (const job of jobs) {
      try {
        const outcome = job.expo_ticket_id ? await checkReceipt(job) : await sendPush(job);
        if (outcome === "ticketed") stats.ticketed++;
        else if (outcome === "processed") stats.processed++;
        else if (outcome === "waiting") stats.waiting++;
        else if (outcome === "retry") stats.retried++;
        else if (outcome === "failed") stats.failed++;
        else if (outcome === "invalid_token") stats.invalidTokens++;
        else if (outcome === "skipped") stats.skipped++;
      } catch (error) {
        const reason = error instanceof Error ? error.message : String(error);
        try {
          const outcome = await retryOrFail(job, reason);
          if (outcome === "retry") stats.retried++;
          else stats.failed++;
        } catch (updateError) {
          console.error("Could not update outbox row", job.id, updateError);
          stats.failed++;
        }
      }
    }
    return responseJson({ success: true, ...stats });
  } catch (error) {
    const reason = error instanceof Error ? error.message : String(error);
    console.error("process-notifications failed", reason);
    return responseJson({ success: false, error: reason }, 500);
  }
});
