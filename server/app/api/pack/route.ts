import * as z from "zod/v4";
import { LEVELS } from "@/lib/ai";
import { makePack, MIN_TEXT } from "@/lib/pack";
import { handleAIRequest, tidyText, validPDF } from "@/lib/request";

export const runtime = "nodejs";
// A 90-minute lecture can take a couple of minutes to write up.
export const maxDuration = 300;
export const dynamic = "force-dynamic";

/** About two hours of speech. Longer transcripts are cut here. */
const MAX_TEXT = 150_000;

const Body = z.object({
  kind: z.enum(["lecture", "pdf", "text"]),
  text: z.string().optional(),
  pdf: z.string().nullish(),
  title: z.string().optional(),
  level: z.enum(LEVELS).optional(),
});

export function POST(req: Request) {
  return handleAIRequest(
    req,
    "pack",
    (json) => {
      const parsed = Body.safeParse(json);
      if (!parsed.success) return "Bad request.";
      const { kind } = parsed.data;
      const text = tidyText(parsed.data.text, MAX_TEXT);
      const pdf = parsed.data.pdf || null;
      if (pdf && !validPDF(pdf)) return "That file isn't a PDF we can read.";
      if (!pdf && text.length < MIN_TEXT) {
        return kind === "lecture"
          ? "That recording is too short or too quiet to make notes from."
          : "Add a PDF, or at least a paragraph of text, first.";
      }
      return {
        kind,
        text,
        pdf,
        titleHint: tidyText(parsed.data.title, 120).replace(/\n/g, " "),
        level: parsed.data.level ?? "college",
      };
    },
    makePack,
  );
}
