import express from "express";
import { z } from "zod";
import type { Sessions } from "../auth.js";
import type { Limits } from "../limits.js";

const redemption = z.strictObject({ accessCode: z.string().min(1).max(256) });
export function sessionRoutes(sessions: Sessions, limits: Limits) {
  const router = express.Router();
  router.post(
    "/session",
    (req, _res, next) => {
      limits.redeem(req.ip ?? "unknown");
      next();
    },
    express.json({ limit: 1024, inflate: false }),
    async (req, res) => {
      const { accessCode } = redemption.parse(req.body);
      res.json(await sessions.redeem(accessCode));
    },
  );
  router.post("/revoke", async (req, res) => {
    sessions.revoke(await sessions.verify(req.get("authorization")));
    res.sendStatus(204);
  });
  return router;
}
