# Action recording: the path of an attempt

Date: 2026-11-20. Status: draft for the owner's approval. Becomes spec section
**15.28** of `2026-05-14-operator-matrix-design.md` and extends 15.21 (play
data). Nothing here is legal advice; section 7 lists what the owner must decide
or supply.

## 1. Intent

Today the game sends where each wave ended up. It does not send how the player
got there. The owner wants the path: every action a tester takes in an attempt,
in order and with its time, so that three things can be read from the data.

1. **Room for a new kind of action.** What players try that the game does not
   allow (refused edits, presses on things that are not controls) shows where
   the next game could add a dimension of action.
2. **The gap between the HUD and the player.** Where the interface gets in the
   way of what the player meant: long waits before a first placement, hints
   opened and closed with nothing done, replays skipped, operators placed and
   removed again.
3. **Language and device.** The same measures split by the game's language, by
   touch, mouse or keyboard, and by upright or landscape.

The owner's words: testers are given a plain, fully tested instruction for
winning, and the point is to see what each player's thinking does with it.

## 2. Goals, non-goals, anti-goals

**Goals**

- Every board action of an attempt is recorded as a timed event with the input
  kind, including refused actions with a reason code.
- Actions on waves that were later undone by a rewind are kept.
- Each attempt carries the facts about how the interface was set: language,
  screen form, font scale, touch-only device, reduced motion, the auto-pulse
  timer setting.
- The six measures the Dark Stage session asked for (section 6) can be computed
  from the data, per build, so the old look and the new can be compared.
- It is opt-in, sent only at the "Detailed" level, named in the consent text,
  deletable by the player, and deleted by the server after a fixed time.

**Non-goals**

- No pointer paths, no hover tracking, no heat maps of pointer position.
- No recording of menus, Settings or the result screen (one exception: which
  "What went wrong" cards were opened is out of scope here and may come later).
- No live streaming during play; the log travels with the finished attempt.
- No dashboard. Reading the data is SQL and one export script.
- No change to what "Level counts only" and "Results only" send.

**Anti-goals** (it has failed if any of these is true)

- A player is recorded under words they did not agree to.
- The log adds an identifier beyond the tester id that Detailed already has,
  or anything that identifies a device (exact window size, user agent details,
  free text, finer timing than the measures need).
- "Delete my play data" leaves any of it on the server.
- A rule of the game depends on the log, or the simulation knows it exists.
- Recording makes a frame slower or an attempt fail to send.

## 3. Approaches

1. **A list of meaning-level events kept by the board (chosen).** The board
   already funnels each action through one function (`place_operator_at`,
   `rotate_operator_at`, `rewind`, `show_hint`, ...). Each calls one line that
   appends an event to a pure `ActionLog`. The log is sent inside the Detailed
   attempt. It records what the player meant (place, rotate, refused because
   the cell is taken), which is what the three questions need.
2. **Raw input recording.** Record every tap, key and release and reconstruct
   the meaning on the server. Rejected: it says less about intent, needs the
   whole board logic again on the server, and a raw input stream with timing is
   much closer to a fingerprint.
3. **Live events sent during play.** One request per action or small batches.
   Rejected: more requests and more failure cases on phones, for no gain, since
   a whole attempt is about 5 to 40 KB.

The owner chose where it lives: **inside "Detailed"**, with the text rewritten
and everyone who already chose Detailed asked once more. Three levels stay
three. A fourth level was the alternative and was not taken.

## 4. Design

Lines marked **(call)** are this document's decisions, not the owner's; they
were settled after a review of the draft against the code.

### 4.1 The log (`src/systems/action_log.gd`, new, pure `RefCounted`)

No scene tree, no autoload, no clock of its own: the caller passes the time.
`GameSession` and the rest of the simulation never see it. It has `to_data()`
and `restore()` (plain data, read defensively, like `WaveClock.restore()`).

**Lifetime (call).** One log covers one visit to a level: it begins when the
level is loaded fresh and ends when the level ends (`level_finished`) or the
player leaves it. A restart does not end it: `restart` is an event inside the
log, so the tries before the one that finished are kept. The attempt's summary,
`turns` and time totals still describe only the run after the last restart, as
today. The board is freed and rebuilt for Settings, a language change and a
screen flip, so the log travels in `get_resume_state()` as `"action_log"`
(with the last input kind, language and form) and `load_level()` restores it
when it resumes.

One event is a small dictionary of plain data:

