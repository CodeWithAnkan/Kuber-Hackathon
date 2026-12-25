import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { fixture } from "./fixture.js";
import { createApp } from "../src/server.js";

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
