import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { fixture } from "./fixture.js";
import { createApp } from "../src/server.js";
import { Limits } from "../src/limits.js";

test("one device cap across operations and separate aggregate cap", () => {
  const limits = new Limits(
    { chat: 5, transcribe: 5, speak: 5, translate: 5 },
    () => 0,
    undefined,
    2,
    3,
  );
  limits.charge("chat", "A");
  limits.charge("transcribe", "A");
  assert.throws(() => limits.charge("speak", "A"), /QUOTA_EXHAUSTED/);
  limits.charge("speak", "B");
  assert.throws(() => limits.charge("chat", "B"), /QUOTA_EXHAUSTED/);
});
test("installations keep distinct persistent quota keys across renewals and boots", async () => {
  const a = fixture(),
    b = fixture();
  const captured: string[] = [];
  const run = async (client: typeof a) => {
    const app = createApp(
      {
        ...a.config,
        quota: { url: "https://synthetic.upstash.io", token: "test-only" },
      },
      {
        quotaSend: async (_, init) => {
          captured.push(JSON.parse(String(init?.body))[3]);
          return Response.json({ result: 0 });
        },
        send: async () => {
          throw Error("must not reach provider");
        },
      },
    );
    await request(app)
      .post("/api/v1/speak")
      .set("authorization", await client.login(app))
      .send({ text: "test", language: "hi-IN" })
      .expect(402);
  };
  await run(a);
  await run(b);
  await run(a);
  assert.equal(captured.length, 3);
  assert.equal(captured[0], captured[2]);
  assert.notEqual(captured[0], captured[1]);
});
test("IP limits, ignores forwarded IP spoofing, sanitizes malformed or oversized bodies", async () => {
  let time = 0;
  const { config, deviceSecret } = fixture();
  const client = request(createApp(config, { now: () => time }));
  const post = () => client.post("/api/v1/session");
  await post().send({ deviceSecret, model: "x" }).expect(400);
  await post().type("json").send("{").expect(400);
  await post()
    .send({ deviceSecret: "x".repeat(2000) })
    .expect(413);
  for (let i = 0; i < 2; i++)
    await post().send({ deviceSecret: "wrong" }).expect(400);
  const { body, headers } = await post()
    .set("X-Forwarded-For", "192.0.2.1")
    .send({ deviceSecret })
    .expect(429);
  assert.equal(headers["retry-after"], "600");
  assert.deepEqual(body, {
    error: {
      code: "RATE_LIMITED",
      message: "Try again in a moment.",
      requestId: headers["x-request-id"],
      retryable: true,
    },
  });
  time += 600000;
  await post().send({ deviceSecret }).expect(200);
});
test("authentication precedes route, errors contain no exception text", async () => {
  const { config, login } = fixture();
  const app = createApp(config, {
    speak: () => {
      throw Error("private text");
    },
  });
  const post = () => request(app).post("/api/v1/speak");
  await post().expect(401);
  const r = await post()
    .set("Authorization", await login(app))
    .expect(503);
  assert.doesNotMatch(r.text, /private text/);
});
test("two concurrent requests, token window, global daily cap and rollover", () => {
  let time = 0;
  const limits = new Limits(
    { chat: 1, transcribe: 2, speak: 1, translate: 1 },
    () => time,
  );
  const release = limits.enter("a", "speak");
  const second = limits.enter("a", "chat");
  assert.throws(() => limits.enter("a", "transcribe"), /RATE_LIMITED/);
  release();
  second();
  for (let i = 0; i < 9; i++) limits.enter("a", "chat")();
  assert.throws(() => limits.enter("a", "chat"), /RATE_LIMITED/);
  limits.charge("chat");
  limits.enter("b", "chat")();
  assert.throws(() => limits.charge("chat"), /QUOTA_EXHAUSTED/);
  time += 86400000;
  limits.enter("a", "chat")();
  limits.charge("chat");
});
test("missing persistent quota blocks real provider path before network access", async () => {
  const { config, login } = fixture();
  const app = createApp(config);
  const result = await request(app)
    .post("/api/v1/speak")
    .set("authorization", await login(app))
    .send({ text: "synthetic", language: "en-IN" })
    .expect(503);
  assert.equal(result.body.error.code, "UNAVAILABLE");
});
