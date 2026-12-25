import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { fixture } from "./fixture.js";
import { createApp } from "../src/server.js";
import { readConfig } from "../src/config.js";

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
