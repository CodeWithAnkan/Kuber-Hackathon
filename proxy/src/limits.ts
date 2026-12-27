import type { Operation } from "./config.js";
import { GatewayError } from "./errors.js";
import { createHash } from "node:crypto";
export class Limits {
  private readonly windows = new Map<
    string,
    { until: number; count: number }
  >();
  private readonly active = new Map<string, number>();
  private readonly turns = new Map<string, number>();
  private day = -1;
  private used = new Map<Operation, number>();
  constructor(
    private daily: Record<Operation, number>,
    private now: () => number,
    private reserve?: (keys: string[], caps: number[]) => Promise<void>,
    private deviceLimit = 100,
    private globalLimit = 100,
  ) {}
  private check(key: string, max: number, ms: number) {
    const time = this.now();
    let bucket = this.windows.get(key);
    if (!bucket || bucket.until <= time) {
      if (this.windows.size >= 10000) {
        for (const [k, v] of this.windows)
          if (v.until <= time) this.windows.delete(k);
        if (this.windows.size >= 10000)
          throw new GatewayError("RATE_LIMITED", 60);
      }
      bucket = { until: time + ms, count: 0 };
      this.windows.set(key, bucket);
    }
    if (++bucket.count > max)
      throw new GatewayError(
        "RATE_LIMITED",
        Math.ceil((bucket.until - time) / 1000),
      );
  }
  redeem(ip: string) {
    this.check("redeem:" + ip, 5, 600000);
  }
  // Retain only an opaque key and start time through the session lifetime.
  chatDeadline(id: string, turnId: string) {
    const key = createHash("sha256")
      .update(id + ":" + turnId)
      .digest("hex");
    const now = this.now();
    const start = this.turns.get(key) ?? now;
    if (!this.turns.has(key)) {
      if (this.turns.size >= 10000) {
        for (const [k, t] of this.turns)
          if (now - t >= 900000) this.turns.delete(k);
        if (this.turns.size >= 10000)
          throw new GatewayError("RATE_LIMITED", 60);
      }
      this.turns.set(key, start);
    }
    const remaining = 75000 - (now - start);
    if (remaining <= 0) throw new GatewayError("TIMEOUT");
    return Math.min(30000, remaining);
  }
  enter(id: string, op: Operation) {
    this.check(
      op + ":" + id,
      op === "documentRead" ? 16 : op === "chat" ? 10 : 6,
      60000,
    );
    const count = this.active.get(id) ?? 0;
    if (count >= 2) throw new GatewayError("RATE_LIMITED", 1);
    this.active.set(id, count + 1);
    return () => {
      const left = (this.active.get(id) ?? 1) - 1;
      if (left) this.active.set(id, left);
      else this.active.delete(id);
    };
  }
  private devices = new Map<string, number>();
  private total = 0;
  charge(op: Operation, subject = "local") {
    const day = Math.floor(this.now() / 86400000);
    if (this.day !== day) {
      this.day = day;
      this.devices.clear();
      this.total = 0;
      this.used.clear();
    }
    const count = this.devices.get(subject) ?? 0;
    const used = this.used.get(op) ?? 0;
    if (
      used >= this.daily[op] ||
      count >= this.deviceLimit ||
      this.total >= this.globalLimit
    )
      throw new GatewayError("QUOTA_EXHAUSTED");
    if (this.reserve) {
      const prefix = "kuber:demo:daily:" + day + ":";
      return this.reserve(
        [prefix + "device:" + subject, prefix + "global", prefix + op],
        [this.deviceLimit, this.globalLimit, this.daily[op]],
      );
    }
    this.devices.set(subject, count + 1);
    this.total++;
    this.used.set(op, used + 1);
  }
}
