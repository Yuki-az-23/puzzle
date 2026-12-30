import { brotliCompressSync, gzipSync } from "node:zlib";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import worker from "../src/worker";
import {
  CACHE_NO_CACHE,
  CACHE_OTHER,
  CSP_API,
  CSP_GAME,
  CSP_PAGE,
  MAX_BODY_BYTES,
  UPSTREAM_TIMEOUT_MS,
  acceptsEncoding,
  cacheControlFor,
  canonicalHtmlPath,
  contentSecurityPolicyFor,
  readCapped,
  type Env,
} from "../src/site";

const ORIGIN = "https://equilibrium.solorpunk.com";

type Call = { url: string; init: RequestInit };

const WASM_BYTES = new Uint8Array([0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00]);
const WASM_GZ = new Uint8Array(gzipSync(WASM_BYTES));
const WASM_BR = new Uint8Array(brotliCompressSync(WASM_BYTES));

/** An environment whose assets hold a packed copy of every game file: gz, br, both or none. */
function makeEnv(overrides: Partial<Env> = {}, gz: Uint8Array | null = null, br: Uint8Array | null = null) {
  const assetCalls: Request[] = [];
  const assets = {
    fetch: vi.fn(async (req: Request) => {
      assetCalls.push(req);
      const path = new URL(req.url).pathname;
      if (path.endsWith(".gz") || path.endsWith(".br")) {
        const kind = path.slice(-2);
        const copy = kind === "gz" ? gz : br;
        const etag = `"${kind}"`;
        if (!copy) return new Response("<h1>404</h1>", { status: 404, headers: { "Content-Type": "text/html" } });
        if (req.headers.get("if-none-match") === etag) return new Response(null, { status: 304, headers: { ETag: etag } });
        return new Response(copy, { status: 200, headers: { "Content-Type": "application/gzip", ETag: etag } });
      }
      if (path === "/missing") return new Response("<h1>404</h1>", { status: 404, headers: { "Content-Type": "text/html" } });
      return new Response("file:" + path, { status: 200, headers: { "Content-Type": "application/octet-stream", ETag: '"abc"' } });
    }),
  };
  const env = {
    ASSETS: assets as unknown as Fetcher,
    RAILWAY_URL: "https://api.internal.example/",
    EDGE_SECRET: "edge-secret-value",
    ...overrides,
  } as Env;
  return { env, assetCalls };
}

let calls: Call[];
let upstream: (url: string, init: RequestInit) => Promise<Response>;

beforeEach(() => {
  calls = [];
  upstream = async () =>
    new Response(JSON.stringify({ ok: true }), {
      status: 200,
      headers: { "Content-Type": "application/json", "Set-Cookie": "session=1", "X-Powered-By": "Hono" },
    });
  vi.stubGlobal("fetch", vi.fn(async (url: string, init: RequestInit) => {
    calls.push({ url, init });
    return upstream(url, init);
  }));
});

afterEach(() => {
  vi.unstubAllGlobals();
  vi.useRealTimers();
});

function call(path: string, init: RequestInit = {}, env?: Env) {
  const e = env ?? makeEnv().env;
  return worker.fetch(new Request(ORIGIN + path, init), e, {} as ExecutionContext);
}

