# equilibrium-site: the public test site

A Cloudflare Worker with static assets that serves **equilibrium.solorpunk.com**:

| Path | What | Source |
|---|---|---|
| `/` | Landing page | `docs/landing/index.html` |
| `/play/` | The game (Godot web export) | the "Web" preset in `export_presets.cfg` |
| `/api/*` | The Railway API, proxied | `services/equilibrium-api/` |

The landing page is the Dark Stage look (a shader canvas, grain, glass pills)
and opens with the face: a sound player whose left eye is Listen, right eye
Restart and mouth the volume, silent until pressed. In the page the title and
Play come before the face, so keyboard and screen readers meet them first.
`test/landing.test.ts` pins its texts, its Privacy words and its order;
`scripts/build-site.sh` adds the `<head>` (description, link preview card).

The Worker (`src/worker.ts` is the entry, the rules are in `src/site.ts`):

- Forwards `/api/*` to `RAILWAY_URL` with `/api` removed. It keeps the method,
  body and query. It adds `X-Edge-Secret` and `X-Client-IP` (from
  `CF-Connecting-IP`). It sends no cookies and only a short list of headers.
- Gives the upstream 10 seconds. On a timeout or an error it answers 502 JSON.
  It refuses bodies over 256 KiB (413). It counts the bytes as it reads, so a
  body without a `Content-Length` (or with a false one) is cut off at the
  limit, not read whole.
- Never caches an API answer (`no-store`), except `GET /api/public/*`, the
  public totals (`/api/public/totals.json` and `.csv`). Those are answered from
  the edge cache (`caches.default`); on a miss the service's 200 is stored
  there and returned with the service's own `Cache-Control`
  (`public, max-age=86400`), so the service is asked about once a day however
  often the files are fetched. One copy is stored per path: the query is not
  sent on. A refusal or an error is never stored. Without a cache (the tests'
  runtime) it is a plain proxy.
- Answers 404 for `/api/admin/*` and never forwards it, whatever the
  headers; admin is only on the Railway domain. It never forwards an
  `Authorization` header.
- Answers `/play/index.html` (the PWA's start page) and
  `/play/index.offline.html` with 200 from their canonical asset paths
  (`/play/`, `/play/index.offline`) instead of the assets layer's 307, because
  a redirect cannot answer the PWA's start. The offline page's file is still
  deployed (the export writes it, and the build copies ours over it), so its
  address keeps the 200; the game's service worker no longer asks for it (it
  carries the page, see below).
- Serves everything else from `dist/`. It sets the cache and security headers
  (Content-Security-Policy, nosniff, Referrer-Policy).
- Every file under `/play/` gets `no-cache`. The export's file names are not
  hashed, so a browser must never pair a new `index.html` with an old
  `index.js`, `.wasm` or `.pck`. Each load revalidates against the ETag, which
  is a small 304 when nothing changed. HTML pages, the service worker and the
  manifest get `no-cache` everywhere; other files get an hour.
- Picks the Content-Security-Policy by path. Only `/play/` allows
  `'unsafe-eval'` and `'wasm-unsafe-eval'` (the engine needs them). The landing
  page gets a policy without them, and `build-site.sh` adds a `<meta>` policy
  that allows only its one inline script, by sha256. `/api/*` answers get
  `default-src 'none'`.
- Serves `/play/index.wasm` and `/play/index.pck` from the packed copies that
  `scripts/pack.mjs` writes: `.br` with `Content-Encoding: br`, or `.gz` for a
  browser that takes no Brotli. The engine is about 37 MB, over Cloudflare's
  25 MiB limit for one static file, and Cloudflare does not compress a `.pck`
  by itself.

The game's service worker is ours, not Godot's: `build-site.sh` writes
`src/play-sw.js` over the `play/index.service.worker.js` the export writes.
Godot's worker answered cache first and only took over once every tab of the
site was closed, so phones (which keep tabs for weeks) stayed on the first copy
they had loaded, whatever was deployed later. Ours takes over at once, stores
nothing and answers only a navigation to the start page (from the network, or
with the offline page when that fails); the game's files go through the
browser's HTTP cache and its `no-cache` revalidation, so a phone can never
start a mix of two builds. On activation it deletes Godot's caches and the
cache of its own earlier builds (`Equilibrium-play`), turns off navigation
preload, and, when it found caches of Godot's, reloads the open game tabs
once. `test/play-sw.test.ts` runs the built worker against fakes of the worker
globals.

The offline page is ours as well (`src/play-offline.html`), and the worker
carries it: `scripts/offline-page.mjs` (run by `build-site.sh`) writes the
page's whole text into the copied worker, in place of the placeholder
`'__OFFLINE_PAGE__'`, as a JavaScript string of plain ASCII (everything else
as `\uXXXX`). The worker answers with that string (200, `text/html`,
`no-store`) when the start page cannot be fetched. So the page needs no
request and no storage: a browser that has the worker has the page, and a
changed page is a changed worker, which a browser installs again. Builds
0.43.0 to 0.43.2 fetched the page once, when the worker was installed, and
stored it; a worker like that can miss its one request (the network drops, a
5xx, a full storage), still takes over, and then shows whatever page was
stored before for good, because a browser never installs the same worker file
twice. What those builds stored was the engine's page, which said the game
needs a connection "to run for the first time"; ours says it cannot be reached
and needs a connection each time it starts, which is the truth here. The same
step copies our page over the export's `play/index.offline.html`, so the
engine's sentence is not served under any address. The build stops, and writes
nothing, when the export wrote no offline page or no worker, when our page is
empty or not UTF-8, when `src/play-sw.js` does not carry the quoted placeholder
exactly once, or when the worker it built still contains the placeholder or is
not pure ASCII. `test/play-offline.test.ts` pins the page's words and runs the
step.

