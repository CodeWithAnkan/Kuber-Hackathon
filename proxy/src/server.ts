import { documentRoutes } from "./routes/documents.js";
import { deepAnalysis } from "./routes/deep-analysis.js";
import { translate } from "./routes/translate.js";
import express, { type RequestHandler } from "express";
import { randomUUID } from "node:crypto";
import { pathToFileURL } from "node:url";
import { Sessions } from "./auth.js";
import { checkQuotaStore, durableCharge } from "./quota.js";
import { Limits } from "./limits.js";
import { GatewayError, handleError } from "./errors.js";
import { readConfig, type Config, type Operation } from "./config.js";
import { sessionRoutes } from "./routes/session.js";
import { bindUpstream } from "./sarvam.js";
import { chatRoute } from "./routes/chat.js";
import { assessRoute, insightChat } from "./routes/insights.js";
import { upload } from "./audio.js";
import { transcribe } from "./routes/transcribe.js";
import { dictate } from "./routes/dictate.js";

import { speak } from "./routes/speak.js";
import { coachRoute } from "./routes/coach.js";

export function createApp(
  config: Config,
  options: {
    now?: () => number;
    speak?: RequestHandler;
    send?: typeof fetch;
    quotaSend?: typeof fetch;
    deadlineMs?: number;
  } = {},
) {
  const now = options.now ?? Date.now;
  const sessions = new Sessions(now);
  const limits = new Limits(
    config.daily,
    now,
    config.quota
      ? durableCharge(config.quota, options.quotaSend)
      : options.send
        ? undefined
        : () => {
            throw new GatewayError("UNAVAILABLE");
          },
    config.deviceLimit,
    config.globalLimit,
  );
  const app = express();
  app.disable("x-powered-by");
  app.use((_req, res, next) => {
    const requestId = randomUUID();
    res.locals.requestId = requestId;
    res.set({ "Cache-Control": "no-store", "X-Request-ID": requestId });
    next();
  });
  app.get("/healthz", (_req, res) => {
    res.json({ status: "ok" });
  });
  app.use("/api/v1", sessionRoutes(sessions, limits));
  function protect(op: Operation): RequestHandler {
    return async (req, res, next) => {
      const { subject: id } = await sessions.verify(
        req.get("authorization"),
        op,
      );
      if (res.destroyed) return;
      const release = limits.enter(id, op);
      res.once("close", release);
      if (op === "chat")
        res.locals.chatDeadline = (turnId: string) =>
          limits.chatDeadline(id, turnId);
      res.locals.installation = id;
      res.locals.sarvam = bindUpstream(
        config,
        limits,
        id,
        op,
        res,
        options.send,
        options.deadlineMs,
      );
      next();
    };
  }
  const json = express.json({ limit: "16kb", inflate: false });
  app.post("/api/v1/coach", protect("coach"), json, coachRoute(config.coach));
  app.post(
    "/api/v1/insights/assess",
    protect("assess"),
    json,
    assessRoute(now),
  );
  for (const mode of ["intent", "discuss"] as const)
    app.post(
      "/api/v1/insights/" + mode,
      protect("chat"),
      json,
      insightChat(now, mode),
    );
  const docs = documentRoutes(config.quota, options.quotaSend, now);
  app.post("/api/v1/documents", protect("documents"), docs.upload, docs.submit);
  app.get("/api/v1/documents/:id", protect("documentRead"), docs.read);
  app.get(
    "/api/v1/documents/:id/results",
    protect("documentRead"),
    docs.results,
  );
  app.post(
    "/api/v1/insights/deep-analysis",
    protect("analysis"),
    json,
    deepAnalysis(now),
  );
  app.post("/api/v1/translate", protect("translate"), json, translate);
  app.post("/api/v1/chat", protect("chat"), json, chatRoute(now));
  app.post("/api/v1/transcribe", protect("transcribe"), upload, transcribe);
  app.post("/api/v1/dictate", protect("dictate"), upload, dictate);
  app.post("/api/v1/speak", protect("speak"), json, options.speak ?? speak);
  app.use(() => {
    throw new GatewayError("VALIDATION");
  });
  app.use(handleError);
  return app;
}

if (
  process.argv[1] &&
  import.meta.url === pathToFileURL(process.argv[1]).href
) {
  const config = readConfig();
  if (config.quota && process.env.RENDER === "true") {
    const status = await checkQuotaStore(durableCharge(config.quota));
    console.info(
      "Quota check",
      status,
      JSON.stringify({
        device: config.deviceLimit,
        global: config.globalLimit,
        ...config.daily,
      }),
    );
  }
  // Terminate HTTPS at the trusted local reverse proxy.
  const host = process.env.RENDER === "true" ? "0.0.0.0" : "127.0.0.1";

  const server = createApp(config).listen(config.port, host);
  server.requestTimeout = 30000;
  server.headersTimeout = 10000;
}
