import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { fixture } from "./fixture.js";
import { createApp } from "../src/server.js";
import { readConfig } from "../src/config.js";

test("one public code has independent sessions and revocation", async () => {
  const first = fixture();
  const app = createApp(first.config);
  const a = await first.login(app);
  const renewed = await first.login(app);
  assert.notEqual(a, renewed);
  const b = await first.login(app);
  assert.notEqual(a, b);
  for (const [auth, status] of [
    [a, 204],
    [a, 401],
    [b, 204],
    [renewed, 204],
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
test("reusable codes, expiry exactly at 900 seconds and restart invalidation", async () => {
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
  assert.deepEqual(both.map((r) => r.status).sort(), [200, 200]);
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
  const restarted = createApp(config);
  await request(restarted)
    .post("/api/v1/session")
    .send({ accessCode: code })
    .expect(200);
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

test("all devices share usage limits across reauthentication", async () => {
  const a = fixture(),
    b = fixture();
  const app = createApp(a.config, {
    speak: (_, res) => {
      res.sendStatus(204);
    },
  });
  const invoke = (token: string) =>
    request(app).post("/api/v1/speak").set("Authorization", token);
  const token = await a.login(app);
  for (let i = 0; i < 6; i++) await invoke(token).expect(204);
  await invoke(await a.login(app)).expect(429);
  await request(app)
    .post("/api/v1/session")
    .send({ accessCode: b.code })
    .expect(403);
});
test("successful renewals are also subject to the session IP limit", async () => {
  const { code, config, login } = fixture();
  const app = createApp(config);
  for (let i = 0; i < 5; i++) await login(app);
  await request(app)
    .post("/api/v1/session")
    .send({ accessCode: code })
    .expect(429);
});
