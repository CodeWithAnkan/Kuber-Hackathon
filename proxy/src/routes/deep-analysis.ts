import type { RequestHandler } from "express";
import { z } from "zod";
import { discretionary } from "../tools.js";
import { upstreamFor } from "../sarvam.js";
import { GatewayError } from "../errors.js";
import { readStrategyCandidates } from "../services/strategy-candidates.js";

const amount = z.int().positive().max(999999999999);
const categories = z.partialRecord(z.enum(discretionary), amount);
const review = z.strictObject({
  schemaVersion: z.literal(1),
  consent: z.literal(true),
  currency: z.literal("INR"),
  generatedAt: z.iso.datetime(),
  monthlyTargetPaise: amount,
  eligiblePaise: categories,
  priorPaise: categories.optional(),
  monthlyCommitmentsPaise: amount.optional(),
});
export function deepAnalysis(now: () => number): RequestHandler {
  return async (req, res) => {
    const {
      generatedAt,
      monthlyTargetPaise,
      eligiblePaise,
      priorPaise,
      monthlyCommitmentsPaise,
    } = review.parse(req.body);
    const age = now() - Date.parse(generatedAt);
    const eligible = new Map<string, number>(Object.entries(eligiblePaise));
    if (
      age < -30000 ||
      age >= 120000 ||
      [...eligible.values()].reduce((n, x) => n + Math.floor(x / 5), 0) < 2
    )
      throw new GatewayError("VALIDATION");
    const item = {
      type: "object",
      additionalProperties: false,
      required: ["category", "monthlyReductionPaise"],
      properties: {
        category: { type: "string", enum: [...eligible.keys()] },
        monthlyReductionPaise: { type: "integer", minimum: 1 },
      },
    };
    const candidate = {
      type: "object",
      additionalProperties: false,
      required: ["schemaVersion", "categoryReductions"],
      properties: {
        schemaVersion: { type: "integer", enum: [1] },
        categoryReductions: {
          type: "array",
          minItems: 1,
          maxItems: 4,
          items: item,
        },
      },
    };
    const schema = {
      type: "array",
      items: candidate,
      minItems: 2,
      maxItems: 2,
    };
    const answer = await upstreamFor(res)({
      messages: [
        {
          role: "system",
          content:
            "Propose two savings alternatives in INR paise, one modest and one stronger with different totals. Use each eligible category once per alternative at most. Each cut is positive and at most one fifth of last completed month's eligiblePaise for that category. Prior month figures are context only. Prefer increasing discretionary categories. Preserve recurring commitments. Aim toward monthlyTargetPaise without exceeding category caps. Missing figures are unknown.",
        },
        {
          role: "user",
          content: JSON.stringify({
            monthlyTargetPaise,
            eligiblePaise,
            priorPaise,
            monthlyCommitmentsPaise,
          }),
        },
      ],
      max_tokens: 2048,
      reasoning_effort: "low",
      response_format: {
        type: "json_schema",
        json_schema: { name: "monthly_options", strict: true, schema },
      },
    });
    res.json({ strategies: readStrategyCandidates(answer, eligible) });
  };
}
