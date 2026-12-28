import type { RequestHandler } from "express";
import { z } from "zod";
import type { Config } from "../config.js";
import { GatewayError } from "../errors.js";
import { upstreamFor } from "../sarvam.js";

const signed = z.object({
  url: z
    .string()
    .max(8192)
    .refine((value) => {
      if (
        !/^wss:\/\/[a-z0-9.-]+\.sarvam\.ai\//.test(value) ||
        /[\s\\#]/.test(value)
      )
        return false;
      return URL.canParse(value);
    }),
  reference_id: z.string().regex(/^[A-Za-z0-9_.:-]{1,160}$/),
});

export function coachRoute(coach: Config["coach"]): RequestHandler {
  return async (req, res) => {
    if (
      !z.strictObject({}).safeParse(req.body).success ||
      Object.keys(req.query).length
    )
      throw new GatewayError("VALIDATION");
    if (!coach) throw new GatewayError("UNAVAILABLE");
    const ticket = signed.safeParse(await upstreamFor(res)({}, 8000));
    if (!ticket.success || ticket.data.url.includes(coach.key))
      throw new GatewayError("UPSTREAM_BAD_RESPONSE");
    res.json({
      requestId: res.locals.requestId,
      ...coach.config,
      ...ticket.data,
    });
  };
}
