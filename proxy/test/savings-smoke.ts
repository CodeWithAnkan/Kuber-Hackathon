// Explicitly invoked synthetic smoke only. Never register this in the server.
import { spawnSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { mkdirSync, renameSync, rmSync, writeFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { pathToFileURL } from "node:url";
import request from "supertest";
import { z } from "zod";
import { createApp } from "../src/server.js";
import { dateInIndia, names, validateArgs } from "../src/tools.js";
import type { chatRequest, parseReply } from "../src/schemas.js";
import { readConfig, type Config } from "../src/config.js";
import { fixture } from "./fixture.js";

const question =
  "I spent ₹32,400 last month. I want to reduce my monthly spending by ₹10,000. How can I achieve that? Use get_category_breakdown, then propose_savings. Show the baseline, cuts, projected spending and shortfall in rupees using digits.";
const eligiblePaise = {
  dining: 650000,
  shopping: 800000,
  subscription: 250000,
  entertainment: 400000,
};
const categories = Object.entries({ ...eligiblePaise, other: 1140000 }).map(
  ([category, spentPaise]) => ({ category, spentPaise }),
);
const baselinePaise = categories.reduce((sum, c) => sum + c.spentPaise, 0);
const targetPaise = 1000000;
const endpoint = "https://api.sarvam.ai/v2/chat/completions";

export function calculate(cuts: unknown) {
  const result = spawnSync(
    process.env.DART_EXE || "dart",
    ["test/assistant/savings_probe.dart"],
    {
      cwd: "../mobile",
      encoding: "utf8",
      timeout: 15000,
      windowsHide: true,
      env: {
        PATH: process.env.PATH,
        SystemRoot: process.env.SystemRoot,
        TEMP: process.env.TEMP,
        HOME: process.env.HOME,
        USERPROFILE: process.env.USERPROFILE,
      },
      input: JSON.stringify({
        baselinePaise,
        targetPaise,
        eligiblePaise,
        cuts,
      }),
    },
  );
  if (result.status !== 0) throw Error("Local projection unavailable");
  return JSON.parse(result.stdout) as {
    projectedSpendPaise: number;
    shortfallPaise: number;
    potentialReductionPaise: number;
  };
}

type Reply = ReturnType<typeof parseReply>;
const usage = z.object({
  prompt_tokens: z.int().nonnegative(),
  completion_tokens: z.int().nonnegative(),
  total_tokens: z.int().nonnegative().optional(),
});
const requestSettings = z.object({
  model: z.literal("sarvam-105b"),
  reasoning_effort: z.enum(["none", "low", "medium", "high"]),
  tool_choice: z.enum(["auto", "none"]),
  parallel_tool_calls: z.boolean(),
  temperature: z.number(),
  max_tokens: z.int().positive(),
  stream: z.literal(false),
});

type Exchange = {
  presentation?: "model" | "corrected";
  request?: z.infer<typeof requestSettings> & { priorExchanges: number };
  reply?:
    | { finishReason: "stop"; text: string }
    | {
        finishReason: "tool_calls";
        name: string;
        arguments: ReturnType<typeof validateArgs>;
      };
  toolResult?: unknown;
  providerStatus?: number;
  gatewayStatus?: number;
  errorCode?: string;
  usage?: z.infer<typeof usage>;
  providerSummary?: unknown;
};

// Inspect only bytes consumed by the gateway. Never keep rejected content,
// arbitrary arguments, identifiers, error bodies or hidden reasoning.
function inspectCompletion(
  response: Response,
  call: Exchange,
  today: string,
  observeText: (text: string) => void,
) {
  if (!response.ok || !response.body) return response;
  const chunks: Uint8Array[] = [];
  let size = 0;
  const tap = new TransformStream<Uint8Array, Uint8Array>({
    transform(chunk, controller) {
      size += chunk.length;
      if (size <= 128 * 1024) chunks.push(chunk);
      controller.enqueue(chunk);
    },
    flush() {
      if (size > 128 * 1024) return;
      try {
        const body = JSON.parse(Buffer.concat(chunks).toString("utf8"));
        const parsed = usage.safeParse(body.usage);
        if (parsed.success) call.usage = parsed.data;
        const choice = body.choices?.[0];
        const content = choice?.message?.content;
        const tools = choice?.message?.tool_calls;
        const fn = tools?.[0]?.function;
        const finish = choice?.finish_reason;
        if (finish === "stop" && typeof content === "string")
          observeText(content);
        let validArguments = false;
        if (fn) {
          try {
            validateArgs(fn.name, fn.arguments, today);
            validArguments = true;
          } catch {}
        }
        call.providerSummary = {
          finishReason: [
            "length",
            "stop",
            "tool_calls",
            "content_filter",
          ].includes(finish)
            ? finish
            : "unknown",
          choiceCount: Array.isArray(body.choices) ? body.choices.length : 0,
          contentLength: typeof content === "string" ? content.length : null,
          toolCount: Array.isArray(tools) ? tools.length : 0,
          firstTool: fn
            ? {
                name: names.includes(fn.name) ? fn.name : "unknown",
                argumentType: typeof fn.arguments,
                validArguments,
              }
            : undefined,
        };
      } catch {
        call.providerSummary = { unreadable: true };
      }
    },
  });
  return new Response(response.body.pipeThrough(tap), {
    status: response.status,
    headers: response.headers,
  });
}

export async function savingsRun(
  apiKey: string,
  send: typeof fetch,
  project = calculate,
  live?: Config,
) {
  const { config, login, deviceSecret } = fixture();
  if (send === fetch && !live?.quota) throw Error();
  const limits = live ?? config;
  const startedAt = new Date().toISOString();
  const today = dateInIndia(Date.parse(startedAt));
  const endExclusive = today.slice(0, 7) + "-01";
  const month = new Date(Date.parse(endExclusive) - 1)
    .toISOString()
    .slice(0, 7);
  const aggregate = {
    ok: true,
    scope: "personal",
    currency: "INR",
    period: { start: month + "-01", endExclusive, asOf: today },
  };
  const calls: Exchange[] = [];
  let providerText: string | undefined;
  const app = createApp(
    {
      ...limits,
      apiKey,
      daily: {
        coach: 0,
        documents: 0,
        documentRead: 0,
        analysis: 0,
        assess: 0,
        dictate: 0,
        chat: Math.min(4, limits.daily.chat),
        transcribe: 0,
        speak: 0,
        translate: 0,
      },
    },
    {
      send: async (url, init) => {
        if (url !== endpoint || typeof init?.body !== "string") throw Error();
        const call = calls.at(-1)!;
        call.request = {
          ...requestSettings.parse(JSON.parse(init.body)),
          priorExchanges: calls.length - 1,
        };
        const response = await send(url, init);
        call.providerStatus = response.status;
        return inspectCompletion(response, call, today, (text) => {
          providerText = text;
        });
      },
    },
  );
  const token = await login(app);
  const messages: z.infer<typeof chatRequest>["messages"] = [
    { role: "user", content: question },
  ];
  let breakdown = false;
  let projection: ReturnType<typeof calculate> | undefined;
  let outcome = "incomplete";
  for (let round = 0; round < 4; round++) {
    const call: Exchange = {};
    calls.push(call);
    const res = await request(app)
      .post("/api/v1/chat")
      .set("Authorization", token)
      .send({ turnId: "synthetic-savings", language: "en-IN", messages });
    call.gatewayStatus = res.status;
    if (res.status !== 200) {
      call.errorCode = res.body.error?.code;
      outcome = "gateway_error";
      break;
    }
    const { assistantMessage }: Reply = res.body;
    const visible = JSON.stringify(assistantMessage);
    if (
      [apiKey, deviceSecret, token.slice(7)].some((secret) =>
        visible.includes(secret),
      ) ||
      /api-subscription-key|bearer\s|sk[_-][a-z0-9_-]{12,}|<\/?(?:think|reasoning)>/i.test(
        visible,
      )
    ) {
      outcome = "response_withheld";
      break;
    }

    const tool = assistantMessage.tool_calls?.[0];
    if (!tool) {
      if (assistantMessage.content) {
        call.presentation =
          providerText === assistantMessage.content ? "model" : "corrected";
        call.reply = { finishReason: "stop", text: assistantMessage.content };
      }
      outcome = projection ? "answered" : "missing_projection";
      break;
    }
    const args = JSON.parse(tool.function.arguments);
    if (args.month !== month) {
      outcome = "unexpected_period";
      break;
    }
    let toolResult;
    if (tool.function.name === "get_category_breakdown") {
      breakdown = true;
      toolResult = { ...aggregate, spentPaise: baselinePaise, categories };
    } else if (tool.function.name === "get_month_summary") {
      toolResult = {
        ...aggregate,
        spentPaise: baselinePaise,
        budgetPaise: null,
        remainingPaise: null,
        outstandingPaise: 0,
      };
    } else if (
      tool.function.name === "propose_savings" &&
      breakdown &&
      args.targetPaise === targetPaise
    ) {
      try {
        projection = project(args.cuts);
      } catch {
        outcome = "projection_rejected";
        break;
      }
      toolResult = { ...aggregate, ...projection };
    } else {
      outcome = "unexpected_tool_or_target";
      break;
    }
    call.reply = {
      finishReason: "tool_calls",
      name: tool.function.name,
      arguments: validateArgs(
        tool.function.name,
        tool.function.arguments,
        today,
      ),
    };
    call.toolResult = toolResult;
    messages.push(assistantMessage, {
      role: "tool",
      tool_call_id: tool.id,
      content: JSON.stringify(toolResult),
    });
  }
  return { startedAt, endpoint, question, outcome, calls };
}

export function writeReport(
  run: Awaited<ReturnType<typeof savingsRun>>,
  path = resolve("build/live-test-report.json"),
) {
  mkdirSync(dirname(path), { recursive: true });
  const temporary = path + "." + randomUUID() + ".tmp";
  try {
    writeFileSync(temporary, JSON.stringify(run, null, 2) + "\n", {
      flag: "wx",
      mode: 0o600,
    });
    renameSync(temporary, path);
  } finally {
    rmSync(temporary, { force: true });
  }
  return path;
}

async function main() {
  if (process.argv[2] !== "--live-synthetic" || process.env.RENDER !== "true")
    throw Error();
  const config = readConfig();
  // Fail before any paid call if the SDK or local calculator is unavailable.
  calculate([]);
  const run = await savingsRun(config.apiKey, fetch, calculate, config);
  const reportPath = writeReport(run);
  console.log(run.outcome, run.calls.at(-1)?.presentation, reportPath);
  if (run.outcome !== "answered") process.exitCode = 1;
}
if (
  process.argv[1] &&
  import.meta.url === pathToFileURL(process.argv[1]).href
) {
  main().catch(() => {
    console.error(
      "Smoke test could not complete. Check the explicit flag, environment, Dart SDK and report directory.",
    );
    process.exitCode = 1;
  });
}
