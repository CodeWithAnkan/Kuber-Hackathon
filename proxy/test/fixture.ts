import { randomBytes } from "node:crypto";
import { readConfig } from "../src/config.js";
import request from "supertest";
import type { Express } from "express";
export function fixture() {
  const deviceSecret = randomBytes(32).toString("base64url");
  const config = readConfig({
    SARVAM_API_KEY: randomBytes(24).toString("hex"),
    DAILY_GLOBAL_LIMIT: "100",
    DAILY_CHAT_LIMIT: "20",
    DAILY_STT_LIMIT: "20",
    DAILY_TTS_LIMIT: "20",
  });
  const login = async (app: Express) =>
    "Bearer " +
    (
      await request(app)
        .post("/api/v1/session")
        .send({ deviceSecret })
        .expect(200)
    ).body.accessToken;
  return { deviceSecret, config, login };
}
