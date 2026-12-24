import type { ErrorRequestHandler } from "express";
import { ZodError } from "zod";
import { MulterError } from "multer";

const errors = {
  VALIDATION: [400, "Check the request.", false],
  AUTH_REQUIRED: [401, "A valid session is required.", false],
  FORBIDDEN: [403, "Access denied.", false],
  TOO_LARGE: [413, "Request too large.", false],
  QUOTA_EXHAUSTED: [402, "Daily allowance used.", false],
  RATE_LIMITED: [429, "Try again in a moment.", true],
  UPSTREAM_BAD_RESPONSE: [502, "Invalid provider response.", true],
  UNAVAILABLE: [503, "Service unavailable.", true],
  TIMEOUT: [504, "Request timed out.", true],
} as const;
export class GatewayError extends Error {
  constructor(
    readonly code: keyof typeof errors,
    readonly retryAfter?: number,
  ) {
    super(code);
  }
}
export const handleError: ErrorRequestHandler = (error, _req, res, _next) => {
  if (res.headersSent || res.destroyed) return;
  let failure = new GatewayError("UNAVAILABLE");
  if (error instanceof GatewayError) failure = error;
  else if (
    error?.type === "entity.too.large" ||
    (error instanceof MulterError && error.code === "LIMIT_FILE_SIZE")
  )
    failure = new GatewayError("TOO_LARGE");
  else if (
    error instanceof ZodError ||
    error instanceof MulterError ||
    (error?.status >= 400 && error?.status < 500)
  )
    failure = new GatewayError("VALIDATION");
  const { code, retryAfter } = failure;
  const [status, message, retryable] = errors[code];
  if (retryAfter) res.set("Retry-After", String(retryAfter));
  res.status(status).json({
    error: { code, message, requestId: res.locals.requestId, retryable },
  });
};
