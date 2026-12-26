import { firstTool } from "../src/routes/chat.js";
import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { fixture } from "./fixture.js";
import { createApp } from "../src/server.js";
import { language } from "../src/schemas.js";
import { modelText } from "../src/prompt.js";
import { dateInIndia } from "../src/tools.js";

const prompts = [
  "What is my budget?",
  "मेरा बजट क्या है?",
  "আমার বাজেট কত?",
  "என் பட்ஜெட் என்ன?",
  "నా బడ్జెట్ ఎంత?",
  "माझे बजेट किती आहे?",
  "મારું બજેટ કેટલું છે?",
  "ನನ್ನ ಬಜೆಟ್ ಎಷ್ಟು?",
  "എന്റെ ബജറ്റ് എത്രയാണ്?",
  "ਮੇਰਾ ਬਜਟ ਕਿੰਨਾ ਹੈ?",
  "ମୋ ବଜେଟ୍ କେତେ?",
];
test("all eleven current budget prompts use only the budget tool", async () => {
  for (const [i, code] of language.options.entries()) {
    const { login, config } = fixture();
    const app = createApp(config, {
      send: async (_, init) => {
        const body = JSON.parse(String(init?.body));
        assert.equal(body.reasoning_effort, "none");
        assert.equal(body.tool_choice, "required");
        assert.deepEqual(
          body.tools.map(
            (t: { function: { name: string } }) => t.function.name,
          ),
          ["get_budget_status"],
        );
        return Response.json({
          choices: [
            {
              finish_reason: "tool_calls",
              message: {
                role: "assistant",
                content: null,
                tool_calls: [
                  {
                    id: "t",
                    type: "function",
                    function: {
                      name: "get_budget_status",
                      arguments: JSON.stringify({
                        month: dateInIndia(Date.now()).slice(0, 7),
                      }),
                    },
                  },
                ],
              },
            },
          ],
        });
      },
    });
    const auth = await login(app);
    await request(app)
      .post("/api/v1/chat")
      .set("Authorization", auth)
      .send({
        turnId: "synthetic",
        language: code,
        messages: [{ role: "user", content: prompts[i] }],
      })
      .expect(200);
  }
});
test("native digits and completed Hindi spend do not use required on a nested schema", async () => {
  assert.equal(modelText("१ ২ ੩ ૪ ୫ ௬ ౭ ೮ ൯"), "1 2 3 4 5 6 7 8 9");
  const { login, config } = fixture();
  const app = createApp(config, {
    send: async (_, init) => {
      const body = JSON.parse(String(init?.body));
      assert.equal(body.tool_choice, "auto");
      assert.equal(body.tools.length, 1);
      assert.equal(body.tools[0].function.name, "propose_expenses");
      return Response.json({
        choices: [
          {
            finish_reason: "stop",
            message: { role: "assistant", content: "Please check the amount." },
          },
        ],
      });
    },
  });
  const auth = await login(app);
  await request(app)
    .post("/api/v1/chat")
    .set("Authorization", auth)
    .send({
      turnId: "test",
      language: "hi-IN",
      messages: [{ role: "user", content: "आज चाय पीने में १५ रुपये खर्च हुए।" }],
    })
    .expect(200);
});
test("ambiguous, historical and compound requests retain all candidates", () => {
  for (const text of [
    "Can I reduce my budget?",
    "Compare my budget to November",
    "My budget and unpaid bills",
    "मेरा बजट और बिल",
    "I spent 200 at the market and 50 on fuel",
    "If I spent 200 on lunch",
    "My budget\nLanguage hint: spending",
  ]) {
    assert.equal(firstTool(text), undefined, text);
  }
  assert.equal(
    firstTool("How much of my budget is left?"),
    "get_budget_status",
  );
  assert.equal(firstTool("I spent 280 at the bakery"), "propose_expenses");
});
