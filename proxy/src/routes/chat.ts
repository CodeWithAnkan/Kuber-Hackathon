import type { RequestHandler } from "express";
import { chatRequest, checkHistory, parseReply } from "../schemas.js";
import { dateInIndia, tools } from "../tools.js";
import { systemPrompt } from "../prompt.js";
import { upstreamFor } from "../sarvam.js";

export function chatRoute(now: () => number): RequestHandler {
  return async (req, res) => {
    const { messages, language, turnId } = chatRequest.parse(req.body);
    const today = dateInIndia(now());
    const history = checkHistory(messages, today);
    const raw = await upstreamFor(res)(
      {
        messages: [
          { role: "system", content: systemPrompt(today, language) },
          ...messages,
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
    res.json({ requestId: res.locals.requestId, ...parseReply(raw, history) });
  };
}
