// Runs the /play/ service worker against fakes of the worker globals: self,
// caches, clients and fetch. The worker under test is the BUILT one: the real
// build step (scripts/offline-page.mjs) writes the offline page into
// src/play-sw.js, and that file is what a browser gets.
import { describe, expect, it, vi } from "vitest";
import { builtWorker, ENGINE_PAGE, PAGE_NAME } from "./offline-build";

const BUILT = builtWorker();
const SCOPE = "https://equilibrium.solorpunk.com/play/";
/** The cache in which the workers of builds 0.43.0 to 0.43.2 stored the offline page. */
const OLD_CACHE = "Equilibrium-play";

/** One Cache Storage, as a browser keeps it across versions of the worker. */
type Storage = Map<string, Map<string, string>>;

type Tab = { url: string; navigate?: ReturnType<typeof vi.fn> };

const flush = () => new Promise((resolve) => setTimeout(resolve, 0));
const offline = async (): Promise<Response> => Promise.reject(new TypeError("Failed to fetch"));

/** Storage as a 0.43.2 player's browser has it: the engine's page, stored by the old worker's install. */
function storedByOldWorker(godotCaches: string[] = []): Storage {
  const storage: Storage = new Map();
  for (const key of godotCaches) storage.set(key, new Map([["index.html", "an old copy of the game"]]));
  storage.set(OLD_CACHE, new Map([[PAGE_NAME, ENGINE_PAGE]]));
  return storage;
}

