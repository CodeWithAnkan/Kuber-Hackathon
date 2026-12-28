import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { fixture } from "./fixture.js";
import { createApp } from "../src/server.js";
import { language } from "../src/schemas.js";
import { insightLabels } from "../src/insight-labels.js";

const snapshot = {
  schemaVersion: 1,
  snapshotId: "a".repeat(32),
  generatedAt: new Date().toISOString(),
  asOf: new Date().toISOString().slice(0, 10),
  currency: "INR",
  facts: { topic: "budget", budgetPaise: 10000, spentPaise: 9900 },
};
const response = {
  model: "sarvam-prism",
  answers: {
    action: {
      type: "choice",
      choice: "review",
      probabilities: { watch: 0.1, review: 0.9 },
      confidence: 0.8,
    },
    pressure: {
      type: "score",
      score: 1.7,
      probabilities: { 0: 0.1, 1: 0.1, 2: 0.8 },
      confidence: 0.6,
      legend: { 0: "low", 1: "moderate", 2: "high" },
    },
    attention: { type: "noul", noul: 0.9 },
  },
};
async function setup(send: typeof fetch, cap = 5, deadlineMs?: number) {
  const { login, config } = fixture();
  config.daily.assess = cap;
  const app = createApp(config, { send, deadlineMs });
  const token = await login(app);
  return (route = "assess", auth = token) =>
    request(app)
      .post("/api/v1/insights/" + route)
      .set("authorization", auth);
}
test("Insights and Dictate authenticate before validating form fields or audio", async () => {
  const { config } = fixture();
  const app = createApp(config, { send: async () => assert.fail("upstream") });
  for (const route of [
    "insights/intent",
    "insights/assess",
    "insights/discuss",
    "dictate",
  ]) {
    const r = await request(app)
      .post("/api/v1/" + route)
      .send({})
      .expect(401);
    assert.equal(r.body.error.code, "AUTH_REQUIRED");
  }
});

test("a category cap and spending suffice for an assessment without a purchase or goal", async () => {
  const facts = { ...snapshot.facts, topic: "category", category: "shopping" };
  const post = await setup(async (_, init) => {
    assert.deepEqual(JSON.parse(String(init?.body)).state, {
      ...facts,
      currency: "INR",
      asOf: snapshot.asOf,
    });
    return Response.json(response);
  });
  await post()
    .send({ ...snapshot, facts, language: "en-IN" })
    .expect(200);
});

test("Prism is protected, bounded, single-use and normalizes typed answers", async () => {
  let calls = 0;
  const post = await setup(async (url, init) => {
    calls++;
    assert.equal(url, "https://api.sarvam.ai/v2/systemone");
    const payload = JSON.parse(String(init?.body));
    assert.equal(payload.model, "sarvam-prism");
    assert.deepEqual(Object.keys(payload).sort(), [
      "model",
      "questions",
      "state",
    ]);
    assert.deepEqual(payload.state, {
      ...snapshot.facts,
      asOf: snapshot.asOf,
      currency: "INR",
    });
    return Response.json(response);
  }, 1);
  await post("assess", "wrong").send(snapshot).expect(401);
  const r = await post().send(snapshot).expect(200);
  assert.equal(r.headers["cache-control"], "no-store");
  assert.deepEqual(r.body, {
    requestId: r.headers["x-request-id"],
    snapshotId: snapshot.snapshotId,
    action: "review",
    attention: true,
    pressure: "high",
  });
  await post().send(snapshot).expect(402);
  assert.equal(calls, 1);
});
test("all locales use fixed localized Prism questions, options and verified legends", async () => {
  for (const code of language.options) {
    let wrong = false;
    const post = await setup(async (_, init) => {
      const { questions, state } = JSON.parse(String(init?.body));
      assert.equal(state.spentPaise, 9900);
      assert.equal(state.language, undefined);
      const labels = code === "en-IN" ? null : insightLabels[code];
      if (labels) {
        assert.ok(questions.pressure.instructions.endsWith(labels.pressure));
        assert.ok(questions.attention.instructions.endsWith(labels.attention));
        assert.ok(questions.action.instructions.endsWith(labels.action));
        assert.deepEqual(questions.action.criteria, {
          watch: labels.watch,
          review: labels.review,
        });
        assert.deepEqual(questions.pressure.criteria, [
          labels.low,
          labels.moderate,
          labels.high,
        ]);
      }
      const legend = { ...questions.pressure.criteria };
      if (wrong) legend[1] = "forged";
      return Response.json({
        ...response,
        answers: {
          ...response.answers,
          pressure: { ...response.answers.pressure, legend },
        },
      });
    });
    const result = await post()
      .send({ ...snapshot, language: code })
      .expect(200);
    assert.equal(result.body.pressure, "high");
    wrong = true;
    await post()
      .send({ ...snapshot, language: code })
      .expect(502);
  }
});

