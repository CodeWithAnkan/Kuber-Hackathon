import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { readConfig } from "../src/config.js";
import { createApp } from "../src/server.js";
import { fixture } from "./fixture.js";

const { config, login } = fixture();
const env = {
  SARVAM_API_KEY: config.apiKey,
  DAILY_GLOBAL_LIMIT: "10",
  DAILY_CHAT_LIMIT: "1",
  DAILY_STT_LIMIT: "1",
  DAILY_TTS_LIMIT: "1",
  DAILY_COACH_LIMIT: "1",
  COACH_API_KEY: fixture().config.apiKey,
  COACH_ORG_ID: "org",
  COACH_WORKSPACE_ID: "team",
  COACH_APP_ID: "coach",
  COACH_VERSION: "7",
};
const path = "/api/v1/coach";

test("coach requires complete server settings, auth, an empty body and quota", async () => {
  assert.throws(() => readConfig({ ...env, COACH_APP_ID: "../other" }));
  assert.throws(() => readConfig({ ...env, COACH_VERSION: undefined }));
  let calls = 0;
  const app = createApp(readConfig(env), {
    send: async (url, init) => {
      calls++;
      assert.equal(
        url,
        "https://apps.sarvam.ai/api/app-runtime/orgs/org/workspaces/team/apps/coach/url?interaction_type=call&version=7",
      );
      assert.equal(init?.method, "GET");
      assert.equal(
        new Headers(init?.headers).get("x-api-key"),
        env.COACH_API_KEY,
      );
      return Response.json({
        url: "wss://apps.sarvam.ai/demo?sig=synthetic",
        reference_id: "abc",
        other: "private",
      });
    },
  });
  const auth = await login(app);
  const start = () => request(app).post(path).set("authorization", auth);
  await request(app).post(path).send({}).expect(401);
  await start().send({ url: "override" }).expect(400);
  const ticket = await start()
    .send({})
    .expect(200)
    .expect("Cache-Control", "no-store");
  assert.equal(ticket.body.version, 7);
  assert.equal(ticket.body.reference_id, "abc");
  assert.equal(ticket.body.other, undefined);
  assert.ok(!ticket.text.includes(env.COACH_API_KEY));
  await start().send({}).expect(402);
  await request(app)
    .post("/api/v1/revoke")
    .set("authorization", auth)
    .expect(204);
  await start().send({}).expect(401);
  assert.equal(calls, 1);
});
test("coach rejects unsafe destinations, malformed tickets and disabled settings", async () => {
  for (const url of [
    "https://apps.sarvam.ai/demo",
    "wss://apps.sarvam.ai.attacker.org/demo",
    "wss://bad@sarvam.ai/demo",
    null,
  ]) {
    const app = createApp(readConfig(env), {
      send: async () => Response.json({ reference_id: "private", url }),
    });
    const r = await request(app)
      .post(path)
      .set("authorization", await login(app))
      .send({})
      .expect(502);
    assert.ok(!r.text.includes("private"));
  }
  const app = createApp(config, {
    send: async () => {
      throw Error();
    },
  });
  await request(app)
    .post(path)
    .set("authorization", await login(app))
    .send({})
    .expect(503);
});
