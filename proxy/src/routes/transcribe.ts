import type { RequestHandler } from "express";
import { audioForm } from "../audio.js";
import { z } from "zod";
import { GatewayError } from "../errors.js";
import { language } from "../schemas.js";
import { upstreamFor } from "../sarvam.js";

const fields = z.strictObject({
  language: z.union([language, z.literal("unknown")]),
});
const reply = z.object({
  transcript: z.string().trim().min(1).max(16384),
  language_code: z
    .string()
    .regex(/^[a-z]{2,3}-[A-Z]{2}$/)
    .nullable(),
  language_probability: z.number().min(0).max(1).nullish(),
});

export const transcribe: RequestHandler = async (req, res) => {
  const { language } = fields.parse(req.body);
  const body = audioForm(req);
  body.set("language_code", language);
  body.set("mode", "transcribe");
  const parsed = reply.safeParse(await upstreamFor(res)(body));
  if (!parsed.success) throw new GatewayError("UPSTREAM_BAD_RESPONSE");
  const { transcript, language_code, language_probability } = parsed.data;
  res.json({
    requestId: res.locals.requestId,
    transcript,
    languageCode: language_code,
    languageProbability: language_probability ?? undefined,
  });
};
