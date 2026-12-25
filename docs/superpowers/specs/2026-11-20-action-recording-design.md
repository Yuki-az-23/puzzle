# Action recording: the path of an attempt

Date: 2026-11-20. Status: **implemented** by
`docs/superpowers/plans/2026-11-20-action-recording.md` (build 0.27.0) and
written into the main spec as section **15.28** of
`2026-05-14-operator-matrix-design.md`, which extends 15.21 (play data). The
owner answered section 7 on 2026-11-20. Of the two facts to be supplied, 7.7
is settled (the database and the API run in the EU, `europe-west4`, the
Netherlands) and 7.5 too (the holder is "the Equilibrium playtest (solorpunk.com)", contact
az@noit2.com, filled in on 2026-11-24, commit f56b84b; the site build refuses
a page with a placeholder left). One more release blocker is open: the
queue write of 4.2 measured on a phone in a debug web build (`telemetry fill`,
under 16 ms). Task 7b of the plan was built (a file per queued attempt's
events; 2.7-3.0 ms per queued attempt on a desktop Mac); the phone run is
still to be made. Nothing here is legal advice.

Where this document left a choice, the plan's "Decisions made in this plan"
settled it, and its "Rulings after the owner's answers" changed two things;
both override the text below where they differ. In short:

- `w` and `rewind.to` are 1-based; `tut_step.step` is the tutorial's own
  0-based index. `remove.how` is optional (a call with no input path has none).
- The reason codes are `locked`, `dialog`, `outside`, `occupied`, `blocked`,
  `no_stock`, `unavailable`, `nothing_selected`, `no_operator`, `other`.
- The input kind is kept by the board, not by `InputMode`.
- Events past 2,000, and those dropped for the byte budget, are counted per
  code in `dropped`; the kept kinds (`plan`, `pulse`, `rewind`, `restart`)
  are dropped last, not never, so an attempt always fits.
- Leaving a level is sent only after a player action, through
  `GameEvents.level_left`; it is not counted in the save and sends no count.
- "Keep what I share now" is final (`play_data_terms_seen`).
- **The age answer can be given again** (ruling; 4.4 and decision 6 had it
  final): after "No", the two options in Settings stay enabled (their help
  says "For players aged 16 and over") and picking one asks once more; on the
  title's card they are disabled, with that sentence on the card.
  While sharing is Results only or Detailed and the answer is not "Yes",
  nothing is sent, queued or linked under a number; "No" also runs the
  "Delete my play data" path. The question is asked when such a choice is
  pressed, not before the card shows its buttons; a player already at one
  of them with no answer is asked on the title.
- The totals take only attempts with an action row (Detailed, terms 2)
  created on or after `RETENTION_START`; the job is off until that is set. A
  calendar month is summed once, on the day its first day turns 3 months old;
  rows are deleted day by day at 3 months. `pulses_to_first_win` in the totals
  is a within-month sum.
- `DELETE /signup` deletes the linked tester's rows but does not mark the id
  as deleted.
- The daily job runs inside the API process; the public files are API routes
  cached by the Worker; the export is `scripts/measures.mjs`.
