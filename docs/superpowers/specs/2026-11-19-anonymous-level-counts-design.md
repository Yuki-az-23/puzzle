# Anonymous level counts — design

Date: 2026-11-19. Extends spec 15.21 (Privacy and play data) of
`2026-05-14-operator-matrix-design.md`. When this is built, 15.21 is updated
to match, and this file stays as the record of why.

## Why

The public test site (equilibrium.solorpunk.com/play/) only learns how a
level plays from players who pick "Share results only" or "Share detailed
play" on the title screen's play-data question. Every web player answers
that question before the menu opens, so the players we hear nothing from
are exactly the ones who press "Don't share". The owner wants to know where
those players get stuck too, without asking them for anything more and
without tracking them.

A browser fingerprint was asked for and declined: it is a hidden identifier,
it needs consent in the EU just like a cookie, and it would break the
promise the card makes. Anonymous counts give the level funnel without any
identifier.

## Goals

- For every finished attempt on the web, unless the player turned sharing
  Off, the server adds 1 to a total: level, how it ended, stars, game
  version, day, and whether it was the first win of that level in this
  save.
- The owner can read per-level funnels: tries, wins, how failures ended,
  star spread, and roughly how many players first won each level.
- The play-data card stays truthful: no choice says "sends nothing" while
  something is sent.

## Non-goals

- Counting people. With no identifier, tries can be counted, not players.
  The first-win flag is the only rough player count.
- Linking counts to testers, sign-ups or attempts.
- Retrying counts sent while offline.

## Anti-goals (a failure even if it works)

- Anything that can tell two players apart: an id, a fingerprint, a cookie,
  a stored IP address, a full user agent, an exact time.
- A "Don't share"-style button that still sends something.
- Re-reading the answer of a player who already pressed "Don't share":
  they were told nothing would be sent, so they stay at Off.

## Approaches considered

1. **Lowest choice becomes "Level counts only", Off moves to Settings
   (picked).** The card's least-data button sends counts and says so; a
   player who wants nothing picks Off in Settings › Progress. Honest, and
   counts arrive from every player who does not go looking for Off.
2. **Keep "Don't share" but count those players too.** More data, but the
   button would send something while its name says it does not. Rejected
   as a dark pattern.
3. **Count only players who have not answered yet.** Gives nothing: the
   question is answered before anyone can play.

## The design

### Setting

- `PlayReport.DETAIL_LEVELS` gains `&"counts"` between Off and Results
  only: `off`, `counts`, `anonymous`, `detailed`. New constant
  `DETAIL_COUNTS`.
- Default stays `off` until the question is answered (nothing is sent
  before an answer). Settings files that already hold `off` (with or
  without `play_data_asked`) stay `off`.
- Settings › Progress, "Share play data": Off / Level counts only / Results
  only / Detailed. Its help text describes the counts.

### The question on the title screen

- Buttons, least to most data, same kind and weight as now:
  "Level counts only", "Share results only", "Share detailed play".
  Focus starts on "Level counts only"; Escape / back means "Level counts
  only" (the least the card offers).
- The body text gains one sentence before the rest, roughly: "Level counts
  only: each finished level adds one to a shared tally (level, win or which
  loss, stars, game version, day), with no number, so it cannot be traced
  to you. Turn it off in Settings." Exact wording is the builder's, in the
  game's plain style; it must name every field sent.
- Each button's description names what it sends; "Level counts only" says
  it can be turned Off in Settings.

### What one count holds

`{level (1-25), outcome ("win" / "overload" / "stasis" / "incomplete",
the internal ids), stars (0-3), first_win (bool), build}`.
`first_win` is true when this attempt is a win and the save had no stars
for that level before it (read before `SaveManager.record_result()` in
`game_board.gd`). It is sent at every level that sends counts,
"Level counts only" included (owner's decision, 2026-11-19): the game reads
its own save anyway, and the flag says nothing about who the player is; it
is the only rough count of players per level. `build` is `application/config/version`. No tester id,
no time (the server stamps the day), no browser type.

### Sending (game)

- A pure builder in `play_report.gd`: `PlayReport.count(summary,
  first_win, build)` returns the dictionary above, or `{}` for an invalid
  level.
- `play_telemetry.gd` sends one count per `GameEvents.level_finished` when
  `share_play_data` is not `off`, at every level including Results only and
  Detailed, so the counts table is a complete funnel by itself (those
  players also send their attempts as now).
- `POST /api/events/count`, `fetch` with `keepalive`, through the existing
  `Platform`. No queue, no file, no retry: an answer is not waited for and a
  failure is dropped. Web only, as everything in 15.21.
- "Delete my play data" is unchanged; its text adds that level counts carry
  no number, so they cannot be found or deleted.

### Server (`services/equilibrium-api/`)

- Migration `003_level_counts.sql`: table `level_counts(day date, build
  text, level int, outcome text, stars int, first_win bool, n int,
  PRIMARY KEY (day, build, level, outcome, stars, first_win))`.
- `POST /events/count`: behind the edge secret like the other writes;
  schema-checked (the fields above, nothing else, small body cap);
  `INSERT ... ON CONFLICT DO UPDATE SET n = n + 1` with the server's UTC
  day. Rate-limited per client address with the existing in-memory
  limiter; the address is never written down. Answers 204.
- `GET /admin/counts` (admin token): per build and level, tries, wins,
  outcome shares, star spread, first wins; optional `build` and date range.
  `scripts/report` prints it.
- The Worker already proxies `/api/*`; nothing changes there apart from
  tests if it lists allowed paths.

### Landing page

The Privacy section gains a short entry for level counts: what is counted,
that there is no number, that it cannot be traced or deleted, and that
Settings › Progress › Off stops it.

### Hosting logs (my call, owner to check)

The API never writes the client address down. But the hosting services keep
their own request logs: `deploy/site/wrangler.jsonc` has Workers
observability on, and Railway keeps HTTP logs. So the promise is worded as
"the game and our server keep no number, address or exact time with a
count", and the landing entry adds one plain line that the hosting services
keep their usual short-lived request logs. As a config step, Workers
observability is turned off (or sampled to 0) for `/api/events/count`
if Cloudflare allows it per path, otherwise left as it is and covered by
that line. The same line also holds for the existing attempt reports.

### Accepted limits

- Counts can be faked by anyone who calls the endpoint (no identity to check
  against); the rate limit keeps it small. Treat the numbers as a guide.
- Offline finishes are lost.
- A player who clears site data and replays gets a second first win.

## Left to the builder

- Exact wording of the card, the Settings help and the landing entry,
  within the rules above.
- Rate-limit numbers, body cap and the admin response shape.
- Tests, following the existing ones: `test_play_report.gd`,
  `test_play_telemetry.gd` (recorder platform, nothing sent),
  `test_shell_smoke` and `screens/shots.gd` for the card's fit (the card's
  body grows: 960x540 at font scale 2.0 must still fit without scrolling),
  `test_settings_tabs_smoke` for the fourth choice, API vitest, Worker
  tests.
- Updating spec 15.21 and the Play data note in `CLAUDE.md`, and raising
  `config/version` for the deploy.
