import "server-only";
import { NextResponse } from "next/server";
import { authorize } from "./auth";
import { checkLimits, refund, type Bucket } from "./limit";
import { AIError, mockMode } from "./ai";

/** Vercel rejects request bodies over 4.5 MB, so the app keeps uploads under this. */
export const MAX_BODY_BYTES = 4_400_000;

export function fail(status: number, error: string, extra?: HeadersInit) {
  return NextResponse.json({ error }, { status, headers: extra });
}

const BASE64 = /^[A-Za-z0-9+/]+={0,2}$/;

/** True for base64 that decodes to a PDF ("%PDF" starts with JVBER in base64). */
export function validPDF(data: string): boolean {
  return data.length > 100 && data.length % 4 === 0 && BASE64.test(data) && data.startsWith("JVBER");
}

/** Normalizes pasted or transcribed text: unix newlines, no runs of blank lines, capped length. */
export function tidyText(s: string | undefined | null, max: number): string {
  return (s ?? "").replace(/\r\n?/g, "\n").replace(/[ \t]+/g, " ").replace(/\n{3,}/g, "\n\n").trim().slice(0, max);
}

/**
 * The shared shape of every AI route: check the app key and user, cap the body size,
 * parse and validate the body, count the use against the daily limit, run the work,
 * and give the use back if the work fails.
 */
export async function handleAIRequest<P, T>(
  req: Request,
  bucket: Bucket,
  parse: (json: unknown) => P | string,
  run: (input: P) => Promise<T>,
): Promise<Response> {
  const auth = authorize(req.headers);
  if (!auth.ok) return fail(auth.status, auth.error);

  const length = Number(req.headers.get("content-length") ?? 0);
  if (length > MAX_BODY_BYTES) return fail(413, "That upload is too large. Try a smaller PDF, or paste the text.");

  let json: unknown;
  try {
    const raw = await req.text();
    if (raw.length > MAX_BODY_BYTES) return fail(413, "That upload is too large. Try a smaller PDF, or paste the text.");
    json = JSON.parse(raw);
  } catch {
    return fail(400, "Bad request.");
  }
  const input = parse(json);
  if (typeof input === "string") return fail(400, input);

  // Samples cost nothing, so they don't count toward the daily limit.
  const counts = !mockMode();
  if (counts) {
    const ip = (req.headers.get("x-forwarded-for") ?? "").split(",")[0].trim() || "unknown";
    const limit = await checkLimits(auth.userId, ip, bucket);
    if (!limit.ok) return fail(limit.status, limit.error, { "Retry-After": String(limit.retryAfter) });
  }

  try {
    const result = await run(input);
    return NextResponse.json(result, { headers: { "Cache-Control": "no-store" } });
  } catch (err) {
    if (counts) await refund(auth.userId, bucket);
    if (err instanceof AIError) return fail(err.status, err.message);
    console.error("Request failed", err);
    return fail(500, "Something went wrong. Please try again.");
  }
}
