// Runs src/play-sw.js (the /play/ service worker) against fakes of the worker
// globals: self, caches, clients and fetch.
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { describe, expect, it, vi } from "vitest";

const SOURCE = readFileSync(fileURLToPath(new URL("../src/play-sw.js", import.meta.url)), "utf8");
const SCOPE = "https://equilibrium.solorpunk.com/play/";

class FakeCache {
  entries = new Map<string, Response>();
  puts: string[] = [];
  constructor(private readonly net: (req: Request) => Promise<Response>) {}
  async match(name: string) {
    const r = this.entries.get(name);
    return r ? r.clone() : undefined;
  }
  async put(name: string, response: Response) {
    this.puts.push(name);
    this.entries.set(name, new Response(await response.arrayBuffer(), { status: response.status }));
  }
  async add(name: string) {
    const response = await this.net(new Request(SCOPE + name));
    if (!response.ok) throw new TypeError("add failed");
    await this.put(name, response);
  }
}

type Tab = { url: string; navigate?: ReturnType<typeof vi.fn> };

const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

function load(opts: { godotCaches?: string[]; tabs?: Tab[]; preload?: boolean } = {}) {
  const handlers: Record<string, (event: unknown) => void> = {};
  const net = vi.fn(async (_req: Request): Promise<Response> => new Response("net", { status: 200 }));
  const stores = new Map<string, FakeCache>();
  for (const key of opts.godotCaches ?? []) stores.set(key, new FakeCache((r) => net(r)));
  const caches = {
    open: vi.fn(async (name: string) => {
      if (!stores.has(name)) stores.set(name, new FakeCache((r) => net(r)));
      return stores.get(name)!;
    }),
    keys: vi.fn(async () => [...stores.keys()]),
    delete: vi.fn(async (name: string) => stores.delete(name)),
  };
  const tabs = opts.tabs ?? [];
  const navigationPreload = { disable: vi.fn(async () => undefined) };
  const self = {
    registration: { scope: SCOPE, ...(opts.preload === false ? {} : { navigationPreload }) },
    addEventListener: (type: string, fn: (event: unknown) => void) => {
      handlers[type] = fn;
    },
    skipWaiting: vi.fn(async () => undefined),
    clients: { claim: vi.fn(async () => undefined), matchAll: vi.fn(async () => tabs) },
  };
  new Function("self", "caches", "fetch", SOURCE)(self, caches, (req: Request) => net(req));

  const game = () => stores.get("Equilibrium-play") ?? null;

  /** Runs a lifecycle event; resolves once its waitUntil promises settle. */
  async function lifecycle(type: "install" | "activate") {
    const waits: Promise<unknown>[] = [];
    handlers[type]({ waitUntil: (p: Promise<unknown>) => waits.push(p) });
    await Promise.all(waits);
  }

  /** Dispatches a fetch; resolves to the response, or null when the worker left it alone. */
  async function request(url: string, init: RequestInit & { navigate?: boolean } = {}) {
    const req = new Request(url, init);
    if (init.navigate) Object.defineProperty(req, "mode", { value: "navigate" });
    let answer: Promise<Response> | null = null;
    handlers.fetch({
      request: req,
      respondWith: (p: Promise<Response>) => {
        answer = p;
      },
      waitUntil: () => undefined,
    });
    if (answer === null) return null;
    return await answer;
  }

  return { self, net, caches, stores, game, lifecycle, request, navigationPreload };
}

