import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { fixture } from "./fixture.js";
import { createApp } from "../src/server.js";
import { readConfig } from "../src/config.js";

const path = "/api/v1/demo-code";
const quota = { url: "https://synthetic.upstash.io", token: "test-only" };
test("only one public code across devices and restarts, retrieval throttled independently", async () => {
  const { code, config, login } = fixture();
  const app = createApp({ ...config, quota });
  for (let i = 0; i < 30; i++)
    await request(app)
      .get(path)
      .expect("Cache-Control", "no-store")
      .expect(200, { accessCode: code });
  await request(app).get(path).expect(429);
  await login(app);
  const restarted = createApp(config);
  await request(restarted).get(path).expect(200, { accessCode: code });
  await login(restarted);
});
test("Render fails closed without approved durable storage or distinct public configuration", () => {
  const { code, config } = fixture();
  const env = {
    RENDER: "true",
    SARVAM_API_KEY: config.apiKey,
    PUBLIC_DEMO_CODE: code,
    DAILY_CHAT_LIMIT: "1",
    DAILY_STT_LIMIT: "1",
    DAILY_TTS_LIMIT: "1",
  };
  assert.throws(() => readConfig(env), /Invalid/);
  const valid = {
    ...env,
    UPSTASH_REDIS_REST_URL: quota.url,
    UPSTASH_REDIS_REST_TOKEN: quota.token,
  };
  assert.equal(readConfig(valid).publicCode, code);
  for (const invalid of [
    { SARVAM_API_KEY: code },
    { UPSTASH_REDIS_REST_TOKEN: code },
    { PUBLIC_DEMO_CODE: config.apiKey },
    { UPSTASH_REDIS_REST_URL: quota.url + ".invalid" },
  ])
    assert.throws(() => readConfig({ ...valid, ...invalid }), /Invalid/);
});
test("daily reservations survive restart and concurrent instances, reset at UTC midnight, no content sent", async () => {
  const { login, config } = fixture();
  let now = 86399000,
    calls = 0;
  const counters = new Map<string, number>();
  const app = () =>
    createApp(
      { ...config, quota, daily: { ...config.daily, speak: 1 } },
      {
        now: () => now,
        quotaSend: async (url, init) => {
          assert.equal(url, quota.url + "/multi-exec");
          assert.equal(init?.redirect, "error");
          assert.equal(
            new Headers(init?.headers).get("authorization"),
            "Bearer " + quota.token,
          );
          const key =
            "kuber:demo:daily:" + Math.floor(now / 86400000) + ":speak";
          assert.deepEqual(JSON.parse(String(init?.body)), [
            ["INCR", key],
            ["EXPIRE", key, 172800],
          ]);
          const count = (counters.get(key) ?? 0) + 1;
          counters.set(key, count);
          return Response.json([{ result: count }, { result: 1 }]);
        },
        send: async () => {
          calls++;
          return new Response("private detail", { status: 401 });
        },
      },
    );
  const invoke = async () => {
    const gateway = app();
    return request(gateway)
      .post("/api/v1/speak")
      .set("Authorization", await login(gateway))
      .send({ text: "synthetic", language: "en-IN" });
  };
  const replies = await Promise.all([invoke(), invoke()]);
  assert.deepEqual(replies.map((r) => r.status).sort(), [402, 503]);
  for (const r of replies)
    assert.doesNotMatch(r.text, /private detail|synthetic|test-only/);
  assert.equal((await invoke()).status, 402);
  assert.equal(calls, 1);
  now += 1000;
  assert.equal((await invoke()).body.error.code, "UNAVAILABLE");
  assert.equal(calls, 2);
});
test("quota outages, corrupt responses and revoked provider keys never trigger retries", async () => {
  const { login, config } = fixture();
  for (const failure of ["network", "error", "malformed", "revoked"]) {
    let reserves = 0,
      calls = 0;
    const app = createApp(
      { ...config, quota },
      {
        quotaSend: async () => {
          reserves++;
          if (failure === "network") throw Error("sensitive");
          if (failure === "error")
            return new Response("sensitive", { status: 403 });
          return Response.json([
            { result: 1 },
            failure === "malformed" ? { error: "sensitive" } : { result: 1 },
          ]);
        },
        send: async () => {
          calls++;
          return new Response("sensitive", { status: 403 });
        },
      },
    );
    const r = await request(app)
      .post("/api/v1/speak")
      .set("Authorization", await login(app))
      .send({ text: "test", language: "bn-IN" })
      .expect(503);
    assert.equal(reserves, 1);
    assert.equal(calls, failure === "revoked" ? 1 : 0);
    assert.equal(r.body.error.code, "UNAVAILABLE");
    assert.doesNotMatch(r.text, /sensitive/);
  }
});
