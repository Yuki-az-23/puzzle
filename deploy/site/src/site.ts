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
 * - /api/admin/* is never forwarded without an Authorization header; the
 *   service checks the bearer token itself.
 * - Bodies over 256 KiB are refused here (413). The upstream gets 10 s; on a
 *   timeout, a network error or a missing RAILWAY_URL the answer is 502 JSON.
 * - Set-Cookie is removed from upstream answers, which are never cached.
 *
 * Static files: the Worker runs first (wrangler.jsonc run_worker_first), asks
 * the ASSETS binding, then sets the cache and security headers. The Godot
 * export's file names are not hashed, so nothing is immutable: .wasm, .pck
 * and the engine's .js files get max-age=3600 with must-revalidate, and every
 * HTML page, the service worker and the manifest get no-cache.
 *
 * The engine's .wasm (about 37 MB) is over the 25 MiB limit for one static
 * asset, so the build stores it gzipped (play/index.wasm.gz, about 9 MB) and
 * this Worker answers /play/index.wasm with those bytes and
 * Content-Encoding: gzip (sent as is, encodeBody "manual"). A browser that
 * does not accept gzip gets the bytes unpacked here. A plain .wasm, if one is
 * present (a local build), is used when no .gz exists.
 */

export interface Env {
  ASSETS: Fetcher;
  RAILWAY_URL?: string;
  EDGE_SECRET?: string;
}

export const MAX_BODY_BYTES = 256 * 1024;
export const UPSTREAM_TIMEOUT_MS = 10_000;

/** Request headers the browser may pass to the API. Everything else stays here. */
const FORWARD_HEADERS = ["accept", "accept-language", "authorization", "content-type", "user-agent"];

/** Upstream answer headers that never reach the browser. */
const DROP_RESPONSE_HEADERS = ["set-cookie", "set-cookie2", "server", "x-powered-by"];

export const CACHE_NO_CACHE = "no-cache";
export const CACHE_GAME_FILES = "public, max-age=3600, must-revalidate";
export const CACHE_OTHER = "public, max-age=3600";

/**
 * One policy for the landing page and the Godot export.
 * - 'unsafe-inline' scripts: the landing page has one inline script, and the
 *   godot-aria shell has two inline scripts whose text changes with every
 *   export ($GODOT_CONFIG), so a hash would not survive a rebuild.
 * - 'unsafe-eval' + 'wasm-unsafe-eval': the engine compiles WebAssembly, and
 *   JavaScriptBridge.eval() (haptics, the screen-reader layer, telemetry)
 *   uses eval.
 * - Google Fonts: the landing page's stylesheet and font files.
 * - blob:/data: for the engine's audio worklets, images and media.
 */
export const CONTENT_SECURITY_POLICY = [
  "default-src 'self'",
  "script-src 'self' 'unsafe-inline' 'unsafe-eval' 'wasm-unsafe-eval'",
  "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com",
  "font-src 'self' data: https://fonts.gstatic.com",
  "img-src 'self' data: blob:",
  "media-src 'self' data: blob:",
  "connect-src 'self'",
  "worker-src 'self' blob:",
  "manifest-src 'self'",
  "object-src 'none'",
  "base-uri 'self'",
  "form-action 'self'",
  "frame-ancestors 'self'",
].join("; ");

const SECURITY_HEADERS: Record<string, string> = {
  "Content-Security-Policy": CONTENT_SECURITY_POLICY,
  "X-Content-Type-Options": "nosniff",
  "Referrer-Policy": "strict-origin-when-cross-origin",
  "Strict-Transport-Security": "max-age=31536000",
  "Permissions-Policy": "camera=(), microphone=(), geolocation=(), payment=(), usb=()",
};

