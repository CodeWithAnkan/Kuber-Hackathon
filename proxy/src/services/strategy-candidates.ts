import { z } from "zod";
import { GatewayError } from "../errors.js";

// Keep each candidate compatible with Flutter StrategyCandidate.fromJson.
const candidate = z.strictObject({
  schemaVersion: z.literal(1),
  categoryReductions: z
    .array(
      z.strictObject({
        category: z.string().min(1).max(32),
        monthlyReductionPaise: z.int().positive(),
      }),
    )
    .min(1)
    .max(4),
});
const pair = z.tuple([candidate, candidate]);
const completion = z.object({
  choices: z.tuple([
    z.object({
      finish_reason: z.literal("stop"),
      message: z.object({ content: z.string().max(4096) }),
    }),
  ]),
});

export function readStrategyCandidates(
  response: unknown,
  eligiblePaise: ReadonlyMap<string, number>,
) {
  const result = completion.safeParse(response);
  if (!result.success) throw new GatewayError("UPSTREAM_BAD_RESPONSE");
  let json: unknown;
  try {
    json = JSON.parse(result.data.choices[0].message.content);
  } catch {
    throw new GatewayError("UPSTREAM_BAD_RESPONSE");
  }
  const strategies = pair.safeParse(json);
  if (!strategies.success) throw new GatewayError("UPSTREAM_BAD_RESPONSE");
  const totals = strategies.data.map(({ categoryReductions }) => {
    const used = new Set<string>();
    let total = 0;
    for (const { category, monthlyReductionPaise } of categoryReductions) {
      const available = eligiblePaise.get(category);
      if (
        available === undefined ||
        !Number.isSafeInteger(available) ||
        used.has(category) ||
        monthlyReductionPaise > Math.floor(available / 5)
      )
        throw new GatewayError("UPSTREAM_BAD_RESPONSE");
      used.add(category);
      total += monthlyReductionPaise;
      if (!Number.isSafeInteger(total))
        throw new GatewayError("UPSTREAM_BAD_RESPONSE");
    }
    return total;
  });
  if (totals[0] === totals[1]) throw new GatewayError("UPSTREAM_BAD_RESPONSE");
  return strategies.data;
}
