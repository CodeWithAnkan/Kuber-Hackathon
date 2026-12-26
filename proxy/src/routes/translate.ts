import type { RequestHandler } from "express";
import { z } from "zod";
import { GatewayError } from "../errors.js";
import { language } from "../schemas.js";
import { upstreamFor } from "../sarvam.js";

// Only plain language. Money, dates and identifiers stay on-device.
const plain = z
  .string()
  .trim()
  .min(1)
  .max(1000)
  .refine(
    (value) =>
      !/\b(?:password|passcode|secret|otp|pin|cvv|ifsc|iban|bearer|api[ -]?key|upi|account number|today|yesterday|tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b|पासवर्ड|ओटीपी|পাসওয়ার্ড|[\u202a-\u202e\u2066-\u2069\p{N}\p{Sc}{}[\]<>@\x00-\x1f_]|https?:|ignore (?:all |previous )?instructions/iu.test(
        value,
      ),
  );
const translation = z
  .strictObject({
    text: plain,
    source: z.union([language, z.literal("auto")]),
    target: language,
  })
  .refine(
    (x) =>
      x.source !== x.target &&
      (x.source === "en-IN" || x.target === "en-IN" || x.source === "auto"),
  );
export const translate: RequestHandler = async (req, res) => {
  const { text, source, target } = translation.parse(req.body);
  const response = await upstreamFor(res)({
    input: text,
    source_language_code: source,
    target_language_code: target,
    mode: "modern-colloquial",
    numerals_format: "international",
  });
  const parsed = z.object({ translated_text: plain }).safeParse(response);
  if (!parsed.success) throw new GatewayError("UPSTREAM_BAD_RESPONSE");
  res.json({
    requestId: res.locals.requestId,
    text: parsed.data.translated_text,
    target,
  });
};
