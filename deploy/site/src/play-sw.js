// Equilibrium's service worker for /play/. build-site.sh copies this file over
// the play/index.service.worker.js that the Godot export writes; the engine
// registers it by that name on every start (Engine.installServiceWorker).
//
// Why not Godot's own worker: it answers cache first, and a new version of it
// waits until every tab of the site is closed. Phones keep tabs alive for
// weeks, so a phone that once opened the game kept its first copy (no fixes,
// no languages) whatever was deployed after. This worker:
//
// - takes over at once (skipWaiting + clients.claim), never waits;
// - stores ONE file, the offline page. The game's own files are left to the
//   browser's HTTP cache: the site sends them with Cache-Control: no-cache, so
//   each load is a cheap 304 when nothing changed and the newest build when
//   something did. A worker that stored them would have to keep a whole build
//   together (index.js, .wasm and .pck of one deploy), or a phone offline could
//   start a mix of two builds; offline play of a test build is not worth that;
// - answers only a navigation to the start page (/play/ or /play/index.html):
//   from the network, and with the offline page when the network fails.
//   Everything else (the game's files, the API, other pages, POSTs) goes to the
//   network without it;
// - on activation deletes the caches of Godot's worker and turns off the
//   navigation preload that worker may have turned on (this one does not read
//   it). When it found any of Godot's caches, it reloads the open game tabs
//   once AFTER activation (a navigation during activation would wait for it to
//   end), so a phone stuck on an old copy gets the new one now. The engine
//   registers the worker when the game starts, so a tab is almost always on
//   the splash or the title at that moment. It finds the caches only once, so
//   this cannot loop.
//
// deploy/site/test/play-sw.test.ts runs this file against fakes of the worker
// globals. It must stay a plain script (no import/export): browsers load it as
// a classic worker.

const CACHE_NAME = 'Equilibrium-play';
const GODOT_CACHE_PREFIX = 'Equilibrium-sw-cache-';
const OFFLINE_URL = 'index.offline.html';

/**
 * True for a navigation to the start page of this worker's scope.
 * @param {Request} request
 * @returns {boolean}
 */
function isStartPage(request) {
	if (request.method !== 'GET' || request.mode !== 'navigate') {
		return false;
	}
	const scope = self.registration.scope;
	const url = new URL(request.url);
	const path = url.origin + url.pathname;
	if (!path.startsWith(scope)) {
		return false;
	}
	const name = path.slice(scope.length);
	return name === '' || name === 'index.html';
}

/**
 * @param {Request} request
 * @returns {Promise<Response>}
 */
async function startPage(request) {
	try {
		return await fetch(request);
	} catch (err) {
		const cache = await caches.open(CACHE_NAME);
		const offline = await cache.match(OFFLINE_URL);
		if (offline) {
			return offline;
		}
		throw err;
	}
}

/** Reloads every open window of this scope; never throws. */
async function reloadTabs() {
	try {
		const tabs = await self.clients.matchAll({ type: 'window' });
		for (const tab of tabs) {
			if (typeof tab.navigate === 'function') {
				Promise.resolve()
					.then(() => tab.navigate(tab.url))
					.catch(() => undefined);
			}
		}
	} catch (err) {
		// Nothing to reload, or the browser refused: the next load gets the build.
	}
}

self.addEventListener('install', (event) => {
	event.waitUntil((async () => {
		try {
			const cache = await caches.open(CACHE_NAME);
			await cache.add(OFFLINE_URL);
		} catch (err) {
			// Offline page or not, the worker must still take over.
		}
		await self.skipWaiting();
	})());
});

self.addEventListener('activate', (event) => {
	const cleanup = (async () => {
		const keys = await caches.keys();
		const godot = keys.filter((key) => key.startsWith(GODOT_CACHE_PREFIX));
		await Promise.all(godot.map((key) => caches.delete(key)));
		const preload = self.registration.navigationPreload;
		if (preload && typeof preload.disable === 'function') {
			await preload.disable().catch(() => undefined);
		}
		await self.clients.claim();
		return godot.length > 0;
	})();
	event.waitUntil(cleanup);
	// Not inside waitUntil: a navigation this worker answers waits until the
	// activation has ended, so awaiting it here would hang the tab.
	cleanup.then((found) => (found ? reloadTabs() : undefined)).catch(() => undefined);
});

self.addEventListener('fetch', (event) => {
	if (isStartPage(event.request)) {
		event.respondWith(startPage(event.request));
	}
});
