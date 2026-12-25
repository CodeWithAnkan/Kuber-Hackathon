import { randomBytes, createHash } from "node:crypto";
import { readConfig } from "../src/config.js";
import request from "supertest";
import type { Express } from "express";
export function fixture() {
  const code = randomBytes(24).toString("base64url");
  const config = readConfig({
    SARVAM_API_KEY: randomBytes(24).toString("hex"),
    DEMO_ACCESS_CODE_HASHES: createHash("sha256").update(code).digest("hex"),
    DAILY_CHAT_LIMIT: "20",
    DAILY_STT_LIMIT: "20",
    DAILY_TTS_LIMIT: "20",
  });
  const login = async (app: Express) =>
    "Bearer " +
    (
      await request(app)
        .post("/api/v1/session")
        .send({ accessCode: code })
        .expect(200)
    ).body.accessToken;
  return { code, config, login };
}
