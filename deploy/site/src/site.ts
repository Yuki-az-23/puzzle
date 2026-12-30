/**
 * Equilibrium public test site (equilibrium.solorpunk.com): the request
 * handling behind src/worker.ts. It lives in its own module because the
 * Workers runtime treats every named export of the entry module as an
 * entrypoint, and the constants and helpers here are exported for the tests.
 *
 * One origin for three things:
 *   /          the landing page        (static asset, dist/index.html)
 *   /play/     the Godot web export    (static assets, dist/play/)
 *   /api/*     the Railway service     (proxied; "/api" is stripped)
 *
 * Contract with the Railway service (services/equilibrium-api):
 * - The request goes to RAILWAY_URL + path-without-/api + query, same
 *   method and body.
 * - Only an allowlist of request headers is sent (no cookies). The Worker
 *   adds X-Edge-Secret (EDGE_SECRET) and X-Client-IP (from CF-Connecting-IP),
 *   overwriting anything the browser sent under those names.
 * - /api/admin/* answers 404 here and is never forwarded, whatever its
 *   headers; admin is only on the Railway domain (the service also answers
 *   404 to an admin call that carries the edge secret). The Authorization
 *   header is never forwarded, so an admin token cannot pass through.
 * - Bodies over 256 KiB are refused here (413). The body is read as a stream
 *   and counted, so a chunked body or a false Content-Length can never make
 *   the Worker hold more than that. The upstream gets 10 s; on a timeout, a
 *   network error or a missing RAILWAY_URL the answer is 502 JSON.
 * - Set-Cookie is removed from upstream answers, which are never cached
 *   (Cache-Control: no-store), with one exception:
 * - GET /api/public/* (the public totals, spec 15.28) is answered from the
 *   edge cache (caches.default) when it is there. On a miss the upstream's
 *   200 is stored in it and returned with the upstream's Cache-Control kept,
 *   so the service is asked about once a day however often the files are
 *   fetched. The copy is stored under the path alone: the query is not sent
 *   on and cannot make a second copy. Any other status, or a 200 that does
 *   not say it may be cached, is no-store and is not stored. Where there is
 *   no `caches` (a test runtime) it is a plain proxy that still keeps the
 *   Cache-Control; where the context has no waitUntil the store is awaited.
 *   A cache that fails never fails the answer.
 *
 * Static files: the Worker runs first (wrangler.jsonc run_worker_first), asks
 * the ASSETS binding, then sets the cache and security headers.
 *
 * The game's HTML files by their file names (/play/index.html, the PWA
 * manifest's start_url, and /play/index.offline.html) are fetched from the
 * assets layer under their canonical paths (canonicalHtmlPath), so they
 * answer 200 instead of the 307 that html_handling "auto-trailing-slash"
 * gives: a redirect cannot answer the installed PWA's start. The rule was
 * made for Godot's service worker, which stored both files by those names
 * (a stored redirect is refused for a navigation). The game's worker is
 * ours now (src/play-sw.js): it stores nothing and carries the offline page
 * in its own file, so nothing of ours asks for /play/index.offline.html any
 * more. The file is still deployed (the export writes it, and the build
 * copies our page over it), so its address keeps the 200. Every file
 * under /play/ gets no-cache. The Godot export's file names are not hashed,
 * so any freshness lifetime would let a browser pair a new index.html with
 * an old index.js, .wasm or .pck. With no-cache every load revalidates,
 * which is a cheap 304 against the ETag. HTML pages anywhere get no-cache
 * too; other files get an hour.
 *
 * Content-Security-Policy is chosen by path (contentSecurityPolicyFor):
 * only /play/ gets 'unsafe-eval' and 'wasm-unsafe-eval', which the engine
 * needs. The landing page gets a policy without them, and build-site.sh
 * adds a <meta> policy with the sha256 of its one inline script. The page no
 * longer takes sign-ups or writes the sign-up token, but an earlier
 * sign-up's token can still be in localStorage, and the page reads it for
 * its removal button. /api/* answers get default-src 'none'.
 *
 * The game's two big files are stored packed (scripts/pack.mjs): the engine's
 * .wasm (about 37 MB) is over the 25 MiB limit for one static asset, and
 * Cloudflare does not compress a .pck by itself, so phones loaded it whole.
 * This Worker answers /play/index.wasm and /play/index.pck with the .br copy
 * and Content-Encoding: br, or with the .gz copy for a browser that takes no
 * Brotli (both sent as they are, encodeBody "manual"). What the browser takes
 * is read from request.cf.clientAcceptEncoding, because the edge rewrites the
 * Accept-Encoding header before the Worker runs. A browser that takes neither
 * gets the bytes unpacked here. The plain file, if there is one (a local
 * build), is used when no packed copy exists.
 */