describe("/api proxy", () => {
  it("strips /api and keeps method, body and query", async () => {
    const body = JSON.stringify({ contact: "a@b.c", device: "desktop", reader: false, motion: false, colour: false });
    const res = await call("/api/signup?x=1", { method: "POST", body, headers: { "Content-Type": "application/json" } });
    expect(res.status).toBe(200);
    expect(calls).toHaveLength(1);
    expect(calls[0].url).toBe("https://api.internal.example/signup?x=1");
    expect(calls[0].init.method).toBe("POST");
    expect(new TextDecoder().decode(calls[0].init.body as ArrayBuffer)).toBe(body);
    const h = new Headers(calls[0].init.headers);
    expect(h.get("content-type")).toBe("application/json");
  });

  it("adds the edge secret and the client IP, overwriting browser values", async () => {
    await call("/api/events/attempt", {
      method: "POST",
      body: "{}",
      headers: { "CF-Connecting-IP": "203.0.113.9", "X-Edge-Secret": "forged", "X-Client-IP": "1.1.1.1" },
    });
    const h = new Headers(calls[0].init.headers);
    expect(h.get("x-edge-secret")).toBe("edge-secret-value");
    expect(h.get("x-client-ip")).toBe("203.0.113.9");
  });

  it("never forwards cookies or unlisted headers, and drops Set-Cookie", async () => {
    const res = await call("/api/signup", {
      method: "DELETE",
      body: JSON.stringify({ token: "t" }),
      headers: { Cookie: "a=b", "X-Forwarded-Host": "evil", "Content-Type": "application/json" },
    });
    const h = new Headers(calls[0].init.headers);
    expect(h.get("cookie")).toBeNull();
    expect(h.get("x-forwarded-host")).toBeNull();
    expect(calls[0].init.method).toBe("DELETE");
    expect(res.headers.get("set-cookie")).toBeNull();
    expect(res.headers.get("x-powered-by")).toBeNull();
    expect(res.headers.get("cache-control")).toBe("no-store");
    expect(res.headers.get("x-content-type-options")).toBe("nosniff");
  });

  it("passes the upstream status and body through", async () => {
    upstream = async () => new Response(null, { status: 204 });
    const res = await call("/api/testers/0b3c6a8e-6c1f-4f8e-9d1e-3a2b1c0d9e8f", { method: "DELETE" });
    expect(res.status).toBe(204);
    expect(calls[0].url).toBe("https://api.internal.example/testers/0b3c6a8e-6c1f-4f8e-9d1e-3a2b1c0d9e8f");
    expect(calls[0].init.body).toBeUndefined();
  });

  it("answers 404 for /api/admin and never forwards it, with or without Authorization", async () => {
    for (const path of ["/api/admin/testers", "/api/admin", "/api//admin/levels", "/api/ADMIN/levels", "/api/%61dmin/levels", "/api/admin/attempts/42"]) {
      for (const headers of [{}, { Authorization: "Bearer tok" }]) {
        const res = await call(path, { headers });
        expect(res.status, path).toBe(404);
        expect(await res.json()).toEqual({ error: "not found" });
      }
    }
    expect(calls).toHaveLength(0);
  });

  it("never forwards an Authorization header", async () => {
    await call("/api/signup", { method: "POST", body: "{}", headers: { Authorization: "Bearer tok" } });
    expect(new Headers(calls[0].init.headers).get("authorization")).toBeNull();
  });

  it("answers 502 JSON when the upstream fails", async () => {
    upstream = async () => {
      throw new TypeError("network down");
    };
    const res = await call("/api/signup", { method: "POST", body: "{}" });
    expect(res.status).toBe(502);
    expect(res.headers.get("content-type")).toContain("application/json");
    expect(await res.json()).toEqual({ error: "upstream unavailable" });
  });

  it("gives the upstream 10 seconds, then answers 502", async () => {
    expect(UPSTREAM_TIMEOUT_MS).toBe(10_000);
    const controller = new AbortController();
    const timeout = vi.spyOn(AbortSignal, "timeout").mockReturnValue(controller.signal);
    upstream = (_url, init) =>
      new Promise((_resolve, reject) => {
        init.signal?.addEventListener("abort", () => reject(init.signal?.reason));
      });
    const pending = call("/api/signup", { method: "POST", body: "{}" });
    await vi.waitFor(() => expect(calls).toHaveLength(1));
    expect(timeout).toHaveBeenCalledWith(10_000);
    controller.abort(new DOMException("timed out", "TimeoutError"));
    const res = await pending;
    expect(res.status).toBe(502);
    expect(await res.json()).toEqual({ error: "upstream timed out" });
  });

  it("answers 502 when the secrets are missing", async () => {
    const { env } = makeEnv({ RAILWAY_URL: undefined });
    const res = await call("/api/signup", { method: "POST", body: "{}" }, env);
    expect(res.status).toBe(502);
    expect(calls).toHaveLength(0);
  });

  it("refuses bodies over 256 KiB", async () => {
    const big = "x".repeat(MAX_BODY_BYTES + 1);
    const res = await call("/api/events/attempt", { method: "POST", body: big });
    expect(res.status).toBe(413);
    expect(calls).toHaveLength(0);
  });

  /** A body stream of endless 64 KiB chunks; `pulls` counts what was read. */
  function endless() {
    const state = { pulls: 0, cancelled: false };
    const stream = new ReadableStream<Uint8Array>({
      pull(controller) {
        state.pulls += 1;
        controller.enqueue(new Uint8Array(64 * 1024));
      },
      cancel() {
        state.cancelled = true;
      },
    });
    return { stream, state };
  }

  it("stops reading a chunked body without Content-Length once it passes 256 KiB", async () => {
    const { stream, state } = endless();
    const req = new Request(ORIGIN + "/api/events/attempt", {
      method: "POST",
      body: stream,
      duplex: "half",
    } as RequestInit);
    expect(req.headers.get("content-length")).toBeNull();
    const res = await worker.fetch(req, makeEnv().env, {} as ExecutionContext);
    expect(res.status).toBe(413);
    expect(calls).toHaveLength(0);
    expect(state.cancelled).toBe(true);
    expect(state.pulls).toBeLessThanOrEqual(MAX_BODY_BYTES / (64 * 1024) + 2);
  });

  it("treats a non-numeric Content-Length as unknown and still counts", async () => {
    const { stream, state } = endless();
    const fake = {
      url: ORIGIN + "/api/events/attempt",
      method: "POST",
      headers: new Headers({ "content-length": "abc" }),
      body: stream,
    } as unknown as Request;
    const res = await worker.fetch(fake, makeEnv().env, {} as ExecutionContext);
    expect(res.status).toBe(413);
    expect(state.cancelled).toBe(true);
    expect(calls).toHaveLength(0);
  });

  it("readCapped keeps a body at the limit and refuses one byte more", async () => {
    const exact = new Blob([new Uint8Array(MAX_BODY_BYTES)]).stream();
    expect((await readCapped(exact, MAX_BODY_BYTES))?.byteLength).toBe(MAX_BODY_BYTES);
    const over = new Blob([new Uint8Array(MAX_BODY_BYTES + 1)]).stream();
    expect(await readCapped(over, MAX_BODY_BYTES)).toBeNull();
    expect((await readCapped(null, MAX_BODY_BYTES))?.byteLength).toBe(0);
  });

  it("gives API answers a policy that loads nothing", async () => {
    const res = await call("/api/signup", { method: "POST", body: "{}" });
    expect(res.headers.get("content-security-policy")).toBe(CSP_API);
    const refused = await call("/api/admin/testers");
    expect(refused.headers.get("content-security-policy")).toBe(CSP_API);
  });
});

