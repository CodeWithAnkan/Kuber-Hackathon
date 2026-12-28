// Developer-only, fixed synthetic source. Run from proxy/. No HTTP route.
import { createHash } from "node:crypto";
import { readFileSync, writeFileSync, mkdirSync, existsSync } from "node:fs";
import { pathToFileURL } from "node:url";
import { setTimeout as sleep } from "node:timers/promises";
import { spawnSync } from "node:child_process";

const root = "https://api.sarvam.ai/dubbing/jobs";
const targets = ["hi-IN", "bn-IN"];
export const requestBody = {
  src_lang: "en-IN",
  target_langs: targets,
  export_options: ["video"],
  voice_cloning: false,
  voice_id: "ishita",
  num_speakers: 1,
  editor_flow: false,
  job_name: "Kuber savings lesson",
};
const safeId = /^[a-zA-Z0-9_-]{1,128}$/;
const receipt = "build/lesson-job.json";
const cap = 32 * 1024 * 1024;

function signed(raw) {
  const u = new URL(raw);
  // Only short-lived links obtained directly from authenticated Sarvam JSON.
  // Storage hosts can differ from the API origin. Never forward the API key.
  if (
    u.protocol !== "https:" ||
    u.username ||
    u.password ||
    u.port ||
    u.hash ||
    !/^(?:api\.sarvam\.ai|[a-z0-9.-]+\.blob\.core\.windows\.net|(?:[a-z0-9.-]+\.)?s3(?:[.-][a-z0-9-]+)?\.amazonaws\.com)$/.test(
      u.hostname,
    )
  )
    throw Error("unexpected storage destination");
  return u;
}
async function bytes(response, max) {
  if (Number(response.headers.get("content-length")) > max) throw Error();
  const chunks = [];
  let length = 0;
  for await (const part of response.body) {
    if ((length += part.length) > max) throw Error();
    chunks.push(part);
  }
  return Buffer.concat(chunks);
}

export function checkVideo(file) {
  const video = readFileSync(file);
  if (video.length > cap || video.toString("ascii", 4, 8) !== "ftyp")
    throw Error();
  const run = (tool, args) =>
    spawnSync(tool, ["-protocol_whitelist", "file", ...args], {
      timeout: 30000,
      encoding: "utf8",
      env: { PATH: process.env.PATH, SystemRoot: process.env.SystemRoot },
    });
  const probe = run("ffprobe", [
    "-v",
    "error",
    "-show_entries",
    "stream=codec_type,duration",
    "-of",
    "json",
    file,
  ]);
  if (probe.status !== 0) throw Error();
  const streams = JSON.parse(probe.stdout).streams;
  for (const type of ["video", "audio"])
    if (
      !streams.some(
        (s) =>
          s.codec_type === type &&
          Number(s.duration) >= 20 &&
          Number(s.duration) <= 30,
      )
    )
      throw Error();
  const check = run("ffmpeg", [
    "-xerror",
    "-i",
    file,
    "-af",
    "volumedetect",
    "-f",
    "null",
    "-",
  ]);
  if (
    check.status !== 0 ||
    !(Number(/mean_volume: ([-.\d]+)/.exec(check.stderr)?.[1]) > -55)
  )
    throw Error();
}