## Build and test

```sh
cd deploy/site
npm install
npm test            # unit tests of the fetch handler (mocked ASSETS and fetch)
npm run typecheck
npm run build       # Godot export + landing page + 404 -> dist/
```

`npm run build` runs `scripts/build-site.sh`. It needs Godot 4.6.2 and its web
export templates. It refuses to build until the game has its play-data
controls (the consent question, the `share_play_data` setting and
"Delete my play data"), because the landing page's privacy section promises
them. It also refuses a landing page with more than one script or with an
inline event handler (`scripts/inline-script-hash.mjs`). Two more refusals
come with action recording (spec 15.28): the game's age question and the
landing page's Privacy text about it only together (a build with one and not
the other stops), and no `[[DATA HOLDER ...]]` or `[[DATA LOCATION ...]]`
placeholder left on the landing page. All of them are filled in (the contact
address since 2026-11-24), and `test/landing.test.ts` ("privacy: no
placeholder is left") keeps it so. Set `GODOT=/path/to/Godot` if Godot is not in
`/Applications`. Use `SKIP_GAME=1 npm run build` to rebuild only the pages.
`dist/` is git-ignored.

To try the site locally against a local API (no Cloudflare account needed):

```sh
npx wrangler dev --local --var RAILWAY_URL:http://127.0.0.1:8787 --var EDGE_SECRET:dev-secret
```

## Deploy (done by a person, not by a script)

1. Deploy the Railway service first (`services/equilibrium-api/README.md`).
   Note its public URL and the `EDGE_SECRET` you gave it.
2. Log in to Cloudflare with the account that holds the `solorpunk.com` zone:

   ```sh
   cd deploy/site
   npx wrangler login
   npx wrangler whoami
   ```

3. Build the site (it would refuse a `[[DATA ...]]` placeholder on the
   landing page, see "Build and test"):

   ```sh
   npm run build
   ```

4. Set the two secrets. Wrangler asks for each value; it does not echo it.

   ```sh
   npx wrangler secret put RAILWAY_URL    # e.g. https://equilibrium-api-production.up.railway.app
   npx wrangler secret put EDGE_SECRET    # the same value as the Railway service's EDGE_SECRET
   ```

   On the very first deploy, `secret put` may offer to create the Worker. Say yes.

5. Deploy:

   ```sh
   npx wrangler deploy
   ```

   The `custom_domain` route creates the DNS record for
   `equilibrium.solorpunk.com` and its certificate. This record takes
   precedence over the `*.solorpunk.com` wildcard (the tunnel), so the root site and the
   tunnel stay as they are.

6. Check it:

   ```sh
   curl -sI https://equilibrium.solorpunk.com/ | grep -i cache-control       # no-cache
   curl -sI -H 'Accept-Encoding: br' https://equilibrium.solorpunk.com/play/index.wasm     # application/wasm, br
   curl -sI -H 'Accept-Encoding: br' https://equilibrium.solorpunk.com/play/index.pck      # application/octet-stream, br
   curl -sI -H 'Accept-Encoding: gzip' https://equilibrium.solorpunk.com/play/index.wasm   # application/wasm, gzip
   curl -s -X POST https://equilibrium.solorpunk.com/api/signup \
     -H 'Content-Type: application/json' \
     -d '{"contact":"deploy-check","device":"desktop","reader":false,"motion":false,"colour":false}'
   ```

   Then open the site on a computer and on a phone, press **Play now**, and
   finish level 1. Remove the `deploy-check` sign-up afterwards with the
   returned token (`DELETE /api/signup`).

To update the game or the page later, repeat steps 3 and 5.

## Known limits

- The game's CSP (`/play/` only) allows `'unsafe-inline'` scripts: the
  godot-aria shell (`addons/godot-aria/godot_aria_shell.html`) has inline
  scripts whose text changes with every export, so a hash would not survive a
  rebuild. It also allows `'unsafe-eval'`, because `JavaScriptBridge.eval()`
  needs it.
- Every game load sends a revalidation request for each game file (a 304 when
  nothing changed). That is the price of unhashed file names; hashing them
  would mean rewriting `GODOT_CONFIG`.
- A game tab that is already open keeps the build it loaded until it is
  reloaded. Only the switch away from Godot's old worker reloads open tabs
  (once, as the old game starts and registers the worker, so almost always on
  the splash or the title); later deploys reach a player on their next load.
- The game does not play offline: when its start page cannot be fetched a
  phone sees the offline page (`src/play-offline.html`), which says that the
  game cannot be reached, that it needs a connection each time it starts, and
  offers Reload. A phone that has never opened the game has no worker yet and
  sees the browser's own error.
