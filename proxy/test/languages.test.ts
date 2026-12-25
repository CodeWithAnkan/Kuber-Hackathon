import test from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { createApp } from "../src/server.js";
import { fixture } from "./fixture.js";
import { modelText, systemPrompt } from "../src/prompt.js";

test("relative dates use the India date including the January rollover", () => {
  for (const language of ["hi-IN", "bn-IN"] as const) {
    const prompt = systemPrompt("2027-01-01", language);
    assert.match(prompt, /आज, আজ.*2027-01-01/);
    assert.match(prompt, /पिछले महीने, গত মাস.*2026-12/);
    assert.match(prompt, /Vendor is optional/);
  }
});

const examples = [
  {
    language: "hi-IN",
    name: "Hindi",
    text: "आज चाय पर २५.५० रुपये और बस पर ४० रुपये खर्च किए।",
    amount: "२५.५०",
    item: "चाय",
    title: "समीक्षा के लिए मसौदा",
    transport: "यातायात",
  },
  {
    language: "bn-IN",
    name: "Bengali",
    text: "আজ চায়ে ২৫.৫০ টাকা আর বাসে ৪০ টাকা খরচ করেছি।",
    amount: "২৫.৫০",
    item: "চা",
    title: "পর্যালোচনার খসড়া",
    transport: "যাতায়াত",
  },
];
test("native numerals convert without interpreting currency, dates or decimal points", () => {
  assert.equal(
    modelText("०१२३४५६७८९ ০১২৩৪৫৬৭৮৯ ₹१,२३४.०५ ২০২৬-১১-৩০"),
    "0123456789 0123456789 ₹1,234.05 2026-11-30",
  );
  assert.equal(modelText("₹0.05 ২৫ পয়সা"), "₹0.05 25 পয়সা");
});
for (const x of examples) {
  test(
    x.name +
      " two-item draft keeps original call arguments and checks localized amounts",
    async () => {
      const { config, login } = fixture();
      let count = 0;
      const args = JSON.stringify({
        date: "2026-12-25",
        items: [
          {
            description: x.item + " " + x.amount,
            amountPaise: 2550,
            category: "dining",
          },
          { description: "बस / বাস", amountPaise: 4000, category: "transport" },
        ],
      });
      const app = createApp(config, {
        now: () => Date.parse("2026-12-25T10:00:00Z"),
        send: async (_, init) => {
          const p = JSON.parse(String(init?.body));
          count++;
          assert.ok(p.messages[0].content.includes(x.name));
          assert.equal(p.messages[1].content, modelText(x.text));
          assert.ok(p.messages[1].content.includes("25.50"));
          if (count === 1)
            return Response.json({
              choices: [
                {
                  finish_reason: "tool_calls",
                  message: {
                    role: "assistant",
                    content: null,
                    tool_calls: [
                      {
                        id: "draft",
                        type: "function",
                        function: { name: "propose_expenses", arguments: args },
                      },
                    ],
                  },
                },
              ],
            });
          assert.equal(p.messages[2].tool_calls[0].function.arguments, args);
          const result = p.messages.at(-1).content;
          assert.ok(result.includes(x.title) && result.includes(x.transport));
          assert.ok(!result.includes(x.item));
          return Response.json({
            choices: [
              {
                finish_reason: "stop",
                message: {
                  role: "assistant",
                  content: result.replace("₹25.50", "₹2,550.00"),
                },
              },
            ],
          });
        },
      });
      const token = await login(app);
      const user = { role: "user", content: x.text };
      const chat = (messages: object[]) =>
        request(app)
          .post("/api/v1/chat")
          .set("Authorization", token)
          .send({ language: x.language, turnId: "review", messages })
          .expect(200);
      const first = await chat([user]);
      const result = await chat([
        user,
        first.body.assistantMessage,
        {
          role: "tool",
          tool_call_id: "draft",
          content: '{"status":"draft_ready"}',
        },
      ]);
      const reply = result.body.assistantMessage.content;
      assert.ok(
        reply.includes(x.title) &&
          reply.includes("₹25.50") &&
          reply.includes("₹40.00"),
      );
      assert.equal(count, 2);
    },
  );
}
