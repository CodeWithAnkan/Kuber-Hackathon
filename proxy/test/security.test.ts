import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { fixture } from "./fixture.js";
import { createApp } from "../src/server.js";
import { Limits } from "../src/limits.js";
test("IP limits, ignores forwarded IP spoofing, sanitizes malformed or oversized bodies", async () => {
  let time = 0;
  const { config, code } = fixture();
  const client = request(createApp(config, { now: () => time }));
  const post = () => client.post("/api/v1/session");
  await post().send({ accessCode: code, model: "x" }).expect(400);
  await post().type("json").send("{").expect(400);
  await post()
    .send({ accessCode: "x".repeat(2000) })
    .expect(413);
  for (let i = 0; i < 2; i++)
    await post().send({ accessCode: "wrong" }).expect(403);
  const { body, headers } = await post()
    .set("X-Forwarded-For", "192.0.2.1")
    .send({ accessCode: code })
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
  await post().send({ accessCode: code }).expect(200);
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
  const limits = new Limits({ chat: 1, transcribe: 2, speak: 1 }, () => time);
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
