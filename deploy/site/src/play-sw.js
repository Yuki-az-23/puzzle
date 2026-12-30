// Equilibrium's service worker for /play/. build-site.sh writes this file,
// with the offline page filled in (scripts/offline-page.mjs), over the
// play/index.service.worker.js that the Godot export writes; the engine
// registers it by that name on every start (Engine.installServiceWorker).
//
// Why not Godot's own worker: it answers cache first, and a new version of it
// waits until every tab of the site is closed. Phones keep tabs alive for
// weeks, so a phone that once opened the game kept its first copy (no fixes,
// no languages) whatever was deployed after. This worker:
//
// - takes over at once (skipWaiting + clients.claim), never waits;
// - stores nothing. The game's own files are left to the browser's HTTP
//   cache: the site sends them with Cache-Control: no-cache, so each load is
//   a cheap 304 when nothing changed and the newest build when something did.
//   A worker that stored them would have to keep a whole build together
//   (index.js, .wasm and .pck of one deploy), or a phone offline could start
//   a mix of two builds; offline play of a test build is not worth that;
// - answers only a navigation to the start page (/play/ or /play/index.html):
//   from the network, and with the offline page when the network fails.
//   Everything else (the game's files, the API, other pages, POSTs) goes to the
//   network without it;
// - on activation deletes the caches of Godot's worker and the one cache of
//   this worker's own earlier builds (see below), and turns off the
//   navigation preload Godot's worker may have turned on (this one does not
//   read it). When it found any of Godot's caches, it reloads the open game
//   tabs once AFTER activation (a navigation during activation would wait for
//   it to end), so a phone stuck on an old copy gets the new one now. The
//   engine registers the worker when the game starts, so a tab is almost
//   always on the splash or the title at that moment. Activation runs once
//   for each version of this file, so this cannot loop. A cache storage that
//   fails stops none of it: the worker still takes the tabs over.
//
// The offline page is ours (src/play-offline.html) and it is IN this file:
// the build writes the page's whole text in place of OFFLINE_PAGE's value
// below, as a string of plain ASCII. So the page needs no request and no
// storage, a browser that has this worker has this page, and a changed page
// is a changed worker, which a browser installs again.
// Builds 0.43.0 to 0.43.2 fetched the page when the worker was installed and
// stored it in the cache OLD_CACHE_NAME; what they stored was the engine's
// page, which says the game needs a connection only "the first time". A
// worker that fetches its page can miss it: the one request fails, the worker
// takes over all the same, and a browser never installs the same file twice.
// It would then show that stored page for good. So this worker fetches no
// page, reads no cache, and deletes that one on activation.
//
// deploy/site/test/play-sw.test.ts runs the built file against fakes of the
// worker globals. It must stay a plain script (no import/export): browsers
// load it as a classic worker. Keep it pure ASCII: the build refuses it
// otherwise.

const OLD_CACHE_NAME = 'Equilibrium-play';
const GODOT_CACHE_PREFIX = 'Equilibrium-sw-cache-';
const OFFLINE_PAGE = '__OFFLINE_PAGE__';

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
 * The start page from the network, or the offline page when it cannot be
 * fetched. An answer with an error status is passed on as it is.
 * @param {Request} request
 * @returns {Promise<Response>}
 */
async function startPage(request) {
	try {
		return await fetch(request);
	} catch (err) {
		return new Response(OFFLINE_PAGE, {
			status: 200,
			headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' },
		});
	}
}

/**
 * Deletes the caches of Godot's worker and of this worker's earlier builds.
 * Never throws: nothing here reads a cache, so a storage that is full or
 * switched off must not stop the activation.
 * @returns {Promise<boolean>} whether a cache of Godot's worker was found
 */
async function deleteOldCaches() {
	try {
		const keys = await caches.keys();
		const godot = keys.filter((key) => key.startsWith(GODOT_CACHE_PREFIX));
		const old = keys.filter((key) => key === OLD_CACHE_NAME);
		await Promise.all(godot.concat(old).map((key) => caches.delete(key).catch(() => false)));
		return godot.length > 0;
	} catch (err) {
		return false;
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
	// Nothing to fetch or store, so nothing here can fail and leave an old
	// worker in charge.
	event.waitUntil(self.skipWaiting());
});

self.addEventListener('activate', (event) => {
	const cleanup = (async () => {
		const found = await deleteOldCaches();
		const preload = self.registration.navigationPreload;
		if (preload && typeof preload.disable === 'function') {
			await preload.disable().catch(() => undefined);
		}
		await self.clients.claim();
		return found;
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