export async function processLesson({
  key,
  source,
  send = fetch,
  job,
  stage = () => {},
  save,
  wait = () => sleep(10000),
  polls = 90,
}) {
  if (!key) throw Error();
  async function http(phase, url, init = {}) {
    let response;
    try {
      response = await send(url, {
        ...init,
        redirect: "error",
        signal: AbortSignal.timeout(45000),
      });
    } catch (e) {
      const code = e.cause?.code;
      stage(
        phase +
          " " +
          (/^[A-Z_]{2,40}$/.test(code) ? code : "connection failed"),
      );
      throw Error();
    }
    if (!response.ok) {
      stage(phase + " HTTP " + response.status);
      throw Error();
    }
    return response;
  }
  async function api(phase, path, method = "GET", body) {
    const r = await http(phase, root + path, {
      method,
      headers: {
        "api-subscription-key": key,
        "content-type": "application/json",
      },
      body: JSON.stringify(body),
    });
    if (!r.headers.get("content-type")?.startsWith("application/json"))
      throw Error();
    const result = JSON.parse((await bytes(r, 128 * 1024)).toString());
    if (result.status !== "success") throw Error();
    return result.data;
  }
  if (!job) {
    const created = await api("create", "", "POST", requestBody);
    if (typeof created.job_id !== "string" || !safeId.test(created.job_id))
      throw Error();
    job = created.job_id;
    stage("created", job);
    const destination = signed(created.upload_url);
    stage("storage validated");
    const upload = await http("upload", destination, {
      method: "PUT",
      body: source,
      headers: { "Content-Type": "video/mp4", "x-ms-blob-type": "BlockBlob" },
    });
    await upload.body?.cancel();
    stage("uploaded");
    await api("start", "/" + job + "/start", "POST");
    stage("started");
  }
  if (!safeId.test(job)) throw Error();
  let terminal;
  const done = new Set(),
    failed = new Set();
  for (let i = 0; i < polls; i++) {
    if (i) await wait();
    if (!terminal) {
      const live = await api("progress", "/" + job + "/live-status");
      if (live.job_id !== job) throw Error();
      if (["not_started", "in_progress", "queued"].includes(live.status))
        continue;
      if (!["completed", "partial_failure"].includes(live.status)) {
        stage("job failed");
        throw Error();
      }
      terminal = live.status;
      stage(terminal);
    }
    const { exports } = await api(
      "exports",
      "/" + job + "/export-status?limit=10",
    );
    if (!Array.isArray(exports)) throw Error();
    for (const lang of targets) {
      if (done.has(lang) || failed.has(lang)) continue;
      const row = exports.find(
        (e) =>
          e.target_language === lang &&
          e.export_type === "video" &&
          e.is_stale !== true,
      );
      if (!row) continue;
      if (row.status === "failed") {
        failed.add(lang);
        stage(lang + " failed");
        continue;
      }
      if (row.status !== "completed" || !row.download_url) continue;
      const r = await http("download", signed(row.download_url));
      if (
        !/^(video\/mp4|(?:binary|application)\/octet-stream)(;|$)/i.test(
          r.headers.get("content-type") ?? "",
        )
      )
        throw Error();
      await save(lang, await bytes(r, cap));
      done.add(lang);
      stage(lang + " completed");
    }
    if (done.size === 2 && terminal === "completed") return;
    if (
      done.size + failed.size === 2 ||
      (terminal === "partial_failure" &&
        done.size > 0 &&
        !exports.some(
          (e) => e.status === "in_progress" || e.status === "queued",
        ))
    )
      throw Error("incomplete");
  }
  throw Error("deadline");
}

if (
  process.argv[1] &&
  import.meta.url === pathToFileURL(process.argv[1]).href
) {
  let last = "preflight";
  try {
    mkdirSync("build", { recursive: true });
    const source = readFileSync("../mobile/assets/lesson/en-IN.mp4");
    if (
      createHash("sha256").update(source).digest("hex") !==
      "fb4b4e5356b439af28a730e12cdb60ee46a2723c3caa311db6aded7b99a8bc97"
    )
      throw Error();
    checkVideo("../mobile/assets/lesson/en-IN.mp4");
    const resume = process.argv[2] === "--resume";
    if (!resume && (process.argv[2] !== "--create-once" || existsSync(receipt)))
      throw Error();
    const record = resume
      ? JSON.parse(readFileSync(receipt, "utf8"))
      : { events: [] };
    if (resume && (typeof record.job !== "string" || !safeId.test(record.job)))
      throw Error();
    if (!resume) writeFileSync(receipt, JSON.stringify(record), { flag: "wx" });
    await processLesson({
      key: process.env.SARVAM_API_KEY,
      source,
      job: record.job,
      stage(event, id) {
        last = event;
        if (id) record.job = id;
        record.events.push(event);
        writeFileSync(receipt, JSON.stringify(record));
        console.log(event, id ?? "");
      },
      save(lang, data) {
        writeFileSync("build/" + lang + ".mp4", data);
        checkVideo("build/" + lang + ".mp4");
      },
    });
  } catch {
    console.error(
      "Lesson stopped after",
      last,
      "— check the saved job before any further action.",
    );
    process.exitCode = 1;
  }
}
