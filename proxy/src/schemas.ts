import { z } from "zod";
import { GatewayError } from "./errors.js";
import {
  names,
  categories,
  discretionary,
  validateArgs,
  type ToolName,
} from "./tools.js";

export const language = z.enum(["en-IN", "hi-IN", "bn-IN"]);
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
const results: Record<ToolName, z.ZodType> = {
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
    baselinePaise: nonnegative,
    targetPaise: nonnegative,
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
};
const denied = z.strictObject({ status: z.literal("denied") });
type Call = z.infer<typeof call>;
export function checkHistory(
  messages: z.infer<typeof chatRequest>["messages"],
  today: string,
) {
  const ids = new Set<string>();
  const signatures = new Set<string>();
  const pending = new Map<string, ToolName>();
  let rounds = 0;
  function add(c: Call) {
    const args = validateArgs(c.function.name, c.function.arguments, today);
    const signature = c.function.name + JSON.stringify(args);
    if (ids.has(c.id) || signatures.has(signature)) throw Error();
    ids.add(c.id);
    signatures.add(signature);
    pending.set(c.id, c.function.name);
  }
  try {
    let previous = "";
    for (const message of messages) {
      if (message.role === "tool") {
        const name = pending.get(message.tool_call_id);
        if (!name) throw Error();
        const payload = JSON.parse(message.content);
        if (!denied.safeParse(payload).success) results[name].parse(payload);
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
  const final = rounds === 3 || ids.size === 5 || messages.length > 14;
  return {
    final,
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
