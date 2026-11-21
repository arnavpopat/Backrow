import "server-only";
import * as z from "zod/v4";
import { AIError, askForJSON, clean, FORMAT_RULES, LEVEL_GUIDE, mockMode, oneLine, userContent, type Level } from "./ai";

/**
 * A study pack: everything Backrow makes from one lecture recording, PDF or pasted text.
 * Two Claude calls run side by side (notes + mind map, then flashcards + quiz) so a long
 * lecture comes back in about half the time of one big call.
 */

export type SourceKind = "lecture" | "pdf" | "text";

export type Section = { heading: string; points: string[]; example: string };
export type KeyTerm = { term: string; definition: string };
export type MindMap = { center: string; branches: { label: string; children: string[] }[] };
export type Flashcard = { front: string; back: string };
export type QuizQuestion = { question: string; options: string[]; answerIndex: number; explanation: string };

export type Pack = {
  title: string;
  course: string;
  summary: string[];
  sections: Section[];
  keyTerms: KeyTerm[];
  mindMap: MindMap;
  /** Things the lecturer flagged: "this will be on the exam", deadlines, readings. */
  flagged: string[];
  flashcards: Flashcard[];
  quiz: QuizQuestion[];
  sample?: boolean;
};

export type PackInput = {
  kind: SourceKind;
  /** Transcript or pasted text. Empty when only a PDF is sent. */
  text: string;
  pdf: string | null;
  titleHint: string;
  level: Level;
};

const NotesSchema = z.object({
  understood: z
    .boolean()
    .describe("False if there is nothing to study: silence, a transcript of only noise or chatter, gibberish, a receipt. Otherwise true."),
  title: z.string().describe("The lecture or document's topic, at most 7 words, sentence case. Example: 'Supply, demand and equilibrium'."),
  course: z.string().describe("The subject in one or two words, title case. Example: 'Economics', 'Organic Chemistry', 'US History'."),
  summary: z
    .array(z.string())
    .describe("3 to 5 sentences that say what the material covered and its main argument, in order. One sentence per item."),
  sections: z
    .array(
      z.object({
        heading: z.string().describe("Section heading, at most 6 words, sentence case."),
        points: z
          .array(z.string())
          .describe("3 to 7 note lines, each one idea in at most 30 words. Keep the definitions, numbers, formulas and names that were given."),
        example: z
          .string()
          .describe("One worked example or concrete case that was used for this section, in at most 50 words. Empty string if none was given."),
      }),
    )
    .describe("The material as structured notes, in the order it was taught. 3 sections for a short source, up to 10 for a long one."),
  keyTerms: z
    .array(z.object({ term: z.string(), definition: z.string().describe("At most 25 words, as the material defines it.") }))
    .describe("5 to 15 terms a student must know, in the order they appear."),
  mindMap: z
    .object({
      center: z.string().describe("The topic in at most 5 words."),
      branches: z
        .array(
          z.object({
            label: z.string().describe("A main idea in at most 5 words."),
            children: z.array(z.string()).describe("2 to 5 sub-ideas, each at most 6 words."),
          }),
        )
        .describe("3 to 7 main ideas around the topic."),
    })
    .describe("A mind map of how the ideas connect."),
  flagged: z
    .array(z.string())
    .describe(
      "Anything the lecturer or document explicitly flagged: 'this will be on the exam', 'remember this', due dates, readings, exam dates. Each at most 25 words, in their words where possible. Empty if nothing was flagged.",
    ),
});