export interface Env {
  ASSETS: Fetcher;
  RAILWAY_URL?: string;
  EDGE_SECRET?: string;
}

export const MAX_BODY_BYTES = 256 * 1024;
export const UPSTREAM_TIMEOUT_MS = 10_000;

/** Request headers the browser may pass to the API. Everything else stays here. */
const FORWARD_HEADERS = ["accept", "accept-language", "content-type", "user-agent"];

/** Upstream answer headers that never reach the browser. */
const DROP_RESPONSE_HEADERS = ["set-cookie", "set-cookie2", "server", "x-powered-by"];

export const CACHE_NO_CACHE = "no-cache";
export const CACHE_OTHER = "public, max-age=3600";

/** Directives both page policies share. */
const PAGE_POLICY_BASE = [
  "default-src 'self'",
  "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com",
  "font-src 'self' data: https://fonts.gstatic.com",
  "img-src 'self' data: blob:",
  "media-src 'self' data: blob:",
  "connect-src 'self'",
  "object-src 'none'",
  "base-uri 'self'",
  "form-action 'self'",
  "frame-ancestors 'self'",
];

/**
 * The Godot export at /play/.
 * - 'unsafe-inline' scripts: the godot-aria shell has two inline scripts
 *   whose text changes with every export ($GODOT_CONFIG), so a hash would not
 *   survive a rebuild.
 * - 'unsafe-eval' + 'wasm-unsafe-eval': the engine compiles WebAssembly, and
 *   JavaScriptBridge.eval() (haptics, the screen-reader layer, telemetry)
 *   uses eval.
 * - blob: workers for the engine's audio worklets; the PWA manifest.
 */
export const CSP_GAME = [
  ...PAGE_POLICY_BASE,
  "script-src 'self' 'unsafe-inline' 'unsafe-eval' 'wasm-unsafe-eval'",
  "worker-src 'self' blob:",
  "manifest-src 'self'",
].join("; ");

/**
 * Everything else outside /api/: the landing page and the 404 page. No eval
 * and no WebAssembly. 'unsafe-inline' is here for the landing page's one
 * inline script; build-site.sh also writes a <meta> policy with that script's
 * sha256 into dist/index.html. A browser enforces both policies, so on the
 * landing page only that one script runs.
 */
export const CSP_PAGE = [
  ...PAGE_POLICY_BASE,
  "script-src 'self' 'unsafe-inline'",
  "worker-src 'none'",
].join("; ");

/** JSON answers from /api/*: nothing to load, never framed. */
export const CSP_API = "default-src 'none'; frame-ancestors 'none'";

/** The Content-Security-Policy for a request path. */
export function contentSecurityPolicyFor(pathname: string): string {
  if (pathname === "/api" || pathname.startsWith("/api/")) return CSP_API;
  const path = pathname.toLowerCase();
  if (path === "/play" || path.startsWith("/play/")) return CSP_GAME;
  return CSP_PAGE;
}

