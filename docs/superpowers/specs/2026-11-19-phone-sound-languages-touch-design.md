# Phone fixes: sound on silent, language bar, touch help — design

Three small changes from testing on a phone (2026-11-19). The portrait layout
is a separate, larger design and is not part of this one.

## 1. Sound plays on a silent iPhone

**Why.** On the tester's iPhone the game made no sound. iOS Safari treats Web
Audio as "ambient" sound, which the ring/silent switch mutes, and nothing in
the game or its HTML page asks for anything else.

**Decided by the user:** the game plays even when the phone is on silent. The
cost: starting the game's sound pauses other audio the player has playing
(a music app).

**Approaches.**
- (chosen) One small script in the page head that sets
  `navigator.audioSession.type = "playback"` when the browser has it
  (Safari 16.4 and later; every other browser lacks it and is left alone). It
  goes in `html/head_include` of the Web preset in `export_presets.cfg`, so the
  godot-aria shell (an addon) is not edited. It runs before the engine creates
  its AudioContext. The `/play/` policy already allows inline scripts.
- A silent looping `<audio>` element started on the first touch: also works on
  iOS older than 16.4, but it shows media controls on the lock screen and adds
  a media element to a page that has none. Not done (my call); revisit only if a
  tester on old iOS reports silence.
- Setting it from GDScript through `JavaScriptBridge`: runs a frame later,
  after the AudioContext exists and outside the touch. Not done.

**Builder notes.**
- Wrap it in try/catch; it must never stop the game loading.
- `tests/unit` cannot see the web page: add a check (in an existing export or
  preset test, or a new unit test reading `export_presets.cfg`) that the head
  include contains the guarded line, so a later preset edit cannot drop it.
- Not verifiable here: a real iPhone. The tester checks after the deploy.
- Spec: a new ruling in section 15 ("Sound on phones"), and the spec's audio
  line (around line 522) points to it.

## 2. Language order and the title's language bar

**Asked by the user:** order Romansh, Dutch, Polish, English, Hebrew, Russian;
the language picker at the bottom, horizontal; after a pick it collapses to the
one chosen flag; at first it shows open for 4 seconds.

**What changes.**
- `I18n.LANGUAGES` becomes `[rm, nl, pl, en, he, ru]`. All three pickers (title,
  HUD popup, Settings row) follow it. A new player still gets English, or the
  browser's language; the order decides nothing else.
- **Title screen only** gets the new bar (my call: the HUD is already one flag
  with a popup, and the Settings row is a list of settings). The bar sits
  centred at the bottom edge, one row, pinned left to right in Hebrew like
  today's column, flags at least 44 x 44.
- **Open / collapsed.** Open: all six flags in a row. Collapsed: only the
  chosen flag with a small open mark; a tap, click or Confirm opens the row in
  place (not a popup). Picking a flag switches the language and the bar comes
  back collapsed.
- **First show.** The bar is open when the title first appears in a launch and
  collapses after 4 seconds. Once per launch (a static flag, like the settings
  tab memory), so the title reopening after a language change, Settings or
  level select starts collapsed. The 4 seconds wait while a flag has keyboard
  focus or the pointer is over the bar (my call: a collapse must not pull the
  focus away from a keyboard or screen-reader player). Under reduced motion and
  high contrast it opens and closes without animation.
- **Keyboard.** Left / Right along the open row; Down from the last menu button
  reaches the bar, Up from the bar returns to the menu. After a language change
  the focus lands on the collapsed flag.
- The play-data question disables the collapsed flag too (today it would
  escape, since the compact opener is not in `flag_buttons()`).
- The browser note that already sits at the bottom moves up above the bar (my
  call). The title's height fit counts the bar.

**Builder notes.** `test_i18n.gd:17` and the keyboard walks in
`test_language_smoke.gd` follow the new order and the row; the timer is driven
with a `step(delta)` in tests, never real waits; any new text goes through
`I18n.t` into all five catalogs; `i18n_pseudo.gd` (also `--rtl`, `--size
960x540`) and `shots.gd` (both sizes, `--lang he`, `--touch`) pass. Spec 15.22,
CLAUDE.md and the headers of `i18n.gd`, `language_picker.gd`,
`title_screen.gd` follow.

## 3. Touch help on the board

**Asked by the user:** explain the touch actions, such as hold to remove and
tap to rotate.

**Found:** the gestures already work (spec 15, touch ruling): tap an operator
to select it, tap it again to turn it, hold 0.5 s to remove it, drag to move it.
What is missing is the explanation: the touch status line never says hold to
remove, and a hold shows nothing until the operator vanishes.

**What changes.**
- While key hints are hidden (a touch phone), the selected-operator status line
  reads "%s selected. Tap again to turn, hold to remove, drag to move." The
  spoken form and the keyboard form stay as they are. All five catalogs.
- A ring around the held cell fills over the 0.5 s while a finger holds an
  operator, appearing only after 0.15 s so a quick tap shows nothing. It uses
  existing tokens, no glow; under reduced motion it still fills (it is
  progress, not decoration) but without easing.
- Gestures do not change (my call: "tap to rotate" stays "tap again", because
  the first tap selects for drag and the Remove button).

**Approaches considered.** A new level-1 tutorial step for remove (more
discoverable, but it changes level 1's step count, its fit checks and every
pseudo-locale state) and a one-time touch overlay (needs saved state and a
wave-clock hold). Both left out (my call); the status line is read every time
an operator is selected, and the ring teaches the hold by being seen.

**Builder notes.** `test_touch_hints_smoke.gd` checks the new touch text (no
keys, spoken form keeps them) and the ring (drawn after 0.15 s, gone on release
or remove), driven with step(), not real time. The longer line fits the HUD at
960x540 and font scale 2.0.

## Order and checks

Sound first (one deploy, the tester checks the iPhone), then languages, then
touch help; one full test pass (unit, smoke, i18n, shots at both sizes), one
web export, one deploy, after review.