| Key | Meaning |
|---|---|
| `k` | the event code (table below) |
| `t` | seconds since the log began, in steps of 0.5, on a clock the board advances in its `_process` while the board is on screen. It runs during hints, the tutorial and the replay (so reading time can be measured) and stands still while the board is away in Settings **(call: 0.5 s is enough for every measure and coarser than a typing rhythm)** |
| `w` | the wave: the one being planned, or during a replay the wave that was fired (`WaveClock`'s wave, not `session.turn_index`, which has already moved on) |
| `via` | `"touch"`, `"mouse"` or `"key"`; left out when unknown |
| others | per event, below; cells are `[x, y]`, operator types are the internal ids (`"adder"`, ...), directions 0-3 as in `turns[].layout` |

Event codes. They name the action, never the look, so they survive a redesign.

| `k` | When | Extra keys |
|---|---|---|
| `plan` | planning of a wave begins (also after a rewind and a restart) | |
| `select` | an operator is armed in the tray or by its key | `op` |
| `pick` | a placed operator is selected (first tap or Confirm on it) | `cell` |
| `clear` | the armed operator or the selection is dropped | `how`: `tray`, `back`, `secondary` |
| `place` | an operator is placed | `op`, `cell`, `dir` |
| `move` | a placed operator is moved | `op`, `from`, `cell` |
| `rotate` | a placed operator is turned | `cell`, `dir` |
| `remove` | a placed operator is removed | `cell`, `how`: `button`, `key`, `secondary`, `hold` |
| `refuse` | an edit is refused | `what`: `place` / `move` / `rotate` / `remove` / `select`; `why`: the rule's code; `on`: what the cell holds (below); `cell` when there is one |
| `press` | a press or hold on a board cell that starts no action | `on`; `cell`; `how`: `tap` / `hold` |
| `pulse` | a pulse starts | `auto`: true when the countdown fired it |
| `skip` | the player skips the replay (never the game's own calls, never the end banner) | `step`, `steps`: how far the replay had got |
| `hint` | a hint is shown | `tier` |
| `hint_close` | the hint goes away | `by`: `player` (Hide, Escape) or `auto` (pulse, rewind, tutorial, restart, end) |
| `rewind` | a rewind happens | `to`: the wave gone back to |
| `rewind_refuse` | a rewind is refused | `why` (these already have codes) |
| `restart` | the level is restarted | |
| `tut_open` | the tutorial opens | `again`: true when reopened from the hint |
| `tut_step` | a tutorial step is shown | `step` |
| `tut_close` | the tutorial closes | `skipped`: true when closed before its last step |
| `marks` | the mistakes toggle | `on` |
| `lang` | the language changed during the level | `code` |
| `flip` | the screen form changed | `form`: `portrait` / `landscape` |
| `leave` | the player goes to Settings and comes back, or leaves for the menu | `to`: `settings` / `menu` |

`on` is what the cell holds: `empty`, `emitter`, `observer`, `barrier`,
`operator` or `outside` (a drag dropped off the grid is `refuse`, `what: move`,
`why: outside`). A press on an Observer with an operator armed reaches the
board as a refused placement, so measure 4 counts `press` and `refuse` together
by `on`.

`why` is a fixed list of short ids for the rule that refused (for example
`occupied`, `no_stock`, `locked`, `nothing_selected`). Some edit refusals today
return silently or are decided in the input handlers; the builder gives every
refusal a code at the place that decides it. An unknown reason is `other`,
never a text.

`lang` and `flip` are appended by the new board when it resumes and finds the
language or the form different from what the restored log last knew.

Not recorded: cursor and focus movement, pointer movement, rotating an armed
operator before it is placed (the placed `dir` carries it).

**The input kind.** Only the raw handlers know the device. The board keeps the
kind of the last input event it saw (`touch`, `mouse`, or `key` for keyboard
and gamepad together) and stamps each event with it. `how` and `via` are not
known inside the action functions today; they may take an optional trailing
argument, or the log reads the board's "last input" state.

**Rewind.** A rewind appends a `rewind` event, then a `plan`, and keeps
everything before it. The log is never cut.

**Limits.** The serialised events of one attempt are at most 40,000 bytes,
enforced in `PlayReport` when the attempt is built, with a test that builds the
worst case. Over the budget, the oldest events that are not `plan`, `pulse`,
`rewind` or `restart` are dropped first and counted per code in `dropped`. The
log itself stops at 2,000 events of any kind. Appending is a dictionary and an
array push; nothing is serialised during play.

### 4.2 What is sent (`src/systems/play_report.gd`)

Only when the level is `detailed` and the player agreed to the new text (4.4),
each attempt gains:

- `events` and, when anything was dropped, `dropped`.
- `context`, the state when the attempt ended (the `lang` and `flip` events
  give changes before that): `lang`, `form` (`portrait` / `landscape`),
  `compact` (bool), `font_scale`, `touch_only` (bool), `reduced_motion` (bool,
  it changes the replay and so explains skips), `timer` (the auto-pulse
  setting), `tutorial` (`opened` / `none`: whether it was opened in this log).
  The board gathers it into the summary; `PlayReport` stays pure.
- `waves`: per wave `{wave, plan, replay, auto}` from the summary's
  `timing.waves`, which the board already has and drops today.
- `first_win` (bool), which the board already computes and only the anonymous
  count uses.

Not sent **(call)**: the colour-blind mode and high contrast (no measure uses
them, and rare combinations single a tester out), the mistake kinds of
`AttemptAnalysis` (they are worked out later, for the result screen, and no
measure here needs them; a later change may add them), the window's size in
pixels, the user agent beyond the family the server already keeps, key
bindings, the haptics setting. Whether a screen reader runs is not known to
the game.

`PlayReport.MAX_TURNS` becomes 20; the server has always refused more.

**Leaving a level.** Today a level left for the menu sends nothing, so the
plays where a tester gave up are invisible. See section 7, question 3.

**Sending.** An attempt that carries `events` goes in a batch of its own when
its body is over 30,000 bytes, so it stays under the 60,000-byte keepalive
limit that lets a send survive a closed tab. The queue file is written once
per finished attempt, as today; with the 40,000-byte budget its worst case is
about 2 MB for 50 queued attempts, so the builder measures that write on a
phone and, if it costs a frame, moves the events of queued attempts to a file
per attempt.

When the player goes down from Detailed, queued attempts lose `events`,
`context`, `waves` and `first_win` together with `turns`.

### 4.3 The server (`services/equilibrium-api/`)

- `schemas.js`: the new keys on the attempt, all optional, each strict inside:
  fixed enums for `k`, `via`, `what`, `why`, `on`, `how`, `by`; bounded
  numbers; no free text anywhere. Sent with `detail: "anonymous"` they are
  dropped, as `turns` is.
- Migration `004_attempt_actions.sql`: one table `attempt_actions`
  (`attempt_id` primary key, references `attempts` with `ON DELETE CASCADE`;
  `events jsonb`, `context jsonb`, `waves jsonb`, `dropped jsonb`) and a
  `first_win` column on `attempts`.
- `DELETE /testers/:id` deletes `attempt_actions` explicitly, in the same
  transaction as the rest, and the delete test proves no row is left.
- **Retention.** A daily job deletes the `attempt_actions` and `attempt_turns`
  rows of attempts older than 12 months. What the consent text says about this
  is section 7, question 1.
- An export script writes the measures of section 6 per build, language, input
  kind and form as CSV. It leaves out any group with fewer than 5 testers, so a
  rare combination (one Romansh tester on a phone) is not shown alone.

**Order of release.** The server drops keys it does not know and still answers
200, and the game then forgets the attempt. So the server must be live with
this change before any game build that sends the new keys; otherwise the
events are lost without an error.

### 4.4 Consent

- `SettingsManager` gains `play_data_terms` (an integer in `settings.cfg`,
  section `play_data`): the version of the Detailed text the player agreed to.
  Today's text is version 1; this change is version 2
  (`PlayReport.TERMS_VERSION`). A stored `detailed` with no terms key reads
  as 1. Every answer on the question card and every choice in Settings stores
  the current version.
- The new keys are sent only when the level is `detailed` **and** the terms are
  2 or more. Until then a Detailed player keeps sending exactly what version 1
  named.
- `should_ask()` is true when the player was never asked, or when the level is
  `detailed` with terms below 2. The second case shows the question once more
  on the title (web only). Its shape is section 7, question 2.
- Turning sharing down or off works as today, in one step, in Settings,
  Progress.

**The new English texts** (each is one catalog key; the six translations say
exactly what the English says about the data, as 15.21 requires):

- The Detailed button's description: "Sends the level counts and the same as
  results only, plus everything you do on the board in each try: every operator
  you pick, place, move, turn or remove, every press the game does not accept,
  every pulse, hint, rewind, restart and tutorial step, in order, with the time
  of each and whether you used touch, a mouse or keys. Also the game's
  language, upright or landscape, text size, reduced motion and the timer
  setting. Linked to your sign-up if you signed up on our site in this
  browser." The sentence on how long it is kept follows question 1.
- The card body's Detailed sentence: "Detailed adds everything you do on the
  board, with its time, linked to a sign-up."
- Settings, "Share play data" help and the desktop line: the same change.
- A last line on the card and in Settings: "Full details:
  equilibrium.solorpunk.com/#privacy".

The card must still pass `screens/shots.gd` "short by 0" in every language at
960x540 and 1280x720, and upright its body scrolls inside the card (it sits
4 px from the edge at 360x560, font scale 2.0, already). If the longer text
cannot fit at 960x540 at font scale 2.0, the body scrolls there too and the
measurer's rule for that card changes with a stated reason.

### 4.5 The privacy text on the site

The landing page's Privacy section (`docs/landing/index.html`, `#privacy`) is
where the full text lives. In the same change as the game's text:

- its "Detailed" paragraph says what section 4.4 says;
- "No ads and no tracking scripts" becomes "No ads and no third-party
  tracking. The game records your play only if you choose it, as described
  above.";
- it gains: who holds the data and how to reach them, the purpose, that the
  basis is consent and how to withdraw it, how long the data is kept, how to
  ask for a copy or a correction, and the right to complain to a data
  protection authority.

The landing session owns that page and changes it only on the owner's word.

## 5. Constraints

- The simulation stays pure; time stays UI state (15.14). The log is fed by the
  board and `WavePacer`, never by `GameSession`.
- Every new player text goes through `I18n` in all seven languages in the same
  commit; `i18n_extract.gd` 0 / 0 / 0, `i18n_pseudo.gd` clean.
- No test sends anything: `PlayTelemetry.Platform` recorder and
  `web_override`, as today.
- Off the web nothing is sent, as today. The log is still kept in memory there
  so tests and the debug console can read it.
- The Dark Stage session is changing how `game_board.gd` draws, in its own
  branch, at the same time. The recording touches the board only with one-line
  calls at the action functions and one small helper block, to keep the merge
  easy.
- The build version sent with each batch is what separates the old look from
  the new: each test build raises `application/config/version`.

## 6. The measures this must make possible

From the Dark Stage session, to compare the old look with the new; each is
computed from `events`, `waves` and the attempt row:

1. Time from a wave's `plan` event to its first `place`.
2. `refuse` events per wave, by `why`.
3. A `hint` with no place, move, rotate or remove before the next `pulse`,
   split by whether the player closed the hint (`hint_close`, `by: player`).
4. `press` and `refuse` events together, by `on` (empty cell, Emitter,
   Observer, Barrier, operator, outside).
5. `skip` events per attempt.
6. Waves played before the first win of a level: per tester and level, the
   `pulse` events (so waves undone by a rewind and tries before a restart
   count) up to and including the attempt with `first_win` true.

And for the owner's three questions: every one of these split by `lang`,
`via`, `form` and build; the `refuse` and `press` tables as the list of things
players tried that the game has no action for; the count of `place` then
`remove` of the same operator within one wave as a sign of trial and error.

## 7. For the owner

These are not the builder's to decide. Each has a recommendation.

1. **How long, and what the text promises.** Proposed: the per-action and
   per-wave detail is deleted after 12 months, and the text says exactly that:
   "The detail is deleted after 12 months; results stay until you delete
   them." The other way is to delete everything Detailed sent, the results and
   the sign-up link too, after 12 months. Recommended: the first.
2. **The second question.** Someone who chose Detailed under the old text must
   be able to keep exactly that. Recommended: the card says in one sentence
   what is new ("New: every action on the board with its time, and your
   language and display settings"), and has "Share everything, with the new
   data" and "Keep what I share now". Escape keeps what they share now, and
   they are not asked again; Settings still offers the full Detailed. The
   other way is the three usual buttons, where a dismissed card moves the
   player down to "Level counts only", empties their unsent results and cuts
   their sign-up link.
3. **Levels a player gives up on.** Today leaving a level for the menu sends
   nothing. Recommended: at Detailed, leaving for the menu sends the attempt
   with the outcome `incomplete` and its log, because giving up is the clearest
   sign of a gap. A closed tab still sends nothing.
4. **Leaving the test list.** "Take me off the test list" deletes the sign-up
   but leaves that tester's play data on the server, and a tester who cleared
   their browser cannot reach it with "Delete my play data". Recommended:
   leaving the list also deletes the linked play data, and the privacy text
   gives a contact for anyone who cannot use either button.
5. **Who holds the data.** The privacy text needs a name and a contact address.
6. **Age.** The game does not ask a player's age. In the EU a child below 13
   to 16 (it differs by country) cannot give this consent alone. Either the
   test is for adults and says so on the site, or Detailed needs an age
   question. Recommended: adults only, said on the site.
7. **Where the data sits.** The server is on Railway behind Cloudflare. If the
   database is outside the EU, the privacy text must say so.
8. **The landing page change** (section 4.5) needs your go-ahead to the
   landing session.

## 8. Left to the builder

- The exact reason-code list, taken from the refusals the code has today,
  including the ones that return silently now.
- Where the "last input kind" is kept (the board, or `InputMode`).
- How the retention job runs on Railway (cron service or a check at startup).
- The export script's language and CSV columns.
- Unit tests for `ActionLog` (the byte budget, rewind and restart keep events, time steps, to_data and
  restore), the log surviving Settings, a language change and a flip, for
  `PlayReport` (new keys only at Detailed with terms 2, strict shapes), the API
  tests (schema refusals, delete, retention), a board smoke pass that performs
  each action once and reads the log, and the consent card's fit in seven
  languages.
