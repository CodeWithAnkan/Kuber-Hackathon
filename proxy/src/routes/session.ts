import express from "express";
import { z } from "zod";
import type { Sessions } from "../auth.js";
import type { Limits } from "../limits.js";

const redemption = z.strictObject({
  deviceSecret: z.string().regex(/^[A-Za-z0-9_-]{43}$/),
});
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
      const { deviceSecret } = redemption.parse(req.body);
      res.json(await sessions.redeem(deviceSecret));
    },
  );
  router.post("/revoke", async (req, res) => {
    sessions.revoke(await sessions.verify(req.get("authorization")));
    res.sendStatus(204);
  });
  return router;
}
