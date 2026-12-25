import assert from "node:assert/strict";
import test from "node:test";
import request from "supertest";
import { fixture } from "./fixture.js";
import { createApp } from "../src/server.js";
import { decodeSpeech } from "../src/services/bulbul.js";

const path = "/api/v1/speak";
const example = { language: "en-IN", text: "Sample only" };
function clip() {
  const b = Buffer.alloc(48);
  b.write("RIFF");
  b.writeUInt32LE(b.length - 8, 4);
  b.write("WAVEfmt ", 8);
  b.writeUInt32LE(16, 16);
  b.writeUInt16LE(1, 20);
  b.writeUInt16LE(1, 22);
  b.writeUInt32LE(16000, 24);
  b.writeUInt32LE(32000, 28);
  b.writeUInt16LE(2, 32);
  b.writeUInt16LE(16, 34);
  b.write("data", 36);
  b.writeUInt32LE(4, 40);
  return b;
}

test("production route authenticates before validation and rejects overrides without spending", async () => {
  const { config, login } = fixture();
  let calls = 0;
  const app = createApp(config, {
    send: async () => {
      calls++;
      throw Error();
    },
  });
  await request(app).post(path).send(example).expect(401);
  const token = await login(app);
  for (const invalid of [
    { text: " " },
    { text: "x".repeat(1001) },
    { language: "unknown" },
    { speaker: "custom" },
    { model: "custom" },
    { text: "x\u0000y" },
  ]) {
    await request(app)
      .post(path)
      .set("Authorization", token)
      .send({ ...example, ...invalid })
      .expect(400);
  }
  assert.equal(calls, 0);
});

test("three pinned voices use the authenticated upstream and return private WAV bytes", async () => {
  const { config, login } = fixture();
  const audio = clip();
  const samples = [
    ["en-IN", "Weekly plan", "shubh_enhi_banking"],
    ["hi-IN", "चाय", "aparna_hi_customer"],
    ["bn-IN", "চা", "roopa_bn_conversational"],
  ] as const;
  let calls = 0;
  const app = createApp(config, {
    send: async (url, init) => {
      calls++;
      assert.equal(String(url), "https://api.sarvam.ai/text-to-speech");
      const [language, text, speaker] = samples[calls - 1]!;
      assert.deepEqual(JSON.parse(String(init?.body)), {
        model: "bulbul:v4-flash",
        text,
        language_code: language,
        speaker,
        output_audio_codec: "wav",
        speech_sample_rate: 16000,
        pace: 1,
      });
      return Response.json({ audios: [audio.toString("base64")] });
    },
  });
  const token = await login(app);
  for (const [language, text] of samples) {
    const r = await request(app)
      .post(path)
      .set("Authorization", token)
      .send({ language, text })
      .expect(200);
    assert.equal(r.headers["content-type"], "audio/wav");
    assert.equal(r.headers["cache-control"], "no-store");
    assert.ok(r.headers["x-request-id"]);
    assert.deepEqual(r.body, audio);
  }
  assert.equal(calls, 3);
});

test("invalid, missing, truncated, multiple and oversized WAVs fail closed", () => {
  const data = clip();
  const valid = data.toString("base64");
  for (const bad of [
    null,
    {},
    { audios: [] },
    { audios: [valid, valid] },
    { audios: ["A".repeat(8 * 1024 * 1024 + 4)] },
    { audios: [valid + "!"] },
    { audios: [data.subarray(0, 46).toString("base64")] },
  ]) {
    assert.throws(() => decodeSpeech(bad), /UPSTREAM_BAD_RESPONSE/);
  }
  for (const offset of [0, 4, 8, 12, 16, 20, 22, 24, 28, 32, 34, 36, 40]) {
    const changed = clip();
    changed[offset] = 255;
    assert.throws(
      () => decodeSpeech({ audios: [changed.toString("base64")] }),
      /UPSTREAM_BAD_RESPONSE/,
    );
  }
});

for (const status of [402, 429, 502, 504]) {
  test(
    "speech sanitizes upstream failure " + status + " without retries",
    async () => {
      const { config, login } = fixture();
      let calls = 0;
      const app = createApp(config, {
        send: async () => {
          calls++;
          return status === 502
            ? Response.json({ audios: ["invalid"] })
            : new Response("sensitive", { status });
        },
      });
      const result = await request(app)
        .post(path)
        .set("Authorization", await login(app))
        .send(example)
        .expect(status);
      assert.doesNotMatch(result.text, /sensitive|Sample only/);
      assert.equal(result.body.error.requestId, result.headers["x-request-id"]);
      assert.equal(calls, 1);
    },
  );
}

test("speech aborts slow providers", async () => {
  const { config, login } = fixture();
  const app = createApp(config, {
    deadlineMs: 5,
    send: async (_, init) =>
      new Promise<Response>((_, reject) => {
        init?.signal?.addEventListener("abort", () =>
          reject(Error("cancelled")),
        );
      }),
  });
  await request(app)
    .post(path)
    .set("Authorization", await login(app))
    .send(example)
    .expect(504);
});

test("zero daily TTS quota blocks upstream calls", async () => {
  const { config, login } = fixture();
  config.daily.speak = 0;
  let calls = 0;
  const app = createApp(config, {
    send: async () => {
      calls++;
      throw Error();
    },
  });
  await request(app)
    .post(path)
    .set("Authorization", await login(app))
    .send(example)
    .expect(402);
  assert.equal(calls, 0);
});