const SECURITY_HEADERS: Record<string, string> = {
  "X-Content-Type-Options": "nosniff",
  "Referrer-Policy": "strict-origin-when-cross-origin",
  "Strict-Transport-Security": "max-age=31536000",
  "Permissions-Policy": "camera=(), microphone=(), geolocation=(), payment=(), usb=()",
};

export async function handle(request: Request, env: Env, ctx?: ExecutionContext): Promise<Response> {
  const url = new URL(request.url);
  if (url.pathname === "/api" || url.pathname.startsWith("/api/")) {
    return withSecurityHeaders(await proxyApi(request, env, url, ctx), url.pathname);
  }
  return serveAsset(request, env, url);
}

// ---- /api/* -> Railway -------------------------------------------------------

function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" },
  });
}

/**
 * The path the service sees: "/api" removed, repeated slashes collapsed.
 * Returns null when the path cannot be decoded (it is refused).
 */
export function upstreamPath(pathname: string): string | null {
  let rest = pathname.slice("/api".length).replace(/\/{2,}/g, "/");
  if (rest === "") rest = "/";
  try {
    decodeURIComponent(rest);
  } catch {
    return null;
  }
  return rest;
}

/** True for /admin and anything under it, however the path is spelled. */
export function isAdminPath(path: string): boolean {
  const plain = decodeURIComponent(path).toLowerCase().replace(/\/{2,}/g, "/");
  return plain === "/admin" || plain.startsWith("/admin/");
}

/**
 * Reads a body stream and counts its bytes. Returns null, and cancels the
 * stream, as soon as the count passes `limit`, so an oversized body is never
 * held whole. A missing stream is an empty body.
 */
export async function readCapped(
  stream: ReadableStream<Uint8Array> | null,
  limit: number,
): Promise<ArrayBuffer | null> {
  if (!stream) return new ArrayBuffer(0);
  const reader = stream.getReader();
  const chunks: Uint8Array[] = [];
  let total = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    total += value.byteLength;
    if (total > limit) {
      await reader.cancel().catch(() => {});
      return null;
    }
    chunks.push(value);
  }
  const out = new Uint8Array(total);
  let at = 0;
  for (const chunk of chunks) {
    out.set(chunk, at);
    at += chunk.byteLength;
  }
  return out.buffer;
}

/** True for an upstream path whose GET answers may be kept at the edge. */
export function isPublicPath(path: string): boolean {
  return path.startsWith("/public/");
}

/** The edge cache, or null where the runtime has none (vitest's node environment). */
function edgeCache(): Cache | null {
  return typeof caches === "undefined" ? null : caches.default;
}

