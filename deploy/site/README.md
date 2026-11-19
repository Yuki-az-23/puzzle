# equilibrium-site: the public test site

A Cloudflare Worker with static assets that serves **equilibrium.solorpunk.com**:

| Path | What | Source |
|---|---|---|
| `/` | Landing page | `docs/landing/index.html` |
| `/play/` | The game (Godot web export) | the "Web" preset in `export_presets.cfg` |
| `/api/*` | The Railway API, proxied | `services/equilibrium-api/` |

The Worker (`src/worker.ts` is the entry, the rules are in `src/site.ts`):

- Forwards `/api/*` to `RAILWAY_URL` with `/api` removed. It keeps the method,
  body and query. It adds `X-Edge-Secret` and `X-Client-IP` (from
  `CF-Connecting-IP`). It sends no cookies and only a short list of headers.
- Gives the upstream 10 seconds. On a timeout or an error it answers 502 JSON.
  It refuses bodies over 256 KiB (413).
- Never forwards `/api/admin/*` without an `Authorization` header (401).
- Serves everything else from `dist/`. It sets the cache and security headers
  (Content-Security-Policy, nosniff, Referrer-Policy). The game files are not
  hashed, so `.wasm`, `.pck` and the engine `.js` files get
  `max-age=3600, must-revalidate`. HTML pages, the service worker and the
  manifest get `no-cache`.
- Serves `/play/index.wasm` from `index.wasm.gz` with `Content-Encoding: gzip`.
  The engine is about 37 MB, which is over Cloudflare's 25 MiB limit for one
  static file. Gzipped it is about 9 MB.

## Build and test

```sh
cd deploy/site
npm install
npm test            # unit tests of the fetch handler (mocked ASSETS and fetch)
npm run typecheck
npm run build       # Godot export + landing page + 404 -> dist/
```

`npm run build` runs `scripts/build-site.sh`. It needs Godot 4.6.2 and its web
export templates. Set `GODOT=/path/to/Godot` if Godot is not in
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

3. Build the site:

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

- The CSP allows `'unsafe-inline'` scripts. The landing page has one inline
  script. The godot-aria shell (`addons/godot-aria/godot_aria_shell.html`) has
  inline scripts whose text changes with every export, so a hash would not
  survive a rebuild. It also allows `'unsafe-eval'`, because
  `JavaScriptBridge.eval()` needs it.
- After a deploy, a browser can keep an old `.wasm`, `.pck` or engine `.js`
  for up to an hour. Godot's PWA service worker also keeps its own cache.
  A player who gets a mixed set should reload once.
