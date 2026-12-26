import { z } from "zod";
import { GatewayError } from "./errors.js";
import {
  names,
  categories,
  discretionary,
  amount,
  validateArgs,
  type ToolName,
} from "./tools.js";

export const language = z.enum([
  "en-IN",
  "hi-IN",
  "bn-IN",
  "ta-IN",
  "te-IN",
  "mr-IN",
  "gu-IN",
  "kn-IN",
  "ml-IN",
  "pa-IN",
  "od-IN",
]);
export type Language = z.infer<typeof language>;
export const speechRequest = z.strictObject({
  text: z.string().trim().min(1).max(1000),
  language,
});
const id = z.string().regex(/^[a-zA-Z0-9_-]{1,128}$/);
const text = z
  .string()
  .min(1)
  .max(16384)
  .regex(/[^\s]/)
  .regex(/^[^\x00-\x08\x0b\x0c\x0e-\x1f\x7f]*$/);
const call = z.strictObject({
  id,
  type: z.literal("function"),
  function: z.strictObject({ name: z.enum(names), arguments: text }),
});
const assistant = z.strictObject({
  role: z.literal("assistant"),
  content: text.nullable(),
  tool_calls: z.array(call).min(1).max(5).optional(),
});
const user = z.strictObject({ role: z.literal("user"), content: text });
const result = z.strictObject({
  role: z.literal("tool"),
  tool_call_id: id,
  content: text,
});
export const chatRequest = z.strictObject({
  turnId: id,
  language,
  messages: z
    .array(z.discriminatedUnion("role", [user, assistant, result]))
    .min(1)
    .max(16),
});
const nonnegative = z.int().nonnegative();
const period = z.strictObject({
  start: z.iso.date(),
  endExclusive: z.iso.date(),
  asOf: z.iso.date(),
});
const totals = {
  spentPaise: nonnegative,
  budgetPaise: nonnegative.nullable(),
  remainingPaise: z.int().nullable(),
};
const category = z.enum(categories);
const personal = {
  ok: z.literal(true),
  scope: z.literal("personal"),
  currency: z.literal("INR"),
};
const aggregate = { ...personal, period };
const results = {
  get_month_summary: z.strictObject({
    ...aggregate,
    ...totals,
    outstandingPaise: nonnegative,
  }),
  get_category_breakdown: z.strictObject({
    ...aggregate,
    spentPaise: nonnegative,
    categories: z
      .array(z.strictObject({ category, spentPaise: nonnegative }))
      .max(categories.length),
  }),
  get_budget_status: z.strictObject({
    ...aggregate,
    ...totals,
    categories: z
      .array(
        z.strictObject({
          category,
          spentPaise: nonnegative,
          limitPaise: nonnegative.nullable(),
          remainingPaise: z.int().nullable(),
        }),
      )
      .max(categories.length),
  }),
  get_outstanding_summary: z.strictObject({
    ...personal,
    asOf: z.iso.date(),
    outstandingPaise: nonnegative,
    count: nonnegative,
    overdueCount: nonnegative,
    dueWithin7DaysPaise: nonnegative,
    undatedCount: nonnegative,
  }),
  get_recurring_summary: z.strictObject({
    ...personal,
    asOf: z.iso.date(),
    monthlyCount: nonnegative,
    monthlyPaise: nonnegative,
    annualCount: nonnegative,
    annualPaise: nonnegative,
  }),
  compare_months: z.strictObject({
    ...personal,
    current: period,
    previous: period,
    currentPaise: nonnegative,
    previousPaise: nonnegative,
    changeBasisPoints: z.int().nullable(),
  }),
  propose_expenses: z.strictObject({ status: z.literal("draft_ready") }),
  propose_savings: z.strictObject({
    ...aggregate,
    baselinePaise: z.int().positive(),
    targetPaise: amount,
    potentialReductionPaise: nonnegative,
    projectedSpendPaise: nonnegative,
    shortfallPaise: nonnegative,
    feasible: z.boolean(),
    cuts: z
      .array(
        z.strictObject({
          category: z.enum(discretionary),
          proposedReductionPaise: nonnegative,
        }),
      )
      .max(4),
  }),
} satisfies Record<ToolName, z.ZodType>;
export type SavingsResult = z.infer<typeof results.propose_savings>;
export type ApprovedResult =
  | z.infer<(typeof results)[Exclude<ToolName, "propose_expenses">]>
  | {
      status: "draft_ready";
      date: string;
      items: { category: z.infer<typeof category>; amountPaise: number }[];
    };

