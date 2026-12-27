import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { createApp } from "../src/server.js";
import { savingsRecap } from "../src/savings.js";
import type { SavingsResult } from "../src/schemas.js";
import { fixture } from "./fixture.js";

const plan: SavingsResult = {
  ok: true,
  scope: "personal",
  currency: "INR",
  period: {
    start: "2026-11-01",
    endExclusive: "2026-12-01",
    asOf: "2026-12-25",
  },
  baselinePaise: 3240000,
  targetPaise: 1000000,
  potentialReductionPaise: 1000000,
  projectedSpendPaise: 2240000,
  shortfallPaise: 0,
  feasible: true,
  cuts: [
    { category: "shopping", proposedReductionPaise: 600000 },
    { category: "dining", proposedReductionPaise: 400000 },
  ],
};

const expected = [
  "Hypothetical monthly plan (2026-11)",
  "Baseline spending ₹32,400.00",
  "Target reduction ₹10,000.00",
  "Shopping cut ₹6,000.00",
  "Dining cut ₹4,000.00",
  "Total proposed reduction ₹10,000.00",
  "Projected spending ₹22,400.00",
  "Shortfall ₹0.00",
];
const fallback = expected.join("\n- ");

function turn(payload: unknown, month = "2026-11") {
  return {
    turnId: "savings",
    language: "en-IN",
    messages: [
      { role: "user", content: "Reduce spending by ₹10,000." },
      {
        role: "assistant",
        content: null,
        tool_calls: [
          {
            id: "s",
            type: "function",
            function: {
              name: "propose_savings",
              arguments: JSON.stringify({
                month,
                targetPaise: plan.targetPaise,
                cuts: plan.cuts,
              }),
            },
          },
        ],
      },
      { role: "tool", tool_call_id: "s", content: JSON.stringify(payload) },
    ],
  };
}

async function setup(answer: string) {
  const { config, login } = fixture();
  const sent: { messages: { content: string }[]; tool_choice: string }[] = [];
  const app = createApp(config, {
    now: () => Date.parse("2026-12-25T10:00:00Z"),
    send: async (_, init) => {
      sent.push(JSON.parse(String(init?.body)));
      return Response.json({
        choices: [
          {
            finish_reason: "stop",
            message: { role: "assistant", content: answer },
          },
        ],
      });
    },
  });
  const token = await login(app);
  const post = (body: object) =>
    request(app).post("/api/v1/chat").set("Authorization", token).send(body);
  return { post, sent };
}

test("105B gets labeled rupee strings and a correct model recap passes through", async () => {
  const modelText = expected.join("\n");
  const { post, sent } = await setup(modelText);
  const response = await post(turn(plan)).expect(200);
  assert.equal(response.body.assistantMessage.content, modelText);
  const upstream = sent[0]!;
  assert.equal(upstream.tool_choice, "none");
  const result = upstream.messages.at(-1)!.content;
  assert.equal(result, modelText);
  assert.doesNotMatch(result, /Paise|3240000/);
});

test("100x error is corrected from the approved result without retrying", async () => {
  const { post, sent } = await setup(
    "Baseline spending 3240000 rupees\nProjected spending 2240000 rupees",
  );
  const response = await post(turn(plan)).expect(200);
  assert.equal(response.body.assistantMessage.content, fallback);
  assert.equal(sent.length, 1);
});

test("reject swapped labels, missing rows, extra claims and duplicate amounts", () => {
  const recap = savingsRecap(plan, "en-IN");
  const good = expected.join("\n");
  for (const text of [
    good
      .replace("Shopping", "Dining")
      .replace("Dining cut ₹4", "Shopping cut ₹4"),
    good.replace("₹0.00", "₹0.01"),
    good.replace("₹22,400.00", "₹22,400.00 lakh"),
    good + "\nYou saved ₹10,000.00",
    good + "\n" + expected[1],
    expected.slice(0, -1).join("\n"),
  ])
    assert.equal(recap.checkedText(text), fallback);
});

test("integer formatting preserves paise, lakh groups and localized shortfalls", () => {
  const partial = {
    ...plan,
    baselinePaise: 9007199254740991,
    targetPaise: 1000001,
    shortfallPaise: 1,
    projectedSpendPaise: 9007199253740991,
    feasible: false,
  };
  for (const language of ["en-IN", "hi-IN", "bn-IN"] as const) {
    const answer = savingsRecap(partial, language).checkedText("wrong");
    assert.ok(answer.includes("₹9,00,71,99,25,47,409.91"));
    assert.ok(answer.includes("₹0.01"));
    assert.ok(answer.includes("₹10,000.01"));
  }
});

test("inconsistent snapshots are rejected before billing", async () => {
  const { post, sent } = await setup("unused");
  for (const changes of [
    { targetPaise: 2240000 },
    { shortfallPaise: 1 },
    { projectedSpendPaise: 2240001 },
    { potentialReductionPaise: 999999 },
    { feasible: false },
    { cuts: [] },
    { period: { ...plan.period, start: "2026-10-01" } },
    { period: { ...plan.period, endExclusive: "2026-12-02" } },
    { period: { ...plan.period, asOf: "2026-12-26" } },
    { cuts: plan.cuts.map((c) => ({ ...c, category: "dining" })) },
  ])
    await post(turn({ ...plan, ...changes })).expect(400);
  assert.equal(sent.length, 0);
});

test("denial and a new turn never select an earlier recap", async () => {
  const { post, sent } = await setup("No approved figures.");
  const denied = await post(turn({ status: "denied" })).expect(200);
  assert.equal(denied.body.assistantMessage.content, "No approved figures.");
  assert.deepEqual(JSON.parse(sent[0]!.messages.at(-1)!.content), {
    status: "denied",
  });
  const previous = turn(plan);
  const next = await post({
    ...previous,
    messages: [
      ...previous.messages,
      { role: "assistant", content: fallback },
      { role: "user", content: "What about my budget?" },
    ],
  }).expect(200);
  assert.equal(next.body.assistantMessage.content, "No approved figures.");
  assert.equal(sent[1]!.tool_choice, "auto");
});
test("savings snapshots use the selected calendar month and stop at the observation date", async () => {
  const { post, sent } = await setup("unused");
  for (const [month, endExclusive] of [
    ["2026-12", "2026-12-26"],
    ["2026-09", "2026-10-01"],
  ] as const) {
    const period = { ...plan.period, start: month + "-01", endExclusive };
    const localized = savingsRecap({ ...plan, period }, "bn-IN").checkedText(
      "invalid",
    );
    assert.ok(localized.includes(month));
    assert.ok(localized.includes("নথিভুক্ত খরচ"));
    assert.ok(!localized.includes("গত মাসের খরচ"));
    await post(turn({ ...plan, period }, month)).expect(200);
    await post(
      turn(
        { ...plan, period: { ...period, endExclusive: "2027-01-01" } },
        month,
      ),
    ).expect(400);
  }
  assert.equal(sent.length, 2);
});