describe("/api/public: the public totals, cached at the edge", () => {
  const DAY = "public, max-age=86400";

  function totalsUpstream() {
    upstream = async (url) =>
      url.includes("/public/")
        ? new Response("month,level\r\n2027-02,3\r\n", {
            status: 200,
            headers: { "Content-Type": "text/csv; charset=utf-8", "Cache-Control": DAY, "Set-Cookie": "session=1" },
          })
        : new Response(JSON.stringify({ ok: true }), {
            status: 200,
            headers: { "Content-Type": "application/json", "Cache-Control": DAY },
          });
  }

  /** A stand-in for caches.default, backed by a Map keyed by URL. */
  function stubCaches() {
    const stored = new Map<string, Response>();
    const keyOf = (key: Request | string) => (typeof key === "string" ? key : key.url);
    const cache = {
      match: vi.fn(async (key: Request | string) => stored.get(keyOf(key))?.clone()),
      put: vi.fn(async (key: Request | string, res: Response) => {
        stored.set(keyOf(key), res);
      }),
    };
    vi.stubGlobal("caches", { default: cache });
    return { stored, cache };
  }

  function withCtx() {
    const pending: Promise<unknown>[] = [];
    const ctx = { waitUntil: (p: Promise<unknown>) => void pending.push(p) } as unknown as ExecutionContext;
    const get = (path: string, init: RequestInit = {}) => worker.fetch(new Request(ORIGIN + path, init), makeEnv().env, ctx);
    return { pending, get };
  }

  it("asks the upstream once for two requests and keeps the day of cache", async () => {
    totalsUpstream();
    const { stored, cache } = stubCaches();
    const { pending, get } = withCtx();

    const first = await get("/api/public/totals.csv");
    expect(first.status).toBe(200);
    expect(first.headers.get("cache-control")).toBe(DAY);
    expect(await first.text()).toBe("month,level\r\n2027-02,3\r\n");
    expect(pending).toHaveLength(1);
    await Promise.all(pending);
    expect(stored.size).toBe(1);

    const second = await get("/api/public/totals.csv");
    expect(second.status).toBe(200);
    expect(second.headers.get("cache-control")).toBe(DAY);
    expect(second.headers.get("content-type")).toBe("text/csv; charset=utf-8");
    expect(await second.text()).toBe("month,level\r\n2027-02,3\r\n");
    expect(calls).toHaveLength(1);
    expect(calls[0].url).toBe("https://api.internal.example/public/totals.csv");
    expect(new Headers(calls[0].init.headers).get("x-edge-secret")).toBe("edge-secret-value");
    // Both answers carry the API policy, and nothing of the upstream's cookies.
    for (const res of [first, second]) {
      expect(res.headers.get("content-security-policy")).toBe(CSP_API);
      expect(res.headers.get("x-content-type-options")).toBe("nosniff");
      expect(res.headers.get("set-cookie")).toBeNull();
    }
    expect([...stored.values()][0].headers.get("set-cookie")).toBeNull();
    expect(cache.put).toHaveBeenCalledTimes(1);
  });

  it("stores one copy whatever the query says", async () => {
    totalsUpstream();
    const { stored } = stubCaches();
    const { pending, get } = withCtx();
    await get("/api/public/totals.csv?x=1");
    await Promise.all(pending);
    await get("/api/public/totals.csv?x=2");
    await get("/api//public/totals.csv");
    expect(calls).toHaveLength(1);
    expect(calls[0].url).toBe("https://api.internal.example/public/totals.csv");
    expect(stored.size).toBe(1);
  });

  it("is a plain proxy where there is no cache and no waitUntil", async () => {
    totalsUpstream();
    for (let i = 0; i < 2; i++) {
      const res = await call("/api/public/totals.csv");
      expect(res.status).toBe(200);
      expect(res.headers.get("cache-control")).toBe(DAY);
      expect(await res.text()).toBe("month,level\r\n2027-02,3\r\n");
    }
    expect(calls).toHaveLength(2);
  });

  it("awaits the store where there is a cache but no waitUntil", async () => {
    totalsUpstream();
    const { stored } = stubCaches();
    expect((await call("/api/public/totals.json")).headers.get("cache-control")).toBe(DAY);
    expect(stored.size).toBe(1);
    expect((await call("/api/public/totals.json")).status).toBe(200);
    expect(calls).toHaveLength(1);
  });

  it("still answers when the cache fails", async () => {
    totalsUpstream();
    const failing = { match: vi.fn(async () => { throw new Error("cache down"); }), put: vi.fn(async () => { throw new Error("cache down"); }) };
    vi.stubGlobal("caches", { default: failing });
    const { pending, get } = withCtx();
    const res = await get("/api/public/totals.csv");
    expect(res.status).toBe(200);
    expect(res.headers.get("cache-control")).toBe(DAY);
    await expect(Promise.all(pending)).resolves.toBeDefined();
  });

  it("never stores a refusal or an error, and never caches them", async () => {
    const { stored } = stubCaches();
    const { pending, get } = withCtx();
    for (const status of [403, 404, 429, 500]) {
      upstream = async () => new Response(JSON.stringify({ error: "no" }), { status, headers: { "Cache-Control": DAY } });
      const res = await get("/api/public/totals.csv");
      expect(res.status).toBe(status);
      expect(res.headers.get("cache-control")).toBe("no-store");
    }
    // A 200 that does not say it may be cached is not stored either.
    upstream = async () => new Response("x", { status: 200 });
    expect((await get("/api/public/totals.csv")).headers.get("cache-control")).toBe("no-store");
    await Promise.all(pending);
    expect(stored.size).toBe(0);
  });

  it("caches only GET under /public/: every other /api answer stays no-store", async () => {
    totalsUpstream();
    const { stored, cache } = stubCaches();
    const { pending, get } = withCtx();
    expect((await get("/api/health")).headers.get("cache-control")).toBe("no-store");
    expect((await get("/api/publicity")).headers.get("cache-control")).toBe("no-store");
    expect((await get("/api/events/public/x")).headers.get("cache-control")).toBe("no-store");
    const post = await get("/api/public/totals.csv", { method: "POST", body: "{}" });
    expect(post.headers.get("cache-control")).toBe("no-store");
    await Promise.all(pending);
    expect(stored.size).toBe(0);
    expect(cache.match).not.toHaveBeenCalled();
    expect(calls).toHaveLength(4);
  });
});

