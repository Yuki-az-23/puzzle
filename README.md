# Equilibrium

*Quantum Equilibrium State of Notion*

Equilibrium is a turn-based logic puzzle. You place operators on a grid, then fire a pulse. Particles leave their Emitters, change as they pass each operator, and must reach the Observers. From level 7 on, a chaos gauge has two losing ends, **Basis** (all order) and **Overlord** (all chaos); you win in the middle band, **Equilibrium**.

**Play it in your browser: <https://equilibrium.solorpunk.com/play/>**

| Link | What it is |
|---|---|
| <https://equilibrium.solorpunk.com/> | Landing page: what the game is, and sign-up for testers |
| <https://equilibrium.solorpunk.com/play/> | The game (desktop or phone, landscape) |
| <https://equilibrium.solorpunk.com/#signup> | Join the test list |
| <https://equilibrium.solorpunk.com/#privacy> | What is stored, and how to delete it |
| <https://equilibrium.solorpunk.com/api/health> | API status (answers `{"ok":true}`) |

Current release: **v0.21.1**, the first public test release.

## The game

- **Four operators:** Kin [+], Tide [-], Echo [*] and Prism [/].
- **25 levels in 5 worlds.** Each level is a few waves, each with a countdown on the Pulse button (Settings can lengthen it or turn it off).
- **Help that teaches, not tells:** short animated tutorials, hints that win if you follow them, and a "What went wrong" screen after any attempt short of 3 stars.
- **Rewind** one wave or back to wave 1, limited by stamina.
- **Accessible from the start:** full keyboard play with rebindable keys, screen-reader support on the web, high contrast, colour-blind modes, reduced motion, font scale up to 2x, a 960x540 compact layout, and gentle vibration (on by default, can be turned off).
- **No audio files:** every sound and the music are synthesised in code.

## How it is built

- **Engine:** Godot 4.6, GDScript, GL Compatibility renderer, exported for the web.
- **Simulation and presentation are separate.** The rules are pure, deterministic code (mostly in `src/systems/` and `src/operators/`, plus `src/grid/grid_manager.gd`), so the tests and the level verifier run headless in seconds. The board replays each turn's event log as animation.
- **Made with Claude Code and a Godot MCP setup:**
  - [noit-godot-skills](https://github.com/Yuki-az-23/noit-godot-skills): our Godot 4.x skill pack and plugin for Claude. It launches the MCP server below.
  - [alexmeckes/godot-mcp](https://github.com/alexmeckes/godot-mcp): the MCP server (scene, script and live editor tools). Its editor bridge is in `addons/godot_ai_bridge/`.

## Repository layout

| Folder | Contents |
|---|---|
| `src/` | The game: rules and systems (`systems/`, `operators/`, `grid/`, `levels/`), board and screens (`main/`, `menus/`, `ui/`) |
| `src/levels/data/` | The 25 levels as JSON, each with a stored solution |
| `tests/` | Unit tests, level verifier, hint player, smoke tests |
| `screens/` | Screenshot script and layout measurer |
| `docs/` | Design spec, visual style spec, landing page |
| `deploy/site/` | Cloudflare Worker for the public test site ([README](deploy/site/README.md)) |
| `services/equilibrium-api/` | Railway service for sign-ups and play data ([README](services/equilibrium-api/README.md)) |
| `addons/` | Third-party Godot addons (see Credits) |

The design spec is [docs/superpowers/specs/2026-05-14-operator-matrix-design.md](docs/superpowers/specs/2026-05-14-operator-matrix-design.md). Its section 15 overrides the earlier sections where they disagree.

## Run and test

You need Godot 4.6. On macOS:

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot

$GODOT --path .                                                    # play
$GODOT --headless --path . --script res://tests/run_tests.gd       # unit tests
$GODOT --headless --path . --script res://tests/verify_levels.gd   # all 25 levels
$GODOT --headless --path . --script res://tests/hint_player.gd     # hints win every level
```

[CLAUDE.md](CLAUDE.md) lists every test suite and explains the architecture in detail.

## The public test site

```
browser ──> equilibrium.solorpunk.com   (Cloudflare Worker + static files)
              /          landing page
              /play/     the game
              /api/*  ──> Railway service (Node, Hono) ──> Postgres
```

The page, the game and the API share one origin. Only the Worker can write to the API: writes need a shared secret that only it holds.

## Privacy

Play data is collected only on the web, and nothing is sent before the player answers. The game asks once, and Focus and Escape pick "Level counts only", the least data. There are four levels ("Off" is chosen only in Settings › Progress). "Level counts only" adds one to a shared tally per finished level (level, outcome, stars, first win, game version, day), with no id and no number, so it cannot be traced or deleted. "Results only" also sends each level's result and stats (stars, score, hints, rewinds, times) under a random tester id, never linked to a contact. "Detailed" adds, for each wave, what you placed, how many particles were collected or lost and where, and the chaos after it; it links this Detailed data (not earlier Results-only data) to your sign-up, if you signed up in the same browser. Settings › Progress has "Delete my play data". The landing page's [privacy section](https://equilibrium.solorpunk.com/#privacy) gives the details.

## Credits

- Fonts: [Space Grotesk](https://github.com/floriankarsten/space-grotesk) and [JetBrains Mono](https://github.com/JetBrains/JetBrainsMono), both under the SIL Open Font License (texts in `assets/fonts/`).
- `addons/godot-aria/`: godot-aria by Btzr, the screen-reader layer for the web export.
- `addons/godot_ai_bridge/`: from [alexmeckes/godot-mcp](https://github.com/alexmeckes/godot-mcp).
- `addons/godot_mcp/`: Godot MCP addon v0.5.0, for a different MCP server.
