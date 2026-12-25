import test from "node:test";
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { mkdtempSync, readFileSync, rmdirSync, unlinkSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { savingsRun, writeReport } from "./savings-smoke.js";
import { dateInIndia } from "../src/tools.js";

const month = new Date(
  Date.parse(dateInIndia(Date.now()).slice(0, 7) + "-01") - 1,
)
  .toISOString()
  .slice(0, 7);
const tool = (name: string, params: object = {}) =>
  Response.json({
    choices: [
      {
        finish_reason: "tool_calls",
        message: {
          role: "assistant",
          content: " ",
          reasoning_content: "excluded",
          tool_calls: [
            {
              id: name,
              type: "function",
              function: {
                name,
                arguments: JSON.stringify({ month, ...params }),
              },
            },
          ],
        },
      },
    ],
    usage: { prompt_tokens: 56, completion_tokens: 7, extra: "excluded" },
  });

test("local report saves the latest synthetic exchange with private fields excluded", async (t) => {
  const secret = randomUUID();
  const cuts = [{ category: "shopping", proposedReductionPaise: 400000 }];
  const replies = [
    tool("get_category_breakdown"),
    tool("propose_savings", { targetPaise: 1000000, cuts }),
    Response.json({
      choices: [
        {
          finish_reason: "stop",
          message: {
            role: "assistant",
            content: "₹6,000 short",
            reasoning_content: "excluded",
          },
        },
      ],
    }),
  ];
  const run = await savingsRun(
    secret,
    async (_url, init) => {
      const payload = JSON.parse(String(init?.body));
      assert.equal(payload.reasoning_effort, "none");
      if (replies.length === 1) {
        const result = JSON.parse(payload.messages.at(-1).content);
        assert.equal(result.unit, "rupees");
        assert.equal(result.amounts.Shortfall, "₹6,000.00");
        assert.equal(payload.tool_choice, "none");
      }
      return replies.shift()!;
    },
    (input) => {
      assert.deepEqual(input, cuts);
      return {
        baselinePaise: 3240000,
        targetPaise: 1000000,
        potentialReductionPaise: 400000,
        projectedSpendPaise: 2840000,
        shortfallPaise: 600000,
        feasible: false,
        cuts,
      };
    },
  );
  assert.equal(run.outcome, "answered");
  assert.equal(run.calls.length, 3);
  assert.equal(run.calls[0]?.usage?.prompt_tokens, 56);
  assert.equal(run.calls[0]?.request?.model, "sarvam-105b");
  assert.equal(run.calls[2]?.request?.priorExchanges, 2);
  assert.deepEqual(run.calls[1]?.reply, {
    finishReason: "tool_calls",
    name: "propose_savings",
    arguments: { month, targetPaise: 1000000, cuts },
  });
  const last = run.calls[2]!;
  assert.equal(last.presentation, "corrected");
  assert.equal(last.reply?.finishReason, "stop");
  assert.match(last.reply.text, /Shortfall ₹6,000\.00/);
  const directory = mkdtempSync(join(tmpdir(), "kuber-report-"));
  const file = join(directory, "live-test-report.json");
  t.after(() => {
    unlinkSync(file);
    rmdirSync(directory);
  });
  writeReport({ ...run, outcome: "old-run" }, file);
  assert.equal(writeReport(run, file), file);
  const stored = readFileSync(file, "utf8");
  assert.deepEqual(JSON.parse(stored), JSON.parse(JSON.stringify(run)));
  assert.ok(!stored.includes(secret));
  assert.doesNotMatch(
    stored,
    /old-run|messages|excluded|reasoning_content|api-subscription-key|Bearer |accessToken/,
  );
});

test("report distinguishes a valid 105B recap from a corrected reply", async () => {
  let calls = 0;
  const cuts = [{ category: "shopping", proposedReductionPaise: 100001 }];
  const run = await savingsRun(
    randomUUID(),
    async (_, init) => {
      const last = JSON.parse(String(init?.body)).messages.at(-1);
      calls++;
      if (calls === 1) return tool("get_category_breakdown");
      const result = JSON.parse(last.content);
      if (calls === 2) {
        assert.equal(result.amountUnit, "paise");
        assert.equal(result.spentPaise, 3240000);
        return tool("propose_savings", { targetPaise: 1000000, cuts });
      }
      const lines = Object.entries(result.amounts).map(
        ([label, value]) => label + " " + value,
      );
      return Response.json({
        choices: [
          {
            finish_reason: "stop",
            message: {
              role: "assistant",
              content: [result.title, ...lines.reverse()].join("\n"),
            },
          },
        ],
      });
    },
    () => ({
      baselinePaise: 3240000,
      targetPaise: 1000000,
      cuts,
      potentialReductionPaise: 100001,
      projectedSpendPaise: 3139999,
      shortfallPaise: 899999,
      feasible: false,
    }),
  );
  assert.equal(calls, 3);
  assert.equal(run.outcome, "answered");
  assert.equal(run.calls[2]?.presentation, "model");
  assert.match(JSON.stringify(run.calls[2]?.reply), /Shortfall ₹8,999\.99/);
});

test("synthetic probe stops at provider failure without retaining error body or retrying", async () => {
  const run = await savingsRun(randomUUID(), async () =>
    Response.json({ message: "excluded" }, { status: 429 }),
  );
  assert.equal(run.calls.length, 1);
  assert.equal(run.calls[0]?.errorCode, "RATE_LIMITED");
  assert.doesNotMatch(JSON.stringify(run), /excluded/);
});

test("withhold an echoed credential even in visible content", async () => {
  const secret = randomUUID();
  const run = await savingsRun(secret, async () =>
    Response.json({
      choices: [
        {
          finish_reason: "stop",
          message: { role: "assistant", content: secret },
        },
      ],
    }),
  );
  assert.equal(run.outcome, "response_withheld");
  assert.ok(!JSON.stringify(run).includes(secret));
});

test("rejected completions keep only diagnostic fields even on truncation", async () => {
  const run = await savingsRun(randomUUID(), async () =>
    Response.json({
      choices: [
        {
          finish_reason: "length",
          message: {
            role: "assistant",
            content: "excluded",
            reasoning_content: "excluded",
            tool_calls: [
              { function: { name: "propose_savings", arguments: "excluded" } },
            ],
          },
        },
      ],
      usage: { prompt_tokens: 1500, completion_tokens: 700 },
    }),
  );
  const call = run.calls[0]!;
  assert.equal(call.gatewayStatus, 502);
  assert.equal(call.usage?.completion_tokens, 700);
  assert.deepEqual(call.providerSummary, {
    finishReason: "length",
    choiceCount: 1,
    contentLength: 8,
    toolCount: 1,
    firstTool: {
      name: "propose_savings",
      argumentType: "string",
      validArguments: false,
    },
  });
  assert.doesNotMatch(JSON.stringify(run), /excluded|reasoning_content/);
});

test("reject a different target before running any calculation", async () => {
  let invoked = false;
  const replies = [
    tool("get_category_breakdown"),
    tool("propose_savings", { targetPaise: 10000, cuts: [] }),
  ];
  const run = await savingsRun(
    randomUUID(),
    async () => replies.shift()!,
    () => {
      invoked = true;
      throw Error();
    },
  );
  assert.equal(run.outcome, "unexpected_tool_or_target");
  assert.equal(invoked, false);
});