describe("static files", () => {
  it("serves assets through the binding with security headers", async () => {
    const { env, assetCalls } = makeEnv();
    const res = await call("/", {}, env);
    expect(res.status).toBe(200);
    expect(assetCalls).toHaveLength(1);
    expect(calls).toHaveLength(0);
    expect(res.headers.get("cache-control")).toBe(CACHE_NO_CACHE);
    expect(res.headers.get("referrer-policy")).toBe("strict-origin-when-cross-origin");
    expect(res.headers.get("x-content-type-options")).toBe("nosniff");
    const csp = res.headers.get("content-security-policy") ?? "";
    expect(csp).toBe(CSP_PAGE);
    expect(csp).toContain("https://fonts.googleapis.com");
    expect(csp).toContain("https://fonts.gstatic.com");
    expect(res.headers.get("etag")).toBe('"abc"');
  });

  it("allows eval and WebAssembly only under /play/", async () => {
    for (const path of ["/", "/index.html", "/missing", "/play-not-really/x.js"]) {
      const csp = (await call(path)).headers.get("content-security-policy") ?? "";
      expect(csp, path).toBe(CSP_PAGE);
      expect(csp, path).not.toContain("unsafe-eval");
    }
    for (const path of ["/play/", "/play/index.html", "/play/index.js", "/play/index.wasm"]) {
      const csp = (await call(path)).headers.get("content-security-policy") ?? "";
      expect(csp, path).toBe(CSP_GAME);
      expect(csp, path).toContain("'unsafe-eval'");
      expect(csp, path).toContain("'wasm-unsafe-eval'");
    }
    expect(contentSecurityPolicyFor("/PLAY/index.js")).toBe(CSP_GAME);
    expect(contentSecurityPolicyFor("/api/signup")).toBe(CSP_API);
    expect(CSP_PAGE).not.toContain("wasm-unsafe-eval");
  });

  it("makes every game file revalidate, because their names are not hashed", async () => {
    for (const path of [
      "/play/index.wasm",
      "/play/index.pck",
      "/play/index.js",
      "/play/index.audio.worklet.js",
      "/play/index.audio.position.worklet.js",
      "/play/index.icon.png",
    ]) {
      const res = await call(path);
      expect(res.headers.get("cache-control"), path).toBe(CACHE_NO_CACHE);
    }
    expect((await call("/play/index.wasm")).headers.get("content-type")).toBe("application/wasm");
  });

  it("never caches the HTML pages, the service worker or the manifest", async () => {
    for (const path of ["/", "/index.html", "/play/", "/play/index.html", "/play/index.service.worker.js", "/play/index.manifest.json"]) {
      expect((await call(path)).headers.get("cache-control"), path).toBe(CACHE_NO_CACHE);
    }
  });

  /** A request as the edge hands it over: Accept-Encoding rewritten, the browser's own in cf. */
  function fromBrowser(path: string, own: string, env: Env, init: RequestInit = {}) {
    const request = new Request(ORIGIN + path, { ...init, headers: { ...init.headers, "Accept-Encoding": "gzip, br" } });
    Object.defineProperty(request, "cf", { value: { clientAcceptEncoding: own } });
    return worker.fetch(request, env, {} as ExecutionContext);
  }
  const paths = (requests: Request[]) => requests.map((r) => new URL(r.url).pathname);

  it("serves the engine and the game package as Brotli, packed as they are", async () => {
    for (const [path, type] of [["/play/index.wasm", "application/wasm"], ["/play/index.pck", "application/octet-stream"]]) {
      const { env, assetCalls } = makeEnv({}, WASM_GZ, WASM_BR);
      const res = await fromBrowser(path, "gzip, deflate, br, zstd", env);
      expect(res.status, path).toBe(200);
      expect(paths(assetCalls)).toEqual([path + ".br"]);
      expect(res.headers.get("content-encoding"), path).toBe("br");
      expect(res.headers.get("content-type"), path).toBe(type);
      expect(res.headers.get("cache-control"), path).toBe(CACHE_NO_CACHE);
      expect(res.headers.get("vary"), path).toContain("Accept-Encoding");
      expect(res.headers.get("x-content-type-options"), path).toBe("nosniff");
      expect(res.headers.get("etag"), path).toBe('"br"');
      expect(new Uint8Array(await res.arrayBuffer()), path).toEqual(WASM_BR);
    }
  });

  it("serves gzip to a browser that takes no Brotli, whatever the edge wrote into the header", async () => {
    for (const own of ["gzip, deflate", "gzip, br;q=0"]) {
      const { env, assetCalls } = makeEnv({}, WASM_GZ, WASM_BR);
      const res = await fromBrowser("/play/index.wasm", own, env);
      expect(paths(assetCalls), own).toEqual(["/play/index.wasm.gz"]);
      expect(res.headers.get("content-encoding"), own).toBe("gzip");
      expect(res.headers.get("content-type"), own).toBe("application/wasm");
      expect(new Uint8Array(await res.arrayBuffer()), own).toEqual(WASM_GZ);
    }
  });

  it("goes by the request's own header where there is no edge (wrangler dev)", async () => {
    const { env, assetCalls } = makeEnv({}, WASM_GZ, WASM_BR);
    const res = await call("/play/index.wasm", { headers: { "Accept-Encoding": "br" } }, env);
    expect(paths(assetCalls)).toEqual(["/play/index.wasm.br"]);
    expect(res.headers.get("content-encoding")).toBe("br");
  });

  it("unpacks both files for a browser that accepts neither", async () => {
    for (const path of ["/play/index.wasm", "/play/index.pck"]) {
      const { env } = makeEnv({}, WASM_GZ, WASM_BR);
      const res = await fromBrowser(path, "identity", env);
      expect(res.headers.get("content-encoding"), path).toBeNull();
      expect(res.headers.get("content-length"), path).toBeNull();
      expect(new Uint8Array(await res.arrayBuffer()), path).toEqual(WASM_BYTES);
    }
  });

  it("answers a revalidation of either copy with 304", async () => {
    for (const [own, etag] of [["gzip, br", '"br"'], ["gzip", '"gz"']]) {
      const { env } = makeEnv({}, WASM_GZ, WASM_BR);
      const res = await fromBrowser("/play/index.wasm", own, env, { headers: { "If-None-Match": etag } });
      expect(res.status, own).toBe(304);
      expect(res.headers.get("cache-control"), own).toBe(CACHE_NO_CACHE);
    }
  });

  it("sends no body to a HEAD request", async () => {
    const { env } = makeEnv({}, WASM_GZ, WASM_BR);
    const res = await fromBrowser("/play/index.wasm", "gzip, br", env, { method: "HEAD" });
    expect(res.status).toBe(200);
    expect(res.headers.get("content-encoding")).toBe("br");
    expect((await res.arrayBuffer()).byteLength).toBe(0);
  });

  it("falls back to gzip and then to the plain file when the packed copies are missing", async () => {
    const old = makeEnv({}, WASM_GZ);
    expect((await fromBrowser("/play/index.wasm", "gzip, br", old.env)).headers.get("content-encoding")).toBe("gzip");
    for (const path of ["/play/index.wasm", "/play/index.pck"]) {
      const { env, assetCalls } = makeEnv();
      const res = await fromBrowser(path, "gzip, br", env);
      expect(res.status, path).toBe(200);
      expect(paths(assetCalls), path).toEqual([path + ".br", path + ".gz", path]);
      expect(res.headers.get("content-encoding"), path).toBeNull();
      expect(await res.text(), path).toBe("file:" + path);
    }
  });

  it("reads an Accept-Encoding value", () => {
    expect(acceptsEncoding("gzip, deflate, br", "br")).toBe(true);
    expect(acceptsEncoding("GZIP;q=0.8, BR;q=1.0", "br")).toBe(true);
    expect(acceptsEncoding("gzip, br;q=0", "br")).toBe(false);
    expect(acceptsEncoding("gzip, br; q=0.0", "br")).toBe(false);
    expect(acceptsEncoding("gzip, brotli", "br")).toBe(false);
    expect(acceptsEncoding("", "gzip")).toBe(false);
  });

  it("serves the game's HTML files by name with 200, not the assets layer's redirect", async () => {
    // The assets layer (html_handling auto-trailing-slash) redirects *.html,
    // and a redirect cannot answer the installed PWA's start. The offline
    // page's file is still deployed and keeps its 200, though the game's
    // service worker no longer asks for it (it carries the page itself).
    const assetCalls: string[] = [];
    const assets = {
      fetch: vi.fn(async (req: Request) => {
        const path = new URL(req.url).pathname;
        assetCalls.push(path);
        if (path.endsWith(".html")) {
          const to = path.endsWith("/index.html") ? path.slice(0, -"index.html".length) : path.slice(0, -".html".length);
          return new Response(null, { status: 307, headers: { Location: to } });
        }
        return new Response("page:" + path, { status: 200, headers: { "Content-Type": "text/html" } });
      }),
    };
    const env = { ...makeEnv().env, ASSETS: assets as unknown as Fetcher };
    for (const [path, canonical] of [
      ["/play/index.html", "/play/"],
      ["/play/index.offline.html", "/play/index.offline"],
    ]) {
      const res = await call(path, {}, env);
      expect(res.status, path).toBe(200);
      expect(res.headers.get("location")).toBeNull();
      expect(await res.text()).toBe("page:" + canonical);
      expect(res.headers.get("cache-control")).toBe(CACHE_NO_CACHE);
      expect(res.headers.get("content-security-policy")).toBe(CSP_GAME);
    }
    expect(assetCalls).toEqual(["/play/", "/play/index.offline"]);
    expect((await call("/play/", {}, env)).status).toBe(200);
  });

  it("maps game HTML names to their canonical asset paths", () => {
    expect(canonicalHtmlPath("/play/index.html")).toBe("/play/");
    expect(canonicalHtmlPath("/play/index.offline.html")).toBe("/play/index.offline");
    expect(canonicalHtmlPath("/play/")).toBeNull();
    expect(canonicalHtmlPath("/play/index.js")).toBeNull();
    expect(canonicalHtmlPath("/index.html")).toBeNull();
  });

  it("does not cache a 404", async () => {
    const res = await call("/missing");
    expect(res.status).toBe(404);
    expect(res.headers.get("cache-control")).toBe(CACHE_NO_CACHE);
  });

  it("maps paths to cache rules", () => {
    expect(cacheControlFor("/play/index.icon.png")).toBe(CACHE_NO_CACHE);
    expect(cacheControlFor("/play/INDEX.WASM")).toBe(CACHE_NO_CACHE);
    expect(cacheControlFor("/favicon.png")).toBe(CACHE_OTHER);
    expect(cacheControlFor("/404.html")).toBe(CACHE_NO_CACHE);
  });
});