- The Detailed text also names the small layout, whether the device is touch
  only, and that a try left for the menu is sent; the terms card shows the
  whole Detailed description.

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
  deletable by the player, deleted by the server after 3 months, and open
  only to players who say they are 16 or older.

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
| `clear` | the player drops the armed operator or the selection (what was armed or selected also ends, with no event, at `restart`, `leave` to Settings, `lang` and `flip`) | `how`: `tray`, `back`, `secondary` |
| `place` | an operator is placed | `op`, `cell`, `dir` |
| `move` | a placed operator is moved | `op`, `from`, `cell` |
| `rotate` | a placed operator is turned | `cell`, `dir` |
| `remove` | a placed operator is removed | `cell`, `how`: `button`, `key`, `secondary`, `hold` |
| `refuse` | an edit is refused | `what`: `place` / `move` / `rotate` / `remove` / `select`; `why`: the rule's code; `on`: what the cell holds (below); `cell` when there is one |
| `press` | a press or hold on a board cell that starts no action | `on`; `cell`; `how`: `tap` / `hold` |
| `pulse` | a pulse starts | `auto`: true when the countdown fired it |
| `skip` | the player skips the replay (never the game's own calls, never the end banner) | `step`, `steps`: how far the replay had got |
| `hint` | a hint is shown | `tier` |
| `hint_close` | the hint goes away | `by`: `player` (Hide, Escape) or `auto` (pulse, rewind, tutorial, restart, end, and before `leave` to Settings; up to build 0.43.0 also before `lang` and `flip`: since 0.43.1 the new board shows the same hint, so nothing closes and nothing is logged) |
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
- **Retention (owner).** Play data under a tester number lives 3 months. A
  daily job first adds every attempt older than 3 months to the anonymous
  totals of 4.6, then deletes its `attempt_actions`, `attempt_turns` and
  `attempts` rows, and a `testers` row left with no attempts and not seen for
  3 months.
- `DELETE /signup` also deletes the play data of the tester linked to that
  sign-up (owner, 7.4).
- `incomplete` attempts sent when a level is left for the menu (owner, 7.3)
  need no schema change: the outcome exists.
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
  `detailed` with terms below 2, or when the level is `anonymous` or `detailed`
  and the age question (below) was never answered.
- **The second question (owner, 7.2).** A Detailed player with terms below 2
  sees one card on the title (web only): "New in Detailed: every action on the
  board with its time, and your language and display settings." with two
  buttons, "Share everything, with the new data" (terms 2) and "Keep what I
  share now" (stays at terms 1; focus is here and Escape chooses it). It is
  not shown again; Settings still offers the full Detailed.
- **Age (owner, 7.6): 16 and over.** Anything stored under a number is for
  players aged 16 or more. Before the card offers "Results only" or
  "Detailed", and before Settings lets either be chosen, the game asks once:
  "Are you 16 or older?" with "Yes" and "No" (focus on "No", Escape is "No").
  The answer is kept in `settings.cfg` (`play_data_age_ok`) on the device and
  is never sent. With "No", only "Off" and "Level counts only" can be chosen
  (the counts carry no number and cannot describe a person); the two other
  options are shown disabled on the title's card with "For players aged 16 and
  over" on the card (in Settings they stay enabled with that sentence in the
  row's help, and picking one asks again: the owner's ruling), and a player
  who was at Results only or Detailed is moved to Level counts only, with the
  usual effect (unsent attempts dropped, the link cut). A player under 16
  plays the whole game with nothing collected that could profile them. The
  age is what the player says; the game does not check it.
- Turning sharing down or off works as today, in one step, in Settings,
  Progress.

**The new English texts** (each is one catalog key; the six translations say
exactly what the English says about the data, as 15.21 requires):

- The Detailed button's description (as built: the first wording here named
  fewer things than the log records, so it was extended until it names every
  kind of event, the per-wave results and a try that is left;
  `tests/unit/test_action_log.gd` ties it to `ActionLog.KINDS`): "Sends the
  level counts and the same as results only, plus what you placed on each wave
  and what each wave collected and lost, and everything you do on the board in
  each try: every operator you pick, let go of, place, move, turn or remove,
  every press on the board that does nothing, every press the game does not
  accept, every pulse, hint, rewind, restart and tutorial step, each hint you
  close, each replay you skip, each time you show or hide your mistakes, each
  time you open Settings and each change of language or of upright or
  landscape, in order, with the time of each and whether you used touch, a
  mouse or keys. Also the game's language, upright or landscape, the small
  layout, text size, whether the device is touch only, reduced motion and the
  timer setting. A try you leave for the menu is sent too. Linked to your
  sign-up if you signed up on our site in this browser. Kept under your number
  for 3 months, then deleted; before that it is added to totals with no number
  in them, which we publish for anyone to use."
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
- it says the test is for players aged 16 and over, and that a younger player
  can play with nothing kept under a number;
