import "server-only";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export type AuthResult = { ok: true; userId: string } | { ok: false; status: number; error: string };

/** Constant-time-ish comparison for the shared app key. */
function same(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

/**
 * Checks the optional shared app key and the anonymous user id the app sends.
 * There are no accounts; the id only keys the rate limiter.
 */
export function authorize(headers: Headers): AuthResult {
  const appKey = process.env.APP_KEY;
  if (appKey && !same(headers.get("x-app-key") ?? "", appKey)) {
    return { ok: false, status: 401, error: "This app version can't reach the server. Please update the app." };
  }
  const userId = (headers.get("x-app-user-id") ?? "").trim();
  if (!UUID.test(userId)) {
    return { ok: false, status: 400, error: "Missing user id. Please restart the app and try again." };
  }
  return { ok: true, userId };
}
