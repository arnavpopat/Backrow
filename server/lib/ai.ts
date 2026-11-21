import "server-only";
import Anthropic from "@anthropic-ai/sdk";
import type { BetaContentBlockParam } from "@anthropic-ai/sdk/resources/beta/messages/messages";
import { betaZodOutputFormat } from "@anthropic-ai/sdk/helpers/beta/zod";
import * as z from "zod/v4";

/** Override with CLAUDE_MODEL if you want a cheaper or faster model. */
export const MODEL = process.env.CLAUDE_MODEL || "claude-opus-5-5";

/** How much the student already knows, shared with StudyLevel in the iOS app. */
export const LEVELS = ["high", "college", "grad"] as const;
export type Level = (typeof LEVELS)[number];

export const LEVEL_GUIDE: Record<Level, string> = {
  high: "The student is in high school (about ages 14 to 18). Keep the class's real terms, with a short gloss the first time each appears.",
  college: "The student is in college. Use proper terminology and don't over-explain basics.",
  grad: "The student is a graduate or professional student. Be precise and dense; skip basics entirely.",
};

/** Sample answers instead of Claude: no key set, or MOCK_AI=1. */
export function mockMode(): boolean {
  return process.env.MOCK_AI === "1" || !process.env.ANTHROPIC_API_KEY;
}

export class AIError extends Error {
  constructor(
    message: string,
    readonly status: number,
  ) {
    super(message);
  }
}

/** Turns an optional PDF plus a text prompt into one user turn. The file goes before the text. */
export function userContent(pdf: string | null, text: string): BetaContentBlockParam[] {
  const blocks: BetaContentBlockParam[] = [];
  if (pdf) blocks.push({ type: "document", source: { type: "base64", media_type: "application/pdf", data: pdf } });
  blocks.push({ type: "text", text });
  return blocks;
}

let client: Anthropic | null = null;
function anthropic(): Anthropic {
  client ??= new Anthropic(); // reads ANTHROPIC_API_KEY (and ANTHROPIC_BASE_URL if set)
  return client;
}

/**
 * One structured-output call. Uses create (not parse) so a refusal or a cut-off reply is
 * caught before any JSON parsing, then validates the JSON with the same zod schema.
 */
export async function askForJSON<S extends z.ZodType>(opts: {
  schema: S;
  system: string;
  content: BetaContentBlockParam[];
  effort: "low" | "medium" | "high";
  what: string; // "notes", "practice set" or "answer", for error messages
  maxTokens?: number;
}): Promise<z.infer<S>> {
  let response;
  try {
    response = await anthropic().beta.messages.create({
      model: MODEL,
      max_tokens: opts.maxTokens ?? 16000,
      betas: ["server-side-fallback-2026-07-01"],
      // If a safety classifier declines, the API re-runs the request on Anthropic's recommended fallback model.
      fallbacks: "default",
      output_config: { effort: opts.effort, format: betaZodOutputFormat(opts.schema) },
      system: opts.system,
      messages: [{ role: "user", content: opts.content }],
    });
  } catch (err) {
    console.error("Claude call failed", err);
    if (err instanceof Anthropic.RateLimitError) throw new AIError("We're busy right now. Please try again in a minute.", 503);
    if (err instanceof Anthropic.BadRequestError) {
      throw new AIError("We couldn't read that file. Try a smaller PDF, or paste the text instead.", 400);
    }
    throw new AIError("Backrow is unavailable right now. Please try again.", 502);
  }

  if (response.stop_reason === "refusal") {
    throw new AIError("We can't make study notes from that one. Try a different recording or file.", 422);
  }
  if (response.stop_reason === "max_tokens") {
    throw new AIError(`The ${opts.what} came back incomplete. Please try again.`, 502);
  }
  const text = response.content.map((block) => (block.type === "text" ? block.text : "")).join("");
  try {
    const result = opts.schema.safeParse(JSON.parse(text));
    if (!result.success) throw result.error;
    return result.data;
  } catch (err) {
    console.error(`${opts.what} JSON didn't match the schema`, err);
    throw new AIError(`The ${opts.what} came back malformed. Please try again.`, 502);
  }
}

export const clean = (s: string) => s.replace(/[ \t]+/g, " ").replace(/\n{3,}/g, "\n\n").trim();
export const oneLine = (s: string) => s.replace(/\s+/g, " ").trim();

/** Shared rules for how text should look in the app (no LaTeX or markdown renderer on the phone). */
export const FORMAT_RULES = `Formatting, because the app shows plain text and can't render LaTeX or markdown:
- Write math in plain text with Unicode: x², √(x + 1), ×, ÷, ±, ≤, ≥, ≠, ≈, π, θ, Δ, ∞, °, subscripts like x₁ and H₂O.
- No LaTeX, no $ signs, no markdown, no bullet characters, no emoji.
- No exclamation marks and no cheering. Calm and clear, like the best student's notes.`;