const PracticeSchema = z.object({
  flashcards: z
    .array(
      z.object({
        front: z.string().describe("A term, question or prompt, at most 15 words."),
        back: z.string().describe("The answer, at most 40 words, self-contained so it makes sense without the front."),
      }),
    )
    .describe("12 to 25 flashcards on the most testable facts, terms, formulas and ideas. No duplicates, no trivia, nothing about course logistics."),
  quiz: z
    .array(
      z.object({
        question: z.string().describe("Checks understanding, not only recall, where possible. At most 30 words."),
        options: z.array(z.string()).describe("Exactly 4 short options, one correct, the wrong ones mistakes a real student might make."),
        answerIndex: z.number().int().describe("Index (0 to 3) of the correct option. Vary the position across questions."),
        explanation: z.string().describe("One or two sentences on why the answer is right, pointing back to the material."),
      }),
    )
    .describe("8 to 10 multiple-choice questions answerable from the material alone."),
});

function sourceNote(kind: SourceKind): string {
  switch (kind) {
    case "lecture":
      return `The material is an automatic transcript of a lecture recorded on a phone. It has no punctuation guarantees and no speaker labels, and it mishears words, especially names and technical terms. Fix obvious mishearings from context (for example "my toe con dria" is mitochondria). Leave out small talk, jokes, attendance and housekeeping, but keep anything the lecturer said would be tested, and any dates or deadlines.`;
    case "pdf":
      return `The material is a PDF the student uploaded: lecture slides, a reading, a textbook chapter or handout notes. Slides are terse, so expand each into the full idea the slide stands for, without adding facts that aren't implied.`;
    case "text":
      return `The material is text the student pasted: their own notes, a transcript from somewhere else, or an article.`;
  }
}

function system(kind: SourceKind, level: Level, job: string): string {
  return `You are the note-taker inside Backrow, a study app. A student gives you a whole lecture or document and you produce ${job}.

${sourceNote(kind)}

Rules:
- Use only what is in the material. Don't add outside facts, except to fix a clear error, and then say so in the line.
- Be faithful to the material's own structure, terms, numbers and examples. A student should be able to study from these instead of rewatching the lecture.
- Write in the material's language.

Level: ${LEVEL_GUIDE[level]}

${FORMAT_RULES}`;
}

function prompt(input: PackInput, ask: string): string {
  const parts: string[] = [];
  if (input.titleHint) parts.push(`The student titled it: ${input.titleHint}`);
  if (input.text) {
    const tag = input.kind === "lecture" ? "transcript" : "material";
    parts.push(`<${tag}>\n${input.text}\n</${tag}>`);
  } else {
    parts.push("The material is the attached PDF.");
  }
  parts.push(ask);
  return parts.join("\n\n");
}

/** Shortest transcript or pasted text worth sending. */
export const MIN_TEXT = 200;

export async function makePack(input: PackInput): Promise<Pack> {
  if (mockMode()) return samplePack();

  const content = (ask: string) => userContent(input.pdf, prompt(input, ask));
  const [notes, practice] = await Promise.all([
    askForJSON({
      schema: NotesSchema,
      system: system(input.kind, input.level, "structured study notes, a list of key terms and a mind map"),
      content: content("Write the notes, key terms, mind map and flagged items."),
      // Low effort keeps the wait short; this is careful reading and writing, not problem solving.
      effort: "low",
      what: "notes",
      maxTokens: 20000,
    }),
    askForJSON({
      schema: PracticeSchema,
      system: system(input.kind, input.level, "flashcards and a practice quiz for the exam"),
      content: content("Write the flashcards and the quiz."),
      effort: "low",
      what: "practice set",
      maxTokens: 12000,
    }),
  ]);

  if (!notes.understood) {
    throw new AIError(
      input.kind === "lecture"
        ? "We couldn't hear enough of a lecture in that recording. Sit closer to the speaker, or import the audio file instead."
        : "We couldn't find anything to study in that. Try a different file, or paste the text.",
      422,
    );
  }
  return tidyPack(notes, practice);
}