function load(opts: { godotCaches?: string[]; tabs?: Tab[]; preload?: boolean; storage?: Storage } = {}) {
  const handlers: Record<string, (event: unknown) => void> = {};
  const net = vi.fn(async (_req: Request): Promise<Response> => new Response("net", { status: 200 }));
  const stores: Storage = opts.storage ?? new Map();
  for (const key of opts.godotCaches ?? []) stores.set(key, new Map());
  const caches = {
    open: vi.fn(async (name: string) => {
      if (!stores.has(name)) stores.set(name, new Map());
      const entries = stores.get(name)!;
      return {
        match: async (key: string) => (entries.has(key) ? new Response(entries.get(key)) : undefined),
        put: async (key: string, response: Response) => void entries.set(key, await response.text()),
        add: async (key: string) => {
          const response = await net(new Request(SCOPE + key));
          if (!response.ok) throw new TypeError("add failed");
          entries.set(key, await response.text());
        },
      };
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
  new Function("self", "caches", "fetch", BUILT.worker)(self, caches, (req: Request) => net(req));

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

  /** The addresses asked of the network so far. */
  const asked = () => net.mock.calls.map(([req]) => req.url);

  return { self, net, caches, stores, lifecycle, request, asked, navigationPreload };
}

/** Fails unless `res` is the offline page as the worker must answer it: ours, byte for byte. */
async function expectOurPage(res: Response | null) {
  expect(res).not.toBeNull();
  const bytes = Buffer.from(await res!.arrayBuffer());
  expect(bytes.toString("utf8")).toBe(BUILT.page.toString("utf8"));
  expect(bytes.equals(BUILT.page)).toBe(true);
  expect(res!.status).toBe(200);
  expect(res!.headers.get("content-type")).toBe("text/html; charset=utf-8");
  expect(res!.headers.get("cache-control")).toBe("no-store");
}

describe("play service worker", () => {
  it("answers the start page from the network", async () => {
    const sw = load();
    sw.net.mockImplementation(async () => new Response("new page", { status: 200 }));
    expect(await (await sw.request(SCOPE, { navigate: true }))!.text()).toBe("new page");
    expect(await (await sw.request(SCOPE + "index.html?v=2", { navigate: true }))!.text()).toBe("new page");
    expect(sw.caches.open).not.toHaveBeenCalled();
  });

  it("answers with the page it carries when the start page cannot be fetched", async () => {
    // No install, no cache and no second request: the page is in the worker's own file.
    const sw = load();
    sw.net.mockImplementation(offline);
    await expectOurPage(await sw.request(SCOPE, { navigate: true }));
    // a second start gets a whole page of its own (a Response can be read once)
    await expectOurPage(await sw.request(SCOPE + "index.html", { navigate: true }));
    expect(sw.asked()).toEqual([SCOPE, SCOPE + "index.html"]);
    expect(sw.caches.open).not.toHaveBeenCalled();
    expect(sw.stores.size).toBe(0);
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

  it("takes over on install without waiting, and fetches and stores nothing", async () => {
    const sw = load();
    sw.net.mockImplementation(offline); // an install must not need the network
    await sw.lifecycle("install");
    expect(sw.self.skipWaiting).toHaveBeenCalledTimes(1);
    expect(sw.net).not.toHaveBeenCalled();
    expect(sw.caches.open).not.toHaveBeenCalled();
    expect(sw.stores.size).toBe(0);
  });

  it("deletes Godot's caches and its own old cache, turns off navigation preload and reloads the open tabs once", async () => {
    const tabs = [
      { url: SCOPE, navigate: vi.fn(async () => null) },
      { url: SCOPE + "index.html", navigate: vi.fn(async () => null) },
    ];
    const storage = storedByOldWorker(["Equilibrium-sw-cache-123|456"]);
    storage.set("someone-else", new Map()); // not ours: it stays
    const sw = load({ storage, tabs });
    await sw.lifecycle("activate");
    await flush();
    expect(await sw.caches.keys()).toEqual(["someone-else"]);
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

  it("does not reload anything when there was no cache of Godot's", async () => {
    // Its own old cache is deleted without a reload: the tab already runs the
    // newest build, only the stored page was old.
    const tab = { url: SCOPE, navigate: vi.fn(async () => null) };
    for (const storage of [new Map(), storedByOldWorker()] as Storage[]) {
      const sw = load({ storage, tabs: [tab] });
      await sw.lifecycle("activate");
      await flush();
      expect(await sw.caches.keys()).toEqual([]);
      expect(sw.self.clients.claim).toHaveBeenCalledTimes(1);
    }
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

  it("still takes the tabs over when the browser's cache storage fails", async () => {
    // The page does not depend on the storage, so neither may the takeover.
    for (const broken of ["keys", "delete"] as const) {
      const tab = { url: SCOPE, navigate: vi.fn(async () => null) };
      const sw = load({ storage: storedByOldWorker(["Equilibrium-sw-cache-1"]), tabs: [tab] });
      sw.caches[broken].mockRejectedValue(new DOMException("quota", "QuotaExceededError"));
      await expect(sw.lifecycle("activate"), broken).resolves.toBeUndefined();
      await flush();
      expect(sw.navigationPreload.disable, broken).toHaveBeenCalledTimes(1);
      expect(sw.self.clients.claim, broken).toHaveBeenCalledTimes(1);
      // A tab is reloaded when Godot's caches were FOUND: it runs an old copy,
      // deleted or not. When the list itself fails, nothing is known.
      expect(tab.navigate, broken).toHaveBeenCalledTimes(broken === "delete" ? 1 : 0);
      sw.net.mockImplementation(offline);
      await expectOurPage(await sw.request(SCOPE, { navigate: true }));
    }
  });
});

// Builds 0.43.0 to 0.43.2 stored the offline page once, when the worker was
// installed, and the page they stored was the engine's ("... to run for the
// first time"). A worker that fetches its page anew can miss it for good: the
// one fetch fails, the worker still takes over, its file is then the deployed
// one and the browser never installs it again. So the new worker's page must
// not depend on any fetch or on anything stored.
describe("a returning player's stored page", () => {
  const cases: [string, (req: Request) => Promise<Response>][] = [
    ["every fetch fails", offline],
    ["every fetch gets a 503", async () => new Response("busy", { status: 503 })],
    ["the edge still serves the old deploy's page", async () => new Response(ENGINE_PAGE)],
  ];
  for (const [name, answer] of cases) {
    it(`is replaced by ours when the new worker installs and activates while ${name}`, async () => {
      const storage = storedByOldWorker();
      const sw = load({ storage });
      sw.net.mockImplementation(answer);
      await sw.lifecycle("install");
      await sw.lifecycle("activate");
      await flush();
      expect(sw.self.skipWaiting).toHaveBeenCalledTimes(1);
      expect(sw.self.clients.claim).toHaveBeenCalledTimes(1);

      // the player starts the game online a few times
      sw.net.mockImplementation(async () => new Response("the game"));
      for (let i = 0; i < 5; i++) expect(await (await sw.request(SCOPE, { navigate: true }))!.text()).toBe("the game");

      // and then cannot reach it
      sw.net.mockImplementation(offline);
      const shown = await sw.request(SCOPE, { navigate: true });
      await expectOurPage(shown);

      // nothing was ever fetched but the start page itself, and nothing was stored again
      expect(sw.asked().filter((url) => url !== SCOPE)).toEqual([]);
      expect(sw.asked().some((url) => url.includes("offline"))).toBe(false);
      expect(sw.caches.open).not.toHaveBeenCalled();
      // the old cache, and with it the engine's page, is gone
      expect([...storage.keys()]).toEqual([]);
    });
  }

  it("never shows the engine's sentence, with or without Godot's caches, and reloads the tabs only with them", async () => {
    for (const godotCaches of [[], ["Equilibrium-sw-cache-1", "Equilibrium-sw-cache-2"]]) {
      const tab = { url: SCOPE, navigate: vi.fn(async () => null) };
      const storage = storedByOldWorker(godotCaches);
      const sw = load({ storage, tabs: [tab] });
      sw.net.mockImplementation(offline);
      await sw.lifecycle("install");
      await sw.lifecycle("activate");
      await flush();
      expect(tab.navigate).toHaveBeenCalledTimes(godotCaches.length > 0 ? 1 : 0);
      const shown = await (await sw.request(SCOPE, { navigate: true }))!.text();
      expect(shown).not.toMatch(/first\s+time/i);
      expect(shown).not.toMatch(/this application/i);
      expect(shown).toContain("Equilibrium needs an Internet connection each time it starts.");
      expect(sw.net).toHaveBeenCalledTimes(1); // the start page alone
      expect([...storage.keys()]).toEqual([]);
    }
  });
});
