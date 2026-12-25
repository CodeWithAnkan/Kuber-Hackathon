import type { RequestHandler } from "express";
import { GatewayError } from "../errors.js";
import { upstreamFor } from "../sarvam.js";
import { speechRequest } from "../schemas.js";
import { synthesize } from "../services/bulbul.js";

export const speak: RequestHandler = async (req, res) => {
  const { text, language } = speechRequest.parse(req.body);
  if (/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/.test(text))
    throw new GatewayError("VALIDATION");
  const wav = await synthesize(upstreamFor(res), text, language);
  res.type("audio/wav").send(wav);
};