function tidyPack(notes: z.infer<typeof NotesSchema>, practice: z.infer<typeof PracticeSchema>): Pack {
  const sections = notes.sections
    .map((s) => ({
      heading: oneLine(s.heading),
      points: s.points.map(clean).filter(Boolean).slice(0, 10),
      example: clean(s.example),
    }))
    .filter((s) => s.heading && s.points.length > 0)
    .slice(0, 14);

  const termSeen = new Set<string>();
  const keyTerms = notes.keyTerms
    .map((t) => ({ term: oneLine(t.term), definition: clean(t.definition) }))
    .filter((t) => {
      const key = t.term.toLowerCase();
      if (!t.term || !t.definition || termSeen.has(key)) return false;
      termSeen.add(key);
      return true;
    })
    .slice(0, 20);

  const branches = notes.mindMap.branches
    .map((b) => ({ label: oneLine(b.label), children: b.children.map(oneLine).filter(Boolean).slice(0, 6) }))
    .filter((b) => b.label)
    .slice(0, 8);

  const cardSeen = new Set<string>();
  const flashcards = practice.flashcards
    .map((c) => ({ front: clean(c.front), back: clean(c.back) }))
    .filter((c) => {
      const key = c.front.toLowerCase();
      if (!c.front || !c.back || cardSeen.has(key)) return false;
      cardSeen.add(key);
      return true;
    })
    .slice(0, 30);

  const quiz = practice.quiz
    .map((q) => ({
      question: clean(q.question),
      options: q.options.map(oneLine).filter(Boolean).slice(0, 5),
      answerIndex: q.answerIndex,
      explanation: clean(q.explanation),
    }))
    .filter((q) => q.question && q.options.length >= 2 && q.answerIndex >= 0 && q.answerIndex < q.options.length)
    .slice(0, 12);

  if (sections.length === 0 || flashcards.length < 3) {
    throw new AIError("The notes came back too short. Please try again.", 502);
  }

  const title = oneLine(notes.title) || "Untitled lecture";
  return {
    title,
    course: oneLine(notes.course) || "General",
    summary: notes.summary.map(clean).filter(Boolean).slice(0, 6),
    sections,
    keyTerms,
    mindMap: { center: oneLine(notes.mindMap.center) || title, branches },
    flagged: notes.flagged.map(clean).filter(Boolean).slice(0, 10),
    flashcards,
    quiz,
  };
}


/** Canned pack so the app works end to end before a key is set. */
export function samplePack(): Pack {
  return {
    title: "Sample pack from the server",
    course: "Setup",
    summary: [
      "This server has no Claude API key yet, so it returns this sample instead of reading your lecture.",
      "Add ANTHROPIC_API_KEY in the Vercel project's environment variables and redeploy, then every lecture gets real notes.",
    ],
    sections: [
      {
        heading: "Turning on real notes",
        points: [
          "Create a key at console.anthropic.com.",
          "Add it to the Vercel project as ANTHROPIC_API_KEY, never in the app.",
          "Check /api/health says mode claude.",
        ],
        example: "",
      },
    ],
    keyTerms: [{ term: "ANTHROPIC_API_KEY", definition: "The server setting that switches Backrow from samples to real notes." }],
    mindMap: {
      center: "Server setup",
      branches: [
        { label: "Key", children: ["Anthropic console", "Vercel env var"] },
        { label: "Check", children: ["/api/health", "mode: claude"] },
      ],
    },
    flagged: ["Never put the API key in the iOS app."],
    flashcards: [
      { front: "Where does the Claude key live?", back: "Only on the server, as the ANTHROPIC_API_KEY environment variable." },
      { front: "How do you check the server is live?", back: "Open /api/health and look for mode claude." },
      { front: "What does the app do with no server set?", back: "It runs in demo mode with built-in sample packs." },
    ],
    quiz: [
      {
        question: "Where should the Claude API key go?",
        options: ["In AppConfig.swift", "In the server's environment variables", "In the App Store listing", "In git"],
        answerIndex: 1,
        explanation: "Anything in the app can be pulled out of the binary, so the key stays on the server.",
      },
    ],
    sample: true,
  };
}
