import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { fixture } from "./fixture.js";
import { createApp } from "../src/server.js";
import { financialRecap } from "../src/financial-recap.js";
import type { ApprovedResult } from "../src/schemas.js";

const asOf = "2026-12-25";
const period = { start: "2026-11-01", endExclusive: "2026-12-01", asOf };
const base = { ok: true, scope: "personal", currency: "INR" } as const;
const month = { month: "2026-11" };
const totals = {
  ...base,
  period,
  spentPaise: 3240000,
  budgetPaise: 3500000,
  remainingPaise: 260000,
};
const budget = {
  ...totals,
  categories: [
    {
      category: "dining" as const,
      spentPaise: 650000,
      limitPaise: 700000,
      remainingPaise: 50000,
    },
  ],
};
const bills = {
  ...base,
  asOf,
  outstandingPaise: 370000,
  count: 3,
  overdueCount: 1,
  dueWithin7DaysPaise: 90000,
  undatedCount: 0,
};
const recurring = {
  ...base,
  asOf,
  monthlyCount: 3,
  monthlyPaise: 125000,
  annualCount: 2,
  annualPaise: 480000,
};
const comparison = {
  ...base,
  current: period,
  previous: { start: "2026-10-01", endExclusive: "2026-11-01", asOf },
  currentPaise: 3240000,
  previousPaise: 3000000,
  changeBasisPoints: 800,
};
const pair = { currentMonth: "2026-11", previousMonth: "2026-10" };
const draft = {
  date: "2026-11-22",
  vendor: "Synthetic shop",
  items: [
    { category: "dining", description: "Synthetic tea", amountPaise: 2350 },
    { category: "transport", description: "Bus", amountPaise: 4200 },
  ],
};
const user = { role: "user", content: "Show the approved figures." };

function exchange(name: string, args: object, data: object, id = "c1") {
  return [
    {
      role: "assistant",
      content: null,
      tool_calls: [
        {
          id,
          type: "function",
          function: { name, arguments: JSON.stringify(args) },
        },
      ],
    },
    { role: "tool", tool_call_id: id, content: JSON.stringify(data) },
  ];
}