async function proxyApi(request: Request, env: Env, url: URL, ctx?: ExecutionContext): Promise<Response> {
  const path = upstreamPath(url.pathname);
  if (path === null) return json(400, { error: "bad path" });
  // Admin is only on the Railway domain: the same answer as an unknown path.
  if (isAdminPath(path)) return json(404, { error: "not found" });
  if (!env.RAILWAY_URL || !env.EDGE_SECRET) {
    console.error("api proxy: RAILWAY_URL or EDGE_SECRET is not set");
    return json(502, { error: "service unavailable" });
  }

  // The public files: one stored copy per path, whatever the query says.
  const shared = request.method === "GET" && isPublicPath(path);
  const cache = shared ? edgeCache() : null;
  const cacheKey = new Request(url.origin + "/api" + path, { method: "GET" });
  if (cache) {
    const hit = await cache.match(cacheKey).catch(() => undefined);
    // A new Response: the stored one's headers cannot be changed.
    if (hit) return new Response(hit.body, hit);
  }

  const headers = new Headers();
  for (const name of FORWARD_HEADERS) {
    const value = request.headers.get(name);
    if (value !== null) headers.set(name, value);
  }
  headers.set("X-Edge-Secret", env.EDGE_SECRET);
  const ip = request.headers.get("cf-connecting-ip");
  if (ip) headers.set("X-Client-IP", ip);

  let body: ArrayBuffer | undefined;
  if (request.method !== "GET" && request.method !== "HEAD") {
    // A declared length is only a quick early refusal. A missing or
    // non-numeric one is "unknown", never 0: readCapped counts either way.
    const declared = (request.headers.get("content-length") ?? "").trim();
    if (/^\d+$/.test(declared) && Number(declared) > MAX_BODY_BYTES) {
      return json(413, { error: "body too large" });
    }
    const bytes = await readCapped(request.body, MAX_BODY_BYTES);
    if (bytes === null) return json(413, { error: "body too large" });
    if (bytes.byteLength > 0) body = bytes;
  }

  const target = env.RAILWAY_URL.replace(/\/+$/, "") + path + (shared ? "" : url.search);
  let upstream: Response;
  try {
    upstream = await fetch(target, {
      method: request.method,
      headers,
      body,
      redirect: "manual",
      signal: AbortSignal.timeout(UPSTREAM_TIMEOUT_MS),
    });
  } catch (err) {
    const reason = err instanceof Error ? err.name : "error";
    console.error("api proxy: upstream failed", reason);
    return json(502, { error: reason === "TimeoutError" ? "upstream timed out" : "upstream unavailable" });
  }

  const out = new Headers(upstream.headers);
  for (const name of DROP_RESPONSE_HEADERS) out.delete(name);
  // Only a public file that the service itself marks as cacheable keeps its
  // Cache-Control; a refusal or an error from the same path does not.
  const keep = shared && upstream.status === 200 && /\bpublic\b/i.test(upstream.headers.get("cache-control") ?? "");
  if (!keep) out.set("Cache-Control", "no-store");
  const res = new Response(upstream.body, { status: upstream.status, statusText: upstream.statusText, headers: out });
  if (keep && cache) {
    const copy = res.clone();
    const stored = (async () => cache.put(cacheKey, copy))().catch((err) => {
      console.error("api proxy: cache put failed", err instanceof Error ? err.name : "error");
    });
    if (typeof ctx?.waitUntil === "function") ctx.waitUntil(stored);
    else await stored;
  }
  return res;
}

// ---- static files ------------------------------------------------------------

/** The Cache-Control a static file gets, by its path. */
export function cacheControlFor(pathname: string): string {
  const path = pathname.toLowerCase();
  // Every game file: the names are not hashed, so always revalidate.
  if (path === "/play" || path.startsWith("/play/")) return CACHE_NO_CACHE;
  if (path === "/" || path.endsWith("/") || path.endsWith(".html")) return CACHE_NO_CACHE;
  if (path.endsWith(".service.worker.js") || path.endsWith(".webmanifest") || path.endsWith("manifest.json")) {
    return CACHE_NO_CACHE;
  }
  return CACHE_OTHER;
}

/** The game files the build stores packed, by their ending, and the type each is served with. */
const PACKED_TYPES: readonly (readonly [ending: string, type: string])[] = [
  [".wasm", "application/wasm"],
  [".pck", "application/octet-stream"],
];

/** The packed copies in the order they are offered: the Content-Encoding and the copy's ending. */
const PACKED_COPIES = [
  ["br", ".br"],
  ["gzip", ".gz"],
] as const;

/** Whether an Accept-Encoding value takes `coding` ("br;q=0" does not take it). */
export function acceptsEncoding(value: string, coding: string): boolean {
  for (const part of value.toLowerCase().split(",")) {
    const [name, ...params] = part.split(";").map((each) => each.trim());
    if (name !== coding) continue;
    const weight = params.find((each) => each.startsWith("q="));
    return weight === undefined || Number(weight.slice(2)) > 0;
  }
  return false;
}

