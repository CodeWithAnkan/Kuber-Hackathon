import type { RequestHandler } from "express";
import { chatRequest, checkHistory, parseReply } from "../schemas.js";
import { dateInIndia, tools } from "../tools.js";
import { systemPrompt } from "../prompt.js";
import { upstreamFor } from "../sarvam.js";
import { savingsRecap } from "../savings.js";

export function chatRoute(now: () => number): RequestHandler {
  return async (req, res) => {
    const { messages, language, turnId } = chatRequest.parse(req.body);
    const today = dateInIndia(now());
    const history = checkHistory(messages, today);
    const recap = history.savings && savingsRecap(history.savings, language);
    const upstreamMessages = messages.map((message, index) => {
      if (message.role !== "tool") return message;
      if (recap && index === messages.length - 1)
        return { ...message, content: recap.content };
      const result = JSON.parse(message.content);
      return result.ok
        ? {
            ...message,
            content: JSON.stringify({ ...result, amountUnit: "paise" }),
          }
        : message;
    });
    const raw = await upstreamFor(res)(
      {
        messages: [
          { role: "system", content: systemPrompt(today, language, !!recap) },
          ...upstreamMessages,
        ],
        tools,
        tool_choice: history.final ? "none" : "auto",
        parallel_tool_calls: false,
        stream: false,
        temperature: 0.2,
        // V2 uses the string "none". JSON null exhausted the completion budget in a live test.
        reasoning_effort: "none",
        max_tokens: 700,
      },
      res.locals.chatDeadline(turnId),
    );
    const reply = parseReply(raw, history);
    if (recap && reply.assistantMessage.content) {
      reply.assistantMessage.content = recap.checkedText(
        reply.assistantMessage.content,
      );
    }
    res.json({ requestId: res.locals.requestId, ...reply });
  };
}
