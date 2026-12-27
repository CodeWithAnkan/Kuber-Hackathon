import { test } from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { fixture } from "./fixture.js";
import { createApp } from "../src/server.js";

const png = Buffer.from(
  "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII=",
  "base64",
);
const docs = "/api/v1/documents";
test("document quotas stop uploads and provider timeouts have a safe response", async () => {
  const { config, login } = fixture();
  let attempts = 0;
  const app = createApp(config, {
    deadlineMs: 10,
    send: async (_, init) => {
      attempts++;
      return new Promise<Response>((_, reject) =>
        init?.signal?.addEventListener("abort", () => reject(Error("private"))),
      );
    },
  });
  const token = await login(app);
  const upload = () =>
    request(app)
      .post(docs)
      .set("Authorization", token)
      .field("consent", "true")
      .attach("file", png, "local.png");
  await upload().expect(402);
  assert.equal(attempts, 0);
  config.daily.documents = 1;
  const response = await upload().expect(504);
  assert.equal(attempts, 1);
  assert.equal(response.body.error.code, "TIMEOUT");
  assert.ok(!response.text.includes("private"));
});
test("oversized specialist responses are rejected without echoing any content", async () => {
  const { config, login } = fixture();
  config.daily.analysis = 1;
  const app = createApp(config, {
    send: async () => Response.json({ content: "x".repeat(131073) }),
  });
  const token = await login(app);
  await request(app)
    .post("/api/v1/insights/deep-analysis")
    .set("Authorization", token)
    .send({
      consent: true,
      schemaVersion: 1,
      generatedAt: new Date().toISOString(),
      monthlyTargetPaise: 100,
      currency: "INR",
      eligiblePaise: { dining: 1000 },
    })
    .expect(502);
});
test("document auth, consent, job isolation across renewal and server restart, retrieval and expiration", async () => {
  const { config, login } = fixture();
  config.daily.documents = 1;
  config.daily.documentRead = 5;
  config.quota = { url: "https://example.invalid", token: "test" };
  const kv = new Map<string, string>();
  let now = Date.now(),
    expiry = 0,
    calls = 0;
  const make = () =>
    createApp(config, {
      now: () => now,
      quotaSend: async (_, init) => {
        const [cmd, key, value, ex, ttl] = JSON.parse(String(init?.body));
        if (cmd === "EVAL") return Response.json({ result: 1 });
        if (cmd === "SET") {
          assert.equal(ex, "EX");
          expiry = now + ttl * 1000;
          kv.set(key, value);
          return Response.json({ result: "OK" });
        }
        return Response.json({
          result: now < expiry ? (kv.get(key) ?? null) : null,
        });
      },
      send: async (url, init) => {
        calls++;
        if (init?.method === "POST") {
          assert.equal(
            String(url),
            "https://api.sarvam.ai/doc-ai/v1/job/extract",
          );
          const data = init.body as FormData;
          assert.equal(data.has("model"), false);
          assert.equal((data.get("file") as File).name, "document.png");
          assert.ok(new Headers(init.headers).get("idempotency-key"));
          return Response.json({ job_id: "provider1", status: "pending" });
        }
        assert.equal(init?.method, "GET");
        assert.match(String(url), /job\/provider1\/(status|results)$/);
        return Response.json({
          job_id: "provider1",
          type: "extract",
          status: "completed",
          result: {
            total: "21.50",
            items: [{ description: "Tea", amount: "21.50" }],
          },
          annotations: {
            total: { confidence: 0.9, sources: [{ page_num: 1 }] },
          },
        });
      },
    });
  const app = make(),
    token = await login(app);
  await request(app).post(docs).expect(401);
  await request(app)
    .post(docs)
    .set("Authorization", token)
    .attach("file", png, "x.png")
    .expect(400);
  const submit = await request(app)
    .post(docs)
    .set("Authorization", token)
    .field("consent", "true")
    .attach("file", png, "private.png")
    .expect(200);
  assert.equal(calls, 1);
  assert.ok(!submit.text.includes("provider1"));
  const next = make(),
    path = docs + "/" + submit.body.jobId;
  const other = await fixture().login(next);
  for (const tail of ["", "/results"])
    await request(next)
      .get(path + tail)
      .set("Authorization", other)
      .expect(403);
  assert.equal(calls, 1);
  const renewed = await login(next);
  await request(next)
    .get(path)
    .set("Authorization", renewed)
    .expect(200, { status: "completed" });
  const result = await request(next)
    .get(path + "/results")
    .set("Authorization", renewed)
    .expect("Cache-Control", "no-store")
    .expect(200);
  assert.equal(result.body.items.length, 1);
  assert.equal(
    result.body.draft.find((e: { field: string }) => e.field === "total").page,
    1,
  );
  now += 601000;
  await request(next).get(path).set("Authorization", renewed).expect(403);
  assert.equal(calls, 3);
});
test("specialist accepts only approved aggregates, pins the model, rejects excess and daily quota", async () => {
  const { config, login } = fixture();
  config.daily.analysis = 2;
  let calls = 0;
  const app = createApp(config, {
    send: async (url, init) => {
      calls++;
      assert.equal(String(url), "https://api.sarvam.ai/v2/chat/completions");
      const body = JSON.parse(String(init?.body));
      assert.equal(body.model, "glm5.3-flash");
      assert.equal(body.response_format.type, "json_schema");
      const pair = [20, calls === 1 ? 40 : 1000].map((n) => ({
        schemaVersion: 1,
        categoryReductions: [{ category: "dining", monthlyReductionPaise: n }],
      }));
      return Response.json({
        choices: [
          { finish_reason: "stop", message: { content: JSON.stringify(pair) } },
        ],
      });
    },
  });
  let token = await login(app);
  const path = "/api/v1/insights/deep-analysis";
  const post = () => request(app).post(path).set("Authorization", token);
  const body = {
    schemaVersion: 1,
    currency: "INR",
    consent: true,
    generatedAt: new Date().toISOString(),
    monthlyTargetPaise: 120,
    eligiblePaise: { dining: 200 },
  };
  await request(app).post(path).expect(401);
  for (const bad of [
    { consent: false },
    { eligiblePaise: { rent: 300 } },
    { model: "other" },
    { notes: "x" },
    { generatedAt: new Date(Date.now() - 150000).toISOString() },
  ])
    await post()
      .send({ ...body, ...bad })
      .expect(400);
  assert.equal(calls, 0);
  // A second installation gets an independent minute window.
  token = await fixture().login(app);
  const result = await post().send(body).expect(200);
  assert.equal(result.body.strategies.length, 2);
  await post().send(body).expect(502);
  await post().send(body).expect(402);
  assert.equal(calls, 2);
});
