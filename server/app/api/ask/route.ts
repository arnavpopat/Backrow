import * as z from "zod/v4";
import { answerQuestion } from "@/lib/ask";
import { handleAIRequest, tidyText } from "@/lib/request";

export const runtime = "nodejs";
export const maxDuration = 60;
export const dynamic = "force-dynamic";

const Body = z.object({
  title: z.string().optional(),
  material: z.string(),
  question: z.string(),
  history: z
    .array(z.object({ role: z.enum(["student", "backrow"]), text: z.string() }))
    .max(20)
    .optional(),
});

export function POST(req: Request) {
  return handleAIRequest(
    req,
    "ask",
    (json) => {
      const parsed = Body.safeParse(json);
      if (!parsed.success) return "Bad request.";
      const question = tidyText(parsed.data.question, 1000);
      const material = tidyText(parsed.data.material, 150_000);
      if (question.length < 2) return "Type a question first.";
      if (material.length < 50) return "This pack has no material to ask about.";
      return {
        title: tidyText(parsed.data.title, 120).replace(/\n/g, " ") || "Lecture",
        material,
        question,
        history: (parsed.data.history ?? []).map((t) => ({ role: t.role, text: tidyText(t.text, 2000) })),
      };
    },
    answerQuestion,
  );
}
