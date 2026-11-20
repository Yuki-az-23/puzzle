# Story Phase 1: follow-ups

Phase 1 (names and the content note, spec 15.27) was built on 2026-11-20 from
`2026-11-20-story-phase-1-names.md` and reviewed task by task and as a whole
branch. This file keeps what the reviews found and did not fix, and the rulings
made while building, so they outlive the scratch ledger.

## Decisions by the owner (2026-11-20)

- The general word for a particle type is "type" in level texts. Level 17 keeps
  "note" and says once that a note is a type of particle.
- In the content note's translations "grief" is the everyday word for sorrow,
  never a word that means mourning after a death (spec A.11 rule 1), and
  "guilt" is the feeling.

## Rulings made while building

- R1. Phase 1 started before `portrait-layout` merged. Cost: conflicts in
  `creator_splash.gd` and the fit tests when portrait lands; the portrait sizes
  (390x664, 360x560, 430x740, 768x1024) are unchecked.
- R2. An internal literal that trips the one-source name rule is renamed or
  exempted with a comment; the rule is never weakened.
- R3. No player sentence puts "a" or "an" before a particle name; sentences are
  reworded (plural, or "the").
- R4. Board tags are "E1" / "O2", built in `Names`, never translated.
- R5. The catalogs' `_notes` / `_glossary` were cleaned in the docs task.
- R6. Polish and Russian sentences that still said "kolektor" / "приёмник" were
  rewritten to say Observer, without a native speaker.
- R7, R8. Small review findings were fixed together with the serious ones, in
  one round each, instead of one by one.

## Needs a native speaker

All five catalogs are still `draft`. The reviews were least sure of:

- Content note: pl "żalu" (may read as regret; alternative "smutku"), rm "il
  led" (alternatives "cordoli", "tristezza") and "sentiment da culpa", ru
  "касается" (can read as "concerns").
- World headings: nl "Opwelling" (also "impulse"), rm "Auzada", he "נחשול", pl
  "Podprąd" for Undertow (reads as "pod prąd", against the current), he
  "משיכה" for Undertow (reads as pull or withdrawal), rm "Feedback" (left as
  the English word).
- Level 17's new intro sentence in ru and pl; the level 20 hint in ru and pl
  (with undeclined names it is unclear which piece turns which).
- pl: a bare colon after a preposition before an undeclined name in several
  entries; rm: "ran into a Barrier" entries read as fragments; he: "away from
  here" is looser than the English.
- pl and ru particle phrases start in lower case ("okrąg Amplitude"); the
  Polish screen-reader template puts the phrase first in the sentence.

## Design questions for the owner

- A sighted player never sees the word "Emitter" next to the piece, and levels
  2-3 do not name Amplitude or Frequency in a caption, while hints rely on the
  names from level 3. Where should each name first be shown with its shape?
- Level 19's and 21's hints use bare particle names ("merge light Frequency
  ones first") and read like changing a quantity.
- Level 3's hint is hard to follow when heard once.
- Tutorial speech lists every particle by name and density; with the longer
  names it is long.
- The content note looks like the other three splash lines. A small gap above
  it would set it apart (never a warning style).
- Level texts in levels 9-12 say a particle "survives" the Tide. It is about
  passing, not dying; check the word against A.11.

## Code and test follow-ups

- No test pins several filled templates: the tutorial point sentences,
  `WavePreview.describe()`, the broad hints.
- `hud.gd`'s delivery-row tag has no direct assertion (it calls the tested
  helper). The row list's accessible name repeats "Observer" in every row.
- `wave_preview.gd`: "Emitters emit" reads as an echo.
- The Emitter description keys start with two bare slots ("%s %s facing %s")
  and force English word order in every language.
- `Names.particle_phrase()` out of range returns the English "? circle".
- `tests/i18n_pseudo.gd` matches its allowed words in lower case, so "decay",
  "frequency", "barrier" or "observer" in an untranslated text would pass.
- The one-source guard matches the piece words in any case and treats "/", "."
  and "%" as word boundaries. A future internal literal such as a path
  ".../observer.gd" needs an exemption list, not a weaker match.
- he.json still joins two Hebrew compounds with an ASCII hyphen.
- `test_audio_synth::test_synthesis_time` failed once when smoke tests ran at
  the same time; run Godot tests one at a time.

## Not caused by Phase 1

- `screens/shots.gd -- --lang ru --size 960x540` exits 4 on master before this
  work too: the Russian title is 4 px too tall at font scale 0.8 (title and
  title_consent, both contrast modes). The documented sweep measures only
  Hebrew; adding `--lang ru` would have caught it.