async function setup(answer: string) {
  const { config, login } = fixture();
  const sent: { messages: { content: string }[]; tool_choice: string }[] = [];
  const app = createApp(config, {
    now: () => Date.parse(asOf + "T10:00:00Z"),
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
  const post = (...messages: object[]) =>
    request(app)
      .post("/api/v1/chat")
      .set("Authorization", token)
      .send({
        language: "en-IN",
        turnId: "test",
        messages: [user, ...messages],
      });
  return { sent, post };
}

const cases: [string, object, ApprovedResult, string, string][] = [
  [
    "get_month_summary",
    month,
    { ...totals, outstandingPaise: 370000 },
    "Remaining ₹2,600.00",
    "Remaining ₹2,60,000.00",
  ],
  [
    "get_category_breakdown",
    month,
    {
      ...base,
      period,
      spentPaise: 650000,
      categories: [{ category: "dining", spentPaise: 650000 }],
    },
    "Dining ₹6,500.00",
    "Dining ₹6,50,000.00",
  ],
  [
    "get_budget_status",
    month,
    budget,
    "Dining · Budget ₹7,000.00",
    "Dining · Budget ₹7,00,000.00",
  ],
  [
    "get_outstanding_summary",
    {},
    bills,
    "Unpaid total ₹3,700.00",
    "Unpaid total ₹3,70,000.00",
  ],
  [
    "get_recurring_summary",
    {},
    recurring,
    "Monthly total ₹1,250.00",
    "Monthly total ₹12,500.00",
  ],
  [
    "compare_months",
    pair,
    comparison,
    "Current (2026-11-01 – 2026-11-30) ₹32,400.00",
    "Current (2026-11-01 – 2026-11-30) ₹32,40,000.00",
  ],
];
for (const [name, args, data, correct, wrong] of cases) {
  test(
    name + " accepts exact figures, corrects a scaled amount without retrying",
    async () => {
      const formatted = financialRecap(data, "en-IN");
      const valid = formatted.checkedText("").replaceAll("\n- ", "\n");
      assert.ok(valid.includes(correct));
      const messages = exchange(name, args, data);
      const good = await setup(valid);
      const response = await good.post(...messages).expect(200);
      assert.equal(response.body.assistantMessage.content, valid);
      const content = good.sent[0]!.messages.at(-1)!.content;
      assert.equal(content, valid);
      assert.doesNotMatch(content, /Paise|BasisPoints/);
      const bad = await setup(valid.replace(correct, wrong));
      const result = await bad.post(...messages).expect(200);
      assert.equal(
        result.body.assistantMessage.content,
        formatted.checkedText(""),
      );
      assert.equal(bad.sent.length, 1);
    },
  );
}

test("monthly and yearly counts cannot be swapped or combined with an extra claim", () => {
  const recap = financialRecap(recurring, "en-IN");
  const expected = [
    "Recurring commitments (2026-12-25)",
    "Monthly count 3",
    "Monthly total ₹1,250.00",
    "Yearly count 2",
    "Yearly total ₹4,800.00",
  ].join("\n");
  assert.equal(recap.content, expected);
  const colon = expected.replace("Monthly count 3", "Monthly count: 3");
  assert.equal(recap.checkedText(colon), colon);
  for (const bad of [
    expected
      .replace("count 3", "count 2")
      .replace("Yearly count 2", "Yearly count 3"),
    expected + "\nAll paid.",
    expected + "\nMonthly count 3",
    expected.replace("Yearly count 2\n", ""),
  ])
    assert.equal(recap.checkedText(bad), recap.checkedText(""));
});

test("missing budgets, overspending, and a one-paisa balance stay distinct", () => {
  const result = financialRecap(
    {
      ...budget,
      remainingPaise: -1,
      categories: [
        {
          category: "dining",
          spentPaise: 1,
          limitPaise: null,
          remainingPaise: null,
        },
      ],
    },
    "en-IN",
  );
  const lines = result.content.split("\n");
  assert.ok(lines.includes("Remaining -₹0.01"));
  assert.ok(lines.includes("Dining · Budget Unavailable"));
  assert.ok(lines.includes("Dining · Remaining Unavailable"));
  assert.ok(lines.includes("Dining · Spent ₹0.01"));
  const valid = result.checkedText("").replaceAll("\n- ", "\n");
  for (const bad of [
    valid.replace("-₹0.01", "₹0.01"),
    valid.replace("Unavailable", "₹0.00"),
    valid
      .replace("₹35,000.00", "₹32,400.00")
      .replace("₹32,400.00", "₹35,000.00"),
    valid + "\nIncome ₹95,000.00",
  ])
    assert.equal(result.checkedText(bad), result.checkedText(""));
});

test("comparison preserves partial periods, signed basis points and an undefined change", () => {
  const data = {
    ...comparison,
    current: { ...period, endExclusive: "2026-11-19" },
    currentPaise: 2999700,
    changeBasisPoints: -1,
  };
  const recap = financialRecap(data, "en-IN");
  const answer = recap.checkedText("").replaceAll("\n- ", "\n");
  assert.match(answer, /2026-11-18/);
  assert.match(answer, /Change -0\.01%/);
  assert.equal(
    recap.checkedText(answer.replace("-0.01%", "8%")),
    recap.checkedText(""),
  );
  for (const previous of [{ previousPaise: 0 }, { changeBasisPoints: null }]) {
    const text = financialRecap(
      { ...comparison, ...previous },
      "en-IN",
    ).checkedText("");
    assert.match(text, /Change Unavailable/);
    assert.doesNotMatch(text, /%/);
  }
});

test("draft recap preserves both items without exposing vendor or notes or claiming a save", async () => {
  const { sent, post } = await setup("Saved both expenses.");
  const res = await post(
    ...exchange("propose_expenses", draft, { status: "draft_ready" }),
  ).expect(200);
  const result = sent[0]!.messages.at(-1)!.content;
  assert.match(result, /Expense draft for review \(unsaved\)/);
  assert.doesNotMatch(result, /Synthetic|Bus|description|vendor|Paise/);
  const text = res.body.assistantMessage.content;
  assert.match(text, /unsaved/);
  assert.match(text, /1\. Dining ₹23\.50/);
  assert.match(text, /2\. Transport ₹42\.00/);
  assert.equal(sent.length, 1);
});

test("reject wrong month and duplicate category labels before any provider call", async () => {
  const { sent, post } = await setup("unused");
  await post(
    ...exchange("get_budget_status", { month: "2026-10" }, budget),
  ).expect(400);
  await post(
    ...exchange("get_budget_status", month, {
      ...budget,
      categories: [...budget.categories, ...budget.categories],
    }),
  ).expect(400);
  await post(
    ...exchange(
      "compare_months",
      { ...pair, previousMonth: "2026-09" },
      comparison,
    ),
  ).expect(400);
  assert.equal(sent.length, 0);
});

test("combine current results only and never substitute an earlier total after denial", async () => {
  const first = exchange("get_outstanding_summary", {}, bills);
  const { post, sent } = await setup("No figures.");
  const both = await post(
    ...first,
    ...exchange("get_recurring_summary", {}, recurring, "c2"),
  ).expect(200);
  assert.match(both.body.assistantMessage.content, /₹3,700.00[\s\S]*₹1,250.00/);
  const denial = await post(
    ...first,
    ...exchange("get_recurring_summary", {}, { status: "denied" }, "c2"),
  ).expect(200);
  assert.equal(denial.body.assistantMessage.content, "No figures.");
  assert.deepEqual(JSON.parse(sent[1]!.messages.at(-1)!.content), {
    status: "denied",
  });
});

test("Hindi and Bengali budget recaps preserve amounts and category labels", () => {
  for (const [lang, label] of [
    ["hi-IN", "बाहर खाना"],
    ["bn-IN", "বাইরে খাওয়া"],
  ] as const) {
    const text = financialRecap(budget, lang).checkedText("");
    assert.ok(text.includes(label));
    assert.ok(text.includes("₹7,000.00"));
  }
});
