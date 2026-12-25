import type { RequestHandler } from "express";
import { chatRequest, checkHistory, parseReply } from "../schemas.js";
import { dateInIndia, tools } from "../tools.js";
import { modelText, systemPrompt } from "../prompt.js";
import { upstreamFor } from "../sarvam.js";
import { financialRecap } from "../financial-recap.js";

export function chatRoute(now: () => number): RequestHandler {
  return async (req, res) => {
    const { messages, language, turnId } = chatRequest.parse(req.body);
    const today = dateInIndia(now());
    const history = checkHistory(messages, today);
    const recaps: ReturnType<typeof financialRecap>[] = [];
    const upstreamMessages = messages.map((message) => {
      if (message.role === "user") {
        recaps.length = 0;
        return { ...message, content: modelText(message.content) };
      }
      if (message.role !== "tool") return message;
      const result = history.approved.get(message.tool_call_id);
      // A denial cannot select a previous answer. A completed savings plan
      // supersedes the category totals used to propose its cuts.
      if (!result || "cuts" in result) recaps.length = 0;
      if (!result) return message;
      const recap = financialRecap(result, language);
      recaps.push(recap);
      return { ...message, content: recap.content };
    });
    const raw = await upstreamFor(res)(
      {
        messages: [
          {
            role: "system",
            content: systemPrompt(today, language, recaps.length),
          },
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
    if (
      recaps.length &&
      reply.finishReason === "stop" &&
      reply.assistantMessage.content
    ) {
      const text = reply.assistantMessage.content;
      const sections =
        recaps.length === 1 ? [text] : text.trim().split(/\r?\n\s*\r?\n/);
      reply.assistantMessage.content = recaps
        .map((recap, i) =>
          recap.checkedText(
            sections.length === recaps.length ? sections[i]! : "",
          ),
        )
        .join("\n\n");
    }
    res.json({ requestId: res.locals.requestId, ...reply });
  };
}
