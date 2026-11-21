// Fake Anthropic Messages API for local testing without an API key or spend.
// Usage: node scripts/fake-anthropic.mjs   (listens on :8787)
// Then: ANTHROPIC_BASE_URL=http://localhost:8787 ANTHROPIC_API_KEY=fake npm run dev
// Text containing "gibberish" comes back not understood; "refuse" comes back as a refusal;
// "truncate" comes back cut off at max_tokens.
import http from "node:http";

let calls = 0;
http.createServer((req, res) => {
  let body = "";
  req.on("data", (c) => (body += c));
  req.on("end", () => {
    const json = JSON.parse(body || "{}");
    calls++;
    const content = json.messages?.[0]?.content ?? [];
    const blocks = Array.isArray(content) ? content : [{ type: "text", text: content }];
    const text = blocks.filter((b) => b.type === "text").map((b) => b.text).join(" ");
    const kinds = blocks.map((b) => b.type + (b.source?.media_type ? `(${b.source.media_type})` : "") + (b.cache_control ? "[cached]" : "")).join(",");
    const job = json.system?.includes("flashcards and a practice quiz") ? "practice" : json.system?.includes("answer a student's questions") ? "ask" : "notes";
    console.log(`#${calls} ${job} model=${json.model} effort=${json.output_config?.effort} max=${json.max_tokens} format=${json.output_config?.format?.type} blocks=${kinds}`);
    console.log("  text:", text.replace(/\n/g, " | ").slice(0, 160));
    const reply = (stop, out) => {
      res.writeHead(200, { "content-type": "application/json" });
      res.end(JSON.stringify({
        id: `msg_fake_${calls}`, type: "message", role: "assistant", model: json.model,
        content: [{ type: "text", text: JSON.stringify(out) }],
        stop_reason: stop, stop_sequence: null, usage: { input_tokens: 10, output_tokens: 10 },
      }));
    };
    if (text.includes("refuse")) return reply("refusal", {});
    if (text.includes("truncate")) return reply("max_tokens", {});
    if (job === "ask") return reply("end_turn", { answer: "  The lecturer said   equilibrium is where curves cross.  ", inMaterial: true });
    if (job === "practice") {
      return reply("end_turn", {
        flashcards: [
          { front: "A", back: "a" }, { front: "a", back: "dupe dropped" }, { front: "B", back: "b" },
          { front: "C", back: "c" }, { front: "", back: "dropped" },
        ],
        quiz: [
          { question: "Q1?", options: ["a", "b", "c", "d"], answerIndex: 3, explanation: "Because." },
          { question: "Q2 bad index", options: ["a", "b"], answerIndex: 7, explanation: "dropped" },
        ],
      });
    }
    return reply("end_turn", {
      understood: !text.includes("gibberish"),
      title: "Supply and demand", course: "Economics",
      summary: ["One.", "", "Two."],
      sections: [
        { heading: "Demand", points: ["Price up, quantity down.", ""], example: "" },
        { heading: "", points: ["dropped"], example: "" },
      ],
      keyTerms: [{ term: "Equilibrium", definition: "Where supply meets demand." }, { term: "equilibrium", definition: "dupe" }],
      mindMap: { center: "Markets", branches: [{ label: "Demand", children: ["Price", ""] }, { label: "", children: [] }] },
      flagged: ["This will be on the midterm."],
    });
  });
}).listen(8787, () => console.log("fake anthropic on :8787"));
