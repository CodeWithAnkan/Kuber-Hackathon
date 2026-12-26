import type { RequestHandler } from "express";
import { chatRequest, checkHistory, parseReply } from "../schemas.js";
import { dateInIndia, tools } from "../tools.js";
import { modelText, systemPrompt } from "../prompt.js";
import { upstreamFor } from "../sarvam.js";
import { financialRecap } from "../financial-recap.js";

// Limit ambiguous first-turn selection only for high-confidence intents.
// Keep every normal authorization and schema check, including on a forced call.
export function firstTool(text: string) {
  if (
    text.length > 100 ||
    /[\n;]|\b(and|also|or|if|could|should|how to|how can|last|previous|compare|plan|next|set|create|increase|change|lower|reduce|save|savings?|bills?|category|categories|versus|vs|jan\w*|feb\w*|mar\w*|apr\w*|may|jun\w*|jul\w*|aug\w*|sep\w*|oct\w*|nov\w*|dec\w*)\b|\d{4}|पिछल|গত মাস|আগের|बनाना|और|এবং|மற்றும்|మరియు|आणि|અને|ಮತ್ತು|കൂടാതെ|ਅਤੇ|ଏବଂ|बचत|बिल|সঞ্চয়|বিল/iu.test(
      text,
    )
  )
    return;
  if (
    /(?:\bmy\b|मेरा|আমার|என்|నా |माझ|માર|ನನ್ನ|എന്റെ|ਮੇਰਾ|ମୋ )/iu.test(text) &&
    /budget|बजट|বাজেট|பட்ஜெட்|బడ్జెట్|बजेट|બજેટ|ಬಜೆಟ್|ബജറ്റ്|ਬਜਟ|ବଜେଟ୍/iu.test(text) &&
    !/[\d₹]/u.test(text)
  )
    return "get_budget_status";
  if (
    /खर्च (?:हुए|हुआ|किए|किया)|খরচ হয়েছে|খরচ করেছি|\bi spent\b/i.test(text) &&
    text.match(/\d+(?:[.,]\d+)*/g)?.length === 1 &&
    !/[?]|\b(if|not|will|would|never|might)\b|नहीं|अगर|कितना|না |কত|कल|yesterday|refund|\d[./-]\d/iu.test(
      text,
    )
  )
    return "propose_expenses";
  return;
}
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
    const first = messages[0];
    const required =
      messages.length === 1 && first?.role === "user"
        ? firstTool(modelText(first.content))
        : undefined;
    const raw = await upstreamFor(res)(
      {
        messages: [
          {
            role: "system",
            content:
              systemPrompt(today, language, recaps.length) +
              (required === "propose_expenses"
                ? " This is a completed purchase. Do not reply in prose. Extract it now using propose_expenses with the given amount converted to paise. Infer a category from the purchase."
                : ""),
          },
          ...upstreamMessages,
        ],
        tools: required
          ? tools.filter((t) => t.function.name === required)
          : tools,
        tool_choice: history.final
          ? "none"
          : required === "get_budget_status"
            ? "required"
            : "auto",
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
