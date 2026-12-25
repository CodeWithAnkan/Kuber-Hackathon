import { createHash, randomBytes, randomUUID } from "node:crypto";
import { SignJWT, jwtVerify } from "jose";
import { GatewayError } from "./errors.js";
import type { Operation } from "./config.js";

const lifetime = 900;
export class Sessions {
  readonly #key = randomBytes(32);
  // Per-boot subjects group quota windows without exposing the allowlisted hash.
  readonly #subject = randomUUID();
  readonly #digest: string;
  readonly #revoked = new Map<string, number>();
  constructor(
    publicCode: string,
    private now: () => number,
  ) {
    this.#digest = createHash("sha256").update(publicCode).digest("hex");
  }
  async redeem(accessCode: string) {
    const digest = createHash("sha256").update(accessCode).digest("hex");
    if (digest !== this.#digest) throw new GatewayError("FORBIDDEN");
    const issued = Math.floor(this.now() / 1000);
    const accessToken = await new SignJWT({
      scope: ["chat", "transcribe", "speak"],
    })
      .setProtectedHeader({ alg: "HS256" })
      .setSubject(this.#subject)
      .setJti(randomUUID())
      .setIssuer("kuber")
      .setAudience("assistant")
      .setIssuedAt(issued)
      .setExpirationTime(issued + lifetime)
      .sign(this.#key);
    return { accessToken, expiresIn: lifetime };
  }
  async verify(header: string | undefined, operation?: Operation) {
    const token = /^Bearer ([^\s]+)$/i.exec(header ?? "")?.[1];
    if (!token) throw new GatewayError("AUTH_REQUIRED");
    const { payload } = await jwtVerify(token, this.#key, {
      algorithms: ["HS256"],
      issuer: "kuber",
      audience: "assistant",
      currentDate: new Date(this.now()),
      requiredClaims: ["exp", "sub", "jti"],
    }).catch(() => {
      throw new GatewayError("AUTH_REQUIRED");
    });
    if (
      !payload.sub ||
      !payload.exp ||
      !payload.jti ||
      this.#revoked.has(payload.jti)
    )
      throw new GatewayError("AUTH_REQUIRED");
    if (
      operation &&
      (!Array.isArray(payload.scope) || !payload.scope.includes(operation))
    )
      throw new GatewayError("FORBIDDEN");
    return { subject: payload.sub, id: payload.jti, expiry: payload.exp };
  }
  revoke({ id, expiry }: { id: string; expiry: number }) {
    const now = this.now() / 1000;
    for (const [key, end] of this.#revoked)
      if (end <= now) this.#revoked.delete(key);
    this.#revoked.set(id, expiry);
  }
}
