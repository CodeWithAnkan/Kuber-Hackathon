import assert from "node:assert/strict";
import { test } from "node:test";
import { readConfig } from "../dist/src/config.js";
import { phoneEnvironment } from "../phone-test.mjs";

const local = {
  SARVAM_API_KEY: "test",
  COACH_API_KEY: "test",
  COACH_ORG_ID: "org",
  COACH_WORKSPACE_ID: "workspace",
  COACH_APP_ID: "app",
  COACH_VERSION: "1",
  UPSTASH_REDIS_REST_URL: "https://example.upstash.io",
  UPSTASH_REDIS_REST_TOKEN: "test",
  DAILY_DEVICE_LIMIT: "101",
  DAILY_GLOBAL_LIMIT: "102",
  DAILY_CHAT_LIMIT: "103",
  DAILY_STT_LIMIT: "104",
  DAILY_TTS_LIMIT: "105",
  DAILY_TRANSLATE_LIMIT: "106",
  DAILY_PRISM_LIMIT: "107",
  DAILY_DICTATE_LIMIT: "108",
  DAILY_COACH_LIMIT: "109",
  DAILY_DOCUMENT_LIMIT: "110",
  DAILY_DOCUMENT_READ_LIMIT: "111",
  DAILY_ANALYSIS_LIMIT: "112",
};

test("live phone gateway uses every explicit daily cap and stays isolated from Redis", () => {
  const config = readConfig(phoneEnvironment(true, local));
  const expected = readConfig(local);
  assert.equal(config.quota, undefined);
  assert.equal(config.deviceLimit, expected.deviceLimit);
  assert.equal(config.globalLimit, expected.globalLimit);
  assert.deepEqual(config.daily, expected.daily);
  const disabled = { ...local, DAILY_GLOBAL_LIMIT: "0", DAILY_CHAT_LIMIT: "0" };
  const limited = readConfig(phoneEnvironment(true, disabled));
  assert.equal(limited.globalLimit, 0);
  assert.equal(limited.daily.chat, 0);
});

test("offline phone gateway ignores live credentials and blocks provider calls", () => {
  const config = readConfig(phoneEnvironment(false, local));
  assert.equal(config.globalLimit, 0);
  assert.equal(config.coach, undefined);
  assert.equal(config.apiKey, "disabled");
  assert.equal(config.quota, undefined);
});
