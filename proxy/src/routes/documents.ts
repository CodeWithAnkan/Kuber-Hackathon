import type { RequestHandler } from "express";
import multer from "multer";
import { createHash, randomUUID } from "node:crypto";
import type { Config } from "../config.js";
import { GatewayError } from "../errors.js";
import { upstreamFor } from "../sarvam.js";
import {
  documentImageLimit,
  prepareDocumentImage,
  readDocumentJob,
  readDocumentDraft,
} from "../services/document-extraction.js";

const ttl = 600;
const hash = (s: string) => createHash("sha256").update(s).digest("hex");

// Redis holds only the provider job ID. The key binds the public handle to
// the stable installation subject, independent of expiring session tokens.
export function documentRoutes(
  store: Config["quota"],
  send: typeof fetch = fetch,
  now: () => number = Date.now,
) {
  const memory = new Map<string, { until: number; id: string }>();
  async function lookup(subject: string, handle: string, id?: string) {
    if (!/^[a-f0-9-]{36}$/.test(handle)) throw new GatewayError("FORBIDDEN");
    const key = "kuber:document:" + hash(subject + ":" + handle);
    if (!store) {
      // createApp permits quota-less upstream calls only with injected test providers.
      for (const [k, v] of memory) if (v.until <= now()) memory.delete(k);
      if (id) memory.set(key, { id, until: now() + ttl * 1000 });
      return memory.get(key)?.id;
    }
    try {
      const response = await send(store.url, {
        method: "POST",
        redirect: "error",
        signal: AbortSignal.timeout(3000),
        headers: {
          authorization: "Bearer " + store.token,
          "content-type": "application/json",
        },
        body: JSON.stringify(id ? ["SET", key, id, "EX", ttl] : ["GET", key]),
      });
      if (!response.ok) throw Error();
      const { result, error } = (await response.json()) as {
        result: unknown;
        error?: unknown;
      };
      if (error || (id && result !== "OK")) throw Error();
      if (result === null) return;
      if (typeof result !== "string" || !/^[a-zA-Z0-9_-]{1,128}$/.test(result))
        throw Error();
      return result;
    } catch {
      throw new GatewayError("UNAVAILABLE");
    }
  }

  const upload = multer({
    storage: multer.memoryStorage(),
    limits: {
      files: 1,
      fileSize: documentImageLimit,
      fields: 1,
      fieldSize: 16,
      parts: 3,
    },
  }).single("file");
  const submit: RequestHandler = async (req, res) => {
    if (!req.file || req.body?.consent !== "true")
      throw new GatewayError("VALIDATION");
    const { body, digest } = prepareDocumentImage(
      req.file.buffer,
      req.file.mimetype,
    );
    const subject = res.locals.installation;
    body.set(
      "requestKey",
      hash(subject + ":" + digest + ":" + Math.floor(now() / 600000)),
    );
    const job = readDocumentJob(await upstreamFor(res)(body));
    if (job.status === "failed" || job.status === "rejected")
      throw new GatewayError("UPSTREAM_BAD_RESPONSE");
    const handle = randomUUID();
    await lookup(subject, handle, job.providerJobId);
    res.json({ jobId: handle, expiresIn: ttl });
  };
  function readPart(part: "status" | "results"): RequestHandler {
    return async (req, res) => {
      const id = await lookup(res.locals.installation, String(req.params.id));
      if (!id) throw new GatewayError("FORBIDDEN");
      const response = await upstreamFor(res)({ job: id, part });
      if (part === "status") {
        res.json({ status: readDocumentJob(response, id).status });
      } else {
        res.json(readDocumentDraft(response, id));
      }
    };
  }
  return {
    upload,
    submit,
    read: readPart("status"),
    results: readPart("results"),
  };
}
