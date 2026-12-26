import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { fixture } from "./fixture.js";
import { createApp } from "../src/server.js";
import { readConfig } from "../src/config.js";
import { checkQuotaStore, durableCharge } from "../src/quota.js";

const quota = { url: "https://synthetic.upstash.io", token: "test-only" };
test("boot check is isolated, detects restart and rejects broken storage", async () => {
  let used = false;
  const boot = () =>
    checkQuotaStore(
      durableCharge(quota, async (_, init) => {
        const args = JSON.parse(String(init?.body));
        assert.deepEqual(args.slice(2), [1, "kuber:check:daily:1", 1]);
        const result = used ? 0 : 1;
        used = true;
        return Response.json({ result });
      }),
      86400000,
    );
  assert.equal(await boot(), "created-and-limited");
  assert.equal(await boot(), "retained");
  await assert.rejects(
    checkQuotaStore(async () => {}),
    /UNAVAILABLE/,
  );
  await assert.rejects(
    checkQuotaStore(
      durableCharge(quota, async () => Response.json({ error: "no" })),
    ),
    /UNAVAILABLE/,
  );
});
test("no code endpoint, caller supplied identity or manual login", async () => {
  const { config } = fixture();
  const app = createApp(config);
  await request(app).get("/api/v1/demo-code").expect(400);
  for (const body of [
    { accessCode: "legacy" },
    { deviceId: "another" },
    { deviceSecret: "short" },
  ])
    await request(app).post("/api/v1/session").send(body).expect(400);
});
test("Render refuses missing or misdirected quota credentials", () => {
  const env = {
    RENDER: "true",
    SARVAM_API_KEY: fixture().config.apiKey,
    DAILY_GLOBAL_LIMIT: "200",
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
  assert.equal(readConfig(valid).deviceLimit, 100);
  assert.throws(
    () =>
      readConfig({ ...valid, UPSTASH_REDIS_REST_URL: quota.url + ".invalid" }),
    /Invalid/,
  );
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
          assert.equal(url, quota.url);
          assert.equal(init?.redirect, "error");
          assert.equal(
            new Headers(init?.headers).get("authorization"),
            "Bearer " + quota.token,
          );
          const [command, script, n, device, global, key, ...caps] = JSON.parse(
            String(init?.body),
          );
          const prefix = "kuber:demo:daily:" + Math.floor(now / 86400000) + ":";
          assert.equal(command, "EVAL");
          assert.match(script, /INCR/);
          assert.equal(n, 3);
          assert.equal(global, prefix + "global");
          assert.equal(key, prefix + "speak");
          assert.match(
            device,
            new RegExp("^" + prefix + "device:[a-f0-9]{64}$"),
          );
          assert.deepEqual(caps, [100, 100, 1]);
          if (counters.has(key)) return Response.json({ result: 0 });
          counters.set(key, 1);
          return Response.json({ result: 1 });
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
          return Response.json(
            failure === "malformed" ? { error: "sensitive" } : { result: 1 },
          );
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
