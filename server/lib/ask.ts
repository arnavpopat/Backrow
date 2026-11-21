import "server-only";
import * as z from "zod/v4";
import type { BetaContentBlockParam } from "@anthropic-ai/sdk/resources/beta/messages/messages";
import { askForJSON, clean, FORMAT_RULES, mockMode } from "./ai";

export type Turn = { role: "student" | "backrow"; text: string };
export type AskInput = { title: string; material: string; question: string; history: Turn[] };
export type Answer = { answer: string; inMaterial: boolean; sample?: boolean };

const AnswerSchema = z.object({
  answer: z.string().describe("The answer in at most 120 words. Plain sentences, short paragraphs separated by a blank line."),
  inMaterial: z
    .boolean()
    .describe("True if the answer comes from the material. False if the material doesn't cover it and you answered from general knowledge."),
});

const SYSTEM = `You answer a student's questions about one lecture or document inside Backrow, a study app. The material is a lecture transcript (which can mishear words), a PDF's text, or their notes.

- Answer from the material first, the way a classmate who took perfect notes would. Point to what was said ("The lecturer's example was...").
- If the material doesn't cover it, say so in the first sentence, then give a short general answer and set inMaterial to false.
- If they ask you to quiz them, ask one question and wait.

${FORMAT_RULES}`;

export async function answerQuestion(input: AskInput): Promise<Answer> {
  if (mockMode()) {
    return {
      answer: "This server has no Claude API key yet, so this is a sample answer. Add ANTHROPIC_API_KEY on the server to ask real questions about your lectures.",
      inMaterial: false,
      sample: true,
    };
  }

  const history = input.history
    .slice(-8)
    .map((t) => `${t.role === "student" ? "Student" : "Backrow"}: ${t.text}`)
    .join("\n\n");

  const content: BetaContentBlockParam[] = [
    // The material is the same for every question about this pack, so cache it.
    {
      type: "text",
      text: `<material title="${input.title.replace(/"/g, "'")}">\n${input.material}\n</material>`,
      cache_control: { type: "ephemeral" },
    },
    {
      type: "text",
      text: `${history ? `Conversation so far:\n${history}\n\n` : ""}Student's question: ${input.question}`,
    },
  ];

  const out = await askForJSON({ schema: AnswerSchema, system: SYSTEM, content, effort: "low", what: "answer", maxTokens: 2000 });
  return { answer: clean(out.answer), inMaterial: out.inMaterial };
}
