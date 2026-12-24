import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { createApp } from "../src/server.js";
import { fixture } from "./fixture.js";
const user = { role: "user", content: "What did I spend?" };
test("75 second deadline spans chat requests without retaining chat content", async () => {
  const { config, login } = fixture();
  let time = Date.parse("2026-12-25T10:00:00Z");
  let calls = 0;
  const app = createApp(config, {
    now: () => time,
    send: async () => {
      calls++;
      return completion(answer);
    },
  });
  const token = await login(app);
  const post = (turnId: string) =>
    request(app)
      .post("/api/v1/chat")
      .set("Authorization", token)
      .send({ ...turn, turnId });
  await post("first").expect(200);
  time += 75000;
  await post("first").expect(504);
  await post("second").expect(200);
  assert.equal(calls, 2);
});
const turn = { turnId: "t1", language: "en-IN", messages: [user] };
const makeCall = (
  id = "c1",
  name = "get_month_summary",
  args = '{"month":"2026-12"}',
) => ({
  role: "assistant",
  content: null,
  tool_calls: [{ id, type: "function", function: { name, arguments: args } }],
});
const denied = (id = "c1") => ({
  role: "tool",
  tool_call_id: id,
  content: '{"status":"denied"}',
});
const completion = (message: unknown, finish_reason = "stop") =>
  Response.json({ choices: [{ message, finish_reason }] });
