import test from "node:test";
import assert from "node:assert/strict";
import {
  mkdtempSync,
  readFileSync,
  writeFileSync,
  unlinkSync,
  rmdirSync,
} from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { randomUUID } from "node:crypto";
import { savingsRun, historyWriter } from "./savings-smoke.js";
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

test("synthetic history retains the visible tool loop and omits private fields", async (t) => {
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
    async () => replies.shift()!,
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
  for (const call of run.calls) {
    assert.match(JSON.stringify(call.request), /"reasoning_effort":"none"/);
  }
  assert.equal(
    run.calls[2]?.response?.assistantMessage.content,
    "₹6,000 short",
  );
  assert.equal(run.calls[0]?.usage?.prompt_tokens, 56);
  assert.match(JSON.stringify(run.calls[2]?.request), /shortfallPaise/);
  const dir = mkdtempSync(join(tmpdir(), "kuber-smoke-"));
  const file = join(dir, "history.json");
  t.after(() => {
    unlinkSync(file);
    rmdirSync(dir);
  });
  writeFileSync(file, JSON.stringify({ format: 1, runs: ["old"] }));
  const append = historyWriter(file);
  append(run);
  assert.throws(() => append(run));
  const stored = readFileSync(file, "utf8");
  assert.equal(JSON.parse(stored).runs[0], "old");
  assert.equal(JSON.parse(stored).runs.length, 2);
  assert.ok(!stored.includes(secret));
  assert.doesNotMatch(
    stored,
    /excluded|reasoning_content|api-subscription-key|Bearer |accessToken/,
  );
});

test("synthetic recorder stops at provider failure without retaining error body or retrying", async () => {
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
