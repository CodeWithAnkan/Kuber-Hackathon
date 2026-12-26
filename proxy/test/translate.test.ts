import { readConfig } from "../src/config.js";
import { financialRecap } from "../src/financial-recap.js";
import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { createApp } from "../src/server.js";
import { fixture } from "./fixture.js";
import { language } from "../src/schemas.js";

test("Mayura binds model and validates input before charging device quota", async () => {
  const { config, login } = fixture();
  let calls = 0;
  const app = createApp(
    { ...config, deviceLimit: 1 },
    {
      send: async (url, init) => {
        calls++;
        assert.equal(url, "https://api.sarvam.ai/translate");
        assert.deepEqual(JSON.parse(String(init?.body)), {
          input: "बजट",
          source_language_code: "auto",
          target_language_code: "en-IN",
          model: "mayura:v1",
          mode: "modern-colloquial",
          numerals_format: "international",
        });
        return Response.json({ translated_text: "Budget" });
      },
    },
  );
  const path = "/api/v1/translate";
  await request(app).post(path).send({}).expect(401);
  const token = await login(app);
  const post = (text: string) =>
    request(app)
      .post(path)
      .set("Authorization", token)
      .send({ text, source: "auto", target: "en-IN" });
  for (const bad of ["", "abc@bank", "₹५०", "{}", "x".repeat(1001)])
    await post(bad).expect(400);
  assert.equal((await post("बजट").expect(200)).body.text, "Budget");
  await request(app)
    .post("/api/v1/speak")
    .set("Authorization", token)
    .send({ text: "Hi", language: "en-IN" })
    .expect(402);
  assert.equal(calls, 1);
});
test("translation timeout and altered facts fail safely", async () => {
  for (const timeout of [true, false]) {
    const { config, login } = fixture();
    const app = createApp(config, {
      deadlineMs: 25,
      send: async (_, init) =>
        timeout
          ? new Promise<Response>((_, reject) =>
              init?.signal?.addEventListener("abort", () => reject(Error())),
            )
          : Response.json({ translated_text: "₹123" }),
    });
    const token = await login(app);
    await request(app)
      .post("/api/v1/translate")
      .set("Authorization", token)
      .send({ source: "en-IN", target: "hi-IN", text: "Budget" })
      .expect(timeout ? 504 : 502);
  }
});
test("11 languages use dedicated persona IDs and authenticated translation", async () => {
  assert.equal(language.options.length, 11);
  for (const target of language.options) {
    const { login, config } = fixture();
    let speaker = "";
    const app = createApp(config, {
      send: async (url, init) => {
        const body = JSON.parse(String(init?.body));
        if (String(url).endsWith("translate"))
          return Response.json({ translated_text: "Safe" });
        speaker = body.speaker;
        return Response.json({});
      },
    });
    const auth = await login(app);
    await request(app)
      .post("/api/v1/translate")
      .set("Authorization", auth)
      .send({ text: "Budget", source: "auto", target })
      .expect(200);
    await request(app)
      .post("/api/v1/speak")
      .set("Authorization", auth)
      .send({ text: "Hello", language: target })
      .expect(502);
    assert.ok(
      speaker.includes("_" + (target === "od-IN" ? "or" : target.slice(0, 2))),
    );
  }
});
test("verified recaps preserve financial facts and native labels after model drift", () => {
  const base = {
    ok: true,
    scope: "personal",
    currency: "INR",
    period: {
      start: "2026-11-01",
      endExclusive: "2026-12-01",
      asOf: "2026-12-11",
    },
  } as const;
  for (const code of language.options) {
    const budget = financialRecap(
      {
        ...base,
        spentPaise: 12233,
        budgetPaise: 20000,
        remainingPaise: 7767,
        categories: [
          {
            category: "entertainment",
            spentPaise: 12233,
            limitPaise: null,
            remainingPaise: null,
          },
        ],
      },
      code,
    );
    const savings = financialRecap(
      {
        ...base,
        baselinePaise: 12233,
        targetPaise: 5000,
        potentialReductionPaise: 1234,
        projectedSpendPaise: 10999,
        shortfallPaise: 3766,
        feasible: false,
        cuts: [{ category: "entertainment", proposedReductionPaise: 1234 }],
      },
      code,
    );
    for (const [r, value] of [
      [budget, "₹77.67"],
      [savings, "₹37.66"],
    ] as const) {
      const text = r.checkedText("₹99.00");
      assert.ok(text.includes(value));
      assert.ok(!text.includes("₹99.00"));
      if (code !== "en-IN") assert.doesNotMatch(text, /[A-Za-z]/);
    }
  }
});
test("credential and time fragments are rejected before translation", async () => {
  const { login, config } = fixture();
  const app = createApp(config, {
    send: async () => {
      throw Error("unexpected call");
    },
  });
  const auth = await login(app);
  for (const text of [
    "my password is secret",
    "otp please",
    "today",
    "a\u202eb",
  ]) {
    await request(app)
      .post("/api/v1/translate")
      .set("Authorization", auth)
      .send({ source: "auto", target: "en-IN", text })
      .expect(400);
  }
});
test("Render defaults, durable translation cap, revocation and no-store", async () => {
  const { config, login } = fixture();
  const prod = readConfig({
    RENDER: "true",
    SARVAM_API_KEY: config.apiKey,
    DAILY_GLOBAL_LIMIT: "50",
    DAILY_CHAT_LIMIT: "10",
    DAILY_STT_LIMIT: "10",
    DAILY_TTS_LIMIT: "10",
    UPSTASH_REDIS_REST_URL: "https://synthetic.upstash.io",
    UPSTASH_REDIS_REST_TOKEN: "fake",
  });
  assert.equal(prod.daily.translate, 100);
  let used = 0;
  const seen: string[] = [];
  for (let boot = 0; boot < 2; boot++) {
    const app = createApp(
      { ...prod, daily: { ...prod.daily, translate: 1 } },
      {
        quotaSend: async (_, init) => {
          const args = JSON.parse(String(init?.body));
          assert.deepEqual(args.slice(6), [100, 50, 1]);
          assert.match(args[4], /:global$/);
          assert.match(args[5], /:translate$/);
          seen.push(args[3]);
          return Response.json({ result: seen.length === 1 ? 1 : 0 });
        },
        send: async () => {
          used++;
          return Response.json({ translated_text: "Budget" });
        },
      },
    );
    const auth = await login(app);
    const send = () =>
      request(app)
        .post("/api/v1/translate")
        .set("Authorization", auth)
        .send({ text: "बजट", source: "hi-IN", target: "en-IN" });
    await send()
      .expect("Cache-Control", "no-store")
      .expect(boot === 0 ? 200 : 402);
    await request(app)
      .post("/api/v1/revoke")
      .set("Authorization", auth)
      .expect(204);
    await send().expect(401);
  }
  assert.equal(used, 1);
  assert.equal(seen[0], seen[1]);
  assert.equal(seen.length, 2);
});
