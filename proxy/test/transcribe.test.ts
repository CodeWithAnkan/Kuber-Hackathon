import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { fixture } from "./fixture.js";
import { createApp } from "../src/server.js";
import { language } from "../src/schemas.js";

function wav(n = 32000) {
  const b = Buffer.alloc(44 + n);
  b.write("RIFF");
  b.writeUInt32LE(n + 36, 4);
  b.write("WAVEfmt ", 8);
  b.writeUInt32LE(16, 16);
  b.writeUInt16LE(1, 20);
  b.writeUInt16LE(1, 22);
  b.writeUInt32LE(16000, 24);
  b.writeUInt32LE(32000, 28);
  b.writeUInt16LE(2, 32);
  b.writeUInt16LE(16, 34);
  b.write("data", 36);
  b.writeUInt32LE(n, 40);
  return b;
}

const clip = { filename: "clip.wav", contentType: "audio/wav" };
test("eleven Dictate locales preserve code mixing and never guess an unmatched merchant", async () => {
  for (const code of language.options) {
    const { config, login } = fixture();
    const upstream = code === "od-IN" ? "or-IN" : code;
    let calls = 0;
    const app = createApp(config, {
      send: async (_, init) => {
        calls++;
        const body = init!.body as FormData;
        assert.equal(body.get("language_code"), upstream);
        assert.equal(body.get("mode"), "codemix");
        assert.ok(String(body.get("output_rules")).length <= 4000);
        const item = {
          description: "Tea",
          merchant: "Market",
          category: "dining",
          amount: "25",
          date: "today",
        };
        const output = {
          ambiguous: false,
          items: [
            item,
            { ...item, merchant: "Invented", amount: "30", date: null },
          ],
        };
        return Response.json({
          model: body.get("model"),
          text: "Market 25. Tea 30.",
          transcript: "Market 25. Tea 30.",
          language_code: calls === 1 ? upstream : "fr-FR",
          degraded: null,
          output: { text: JSON.stringify(output), degraded: null },
        });
      },
    });
    const token = await login(app);
    const send = () =>
      request(app)
        .post("/api/v1/dictate")
        .set("Authorization", token)
        .field("language", code)
        .field("kind", "expense")
        .attach("file", wav(), clip);
    const r = await send().expect(200);
    assert.equal(r.body.languageCode, code);
    assert.equal(r.body.items[0].merchant, "Market");
    assert.equal(r.body.items[1].merchant, null);
    assert.equal(r.body.items[1].date, null);
    await send().expect(502);
    assert.equal(calls, 2);
  }
});
test("Dictate pins clip, rules, Odia and auto mapping, rejects blank, degraded or unstructured replies", async () => {
  const { config, login } = fixture();
  config.daily.dictate = 11;
  const output = {
    ambiguous: false,
    items: [
      {
        description: "Tea",
        merchant: null,
        amount: "20",
        date: "today",
        category: "dining",
      },
    ],
  };
  const base = {
    model: "dictate-v1-2026-11-04",
    transcript: "Tea twenty",
    text: "Tea 20",
    language_code: "or-IN",
    degraded: null,
    output: { text: JSON.stringify(output), degraded: null },
  };
  const replies = [
    base,
    base,
    { ...base, text: "" },
    { ...base, degraded: "llm_timeout" },
    { ...base, output: { text: "private", degraded: null } },
    { ...base, output: { ...base.output, degraded: "invalid_format" } },
    ...[
      { ...output, items: Array(11).fill(output.items[0]) },
      { ...output, items: [] },
      { ...output, ambiguous: true },
      { ...output, items: [{ ...output.items[0], amount: null }] },
      {
        ...output,
        items: [
          output.items[0],
          {
            ...output.items[0],
            merchant: "Cafe",
            amount: "120",
            date: "monday",
          },
        ],
      },
    ].map((data) => ({
      ...base,
      text: "Tea 20 today Cafe 120 Monday",
      output: { text: JSON.stringify(data), degraded: null },
    })),
  ];
  let calls = 0;
  const app = createApp(config, {
    send: async (url, init) => {
      assert.equal(url, "https://api.sarvam.ai/v2/dictate");
      const form = init?.body as FormData;
      assert.equal(form.get("language_code"), calls === 0 ? "or-IN" : "auto");
      assert.equal(form.get("model"), base.model);
      assert.equal((form.get("file") as File).name, "clip.wav");
      assert.match(
        String(form.get("output_rules")),
        calls === 1 ? /due date/ : /purchase date/,
      );
      return Response.json(replies[calls++]);
    },
  });
  let token = await login(app);
  const post = (language = "unknown", kind = "expense") =>
    request(app)
      .post("/api/v1/dictate")
      .set("Authorization", token)
      .field("language", language)
      .field("kind", kind)
      .attach("file", wav(), clip);
  await request(app).post("/api/v1/dictate").expect(401);
  const r = await post("od-IN").expect(200);
  assert.equal(r.body.languageCode, "od-IN");
  assert.deepEqual(r.body.items, output.items);
  await post("unknown", "bill").expect(200);
  for (let i = 0; i < 5; i++) {
    // Two installations share the daily cap but have separate minute windows.
    if (i === 4) token = await fixture().login(app);
    const failure = await post().expect(502);
    assert.doesNotMatch(failure.text, /private|Tea/);
  }
  for (let i = 0; i < 3; i++) {
    const failure = await post().expect(400);
    assert.doesNotMatch(failure.text, /private|Tea/);
  }
  const multi = await post().expect(200);
  assert.equal(multi.body.items[1].merchant, "Cafe");
  assert.equal(multi.body.items[1].date, "monday");
  await post().expect(402);
  assert.equal(calls, 11);
});