// Reject contradictory snapshots. The device supplies every financial figure.
function checkSavings(
  plan: SavingsResult,
  args: ReturnType<typeof validateArgs>,
  today: string,
) {
  const start = new Date(plan.period.start);
  const end = new Date(plan.period.asOf);
  if (plan.period.start.slice(0, 7) === plan.period.asOf.slice(0, 7))
    end.setUTCDate(end.getUTCDate() + 1);
  else
    end.setTime(Date.UTC(start.getUTCFullYear(), start.getUTCMonth() + 1, 1));
  if (
    !("targetPaise" in args) ||
    args.targetPaise !== plan.targetPaise ||
    plan.period.start !== args.month + "-01" ||
    plan.period.endExclusive !== end.toISOString().slice(0, 10) ||
    plan.period.asOf < plan.period.start ||
    plan.period.asOf > today ||
    new Set(plan.cuts.map((c) => c.category)).size !== plan.cuts.length
  )
    throw Error();
  let remaining = plan.potentialReductionPaise;
  for (const cut of plan.cuts) {
    if (cut.proposedReductionPaise > remaining) throw Error();
    remaining -= cut.proposedReductionPaise;
  }
  if (
    remaining !== 0 ||
    plan.baselinePaise - plan.potentialReductionPaise !==
      plan.projectedSpendPaise ||
    plan.shortfallPaise !==
      Math.max(0, plan.targetPaise - plan.potentialReductionPaise) ||
    plan.feasible !== (plan.shortfallPaise === 0)
  )
    throw Error();
}
const denied = z.strictObject({ status: z.literal("denied") });
type Call = z.infer<typeof call>;
export function checkHistory(
  messages: z.infer<typeof chatRequest>["messages"],
  today: string,
) {
  const ids = new Set<string>();
  const signatures = new Set<string>();
  const pending = new Map<
    string,
    { name: ToolName; args: ReturnType<typeof validateArgs> }
  >();
  const approved = new Map<string, ApprovedResult>();
  let terminalSavings = false;
  let rounds = 0;
  function add(c: Call) {
    const args = validateArgs(c.function.name, c.function.arguments, today);
    const signature = c.function.name + JSON.stringify(args);
    if (ids.has(c.id) || signatures.has(signature)) throw Error();
    ids.add(c.id);
    signatures.add(signature);
    pending.set(c.id, { name: c.function.name, args });
  }
  try {
    let previous = "";
    for (const message of messages) {
      // Only the terminal approved tool result can supply the current recap.
      terminalSavings = false;
      if (message.role === "tool") {
        const request = pending.get(message.tool_call_id);
        if (!request) throw Error();
        const payload = JSON.parse(message.content);
        if (!denied.safeParse(payload).success) {
          const data = results[request.name].parse(payload);
          const args = request.args;
          if ("status" in data) {
            // The device sends status only. Never copy a vendor or item description
            // from the proposed draft into the result.
            if (!("items" in args)) throw Error();
            approved.set(message.tool_call_id, {
              status: data.status,
              date: args.date,
              items: args.items.map(({ category, amountPaise }) => ({
                category,
                amountPaise,
              })),
            });
          } else {
            if ("cuts" in data) {
              checkSavings(data, args, today);
              terminalSavings = true;
            }
            if (
              "period" in data &&
              "month" in args &&
              data.period.start.slice(0, 7) !== args.month
            )
              throw Error();
            if (
              "current" in data &&
              "currentMonth" in args &&
              (data.current.start.slice(0, 7) !== args.currentMonth ||
                data.previous.start.slice(0, 7) !== args.previousMonth)
            )
              throw Error();
            if (
              "categories" in data &&
              new Set(data.categories.map((c) => c.category)).size !==
                data.categories.length
            )
              throw Error();
            approved.set(message.tool_call_id, data);
          }
        }
        pending.delete(message.tool_call_id);
      } else {
        if (pending.size) throw Error();
        if (message.role === "user") {
          if (previous !== "" && previous !== "answer") throw Error();
          if (
            /^\s*(?:select\s+.+\s+from|insert\s+into|delete\s+from|drop\s+table|update\s+\S+\s+set)\b/is.test(
              message.content,
            )
          )
            throw Error();
        } else {
          if (previous !== "user" && previous !== "tool") throw Error();
          if (message.tool_calls) {
            rounds++;
            for (const c of message.tool_calls) add(c);
          } else if (!message.content) throw Error();
        }
      }
      previous =
        message.role === "assistant" && !message.tool_calls
          ? "answer"
          : message.role;
    }
    if (
      pending.size ||
      rounds > 3 ||
      ids.size > 5 ||
      !["user", "tool"].includes(previous)
    )
      throw Error();
  } catch {
    throw new GatewayError("VALIDATION");
  }
  const final =
    terminalSavings || rounds === 3 || ids.size === 5 || messages.length > 14;
  return {
    final,
    approved,
    accept(c: Call) {
      if (final || ids.size >= 5) throw Error();
      add(c);
    },
  };
}

// 105B can send whitespace instead of null alongside a tool call.
// Only normalize provider output. A stop response still requires visible text.
const providerContent = z.union([
  text.nullable(),
  z
    .string()
    .max(16384)
    .regex(/^[ \t\r\n]*$/)
    .transform(() => null),
]);
const completion = z.object({
  choices: z
    .array(
      z.object({
        finish_reason: z.enum(["stop", "tool_calls"]),
        message: z.object({
          role: z.literal("assistant"),
          content: providerContent,
          tool_calls: z.array(call).length(1).nullish(),
        }),
      }),
    )
    .length(1),
});
export function parseReply(
  data: unknown,
  history: ReturnType<typeof checkHistory>,
) {
  try {
    const { message, finish_reason } = completion.parse(data).choices[0]!;
    if (Buffer.byteLength(JSON.stringify(message)) > 16384) throw Error();
    if (message.tool_calls) {
      if (finish_reason !== "tool_calls") throw Error();
      for (const c of message.tool_calls) history.accept(c);
    } else if (finish_reason !== "stop" || !message.content) throw Error();
    return {
      assistantMessage: {
        role: message.role,
        content: message.content,
        ...(message.tool_calls ? { tool_calls: message.tool_calls } : {}),
      },
      finishReason: finish_reason,
    };
  } catch {
    throw new GatewayError("UPSTREAM_BAD_RESPONSE");
  }
}
