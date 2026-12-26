import { GatewayError } from "./errors.js";
import type { Config } from "./config.js";

// One synthetic reservation per UTC day. Use the same Redis operation as
// real requests, with a separate key and no provider calls or user data.
export async function checkQuotaStore(
  charge: ReturnType<typeof durableCharge>,
  now = Date.now(),
) {
  const keys = ["kuber:check:daily:" + Math.floor(now / 86400000)];
  for (let attempt = 0; attempt < 2; attempt++) {
    try {
      await charge(keys, [1]);
    } catch (error) {
      if (error instanceof GatewayError && error.code === "QUOTA_EXHAUSTED")
        return attempt === 0 ? "retained" : "created-and-limited";
      throw error;
    }
  }
  throw new GatewayError("UNAVAILABLE");
}

// Check all caps before charging any. One UTC bucket per installation, service
// and operation. A rejected device must never consume someone else's quota.
const reserve = `
for i,key in ipairs(KEYS) do
  local current = tonumber(redis.call('GET',key) or '0')
  if current >= tonumber(ARGV[i]) then return 0 end
end
for _,key in ipairs(KEYS) do
  redis.call('INCR',key)
  redis.call('EXPIRE',key,172800)
end
return 1`;

export function durableCharge(
  store: NonNullable<Config["quota"]>,
  send: typeof fetch = fetch,
) {
  return async (keys: string[], caps: number[]) => {
    try {
      const response = await send(store.url, {
        method: "POST",
        redirect: "error",
        signal: AbortSignal.timeout(3000),
        headers: {
          authorization: "Bearer " + store.token,
          "content-type": "application/json",
        },
        body: JSON.stringify(["EVAL", reserve, keys.length, ...keys, ...caps]),
      });
      if (!response.ok) throw Error();
      const data = (await response.json()) as {
        error?: unknown;
        result?: unknown;
      };
      if (data.error || (data.result !== 0 && data.result !== 1)) throw Error();
      if (data.result === 0) throw new GatewayError("QUOTA_EXHAUSTED");
    } catch (error) {
      if (error instanceof GatewayError) throw error;
      throw new GatewayError("UNAVAILABLE");
    }
  };
}
