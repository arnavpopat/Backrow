import "server-only";

/**
 * Fixed-window counters. With Upstash Redis REST credentials the limits hold across
 * every serverless instance; without them (or if Redis is down) they live in this
 * instance's memory.
 */

const memory = new Map<string, { count: number; resetAt: number }>();

function envInt(name: string, fallback: number): number {
  const n = Number.parseInt(process.env[name] ?? "", 10);
  return Number.isFinite(n) && n > 0 ? n : fallback;
}

async function incrRedis(url: string, token: string, key: string, windowSeconds: number): Promise<number> {
  const res = await fetch(`${url.replace(/\/$/, "")}/pipeline`, {
    method: "POST",
    headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
    body: JSON.stringify([
      ["INCR", key],
      ["EXPIRE", key, String(windowSeconds), "NX"],
    ]),
    cache: "no-store",
  });
  if (!res.ok) throw new Error(`upstash ${res.status}`);
  const out = (await res.json()) as { result?: unknown; error?: string }[];
  const count = Number(out[0]?.result);
  if (!Number.isFinite(count)) throw new Error("upstash bad reply");
  return count;
}

function incrMemory(key: string, windowSeconds: number): number {
  const now = Date.now();
  if (memory.size > 10_000) {
    for (const [k, v] of memory) if (v.resetAt <= now) memory.delete(k);
  }
  const entry = memory.get(key);
  if (!entry || entry.resetAt <= now) {
    memory.set(key, { count: 1, resetAt: now + windowSeconds * 1000 });
    return 1;
  }
  entry.count += 1;
  return entry.count;
}

async function incr(key: string, windowSeconds: number): Promise<number> {
  const url = process.env.UPSTASH_REDIS_REST_URL;
  const token = process.env.UPSTASH_REDIS_REST_TOKEN;
  if (url && token) {
    try {
      return await incrRedis(url, token, key, windowSeconds);
    } catch (err) {
      console.error("Rate limiter: Redis unavailable, using memory", err);
    }
  }
  return incrMemory(key, windowSeconds);
}

export type LimitResult = { ok: true } | { ok: false; status: 429; error: string; retryAfter: number };

/** Each kind of AI use has its own daily count. */
export type Bucket = "pack" | "ask";

const DAILY: Record<Bucket, { env: string; fallback: number; noun: string }> = {
  pack: { env: "PACK_DAILY_LIMIT", fallback: 8, noun: "new study packs" },
  ask: { env: "ASK_DAILY_LIMIT", fallback: 40, noun: "questions" },
};

const dayKey = (bucket: Bucket, userId: string) => `br:${bucket}:${userId}:${new Date().toISOString().slice(0, 10)}`;

/**
 * Per-IP burst limit, then a per-user daily ceiling for this kind of use. These are cost
 * ceilings for everyone: the free plan's limit is enforced in the app until the server
 * verifies App Store subscriptions (see README). Days are UTC on the server.
 */
export async function checkLimits(userId: string, ip: string, bucket: Bucket): Promise<LimitResult> {
  const perMinute = envInt("PER_MINUTE_LIMIT_PER_IP", 10);
  const rule = DAILY[bucket];
  const perDay = envInt(rule.env, rule.fallback);
  const minute = Math.floor(Date.now() / 60_000);

  const ipCount = await incr(`br:ip:${ip}:${minute}`, 70);
  if (ipCount > perMinute) {
    return { ok: false, status: 429, error: "Too many requests at once. Wait a minute and try again.", retryAfter: 60 };
  }
  const userCount = await incr(dayKey(bucket, userId), 26 * 3600);
  if (userCount > perDay) {
    return { ok: false, status: 429, error: `You've reached today's maximum of ${perDay} ${rule.noun}. More tomorrow.`, retryAfter: 3600 };
  }
  return { ok: true };
}

/** Gives back one of today's uses when the request failed, so errors don't eat the quota. */
export async function refund(userId: string, bucket: Bucket): Promise<void> {
  const key = dayKey(bucket, userId);
  const url = process.env.UPSTASH_REDIS_REST_URL;
  const token = process.env.UPSTASH_REDIS_REST_TOKEN;
  if (url && token) {
    try {
      await fetch(`${url.replace(/\/$/, "")}/pipeline`, {
        method: "POST",
        headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
        body: JSON.stringify([["DECR", key]]),
        cache: "no-store",
      });
      return;
    } catch (err) {
      console.error("Rate limiter: refund failed", err);
    }
  }
  const entry = memory.get(key);
  if (entry && entry.count > 0) entry.count -= 1;
}