export async function handle(request: Request, env: Env): Promise<Response> {
  const url = new URL(request.url);
  if (url.pathname === "/api" || url.pathname.startsWith("/api/")) {
    return withSecurityHeaders(await proxyApi(request, env, url));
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

async function proxyApi(request: Request, env: Env, url: URL): Promise<Response> {
  const path = upstreamPath(url.pathname);
  if (path === null) return json(400, { error: "bad path" });
  if (isAdminPath(path) && !request.headers.get("authorization")) {
    return json(401, { error: "unauthorized" });
  }
  if (!env.RAILWAY_URL || !env.EDGE_SECRET) {
    console.error("api proxy: RAILWAY_URL or EDGE_SECRET is not set");
    return json(502, { error: "service unavailable" });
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
    const declared = Number(request.headers.get("content-length") ?? "0");
    if (declared > MAX_BODY_BYTES) return json(413, { error: "body too large" });
    const bytes = await request.arrayBuffer();
    if (bytes.byteLength > MAX_BODY_BYTES) return json(413, { error: "body too large" });
    if (bytes.byteLength > 0) body = bytes;
  }

  const target = env.RAILWAY_URL.replace(/\/+$/, "") + path + url.search;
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
  out.set("Cache-Control", "no-store");
  return new Response(upstream.body, { status: upstream.status, statusText: upstream.statusText, headers: out });
}

// ---- static files ------------------------------------------------------------

/** The Cache-Control a static file gets, by its path. */
export function cacheControlFor(pathname: string): string {
  const path = pathname.toLowerCase();
  if (path === "/" || path.endsWith("/") || path.endsWith(".html")) return CACHE_NO_CACHE;
  if (path.endsWith(".service.worker.js") || path.endsWith(".webmanifest") || path.endsWith("manifest.json")) {
    return CACHE_NO_CACHE;
  }
  if (path.startsWith("/play/") && (path.endsWith(".wasm") || path.endsWith(".pck") || path.endsWith(".js"))) {
    return CACHE_GAME_FILES;
  }
  if (path === "/play") return CACHE_NO_CACHE;
  return CACHE_OTHER;
}

/** /play/<name>.wasm from its gzipped copy, or null when there is none. */
async function serveGzippedWasm(request: Request, env: Env, url: URL): Promise<Response | null> {
  const gzUrl = new URL(url.pathname + ".gz", url.origin);
  const packed = await env.ASSETS.fetch(new Request(gzUrl.toString(), request));
  if (packed.status !== 200 && packed.status !== 304) return null;
  const headers = new Headers(packed.headers);
  headers.set("Content-Type", "application/wasm");
  headers.set("Cache-Control", CACHE_GAME_FILES);
  headers.append("Vary", "Accept-Encoding");
  if (packed.status === 304) {
    return withSecurityHeaders(new Response(null, { status: 304, headers }));
  }
  const acceptsGzip = /\bgzip\b/i.test(request.headers.get("accept-encoding") ?? "");
  if (acceptsGzip) {
    headers.set("Content-Encoding", "gzip");
    return withSecurityHeaders(
      new Response(request.method === "HEAD" ? null : packed.body, { status: 200, headers, encodeBody: "manual" }),
    );
  }
  headers.delete("Content-Length");
  headers.delete("Content-Encoding");
  const plain = packed.body ? packed.body.pipeThrough(new DecompressionStream("gzip")) : null;
  return withSecurityHeaders(new Response(request.method === "HEAD" ? null : plain, { status: 200, headers }));
}

async function serveAsset(request: Request, env: Env, url: URL): Promise<Response> {
  if (url.pathname.startsWith("/play/") && url.pathname.toLowerCase().endsWith(".wasm")) {
    const gz = await serveGzippedWasm(request, env, url);
    if (gz) return gz;
  }
  const asset = await env.ASSETS.fetch(request);
  const res = new Response(asset.body, asset);
  if (asset.status === 200 || asset.status === 304) {
    res.headers.set("Cache-Control", cacheControlFor(url.pathname));
  } else {
    res.headers.set("Cache-Control", CACHE_NO_CACHE);
  }
  const lower = url.pathname.toLowerCase();
  if (lower.endsWith(".wasm")) res.headers.set("Content-Type", "application/wasm");
  if (lower.endsWith(".pck") && !res.headers.get("Content-Type")) res.headers.set("Content-Type", "application/octet-stream");
  return withSecurityHeaders(res);
}

function withSecurityHeaders(res: Response): Response {
  for (const [name, value] of Object.entries(SECURITY_HEADERS)) res.headers.set(name, value);
  return res;
}
