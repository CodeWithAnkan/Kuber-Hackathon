import assert from "node:assert/strict";
import { test } from "node:test";
import {
  documentImageLimit,
  prepareDocumentImage,
  readDocumentDraft,
  readDocumentJob,
} from "../src/services/document-extraction.js";
import { readStrategyCandidates } from "../src/services/strategy-candidates.js";

test("document submission uses an inline field schema and rejects bad type or size", () => {
  const png = Buffer.from(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII=",
    "base64",
  );
  const { body, digest } = prepareDocumentImage(png, "image/png");
  assert.equal((body.get("file") as File).name, "document.png");
  assert.equal(body.has("upload_ids"), false);
  assert.match(digest, /^[0-9a-f]{64}$/);
  assert.equal(prepareDocumentImage(png, "image/png").digest, digest);
  assert.throws(() => prepareDocumentImage(png, "image/jpeg"), /VALIDATION/);
  assert.throws(
    () =>
      prepareDocumentImage(new Uint8Array(documentImageLimit + 1), "image/png"),
    /TOO_LARGE/,
  );
});

test("document responses bind to the expected provider job and leave missing dates unknown", () => {
  assert.equal(
    readDocumentJob({ job_id: "job-1", status: "running" }, "job-1").status,
    "running",
  );
  assert.throws(
    () => readDocumentJob({ job_id: "job-2", status: "completed" }, "job-1"),
    /UPSTREAM_BAD_RESPONSE/,
  );
  const response = {
    job_id: "job-1",
    type: "extract",
    status: "partially_completed",
    result: { merchant: "Example store", total: "450.00", kind: "refund" },
    annotations: { total: { confidence: 0.9 } },
  };
  const { partial, draft } = readDocumentDraft(response, "job-1");
  assert.equal(partial, true);
  assert.deepEqual(
    draft.find((row) => row.field === "dueDate"),
    {
      field: "dueDate",
      value: null,
      confidence: null,
    },
  );
  assert.equal(draft.find((row) => row.field === "total")?.value, "450.00");
  assert.equal(draft.find((row) => row.field === "kind")?.value, "refund");
  assert.throws(
    () => readDocumentDraft({ ...response, result: { total: {} } }, "job-1"),
    /UPSTREAM_BAD_RESPONSE/,
  );
});

function strategy(monthlyReductionPaise: number, category = "dining") {
  return {
    schemaVersion: 1,
    categoryReductions: [{ category, monthlyReductionPaise }],
  };
}
function reply(strategies: unknown, finish_reason = "stop") {
  return {
    choices: [
      { finish_reason, message: { content: JSON.stringify(strategies) } },
    ],
  };
}

test("strategy candidates reuse v1 and must fit distinct, bounded local monthly alternatives", () => {
  const eligible = new Map([["dining", 10_000]]);
  const valid = [strategy(750), strategy(2_000)];
  assert.deepEqual(readStrategyCandidates(reply(valid), eligible), valid);
  for (const invalid of [
    [strategy(750), strategy(2_001)],
    [strategy(750), strategy(500, "rent")],
    [strategy(750), strategy(750)],
    [strategy(750), strategy(10.5)],
    [strategy(750), { ...strategy(1_000), schemaVersion: 2 }],
    [
      strategy(750),
      {
        schemaVersion: 1,
        categoryReductions: [
          ...strategy(500).categoryReductions,
          ...strategy(600).categoryReductions,
        ],
      },
    ],
  ])
    assert.throws(
      () => readStrategyCandidates(reply(invalid), eligible),
      /UPSTREAM_BAD_RESPONSE/,
    );
  assert.throws(
    () => readStrategyCandidates(reply(valid, "length"), eligible),
    /UPSTREAM_BAD_RESPONSE/,
  );
});
