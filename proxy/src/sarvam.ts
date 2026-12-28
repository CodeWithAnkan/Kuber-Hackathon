import type { Response as ExpressResponse } from "express";
import { models, type Config, type Operation } from "./config.js";
import type { Limits } from "./limits.js";
import { GatewayError } from "./errors.js";

const paths: Record<Exclude<Operation, "coach">, string> = {
  documents: "/doc-ai/v1/job/extract",
  documentRead: "/doc-ai/v1/job/",
  analysis: "/v2/chat/completions",
  assess: "/v2/systemone",
  dictate: "/v2/dictate",
  translate: "/translate",
  chat: "/v2/chat/completions",
  transcribe: "/speech-to-text",
  speak: "/text-to-speech",
};
export type Upstream = (
  payload: Record<string, unknown> | FormData,
  remainingMs?: number,
) => Promise<unknown>;
export function upstreamFor(res: ExpressResponse): Upstream {
  return res.locals.sarvam;
}

async function readJson(response: Response, cap: number) {
  const reader = response.body?.getReader();
  if (!reader) throw new GatewayError("UPSTREAM_BAD_RESPONSE");
  const chunks: Uint8Array[] = [];
  let size = 0;
  try {
    if (
      !response.headers
        .get("content-type")
        ?.toLowerCase()
        .startsWith("application/json") ||
      Number(response.headers.get("content-length")) > cap
    )
      throw new Error();
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      size += value.length;
      if (size > cap) throw new Error();
      chunks.push(value);
    }
    return JSON.parse(
      new TextDecoder("utf-8", { fatal: true }).decode(Buffer.concat(chunks)),
    ) as unknown;
  } catch {
    void reader.cancel().catch(() => {});
    throw new GatewayError("UPSTREAM_BAD_RESPONSE");
  }
}

// Bind one call to the authenticated route. Consumers cannot choose an origin or model.
export function bindUpstream(
  config: Config,
  limits: Limits,
  subject: string,
  operation: Operation,
  res: ExpressResponse,
  send: typeof fetch = fetch,
  deadline = operation === "chat"
    ? 30000
    : operation === "translate"
      ? 8000
      : 20000,
): Upstream {
  let used = false;
  return async (payload, remainingMs = deadline) => {
    if (used || res.destroyed) throw new GatewayError("UNAVAILABLE");
    used = true;
    const headers = new Headers();
    let body: string | FormData | undefined;
    let url: string;
    if (operation === "coach") {
      if (!config.coach) throw new GatewayError("UNAVAILABLE");
      // @sarvam/voice-agents-sdk/browser 0.0.42, SocketManager.getSignedUrl.
      const { org_id, workspace_id, app_id, version } = config.coach.config;
      url = `https://apps.sarvam.ai/api/app-runtime/orgs/${org_id}/workspaces/${workspace_id}/apps/${app_id}/url?interaction_type=call&version=${version}`;
      headers.set("X-API-Key", config.coach.key);
    } else {
      headers.set("api-subscription-key", config.apiKey);
      let path = paths[operation];
      if (operation === "documentRead") {
        if (
          payload instanceof FormData ||
          typeof payload.job !== "string" ||
          !/^[a-zA-Z0-9_-]{1,128}$/.test(payload.job) ||
          (payload.part !== "status" && payload.part !== "results")
        )
          throw new GatewayError("VALIDATION");
        path += payload.job + "/" + payload.part;
      } else if (operation === "documents") {
        if (!(payload instanceof FormData)) throw new GatewayError("VALIDATION");
        const key = payload.get("requestKey");
        if (typeof key !== "string" || !/^[a-f0-9]{64}$/.test(key))
          throw new GatewayError("VALIDATION");
        headers.set("Idempotency-Key", key);
        payload.delete("requestKey");
        body = payload;
      } else if (payload instanceof FormData) {
        payload.set("model", models[operation]);
        body = payload;
      } else {
        headers.set("content-type", "application/json");
        body = JSON.stringify({
          ...payload,
          model:
            operation === "analysis" ? config.analysisModel : models[operation],
        });
      }
      url = "https://api.sarvam.ai" + path;
    }
    const abort = new AbortController();
    const cancel = () => abort.abort();
    res.once("close", cancel);
    const timer = setTimeout(cancel, Math.min(remainingMs, deadline));
    try {
      await limits.charge(operation, subject);
      if (abort.signal.aborted || res.destroyed)
        throw new GatewayError("UNAVAILABLE");
      const response = await send(url, {
        method: operation === "coach" || operation === "documentRead" ? "GET" : "POST",
        headers,
        body,
        redirect: "error",
        signal: abort.signal,
      });
      if (!response.ok) {
        void response.body?.cancel().catch(() => {});
        if (response.status === 401 || response.status === 403)
          throw new GatewayError("UNAVAILABLE");
        if (response.status === 429) {
          const after = response.headers.get("retry-after") ?? "";
          const seconds = /^\d+$/.test(after)
            ? Number(after)
            : Math.ceil((Date.parse(after) - Date.now()) / 1000);
          throw new GatewayError(
            "RATE_LIMITED",
            Number.isSafeInteger(seconds) && seconds > 0 ? seconds : 60,
          );
        }
        if (response.status === 402) throw new GatewayError("QUOTA_EXHAUSTED");
        if (response.status === 504 || response.status === 408)
          throw new GatewayError("TIMEOUT");
        throw new GatewayError(
          response.status >= 500 ? "UNAVAILABLE" : "UPSTREAM_BAD_RESPONSE",
        );
      }
      return await readJson(
        response,
        operation === "speak" ? 8 * 1024 * 1024 : 128 * 1024,
      );
    } catch (err) {
      if (abort.signal.aborted) throw new GatewayError("TIMEOUT");
      if (err instanceof GatewayError) throw err;
      throw new GatewayError("UNAVAILABLE");
    } finally {
      clearTimeout(timer);
      res.off("close", cancel);
    }
  };
}
