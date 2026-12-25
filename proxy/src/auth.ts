import { createHash, randomBytes, randomUUID } from "node:crypto";
import { SignJWT, jwtVerify } from "jose";
import { GatewayError } from "./errors.js";
import type { Operation } from "./config.js";

const lifetime = 900;
export class Sessions {
  readonly #key = randomBytes(32);
  readonly #unused: Set<string>;
  readonly #revoked = new Set<string>();
  constructor(
    hashes: readonly string[],
    private now: () => number,
  ) {
    this.#unused = new Set(hashes);
  }
  async redeem(accessCode: string) {
    const digest = createHash("sha256").update(accessCode).digest("hex");
    // Consume synchronously before signing so only one concurrent request wins.
    if (!this.#unused.delete(digest)) throw new GatewayError("FORBIDDEN");
    const issued = Math.floor(this.now() / 1000);
    const accessToken = await new SignJWT({
      scope: ["chat", "transcribe", "speak"],
    })
      .setProtectedHeader({ alg: "HS256" })
      .setSubject(randomUUID())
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
    if (!payload.jti || this.#revoked.has(payload.jti))
      throw new GatewayError("AUTH_REQUIRED");
    if (
      operation &&
      (!Array.isArray(payload.scope) || !payload.scope.includes(operation))
    )
      throw new GatewayError("FORBIDDEN");
    return payload.jti;
  }
  revoke(id: string) {
    this.#revoked.add(id);
  }
}
