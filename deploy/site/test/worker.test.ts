import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import worker from "../src/worker";
import {
  CACHE_GAME_FILES,
  CACHE_NO_CACHE,
  CACHE_OTHER,
  MAX_BODY_BYTES,
  UPSTREAM_TIMEOUT_MS,
  cacheControlFor,
  type Env,
} from "../src/site";

const ORIGIN = "https://equilibrium.solorpunk.com";

type Call = { url: string; init: RequestInit };

const WASM_BYTES = new Uint8Array([0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00]);

function makeEnv(overrides: Partial<Env> = {}, gz: Uint8Array | null = null) {
  const assetCalls: Request[] = [];
  const assets = {
    fetch: vi.fn(async (req: Request) => {
      assetCalls.push(req);
      const path = new URL(req.url).pathname;
      if (path.endsWith(".gz")) {
        if (!gz) return new Response("<h1>404</h1>", { status: 404, headers: { "Content-Type": "text/html" } });
        if (req.headers.get("if-none-match") === '"gz"') return new Response(null, { status: 304, headers: { ETag: '"gz"' } });
        return new Response(gz, { status: 200, headers: { "Content-Type": "application/gzip", ETag: '"gz"' } });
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

  it("refuses /api/admin without an Authorization header", async () => {
    for (const path of ["/api/admin/testers", "/api/admin", "/api//admin/levels", "/api/ADMIN/levels", "/api/%61dmin/levels"]) {
      const res = await call(path);
      expect(res.status, path).toBe(401);
      expect(await res.json()).toEqual({ error: "unauthorized" });
    }
    expect(calls).toHaveLength(0);
  });

  it("forwards /api/admin with an Authorization header", async () => {
    const res = await call("/api/admin/attempts/42", { headers: { Authorization: "Bearer tok" } });
    expect(res.status).toBe(200);
    expect(calls[0].url).toBe("https://api.internal.example/admin/attempts/42");
    expect(new Headers(calls[0].init.headers).get("authorization")).toBe("Bearer tok");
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
    expect(csp).toContain("https://fonts.googleapis.com");
    expect(csp).toContain("https://fonts.gstatic.com");
    expect(csp).toContain("'wasm-unsafe-eval'");
    expect(csp).toContain("'unsafe-eval'");
    expect(res.headers.get("etag")).toBe('"abc"');
  });

  it("caches game files for an hour with revalidation, never immutable", async () => {
    for (const path of ["/play/index.wasm", "/play/index.pck", "/play/index.js"]) {
      const res = await call(path);
      expect(res.headers.get("cache-control"), path).toBe(CACHE_GAME_FILES);
      expect(res.headers.get("cache-control")).not.toContain("immutable");
    }
    expect((await call("/play/index.wasm")).headers.get("content-type")).toBe("application/wasm");
  });

  it("never caches the HTML pages, the service worker or the manifest", async () => {
    for (const path of ["/", "/index.html", "/play/", "/play/index.html", "/play/index.service.worker.js", "/play/index.manifest.json"]) {
      expect((await call(path)).headers.get("cache-control"), path).toBe(CACHE_NO_CACHE);
    }
  });

  it("serves the engine from its gzipped copy with Content-Encoding: gzip", async () => {
    const packed = new Uint8Array(await new Response(
      new Blob([WASM_BYTES]).stream().pipeThrough(new CompressionStream("gzip")),
    ).arrayBuffer());
    const { env, assetCalls } = makeEnv({}, packed);
    const res = await call("/play/index.wasm", { headers: { "Accept-Encoding": "gzip, deflate, br" } }, env);
    expect(res.status).toBe(200);
    expect(new URL(assetCalls[0].url).pathname).toBe("/play/index.wasm.gz");
    expect(res.headers.get("content-encoding")).toBe("gzip");
    expect(res.headers.get("content-type")).toBe("application/wasm");
    expect(res.headers.get("cache-control")).toBe(CACHE_GAME_FILES);
    expect(res.headers.get("vary")).toContain("Accept-Encoding");
    expect(res.headers.get("x-content-type-options")).toBe("nosniff");
    expect(new Uint8Array(await res.arrayBuffer())).toEqual(packed);
  });

  it("unpacks the engine for a browser that does not accept gzip", async () => {
    const packed = new Uint8Array(await new Response(
      new Blob([WASM_BYTES]).stream().pipeThrough(new CompressionStream("gzip")),
    ).arrayBuffer());
    const { env } = makeEnv({}, packed);
    const res = await call("/play/index.wasm", { headers: { "Accept-Encoding": "identity" } }, env);
    expect(res.headers.get("content-encoding")).toBeNull();
    expect(new Uint8Array(await res.arrayBuffer())).toEqual(WASM_BYTES);
  });

  it("answers a revalidation of the engine with 304", async () => {
    const { env } = makeEnv({}, new Uint8Array([1]));
    const res = await call("/play/index.wasm", { headers: { "If-None-Match": '"gz"', "Accept-Encoding": "gzip" } }, env);
    expect(res.status).toBe(304);
    expect(res.headers.get("cache-control")).toBe(CACHE_GAME_FILES);
  });

  it("falls back to a plain .wasm when there is no .gz", async () => {
    const { env, assetCalls } = makeEnv();
    const res = await call("/play/index.wasm", { headers: { "Accept-Encoding": "gzip" } }, env);
    expect(res.status).toBe(200);
    expect(assetCalls.map((r) => new URL(r.url).pathname)).toEqual(["/play/index.wasm.gz", "/play/index.wasm"]);
    expect(res.headers.get("content-encoding")).toBeNull();
    expect(await res.text()).toBe("file:/play/index.wasm");
  });

  it("does not cache a 404", async () => {
    const res = await call("/missing");
    expect(res.status).toBe(404);
    expect(res.headers.get("cache-control")).toBe(CACHE_NO_CACHE);
  });

  it("maps paths to cache rules", () => {
    expect(cacheControlFor("/play/index.icon.png")).toBe(CACHE_OTHER);
    expect(cacheControlFor("/play/INDEX.WASM")).toBe(CACHE_GAME_FILES);
    expect(cacheControlFor("/404.html")).toBe(CACHE_NO_CACHE);
  });
});
