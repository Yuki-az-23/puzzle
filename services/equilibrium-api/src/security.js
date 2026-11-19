// Secret checks and the rate limiter.

import { createHash, randomBytes, timingSafeEqual } from "node:crypto";

/**
 * Constant-time string comparison. Both sides are hashed first, so their
 * lengths never leak and timingSafeEqual always gets equal-length buffers.
 * An empty or missing expected value never matches (fail closed).
 */
export function safeEqual(given, expected) {
  if (typeof expected !== "string" || expected.length === 0) return false;
  if (typeof given !== "string") return false;
  const a = createHash("sha256").update(given).digest();
  const b = createHash("sha256").update(expected).digest();
  return timingSafeEqual(a, b);
}

/** SHA-256 of a sign-up token, hex. The database stores only this. */
export function hashToken(token) {
  return createHash("sha256").update(token).digest("hex");
}

/** A new sign-up token: 32 random bytes, base64url (43 characters). */
export function newToken() {
  return randomBytes(32).toString("base64url");
}

/**
 * Fixed-window in-memory rate limiter, per key (the client IP). One process
 * only, which is what this service runs. `now` is injectable for tests.
 */
export function createRateLimiter({ limit = 60, windowMs = 60_000, now = () => Date.now() } = {}) {
  const hits = new Map();
  return {
    /** True when the request is allowed; counts it. */
    take(key) {
      const t = now();
      let entry = hits.get(key);
      if (!entry || t - entry.start >= windowMs) {
        entry = { start: t, count: 0 };
        hits.set(key, entry);
      }
      entry.count += 1;
      if (hits.size > 10_000) {
        for (const [k, e] of hits) if (t - e.start >= windowMs) hits.delete(k);
      }
      return entry.count <= limit;
    },
    reset() {
      hits.clear();
    },
  };
}
