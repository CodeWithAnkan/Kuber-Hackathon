import { createHash } from "node:crypto";
import { z } from "zod";
import { GatewayError } from "../errors.js";

const fields = {
  merchant: "Merchant or biller printed on this document",
  documentDate:
    "Transaction or invoice date. Use ISO YYYY-MM-DD only if unambiguous",
  dueDate: "Explicit payment due date. Use ISO YYYY-MM-DD only if unambiguous",
  total: "Exact printed final total including its decimal precision, as text",
  currency: "Explicit currency code or symbol",
  description: "Short description printed on the document",
  kind: "Classify only with explicit evidence as receipt, invoice, bill, refund, transfer, credit or other. Use refund or transfer when indicated even if labelled receipt",
};
type Field = keyof typeof fields;
const fieldNames = Object.keys(fields) as Field[];

const jobId = z.string().regex(/^[a-zA-Z0-9_-]{1,128}$/);
const job = z.object({
  job_id: jobId,
  status: z.enum([
    "pending",
    "running",
    "completed",
    "partially_completed",
    "failed",
    "rejected",
  ]),
});
const annotation = z.object({ confidence: z.number().min(0).max(1) });
const extraction = z.object({
  job_id: jobId,
  type: z.literal("extract"),
  status: z.enum(["completed", "partially_completed"]),
  result: z.record(z.string(), z.unknown()),
  annotations: z.record(z.string(), z.unknown()).optional(),
});

export const documentImageLimit = 5 * 1024 * 1024;

export function prepareDocumentImage(bytes: Uint8Array, mime: string) {
  if (bytes.byteLength > documentImageLimit)
    throw new GatewayError("TOO_LARGE");
  const png = [137, 80, 78, 71, 13, 10, 26, 10];
  const jpeg = [255, 216, 255];
  const signature =
    mime === "image/png" ? png : mime === "image/jpeg" ? jpeg : [];
  if (!signature.length || !signature.every((byte, i) => bytes[i] === byte))
    throw new GatewayError("VALIDATION");

  const view = Buffer.from(bytes.buffer, bytes.byteOffset, bytes.length);
  if (mime === "image/png") {
    if (
      view.length < 45 ||
      view.readUInt32BE(8) !== 13 ||
      view.toString("ascii", 12, 16) !== "IHDR" ||
      view.toString("ascii", view.length - 8, view.length - 4) !== "IEND" ||
      !view.readUInt32BE(16) ||
      !view.readUInt32BE(20) ||
      view.readUInt32BE(16) * view.readUInt32BE(20) > 40000000
    )
      throw new GatewayError("VALIDATION");
  } else if (
    view.length < 64 ||
    view.at(-2) !== 255 ||
    view.at(-1) !== 217 ||
    !view.includes(Buffer.from([255, 218]))
  )
    throw new GatewayError("VALIDATION");
  const body = new FormData();
  body.append(
    "file",
    new Blob([Buffer.from(bytes)], { type: mime }),
    mime === "image/png" ? "document.png" : "document.jpg",
  );
  body.set(
    "schema",
    JSON.stringify({
      type: "object",
      properties: {
        items: {
          type: "array",
          description:
            "At most 15 printed item lines for review, excluding taxes and totals.",
          items: {
            type: "object",
            properties: {
              description: { type: "string" },
              amount: { type: "string" },
            },
          },
        },
        ...Object.fromEntries(
          fieldNames.map((name) => [
            name,
            {
              type: "string",
              description:
                fields[name] +
                ". Leave absent or uncertain values null. Never infer a value.",
            },
          ]),
        ),
      },
    }),
  );
  return { body, digest: createHash("sha256").update(bytes).digest("hex") };
}

export function readDocumentJob(value: unknown, expectedJobId?: string) {
  const parsed = job.safeParse(value);
  if (
    !parsed.success ||
    (expectedJobId !== undefined && parsed.data.job_id !== expectedJobId)
  )
    throw new GatewayError("UPSTREAM_BAD_RESPONSE");
  return { providerJobId: parsed.data.job_id, status: parsed.data.status };
}

export function readDocumentDraft(value: unknown, expectedJobId: string) {
  const parsed = extraction.safeParse(value);
  if (!parsed.success || parsed.data.job_id !== expectedJobId)
    throw new GatewayError("UPSTREAM_BAD_RESPONSE");
  const data = parsed.data;
  const draft = fieldNames.map((field) => {
    const raw = data.result[field];
    if (raw != null && (typeof raw !== "string" || raw.length > 240))
      throw new GatewayError("UPSTREAM_BAD_RESPONSE");
    const annotated = annotation.safeParse(data.annotations?.[field]);
    const source = z
      .object({ sources: z.array(z.object({ page_num: z.int().positive() })) })
      .safeParse(data.annotations?.[field]);
    return {
      ...(source.success && source.data.sources[0]
        ? { page: source.data.sources[0].page_num }
        : {}),
      field,
      value: typeof raw === "string" ? raw.trim() || null : null,
      confidence: annotated.success ? annotated.data.confidence : null,
    };
  });
  const lines = z
    .array(
      z.object({
        description: z.string().max(120).nullish(),
        amount: z.string().max(40).nullish(),
      }),
    )
    .max(50)
    .safeParse(data.result.items ?? []);
  if (!lines.success || draft.every((row) => !row.value))
    throw new GatewayError("UPSTREAM_BAD_RESPONSE");
  return {
    partial: data.status === "partially_completed" || lines.data.length > 15,
    draft,
    items: lines.data.slice(0, 15),
  };
}
