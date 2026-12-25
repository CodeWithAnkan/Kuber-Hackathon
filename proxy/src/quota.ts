import { GatewayError } from "./errors.js";
import type { Config, Operation } from "./config.js";

// Only the UTC day, operation and aggregate attempt count leave this process.
// Reserve before dispatch. An ambiguous timeout may cost a slot, never a retry.
export function durableCharge(
  store: NonNullable<Config["quota"]>,
  send: typeof fetch = fetch,
) {
  return async (op: Operation, day: number, max: number) => {
    const key = "kuber:demo:daily:" + day + ":" + op;
    try {
      const r = await send(store.url + "/multi-exec", {
        method: "POST",
        redirect: "error",
        headers: {
          authorization: "Bearer " + store.token,
          "content-type": "application/json",
        },
        body: JSON.stringify([
          ["INCR", key],
          ["EXPIRE", key, 172800],
        ]),
        signal: AbortSignal.timeout(3000),
      });
      if (!r.ok) throw new Error();
      const results: unknown = await r.json();
      if (
        !Array.isArray(results) ||
        results.length !== 2 ||
        results[0]?.error ||
        results[1]?.error ||
        !Number.isSafeInteger(results[0]?.result) ||
        results[0].result < 1 ||
        results[1]?.result !== 1
      )
        throw new Error();
      if (results[0].result > max) throw new GatewayError("QUOTA_EXHAUSTED");
    } catch (error) {
      if (error instanceof GatewayError) throw error;
      throw new GatewayError("UNAVAILABLE");
    }
  };
}