const answer = {
  role: "assistant",
  content: "Ready",
  reasoning_content: "private",
};
async function setup(send: typeof fetch, deadlineMs?: number) {
  const { config, login } = fixture();
  const app = createApp(config, {
    send,
    now: () => Date.parse("2026-12-25T10:00:00Z"),
    deadlineMs,
  });
  const token = await login(app);
  return (body: object = turn) =>
    request(app).post("/api/v1/chat").set("Authorization", token).send(body);
}
test("pinned 105B payload, paired approved result and sanitized answer", async () => {
  const requests: any[] = [];
  const post = await setup(async (url, init) => {
    assert.equal(url, "https://api.sarvam.ai/v2/chat/completions");
    assert.equal(init?.redirect, "error");
    assert.ok(new Headers(init?.headers).has("api-subscription-key"));
    requests.push(JSON.parse(String(init?.body)));
    return requests.length === 1
      ? completion(makeCall(), "tool_calls")
      : completion(answer);
  });
  const first = await post().expect(200);
  assert.deepEqual(first.body.assistantMessage, makeCall());
  const body = requests[0];
  assert.equal(body.model, "sarvam-105b");
  assert.equal(body.reasoning_effort, "none");
  assert.equal(body.max_tokens, 700);
  assert.equal(body.messages[0].role, "system");
  assert.equal(body.tools.length, 8);
  assert.equal(body.parallel_tool_calls, false);
  assert.equal(body.tool_choice, "auto");
  const aggregate = {
    ok: true,
    period: {
      start: "2026-12-01",
      endExclusive: "2027-01-01",
      asOf: "2026-12-25",
    },
    scope: "personal",
    currency: "INR",
    spentPaise: 3200,
    budgetPaise: null,
    remainingPaise: null,
    outstandingPaise: 0,
  };
  const second = await post({
    ...turn,
    messages: [
      user,
      makeCall(),
      { ...denied(), content: JSON.stringify(aggregate) },
    ],
  }).expect(200);
  assert.doesNotMatch(second.text, /private|reasoning/);
  assert.equal(requests[1].messages.at(-1).tool_call_id, "c1");
  assert.equal(requests[1].reasoning_effort, "none");
});
test("blank 105B tool content normalizes to null and survives a paired continuation", async () => {
  const replies = [" ", "", "\n\t"].map((content) =>
    completion({ ...makeCall(), content }, "tool_calls"),
  );
  const post = await setup(async () => replies.shift() ?? completion(answer));
  let normalized;
  for (let i = 0; i < 3; i++) {
    const { body } = await post().expect(200);
    assert.deepEqual(body.assistantMessage, makeCall());
    normalized = body.assistantMessage;
  }
  await post({
    ...turn,
    messages: [user, { ...makeCall(), content: " " }, denied()],
  }).expect(400);
  const { body } = await post({
    ...turn,
    messages: [user, normalized, denied()],
  }).expect(200);
  assert.equal(body.finishReason, "stop");
});
test("blank text cannot conceal an empty answer, truncation or malformed tool arguments", async () => {
  const replies = [
    completion({ role: "assistant", content: " " }),
    completion({ ...makeCall(), content: " " }, "length"),
    completion(
      { ...makeCall("bad", "get_month_summary", "{}"), content: " " },
      "tool_calls",
    ),
    completion({ ...makeCall(), content: " ".repeat(16385) }, "tool_calls"),
  ];
  const post = await setup(async () => replies.shift()!);
  for (let i = 0; i < 4; i++) await post().expect(502);
});
test("caller overrides of server settings stop before provider", async () => {
  let calls = 0;
  const post = await setup(async () => {
    calls++;
    return completion(answer);
  });
  for (const key of ["url", "tools", "model", "max_tokens", "reasoning_effort"])
    await post({ ...turn, [key]: "x" }).expect(400);
  assert.equal(calls, 0);
});
test("invalid roles, raw ledger fields, pairs, duplicates and oversized bodies stop before provider", async () => {
  let calls = 0;
  const post = await setup(async () => {
    calls++;
    return completion(answer);
  });
  for (const messages of [
    [{ ...user, role: "system" }],
    [{ ...user, role: "developer" }],
    [{ ...user, content: "SELECT * FROM expenses" }],
    [user, makeCall()],
    [user, makeCall(), denied("wrong")],
    [
      user,
      makeCall(),
      { ...denied(), content: '{"status":"denied","note":"private"}' },
    ],
  ])
    await post({ ...turn, messages }).expect(400);
  assert.equal(calls, 0);
  const fresh = await setup(async () => {
    calls++;
    return completion(answer);
  });
  await fresh({
    ...turn,
    messages: [user, makeCall(), denied(), makeCall("c2"), denied("c2")],
  }).expect(400);
  await fresh({ ...turn, messages: Array(17).fill(user) }).expect(400);
  await fresh({
    ...turn,
    messages: [{ ...user, content: "₹".repeat(6000) }],
  }).expect(413);
  assert.equal(calls, 0);
});
test("third round forces final answer and prevents repeated tool calls", async () => {
  const post = await setup(async (_, init) => {
    assert.equal(JSON.parse(String(init?.body)).tool_choice, "none");
    return completion(answer);
  });
  await post({
    ...turn,
    messages: [
      user,
      makeCall(),
      denied(),
      makeCall("c2", "get_budget_status"),
      denied("c2"),
      makeCall("c3", "get_outstanding_summary", "{}"),
      denied("c3"),
    ],
  }).expect(200);
  const duplicate = await setup(async () =>
    completion(makeCall("repeat"), "tool_calls"),
  );
  await duplicate({ ...turn, messages: [user, makeCall(), denied()] }).expect(
    502,
  );
});
test("provider failure, malformed JSON, truncation, quota, throttling and invalid arguments are sanitized", async () => {
  const replies = [
    Response.json({ choices: [] }),
    new Response("{", { headers: { "content-type": "application/json" } }),
    completion(answer, "length"),
    completion(makeCall("x", "unknown"), "tool_calls"),
    completion(makeCall("c1", "get_budget_status", "{}"), "tool_calls"),
    Response.json({ secret: "x".repeat(140000) }),
    new Response("secret", { status: 402 }),
    new Response("secret", { status: 429, headers: { "retry-after": "4" } }),
  ];
  const post = await setup(async () => replies.shift()!);
  for (const status of [502, 502, 502, 502, 502, 502, 402, 429]) {
    const r = await post().expect(status);
    assert.doesNotMatch(r.text, /secret|private/);
    if (status === 429) assert.equal(r.headers["retry-after"], "4");
  }
});
test("aborts on deadline exactly once", async () => {
  let calls = 0;
  const post = await setup(
    async (_, init) =>
      new Promise((_resolve, reject) => {
        calls++;
        init?.signal?.addEventListener("abort", () => reject(Error("aborted")));
      }),
    15,
  );
  await post().expect(504);
  assert.equal(calls, 1);
});
