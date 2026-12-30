#!/usr/bin/env bash
# Builds deploy/site/dist/, the folder the Worker serves (wrangler.jsonc assets):
#   dist/index.html   the landing page (docs/landing/index.html in a document skeleton)
#   dist/404.html     the not-found page
#   dist/favicon.png  the site icon (the export's icon; also as favicon.ico)
#   dist/play/        the Godot web export ("Web" preset in export_presets.cfg),
#                     with our service worker, which carries our offline page
#                     (src/play-sw.js, src/play-offline.html, put there by
#                     scripts/offline-page.mjs)
#
# Usage: bash deploy/site/scripts/build-site.sh   (from anywhere)
#   GODOT=/path/to/Godot   overrides the Godot binary
#   SKIP_GAME=1            keeps an existing dist/play/ (page-only rebuild)
#
# It deploys nothing. README.md has the deploy steps.
set -euo pipefail

SITE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_DIR="$(cd "$SITE_DIR/../.." && pwd)"
DIST="$SITE_DIR/dist"
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
LANDING="$REPO_DIR/docs/landing/index.html"

if [[ ! -f "$LANDING" ]]; then
  echo "build-site: missing $LANDING" >&2
  exit 1
fi

# ---- the game's privacy controls ----------------------------------------------
# The landing page's privacy section says the game asks before it sends play
# data, and that Settings > Progress > "Delete my play data" removes it. Do
# not build a site that says so from a game that cannot do it. The checks
# read the game source that the export is made from (scripts are exported as
# compressed tokens, so the .pck cannot be searched).
require_game() {
  local file="$REPO_DIR/$1" text="$2"
  if [[ ! -f "$file" ]] || ! grep -qF -- "$text" "$file"; then
    echo "build-site: the game has no play-data consent and delete yet ($1 lacks \"$text\")." >&2
    echo "build-site: build from a game commit that adds them; the landing page promises both." >&2
    exit 1
  fi
}
require_game "src/systems/play_telemetry.gd" "share_play_data"
require_game "src/ui/play_data_consent.gd" "share_play_data"
require_game "src/autoload/settings_manager.gd" "share_play_data"
require_game "src/ui/accessibility_settings.gd" "Delete my play data"

# ---- the game's consent text and the Privacy text, only together (spec 15.28) --
# The game's new Detailed text names the 3 months and the published totals,
# and it asks the age; the Privacy text says the same. Neither may ship
# without the other.
if grep -qF -- "Are you 16 or older?" "$REPO_DIR/src/ui/play_data_consent.gd"; then
  if ! grep -qF -- "The test is for players aged 16 and over" "$LANDING" || ! grep -qF -- "/api/public/totals.csv" "$LANDING"; then
    echo "build-site: the game asks the age and names the published totals, but the Privacy text does not (docs/landing/index.html). Build with Task 10 of the action recording plan." >&2
    exit 1
  fi
fi
if grep -qF -- "The test is for players aged 16 and over" "$LANDING"; then
  require_game "src/ui/play_data_consent.gd" "Are you 16 or older?"
  require_game "src/systems/play_report.gd" "TERMS_VERSION"
fi

# ---- the Privacy text has no unfilled placeholder (spec 15.28, 7.5 / 7.7) -------
# The owner supplies who holds the data and how to reach them; until then the
# page carries a [[DATA HOLDER: ...]] or [[DATA LOCATION]] placeholder, and no
# site is built from it. Only that form is looked for: the page's inline
# script has its own "[[" (the light falloff table), which a bare test would
# refuse for ever.
if grep -nE '\[\[DATA (HOLDER|LOCATION)' "$LANDING" >&2; then
  echo "build-site: privacy text: [[...]] placeholders are not filled in (docs/landing/index.html, the lines above)." >&2
  exit 1
fi

mkdir -p "$DIST"

# ---- the game -----------------------------------------------------------------
if [[ "${SKIP_GAME:-0}" == "1" && -f "$DIST/play/index.html" ]]; then
  echo "build-site: SKIP_GAME=1, keeping dist/play/"
else
  if [[ ! -x "$GODOT" ]]; then
    echo "build-site: Godot not found at $GODOT (set GODOT=...)" >&2
    exit 1
  fi
  rm -rf "$DIST/play"
  mkdir -p "$DIST/play"
  echo "build-site: exporting the game (Web preset)..."
  "$GODOT" --headless --path "$REPO_DIR" --export-release "Web" "$DIST/play/index.html"
  for f in index.html index.js index.wasm index.pck; do
    if [[ ! -s "$DIST/play/$f" ]]; then
      echo "build-site: the export did not write play/$f" >&2
      exit 1
    fi
  done
  # The engine (~37 MB) is over Cloudflare's 25 MiB limit for one static
  # file, and Cloudflare packs neither it nor the .pck by itself. Keep both as
  # .br and .gz; the Worker serves them under their own names with the right
  # Content-Encoding (src/site.ts, servePacked). About a minute.
  echo "build-site: packing the engine and the game package (about a minute)..."
  node "$SITE_DIR/scripts/pack.mjs" "$DIST/play/index.wasm" "$DIST/play/index.pck"
fi

# ---- the game's service worker and its offline page ------------------------------
# Replace the worker the export writes with src/play-sw.js (it leaves the game
# files to the HTTP cache, takes over at once and clears the caches of Godot's
# cache-first worker, which kept phones on their first copy of the game). Its
# header says why. The engine registers it by this name, so the export must
# still write one (the PWA option in export_presets.cfg).
# The worker shows the offline page when the start page cannot be fetched. The
# engine's page says the game needs a connection "to run for the first time",
# and this game needs one each time it starts, so the page is ours
# (src/play-offline.html). offline-page.mjs writes the page's text into the
# worker, so the worker fetches and stores no page and a browser that has the
# worker has the page; a worker that fetched it could miss the one request and
# keep an old page for good. It also copies our page over the export's
# index.offline.html, which nothing asks for any more but which is deployed.
# It fails (and so does this build) unless the worker has the page's
# placeholder exactly once and the worker it built is whole.
if [[ ! -s "$DIST/play/index.service.worker.js" ]]; then
  echo "build-site: the export wrote no play/index.service.worker.js (is the PWA option off?)" >&2
  exit 1
