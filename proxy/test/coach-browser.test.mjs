import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { createContext, runInContext } from "node:vm";

test("bundled browser SDK consumes one signed URL, waits for ack, relays transcript and stops", async () => {
  const events = [];
  let socket,
    stopped = false;
  class Socket {
    handlers = {};
    readyState = 1;
    constructor(url) {
      this.url = url;
      socket = this;
    }
    addEventListener(key, handler) {
      this.handlers[key] = handler;
    }
    send(message) {
      this.start = JSON.parse(message);
    }
    message(data) {
      return this.handlers.message({ data: JSON.stringify(data) });
    }
    close() {
      this.readyState = 3;
      this.handlers.close({ wasClean: true });
    }
  }
  const page = createContext({
    Response,
    WebSocket: Socket,
    Kuber: { event: (...args) => events.push(args) },
    setInterval: () => 1,
    clearInterval() {},
    setTimeout: () => 1,
    clearTimeout() {},
  });
  page.window = page;
  for (const file of ["coach-sdk.js", "coach.js"]) {
    const js = readFileSync(
      new URL(
        "../../mobile/android/app/src/main/assets/" + file,
        import.meta.url,
      ),
      "utf8",
    );
    assert.doesNotMatch(js, /console\.|<\/script/i);
    runInContext(js, page);
  }
  page.Sarvam.BrowserAudioInterface.prototype.start = async () => {};
  page.Sarvam.BrowserAudioInterface.prototype.stop = async () => {
    stopped = true;
  };
  const session = page.startCoach({
    url: "wss://apps.sarvam.ai/test?sig=test",
    reference_id: "test",
    org_id: "org",
    workspace_id: "ws",
    app_id: "coach",
    version: 1,
    language: "Hindi",
    user_identifier: "anon",
  });
  await new Promise((resolve) => setImmediate(resolve));
  assert.match(socket.url, /interaction_type=call/);
  await socket.handlers.open();
  assert.equal(socket.start.initial_language_name, "Hindi");
  assert.equal(events.length, 0);
  await socket.message({
    type: "server.action.interaction_connected",
    interaction_id: "demo",
  });
  await socket.message({
    type: "server.event.transcription",
    role: "bot",
    content: "Hello",
  });
  assert.deepEqual(events, [
    ["active", ""],
    ["listening", ""],
    ["bot", "Hello"],
  ]);
  assert.equal(page.setCoachMuted(true), true);
  assert.equal(page.setCoachMuted(false), false);
  await page.stopCoach();
  await session;
  assert.ok(stopped);
  assert.equal(socket.readyState, 3);
});
