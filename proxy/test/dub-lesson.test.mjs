import { test } from "node:test";
import assert from "node:assert/strict";
import { processLesson } from "../dub-lesson.mjs";

for (const scenario of ["complete", "timeout", "partial_failure", "bad link"]) {
  test("Dubbing " + scenario, async () => {
    const log = [],
      clips = [];
    let polls = 0;
    const ok = (data) => Response.json({ status: "success", data });
    const link = "https://example.s3.amazonaws.com/file?sig=sensitive";
    const run = processLesson({
      key: "test-only",
      source: Buffer.from("source"),
      polls: 3,
      wait: async () => {},
      stage: (event) => log.push(event),
      save: (lang, bytes) => clips.push([lang, bytes.toString()]),
      send: async (url, { headers, method, body, redirect }) => {
        assert.equal(redirect, "error");
        if (url instanceof URL) {
          assert.equal(url.href, link);
          assert.ok(!headers?.["api-subscription-key"]);
          if (method === "PUT") {
            assert.equal(body.toString(), "source");
            assert.equal(headers["x-ms-blob-type"], "BlockBlob");
            return new Response();
          }
          return new Response("clip", {
            headers: { "content-type": "video/mp4" },
          });
        }
        assert.equal(headers["api-subscription-key"], "test-only");
        if (url.endsWith("/jobs")) {
          const spec = JSON.parse(body);
          assert.deepEqual(spec.target_langs, ["hi-IN", "bn-IN"]);
          assert.deepEqual(spec.export_options, ["video"]);
          assert.equal(spec.editor_flow, false);
          assert.equal(spec.voice_cloning, false);
          return ok({
            job_id: "dub",
            upload_url: scenario === "bad link" ? "http://example.org/" : link,
          });
        }
        if (url.endsWith("/start")) return ok({});
        if (url.endsWith("/live-status"))
          return ok({
            job_id: "dub",
            status: scenario === "partial_failure" ? scenario : "completed",
          });
        polls++;
        return ok({
          exports: ["hi-IN", "bn-IN"].map((lang) => ({
            export_type: "video",
            target_language: lang,
            download_url: link,
            status:
              lang === "hi-IN"
                ? "completed"
                : scenario === "partial_failure"
                  ? "failed"
                  : polls < 2 || scenario === "timeout"
                    ? "in_progress"
                    : "completed",
          })),
        });
      },
    });
    if (scenario === "complete") await run;
    else await assert.rejects(run);
    assert.deepEqual(
      clips,
      scenario === "bad link"
        ? []
        : scenario === "complete"
          ? [
              ["hi-IN", "clip"],
              ["bn-IN", "clip"],
            ]
          : [["hi-IN", "clip"]],
    );
    assert.equal(log.join("").includes("sensitive"), false);
    if (scenario === "timeout") assert.equal(polls, 3);
  });
}