test("explicit zero disables Dictate and it rejects unsupported language, extra fields and long audio", async () => {
  const { config, login } = fixture();
  config.daily.dictate = 0;
  let calls = 0;
  const app = createApp(config, {
    send: async () => {
      calls++;
      throw Error();
    },
  });
  const token = await login(app);
  const post = (language = "en-IN") =>
    request(app)
      .post("/api/v1/dictate")
      .set("Authorization", token)
      .field("language", language)
      .field("kind", "expense");
  await post("fr-FR").attach("file", wav(), clip).expect(400);
  await post().field("model", "x").attach("file", wav(), clip).expect(400);
  await post().attach("file", wav(800002), clip).expect(413);
  await post().attach("file", wav(), clip).expect(402);
  assert.equal(calls, 0);
});
async function setup(send: typeof fetch) {
  const { config, login } = fixture();
  const app = createApp(config, { send });
  const token = await login(app);
  return (b: Buffer, lang = "unknown", mime = "audio/wav") =>
    request(app)
      .post("/api/v1/transcribe")
      .set("Authorization", token)
      .field("language", lang)
      .attach("file", b, { filename: "private.wav", contentType: mime });
}
test("Saaras v4 uses fixed multipart parameters and supports null or optional metadata", async () => {
  const submit = await setup(async (url, init) => {
    assert.equal(url, "https://api.sarvam.ai/speech-to-text");
    const form = init?.body as FormData;
    assert.equal(form.get("model"), "saaras:v4");
    assert.equal(form.get("mode"), "transcribe");
    assert.equal((form.get("file") as File).name, "clip.wav");
    assert.equal((form.get("file") as File).size, 800044);
    return Response.json(
      form.get("language_code") === "unknown"
        ? { transcript: "Tea", language_code: null, request_id: null }
        : {
            transcript: "চা",
            language_code: "bn-IN",
            language_probability: 0.98,
          },
    );
  });
  const r = await submit(wav(800000)).expect(200);
  assert.deepEqual(r.body, {
    requestId: r.headers["x-request-id"],
    transcript: "Tea",
    languageCode: null,
  });
  const bn = await submit(wav(800000), "bn-IN").expect(200);
  assert.equal(bn.body.languageProbability, 0.98);
  assert.equal(bn.body.languageCode, "bn-IN");
});
for (const [language, text] of [
  ["hi-IN", "आज चाय पर २५ रुपये खर्च किए।"],
  ["bn-IN", "আজ চায়ে ২৫ টাকা খরচ করেছি।"],
] as const) {
  test(
    language + " preserves native transcript in explicit and automatic modes",
    async () => {
      for (const selected of [language, "unknown"]) {
        const submit = await setup(async (_, init) => {
          const form = init?.body as FormData;
          assert.equal(form.get("language_code"), selected);
          assert.equal(form.get("mode"), "transcribe");
          assert.equal(form.get("model"), "saaras:v4");
          return Response.json({ transcript: text, language_code: language });
        });
        const r = await submit(wav(), selected).expect(200);
        assert.equal(r.body.transcript, text);
        assert.equal(r.body.languageCode, language);
        assert.equal(r.body.languageProbability, undefined);
      }
    },
  );
}

test("rejects invalid MIME, truncated chunks, stereo, bad language, duration and size", async () => {
  let calls = 0;
  const submit = await setup(async () => {
    calls++;
    return Response.json({});
  });
  const stereo = wav();
  stereo.writeUInt16LE(2, 22);
  await submit(stereo).expect(400);
  await submit(wav().subarray(0, 45)).expect(400);
  await submit(wav(), "xx").expect(400);
  await submit(wav(), "en-IN", "audio/mpeg").expect(400);
  await submit(wav(800002)).expect(413);
  await submit(wav(2097152)).expect(413);
  assert.equal(calls, 0);
});
test("rejects invalid language probability", async () => {
  const submit = await setup(async () =>
    Response.json({
      transcript: "Tea",
      language_code: "en-IN",
      language_probability: 3,
    }),
  );
  await submit(wav()).expect(502);
});