- it gains: who holds the data and how to reach them, the purpose, that the
  basis is consent and how to withdraw it, the 3 months, the published totals
  and where to find them, how to ask for a copy or a correction, and the right
  to complain to a data protection authority;
- "Take me off the test list" says it also deletes the play data.

The owner gave the go-ahead for this change (7.8). The landing session makes
it, from the final English of this section, in the same release.

### 4.6 The published totals (owner)

After 3 months the data stops being about a tester and becomes a public
summary.

- Before an attempt is deleted, the daily job adds it to a table of totals
  keyed by month, level, build, language, input kind and screen form. A row
  holds counts and sums only: attempts, wins, waves played, the event counts
  per code, `refuse` and `press` counts per `why` and `on`, and the sums the
  six measures of section 6 need. No tester number, no attempt id, no time
  finer than the month.
- A key that fewer than 5 testers contributed to in that month is folded into
  a wider one (language, then input kind, then form become `other`) before it
  is stored, so no published row can be about one person. The tester numbers
  are used for this count and then gone with the rows.
- The totals are published as one CSV and one JSON file, dedicated to the
  public domain (CC0), with a short description of each column, linked from
  the site's Privacy section. Anyone may use them, with no conditions.
- **Cost limit (owner).** Producing and serving the totals may cost at most 3%
  of what running the server costs. So: no new service, no new database; the
  job that deletes also sums, and the files are served by the existing API
  with a cache header so that Cloudflare answers repeat requests.
- "Delete my play data" removes what is still under the tester's number. What
  was already added to the totals cannot be taken out, because nothing in the
  totals says whose it was; the texts say so, as they do for level counts.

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

## 7. The owner's decisions (2026-11-20)

1. **3 months.** Play data under a tester number is kept 3 months, then
   summarised without numbers and published in the public domain, free for
   anyone, with no conditions. Publishing may cost at most 3% of the server's
   running cost (4.3, 4.6). *Reading made here, to confirm:* the 3 months
   cover everything stored under a tester number (results, per-wave detail and
   the action log), not only the action log.
2. **The second question:** as recommended (4.4): what is new in one sentence,
   "Share everything, with the new data" or "Keep what I share now".
3. **Levels a player gives up on:** yes, at Detailed leaving for the menu sends
   the attempt as `incomplete` with its log. A closed tab sends nothing.
4. **Leaving the test list** also deletes the linked play data.
5. **Who holds the data:** "the Equilibrium playtest (solorpunk.com)", contact
   az@noit2.com (supplied 2026-11-24).
6. **Age: 16 and over.** A player under 16 can play everything; nothing that
   could profile them is ever collected (4.4). *Reading made here, to
   confirm:* "Level counts only" stays open to them, because a count has no
   number and says nothing about a person.
7. **Where the data sits:** still to be supplied (whether the Railway database
   is outside the EU).
8. **The landing page change:** go-ahead given.

## 8. Left to the builder

- The exact reason-code list, taken from the refusals the code has today,
  including the ones that return silently now.
- Where the "last input kind" is kept (the board, or `InputMode`).
- How the daily job (totals, then deletion) runs on Railway: a cron service or
  a check at startup.
- The export script's language and CSV columns.
- Unit tests for `ActionLog` (the byte budget, rewind and restart keep events, time steps, to_data and
  restore), the log surviving Settings, a language change and a flip, for
  `PlayReport` (new keys only at Detailed with terms 2, strict shapes), the API
  tests (schema refusals, delete, the totals and their groups of five, deletion
  after 3 months, leaving the list), the age question and the second question, a board smoke pass that performs
  each action once and reads the log, and the consent card's fit in seven
  languages.