describe("play service worker", () => {
  it("answers the start page from the network", async () => {
    const sw = load();
    sw.net.mockImplementation(async () => new Response("new page", { status: 200 }));
    expect(await (await sw.request(SCOPE, { navigate: true }))!.text()).toBe("new page");
    expect(await (await sw.request(SCOPE + "index.html?v=2", { navigate: true }))!.text()).toBe("new page");
    expect(sw.game()?.puts ?? []).toEqual([]);
  });

  it("shows the stored offline page when the start page cannot be fetched", async () => {
    const sw = load();
    sw.net.mockResolvedValueOnce(new Response("offline page", { status: 200 }));
    await sw.lifecycle("install");
    sw.net.mockRejectedValue(new TypeError("offline"));
    expect(await (await sw.request(SCOPE, { navigate: true }))!.text()).toBe("offline page");
  });

  it("passes the network error on when no offline page is stored", async () => {
    const sw = load();
    sw.net.mockRejectedValue(new TypeError("offline"));
    await expect(sw.request(SCOPE + "index.html", { navigate: true })).rejects.toThrow("offline");
  });

  it("passes an error answer through as it is", async () => {
    const sw = load();
    sw.net.mockResolvedValue(new Response("down", { status: 503 }));
    expect((await sw.request(SCOPE, { navigate: true }))!.status).toBe(503);
  });

  it("leaves the game's files, the API, other pages and POSTs alone", async () => {
    const sw = load();
    for (const file of ["index.js", "index.pck", "index.wasm", "index.offline.html", "index.manifest.json"]) {
      expect(await sw.request(SCOPE + file)).toBeNull();
    }
    expect(await sw.request(SCOPE + "index.html")).toBeNull(); // not a navigation
    expect(await sw.request(SCOPE + "index.offline.html", { navigate: true })).toBeNull();
    expect(await sw.request("https://equilibrium.solorpunk.com/api/events/count")).toBeNull();
    expect(await sw.request("https://equilibrium.solorpunk.com/", { navigate: true })).toBeNull();
    expect(await sw.request(SCOPE, { method: "POST", body: "x" })).toBeNull();
    expect(await sw.request("https://elsewhere.example/play/", { navigate: true })).toBeNull();
    expect(sw.net).not.toHaveBeenCalled();
  });

  it("takes over on install without waiting, and stores only the offline page", async () => {
    const sw = load();
    sw.net.mockResolvedValue(new Response("offline page", { status: 200 }));
    await sw.lifecycle("install");
    expect(sw.self.skipWaiting).toHaveBeenCalledTimes(1);
    expect(sw.game()!.puts).toEqual(["index.offline.html"]);
  });

  it("still takes over when the offline page cannot be fetched", async () => {
    const sw = load();
    sw.net.mockRejectedValue(new TypeError("offline"));
    await sw.lifecycle("install");
    expect(sw.self.skipWaiting).toHaveBeenCalledTimes(1);
  });

  it("deletes Godot's caches, turns off navigation preload and reloads the open tabs once", async () => {
    const tabs = [
      { url: SCOPE, navigate: vi.fn(async () => null) },
      { url: SCOPE + "index.html", navigate: vi.fn(async () => null) },
    ];
    const sw = load({ godotCaches: ["Equilibrium-sw-cache-123|456"], tabs });
    await sw.caches.open("Equilibrium-play");
    await sw.lifecycle("activate");
    await flush();
    expect(await sw.caches.keys()).toEqual(["Equilibrium-play"]);
    expect(sw.navigationPreload.disable).toHaveBeenCalledTimes(1);
    expect(sw.self.clients.claim).toHaveBeenCalledTimes(1);
    expect(tabs.map((t) => t.navigate.mock.calls)).toEqual([[[SCOPE]], [[SCOPE + "index.html"]]]);

    await sw.lifecycle("activate");
    await flush();
    expect(tabs[0].navigate).toHaveBeenCalledTimes(1);
  });

  it("ends the activation without waiting for the reloads", async () => {
    // A navigation answered by this worker waits until its activation has
    // ended. A navigate() that resolves only then must not hold activation.
    let activated = false;
    let release: () => void = () => undefined;
    const held = new Promise<void>((resolve) => {
      release = resolve;
    });
    const tab = {
      url: SCOPE,
      navigate: vi.fn(async () => {
        await held;
        if (!activated) throw new Error("navigated before activation ended");
        return null;
      }),
    };
    const sw = load({ godotCaches: ["Equilibrium-sw-cache-1"], tabs: [tab] });
    await sw.lifecycle("activate"); // would never resolve if it awaited navigate()
    activated = true;
    await flush();
    expect(tab.navigate).toHaveBeenCalledTimes(1);
    release();
    await flush();
  });

  it("does not reload anything when there was no old cache", async () => {
    const tab = { url: SCOPE, navigate: vi.fn(async () => null) };
    const sw = load({ tabs: [tab] });
    await sw.lifecycle("activate");
    await flush();
    expect(sw.self.clients.claim).toHaveBeenCalledTimes(1);
    expect(tab.navigate).not.toHaveBeenCalled();
  });

  it("copes with a browser that has no navigate() or no navigation preload", async () => {
    const sw = load({ godotCaches: ["Equilibrium-sw-cache-1"], tabs: [{ url: SCOPE }], preload: false });
    await expect(sw.lifecycle("activate")).resolves.toBeUndefined();
    await flush();
    expect(sw.self.clients.claim).toHaveBeenCalledTimes(1);
  });

  it("still activates when a reload is refused", async () => {
    const tab = { url: SCOPE, navigate: vi.fn(async () => Promise.reject(new TypeError("not allowed"))) };
    const sw = load({ godotCaches: ["Equilibrium-sw-cache-1"], tabs: [tab] });
    await sw.lifecycle("activate");
    await flush();
    expect(tab.navigate).toHaveBeenCalledTimes(1);
  });
});