fi
if [[ ! -s "$DIST/play/index.offline.html" ]]; then
  echo "build-site: the export wrote no play/index.offline.html (is the PWA option off?)" >&2
  exit 1
fi
node "$SITE_DIR/scripts/offline-page.mjs" "$DIST/play"

# Cloudflare refuses a static file over 25 MiB: fail here, not at deploy.
LIMIT=$((25 * 1024 * 1024))
while IFS= read -r -d '' f; do
  size=$(wc -c < "$f" | tr -d ' ')
  if (( size > LIMIT )); then
    echo "build-site: ${f#$DIST/} is $size bytes, over the 25 MiB asset limit" >&2
    exit 1
  fi
done < <(find "$DIST" -type f -print0)

# ---- the site icon -------------------------------------------------------------
# The export's icon (html/export_icon) becomes /favicon.png and /favicon.ico
# (PNG bytes; browsers read either), so a browser's /favicon.ico request is
# not a 404. The pages below link /favicon.png.
if [[ -s "$DIST/play/index.icon.png" ]]; then
  cp "$DIST/play/index.icon.png" "$DIST/favicon.png"
  cp "$DIST/play/index.icon.png" "$DIST/favicon.ico"
else
  echo "build-site: the export has no play/index.icon.png; the site has no icon" >&2
  exit 1
fi

# ---- the landing page ---------------------------------------------------------
# docs/landing/index.html is a page body without <!doctype>/<html>/<head> (it
# is also published as a claude.ai artifact, which adds its own skeleton).
# Its <title>, <meta>, <link> and <style> stay in <head>; the stage canvas
# opens <body>.
# A <meta> policy allows only the page's one inline script, by its sha256.
# The browser enforces it together with the Worker's header policy
# (src/site.ts CSP_PAGE), so the page that can read an earlier sign-up's
# token (it no longer writes one) runs no other script.
# inline-script-hash.mjs fails on a second script or an inline event handler.
SCRIPT_HASH="$(node "$SITE_DIR/scripts/inline-script-hash.mjs" "$LANDING")"
PAGE_DESCRIPTION="A turn-based puzzle: place four operators, send a pulse, and keep the board between order and chaos. Play it in your browser."
{
  printf '<!doctype html>\n<html lang="en">\n<head>\n'
  printf '<meta charset="utf-8">\n'
  printf '<meta http-equiv="Content-Security-Policy" content="script-src %s">\n' "$SCRIPT_HASH"
  printf '<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">\n'
  printf '<meta name="description" content="%s">\n' "$PAGE_DESCRIPTION"
  printf '<meta name="theme-color" content="#040405">\n'
  # A shared link shows a card: the site's own icon (absolute URL, as the
  # link previewers ask) and the same words as the description.
  printf '<meta property="og:type" content="website">\n'
  printf '<meta property="og:site_name" content="Equilibrium">\n'
  printf '<meta property="og:title" content="Equilibrium: a puzzle about balance">\n'
  printf '<meta property="og:description" content="%s">\n' "$PAGE_DESCRIPTION"
  printf '<meta property="og:url" content="https://equilibrium.solorpunk.com/">\n'
  printf '<meta property="og:image" content="https://equilibrium.solorpunk.com/favicon.png">\n'
  printf '<meta property="og:image:alt" content="The Equilibrium symbol: a light between two dim ends.">\n'
  printf '<meta name="twitter:card" content="summary">\n'
  printf '<link rel="icon" type="image/png" href="/favicon.png">\n'
  cat "$LANDING"
  printf '</html>\n'
} > "$DIST/index.html"

# ---- 404 ----------------------------------------------------------------------
cat > "$DIST/404.html" <<'HTML'
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Not found · Equilibrium</title>
<link rel="icon" type="image/png" href="/favicon.png">
<style>
:root { --bg: #f0f0ee; --ink: #111111; --ink-2: #444444; }
@media (prefers-color-scheme: dark) { :root { --bg: #121212; --ink: #ecece8; --ink-2: #b4b4ae; color-scheme: dark; } }
* { box-sizing: border-box; }
body { margin: 0; background: var(--bg); color: var(--ink); font: 16px/1.55 ui-monospace, "SF Mono", Menlo, monospace; }
main { max-width: 34rem; margin: 0 auto; padding: 3rem 20px; display: flex; flex-direction: column; gap: 1rem; }
h1 { margin: 0; font-size: 1.5rem; text-transform: uppercase; letter-spacing: 0.04em; }
p { margin: 0; color: var(--ink-2); }
a { color: var(--ink); display: inline-flex; align-items: center; min-height: 48px; padding: 0 1.25rem; border: 1px solid var(--ink); text-decoration: none; }
a:first-of-type { background: var(--ink); color: var(--bg); }
a:focus-visible { outline: 3px solid var(--ink); outline-offset: 3px; }
nav { display: flex; flex-wrap: wrap; gap: 0.75rem; }
</style>
</head>
<body>
<main>
<h1>Nothing here</h1>
<p>This page does not exist. The game is one step away.</p>
<nav><a href="/play/">Play now</a><a href="/">Home</a></nav>
</main>
</body>
</html>
HTML

echo "build-site: done -> $DIST"
