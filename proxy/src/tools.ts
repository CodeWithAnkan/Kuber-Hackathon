import { z } from "zod";
export const categories = [
  "groceries",
  "dining",
  "transport",
  "utilities",
  "shopping",
  "housing",
  "entertainment",
  "subscription",
  "health",
  "education",
  "uncategorized",
  "other",
] as const;
export const discretionary = [
  "dining",
  "entertainment",
  "shopping",
  "subscription",
] as const;
const month = z.string().regex(/^\d{4}-(0[1-9]|1[0-2])$/);
const byMonth = z.strictObject({ month });
export const amount = z.int().positive().max(999999999999);
const label = z
  .string()
  .trim()
  .min(1)
  .max(120)
  .regex(/^[^\x00-\x1f\x7f]+$/);
const definitions = {
  get_month_summary: [
    "Personal spending and budget for one calendar month, plus all outstanding bills.",
    byMonth,
  ],
  get_category_breakdown: ["Primary category totals for one month.", byMonth],
  get_budget_status: [
    "Monthly and category budgets and remaining amounts.",
    byMonth,
  ],
  get_outstanding_summary: [
    "Unpaid bills including overdue and upcoming totals.",
    z.strictObject({}),
  ],
  get_recurring_summary: [
    "Active monthly and yearly commitments, separate from spending.",
    z.strictObject({}),
  ],
  compare_months: [
    "Compare two different months using comparable periods.",
    z.strictObject({ currentMonth: month, previousMonth: month }),
  ],
  propose_expenses: [
    "Prepare a draft only. One known date and optional common vendor. Integer paise.",
    z.strictObject({
      date: z.iso.date(),
      vendor: label.optional(),
      items: z
        .array(
          z.strictObject({
            description: label,
            amountPaise: amount,
            category: z.enum(categories),
          }),
        )
        .min(1)
        .max(10),
    }),
  ],
  propose_savings: [
    "Suggest cuts for the last completed month based on approved category totals. Use integer paise.",
    z.strictObject({
      month,
      targetPaise: amount.describe(
        "Requested spending reduction in integer paise. For a request to reduce spending by X rupees, use X times 100. Never subtract X from spending here.",
      ),
      cuts: z
        .array(
          z.strictObject({
            category: z.enum(discretionary),
            proposedReductionPaise: z.int().nonnegative().max(999999999999),
          }),
        )
        .max(4),
    }),
  ],
} as const;
export type ToolName = keyof typeof definitions;
export const names = Object.keys(definitions) as ToolName[];
export const tools = names.map((name) => {
  const [description, schema] = definitions[name];
  const { $schema, ...parameters } = z.toJSONSchema(schema, {
    target: "draft-7",
  });
  return { type: "function", function: { name, description, parameters } };
});
export function dateInIndia(now: number) {
  return new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Kolkata",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(now);
}
export function validateArgs(name: string, raw: string, today: string) {
  if (!Object.hasOwn(definitions, name) || typeof raw !== "string")
    throw Error("Invalid tool");
  const args = definitions[name as ToolName][1].parse(JSON.parse(raw));
  const index = (value: string) =>
    Number(value.slice(0, 4)) * 12 + Number(value.slice(5, 7));
  const age = (value: string) => index(today) - index(value);
  for (const [field, value] of Object.entries(args)) {
    if (
      ["month", "currentMonth", "previousMonth", "date"].includes(field) &&
      typeof value === "string" &&
      (age(value) < 0 || age(value) > 12)
    )
      throw Error("Invalid month");
  }
  if ("date" in args && args.date > today) throw Error("Invalid date");
  if ("currentMonth" in args && args.currentMonth === args.previousMonth)
    throw Error("Duplicate month");
  if (name === "propose_savings") {
    const { month, cuts } = definitions.propose_savings[1].parse(args);
    if (
      age(month) !== 1 ||
      new Set(cuts.map((c) => c.category)).size !== cuts.length
    )
      throw Error("Invalid cuts");
  }
  return args;
}