/** A packed game file under its own name, or null when the build has no packed copy of it. */
async function servePacked(request: Request, env: Env, url: URL, type: string): Promise<Response | null> {
  const edge = request.cf as IncomingRequestCfProperties | undefined;
  const accepted = edge?.clientAcceptEncoding ?? request.headers.get("accept-encoding") ?? "";
  const copy = async (ending: string): Promise<Response | null> => {
    const packed = await env.ASSETS.fetch(new Request(new URL(url.pathname + ending, url.origin).toString(), request));
    return packed.status === 200 || packed.status === 304 ? packed : null;
  };
  const headersOf = (packed: Response): Headers => {
    const headers = new Headers(packed.headers);
    headers.set("Content-Type", type);
    headers.set("Cache-Control", CACHE_NO_CACHE);
    headers.append("Vary", "Accept-Encoding");
    return headers;
  };
  const noBody = request.method === "HEAD";
  for (const [coding, ending] of PACKED_COPIES) {
    if (!acceptsEncoding(accepted, coding)) continue;
    const packed = await copy(ending);
    if (packed === null) continue;
    const headers = headersOf(packed);
    if (packed.status === 304) return withSecurityHeaders(new Response(null, { status: 304, headers }), url.pathname);
    headers.set("Content-Encoding", coding);
    return withSecurityHeaders(
      new Response(noBody ? null : packed.body, { status: 200, headers, encodeBody: "manual" }),
      url.pathname,
    );
  }
  if (PACKED_COPIES.some(([coding]) => acceptsEncoding(accepted, coding))) return null;
  // Neither: unpack the gzip copy here.
  const packed = await copy(".gz");
  if (packed === null) return null;
  const headers = headersOf(packed);
  if (packed.status === 304) return withSecurityHeaders(new Response(null, { status: 304, headers }), url.pathname);
  headers.delete("Content-Length");
  headers.delete("Content-Encoding");
  const plain = packed.body && !noBody ? packed.body.pipeThrough(new DecompressionStream("gzip")) : null;
  return withSecurityHeaders(new Response(plain, { status: 200, headers }), url.pathname);
}

/**
 * The path under which the assets layer serves a game HTML file without a
 * redirect: /play/index.html -> /play/, /play/<name>.html -> /play/<name>.
 * Null for every other path (those are fetched as asked).
 */
export function canonicalHtmlPath(pathname: string): string | null {
  if (!pathname.startsWith("/play/") || !pathname.endsWith(".html")) return null;
  const stem = pathname.slice(0, -".html".length);
  return stem.endsWith("/index") ? stem.slice(0, -"index".length) : stem;
}

async function serveAsset(request: Request, env: Env, url: URL): Promise<Response> {
  const packedType = PACKED_TYPES.find(([ending]) => url.pathname.toLowerCase().endsWith(ending))?.[1];
  if (url.pathname.startsWith("/play/") && packedType !== undefined) {
    const packed = await servePacked(request, env, url, packedType);
    if (packed) return packed;
  }
  const canonical = canonicalHtmlPath(url.pathname);
  const asset = await env.ASSETS.fetch(
    canonical === null ? request : new Request(new URL(canonical + url.search, url.origin).toString(), request),
  );
  const res = new Response(asset.body, asset);
  if (asset.status === 200 || asset.status === 304) {
    res.headers.set("Cache-Control", cacheControlFor(url.pathname));
  } else {
    res.headers.set("Cache-Control", CACHE_NO_CACHE);
  }
  const lower = url.pathname.toLowerCase();
  if (lower.endsWith(".wasm")) res.headers.set("Content-Type", "application/wasm");
  if (lower.endsWith(".pck") && !res.headers.get("Content-Type")) res.headers.set("Content-Type", "application/octet-stream");
  return withSecurityHeaders(res, url.pathname);
}

function withSecurityHeaders(res: Response, pathname: string): Response {
  for (const [name, value] of Object.entries(SECURITY_HEADERS)) res.headers.set(name, value);
  res.headers.set("Content-Security-Policy", contentSecurityPolicyFor(pathname));
  return res;
}