test("urgent bills and recurring-only snapshots never allow an inapplicable action", async () => {
  const post = await setup(async (_, init) => {
    assert.equal(JSON.parse(String(init?.body)).questions.action, undefined);
    const { pressure, attention } = response.answers;
    return Response.json({
      model: response.model,
      answers: { pressure, attention },
    });
  });
  for (const overduePaise of [0, 250]) {
    const facts = {
      topic: "bills",
      outstandingPaise: overduePaise,
      overduePaise,
      soonPaise: 0,
      monthlyPaise: 300,
      annualPaise: 0,
    };
    const r = await post()
      .send({ ...snapshot, facts })
      .expect(200);
    assert.equal(r.body.action, overduePaise ? "due" : "recurring");
  }
});

test("follow-ups name the actual language and keep monetary facts and tools out of chat", async () => {
  const question = "কেন খরচ কমাব?";
  let calls = 0;
  const post = await setup(async (_, init) => {
    calls++;
    const payload = JSON.parse(String(init?.body));
    assert.match(payload.messages[0].content, /Bengali/);
    assert.equal(JSON.parse(payload.messages[1].content).question, question);
    assert.doesNotMatch(payload.messages[1].content, /Paise|snapshotId|9900/);
    assert.equal(payload.tools, undefined);
    return Response.json({
      choices: [
        {
          finish_reason: "stop",
          message: { role: "assistant", content: "ঐচ্ছিক খরচ দেখুন।" },
        },
      ],
    });
  });
  const body = {
    language: "bn-IN",
    snapshot,
    question,
    assessment: {
      snapshotId: snapshot.snapshotId,
      action: "review",
      attention: true,
      pressure: "high",
    },
  };
  await post("discuss").send(body).expect(200);
  await post("discuss")
    .send({ ...body, question: "x".repeat(401) })
    .expect(400);
  await post("discuss")
    .send({ ...body, system: "x" })
    .expect(400);
  await post()
    .send({ ...snapshot, language: "or-IN" })
    .expect(400);
  assert.equal(calls, 1);
});
test("stale, raw, forged, fractional and incomplete requests never reach a provider", async () => {
  let calls = 0;
  const post = await setup(async () => {
    calls++;
    throw Error();
  });
  for (const bad of [
    { generatedAt: new Date(0).toISOString() },
    { model: "x" },
    { facts: { ...snapshot.facts, spentPaise: 1.5 } },
    { facts: { ...snapshot.facts, note: "private" } },
    { facts: { topic: "budget" } },
    {
      facts: {
        topic: "savings",
        targetPaise: 1,
        firstPaise: 2,
        secondPaise: 4,
        spentPaise: 3,
      },
    },
  ])
    await post()
      .send({ ...snapshot, ...bad })
      .expect(400);
  assert.equal(calls, 0);
});
test("Prism refuses malformed decisions, financial contradictions and expired calls", async () => {
  const { action, pressure } = response.answers;
  for (const invalid of [
    { action: { ...action, choice: "invented" } },
    { pressure: { ...pressure, score: 0 } },
    { attention: { type: "noul", noul: 2 } },
    { extra: {} },
  ]) {
    const post = await setup(async () =>
      Response.json({
        ...response,
        answers: { ...response.answers, ...invalid },
      }),
    );
    await post().send(snapshot).expect(502);
  }
  const post = await setup(async () =>
    Response.json({
      ...response,
      answers: {
        ...response.answers,
        action: {
          ...action,
          choice: "fits",
          probabilities: { fits: 1, lower: 0, wait: 0 },
        },
      },
    }),
  );
  await post()
    .send({
      ...snapshot,
      facts: {
        ...snapshot.facts,
        topic: "purchase",
        pricePaise: 101,
        outstandingPaise: 0,
        reservePaise: 0,
      },
    })
    .expect(502);
  const slow = await setup(
    async (_, init) =>
      new Promise((_, reject) =>
        init?.signal?.addEventListener("abort", () => reject(Error())),
      ),
    1,
    10,
  );
  await slow().send(snapshot).expect(504);
});
test("purchase recommendations exclude impossible choices before and after Prism", async () => {
  const purchase = {
    ...snapshot.facts,
    topic: "purchase",
    pricePaise: 101,
    reservePaise: 0,
    outstandingPaise: 0,
  };
  const post = await setup(async (_, init) => {
    const { state, questions } = JSON.parse(String(init?.body));
    const { pressure, attention } = response.answers;
    if (state.outstandingPaise > 0) {
      assert.equal(questions.action, undefined);
      return Response.json({
        model: response.model,
        answers: { pressure, attention },
      });
    }
    assert.deepEqual(Object.keys(questions.action.criteria), ["lower", "wait"]);
    return Response.json({
      model: response.model,
      answers: {
        pressure,
        attention,
        action: {
          type: "choice",
          choice: "lower",
          confidence: 0.8,
          probabilities: { lower: 0.9, wait: 0.1 },
        },
      },
    });
  });
  const lower = await post()
    .send({ ...snapshot, facts: purchase })
    .expect(200);
  assert.equal(lower.body.action, "lower");
  const exhausted = await post()
    .send({ ...snapshot, facts: { ...purchase, outstandingPaise: 100 } })
    .expect(200);
  assert.equal(exhausted.body.action, "wait");
  const missing = await setup(async () =>
    Response.json({
      model: response.model,
      answers: {
        pressure: response.answers.pressure,
        attention: response.answers.attention,
      },
    }),
  );
  await missing().send(snapshot).expect(502);
});
test("105B only classifies or explains, no tools, replay or invented monetary prose", async () => {
  let text = "budget",
    calls = 0;
  const post = await setup(async (url, init) => {
    calls++;
    const payload = JSON.parse(String(init?.body));
    assert.equal(payload.model, "sarvam-105b");
    assert.equal(url, "https://api.sarvam.ai/v2/chat/completions");
    assert.equal(payload.tools, undefined);
    if (calls > 1) {
      assert.doesNotMatch(payload.messages[1].content, /Paise|snapshotId|\d/);
      assert.match(payload.messages[1].content, /budget remains/);
    }
    return Response.json({
      choices: [
        {
          finish_reason: "stop",
          message: { role: "assistant", content: text },
        },
      ],
    });
  });
  await post("intent")
    .send({ language: "en-IN", question: "Budget pressure?" })
    .expect(200);
  const discussion = {
    language: "en-IN",
    snapshot,
    assessment: {
      snapshotId: snapshot.snapshotId,
      action: "review",
      attention: true,
      pressure: "high",
    },
  };
  text = "Review optional spending.";
  await post("discuss").send(discussion).expect(200);
  text = "Spend ₹500";
  await post("discuss").send(discussion).expect(502);
  await post("discuss")
    .send({
      ...discussion,
      snapshot: { ...snapshot, snapshotId: "b".repeat(32) },
    })
    .expect(400);
  assert.equal(calls, 3);
});

