// Secret checks, client keys and the rate limiter.

import { createHash, randomBytes, timingSafeEqual } from "node:crypto";
import { isIP } from "node:net";

/** Shortest EDGE_SECRET / ADMIN_TOKEN the service accepts (src/server.js). */
export const MIN_SECRET_LENGTH = 32;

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

/**
 * The secret itself when it is long enough to resist guessing, else "" (which
 * makes every check against it fail). `value` may be undefined.
 */
export function usableSecret(value) {
  return typeof value === "string" && value.length >= MIN_SECRET_LENGTH ? value : "";
}

/** SHA-256 of a string, hex. Sign-up tokens and deleted tester ids are stored only as this. */
export function hashToken(token) {
  return createHash("sha256").update(token).digest("hex");
}

/** A new sign-up token: 32 random bytes, base64url (43 characters). */
export function newToken() {
  return randomBytes(32).toString("base64url");
}

/**
 * The rate-limit key for a client address. An IPv4 address (also when written
 * as IPv4-mapped IPv6) is kept whole. An IPv6 address is cut to its /64 prefix,
 * because one subscriber usually holds a whole /64 and could otherwise rotate
 * through 2^64 keys. Anything that is not an IP address becomes "unknown", so
 * a forged header cannot make fresh keys either.
 */
export function clientKey(address) {
  let ip = String(address ?? "").trim();
  if (ip.startsWith("[") && ip.endsWith("]")) ip = ip.slice(1, -1);
  const zone = ip.indexOf("%");
  if (zone >= 0) ip = ip.slice(0, zone);
  const mapped = /^::ffff:(\d{1,3}(?:\.\d{1,3}){3})$/i.exec(ip);
  if (mapped) ip = mapped[1];
  const kind = isIP(ip);
  if (kind === 4) return ip;
  if (kind !== 6) return "unknown";
  return `${expandIPv6(ip).slice(0, 4).join(":")}::/64`;
}

/** The eight 16-bit groups of an IPv6 address, as lower-case hex without leading zeros. */
function expandIPv6(ip) {
  let text = ip.toLowerCase();
  // A trailing dotted IPv4 part ("::1.2.3.4") becomes two hex groups.
  const v4 = /(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/.exec(text);
  if (v4) {
    const [a, b, c, d] = v4.slice(1).map(Number);
    text = text.slice(0, v4.index) + `${((a << 8) | b).toString(16)}:${((c << 8) | d).toString(16)}`;
  }
  const [head, tail] = text.includes("::") ? text.split("::") : [text, null];
  const left = head ? head.split(":") : [];
  const right = tail ? tail.split(":") : [];
  const fill = tail === null ? [] : Array(8 - left.length - right.length).fill("0");
  return [...left, ...fill, ...right].map((g) => parseInt(g, 16).toString(16));
}

/**
 * Fixed-window in-memory rate limiter, per key (see clientKey()). One process
 * only, which is what this service runs. `now` is injectable for tests.
 *
 * - `limit` requests per key per `windowMs`.
 * - `globalLimit` requests per window across all keys (default: no ceiling).
 *   A request refused by its own key does not count against the ceiling.
 * - At most `maxKeys` keys are remembered. The Map is kept in window-start
 *   order (an entry is re-inserted when its window restarts), so expired
 *   entries are dropped from its front, at most once per window, and when it
 *   is still full the oldest entry is dropped. take() is O(1) amortised and the
 *   memory is bounded whatever addresses arrive.
 */
export function createRateLimiter({
  limit = 60,
  windowMs = 60_000,
  globalLimit = Infinity,
  maxKeys = 50_000,
  now = () => Date.now(),
} = {}) {
  const hits = new Map();
  let lastSweep = -Infinity;
  let globalStart = -Infinity;
  let globalCount = 0;

  function sweep(t) {
    for (const [k, e] of hits) {
      if (t - e.start < windowMs) break; // the rest started later
      hits.delete(k);
    }
    lastSweep = t;
  }

  return {
    /** True when the request is allowed; counts it. */
    take(key) {
      const t = now();
      if (t - lastSweep >= windowMs) sweep(t);
      let entry = hits.get(key);
      if (!entry || t - entry.start >= windowMs) {
        if (entry) hits.delete(key); // re-insert at the back: newest window
        entry = { start: t, count: 0 };
        hits.set(key, entry);
        while (hits.size > maxKeys) hits.delete(hits.keys().next().value);
      }
      entry.count += 1;
      if (entry.count > limit) return false;
      if (t - globalStart >= windowMs) {
        globalStart = t;
        globalCount = 0;
      }
      globalCount += 1;
      return globalCount <= globalLimit;
    },
    /** Number of keys held (for tests). */
    get size() {
      return hits.size;
    },
    reset() {
      hits.clear();
      lastSweep = -Infinity;
      globalStart = -Infinity;
      globalCount = 0;
    },
  };
}
