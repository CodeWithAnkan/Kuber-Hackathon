import test from "node:test";
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import request from "supertest";
import { fixture } from "./fixture.js";
import { createApp } from "../src/server.js";
import { readConfig } from "../src/config.js";

test("two single-use codes have independent sessions and revocation", async () => {
  const first = fixture();
  const second = fixture();
  const hashes = [first, second].map(({ code }) =>
    createHash("sha256").update(code).digest("hex"),
  );
  const app = createApp(
    readConfig({
      SARVAM_API_KEY: first.config.apiKey,
      DEMO_ACCESS_CODE_HASHES: hashes.join(", "),
      DAILY_CHAT_LIMIT: "0",
      DAILY_STT_LIMIT: "0",
      DAILY_TTS_LIMIT: "0",
    }),
  );
  const a = await first.login(app);
  await request(app)
    .post("/api/v1/session")
    .send({ accessCode: first.code })
    .expect(403);
  const b = await second.login(app);
  assert.notEqual(a, b);
  for (const [auth, status] of [
    [a, 204],
    [a, 401],
    [b, 204],
  ] as const)
    await request(app)
      .post("/api/v1/revoke")
      .set("Authorization", auth)
      .expect(status);
});

test("boot fails closed, health exposes only status", async () => {
  assert.throws(() => readConfig({}), /Invalid/);
  const { config } = fixture();
  await request(createApp(config))
    .get("/healthz")
    .expect(200, { status: "ok" })
    .expect("Cache-Control", "no-store");
});
test("atomic single use, expiry exactly at 900 seconds and restart invalidation", async () => {
  const { code, config } = fixture();
  let t = 1000000;
  const app = createApp(config, {
    now: () => t,
    speak: (_, res) => {
      res.sendStatus(204);
    },
  });
  const both = await Promise.all(
    [1, 2].map(() =>
      request(app).post("/api/v1/session").send({ accessCode: code }),
    ),
  );
  assert.deepEqual(both.map((r) => r.status).sort(), [200, 403]);
  const session = both.find((r) => r.status === 200)!.body;
  assert.equal(session.expiresIn, 900);
  const header = "Bearer " + session.accessToken;
  t += 899000;
  await request(app)
    .post("/api/v1/speak")
    .set("Authorization", header)
    .expect(204);
  await request(createApp(config))
    .post("/api/v1/revoke")
    .set("Authorization", header)
    .expect(401);
  t += 1000;
  await request(app)
    .post("/api/v1/revoke")
    .set("Authorization", header)
    .expect(401);
});
test("rejects bad credentials and revoke immediately invalidates", async () => {
  const { config, login } = fixture();
  const app = createApp(config);
  const header = await login(app);
  for (const value of ["", header + "x"])
    await request(app)
      .post("/api/v1/revoke")
      .set("Authorization", value)
      .expect(401);
  await request(app)
    .post("/api/v1/revoke")
    .set("Authorization", header)
    .expect(204);
  await request(app)
    .post("/api/v1/revoke")
    .set("Authorization", header)
    .expect(401);
});