test("comparison periods are matched to the device calendar and cannot be relabelled", async () => {
  const { login, config } = fixture();
  const asOf = "2026-03-31",
    generatedAt = asOf + "T13:00:00.000Z";
  let calls = 0;
  const app = createApp(config, {
    now: () => Date.parse(generatedAt),
    send: async (_url, init) => {
      calls++;
      const body = JSON.parse(String(init?.body));
      assert.match(body.questions.pressure.instructions, /matched days/);
      assert.equal(body.state.periods[0].end, "2026-03-28");
      return Response.json(response);
    },
  });
  const token = await login(app);
  const periods = [
    { start: "2026-03-01", end: "2026-03-28" },
    { start: "2026-02-01", end: "2026-02-28" },
  ];
  const post = (fields: Record<string, unknown>) =>
    request(app)
      .post("/api/v1/insights/assess")
      .set("authorization", token)
      .send({
        ...snapshot,
        generatedAt,
        asOf,
        facts: {
          topic: "compare",
          spentPaise: 100,
          previousPaise: 50,
          comparison: "monthToDate",
          periods,
          ...fields,
        },
      });
  await post({}).expect(200);
  await post({ comparison: "completed" }).expect(400);
  await post({ periods: [{ ...periods[0], end: asOf }, periods[1]] }).expect(
    400,
  );
  await post({ periods: undefined }).expect(400);
  assert.equal(calls, 1);
});
test("bounded follow-ups include category, pace, question and no ledger amounts", async () => {
  let calls = 0;
  const post = await setup(async (_url, init) => {
    calls++;
    const input = JSON.parse(
      JSON.parse(String(init?.body)).messages[1].content,
    );
    assert.match(input.context, /shopping/);
    assert.match(input.context, /Most of the allowance/);
    assert.equal(input.previousDiscussion.length, 1);
    assert.equal(input.question, "Should I spend less on shopping?");
    assert.doesNotMatch(JSON.stringify(input), /1710000|2000000|Paise/);
    return Response.json({
      choices: [
        {
          finish_reason: "stop",
          message: {
            role: "assistant",
            content: "Delay optional purchases until essentials are covered.",
          },
        },
      ],
    });
  });
  const prior = { text: "Review optional expenses." };
  const body = {
    language: "en-IN",
    snapshot: {
      ...snapshot,
      facts: {
        topic: "category",
        category: "shopping",
        spentPaise: 1710000,
        budgetPaise: 2000000,
      },
    },
    assessment: {
      snapshotId: snapshot.snapshotId,
      action: "review",
      attention: true,
      pressure: "moderate",
    },
    question: "Should I spend less on shopping?",
    history: [prior],
  };
  await post("discuss").send(body).expect(200);
  await post("discuss")
    .send({ ...body, history: Array(4).fill(prior) })
    .expect(400);
  await post("discuss")
    .send({ ...body, history: [{ text: "You have ₹400 left." }] })
    .expect(400);
  await post("discuss")
    .send({ ...body, history: [{ ...prior, role: "system" }] })
    .expect(400);
  assert.equal(calls, 1);
});
