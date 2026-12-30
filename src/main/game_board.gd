extends Control
## The game screen (scene: game_board.tscn): the board the player plays on and
## its HUD.
##
##     GameEvents.go_to(&"game", {"level_number": 7})
##
## Main calls setup(params) before the board enters the tree. The board loads
## the level through LevelManager, creates a GameSession, publishes it as
## GameEvents.current_session / current_board and emits level_started.
##
## NODES (built in code, names from spec 11.1)
##   GameBoard (this Control)
##   |- EntropyBackdrop the landing page's stage behind every level (its
##   |                  ground, the operators' tint and their soft floor
##   |                  reflection, its stepping grain), with the chaos /
##   |                  order patterns on an entropy level (entropy_backdrop.gd;
##   |                  _feed_stage() gives it the pills, _layout() the floor
##   |                  just under the grid's bottom edge)
##   |- GridContainer   one GridCell per cell (glass squares, Emitter orbs,
##   |                  Observer rings; grid_cell.gd); also catches pointer
##   |                  input. It draws every cell's ground and glass (or
##   |                  Barrier) itself, under the cells, as ONE GridGlass
##   |                  mesh (src/grid/grid_glass.gd; built again only when
##   |                  its key changes; grid_glass_mesh() and
##   |                  grid_glass_stats() for tests): a
##   |                  cell drawing them was ~8 draw calls each
##   |  |- CrystalLayer crystal_field.gd: a perfect wave's light and the last
##   |                  level's finale; an internal child in front of the
##   |                  cells, so it lies on the glass and under everything
##   |                  that stands on it (CRYSTAL EFFECTS)
##   |- PathLayer       socket marks, predicted paths and the debug heatmap
##   |- WaveLayer       src/ui/look/wave_layer.gd: the forward waves of a
##   |                  replayed pulse (see LIGHT IN SYNC)
##   |- OperatorLayer   one OperatorView per placed operator
##   |- ParticleLayer   particle_spawner.gd: particles and effects of the replay
##   |- RewindLayer     rewind_effect.gd: the soft "tape pulled back" look of a
##   |                  rewind (spec 15.19); hidden otherwise
##   |- FilmLayer       src/ui/look/film_layer.gd: the page's vignette and
##   |                  fixed film grain over the board, under the cursor and
##   |                  the HUD (none in high contrast, eased out)
##   |- Overlay         keyboard cursor, placement ghost, drag preview
##   |  |- CursorHalo   the cursor's soft light.solus halo (additive, behind
##   |                  the Overlay's drawing; _step_cursor_halo())
##   |  |- GuideGlow    the guide glow's light.solus halo on a guided level
##   |                  (see GUIDE; _step_guide_glow())
##   |- HUD             hud.tscn
##   |- Banner / Flash / Dialog
##   When the HUD's layout plan gives way down to its last step
##   (BoardLayout's page_scroll: the parts and the grid at its cell floor do
##   not fit the height), a PageScroll (ScrollContainer, its child Control
##   "Page") holds GridContainer, the layers up to Overlay, the
##   HUD and Banner, and the board screen scrolls as one page. It exists
##   only then (_update_page(), Hud.page_min_height()).
##   |- Tutorial        tutorial_player.gd: the animated tutorial (spec 15.10)
##
## GRID SIZE (_layout(), spec 15.34): the HUD lays the board screen
##   out with BoardLayout.plan() (Hud.layout_plan()); the cell is the plan's
##   (at most MAX_CELL_SIZE, 104 px, never under the level's cell floor
##   unless the plan says why) and the grid is centred in the plan's board
##   rect, which keeps LOST_MARK_REACH cells free beside it, so the Emitter
##   tags and the lost crosses at its edge stay in the window and clear of
##   the header and the control row. There is no side panel.
##
## LOOK (visual style spec, direction C; spec 15.15, design call 5)
##   The board stays the hero: cells, operators and particles keep their own
##   colours and shapes. The cells are the Dark Stage's glass squares on
##   board.bg (GridCell: Emitters breathe, Observers keep the light they
##   collect); there is no plate, no tick marks and no frame round the grid:
##   in high contrast every cell has its own white outline, the same on every
##   level (a frame had room on some boards only). The keyboard cursor is a
##   rounded focus.ring ring inside the cell's glass square with a soft light.solus halo that eases in and out
##   over LIGHT_EASE_MIN (none in high contrast, under reduced motion or in
##   wireframe). PathLayer draws a faint "+" socket mark where four cells
##   meet, and the wave banner
##   is a chamfered console panel with a rim in its own colour, over the
##   header (THE WAVE BANNER). The end-of-level flash ("LEVEL
##   COMPLETE", "CHAOS REACHED OVERLORD", "ORDER FELL INTO BASIS": a clause,
##   never the bare name of an end of the gauge) is a bold console plate on
##   the board, wrapped to its width and made smaller until its longest word
##   fits it and all its lines fit the window, off the Observers that explain
##   the end where there is room (THE END PLATE). Behind it a full-screen
##   tint rises from 0 to FLASH_TINT_ALPHA over LIGHT_EASE_MIN (real
##   seconds, in every mode) and holds (after a miss on a pieces level,
##   RETRY, it falls over StageLight.FALL_SECONDS); Overlord's tint is stage.chaos (a
##   violet, never red), Basis keeps the grey token status.stasis
##   (board.stasis.dim greys the grid and the operators). The
##   board never shakes. Light (operator auras, cell and cursor halos) is
##   additive LightTextures quads, off in high contrast and under reduced
##   motion. Effects (ParticleSpawner) ease in and out on real seconds; a
##   lost particle is a grey stage.muted cross and its cell's refused(),
##   whose cue is the rose-red board.refused edge on the cell's own rounded
##   square, or on an Observer the quarter of its ring that faces the lost
##   particle (look port design section 7; GridCell), never a dot or a shake.
##
## LIGHT IN SYNC (look port plan 2026-11-24 T5; port design 9a)
##   At the press of Pulse the board builds the turn's ReplayLightPlan
##   (src/systems/replay_light_plan.gd, pure) from the TurnResult and the
##   step seconds, on the look clock (`_look_clock`, real seconds that only
##   move forward). Each acting operator's pill is lit RISE_SECONDS before
##   its particle lands (_fire_lights()), so its light peaks on the arrival,
##   and the same hit starts the operator's own light (WHAT OPERATORS SHOW);
##   _show_operate() keeps the words, sounds and events. Each act sends a
##   forward wave in the operator's colour to the grid's edge (WaveLayer:
##   the wave shader at Full, vertex bands at Light, none under reduced
##   motion or in high contrast), its crest leaving with the light's peak.
##   A speed change rebuilds the plan from now (_replan_lights()); a skip
##   lets the lit pills and live fronts fall (_end_replay_lights()), and
##   the operators' lights, remains and meetings on the particle layer fall
##   on their own too (_finish_replay() clears it without `effects_too`); a
##   rewind fades both. The particles move on the same step clock
##   (_process_replay()), so they land on the plan's arrivals.
##
## LEVEL START (spec 15.30, "Tutorials closed by default")
##   A level's "tutorial" is an animated demonstration with a few words per
##   step, played by src/ui/tutorial_player.gd on miniature grids of its own.
##   It can be skipped at any moment and the level is playable at once. A
##   fresh start (load_level() with show_intro) asks TutorialPolicy
##   (src/systems/tutorial_policy.gd) with SaveManager's facts:
##     - every level with a tutorial opens it on its first visit (spec
##       15.40; while tutorial_seen() is false, set by every opening, any
##       route), except the first stretch (levels 2 to
##       GameTypes.FIRST_STRETCH_LAST, TutorialPolicy.is_first_stretch();
##       first world design Part I, Task 6.4), which opens onto the board
##       with its cue;
##     - after two finished tries that were not won (note_fail() in
##       _begin_ending(); a win or leaving for the menu does not count) the
##       next fresh start opens it once per level (mark_tutorial_popped()),
##       with "Here is how this level works." on the status line behind it;
##       not once the level has a star: it is help for who is stuck (0.43.1);
##     - otherwise a level with a "cue" shows it on the status line
##       (_show_cue(): the cue plus "Press T for the tutorial.", key-free
##       while key hints are hidden; the HUD's help sentence shows it in
##       at most two lines, whole in its tooltip; a line that would be cut
##       with "..." is written as the cue alone, cue_bare_text(), since
##       the Tutorial pill is on screen); it holds nothing (the
##       wave clock runs)
##       and the first board action ends it (_log_add() -> _dismiss_cue();
##       any other status line replaces it too). Closing the tutorial is no
##       board action: on a board nothing has been done to yet it writes the
##       cue again (_on_tutorial_closed(), _board_untouched());
##     - every other level opens straight onto the board.
##   A level with no steps but an "intro" shows the intro in the Dialog
##   panel where the policy says tutorial. restart_level() and a resume show
##   nothing new. On demand: the Tutorial key (KeyBindings.TUTORIAL, default
##   T) and the HUD's Tutorial pill call request_tutorial() (the steps, or
##   the intro panel on a level without steps; the pill is shown exactly
##   when one of them exists, has_tutorial_content(); refused with a
##   gentle line, also announced, while a wave is replayed; once the level
##   is ending only announced, so the outcome line stays); the Hint panel's
##   "Show tutorial" stays. A
##   resume state taken while the tutorial was open ("tutorial_step", spec
##   15.25: a layout flip or a language change) opens it again at that step,
##   and one taken while the cue showed ("cue") writes the cue again, as one
##   taken while the miss line showed ("miss" "line") writes the miss line
##   again (RETRY). A retry after a miss is no fresh start: it asks nothing.
##   TIMER OFF (first world, fix round 1 of Task 6.3): while the player's
##   Auto-pulse timer setting is Off (_timer_off()) the cue lines
##   (cue_text(), cue_bare_text(), cue_short_text(), so the status line and
##   what is spoken) read LevelData.cue_for(true) and the intro panel
##   LevelData.intro_for(true) (the level's "cue_timer_off" /
##   "intro_timer_off", else its normal texts), and open_tutorial() passes
##   the mode to the player, which shows that mode's steps only
##   (TutorialData.steps_for(); _tutorial_has_steps()).
##
## THE HELP SENTENCE (phone audit 2026-12-22, section G)
##   The status line says the next useful act for the board as it is, and
##   once a piece stands always how to send the wave ("Tap the Kin to turn
##   it. All set? Press Pulse."). The words are PlanLines'
##   (src/systems/plan_lines.gd, pure), to which the board describes itself
##   (_plan_facts()). THE ORDER (_plan_forms()): the ready line, follow me's
##   lines, then the plan. Every line has a whole, a short and a tiny form
##   (_write_line()); the HUD writes the longest that fits. A written line
##   names no row, no column and, while key hints are hidden, no key; its
##   spoken form keeps all of them.
##   AFTER AN EDIT (_say_edit()): what happened, then the next act ("Kin
##   placed. Tap it to turn. All set? Press Pulse.").
##   A REFUSAL says what to do instead ("An Emitter stands here. Pick an
##   empty cell."; _reject(), or a line written as an error). It ends with
##   the next action of any sort: every other line, a drag, a hold, the
##   keyboard cursor on another cell and every player's event in _log_add()
##   (_end_refusal()); the refused cell's red edge then falls over its own
##   time (GridCell.end_refused()).
##   A LENT LINE (_lend_line(), _return_line()): "Drop it on an empty cell."
##   while a piece is under the finger and "Keep holding to take it back."
##   while a hold fills its ring stand over the line; it comes back when the
##   finger leaves without an edit.
##   THE END: under "NOT YET" the line says why (_incomplete_forms()).
##   WHICH OBSERVER (faults F23, M19): with several, a written line has a tag
##   ("O2") only while the board draws it (_drawn_tag()), else "One
##   Observer", "The Observers got 0 of 16 and 0 of 14." for several at once,
##   and "This Observer" after a tap on it (the words: AttemptAnalysis, WHICH
##   OBSERVER). What is said has the tag always.
##
## THE WAVE BANNER (phone audit G4; BannerPlace, pure)
##   After a wave its points, what explains them and "PERFECT WAVE"
##   (_wave_parts(); its times are only said) stand over the header for
##   BANNER_SECONDS, while the next wave is planned: between the corner
##   buttons, where the level's name is (in wings beside Levels); a longer
##   text in a free gap between the header's lines, else in the place of
##   whole lines, the ones the player misses least (BANNER_OVER); never over
##   a cell, never out of the window, never over half a line
##   (_place_banner(), _banner_over()).
##   The next touch on the board or any action lets it fade
##   (_end_banner()). A combo's banner stands in the same place.
##   Nothing shines through it while it can be read: its ground is the stage's
##   own. That lets go with the last of the words, so what it covered comes
##   back at once and no empty box is left standing (_fade_banner()).
##   THE END PLATE may stand over the board, since nothing can be done then,
##   but where a band is free it keeps off the Observers that missed
##   (_flash_cells), the help sentence and the gauge, which say how the try
##   ended, and where one is left off the header's other lines, the buttons
##   and the other Observers (_place_flash_label(), _flash_keep_off()).
##
## UPRIGHT LINE (spec 15.35, C.3; phone audit G1)
##   In the sideways phone form only (UiStyle.FORM_SIDEWAYS; a desktop window
##   is never in it), when the plan's cell is under its floor, the help
##   sentence says UPRIGHT_LINE once per level visit (_maybe_upright_line();
##   also announced). It is a tip, so it only opens a wave: it takes the
##   place of the plan status on a board the player has not touched since
##   this wave's planning began (_wave_fresh), stands UPRIGHT_SECONDS and
##   gives way to the line that says what to do; any player action
##   (_log_add()) or any other status line ends it sooner. It never answers
##   an action and never follows the cue, whose end is an action or follow
##   me's guide line: a cue level says it when wave 2 opens. It waits while
##   the cue, the tutorial or a dialog shows, and during a replay. The resume
##   state carries "upright_said" (it was shown on this visit: a flip or a
##   language change does not show it again) and "upright" (it is on screen:
##   written again, not announced, while the phone is still held sideways: a
##   player who has done what it says reads what to do next).
##
## GUIDE (simpler start: silent arming, facing reset, guide glow)
##   - Silent arming (_arm_silently()): on a level that offers exactly one
##     operator type (LevelData.stock_of(); a level fact, not what is left
##     this wave, so a rewind gives back exactly the wave's first planning),
##     every load, every new wave (_enter_plan()) and every rewind arms it,
##     also with none of it left (RUNNING OUT in INPUT: on a one-type level
##     the armed type is always that type), as the tray would (get_armed_operator()),
##     with no announcement, no status line of its own, no ActionLog event
##     and no hint counted; the status line says what the plan status says
##     anyway. Escape does not count it (_armed_silent): one press leaves, as before;
##     a type the player armed is disarmed first. A tray press or number key
##     on it makes it the player's own choice (arm_operator(): announced and
##     logged) and never puts it back (THE TRAY GIVES in INPUT).
##   - Facing: every placement faces right (place_facing(), THE TAP CYCLE
##     in INPUT); nothing remembers a direction.
##   - The glow: on a guided level (LevelData.guide) the first cell of the stored solution's
##     wave-1 arrangement (HintPlanner.target_arrangement(level, 0)) glows
##     while wave 1 is planned on an empty board (guide_cell()). The first
##     placement of a try puts it out for good (_on_operators_changed(); a
##     removal does not light it again, "guide_spent" in the resume state
##     keeps that over a flip or Settings; a rewind to an empty wave 1 lights
##     it again only when no placement was made in this try, as after a
##     Pulse on an empty board); a restart lights it again. It is a GuideGlow halo that rises over
##     StageLight.RISE_SECONDS and falls over FALL_SECONDS, as
##     LookLevel.guide_glow() says: a breath at Full and Light, steady under
##     reduced motion, a focus.ring edge round the cell's glass in high
##     contrast (_draw_guide_edge(); never red). The keyboard cursor starts on
##     that cell (_default_cursor()), and the level's entry announcement
##     names it ("... Start on row 3, column 5.").
##   - The guide hold (spec 15.36, moved by the first world design Part A
##     from the guided level 1 to the countdown step): on
##     GameTypes.FIRST_COUNTDOWN_LEVEL (14, the first level with a
##     countdown) wave 1's countdown starts at the first placement; until
##     then guide_hold() is true and the WavePacer holds the clock
##     (WavePacer.HOLD_GUIDE; Pulse shows "‖" with the full time). It is not
##     the level's "guide" (level 1 keeps only the glow; it has no
##     countdown). Every load that is not a resume and every restart hold
##     again; the first placement of the visit (by any route,
##     _on_operators_changed()) releases it, and a removal or a move does not
##     hold again. "guide_hold" in the resume state keeps it over Settings, a
##     language change or a flip (the raw hold, so a visit to Settings that
##     turns the timer from Off on before the first placement still holds).
##
## FOLLOW ME (spec 15.30 as amended 2026-12-11; the FOLLOW block after
## _find_guide_target())
##   On levels 1-28 (TutorialPolicy.FOLLOW_LAST_LEVEL), on a visit that starts with at least one finished try
##   that was not won (two on the first stretch, 2 to
##   GameTypes.FIRST_STRETCH_LAST, TutorialPolicy.FAILS_TO_FOLLOW_STRETCH)
##   and no star yet, and (spec 15.30 amended 2026-12-12)
##   on levels 1 and 11-13 (TutorialPolicy.FIRST_VISIT_PLAIN) and every
##   teaching level above the first stretch (a "cue"; never 2-10, Task
##   6.4) while the level has no
##   finished try at all, the board plays the stored solution's
##   moves of each wave itself, and the player repeats them. Whether a visit
##   has it is TutorialPolicy.follow_on(), asked on every load (a
##   restart too) from SaveManager's attempts, fails and stars; nothing is
##   stored. On a first visit the tutorial opens first and the demo starts
##   when it closes. On a pieces level the second miss of a visit turns it
##   on and makes it due once (RETRY), and a resume after a miss keeps the
##   visit's choice ("miss" "follow_on") instead of asking again.
##   WHAT to show is the pure FollowPlan (src/systems/follow_plan.gd: the
##   steps, the still marks, the timeline), the painter is FollowMarks
##   (src/ui/follow_marks.gd), and LookLevel says whether it moves
##   (follow_motion()) and how the ghost is drawn (follow_ghost(),
##   follow_form() here). This block is only the driver.
##   - It is a look and a sentence, never a hint and never a rule: no
##     hints_used, no ActionLog event, no play data, no score. GameSession
##     knows nothing of it. It never sets hint_visible.
##   - Each wave (_follow_begin_wave(): load_level(), _enter_plan() and
##     rewind()) takes its target from HintPlanner.target_arrangement() and
##     asks once whether the stored line can still win: wave 1 always,
##     later waves when every fired wave was the stored one
##     (FollowPlan.on_line()) or HintPlanner.line_wins() says so. When it
##     cannot, the wave is quiet (follow_active() false); a rewind or a
##     restart asks again.
##   - The demo of a wave is due once (`_follow_pending`; `_follow_shown` is
##     the wave whose demo has started, "follow_shown" in the resume state).
##     It starts in the frame loop (_step_follow(), so a board whose loop
##     is stopped never holds the clock) when the board can be edited, no
##     pointer is down, the wave banner is gone, no hint shows, neither the
##     HUD's language popup nor the debug console is open (_follow_waits())
##     and the game has announced nothing for FOLLOW_QUIET_SEC (the web's
##     live region has no queue: the entry line and the cue, the tutorial's
##     close and a rewind's line are heard first); so with two fails it
##     starts when the tutorial closes. At the start the steps
##     are built from the board as it stands and the placement facing, the
##     still marks and the cells' notes appear, and one announcement says
##     "Follow me." and one whole sentence per step (a removal's names the
##     hold and, where the remove action has one, its key:
##     _follow_remove_sentence()). A cell's note (_follow_note()) says what
##     its mark asks; on a swap cell (FollowPlan THE SWAP CELL) it says that
##     the operator there goes first. Then the animation
##     plays (FollowPlan.pose_at()), unless LookLevel.follow_motion() is
##     still (reduced motion) or there is no step. A restart plays wave 1's
##     demo again, a rewind the demo of the wave gone back to; a board
##     resumed after Settings, a language change or a flip shows the marks
##     only: no replay, no announcement.
##   - follow_hold() is true exactly while the animation plays: the
##     WavePacer holds the clock (WavePacer.HOLD_FOLLOW, asked after the
##     guide hold). The clock runs while the player repeats the moves. One
##     frame moves the animation on by FOLLOW_MAX_FRAME_SEC at most (the
##     clock's own cap), so a hidden tab or a locked phone coming back does
##     not end it unseen; behind the language popup or the debug console it
##     stands still.
##   - Input is never held back. The first board action ends the animation
##     and counts (_follow_cut(): any player event or pulse of the action
##     log, a pointer press on the grid, a turn of the armed operator, any
##     change of the operators); so do a dialog or the tutorial opening and
##     reduced motion switched on. A cut never ends the wait for a demo
##     that has not started: closing the tutorial is a player event too.
##   - The still marks (FollowPlan.marks(), follow_marks_now()) stay on the
##     cells that do not match yet and are computed again on every change
##     of the operators (_follow_refresh()); a pulse takes them, the cells'
##     notes and the ready cue away, and a board that wins as it stands has
##     none, also with a piece too many on it. They are drawn first on the
##     Overlay, under the placement ghost and the cursor ring
##     (_draw_follow()); where the board's own placement ghost stands on a
##     target cell the mark leaves its pill out. While the animation plays
##     the board's placement ghost is not drawn. A visible hint hides the
##     marks and the notes.
##   - THE GUIDE LINE (2026-12-12): while the marks show and the board is
##     not the stored wave, the plan status (_plan_status()) is the NEXT step
##     of FollowPlan.steps() from the board as it stands, in finger words
##     (tap, hold, drag), the operator named as the tray tile shows it
##     (Names.signed(): "Kin [+]", name and sign joined by a no-break space,
##     NBSP; JoinedWords keeps them so on the web), and ONE cell: "the framed cell",
##     the NOW FRAME below (not "ringed": the Emitters and Observers are
##     rings; the later steps' marks are dim and dashed, the frame is solid
##     and lit). _follow_guide():
##       place, its type not armed  "Follow me: tap Kin [+], then tap the
##                                  framed cell."
##       place, armed               "Follow me: tap the framed cell to place
##                                  Kin [+]."
##       move                       "Follow me: drag the framed Kin [+]
##                                  along its arrow."; where the move has no
##                                  arrow (THE MOVE ARROW below) "... to
##                                  the dashed one.", its ghost
##       turn                       "Follow me: tap the framed Kin [+] until
##                                  it faces up."
##       removal                    "Follow me: tap the framed Kin [+] until
##                                  it is gone." (THE TAP CYCLE: the tap on
##                                  up clears the cell)
##     with the rotate key in a turn while key hints show (spec 15.23: "... or
##     press R ..."), except a turn through up (FollowPlan.crosses_up(): its
##     taps clear the cell and place it again; R wraps, another count).
##     Its spoken form is "Follow me." and the step's whole sentence with the
##     cell named and the key kept (a removal: "... tap it until it is gone,
##     or press X."). Where the whole line would be cut ("..."), the HUD
##     writes its short form (FORM_SHORT: no "Follow me:", no key, "Tap the
##     framed Kin [+] until it is gone."; Hud.set_status() `cue_bare`), and
##     where that is cut too its tiny form (FORM_TINY, `tiny`): "Tap the
##     frame.", "Drag from the frame." (a turn, a removal and an armed place
##     all "Tap the frame."), each still saying where. The one tiny form without the frame is a place
##     whose type is not armed, "Tap Kin [+] first.": that tap goes to the
##     tray tile it names, and the line then says "Tap the frame.".
##     THE NOW FRAME (2026-12-12): the framed cell has a frame of its own,
##     never the keyboard cursor's ring and never tied to the focus: after a
##     tap on Pulse, the tray or a HUD button, a resume after the language
##     popup or Settings, a rewind or a restart it is on the next step's
##     cell all the same. follow_frame_cell() is that cell
##     (follow_guide_cell() while the board can be edited and no animation
##     plays), asked every frame (_step_follow_frame(); the next step is
##     cached per board, _follow_next_step()), so it follows the NEXT step
##     always: after an edit, a refused tap, a tap on an Emitter, Observer or
##     Barrier, a pick of another operator, a hint closed. FollowMarks
##     draws it (THE NOW FRAME there: one thin lit line in the gutter round
##     the cell's glass, in high contrast a strong line with a second one
##     inside it, rising over LIGHT_EASE_MIN, gliding from
##     cell to cell, gone at once with the marks on a ready board or a
##     pulse), at the end of the PATH LAYER, under the operator pills (so a
##     pill and its facing chevron on the framed cell are always whole;
##     _draw_paths()). The ghost piece in it is the guide's alone, clear and
##     facing the way it must (FollowMarks.framed_pill_alpha()): the board's
##     own placement ghost keeps off the framed cell (_placement_ghost()),
##     and no stream runs through it (_line_stop()), nor through a later
##     step's ghost; while the animation plays a stream stops at a ghost
##     only once it stands (_follow_open_cells()). ONE FRAME A CELL: on its cell
##     the marks' dashed edge and the level 1 guide edge hand over to the
##     frame with eased alphas: they fall over LIGHT_EASE_MIN while the frame
##     rises (FollowMarks.frame_edge_share()). The current piece's line and
##     the cursor's ring give way to it too (ONE OUTLINE A CELL, INPUT).
##     KEEP OFF: the streams' count badges (stream_badges()
##     `avoid`, never on or touching an Emitter, Observer or Barrier cell:
##     `pieces`) and the lost marks keep off the frame's cell, the badges
##     off every follow mark's cell too (_follow_keep_off()). The keyboard cursor itself is the
##     player's: it goes to the first step's cell when the demo starts
##     (_follow_cursor_to_start(), taking the focus only from a cell of the
##     board) and otherwise moves only with the player.
##     THE MOVE ARROW (second phone round, A07): move_arrow_at() finds the
##     place of a move's arrow, for the still marks, the played move and the
##     hint alike (BoardMarks.move_arrow(), which the lesson card asks too):
##     beside the pieces, off every piece, ghost, number, count, cross, note
##     and HUD part, and never along a stream. Only the next step has one.
##     Where both sides of the way are taken there is none, and the line does
##     not speak of it (_says_arrow(); _mind_move_words() writes the line
##     again when a new layout gives or takes the arrow).
##     THE CUE FIRST: on a level with a "New: ..." cue on the status line the
##     cue stays while the animation plays and the guide line replaces it
##     when the animation ends (with no animation, after
##     FOLLOW_GUIDE_BACK_SEC); a board action ends the cue sooner, as ever.
##     The cue was announced when it was written. The demo's start writes the
##     guide line otherwise (not over the upright line), and so does every
##     edit (the edit's own sentence is still announced). A status line of
##     its own (a refusal, a pick from the tray) stays for
##     FOLLOW_GUIDE_BACK_SEC, then the guide line comes back
##     (_follow_guide_back, _follow_guide_return()); the miss line (RETRY)
##     does not give way so, only to an edit or a demo's start. A step that cannot be
##     played (no stock) leaves the ordinary plan status.
##   - Ready (board_ready(): the forecast wins; follow_wave_moment(): on a wave
##     before the last the board is the stored wave exactly): the
##     plan status is the ready line, the edit that got there announces its
##     own sentence and the spoken ready line (_say_edit()), the HUD lifts
##     Pulse's halo (Hud.set_pulse_ready()) and every Observer gets the same
##     halo (OBSERVER TAP below; observer_ready_level()). THE READY LINE
##     (_ready_line(), amended 2026-12-12): "Now Pulse, or tap the
##     Observer." ("an Observer" with more than one; short form "Now
##     Pulse.") where Pulse shows its word; where it shows only the play
##     triangle and the time (Hud.pulse_word_shown() false: narrow phones)
##     "Now tap the Observer to pulse." (short "Tap the Observer.", tiny "Tap
##     the triangle."; the fonts have no triangle glyph to write), spoken
##     "Now Pulse, or tap the Observer."; Hud.pulse_word_changed writes it
##     again. Level 1's guided "ready" uses the same line, so the first
##     placement there teaches the Observer tap once.
##     NO PULSE (_pulse_hidden(): a level with no countdown, so no Pulse
##     button): the written ready line says what the tap does, "Now tap the
##     Observer to send the stream." ("streams" where more than one Emitter
##     sends; "... to send this wave." on a level of several waves,
##     PlanLines.send_now(); short "Tap the Observer.", no tiny form), spoken
##     "Now tap the Observer, or press Enter on it."; the plan status names
##     the Observer where others name Pulse; the replay's first spoken text
##     adds "Press Enter to skip."; a one-wave board drops "Wave 1 of 1"
##     from its spoken texts.
##   - The keyboard cursor starts on the first step's cell (_default_cursor();
##     a move's source cell).
##   - Level 1 keeps its GUIDE: the glow and its own ready line are as on a
##     first visit. On the countdown step (14) the guide hold is asked first,
##     so wave 1's clock is held by the guide until the first placement.
##   Tests: follow_active(), follow_hold(), follow_ready(),
##   follow_marks_now(), follow_steps_now(), follow_pose(), follow_form();
##   tests/ui/test_board_smoke.gd _test_follow_me() drives it with
##   _process(delta) after set_process(false).
##
## VISUAL HINT (spec 15.17; phone audit 2026-12-22, D1 to D4)
##   The Hint action and the HUD's Hint button work on every level, as often
##   as the player likes, while planning. show_hint() asks HintPlanner for the
##   upcoming turn. PRESS BY PRESS (HintPlanner.next_tier()): the first press
##   lights the stream that needs the player, whole, from its Emitter to its
##   end, the second marks the cell (or the operator) to touch, which lies on
##   that stream, the third says exactly what to do there, and the next one
##   puts the hint away; Escape does too, at any press. A change that no
##   stream crosses (a piece left over in an empty lane) has no light: the
##   first press says it in words. "Ready" (nothing left to change) and
##   "lost" (no way to win is known any more) have one thing to say, so the
##   second press puts them away. On a board that wins already, though
##   another play earns more, the first press says that, with the pips of the
##   presses to come, and those lead to the better play. The planner
##   only points at an arrangement from which the rest of the level can still
##   be won. A new hint always starts at its first press.
##   NO BOX: nothing of the hint lies on the board but its marks
##   (src/ui/hint_overlay.gd: the lit stream, the ghost and its arrow) and
##   the board's one now frame (follow_frame_cell(), which is the hint's cell
##   while a hint shows). The path preview's counts, the lost crosses and the
##   placement ghost keep off the marked cells (_follow_keep_off(),
##   lost_marks_now(), _placement_ghost()). The pips on the Hint button count
##   the presses (Hud.set_hint_pips()).
##   THE HINT'S LINE: the words are in the help sentence above the board
##   (HintPlanner.words(), in three lengths), and the sentence belongs to the
##   hint while one shows: _set_status() writes the hint's words whatever
##   line it is given, except a refusal, which stands until the next action.
##   When the hint goes the board's own line comes back. The first press
##   writes the level's "hint" text where that text is about this wave
##   (HintPlanner.text_is_for()); the HUD's Hint button description has it only
##   while a first press would write it (_hint_note_text()). Each press is
##   announced with its row and column (HintPlanner.describe()).
##   LOST names the way back and lights its button (Hud.set_way_back()):
##   Rewind where the level shows it, a wave back can be paid for and the
##   try could still be won there, else Restart (_way_back()). A turn that
##   starts after the player used a hint, and whose board as it stands leads
##   to no win that the board can see, says on the status line that the hint
##   has a change for it (_hint_nudge(); never that a change is needed: on
##   levels 38 and 60 another layout one wave later wins as well).
##   Editing recomputes the hint; a pulse, a rewind, the tutorial, Settings
##   or the end of the level hide it. A board reopened because the phone was
##   turned or the language changed shows it again as it was, at the same
##   press ("hint" in the resume state, _resume_hint()): nothing is counted,
##   logged or announced for that. Hints are free: they only add to
##   GameSession.hints_used. `hint_visible` (and hint_visibility_changed)
##   tells the WavePacer to hold the auto-pulse countdown.
##
## TURN FLOW
##   Plan    The player arranges operators (mouse, touch or keyboard).
##           Dotted lines show where the upcoming wave will travel
##           (GameSession.preview_pulse(); THE STREAM below).
##   Pulse   start_pulse() calls GameSession.resolve_pulse() and then REPLAYS
##           the returned event log step by step. Input is locked; a tap, Space
##           or the Skip button finishes the replay at once.
##   After   A short turn summary, then back to Plan - or, when the session
##           ended, the result is saved (wins only), the attempt is counted
##           (every outcome, SaveManager.note_attempt), level_finished is emitted
##           with the play report's extras (spec 15.21),
##           a banner is shown and the board navigates to &"level_complete";
##           after a miss on a level whose stars count pieces it plans
##           again instead (RETRY).
##
## RETRY (first world, Task 5.4; design Part G "a miss on the first
##   stretch"): on a level whose stars count pieces (LevelData.
##   stars_by_pieces) the board is the try again, and only a win goes to the
##   result screen. A try that is not won is recorded as any other
##   (_begin_ending(): note_attempt, note_fail, level_finished with outcome
##   "incomplete", the count) and its end banner reads as today. When the
##   banner ends (its tint, plate and dimming then fall over
##   StageLight.FALL_SECONDS in every mode, _fade_flash_out(); never cut),
##   or is cut short (Escape, a tap, Pulse: every route that
##   would open the result screen goes through _go_level_complete(), which
##   asks _retry_due()), _begin_retry() plans again on a NEW GameSession
##   holding the same pieces (from the level's stock; the operators of the
##   last wave), with a new wave clock (its timing rows start again), a new
##   stamina attempt and a new action log (ACTION LOG), and emits
##   level_started for it. The status line says how it missed and what to
##   do: "0 of 2: 2 short. Change the board, then tap the Observer." ("one
##   short", "3 too many", "one too many"; with more than one Observer
##   "O2: ...", or the end's own words where the board draws no tag, WHICH
##   OBSERVER; calm, never an error; its short form keeps both halves,
##   "2 short. Try again."; it stays until the next edit, also on a follow-me visit,
##   where a demo that starts writes its own line), and each missed Observer's cell description ends with its
##   own part while the board is the one that missed (_miss_zones; the
##   first change of the operators, a pulse or a load clears it). No
##   tutorial policy is asked (it is no fresh start; the fail counts apply
##   at the next one). The second miss of a visit (misses_this_visit(); a
##   restart keeps the visit) turns the follow-me demo on and makes it due
##   once (design Q1 a), as if follow_on were true for this visit; nothing
##   is saved for it. A flip, a language change or Settings during the
##   banner plans again first (reload_params(), _go_settings()), so the new
##   board comes back with the pieces and the miss line; the resume state
##   carries "miss" {text, count, zones, line, follow_on, idle}, the
##   visit's demo kept on or off as it was (the counted fail must not turn
##   it on at a flip). NO PULSE FROM AN EMPTY BOARD: on such a level an
##   Observer tap (or Confirm on it) with nothing placed does not fire: the
##   calm line "Place a Kin first." (the armed type, else the first in
##   stock; no red, no refused edge, no log event: ActionLog has no "pulse"
##   refusal; no try counted). The Pulse button and the Pulse key are
##   refused the same way (_pulse_by_player(), the one place); the
##   countdown's auto-pulse is not (no pieces level has a countdown: levels
##   1-13 have none, first world Part A), nor start_pulse() called by the
##   debug tools or tests.
##
## THE STACK (spec 15.33, "one baseline")
##   Particles that share a cell sit on their own travel line through the
##   cell centre, so a stack stays on the stream's path: _start_step() hands
##   the particles heading for each cell, and _restack() the particles of a
##   cell where something spawned or an operator acted, to
##   ParticleSpawner.line_up() (the rule is the pure StackLine) and then
##   sets where they are or slide to. From five on a line it is a string of
##   beads with the number on its lead. A look only: the cell's accessible
##   text and the cell inspector keep telling every density.
##
## WHAT OPERATORS SHOW (spec 15.33; particles plan T8a, T8b)
##   What an operator does is shown on the beads themselves. At the press of
##   Pulse the board builds an OperatorEffectPlan from the TurnResult (next
##   to the light plan; effect_plan()) and hands it to its ReplayLooks
##   (src/particles/replay_looks.gd), which it tells when a step starts
##   (_start_step()), when it has landed and been restacked (_land_step())
##   and, every frame of the replay, where the replay is (_process_replay();
##   replay_position() for tests). The driver sets the particles' look
##   values (a bead goes into the pill's glass at the end of its slide and
##   comes out changed: size, a counting digit, the state's mark, a peel or
##   a fan) and the signs the particle layer draws over a bead in the glass
##   (the layer's `sign_lit` is _sign_lit(): the pill's own light). It runs
##   on the replay position, so the replay is not one frame longer and a
##   speed change needs nothing; a skip and the end of a replay call its
##   finish(). Nothing under reduced motion (the action word, as before).
##   MEETINGS (spec 15.33 "a look, never a rule"; plan T10): start_step(),
##   called at the end of _start_step() once the step's particles know
##   where they go, also finds which particles of different types come near
##   each other in the step (the pure ParticleMeetings) and the particle
##   layer shows them (ParticleSpawner THE MEETINGS). A skipped replay asks
##   for none. No rule, score, sound, announcement or log event reads them.
##   The same driver starts each operator's light with the pill's own light
##   hit (_fire_lights() -> ReplayLooks.light_up(): the Kin gathers, the
##   Tide sheds, the Echo sends rings, the Prism splits a line into a ray
##   per output; ParticleSpawner THE OPERATORS' LIGHT, 1.5 s, peaking on the
##   landing) and adds at the landing what a Tide leaves behind (a ghost of
##   what was shattered or lost, a shed skin; they fade over 0.8 s of real
##   time and play on after the replay). _show_operate() plays no effect of
##   its own any more. No light and nothing left behind under reduced motion
##   or in high contrast, where the bead's size, digit and place tell it.
##   A look only: describe(), the cells' accessible texts, the points and
##   every rule read the real particle the whole time.
##
## REWIND AND STAMINA (spec 15.19)
##   While planning a wave (never during the replay, after the end or under a
##   dialog) the player can go back: rewind(false) to the planning of the
##   previous wave, rewind(true) to the planning of wave 1, each with the
##   operators as they were when that wave was fired. The rules and the price
##   (stamina 0-3; 1 for one wave, 2 for wave 1, but 1 while wave 2 is
##   planned, where wave 1 is one wave back: rewind_cost(); +1 for every wave
##   resolved further than ever on this level in this launch, so neither a
##   restart nor another level and back gives anything) are RewindStamina
##   (src/systems/rewind_stamina.gd); the live instance is
##   LevelManager.rewind_stamina, so it outlives the board and is never saved
##   (get_stamina(); a board without LevelManager keeps its own).
##   HOW: the simulation is deterministic and `_history` holds the operator
##   layout of every wave that was fired. A rewind to wave N builds a NEW
##   GameSession, resolves the first N-1 recorded layouts on it without any
##   animation, puts the layout of wave N on the grid, and only then swaps it
##   in for the old session (GameEvents.current_session too). So score, stars,
##   chaos, stock, collectors, combos, the wave number and the attempt record
##   are exactly those of the first time: nothing of an undone wave can be
##   kept, because the session that held it is gone. `_rewind_marks` holds,
##   per fired wave, the hint state of its planning (hints used, the tier
##   reached), which is put back as well. Then every view is refreshed from
##   the new session (_refresh_hud(): score, stars, combo goals, gauge,
##   backdrop, wave readout, collectors, tray stock), the WavePacer drops the
##   times of the undone waves and starts the wave's planning time and
##   countdown afresh (WavePacer.rewound()), the path preview, the cell
##   descriptions and the mistake markers follow the wave, the result banner
##   of the undone wave is hidden, the selection is cleared when its operator
##   is gone, and a perfect wave's light still on the grid (after a skip)
##   fades out (CrystalField.fade_out(): 0.2 s, at once under reduced motion
##   and in high contrast; never a one-frame cut). The board refuses a rewind when
##   `_history` does not match the session (the debug console resolved turns
##   behind the board's back).
##   CONTROLS: the HUD's RewindControl (any release before 0.7 s = one wave,
##   hold 0.7 s = wave 1, or its "To wave 1" button, which needs no hold) and
##   the rewind key (the same tap and hold; KeyBindings.REWIND, rebindable).
##   A refused rewind says why on the status line and to the screen reader,
##   also when a DISABLED rewind button is clicked or tapped (the control's
##   `refused`). NO WAVE FOLLOWS: the line's short forms say "Wait for the
##   pulse to end." only while another wave follows that pulse; while the
##   last wave's pulse plays the whole sentence stands in every length
##   (RewindStamina.refusal_forms()), and under the end banner the refusal is
##   only announced, so the line that says how the try ended stays
##   (_say_rewind_refused()). A hold never runs on by itself: when the
##   window or the application loses focus the board cancels it
##   (_notification), and the control drops a key press whose action is no
##   longer pressed. Every rewind is
##   announced ("Rewound to wave 2 of 5. Stamina 1 of 3."; written "Back at
##   wave 2 of 5. Change the board, then press Pulse."), and so is stamina
##   that comes back (with the wave's result).
##   LOOK AND SOUND: RewindLayer (src/ui/rewind_effect.gd) shows a faint
##   colour split of the board's outlines and a few thin lines for 0.5 s,
##   nothing under reduced motion or in high contrast; GameEvents.wave_rewound
##   gives AudioManager its soft "rewind" sound and Haptics one soft pulse.
##   The number of rewinds of the attempt goes to the result screen
##   ("rewinds_used" in the navigate params).
##
## GameEvents emitted here: level_started, operator_placed, operator_removed,
## operator_rotated, placement_rejected, pulse_started, cascade_event (one per
## replayed event; the events a skip catches up in one frame are copies with
## "skipped": true, so AudioManager and Haptics stay quiet for that burst
## instead of playing it as one cluster), turn_finished, level_finished, level_left, wave_rewound,
## navigate, announce, ui_pressed, ui_focus_moved.
##
## INPUT
##   THE TAP CYCLE (first world, Part C; _activate_cell()): a tap or Confirm
##             on an empty cell places the armed type facing right
##             (place_facing(), always Vector2i.RIGHT: no remembered
##             direction, and R never turns an armed type); a tap or Confirm
##             on a placed operator turns it clockwise, right -> down -> left
##             -> up (rotate_operator_at(pos, true), logged "rotate",
##             announced "Kin facing down."), and the tap after up takes it
##             away (remove_operator_at(pos, "cycle"), announced "Cell
##             cleared."; what each writes: THE HELP SENTENCE). There
##             is no select step and no "pick" event: the tapped piece is the
##             current one (_selected). R wraps from up to right and never
##             clears.
##   THE KEYS' PIECE (_edit_target()): R and X act only on a piece that
##             is marked on screen for the keys, in this order: the one on
##             the cell the keys moved the cursor onto (its description says
##             so), press after press, until the player acts on something
##             else (_stays_on_walk()), taps or clicks another cell
##             (_pointer_press()) or leaves the board; else the one the now
##             frame stands on, which the line names ("tap the framed Kin or
##             press R until it faces up."); else the one on the cell of the
##             board that has the focus. Nothing else (0.43.3; testers on
##             the live game: X on a ready Observer took a Kin two cells
##             away): never the piece touched last on another cell, so a
##             cursor on a cell with no piece, by the arrows or by a click,
##             and a focus off the board leave the keys nothing to act on
##             but a framed piece, and they say why they do nothing
##             (_refuse_key()), whatever the player did before. The walk
##             (_cursor_walked) only orders the cursor's piece before the
##             framed one. A POINTER KEEPS ITS PIECE: the cursor and the
##             focus go where a click places a piece, a drag drops one and
##             a slide from the tray places one (_cursor_goes_to(); no
##             walk), so R turns that piece next. THE LINES STAY TRUE: a
##             line, written or spoken, names the turn or the remove key
##             for a piece only while the key acts on that piece
##             (_plan_facts(), _follow_guide()); when the cursor or the
##             focus goes elsewhere the plan line is written again without
##             a word said (_keep_line_true()), and again with the keys
##             when the cursor comes back to the piece. WHICH PIECE: a plan
##             line speaks of the current piece ("Tap the Kin to turn it.")
##             only while that one is marked on the board or is the only one
##             there (_current_is_clear()); else it is the line for a board
##             with no current piece.
##             X again on the cell it has just emptied
##             takes no other piece, unless the step on screen asks for the
##             framed one to leave its cell: to go, or to move, which keys do
##             with X there and Enter on the other cell.
##             IT GOES ON: right, down, left, up, empty, right. The tap right
##             after a clear, on the same cell, places the piece it took,
##             whatever is in hand (_cycle_cell, _cycle_type; "Tide taken
##             back. Tap again to place it."), but not on the framed cell
##             where the hint or follow me asks for the type in hand: that one
##             is placed then. Any other act of the player ends that
##             (_log_add()). placing_type_at() is the one answer to
##             "what does a tap place here": the tap, the ghost, the cell's
##             description and follow me's guide line ask it.
##   THE TRAY GIVES (arm_operator()): a press on a tile takes one of its
##             type in hand, and it stays in hand after a placement. Take,
##             place, take, place: a press on the type in hand puts it back
##             only as the second press in a row, with no other act since
##             (_armed_used), and never on a level with one type, where
##             nothing else could be taken. An empty tile says so and changes
##             nothing.
##   FROM THE TRAY (_on_tray_drag_moved()): a press on a tile that slides
##             away takes a piece along; it is drawn under the pointer, with
##             the cell it would stand on, and the release there places it as
##             a tap would (its type is in hand then: log "select", "place").
##             Off the board, or when the wave is sent meanwhile, it goes back.
##   ONE OUTLINE A CELL (phone audit 2026-12-22, F4): of the now frame
##             (FOLLOW ME), the current piece's line (OperatorView,
##             `selected`) and the keyboard cursor's ring a cell shows one,
##             the first of them (BoardMarks.outline_on(); cell_outline()).
##             With keys the cursor on the current piece shows as that
##             piece's line in the focus colour and the ring's weight, and
##             its halo stays (_cursor_halo_on()). A FINGER leaves no mark of
##             its own on a cell (Keycap.hints_shown() false): no ring on an
##             empty cell, on a piece or on an Observer (a tap there pulses),
##             only on an Emitter or a Barrier it tapped to hear about it,
##             none before its first press in this visit and none while the
##             follow marks, a replay or the end banner show
##             (_cursor_ring_cell()); and a placement ghost only under the
##             finger, so none stays behind in a cell whose piece was just
##             taken away (_cursor_ghost_cell()).
##   RUNNING OUT: the armed type stays armed when its stock is used up (on
##             a one-type level it is armed silently even then, GUIDE). A tap
##             or Confirm on an empty cell is then refused: the red refused
##             edge on the cell (GridCell.refused(), the one red), "No Kin
##             left. Tap a placed Kin until it is gone." on the status line,
##             spoken with the remove key (_no_stock_spoken()), and refuse {place, no_stock}
##             in the log. No placement ghost is drawn while nothing can be
##             placed (_placement_ghost(), placement_ghost_now()), so no other
##             red shows; the empty cells' descriptions say the same sentence.
##   Pointer   tap a tray operator to arm it; taps as THE TAP CYCLE; drag a
##             placed operator to another empty cell to move it; right-click
##             or long-press (a shortcut no line teaches; while its ring
##             fills the line says what it does, A LENT LINE) removes it.
##             Only touch index 0 is used and
##             emulated mouse events are ignored (spec 13.2). A held
##             operator shows a ring on the Overlay that fills over the
##             long press (hold_ring_progress(): from HOLD_RING_DELAY,
##             linear under reduced motion; spec 15.23; hold_ring_rect()
##             stays inside the cell, also on a portrait phone's small
##             cells).
##   Keyboard  arrows (and W A S D) move the cell cursor; Tab goes grid ->
##             tray -> buttons -> info -> grid; 1-4 arm an operator; Enter /
##             Space do what a tap does (THE TAP CYCLE); R rotates (wraps,
##             never clears); X / Delete removes; P pulses;
##             H shows the hint (again: more of it, and after the last of
##             it, off); B rewinds one wave
##             (held: to wave 1, spec 15.19); T opens the tutorial (spec
##             15.30); F5 restarts, also during a pulse and under the
##             end banner, as the Restart button does; Escape
##             closes a dialog, hides the hint, disarms
##             / deselects, and otherwise goes back to the level select
##             screen. These are the DEFAULT keys: the player can rebind them
##             (spec 15.9). The board only ever tests InputMap actions, and
##             every key it names (status line, cell descriptions, HUD,
##             "{key:...}" tokens in a level's intro or hint) is read from
##             KeyBindings and follows a change of the bindings.
##   OBSERVER TAP (spec 15.30 amendment 2026-12-12, owner): while a wave is
##             planned and the board can be edited, a tap on an Observer
##             cell (press and release on it, no drag; also with an
##             operator armed) and Confirm on a focused Observer fire the
##             pulse exactly as Pulse does: _activate_cell() calls
##             _pulse_by_player() -> start_pulse() (its refusals, sound and
##             "pulse" log event; on a pieces level an empty board is
##             refused calmly, RETRY; a
##             replay is skipped and an ended level goes on, as for Pulse).
##             A hold on an Observer, Emitters and Barriers are unchanged.
##             The Observer cell's accessible description ends with
##             observer_pulse_sentence() ("Tap it or press Enter to pulse.",
##             the key from KeyBindings, kept on a touch phone too: a
##             spoken text; "Tap it to pulse." only while Confirm has no
##             key), where that pulse is taken (not on RETRY's empty
##             board). On a ready follow board (follow_ready()) every
##             Observer gets Pulse's ready halo (Hud.observer_ready_halo(),
##             eased by Hud.pulse_ready_step(); none in high contrast or
##             under reduced motion; observer_ready_level()) round its
##             outline (GridCell.outline_box(): the ring on a small cell)
##             and off its "O2" (_draw_observer_halo()), and the ready line
##             names it (THE READY LINE).
##
## OBSERVER FORECAST (first world, Parts D and E; GridCell FORECAST AND READY)
##   Every Observer cell of the board has `forecast_shown`. Once a frame,
##   before the plan marks are placed (_path_marks()) and at the start of a
##   replay _feed_observer_cells() hands each its forecast() entry, what the
##   planned pulse leaves it with (none while nothing can be edited: a
##   replay, a dialog, the end), and board_ready(): the cell draws the
##   forecast count, the ghost arc, a calm spill and an exclamation mark when
##   too many will arrive, and while the whole board's forecast wins the
##   play triangle and its breath. The header's Observers readout gets the
##   same entries, so it counts the green rings. Only board_ready() lights
##   the triangle,
##   never follow me's wave moment; Pulse's and the Observers' halo
##   (_ready_cue_on(), OBSERVER TAP) are unchanged.
##   SPOKEN FORECAST: every edit (place, rotate, remove, move) is ONE
##   announcement (_edit_spoken()): the edit's sentence, "Observer: 2 of 2
##   after the pulse." for each Observer whose forecast changed (the tag
##   form, "O1: ...", with more than one; over its need "Observer: 5 of 3
##   after the pulse: 2 too many."), and on the edit that makes the board
##   ready "Ready: tap the Observer, or press Enter on it." ("Ready: Pulse,
##   or tap the Observer." where Pulse shows; _ready_edit_sentence()) in
##   place of the ready line (which still ends every later edit while
##   ready). The Observer cell's own name says the same number (WHAT A CELL
##   SAYS in ACCESSIBILITY). Keys come from KeyBindings and stay on touch
##   phones (spoken texts).
##
## NOTES ON THE BOARD (spec 15.11; phone audit 2026-12-22, G7)
##   "Retry with notes" on the result screen starts the level with
##   {"level_number", "mistakes": AttemptAnalysis markers}. While a wave is
##   planned, the cells where the last try went another way on THAT wave (and
##   those of the whole level, turn 0) have a red dashed frame and, from
##   NoteMarks.SMALL_UNDER px up, a small picture for each kind of note on
##   the frame's corners (NoteMarks: never on an Observer's ring, on a text or
##   outside the board's room). The marks stand still. The cell with the
##   cursor's ring keeps only its picture; nothing is drawn while a hint shows
##   or once the board is ready; a stream's count plate keeps off their cells.
##   The HUD's Notes button hides and shows them.
##   THE LINE: the first wave with frames says once in the visit what they
##   are, until the first action, in place of the level's cue or the plan's
##   line (_maybe_notes_line()); with none on wave 1 the board says on which
##   wave they start. After a tutorial that opened first it comes when that
##   closes. A later wave's announcement has it at its end. In a try that can't
##   be won any more it waits for a wave that can: that line comes first. A
##   ready board says that it is ready, for it draws no frame.
##   A TAP on a framed cell writes its note (_tap_cell(), _write_note()). The
##   first tap on a note that was not read yet only reads, as the line says
##   ("Tap one to read it."); the note's line ends with what the next tap does
##   there ("Tap again to place Kin [+].", _again_words()). Before 2026-12-22
##   it also placed or turned a piece, and reading three notes on level 19
##   used up the whole stock. THE OBSERVER'S FRAME: a tap there sends the
##   wave, which nothing takes back, so it does that only right after its
##   note, while the line says "One more tap sends the wave."; every other
##   time it reads the note again (_reads_first(); fourth phone round, R3-02:
##   a note read in wave 1 let one tap in wave 2 lose the try). The warning
##   stands at every text size, and the second tap of a double tap reads
##   (TapGuard). So does any
##   frame while the line asks for it (notes hidden and shown again). A HOLD
##   on a framed cell with no piece reads the note, as often as it is asked.
##   The keyboard cursor writes the note of the cell it comes to and says it
##   with the place; Enter acts at once.
##   FOLLOW ME waits: a wave whose frames show has no demo, since "the framed
##   cell" would then be one of several (follow_active()). Hiding the notes
##   starts it; a wave without notes has it as always.
##   A marked cell's description includes the note. The notes stay through
##   restart_level() and the Settings round trip, and vanish with the board or
##   when another level is loaded. They never show the solution: every cell
##   comes from the player's own try.
##
## A FINGER'S CELL (audit 2026-12-22, spec 15.34 amended)
##   No button ever lies on the board while a wave is planned: a tap on a
##   cell always reaches that cell. The round Turn and Remove buttons that
##   stood beside the current piece are gone (from level 14 they covered its
##   neighbour cells and took the taps meant for them). THE TAP CYCLE, a drag,
##   a hold and the keys R and X do all they did.
##
## THE STREAM (the wave, written where it will run)
##   While a wave is planned, each Emitter's predicted path is a dotted line
##   in its particle's colour over a dark line (STREAM_WIDTH, STREAM_ALPHA,
##   STREAM_UNDER_ALPHA), so it reads on glass and on the entropy patterns;
##   several types on the same cells take turns, dash by dash and head by
##   head, in equal shares (StreamPaths.shared_lane()). Everything is placed
##   by _path_marks() (kept until the plan, the follow marks, the cell size
##   or the HUD's parts change) with the pure rules of
##   src/main/stream_paths.gd, and drawn as ONE list (LineMesh).
##   NOTHING ON A NUMBER (phone audit 2026-12-22, F8): a line starts outside
##   the Emitter's orb and arrow, stops at an Observer's ring, at an
##   Emitter it passes over (GridCell.lane_reach()) and at a piece, and at the
##   cell of the now frame or a follow mark, whose ghost piece it does not
##   cross. Two
##   streams that run against each other lie side by side (LANES), each with
##   its own arrows, badge and cross.
##   BADGES: on a stream that runs straight for two cells or more, with no
##   operator in either, the edge between two of its cells carries a badge
##   with the wave's count ("x3": stream_badges(), pure; stream_badges_now()
##   for tests): the number the HUD's wave readout gives, at the place it
##   will happen. A badge never touches an Emitter, an Observer, a Barrier,
##   a follow mark or another badge; it moves on along the stream to the
##   first free edge, or is left out; it makes room for the keyboard
##   cursor's cell too, where it has another edge. The Emitter shows the same count
##   itself, and "x0" when it emits nothing this wave; on a small cell only
##   where its stream carries no badge (GridCell.stream_plate). The badges
##   are drawn with the path lines only (not in a replay, at the end, or
##   with the paths switched off); they are decoration for sighted players:
##   the Emitter's description already says what it emits. They are drawn on
##   the Overlay, after the keyboard cursor's ring, so the ring never covers
##   a count. Texts are at least 12 px (_note_size()).
##   LOST MARKS: a stream that ends with a lost particle ends in ONE cross,
##   and its line never runs on past it. The cross stands ON the line or
##   touches it, never in a corner between cells (phone round 2, r17_32-01):
##   its places are StreamPaths' (THE CROSS there). A stream that leaves the
##   board has it just outside the grid, or whole inside the last cell; at the
##   tip of a piece that turns it out as large as the room up to the window's
##   edge or the HUD lets it (_tip_place_free()), and none where there is no
##   room (the top row right under the gauge; the piece's arrow says it); one
##   that runs out through an Emitter at the edge where its line ends, before
##   that Emitter (behind it only where nothing is free there, on cells of
##   up to 24 px, _emitter_spots()); one
##   into an Observer that does not take its type before that Observer's
##   ring, and where a piece stands there and leaves no line ON the near side
##   of the ring, small, on a dark disc of the stage's ground that covers a
##   bit of the ring and nothing the ring says (_ring_place_free(),
##   GridCell.ring_says()); beside the line where the ring takes others
##   of the same stream; one into a Barrier in its middle; one that goes
##   round between pieces until the pulse ends on that loop's line, or beside
##   it between two pieces side by side (_loop_spots()). Else a cross
##   covers no text, picture, operator, badge, follow mark or part of the HUD
##   and lies whole in the window (_mark_place_free(); the HUD's rectangles
##   are read live, _hud_rects()); keep_mark_in() (pure) is the last resort.
##   On the smallest cells one may have to reach over the end of a piece: it
##   is drawn on the Overlay then, whole, over the piece and the line round
##   it, and leaves the piece's sign and arrow head to be seen (`over` in
##   _path_marks(), _over_place_free(), OperatorView.sign_clear_of()).
##   Behind an EMPTY cell that waits for a piece (the now frame's, a ghost's
##   of the demo or of a hint) it stands only where a bit of its line is drawn
##   between the two (_behind_mark()); else it is left out: beside "tap here"
##   a mark that means "lost" reads as "wrong". The stream ends at that cell
##   then: the frame or the ghost says what to do. A frame round a PIECE
##   hides nothing behind it: the line opens under the frame and runs on to
##   its cross. A cross
##   never lies under the edge drawn round such a cell, which stands in the
##   gutter outside the glass (_off_the_edges()). While the demo plays this
##   begins with the cell's own mark (_follow_marked_cells()): until then a
##   lost stream has its cross where it has it without a demo.
##   lost_marks_now() gives their boxes, stream_lines_now() the lines, for
##   tests (tests/ui/test_board_look_smoke.gd). Screen-reader texts know
##   nothing of any of this.
##   IN THE REPLAY a lost particle ends in the same place: its slide stops
##   there (before the Observer that does not take it, at the edge of the
##   grid it leaves; one on its way out through an Emitter a step before
##   that), and a grey cross stands where the plan's stood (_lost_spot(),
##   ParticleSpawner.stop_short()), so it never runs into an Observer it does
##   not feed, or over the HUD.
##
## CAP LOSS (spec 15.5)
##   A Kin merge whose sum is over 9 destroys the surplus. It is no lost
##   particle, so nothing else would show it. While planning, the board
##   writes "9 at most: 5 lost" on a small dark plate beside that Kin
##   (cap_marks(), _place_cap_notes(); cap_notes_now() for tests): on a place
##   off the streams, the pieces, the follow marks and the HUD, and so that no
##   one asks whose it is (_cap_note(), StreamPaths.note_is_own()): at the
##   Kin's own cell and clearly nearer to it than to any other piece, Emitter
##   or Observer. There it is written smaller, down to 12 px, when a larger
##   text has no room; then it says "5 lost" there. Where even that has no
##   such place it stands elsewhere, and then only with a TAIL to its Kin
##   (StreamPaths.note_tail()): one thin line in the plate's edge colour, over
##   no text, picture, stream or mark; it ends at the edge of a cell a follow
##   mark stands on. A note at its Kin has one too where there is a gap to
##   bridge and nothing in it. Where neither has room there is no note
##   (the cell's description always says it: "This pulse would destroy 5
##   here..."). In the replay
##   the same words rise beside the Kin for 1.3 s (also under reduced motion,
##   in place of the action word; FLOATING TEXTS); the wave banner and the announcement name
##   the destroyed density, and that wave is not a perfect wave
##   (GameSession). They are in the warn colour (status.warn). The cell gets
##   no cue: red is kept for the edge of a refused move (GridCell.refused(),
##   spec 15.31).
##
## FLOATING TEXTS (phone audit 2026-12-22, #208, #214 and #215)
##   While a wave plays, "+20" at an Observer, "9 at most: 3 lost" at a Kin,
##   a combo's name and, under reduced motion, the word for what an operator
##   did stand on a dark plate BESIDE their cell (_float_text(); the plate is
##   ParticleSpawner's), at least 12 px high: on the first place about it
##   (StreamPaths.note_spots()) that is whole on the board or half a cell off
##   it (never over its first row, where the wave's banner comes), and off
##   every number and picture, every operator, every part of the HUD, the
##   banner and the other words that still show, first off the cells the wave
##   runs through, then on them. Where there is none, the short form ("x2",
##   "3 lost"), then nothing: the banner and the score say it too (a loss and
##   a reduced-motion word, which nothing else on the board says, may stand on
##   an operator). What an Observer gets at once is one sum. The rise is part
##   of the place. What one cell says keeps its place for the whole replay, so
##   a second "+20" lights the first one up again. The last words may still
##   show when the next wave opens for planning: a count or a cap note under
##   one of them waits until it has gone (_clear_of_words()), and those that
##   lie under the wave's banner or the end plate go when it comes
##   (_clear_words_under()).
##   The number of beads too small to carry theirs stands on a plate too
##   (ParticleSpawner NUMBERS).
##
## CRYSTAL EFFECTS (spec 8.2 "Equilibrium Wave", spec 7 level 25, now the last level 64)
##   A perfect wave floods the grid with light from the middle outwards and
##   crystallizes it (CrystalLayer, MODE_PERFECT). UNDER THE PIECES AND GONE
##   IN TIME (phone audit 2026-12-22, F7): the light lies on the glass, under
##   the Emitters, the Observers, the paths, the pieces and the particles, no
##   line of it crosses a cell that holds something, and it runs with the END
##   of the replay (_step_perfect_light(): it starts when what is left of the
##   replay is the time it needs), so that it is dark when the next wave
##   opens for planning. A skip lets what shows fade; a replay with no time
##   for one rise and one fall has none (the banner and the chord say it).
##   After the last wave of a won level nothing opens: there it starts with
##   the replay's end, under the result banner. When the last level (64)
##   (FINALE_LEVEL) is won, the grid crystallizes and stays so (MODE_FINALE)
##   until the result screen opens; the board waits FINALE_END_SECONDS for
##   it. The colour is ThemePalette.good() (UiStyle status.good). Reduced
##   motion: no wave and no light, only static facets, and those only after
##   a level's last wave (the finale's held), never flashed up between two
##   waves. High contrast: facets only, no glow.
##   A Divider split is no crystal (spec 15.33 amends 8.2): its outputs fan
##   out of the pill and a ray leaves for each in its own colour (WHAT
##   OPERATORS SHOW). Particle slides use Particle.travel_ease(), so Dense
##   particles move heavier.
##
## ACCESSIBILITY (spec 14.1, 14.2)
##   Every grid cell has a name and a non-empty description: an empty cell
##   says how to place an operator (with none of the armed type left, how to
##   take one back), an operator how Confirm turns it and takes it away after
##   up (THE TAP CYCLE), and how to rotate and remove it, a wall / source /
##   collector what it does
##   (GridCell.describe_role(): that particles pass over a source, what a
##   collector still needs).
##   WHAT A CELL SAYS: the name alone is enough to play by, for the web says
##   nothing else (CURSOR SPEECH), and the description, which the desktop
##   reads after it and a look says on the web, adds what it leaves out and
##   repeats none of it: a piece's name says which way it
##   faces ("Kin, plus, piece facing down, row 2, column 2"); an Observer's
##   has the number its ring shows, "2 of 2 after the pulse" while the planned
##   board would change what it holds (_forecast_ahead(), read from forecast()
##   and the session, so it is right in the edit's own frame and at the start
##   of a wave with the pieces kept), "0 of 2 delivered" otherwise; and every
##   name has the row and column, a ready Observer's too, which ends "Ready:
##   tap or press Enter to pulse." (_cell_name(), written again when
##   board_ready() flips). While a pulse plays and once the level is over no
##   cell says what the keys do while planning.
##   THE GOAL: a level that opens says what each Observer needs and where it
##   stands, the combo it requires and the zone chaos must end in
##   (goal_text()), once: after its name, its cue and its countdown
##   (WavePacer.say_start()), before the cursor's place; where the lesson or
##   the intro panel opens first, as that goes, by a restart or a pulse too (a
##   page's click reaches the buttons behind it). Once it is said, a restart
##   and a board that goes on do not say it again (_goal_due), unless a turn of
##   the window or a change of language cut its caption short (_goal_unread(),
##   asked with the words that were said, _goal_said). What is said of a pulse
##   is PulseWords'; a wave that has lost the try says that and the way back, as
##   the help sentence does (THE OUTLOOK in plan_lines.gd); so do a rewind to a
##   wave where it is lost all the same and a board that opens again there, and
##   both say what is left of the countdown.
##   A KEY THAT DOES NOTHING SAYS WHY: a refusal is announced as well as
##   written, the turn and the remove key with no piece too (_refuse_key(),
##   after the cell the cursor has just reached where that is not said yet),
##   and Confirm on a cell it cannot act on says the cell's name and its
##   description (_write_cell()).
##   The keyboard cursor ring is
##   cursor_ring_width() wide: UiStyle.BORDER_FOCUS, or
##   BORDER_FOCUS_HIGH_CONTRAST (wider) in high contrast (style spec 5.2).
##   CURSOR SPEECH (src/ui/cursor_speech.gd): on the web, where godot-aria
##   mirrors no grid cell, a cursor move the player makes (not
##   _silent_focus) announces the cell's accessibility_name (and its
##   mistake notes after it, one line); on the desktop Godot reads the
##   focused cell itself, so only the notes are announced there. A move
##   soon after the last waits until the cursor settles, and a line the
##   game announces meanwhile takes its place (_on_announced()).
##   THE PLACE LINE: where the game itself gives a cell the focus
##   (_focus_cursor(): a level or a wave opens, the lesson closes, a hint or
##   the demo goes to its cell, a key arms a piece from a button) the web hears
##   that too, "You are here: Empty cell, row 2, column 2.", after what else
##   the moment says (_say_place(); sr_announcer.gd makes one text of them).
##   Not where the focus stays, nor after a pointer, nor where the focus has
##   gone on by then (to the flag, after a change of the language there). A
##   board opened again (Settings, a turn of the window, a language) has the
##   cursor where the player left it (get_resume_state()'s "cursor").
##
## WAVES AND TIME (spec 15.14)
##   The WavePacer child (src/main/wave_pacer.gd) measures each wave's
##   planning and replay time, drives the HUD's WaveIndicator and the
##   countdown on Pulse (PulseFace) and, on a level with "auto_pulse", fires the pulse when the countdown
##   runs out (start_pulse(), once per wave). Its clock is held while a
##   dialog, the tutorial or the debug console is open. The times are UI
##   state only: they go into the wave's announcement (not its banner), the
##   resume state ("timing") and the "timing" param of &"level_complete".
##
## ACTION LOG (spec 15.28)
##   The board keeps the path of the attempt: an ActionLog
##   (src/systems/action_log.gd) with one timed event per board action
##   (arming, placing, moving, turning, removing, every refused edit with the
##   rule's code, presses that do nothing, pulses, skipped replays, hints,
##   rewinds, restarts, the tutorial, the mistakes toggle, a language change,
##   a layout flip, leaving). Everything that knows the log is the helper
##   block at the END of this file (_log_*; get_action_log() for tests and
##   the debug console) plus one-line calls where the actions happen: an
##   action function adds its event directly before its `return true`, a
##   refusal before its `return false`. It is a record only: no rule of the
##   game reads it, the simulation never sees it, and nothing here sends it.
##   The wave of an event (`w`) is counted from 1, as is "rewind" {to}.
##   ONE LOG PER VISIT. A fresh board starts a log with "plan"; a restart on
##   the same board keeps the log ("restart", "plan"), a rewind too
##   ("rewind", "plan"). The log travels in get_resume_state()
##   ("action_log": ActionLog.to_data()) through Settings ("leave" {to:
##   settings}), a language change ("lang") and a layout flip ("flip"); the
##   board that is given up for the new one hands it over
##   (_log_hand_over(), only in _go_settings() and reload_params()). A
##   resume whose log cannot be read starts a new log with one "plan"; the
##   playthrough itself resumes as before.
##   ONLY WHAT WAS AGREED TO. The resume state also says whether the player
##   agreed to the log's sending (Detailed under PlayReport.TERMS_VERSION,
##   after a "Yes" to the age question; "action_log_agreed") for the whole
##   log. When the player gives that agreement in Settings during a level,
##   the board that comes back drops what came before and starts a new log
##   with one "plan", as for a log that cannot be read: an attempt never
##   carries actions made before the player said yes to them.
##   WHAT GOES AWAY WITH THE OLD BOARD. The new board has nothing armed or
##   selected, and after Settings it shows no hint: one on screen is hidden
##   first, so the log has its "hint_close" {by: auto} before "leave". A hint
##   goes on through "lang" and "flip", with no event of its own. An armed
##   operator or a selection gets
##   no event of its own: "clear" is the player's own doing (tray, back,
##   secondary), and the game's own drops are never logged, here as on a
##   restart (or when a rewind or a pulse takes the selected operator or the
##   armed type away; running out of stock no longer disarms). Whoever reads a log treats "restart",
##   "leave" {to: settings}, "lang" and "flip" as the end of whatever was
##   armed or selected.
##   THE END. level_finished's summary carries "actions", "actions_overflow"
##   and "context" (_log_fill()). A board that leaves the tree, or loads
##   another level, while its level is unfinished adds "leave" {to: menu}
##   and, when the log holds a player action (ActionLog.has_player_action()),
##   emits GameEvents.level_left once with the same summary and outcome
##   "incomplete"; nothing is saved or counted. After either, a restart on
##   the same board starts a new log. A retry after a miss (RETRY) starts
##   the new try's log at once: "restart", one "place" per kept piece
##   ({op, cell, dir}, as a placement), "plan"; until the player's first
##   event after it (any but "plan", "lang", "flip", "leave";
##   RETRY_QUIET_KINDS) the try is untouched and leaving sends no level_left.
##   THE INPUT KIND ("via": touch / mouse / key) is the last one seen by the
##   board's _input() (ActionLog.via_of()).
##
## The "Debug and test API" section below is for the debug overlay, the debug
## console and tests.

## A visual hint appeared (true) or went away (false) (spec 15.17).
signal hint_visibility_changed(visible: bool)

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const AriaSupport := preload("res://src/ui/aria_support.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const OperatorBase := preload("res://src/operators/operator_base.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const ObserverRing := preload("res://src/grid/observer_ring.gd")
const GridGlass := preload("res://src/grid/grid_glass.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const PillColors := preload("res://src/ui/look/pill_colors.gd")
const LightTextures := preload("res://src/ui/light_textures.gd")
const LineMesh := preload("res://src/ui/look/line_mesh.gd")
const Plate := preload("res://src/ui/look/plate.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const Particle := preload("res://src/particles/particle.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const Hud := preload("res://src/ui/hud.gd")
const GameEventsScript := preload("res://src/autoload/game_events.gd")
const SaveScript := preload("res://src/levels/save_manager.gd")
const LevelsScript := preload("res://src/levels/level_manager.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const TutorialPlayer := preload("res://src/ui/tutorial_player.gd")
const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const MistakePictogram := preload("res://src/ui/mistake_pictogram.gd")
const NoteMarks := preload("res://src/ui/note_marks.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const InputMode := preload("res://src/ui/input_mode.gd")
const TapGuard := preload("res://src/ui/tap_guard.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")
const EntropyBackdrop := preload("res://src/ui/entropy_backdrop.gd")
const FilmLayer := preload("res://src/ui/look/film_layer.gd")
const WaveLayer := preload("res://src/ui/look/wave_layer.gd")
const ReplayLightPlan := preload("res://src/systems/replay_light_plan.gd")
const OperatorEffectPlan := preload("res://src/systems/operator_effect_plan.gd")
const ReplayLooks := preload("res://src/particles/replay_looks.gd")
const WavePacer := preload("res://src/main/wave_pacer.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const PlanLines := preload("res://src/systems/plan_lines.gd")
const PulseWords := preload("res://src/systems/pulse_words.gd")
const BannerPlace := preload("res://src/ui/banner_place.gd")
const JoinedWords := preload("res://src/ui/joined_words.gd")
const FollowPlan := preload("res://src/systems/follow_plan.gd")
const FollowMarks := preload("res://src/ui/follow_marks.gd")
const FingerScroll := preload("res://src/ui/finger_scroll.gd")
const BoardMarks := preload("res://src/ui/board_marks.gd")
const StreamPaths := preload("res://src/main/stream_paths.gd")
## ONE WORD (_follow_guide()): a no-break space (U+00A0) joins an
## operator's name and its sign in the follow-me guide line, and a
## left-to-right isolate (U+2066 ... U+2069) keeps them in that order in a
## right-to-left line ("Kin [+]", never "[+] Kin"). Both are invisible and
## take no width.
const NBSP: String = "\u00a0"
const LTR_ISOLATE: String = "\u2066"
const POP_ISOLATE: String = "\u2069"
const TutorialDemo := preload("res://src/systems/tutorial_demo.gd")
const HintOverlay := preload("res://src/ui/hint_overlay.gd")
const HintStream := preload("res://src/ui/hint_stream.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const BoardLayout := preload("res://src/ui/board_layout.gd")
const SrAnnouncer := preload("res://src/ui/sr_announcer.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const CrystalField := preload("res://src/ui/crystal_field.gd")
const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
const RewindEffect := preload("res://src/ui/rewind_effect.gd")
const I18n := preload("res://src/systems/i18n.gd")
const ActionLog := preload("res://src/systems/action_log.gd")
const PlayReport := preload("res://src/systems/play_report.gd")
const SettingsScript := preload("res://src/autoload/settings_manager.gd")
const TutorialPolicy := preload("res://src/systems/tutorial_policy.gd")
const HudReveal := preload("res://src/systems/hud_reveal.gd")
const ParCount := preload("res://src/systems/par_count.gd")
const CursorSpeech := preload("res://src/ui/cursor_speech.gd")
const GRID_CELL_SCENE: PackedScene = preload("res://src/grid/grid_cell.tscn")
const HUD_SCENE: PackedScene = preload("res://src/ui/hud.tscn")

## "No cell": returned by cell_at_position() outside the grid.
const NO_CELL: Vector2i = Vector2i(-1, -1)
## GraphicsGuard's group (src/main/graphics_guard.gd); looked up, not
## preloaded, so the board runs without Main.
const GRAPHICS_GUARD_GROUP: StringName = &"graphics_guard"
## Seconds per cascade step at speed 1.
const STEP_SECONDS: float = 0.35
## Part of a step spent sliding; the rest shows what happened on arrival.
const MOVE_FRACTION: float = 0.6
## Seconds per step with reduced motion (at most).
const REDUCED_STEP_SECONDS: float = 0.1
## Long cascades are sped up so a whole replay stays under this (at speed 1).
const MAX_REPLAY_SECONDS: float = 14.0
## Pointer travel that turns a press on an operator into a drag (spec 13.2).
const DRAG_THRESHOLD: float = 20.0
## Pointer travel allowed during a long-press.
const TAP_SLOP: float = 10.0
const LONG_PRESS_SECONDS: float = 0.5
## A hold on an operator shows its ring only after this, so a tap shows
## nothing (spec 15.23, touch help).
const HOLD_RING_DELAY: float = 0.15
## FOLLOW ME: a due demo starts only when the game has announced nothing
## for this long. The web's live region has no queue (sr_announcer.gd sets
## its text 60 ms after a call, the last call wins), so a "Follow me." in
## the frame after the level's entry line and cue, the tutorial's close or
## a rewind's line would be the only one heard.
const FOLLOW_QUIET_SEC: float = 0.3
## RETRY: how long the second miss's line stands before the moves are shown.
const MISS_READ_SEC: float = 2.5
## FOLLOW ME: the most one frame moves the animation on (the wave clock's
## own cap), so a frame that took seconds (a hidden tab, a locked phone)
## does not end a demo nobody saw.
const FOLLOW_MAX_FRAME_SEC: float = WavePacer.MAX_FRAME_SEC
## FOLLOW ME, THE GUIDE LINE: seconds a status line of its own (a refusal,
## an operator picked from the tray, a pulse refused) stays on screen before
## the guide line comes back.
const FOLLOW_GUIDE_BACK_SEC: float = 3.0
## FOLLOW ME, THE GUIDE LINE: the forms of _follow_guide(): the whole line,
## the short one (no "Follow me:", no key) and the tiny one (the fewest words
## that still say where), which the HUD writes in turn where the one before
## would be cut (Hud.set_status() `cue_bare`, `tiny`).
const FORM_WHOLE: int = 0
const FORM_SHORT: int = 1
const FORM_TINY: int = 2
## caption_place(): the most of the window's height a caption grows to so that
## no line of the readouts is left half under it.
const CAPTION_MOST: float = 0.7
## Room around the grid area (UiStyle.COMPACT_BOARD_MARGIN in the compact
## layout, see board_margin()).
const BOARD_MARGIN: float = 16.0
## The keyboard cursor's halo: its side as a share of the cell and its
## alpha at full (Dark Stage; it eases over UiStyle.LIGHT_EASE_MIN).
const CURSOR_HALO_SCALE: float = 1.3
const CURSOR_HALO_ALPHA: float = 0.3
## OBSERVER TAP: how far the ready halo reaches off an Observer at most, as a
## share of the cell: on a small cell it stays off the cells beside it.
const OBSERVER_HALO_MOST: float = 0.25
## The guide glow (GUIDE): its halo's side as a share of the cell, its alpha
## at full, and how low its breath dips (never to 0: a breath, not a blink).
const GUIDE_HALO_SCALE: float = 1.6
const GUIDE_HALO_ALPHA: float = 0.45
const GUIDE_BREATH_FLOOR: float = 0.55
## The largest cell (BoardLayout's number, spec 15.34, aliased here).
const MAX_CELL_SIZE: float = BoardLayout.MAX_CELL
const MIN_CELL_SIZE: float = 12.0
## UPRIGHT LINE (spec 15.35, C.3): the help sentence once per level
## in the sideways phone form when the cell is under its floor. Key-free.
const UPRIGHT_LINE: String = "Turn your phone upright for a bigger board."
## How long it stands before the line says what to do again.
const UPRIGHT_SECONDS: float = 4.0
## upright_is_bigger(): the board's side margins, the share of the screen's
## height the browser leaves, the height of the HUD, and the least gain.
const UPRIGHT_MARGIN: float = 16.0
const UPRIGHT_VIEW_SHARE: float = 0.8
const UPRIGHT_HUD: float = 300.0
const UPRIGHT_GAIN: float = 1.05
## A test's phone screen in points; Vector2.ZERO: the real one.
static var screen_points_override: Vector2 = Vector2.ZERO
## How far, in cells, a lost particle's cross may reach past the grid's edge
## (LOST MARKS: it stands just outside). The layout plan keeps this much room
## beside the grid on every side. BoardLayout's number.
const LOST_MARK_REACH: float = BoardLayout.LOST_MARK_REACH
## How long the result banner stays before the level-complete screen opens.
const END_SECONDS: float = 1.7
## RETRY: the action log's kinds that are the game's own bookkeeping; any
## other event after a retry is the new try's first (_retry_idle).
const RETRY_QUIET_KINDS: Array[String] = ["plan", "lang", "flip", "leave"]
const END_SECONDS_REDUCED: float = 0.9
## The last level: winning it crystallizes the grid (spec 7, the old level
## 25, now 64).
const FINALE_LEVEL: int = GameTypes.LEVEL_COUNT
## A level's cue ends with "Press T for the tutorial." from this level on
## (cue_has_suffix(); spec 15.40: Clean Cut, the first level after Hum).
const CUE_SUFFIX_FROM: int = 32
## How long the board shows the finale before the result screen opens.
const FINALE_END_SECONDS: float = CrystalField.FINALE_SECONDS + 0.8
## A perfect wave's light is dark this long before planning opens, so that no
## frame of it is left then (CRYSTAL EFFECTS).
const PERFECT_LIGHT_MARGIN: float = 0.05
const BANNER_SECONDS: float = 2.6
## The banner's fade, at its end or from the player's next touch; what it
## covered comes back in as long, from when BANNER_LETS_GO of the words is left.
const BANNER_FADE_SECONDS: float = UiStyle.LIGHT_EASE_MIN
const BANNER_LETS_GO: float = 0.4
## The banner's text, and the least size for which it keeps the better place:
## BANNER_GOOD_PX at font scale 1.0, at a large one BANNER_GOOD_LARGE_PX with
## that scale (_least_letters()).
const BANNER_PX: int = 20
const BANNER_GOOD_PX: int = 14
const BANNER_GOOD_LARGE_PX: int = 11
## Around the banner's text: a slim plate finds a free place more often.
const BANNER_PAD: Vector2 = Vector2(14.0, 5.0)
## How much the player misses each line of the header while the banner covers
## it, by node name (BannerPlace, WHAT IT MAY COVER; a button is
## BannerPlace.BUTTON, a line not named here 1): the level's name hardly, the
## points the banner itself says a little, the help sentence most.
const BANNER_OVER: Dictionary[StringName, float] = {
	&"LevelLabel": 0.1, &"GainLabel": 0.1, &"ParChip": 0.3, &"StarMarks": 0.3, &"ScoreLabel": 0.4, &"ObserversReadout": 0.4,
	&"Stars": 0.5, &"WaveIndicator": 0.6, &"ComboGoals": 0.8, &"EntropyGauge": 2.0, &"Status": 4.0,
}
## The same for a lost cross that reaches over the grid's edge. A control
## narrower than BANNER_THIN is a scroll bar, a lower one no line.
const BANNER_OVER_CROSS: float = 0.5
const BANNER_THIN: float = 8.0
## The end-of-level tint's alpha once it has risen (over LIGHT_EASE_MIN).
const FLASH_TINT_ALPHA: float = 0.18
## The end-of-level flash text: its size at font scale 1.0 and the smallest
## size it is brought down to so that it fits the board.
const FLASH_TEXT_PX: int = 52
const FLASH_TEXT_MIN_PX: int = 20
## The end plate's letters get no smaller than this for a free band: the
## first at font scale 1.0, at a large one the second with that scale
## (_least_letters()).
const FLASH_TEXT_BAND_PX: int = 28
const FLASH_TEXT_BAND_LARGE_PX: int = 18
const MAX_PATH_SEGMENTS: int = 800
## THE STREAM (header): the planned stream's line width (also in high
## contrast), its alpha, the dark line under it, and the badge's text size
## as a share of the cell.
const STREAM_WIDTH: float = 3.0
const STREAM_WIDTH_HC: float = 4.0
const STREAM_ALPHA: float = 0.9
const STREAM_UNDER_ALPHA: float = 0.55
const STREAM_BADGE_TEXT: float = 0.24
## FLOATING TEXTS: what a cell can say at once.
const FLOAT_POINTS: int = 0
const FLOAT_LOST: int = 1
const FLOAT_ACTION: int = 2
const FLOAT_COMBO: int = 3

const DIALOG_NONE: StringName = &""
const DIALOG_INTRO: StringName = &"intro"
const DIALOG_HINT: StringName = &"hint"
const DIALOG_ERROR: StringName = &"error"
## The animated tutorial is open (the Dialog panel itself is hidden).
const DIALOG_TUTORIAL: StringName = &"tutorial"

const KIND_NAMES: Array[String] = ["empty", "wall", "source", "collector"]
## The word that floats over an operator under reduced motion (spec 14.5),
## by its event's kind (GameTypes.KIND_*); translated where it is shown.
const ACTION_WORDS: Dictionary = {
	&"pass": "pass", &"merge": "merge", &"shatter": "shatter", &"refine": "refine",
	&"collapse": "collapse", &"duplicate": "duplicate", &"fragment": "fragment",
}

## The session being played (null when the level failed to load).
var session: GameSession = null
## The level being played (null when it failed to load).
var level: LevelData = null
## The level number asked for (also when it failed to load).
var level_number: int = 1

var _resume: Dictionary = {}
var _built: bool = false

# Nodes.
var _grid: GridContainer = null
## The cells' ground and glass as one mesh (GridGlass) and what it was built for.
var _glass_mesh: Dictionary = {}
var _glass_key: String = ""
## How often the grid was asked to draw, built the mesh again and drew it
## (grid_glass_stats(); tests).
var _glass_stats: Dictionary = {"redraws": 0, "builds": 0, "draws": 0}
var _path_layer: Control = null
var _operator_layer: Control = null
var _particle_layer: ParticleSpawner = null
## Perfect-turn flood and the last level's finale over the grid.
var _crystal: CrystalField = null
## True while skip_replay() catches up the rest of a replay (its cascade
## events are emitted marked "skipped").
var _skipping: bool = false
var _overlay: Control = null
var _hud: Hud = null
## _free_caption_place(): what it was found for, what was found ([the place,
## its lines]) and the lines of the last one asked for.
var _caption_key: int = 0
var _caption_found: Array = [Rect2(), 0]
var _caption_lines: int = 0
## The stage behind everything: always shown (spec 15.13 entropy patterns
## only on levels with entropy, see EntropyBackdrop.is_active()).
var _backdrop: EntropyBackdrop = null
## The page's vignette and film grain over the board's layers.
var _film: FilmLayer = null
## LIGHT IN SYNC: the forward waves, the plan of the pulse being replayed
## (its operator lights and fronts) and the look clock both run on.
var _wave_layer: WaveLayer = null
var _light_plan: ReplayLightPlan = null
# WHAT OPERATORS SHOW: the turn's effect plan and the driver of the beads' looks.
var _effect_plan: OperatorEffectPlan = null
var _looks: ReplayLooks = ReplayLooks.new()
var _look_clock: float = 0.0
## The stage's pills need sending (a layout, an operator placed, turned or
## removed), and whether a light was still moving the last time they went.
var _stage_dirty: bool = true
var _stage_lit: bool = false
var _stage_rects: Array[Rect2] = []
var _stage_levels: PackedFloat32Array = PackedFloat32Array()
var _stage_kinds: PackedInt32Array = PackedInt32Array()
var _stage_weights: PackedFloat32Array = PackedFloat32Array()
var _stage_keys: PackedInt32Array = PackedInt32Array()
## The page's scroll offset when the pills were last sent (-1: no page).
var _stage_scroll: int = -1
## The room under the grid's bottom edge (_layout(), floor_room()).
var _floor_room: float = 0.0
## The keyboard cursor's soft light.solus halo: an additive Node2D behind
## the Overlay's drawing, and how far it has eased in (0..1).
var _cursor_halo: Node2D = null
var _cursor_halo_level: float = 0.0
var _cursor_halo_cell: Vector2i = Vector2i(-1, -1)
## OBSERVER TAP: the Observers' ready halo's eased level (0..1,
## Hud.pulse_ready_step()).
var _observer_ready_level: float = 0.0
## GUIDE: the stored solution's first cell on a guided level (NO_CELL on
## any other), whether a placement has put the glow out for this try, the
## glow's additive halo (a sibling of CursorHalo), its level 0..1, the cell
## it last lit and its breath clock (real seconds).
var _guide_target: Vector2i = Vector2i(-1, -1)
var _guide_spent: bool = false
## GUIDE: the guide hold of the countdown step's first countdown
## (guide_hold()).
var _guide_hold: bool = false
var _guide_glow: Node2D = null
var _guide_level: float = 0.0
var _guide_glow_cell: Vector2i = Vector2i(-1, -1)
var _guide_time: float = 0.0
## FOLLOW ME: the demo is on for this visit (TutorialPolicy.follow_on(),
## asked in load_level()).
var _follow_on: bool = false
## FOLLOW ME: the wave _follow_begin_wave() last looked at (-1: none), and
## whether the stored line can still win from it.
var _follow_turn: int = -1
var _follow_line_ok: bool = false
## FOLLOW ME: that wave's stored arrangement, the still marks between it and
## the board as it stands (_follow_refresh()), and the steps of the demo
## that started for it (empty until then).
var _follow_target: Array[Dictionary] = []
var _follow_marks: Array[Dictionary] = []
var _follow_steps: Array[Dictionary] = []
## FOLLOW ME: seconds into the animation, -1 while none plays.
var _follow_time: float = -1.0
## FOLLOW ME: this wave's demo has not started yet, and the wave whose demo
## did start last (-1: none; "follow_shown" in the resume state).
var _follow_pending: bool = false
var _follow_shown: int = -1
## FOLLOW ME: seconds left of the quiet time after the game's last
## announcement (FOLLOW_QUIET_SEC); a due demo waits for it.
var _follow_quiet_left: float = 0.0
## FOLLOW ME, THE GUIDE LINE: seconds until the guide line comes back over a
## status line of its own (FOLLOW_GUIDE_BACK_SEC), -1 while none is due.
var _follow_guide_back: float = -1.0
## FOLLOW ME, THE NOW FRAME: the frame's state (FollowMarks.step_frame():
## its cell, where it is drawn while it glides, its level), moved on every
## frame by _step_follow_frame().
var _follow_frame: Dictionary = {"cell": Vector2i(-1, -1), "at": Vector2(-1.0, -1.0), "level": 0.0, "speed": 0.0}
## THE MOVE ARROW: the last one move_arrow_at() placed, what it was asked for
## ([from, to, the cell size]) and the path marks it keeps off; and what the
## line on screen was told of it ([from, to, whether one is drawn, the board
## and the cell size it was told for]; empty for a line without a move).
var _move_arrow: PackedVector2Array = PackedVector2Array()
var _move_arrow_for: Array = []
var _move_arrow_marks: Dictionary = {}
var _arrow_said: Array = []
## FOLLOW ME, THE GUIDE LINE: the next step (_follow_next_step()) and the
## board it was computed for, so the frame loop does not compute the steps
## again on every frame.
var _follow_next_key: String = ""
var _follow_next_cache: Dictionary = {}
## The shorter form the next _set_status() hands the HUD (Hud.set_status()
## `cue_bare`; the guide line's form without a key), "" for none. Used once.
var _status_bare: String = ""
## The shortest form the next _set_status() hands the HUD (Hud.set_status()
## `tiny`; the guide line's "Place the Kin."), "" for none. Used once.
var _status_tiny: String = ""
## THE HELP SENTENCE: a line of _write_plan_line() is on the status line, so
## it may name Pulse and is written again when Pulse's word comes or goes.
var _plan_shown: bool = false
## THE LINES STAY TRUE: the piece the line on the status line may name the
## turn and the remove key for (_keys_of_line() when it was written), NO_CELL
## for none; _keep_line_true() compares.
var _line_keys: Vector2i = NO_CELL
## A REFUSAL: its line is on the status line; the cell whose red edge belongs
## to it (NO_CELL: none); true only while _reject() writes.
var _refusal_shown: bool = false
var _refused_cell: Vector2i = NO_CELL
var _writing_refusal: bool = false
## A LENT LINE: what _set_status() wrote last (the arguments of
## Hud.set_status()), and whether a hold's or a drag's words stand over it.
var _line_last: Array = []
var _line_lent: bool = false
## A HOLD's words are up (_step_hold_line()).
var _hold_line: bool = false
var _banner_holder: CenterContainer = null
## Portrait form at a font scale above 1.0 only: the page that scrolls the
## board screen as one (see NODES) and its content.
var _page_scroll: ScrollContainer = null
var _page: Control = null
## True while _update_page() owes a page change it held back for a press
## (_page_held()); _process() makes it once the press has ended.
var _page_pending: bool = false
var _banner: PanelContainer = null
var _banner_label: Label = null
## THE WAVE BANNER's text in its parts (_show_banner()).
var _banner_parts: PackedStringArray = PackedStringArray()
var _flash: ColorRect = null
var _flash_label: Label = null
var _dialog: Control = null
var _dialog_panel: PanelContainer = null
var _dialog_title: Label = null
var _dialog_text: Label = null
## The dialog text as shown, with keys as keycaps; _dialog_text is its hidden
## plain copy. _dialog_tokens is the text it was filled from.
var _dialog_caps: RichTextLabel = null
var _dialog_tokens: String = ""
var _dialog_button: Button = null
var _dialog_tutorial_button: Button = null
var _tutorial: TutorialPlayer = null
## Wave times and the auto-pulse countdown (spec 15.14).
var _pacer: WavePacer = null

# Grid.
var _cells: Dictionary[Vector2i, GridCell] = {}
var _op_views: Dictionary[Vector2i, OperatorView] = {}
var _grid_size: Vector2i = Vector2i.ZERO
var _cell_size: float = 64.0
var _origin: Vector2 = Vector2.ZERO

# Plan-phase interaction.
var _armed: int = -1
## GUIDE: _armed came from _arm_silently(), not from the player: Escape
## leaves instead of disarming it.
var _armed_silent: bool = false
## THE TRAY GIVES: the player did something else since the armed type was
## last taken from the tray (_log_add()), so the next press on its tile takes
## another.
var _armed_used: bool = false
## THE TAP CYCLE GOES ON: the cell the last act cleared by the tap after up
## and the type it took; NO_CELL and -1 once the player did anything else.
var _cycle_cell: Vector2i = NO_CELL
var _cycle_type: int = -1
## THE TAP CYCLE: the current piece (the one last placed, tapped, turned or
## moved); NO_CELL for none.
var _selected: Vector2i = NO_CELL
## THE KEYS' PIECE: the keys have moved the cursor since the player last acted
## on something else (_stays_on_walk()) or the wave began. Its one job: the
## piece under such a cursor comes before the framed one (_edit_target()).
var _cursor_walked: bool = false
## THE KEYS' PIECE: the cursor's cell when the remove key has just emptied it;
## NO_CELL once the cursor or the player went on.
var _key_emptied: Vector2i = NO_CELL
## Whether the Overlay's last draw showed the hold ring (_draw_hold_ring), so
## _process redraws once more when the ring goes away.
var _ring_drawn: bool = false
var _cursor: Vector2i = Vector2i.ZERO
var _hover: Vector2i = NO_CELL
var _silent_focus: bool = false
## CURSOR SPEECH (header): when the cursor cell's line is said on the web,
## and whether the board is saying it now (so _on_announced() does not take
## the line as another one).
var _cursor_speech: CursorSpeech = CursorSpeech.new()
var _cursor_speaking: bool = false
## THE PLACE LINE: the game has just put the focus on the cursor's cell, and
## says so when the moment ends (_say_place()).
var _place_due: bool = false
## A FINGER'S OWN CELL: whether a pointer press on a cell of the board
## chose the cursor's cell in this visit of the level (_pointer_press()).
## Until then, on a touch phone with no key pressed yet, the cursor ring,
## its halo and the placement ghost under the cursor are not drawn
## (_touch_cursor_hidden()). Reset by load_level().
var _cursor_tapped: bool = false

# Pointer.
var _pointer_down: bool = false
var _pointer_pos: Vector2 = Vector2.ZERO
var _press_pos: Vector2 = Vector2.ZERO
var _press_cell: Vector2i = NO_CELL
var _press_time: float = 0.0
var _dragging: bool = false
## FROM THE TRAY (INPUT): the type a press on its tile slid away with, and
## where the pointer is (on the grid, as _pointer_pos); -1 for none.
var _tray_drag: int = -1
var _tray_drag_at: Vector2 = Vector2.ZERO
var _long_press_done: bool = false
var _pointer_is_touch: bool = false
## The index of the finger that owns the current touch gesture, -1 for none.
## On the web the index is the browser's Touch.identifier, which is not 0 for
## the first finger on iOS Safari (and often not on Chrome), so the first
## finger is the one that touches while no finger is held, not index 0. It
## stays set while that finger is held even when the press did nothing (a
## press that skipped the replay), so a second finger cannot act as a second
## tap. Cleared by its release, a mouse press, focus loss and _stop_everything().
var _touch_index: int = -1

# Prediction and debug views.
var _show_paths: bool = true
var _show_heatmap: bool = false
var _wireframe: bool = false
var _preview_dirty: bool = false
## The Hint button's description is to be asked again (_refresh_hint_note()).
var _hint_note_due: bool = false
## For so long nothing may have changed before it is asked, in seconds: one
## hint plan takes up to 50 ms on a computer (levels 45 and later) and longer
## on a phone, so it waits there until the player's hand rests. The page's
## copy of a description is about a second late anyway (AriaSupport).
var hint_note_quiet: float = 0.4 if OS.has_feature("web") else 0.0
var _hint_note_wait: float = 0.0
## READY (board_ready(), forecast()): what the planned board's forecast says,
## computed once per preview in _update_preview().
var _forecast: Array[Dictionary] = []
var _board_ready: bool = false
## THE OUTLOOK (_fill_outlook()): how the try would stand after that pulse.
var _preview_outcome: StringName = GameTypes.OUTCOME_NONE
var _preview_chaos: float = 0.0
var _ready_named: bool = false
var _path_segments: Array[Dictionary] = []
var _path_ends: Array[Dictionary] = []
## Counts the previews (_path_marks() places its marks again on a new one).
var _preview_count: int = 0
## THE STREAM: what _place_path_marks() placed, and what it was placed for.
var _marks: Dictionary = {}
var _marks_key: Array = []
var _heat: Dictionary[Vector2i, int] = {}
## Operator cell -> density the upcoming pulse would destroy there by the
## cap of 9 (CAP LOSS in the header). Filled by _update_preview().
var _cap_marks: Dictionary[Vector2i, int] = {}
## Operator cell -> density destroyed there so far in the wave being
## replayed, so the words over a Kin that caps twice show the sum.
var _cap_shown: Dictionary[Vector2i, int] = {}
## FLOATING TEXTS: the box (rise included) of what each cell has said in this
## replay, by cell and FLOAT_*; the cells the wave runs through; and whether
## a cap note waits for the replay's last words to go.
var _float_places: Dictionary[Vector3i, Rect2] = {}
## The points last written at an Observer: (step, their sum).
var _points_shown: Dictionary[Vector2i, Vector2i] = {}
## LOST MARKS in the replay: _lost_spot() by cell and direction, and the ways
## of what a loop ends with in the last step (StreamPaths.ways_into()).
var _lost_spots: Dictionary[Vector4i, Rect2] = {}
var _timeout_ways: Dictionary[int, Vector2i] = {}
## Where an Observer takes a particle in it, and from which side (fed_ways()).
var _fed_ways: Dictionary[Vector4i, bool] = {}
var _wave_cells: Dictionary[Vector2i, bool] = {}
var _notes_wait: bool = false

# Replay.
var _speed: float = 1.0
var _replaying: bool = false
var _replay_instant: bool = false
var _replay_result: TurnResult = null
var _replay_step: int = 0
var _replay_t: float = 0.0
var _replay_landed: bool = true
var _replay_moves: Array[Particle] = []
var _step_seconds: float = STEP_SECONDS
var _shown_delivered: PackedInt32Array = PackedInt32Array()
## Waiting marks shown during a replay (spec 15.29): the marks the wave began
## with, so a need changes on screen only after the replay (_finish_replay()).
var _shown_waiting: PackedInt32Array = PackedInt32Array()
var _shown_points: int = 0
var _shown_multiplier: int = 1
var _particle_cells: Dictionary[Vector2i, bool] = {}
## CRYSTAL EFFECTS: this replay still has a perfect wave's light to start.
var _perfect_light_due: bool = false
## Operator layout at each resolved pulse (for get_resume_state()).
var _history: Array = []

# End of level.
var _ending: bool = false
var _end_left: float = 0.0
var _navigated: bool = false
var _dialog_mode: StringName = DIALOG_NONE
## The level's cue is on the status line (spec 15.30). Carried in the resume
## state as "cue", so a flip or a language change writes it again.
var _cue_shown: bool = false
## True only while _show_cue() writes the status line (any other _set_status()
## replaces the cue).
var _writing_cue: bool = false
## THE GOAL (ACCESSIBILITY): this level has opened and has not said its goal
## yet (_say_goal()). Carried in the resume state as "goal_due": Settings may be
## opened over the lesson that comes first.
var _goal_due: bool = false
## THE GOAL: the words this board said it in ("" before it did), as the
## announcer shows them. _goal_unread() asks about these: after a change of
## language goal_text() has other words than the caption that was cut.
var _goal_said: String = ""
## UPRIGHT LINE: it was shown on this visit; it is on the status line now;
## true only while _show_upright_line() writes it.
var _upright_said: bool = false
var _upright_shown: bool = false
var _writing_upright: bool = false
## UPRIGHT LINE: the seconds it still stands; true from the moment a wave's
## planning opens until the player's first action in it.
var _upright_left: float = 0.0
var _wave_fresh: bool = false
## UPRIGHT LINE: the level the line belongs to (a restart keeps the visit).
var _upright_level: int = 0
## RETRY: the misses of this visit to a pieces level (a restart keeps the
## visit, another level starts a new one) and the level they belong to.
var _misses: int = 0
var _miss_level: int = -1
## RETRY: the Observers the last try missed, as [zone index, delivered,
## need], while the board is the one that missed (the first change of the
## operators, a pulse or a load clears it): the cells' notes and the miss
## line are written from it, in the language of the moment.
var _miss_zones: Array = []
## RETRY: the miss line is on the status line; true only while
## _show_miss_line() writes it (any other _set_status() replaces it).
var _miss_shown: bool = false
## RETRY: the seconds the miss line still stands before the moves are shown.
var _miss_read_left: float = 0.0
var _writing_miss: bool = false
## RETRY: the log of the new try holds only the retry's own "restart" and
## "place" events: leaving now is not a player's action on the level.
var _retry_idle: bool = false
## The tutorial being opened was asked for by the player (the Tutorial key or
## pill, or the Hint panel's button): its "tut_open" says
## again = true (spec 15.30). The automatic openings leave it false.
var _tutorial_by_player: bool = false

# NOTES ON THE BOARD: the markers of the last try (spec 15.11): {turn: int
# (1-based, 0 = every turn), cells: Array[Vector2i], kind: String, title:
# String (written on a tap), brief: String (its short form), text: String
# (heard), read: bool}.
var _mistakes: Array[Dictionary] = []
var _mistakes_level: int = 0
# The attempt record the markers came from and the language their notes are
# written in (spec 15.22): a board opened in another language analyses the
# record again, so the notes follow the language.
var _mistakes_record: Dictionary = {}
var _mistakes_language: String = ""
var _show_mistakes: bool = true
## What of the notes is on the status line: NOTES_LINE_FRAMES (what the red
## frames are), NOTES_LINE_CELL (the notes of one cell) or &"".
const NOTES_LINE_FRAMES: StringName = &"frames"
const NOTES_LINE_CELL: StringName = &"cell"
var _notes_line: StringName = &""
## THE OBSERVER'S FRAME: the cell whose note a tap or a hold put on the line,
## NO_CELL for any other line.
var _notes_line_cell: Vector2i = NO_CELL
var _writing_notes: bool = false
# Said once in the visit: what the frames are, and on which wave they start.
var _notes_said: bool = false
var _notes_ahead_said: bool = false

## True while a visual hint is drawn (spec 15.17). The WavePacer holds the
## auto-pulse countdown while it is.
var hint_visible: bool = false
# The visual hint: the overlay node, the plan it shows, the tier shown
# (HintPlanner.TIER_NONE = hidden), the tier its first press showed (how many
# pips there are: HintPlanner.pips()), and the turn and most specific tier
# the player has asked for on that turn.
var _hint: HintOverlay = null
var _hint_plan: Dictionary = {}
var _hint_tier: int = HintPlanner.TIER_NONE
var _hint_opened: int = HintPlanner.TIER_NONE
var _hint_turn: int = -1
var _hint_max_tier: int = HintPlanner.TIER_NONE
# THE HINT'S LINE: a refusal that is no error (_pulse_by_player()) is being
# written over it.
var _over_hint: bool = false

# Banner / flash timers. _flash_rise: real seconds the end tint has risen,
# -1 when it is not rising. _flash_fall: real seconds the tint, its plate
# and the stasis dimming have fallen after a miss (RETRY), -1 when not
# falling; _flash_fall_from / _dim_fall_from: where the fall started.
var _banner_left: float = 0.0
var _flash_rise: float = -1.0
var _flash_fall: float = -1.0
var _flash_fall_from: float = 0.0
var _dim_fall_from: Color = Color.WHITE
var _flash_color: Color = Color.WHITE
## The Observers that explain the end, which its plate leaves free: the ones
## that missed; none where the end is no miss (_flash_keep_off()).
var _flash_cells: Array[Vector2i] = []

## Rewind (spec 15.19). The live stamina (LevelManager's; the board's own
## without one).
var _stamina: RewindStamina = null
## One entry per `_history` entry: the hint state while that wave was being
## planned, at the moment its pulse was fired (_hint_mark()).
var _rewind_marks: Array[Dictionary] = []
var _rewind_fx: RewindEffect = null
## "Stamina back: 2 of 3." waiting for the announcement of the wave's result.
var _stamina_note: String = ""
## THE WAY BACK: true while the line on screen is the one a wave opens with
## when the hint finds no way to win any more (_hint_nudge()).
var _dead_end_shown: bool = false
## The rewind key is down and its press was given to the Rewind button.
var _rewind_key_down: bool = false
## What the HUD's rewind buttons were last told (wave, waves, planning 0/1).
var _rewind_state: Vector3i = Vector3i(-1, -1, -1)

# Key names for the hints, from the current bindings (_refresh_key_texts()).
# "" = the action has no key.
var _bindings: KeyBindings = null
var _key_accept: String = "Enter"
var _key_rotate: String = "R"
var _key_remove: String = "X"
## _pick_spoken(), the same for every empty cell, while all cell texts are
## written (it is not cheap); "" else.
var _pick_text: String = ""


# ----------------------------------------------------------------------------
# Screen contract
# ----------------------------------------------------------------------------

## Called by Main before the board enters the tree.
##   level_number: int     the level to play (default 1)
##   resume: Dictionary    optional, from get_resume_state(): continues a
##                         playthrough (used when coming back from Settings,
##                         and by Main's reloads for a language or a layout
##                         form); a "tutorial_step" >= 0 in it opens the
##                         tutorial again at that step (spec 15.25), and
##                         "cue": true writes the level's cue again (15.30)
##   mistakes: Array       optional, AttemptAnalysis markers of the last
##                         attempt ({turn, cells: [[x, y]...], kind, text});
##                         the board marks those cells (spec 15.11)
##   mistakes_record: Dictionary   optional, the attempt record the markers
##                         came from (GameSession.get_attempt_record()), and
##   mistakes_language: String     the language their texts are written in;
##                         when it is not the active language, the board
##                         analyses the record again for new notes (15.22)
func setup(params: Dictionary) -> void:
	var number: Variant = params.get("level_number", 1)
	if number is int or number is float:
		level_number = int(number)
	var resume: Variant = params.get("resume", {})
	if resume is Dictionary:
		_resume = resume
	var marks: Variant = params.get("mistakes", _resume.get("mistakes", []))
	_mistakes = clean_mistakes(marks)
	_mistakes_level = level_number
	var record: Variant = params.get("mistakes_record", _resume.get("mistakes_record", {}))
	_mistakes_record = (record as Dictionary).duplicate(true) if record is Dictionary else {}
	_mistakes_language = str(params.get("mistakes_language", _resume.get("mistakes_language", "")))
	_show_mistakes = bool(_resume.get("mistakes_shown", true))


func _ready() -> void:
	# Right-to-left languages (spec 15.22) do not mirror the board: the grid
	# stays left and the HUD rail right. The HUD's own content, the banner,
	# the flash, the Dialog panel and the tutorial's panel follow the
	# language (hud.gd, tutorial_player.gd).
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	# SRAnnouncer.PLACE_GROUP: caption_place().
	add_to_group(&"caption_place")
	# The UiStyle Theme (Main gives it too; this keeps the board's look the
	# same when it runs without Main, as in the smoke tests).
	theme = UiStyle.theme()
	_build_ui()
	_built = true
	_log_wire()
	_stamina = _find_stamina()
	_hud.bind_rewind(_stamina)
	ThemePalette.connect_changed(_on_setting_changed)
	_bindings = KeyBindings.active()
	_bindings.changed.connect(_on_key_bindings_changed)
	(KeyHints.shared() as KeyHints).changed.connect(_on_key_hints_changed)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	_refresh_key_texts()
	var events: GameEventsScript = _events()
	if events != null:
		events.current_board = self
		# FOLLOW ME: a due demo waits until the game has said nothing for
		# FOLLOW_QUIET_SEC, so its announcement replaces no other.
		events.announce.connect(_on_follow_announced)
		# CURSOR SPEECH: a line said while the cursor's line waits replaces it.
		events.announce.connect(_on_announced)
	# The one automatic switch to Light graphics (look port design section
	# 5): the guard announces it, the board also writes it on its status line.
	var guard: Node = get_tree().get_first_node_in_group(GRAPHICS_GUARD_GROUP)
	if guard != null and guard.has_signal(&"switched_to_light"):
		guard.connect(&"switched_to_light", _on_graphics_switched_to_light)
	var resume: Dictionary = _resume
	_resume = {}
	load_level(level_number, true, resume)


func _exit_tree() -> void:
	_log_leave()
	ThemePalette.disconnect_changed(_on_setting_changed)
	if _bindings != null and _bindings.changed.is_connected(_on_key_bindings_changed):
		_bindings.changed.disconnect(_on_key_bindings_changed)
	var hints: KeyHints = KeyHints.shared() as KeyHints
	if hints.changed.is_connected(_on_key_hints_changed):
		hints.changed.disconnect(_on_key_hints_changed)
	if get_viewport().gui_focus_changed.is_connected(_on_focus_changed):
		get_viewport().gui_focus_changed.disconnect(_on_focus_changed)
	var events: GameEventsScript = _events()
	if events != null:
		if events.current_board == self:
			events.current_board = null
		if session != null and events.current_session == session:
			events.current_session = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _built:
		_layout()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# The rewind key's release would be lost while the window is away: a
		# hold must not run on to "wave 1" by itself (spec 15.19).
		_rewind_key_down = false
		if _hud != null and _hud.rewind_control != null:
			_hud.rewind_control.cancel_press()
		# So would a finger's release: drop the gesture, or a lost release
		# would keep every new finger out.
		if _built:
			_cancel_pointer()
		_touch_index = -1


## Main's "back" protocol (Escape, Android back, browser back). Returns true
## when the board used the request itself: it closed a dialog, skipped the
## replay or the result banner, or disarmed / deselected. False lets Main go
## to the level select.
func handle_back() -> bool:
	if _dialog_mode == DIALOG_ERROR:
		return false
	if _dialog_mode == DIALOG_TUTORIAL:
		# As its Skip: _on_tutorial_closed() writes the cue and the notes line.
		_tutorial.close()
		return true
	if _dialog_mode != DIALOG_NONE:
		_close_dialog()
		return true
	if hide_hint("player"):
		_announce(I18n.t("Hint hidden."))
		_focus_cursor()
		return true
	if _replaying:
		skip_replay()
		return true
	if _ending:
		# Cuts the result banner short instead of leaving the level.
		_go_level_complete()
		return true
	if _dragging or _pointer_down:
		_cancel_pointer()
		return true
	if (_armed >= 0 and not _armed_silent) or _selected != NO_CELL:
		_armed = -1
		_selected = NO_CELL
		_refresh_selection()
		_set_plan_status()
		_announce(I18n.t("Selection cleared."))
		_log_add("clear", {"how": "back"})
		return true
	return false


# ----------------------------------------------------------------------------
# Debug and test API
# ----------------------------------------------------------------------------

## Loads level `n` and starts a new session on this board (debug "level 15").
## Returns false, and shows a message with a button back to the level select,
## when the level is missing or invalid. `show_intro` starts the level as the
## tutorial policy says (spec 15.30, LEVEL START in the header): the tutorial
## (or the intro panel of a level with no steps), the cue on the status line,
## or nothing. `resume` (from get_resume_state()) replays an earlier
## playthrough of the same level up to where it was and asks no policy: it
## reopens the tutorial at its step when the state has "tutorial_step", writes
## the cue again when it has "cue", and otherwise shows neither.
func load_level(n: int, show_intro: bool = true, resume: Dictionary = {}) -> bool:
	# THE GOAL: a restart from inside the lesson that came before it.
	var goal_unsaid: bool = _goal_due and n == level_number
	if n != level_number:
		# Another level: what was said of the last one is not this one's goal.
		_goal_said = ""
	_log_level_change(n)
	_stop_everything()
	_clear_grid()
	_release_session()
	if n != _mistakes_level:
		# The markers belong to one level.
		_mistakes.clear()
		_mistakes_record = {}
		_notes_said = false
		_notes_ahead_said = false
	level_number = n
	level = null

	var loaded: LevelData = null
	var levels: LevelsScript = _levels()
	if levels != null:
		if levels.has_level(n):
			loaded = levels.load_level(n)
	else:
		var path: String = "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]
		if FileAccess.file_exists(path):
			loaded = LevelData.load_from_file(path)
	var new_session: GameSession = null
	if loaded != null and loaded.is_valid():
		new_session = GameSession.create(loaded)
	if new_session == null:
		_show_load_error(n)
		return false

	level = loaded
	session = new_session
	_grid_size = level.grid_size
	_retranslate_mistakes()
	_build_grid()
	var resumed: bool = _restore(resume)
	if _stamina == null:
		_stamina = _find_stamina()
	# A resumed playthrough continues its attempt; anything else is a new one
	# (spec 15.19: only the rewind count starts again; the furthest-wave mark
	# is kept per level for the whole launch).
	if resumed:
		_stamina.resume_attempt(level_number, session.turn_index)
	else:
		_stamina.begin_attempt(level_number)
	session.operators_changed.connect(_on_operators_changed)
	# GUIDE: the glow is lit again unless a resumed try had already placed.
	_guide_target = _find_guide_target()
	_guide_level = 0.0
	_guide_glow_cell = NO_CELL
	_guide_spent = resumed and bool(resume.get("guide_spent", false))
	_guide_hold = bool(resume.get("guide_hold", false)) if resumed else true
	# FOLLOW ME: asked on every load; a resumed board knows which wave's demo
	# has already started, so it shows the marks only.
	_follow_on = _follow_wanted()
	# RETRY: a board resumed after a miss keeps the visit's misses, its demo
	# on or off as the visit had it, the cells' notes and the miss line.
	var miss_line: bool = _restore_miss(resume if resumed else {})
	var shown: Variant = resume.get("follow_shown", -1) if resumed else -1
	_follow_shown = int(shown) if shown is int or shown is float else -1
	_follow_begin_wave()
	# UPRIGHT LINE: once per visit of a level (a restart keeps the visit).
	if resumed:
		_upright_said = bool(resume.get("upright_said", false))
	elif _upright_level != level.number:
		_upright_said = false
	_upright_level = level.number
	_upright_shown = false
	_wave_fresh = true
	_cursor = _default_cursor()
	_cursor_tapped = false
	if resumed:
		_restore_cursor(resume)
	_cursor_speech.cancel()

	var events: GameEventsScript = _events()
	if events != null:
		events.current_session = session
		events.current_board = self
		events.level_started.emit(session)

	_layout()
	_sync_operator_views(false)
	_refresh_hud()
	_pacer.level_loaded(session, level, resume.get("timing") if resumed else null)
	_log_begin(resume, resumed)
	_refresh_rewind(true)
	_hud.set_mistakes_available(not _mistakes.is_empty(), _show_mistakes)
	_hud.set_tutorial_available(has_tutorial_content())
	# TAB ORDER: the whole chain, now that the stock, the reveal, Notes and
	# the Tutorial pill are set (the grid was built before them).
	_link_tab_order()
	_mark_preview_dirty()
	_refresh_hint_note()
	# Before the cell texts, so they say "Press Enter to place" for it.
	_arm_silently()
	_update_all_cell_a11y()
	var level_name: String = I18n.t_data(level.name)
	accessibility_name = I18n.t("Game board, level %d: %s") % [level.number, level_name]
	accessibility_description = _board_description()
	_set_plan_status()
	var guided: Vector2i = guide_cell()
	if guided != NO_CELL:
		if session.turns_total == 1:
			_announce(I18n.t("Level %d: %s. Start on %s.") % [level.number, level_name, _where(guided)])
		else:
			_announce(I18n.t("Level %d: %s. Wave %d of %d. Start on %s.") % [
				level.number, level_name, session.turn_index + 1, session.turns_total, _where(guided)])
	elif session.turns_total == 1:
		_announce(I18n.t("Level %d: %s.") % [level.number, level_name])
	else:
		_announce(I18n.t("Level %d: %s. Wave %d of %d.") % [level.number, level_name, session.turn_index + 1, session.turns_total])
	_goal_due = _state_flag(resume, "goal_due") if resumed else show_intro or goal_unsaid
	var notes_line: bool = resumed and _resume_notes(resume)
	# A resumed board opens the tutorial only when it was open (spec 15.25).
	var tutorial_step: Variant = resume.get("tutorial_step", -1) if resumed else -1
	if show_intro and not resumed:
		_start_by_policy()
	elif (tutorial_step is int or tutorial_step is float) and int(tutorial_step) >= 0 and open_tutorial(int(tutorial_step)):
		if notes_line:
			_notes_line_due()
	else:
		if resumed and _resume_hint(resume.get("hint")):
			pass
		elif resumed and resume.get("cue", false) == true:
			_show_cue(false)
		elif resumed and resume.get("upright", false) == true and UiStyle.form() == UiStyle.FORM_SIDEWAYS:
			_show_upright_line(false)
		elif miss_line:
			_show_miss_line(false)
		elif notes_line:
			_notes_line_due()
			_maybe_notes_line(false)
		elif not resumed:
			# A restart out of the lesson that came before it.
			_maybe_notes_line()
		if _try_is_lost():
			_announce(dead_end_words(_way_back(), true))
		_say_opening()
		_focus_cursor()
	return true


## A fresh start (spec 15.30, 15.40, TutorialPolicy): the tutorial on the
## level's first visit and, until the level is won, once after two tries that
## were not won, else what
## the last try's notes are (NOTES ON THE BOARD), else the level's cue on the
## status line, else straight onto the board.
func _start_by_policy() -> void:
	var saves: SaveScript = _saves()
	var seen: bool = saves != null and saves.tutorial_seen(level_number)
	var fails: int = saves.get_fails(level_number) if saves != null else 0
	var popped: bool = saves != null and saves.tutorial_popped(level_number)
	var stars: int = saves.get_stars(level_number) if saves != null else 0
	var has_steps: bool = _tutorial_has_steps()
	var has_tutorial: bool = has_tutorial_content()
	match TutorialPolicy.at_start(level_number, seen, fails, popped, has_tutorial, level.has_cue(), stars):
		TutorialPolicy.SHOW_TUTORIAL:
			if TutorialPolicy.open_reason(level_number, seen, fails, popped, has_tutorial, stars) == TutorialPolicy.REASON_AFTER_FAILS:
				if saves != null:
					saves.mark_tutorial_popped(level_number)
				var line: String = I18n.t("Here is how this level works.")
				_set_status(line)
				_announce(line)
			if has_steps and open_tutorial():
				return
			if not _open_intro_tutorial():
				_say_opening()
				_focus_cursor()
		TutorialPolicy.SHOW_CUE:
			if _maybe_notes_line().is_empty():
				_show_cue()
			_say_opening()
			_focus_cursor()
		_:
			_maybe_notes_line()
			_say_opening()
			_focus_cursor()


## What is said as the player reaches the board, after what the level is and
## what is new: the countdown, whose number would be old behind it, and THE GOAL.
func _say_opening() -> void:
	_pacer.say_start()
	_say_goal()


## THE GOAL (ACCESSIBILITY), once for each time the level is opened.
func _say_goal() -> void:
	if not _goal_due:
		return
	_goal_due = false
	var goal: String = goal_text()
	_goal_said = Names.spoken_text(goal)
	_announce(goal)


## True while the goal this board said is not read to its end as a caption
## (SrAnnouncer.is_unread()). Asked while the board is given up (the resume
## state's "goal_due"), when the language may be another already: so with the
## words that were said, not with goal_text().
func _goal_unread() -> bool:
	if _goal_said.is_empty():
		return false
	var announcer: Node = get_tree().get_first_node_in_group(&"sr_announcer") if is_inside_tree() else null
	return announcer != null and announcer.call(&"is_unread", _goal_said) == true


## What the level asks for, for screen readers: "Goal: Observer for Amplitude,
## row 3, column 3, needs 3 in total.", every Observer of the level, the combo
## it requires and the zone chaos must end in.
func goal_text() -> String:
	if session == null:
		return ""
	var asked: PackedStringArray = PackedStringArray()
	for zone: LevelData.CollectorDef in session.grid.collectors:
		var cell: GridCell = _cells.get(zone.pos)
		if cell != null:
			asked.append(cell.describe_goal())
	var parts: PackedStringArray = PackedStringArray([I18n.tn("Goal: %s.", "Goals: %s.", asked.size()) % "; ".join(asked)])
	if not level.required_combos.is_empty():
		parts.append(_hud.combo_goals.describe())
	if session.entropy_enabled:
		parts.append(I18n.t("Chaos must end in the %s zone, %d to %d percent.") % [
			Names.EQUILIBRIUM, roundi(session.entropy.equilibrium_min), roundi(session.entropy.equilibrium_max)])
	return " ".join(parts)


## The level has something the Tutorial key and pill can open: tutorial
## steps, or failing that an intro text (shown in the intro panel). The HUD
## shows its Tutorial pill exactly then (spec 15.30).
func has_tutorial_content() -> bool:
	return level != null and (_tutorial_has_steps() or not level.intro_for(_timer_off()).strip_edges().is_empty())


## TIMER OFF: the level has tutorial steps for the player's timer setting
## (TutorialData.steps_for()).
func _tutorial_has_steps() -> bool:
	return level != null and not level.tutorial.steps_for(_timer_off()).is_empty()


## A level without tutorial steps: its intro text in the intro panel, which is
## then its tutorial (marked seen). False when it has no intro either.
func _open_intro_tutorial() -> bool:
	if level == null or level.intro_for(_timer_off()).strip_edges().is_empty():
		return false
	var saves: SaveScript = _saves()
	if saves != null:
		saves.mark_tutorial_seen(level_number)
	var intro: String = I18n.t_data(level.intro_for(_timer_off()))
	_show_dialog(DIALOG_INTRO, I18n.t("Level %d: %s") % [level.number, I18n.t_data(level.name)], KeyBindings.active().expand(intro), I18n.t("Start"), intro.strip_edges())
	return true


## Opens the level's animated tutorial at `step` (from 0), as at the start of
## the level. Returns false when the level has none, or while a turn is being
## replayed or the level is ending. Closing it (Skip, the last step, Escape or
## close_dialog()) gives the grid back at once.
func open_tutorial(step: int = 0) -> bool:
	if level == null or _tutorial == null or _replaying or _ending or not level.tutorial.has_steps():
		return false
	if _dialog_mode == DIALOG_ERROR:
		return false
	_cancel_pointer()
	hide_hint()
	_dialog.visible = false
	_dialog_mode = DIALOG_TUTORIAL
	var targets: Dictionary[StringName, Control] = {
		&"tray": _hud.operator_tray, &"wave": _hud.wave_indicator, &"pulse": _hud.pulse_button,
		&"gauge": _hud.entropy_gauge, &"score": _hud.score_display, &"collectors": _hud.observers_readout,
		&"hint": _hud.hint_button, &"rewind": _hud.rewind_control, &"pieces": _hud.par_chip,
	}
	if not _tutorial.open(level, targets, step, _timer_off()):
		_dialog_mode = DIALOG_NONE
		return false
	TapGuard.changed()
	_log_tutorial_opened()
	_dismiss_cue()
	var saves: SaveScript = _saves()
	if saves != null:
		saves.mark_tutorial_seen(level_number)
	return true


## Opens the tutorial for the player (the Tutorial key or the HUD's Tutorial
## pill, spec 15.30). Returns true when it is open afterwards. Refused while
## a wave is replayed (the status line says so gently and screen readers
## hear it) and once the level is ending or over: then the status line keeps
## the level's outcome and only screen readers hear that the tutorial can be
## opened on the next try. A level without steps opens its intro panel
## instead (has_tutorial_content()); one with neither says so the same way as
## a replay. Closes an intro or Hint panel first. `how`: &"key" or &"button"
## (the button route plays the UI sound).
func request_tutorial(how: StringName = &"button") -> bool:
	if is_tutorial_open():
		return true
	if level == null or session == null:
		return false
	if session.is_finished or _ending:
		# The status line shows the outcome; no wave is planned again here.
		_announce(I18n.t("You can open the tutorial on your next try."))
		return false
	if _replaying:
		var refusal: String = I18n.t("The tutorial opens while you plan a wave.")
		var wait: String = I18n.t("Wait for the pulse to end.")
		_write_line(PackedStringArray([refusal, wait, wait]))
		_announce(refusal)
		return false
	if _dialog_mode == DIALOG_ERROR:
		return false
	if _dialog_mode == DIALOG_INTRO or _dialog_mode == DIALOG_HINT:
		_close_dialog()
	if how == &"button":
		_ui_pressed()
	_tutorial_by_player = true
	var opened: bool = open_tutorial()
	_tutorial_by_player = false
	if not opened and not _tutorial_has_steps():
		# No steps (for this timer setting): the intro panel is this level's
		# tutorial, as at the start.
		opened = _open_intro_tutorial()
	if not opened:
		var none: String = I18n.t("This level has no tutorial.")
		_set_status(none)
		_announce(none)
	return opened


## True while the level's cue is on the status line (spec 15.30).
func is_cue_shown() -> bool:
	return _cue_shown


## Whether a level's cue ends with the pointer to the tutorial ("Press T for
## the tutorial."): from level CUE_SUFFIX_FROM (32, Clean Cut, spec 15.40);
## not on Hum (1-31), where the guided start teaches by doing.
static func cue_has_suffix(level_number: int) -> bool:
	return level_number >= CUE_SUFFIX_FROM


## The cue line of this level ("" when it has none): the level's cue and how
## to see more. `written`: the status line's text, without the key while key
## hints are hidden (spec 15.23); else the spoken form, which has the key and
## ends with the pointer on every level: the Tutorial pill that is on screen
## there is out of a listener's sight.
func cue_text(written: bool = true) -> String:
	if level == null or not level.has_cue():
		return ""
	var cue: String = I18n.t_data(level.cue_for(_timer_off())).strip_edges()
	if written and not cue_has_suffix(level.number):
		return cue
	var key: String = KeyBindings.label(KeyBindings.TUTORIAL)
	if not key.is_empty() and (not written or Keycap.hints_shown()):
		return I18n.t("%s Press %s for the tutorial.") % [cue, key]
	return I18n.t("%s The Tutorial button shows how it works.") % cue


## The cue alone, with no pointer to the tutorial ("" without a cue or on a
## level whose cue has no suffix, cue_has_suffix()). The HUD writes it
## instead of cue_text() when the whole line would be cut with "..." in the
## help sentence (the wings): the Tutorial pill is on screen. The tooltip and
## the spoken text keep the whole line.
func cue_bare_text() -> String:
	if level == null or not level.has_cue() or not cue_has_suffix(level.number):
		return ""
	return I18n.t_data(level.cue_for(_timer_off())).strip_edges()


## The cue's shorter written form while key hints are hidden ("" with keys
## shown or without a cue): "New: Echo [*]. Tap Tutorial." (spec 15.30,
## amendment 2026-11-25). It is passed to Hud.set_status(), which does not
## show it since the help sentence has one rule for every line (spec 15.34
## draft); screen readers keep cue_text(false).
func cue_short_text() -> String:
	if level == null or not level.has_cue() or Keycap.hints_shown():
		return ""
	var cue: String = I18n.t_data(level.cue_for(_timer_off())).strip_edges()
	if not cue_has_suffix(level.number):
		return cue
	return I18n.t("%s Tap Tutorial.") % cue


## Where a caption lies on this screen, in the window's coordinates
## (SRAnnouncer, A PLACE OF ITS OWN): the highest place off the cells, the
## buttons, the banner and, where there is one, the gauge and the help sentence;
## in the wings inside the leading wing, which only tells, else as wide as a
## caption reads: the level's name and the readouts (_free_caption_place()).
## Rect2(), the announcer's own rule, where there is none and while a dialog or
## the lesson is open: its card lies over all that.
func caption_place() -> Rect2:
	_caption_lines = 0
	if _hud == null or is_dialog_open():
		return Rect2()
	return _free_caption_place()


## The lines a caption has on caption_place() (SRAnnouncer); 0: its own rule.
func caption_lines() -> int:
	return _caption_lines


func _free_caption_place() -> Rect2:
	var to_window: Transform2D = _path_layer.get_global_transform()
	var parts: Array[Rect2] = _hud_rects()
	var taken: Array[Rect2] = [to_window * Rect2(Vector2.ZERO, Vector2(_grid_size) * _cell_size)]
	for button: Control in _hud.find_children("*", "BaseButton", true, false):
		if button.is_visible_in_tree():
			taken.append(button.get_global_rect())
	# The wave's banner stands over the same lines, for a moment only.
	if _banner_holder.visible:
		taken.append(_banner_holder.get_global_rect())
	# The gauge is read, and a tap on it writes its numbers.
	var gauge: Rect2 = _hud.entropy_gauge.get_global_rect() if _hud.entropy_gauge.is_visible_in_tree() else Rect2()
	var view: Vector2 = get_viewport_rect().size
	var large: bool = UiStyle.font_scale() > 1.0
	var wing: Rect2 = _hud.leading_wing()
	# A wing is narrow: in larger type it has more lines (MORE LINES).
	var most: int = SrAnnouncer.CAPTION_LINES
	if wing.has_area() and large:
		var line_height: float = SrAnnouncer.box_height_most(2) - SrAnnouncer.box_height_most(1)
		most = SrAnnouncer.place_lines(view.y, line_height, SrAnnouncer.box_height_most(1) - line_height)
	var heights: Array[float] = []
	for lines: int in range(1, most + 1):
		heights.append(SrAnnouncer.box_height_most(lines))
	var key: int = hash([parts, taken, wing, gauge, view, heights, caption_keeps()])
	if key == _caption_key:
		_caption_lines = _caption_found[1]
		return _caption_found[0]
	_caption_key = key
	var width: float = minf(SrAnnouncer.CAPTION_WIDTH + 2.0 * SrAnnouncer.CAPTION_MARGIN, view.x - 2.0 * SrAnnouncer.CAPTION_TOP)
	var area: Rect2 = Rect2((view.x - width) * 0.5, SrAnnouncer.CAPTION_TOP, width, view.y - 2.0 * SrAnnouncer.CAPTION_TOP)
	if wing.has_area():
		width = wing.size.x
		area = Rect2(wing.position.x, area.position.y, width, area.size.y)
	var help: Rect2 = caption_keeps()
	var off_gauge: Array[Rect2] = taken + ([gauge] as Array[Rect2])
	var off_help: Array[Rect2] = off_gauge + ([help] as Array[Rect2])
	# As wide as the window has room, two lines before one: large type has two or
	# three words on a line. Above the normal type it may cover the help sentence.
	var free: Array = [Rect2(), heights.size()]
	for lines: int in range(heights.size(), 0, -1):
		for off: Array[Rect2] in [off_help, off_gauge] if large else [off_help]:
			if not (free[0] as Rect2).has_area():
				free = SrAnnouncer.free_place(area, off, heights, true, lines, width * 0.9)
	if not (free[0] as Rect2).has_area():
		for off: Array[Rect2] in [off_help, off_gauge, taken]:
			if not (free[0] as Rect2).has_area():
				free = SrAnnouncer.free_place(area, off, heights, true)
	var place: Rect2 = free[0]
	for kept: Rect2 in [help, gauge]:
		if not place.intersects(kept):
			taken.append(kept)
	# No line of the readouts is left half under it: it reaches to that line's
	# ends, or as far as nothing is in the way.
	for part: Rect2 in parts:
		var line: Rect2 = to_window * part
		if not place.has_area() or not line.intersects(place):
			continue
		var top: float = minf(place.position.y, line.position.y)
		var bottom: float = maxf(place.end.y, line.end.y)
		for other: Rect2 in taken:
			if other.position.x < place.end.x and other.end.x > place.position.x:
				if other.end.y <= place.position.y + 0.5:
					top = maxf(top, minf(other.end.y, place.position.y))
				elif other.position.y >= place.end.y - 0.5:
					bottom = minf(bottom, maxf(other.position.y, place.end.y))
		if bottom - top <= view.y * CAPTION_MOST:
			place = Rect2(place.position.x, top, place.size.x, bottom - top)
	_caption_found = [place, free[1]]
	_caption_lines = free[1]
	return place


## The text near caption_place() that a caption covers whole or not at all
## (SRAnnouncer, WHOLE OR NOT AT ALL): the lines of the help sentence.
func caption_keeps() -> Rect2:
	return _hud.help_lines() if _hud != null else Rect2()


## True while the animated tutorial is open (is_dialog_open() is true too).
func is_tutorial_open() -> bool:
	return _dialog_mode == DIALOG_TUTORIAL


## The tutorial player, for tests and debug tools: next(), back(), replay(),
## skip(), state(). It exists even when the level has no tutorial.
func get_tutorial() -> TutorialPlayer:
	return _tutorial


## Starts the current level again from turn 1 (no tutorial, no intro panel).
func restart_level() -> bool:
	return load_level(level_number, false)


## Starts the pulse for the upcoming turn and begins its replay. Returns false
## when there is no session, the level is over or a replay is running.
func start_pulse() -> bool:
	if session == null or session.is_finished or _replaying or _ending:
		return false
	_close_dialog()
	_cancel_pointer()
	hide_hint()
	if session.phase == GameSession.PHASE_RESOLVED:
		session.begin_plan()
	_history.append(_layout_snapshot())
	_rewind_marks.append(_hint_mark())
	_shown_delivered = _delivered_now()
	_shown_waiting = _waiting_now()
	var turn: int = session.turn_index
	var result: TurnResult = session.resolve_pulse()
	if result == null:
		_history.pop_back()
		_rewind_marks.pop_back()
		return false
	# RETRY: the next try is under way; the last miss is no longer the board's.
	_miss_zones = []
	# Stamina comes back for a wave further than any of this level before in
	# this launch (spec 15.19); it is said with the wave's result.
	if _stamina.note_wave_resolved(session.turn_index):
		_stamina_note = I18n.t("Stamina back: %s.") % _stamina.count_text()
	var events: GameEventsScript = _events()
	if events != null:
		events.pulse_started.emit(turn)
	_pacer.pulse_started()
	_log_add("pulse", {"auto": _pacer.is_auto_firing()})
	_announce(PulseWords.started(result, session.turns_total))
	_begin_replay(result)
	_refresh_rewind()
	TapGuard.changed()
	return true


## True while a turn is being replayed.
func is_replaying() -> bool:
	return _replaying


## True after the level ended, while the result banner is shown (the board
## navigates to the level-complete screen when it is over; after a miss on a
## pieces level it plans again, RETRY).
func is_ending() -> bool:
	return _ending


## Finishes the running replay at once: every remaining event is applied (and
## emitted as cascade_event, a copy marked "skipped": true, so the sound and
## the vibration stay quiet for the burst) without animation, then the turn
## ends as usual (turn_finished and level_finished are not marked).
## Called while the end-of-level banner is shown, it opens the level-complete
## screen immediately (after a miss on a pieces level: plans again, RETRY).
## Does nothing otherwise. `by_player` false is the game
## finishing the replay itself (before Settings, a reload, a refresh): it is
## not recorded as the player's skip (spec 15.28).
func skip_replay(by_player: bool = true) -> void:
	if _replaying:
		if by_player:
			# A player's skip is a UI press on every path (Pulse, Enter,
			# Escape, a tap on the board), as on every other HUD button;
			# its catch-up burst is quiet (audit A4).
			_ui_pressed()
			_log_add("skip", {"step": _replay_step + 1, "steps": _replay_result.steps.size()})
		_replay_instant = true
		_end_replay_lights()
		_looks.finish()
		_skipping = true
		if not _replay_landed:
			_land_step()
		var last: int = _replay_result.steps.size() - 1
		while _replaying and _replay_step < last:
			_replay_step += 1
			_start_step(_replay_step)
		_skipping = false
		if _replaying:
			_finish_replay()
	elif _ending:
		_go_level_complete()


## Cascade playback speed: 1 is normal (about 0.35 s per step), 0.25 slow,
## 4 fast. Clamped to 0.05-64. Applies to a running replay too.
func set_cascade_speed(mult: float) -> void:
	if not is_finite(mult):
		return
	_speed = clampf(mult, 0.05, 64.0)
	if _particle_layer != null:
		_particle_layer.time_scale = _speed
	if _replaying:
		_step_seconds = _compute_step_seconds(_replay_result.steps.size())
		_replan_lights()


## The current cascade playback speed.
func get_cascade_speed() -> float:
	return _speed


## Redraws everything after the session was changed from outside (debug
## console: operators forced onto the grid, chaos set, turns skipped with
## session.resolve_pulse()). A running replay is finished first. When the
## session has ended, the end-of-level flow starts.
func refresh_from_session() -> void:
	if session == null:
		return
	if _replaying:
		skip_replay(false)
	if _ending:
		return
	if session.phase == GameSession.PHASE_RESOLVED:
		session.begin_plan()
	_particle_layer.clear(true)
	if _selected != NO_CELL and session.get_operator(_selected) == null:
		_selected = NO_CELL
	_sync_operator_views(false)
	_refresh_hud()
	_mark_preview_dirty()
	_update_all_cell_a11y()
	_refresh_selection()
	if session.is_finished:
		_begin_ending()


## Applies the level's stored solution actions for the upcoming turn (used by
## the UI smoke test and as a debug "show me"). Returns false when an action
## could not be applied or there is no session to apply it to. A turn without
## stored actions succeeds and changes nothing.
func play_solution_step() -> bool:
	if session == null or session.is_finished or _replaying or _ending:
		return false
	_close_dialog()
	_cancel_pointer()
	var ok: bool = session.apply_actions(session.solution_actions_for_current_turn())
	refresh_from_session()
	if ok:
		_set_plan_status()
	else:
		_set_status(I18n.t("Solution step failed: %s") % session.last_action_error, true)
	return ok


## True on the last level (FINALE_LEVEL), whose win crystallizes the grid.
func is_finale() -> bool:
	return level != null and level.number == FINALE_LEVEL


## The grid-wide crystal effect: CrystalField.get_state() ({mode: &"" |
## &"perfect" | &"finale", progress, reduced, high_contrast, color,
## flood_alpha, facet_alpha}).
func get_crystal_state() -> Dictionary:
	return _crystal.get_state() if _crystal != null else {"mode": CrystalField.MODE_NONE}


## Shows / hides the dotted predicted-path lines (on by default).
func set_show_paths(on: bool) -> void:
	_show_paths = on
	_path_layer.queue_redraw()
	_overlay.queue_redraw()


## Debug: overlay with how many particles are predicted to visit each cell.
func set_show_heatmap(on: bool) -> void:
	_show_heatmap = on
	_mark_preview_dirty()
	_path_layer.queue_redraw()


## Debug: draws cells, operators and particles as outlines with text labels.
func set_wireframe(on: bool) -> void:
	_wireframe = on
	for pos: Vector2i in _cells:
		var cell: GridCell = _cells[pos]
		cell.wireframe = on
		cell.queue_redraw()
	_grid.queue_redraw()
	for pos: Vector2i in _op_views:
		var view: OperatorView = _op_views[pos]
		view.wireframe = on
	_particle_layer.wireframe = on
	_particle_layer.refresh_style()
	queue_redraw()


## Debug grid inspector: everything known about one cell.
##   {pos: Vector2i, in_bounds: bool, kind: int (GameTypes.CellKind),
##    kind_name: String ("empty" | "wall" | "source" | "collector"),
##    description: String (the screen-reader text of the cell),
##    operator: {} or {type, name, symbol, dir, dir_name},
##    source: {} or {index, type, dir, density, next_count},
##    collector: {} or {index, accepts: Array[int], delivered, required,
##               waiting (marks now), need (required + waiting; spec 15.29)},
##    particles: Array of {id, type, density, state, description} shown on the
##               cell right now (only during a replay),
##    particle_count: int, predicted_visits: int (particles predicted to
##    enter the cell on the upcoming pulse)}
## Outside the grid only pos, in_bounds (false) and kind (WALL) are meaningful.
func get_cell_info(pos: Vector2i) -> Dictionary:
	var info: Dictionary = {
		"pos": pos, "in_bounds": false, "kind": GameTypes.CellKind.WALL, "kind_name": "wall",
		"description": "", "operator": {}, "source": {}, "collector": {},
		"particles": [], "particle_count": 0, "predicted_visits": 0,
	}
	if session == null or not session.grid.in_bounds(pos):
		return info
	_ensure_preview()
	var kind: int = session.grid.cell_kind(pos)
	info["in_bounds"] = true
	info["kind"] = kind
	info["kind_name"] = KIND_NAMES[clampi(kind, 0, KIND_NAMES.size() - 1)]
	var cell: GridCell = _cells.get(pos)
	if cell != null:
		info["description"] = cell.accessibility_name
	var op: OperatorBase = session.get_operator(pos)
	if op != null:
		info["operator"] = {
			"type": op.type, "name": op.get_display_name(), "symbol": op.get_symbol(),
			"dir": op.dir, "dir_name": GameTypes.dir_name(op.dir),
		}
	var source: LevelData.SourceDef = session.grid.source_at(pos)
	if source != null:
		info["source"] = {
			"index": source.index, "type": source.type, "dir": source.dir, "density": source.density,
			"next_count": source.count_for_turn(session.turn_index),
		}
	var collector: LevelData.CollectorDef = session.grid.collector_at(pos)
	if collector != null:
		info["collector"] = {
			"index": collector.index, "accepts": collector.accepts.duplicate(),
			"delivered": session.zone_delivered(collector.index), "required": collector.required,
			"waiting": session.zone_waiting(collector.index), "need": session.zone_need(collector.index),
		}
	var particles: Array = []
	for particle: Particle in _particle_layer.particles_in_cell(pos):
		particles.append({
			"id": particle.particle_id, "type": particle.type, "density": particle.density,
			"state": particle.state, "description": particle.describe(),
		})
	info["particles"] = particles
	info["particle_count"] = particles.size()
	var visits: int = _heat.get(pos, 0)
	info["predicted_visits"] = visits
	return info


## The grid cell under a global (viewport) position, or NO_CELL (-1, -1).
func cell_at_position(global_pos: Vector2) -> Vector2i:
	if _grid == null:
		return NO_CELL
	return _cell_at_local(_grid.get_global_transform().affine_inverse() * global_pos)


## Global (viewport) rectangle of a grid cell.
func get_cell_rect(pos: Vector2i) -> Rect2:
	var top_left: Vector2 = _grid.get_global_transform() * (Vector2(pos) * _cell_size)
	var scale_now: Vector2 = _grid.get_global_transform().get_scale()
	return Rect2(top_left, Vector2(_cell_size, _cell_size) * scale_now)


## Arms an operator type for placement (GameTypes.OpType), as a press on its
## tray button or 1-4 does. Anything outside 0-3 disarms. The armed type
## again: THE TRAY GIVES (INPUT), it stays in hand after a placement of it,
## after silent arming (GUIDE) and on a level with one type, else it goes
## back. A type with none left is refused and changes nothing.
func arm_operator(op_type: int) -> void:
	if not _can_edit():
		_log_refuse("select", _log_edit_block())
		return
	var known: bool = op_type >= 0 and op_type < GameTypes.OP_TYPE_COUNT
	if known and not session.ignore_stock and session.stock_remaining(op_type) <= 0:
		_write_line(_none_left_forms(op_type), _none_left_spoken(op_type), true)
		_announce(_none_left_spoken(op_type))
		_hud.operator_tray.set_armed(_armed)
		_log_refuse("select", &"unavailable" if session.grid.stock_total(op_type) <= 0 else &"no_stock")
		return
	var again: bool = known and op_type == _armed
	if not known or (again and not _armed_silent and not _armed_used and _only_type() != op_type):
		if _armed >= 0:
			_log_add("clear", {"how": "tray"})
		_armed = -1
		_refresh_selection()
		_set_plan_status()
		if op_type >= 0:
			_announce(I18n.t("Nothing armed."))
		return
	_armed = op_type
	_armed_silent = false
	_armed_used = false
	# The line answers this press: where the new piece goes.
	_selected = NO_CELL
	_refresh_selection()
	_set_plan_status()
	_announce(I18n.t("%s armed, facing %s. %d left.") % [
		GameTypes.op_name(op_type), GameTypes.dir_word(place_facing()), session.stock_remaining(op_type)])
	_log_add("select", {"op": GameTypes.op_type_key(op_type)})


## The armed operator type, or -1.
func get_armed_operator() -> int:
	return _armed


## The cell of the selected operator, or NO_CELL.
func get_selected_cell() -> Vector2i:
	return _selected


## GUIDE: the cell the guide glow lights, or NO_CELL while it shows none.
## Only on a guided level (LevelData.guide), while wave 1 is planned with
## no operator on the board and before this try's first placement.
func guide_cell() -> Vector2i:
	if _guide_target == NO_CELL or _guide_spent or level == null or not level.guide or session == null:
		return NO_CELL
	if session.is_finished or session.turn_index != 0 or session.phase != GameSession.PHASE_PLAN:
		return NO_CELL
	if session.grid.operator_count() > 0:
		return NO_CELL
	return _guide_target


## GUIDE: true while the WavePacer holds the countdown step's first
## countdown (WavePacer.HOLD_GUIDE, spec 15.36; first world Part A): on
## GameTypes.FIRST_COUNTDOWN_LEVEL with a countdown (the level has one and
## the player's timer setting is not Off: at Off there is none to hold),
## wave 1 is planned and no operator has been placed in this visit since the
## load or the last restart.
func guide_hold() -> bool:
	if not _guide_hold or level == null or session == null:
		return false
	if level_number != GameTypes.FIRST_COUNTDOWN_LEVEL or not level.has_auto_pulse() or _timer_off():
		return false
	return not session.is_finished and session.turn_index == 0


## The guide glow's level 0..1 (tests): it rises over StageLight.RISE_SECONDS
## and falls over FALL_SECONDS, before its breath.
func guide_glow_level() -> float:
	return _guide_level


## GUIDE: on a level that offers exactly one operator type, arms it as the
## tray would, but silently: no announcement, no status line, no action-log
## event (the caller writes the status line it would anyway). Also with none
## of it left (RUNNING OUT, first world Part C: on a one-type level the
## armed type is always that type, so the tap after a clear places it).
func _arm_silently() -> void:
	if session == null or session.is_finished or level == null:
		return
	var only: int = _only_type()
	if only < 0:
		return
	if _armed != only:
		_selected = NO_CELL
	_armed = only
	_armed_silent = true
	_refresh_selection()


## The one operator type the level offers (LevelData.stock_of(), a level fact:
## not what is left this wave), -1 on a level with several or none.
func _only_type() -> int:
	var only: int = -1
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if level.stock_of(op_type) > 0:
			if only >= 0:
				return -1
			only = op_type
	return only


## GUIDE: the first cell of the stored solution's wave-1 arrangement on a
## guided level, else NO_CELL.
func _find_guide_target() -> Vector2i:
	if level == null or not level.guide:
		return NO_CELL
	var arrangement: Array[Dictionary] = HintPlanner.target_arrangement(level, 0)
	if arrangement.is_empty():
		return NO_CELL
	return arrangement[0]["pos"]


# ----------------------------------------------------------------------------
# FOLLOW ME (header): the driver of the demo on levels 1-28
# ----------------------------------------------------------------------------

## FOLLOW ME: true while the demo is on for the wave being planned: the visit
## has it (levels 1-28, a try that was not won, no star), a wave is planned
## and the stored line can still win from it. False during a replay, once
## the level is over, on a wave fired off the stored line, and while the
## notes of the last try show their frames on the wave.
func follow_active() -> bool:
	if not _follow_on or not _follow_line_ok or session == null or level == null:
		return false
	if session.is_finished or _replaying or _ending or session.phase != GameSession.PHASE_PLAN:
		return false
	# NOTES ON THE BOARD: one set of frames at a time.
	return session.turn_index == _follow_turn and not _notes_on_wave()


## FOLLOW ME: true exactly while the animation plays. The WavePacer holds the
## clock for it (WavePacer.HOLD_FOLLOW); never under reduced motion, and
## never on a board whose frame loop has not run.
func follow_hold() -> bool:
	return _follow_time >= 0.0


## FOLLOW ME: the board is the stored wave exactly, so the next thing to do
## is Pulse (the status says "Now Pulse." and the HUD lifts Pulse's halo).
func follow_ready() -> bool:
	return follow_active() and _follow_marks.is_empty()


## READY, the one meaning (first world): the planned board's forecast wins
## (GameSession.would_win() of the path preview), on every level. Only the
## last wave can win, so the ready line, Pulse's and the Observers' halo
## light there for any winning layout, not only the stored one. False while
## nothing can be edited.
func board_ready() -> bool:
	if not _can_edit():
		return false
	_ensure_preview()
	return _board_ready


## READY: what the planned board would hold once the pulse is played
## (GameSession.fill_after() of the path preview), one entry per Observer;
## [] while nothing is planned.
func forecast() -> Array[Dictionary]:
	if not _can_edit():
		return []
	_ensure_preview()
	var copy: Array[Dictionary] = []
	copy.assign(_forecast)
	return copy


## FOLLOW ME's wave moment: the demo is on, the board is the stored wave and
## it is a wave before the last, so the next thing is to send it (the forecast
## cannot win there). The ready line's text and the halos, no more.
func follow_wave_moment() -> bool:
	return follow_ready() and session != null and session.turn_index + 1 < session.turns_total \
		and not board_ready()


## The ready cue (line and halos) is on: the forecast wins, follow-me's
## wave moment, or a hint says that this wave is ready.
func _ready_cue_on() -> bool:
	return board_ready() or follow_wave_moment() or (_hint_tier == HintPlanner.TIER_SOLVED and _can_edit())


## FOLLOW ME: the still marks on screen now (FollowPlan.marks(): what is
## left between the board and the stored wave). Empty before the wave's demo
## has started, while a hint shows, and when the demo is not active.
func follow_marks_now() -> Array[Dictionary]:
	var shown: Array[Dictionary] = []
	if _follow_shows():
		shown.assign(_follow_marks)
	return shown


## FOLLOW ME: the steps of the demo that started for the wave being planned
## (FollowPlan.steps()), empty before it starts and on a board that was
## resumed after it.
func follow_steps_now() -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	steps.assign(_follow_steps)
	return steps


## FOLLOW ME: the frame of the animation now (FollowPlan.pose_at()), {} while
## none plays.
func follow_pose() -> Dictionary:
	if _follow_time < 0.0:
		return {}
	return FollowPlan.pose_at(_follow_steps, _follow_time)


## FOLLOW ME: how the ghost is drawn now (LookLevel.follow_ghost(): glass,
## or the focus.ring outline in high contrast).
func follow_form() -> StringName:
	return LookLevel.follow_ghost(LookLevel.of_settings(ThemePalette.settings()))


## FOLLOW ME: whether the demo moves now (LookLevel.follow_motion(); the
## reduced motion setting itself, because high contrast wins in the level).
func _follow_motion() -> StringName:
	return LookLevel.follow_motion(LookLevel.of_settings(ThemePalette.settings()), _reduced())


## FOLLOW ME: this visit has the demo (TutorialPolicy.follow_on() with the
## save's finished tries, fails and stars and the level's cue: after a try
## not won on levels 1-28 (two on the first stretch), or the first visit of
## levels 1 and 11-13 and the teaching levels above the first stretch). Off
## on a board without SaveManager.
func _follow_wanted() -> bool:
	var saves: SaveScript = _saves()
	if saves == null or level == null:
		return false
	var n: int = level.number
	return TutorialPolicy.follow_on(n, saves.get_attempts(n), saves.get_fails(n), saves.get_stars(n), level.has_solution, level.has_cue())


## FOLLOW ME: this wave's demo has begun, and no hint shows.
func _follow_begun() -> bool:
	return follow_active() and not _follow_pending and _hint_tier == HintPlanner.TIER_NONE


## FOLLOW ME: the marks and the notes are on screen: the demo has begun and
## the board does not win as it stands. One that wins has the ready line,
## and a frame on a piece too many would point elsewhere.
func _follow_shows() -> bool:
	return _follow_begun() and not board_ready()


## FOLLOW ME: this wave's moves are about to play: the demo is due and waits
## for the wave banner and the quiet time, there is something to show, and it
## moves. The line says so from the wave's first moment: before, it said
## "Press Pulse to send this wave." for a second, and who did it sent the
## wave the demo was about to show.
func _follow_due() -> bool:
	return _follow_pending and follow_active() and not _follow_marks.is_empty() and not board_ready() and _follow_motion() == LookLevel.FOLLOW_PLAY


## FOLLOW ME: a wave's planning begins (a load, a new wave, a rewind): its
## stored arrangement, whether the stored line can still win (asked here,
## once, never per edit), and whether its demo is due.
func _follow_begin_wave() -> void:
	_follow_time = -1.0
	_follow_pending = false
	_follow_turn = -1
	_follow_line_ok = false
	_follow_target = []
	_follow_steps = []
	_follow_next_key = ""
	if _follow_on and session != null and level != null and not session.is_finished:
		var turn: int = session.turn_index
		var stored: Array = HintPlanner.target_arrangements(level, turn, turn)
		if not stored.is_empty():
			var target: Array[Dictionary] = stored[0]
			_follow_turn = turn
			_follow_target = target
			_follow_line_ok = _follow_line_wins(turn)
			_follow_pending = follow_active() and _follow_shown != turn
	_follow_refresh()


## FOLLOW ME: the stored line still wins from wave `turn`: always on wave 1;
## later when every fired wave was the stored one, or when playing the
## stored waves from here wins all the same.
func _follow_line_wins(turn: int) -> bool:
	if turn <= 0:
		return true
	if _history.size() == turn and FollowPlan.on_line(_history, HintPlanner.target_arrangements(level, 0, turn - 1)):
		return true
	return HintPlanner.line_wins(session, HintPlanner.target_arrangements(level, turn, session.turns_total - 1))


## FOLLOW ME: the frame loop. Starts the wave's demo when it is due and the
## board is free (it can be edited, no pointer is down, the wave banner is
## gone, no hint shows, the game has been quiet for FOLLOW_QUIET_SEC,
## neither the language popup nor the debug console is open), and moves the
## animation on, FOLLOW_MAX_FRAME_SEC a frame at most. An animation that
## loses the board (a dialog, the tutorial, a hint) ends there; one behind
## the language popup or the console stands still.
func _step_follow(delta: float) -> void:
	_follow_quiet_left = maxf(0.0, _follow_quiet_left - maxf(delta, 0.0))
	_step_follow_guide(delta)
	_step_follow_frame(delta)
	if _follow_time >= 0.0:
		if not follow_active() or not _can_edit() or _hint_tier != HintPlanner.TIER_NONE:
			_follow_cut()
			return
		if _follow_waits():
			return
		# A LONG FRAME (a hidden tab or a locked phone coming back) moves
		# the animation on by one frame's worth at most, as the clock.
		var open: int = _follow_open_cells().size()
		_follow_time += clampf(delta, 0.0, FOLLOW_MAX_FRAME_SEC)
		if _follow_time >= FollowPlan.duration(_follow_steps):
			_follow_time = -1.0
			_path_layer.queue_redraw()
			# THE CUE FIRST (_follow_start()): the guide line now.
			_follow_guide_return()
		elif _follow_open_cells().size() != open:
			# A ghost has come up: the path stops at it from now on.
			_path_layer.queue_redraw()
		_overlay.queue_redraw()
		return
	if not _follow_pending or not follow_active():
		return
	if not _can_edit() or _pointer_down or _dragging or _tray_drag >= 0 or _banner_left > 0.0 or _hint_tier != HintPlanner.TIER_NONE:
		return
	# RETRY: the line that says how the try missed is read first; an edit
	# takes the line away and lets the moves come.
	if _miss_shown and _miss_read_left > 0.0:
		_miss_read_left -= clampf(delta, 0.0, FOLLOW_MAX_FRAME_SEC)
		return
	if _follow_quiet_left > 0.0 or _follow_waits():
		return
	_follow_start()


## FOLLOW ME: something the board does not own holds the game (the HUD's
## language popup, the debug console; the WavePacer knows both): a due demo
## does not start behind it and a playing one stands still, so neither is
## played or announced unseen.
func _follow_waits() -> bool:
	if _pacer == null:
		return false
	var reason: StringName = _pacer.hold_reason()
	return reason == WavePacer.HOLD_LANGUAGE or reason == WavePacer.HOLD_CONSOLE


## FOLLOW ME: the game said something (GameEvents.announce, from any
## source, the demo's own line too): the quiet time starts again.
func _on_follow_announced(_text: String) -> void:
	_follow_quiet_left = FOLLOW_QUIET_SEC


## FOLLOW ME: the wave's demo starts: the steps from the board as it stands
## and the placement facing, the marks and the cells' notes, one
## announcement, and the animation where it may move.
func _follow_start() -> void:
	_follow_pending = false
	_follow_shown = _follow_turn
	_follow_steps = FollowPlan.steps(HintPlanner.arrangement_of(session), _follow_target, session)
	_follow_refresh()
	_update_all_cell_a11y()
	if _follow_marks.is_empty() or board_ready():
		return
	_announce(_follow_spoken())
	if not _follow_steps.is_empty() and _follow_motion() == LookLevel.FOLLOW_PLAY:
		_follow_time = 0.0
	_follow_cursor_to_start()
	# THE GUIDE LINE: the status line says the first step once the moves have
	# played ("Watch the moves, then make them." until then). THE
	# CUE FIRST: a level's "New: ..." cue (announced when it was written)
	# stays while the animation plays and gives way to the guide line when
	# it ends; with no animation (reduced motion) it stays
	# FOLLOW_GUIDE_BACK_SEC. A board action ends the cue sooner (and the
	# plan status it leaves is the guide line).
	if _cue_shown:
		_follow_guide_back = FOLLOW_GUIDE_BACK_SEC if _follow_time < 0.0 else -1.0
	elif not _upright_shown and _can_edit():
		_set_plan_status()


## FOLLOW ME: ends the animation; the still marks stay. It never ends the
## wait for a demo that has not started.
func _follow_cut() -> void:
	if _follow_time < 0.0:
		return
	_follow_time = -1.0
	# "Watch the moves" is over.
	if _plan_shown and _can_edit():
		_set_plan_status()
	if _overlay != null:
		_overlay.queue_redraw()
		_path_layer.queue_redraw()


## FOLLOW ME: the still marks of the board as it stands, the HUD's ready
## cue and a redraw.
func _follow_refresh() -> void:
	var marks: Array[Dictionary] = []
	if follow_active():
		marks = FollowPlan.marks(HintPlanner.arrangement_of(session), _follow_target, session)
	_follow_marks = marks
	if _hud != null:
		_show_pulse_state()
	if _overlay != null:
		_overlay.queue_redraw()
	# THE NOW FRAME: the lost marks keep off the frame's cell.
	if _path_layer != null:
		_path_layer.queue_redraw()


## FOLLOW ME: the cell of the demo's first step on a follow visit (a move's
## source cell), NO_CELL without one.
func _follow_first_cell() -> Vector2i:
	if not follow_active():
		return NO_CELL
	var steps: Array[Dictionary] = FollowPlan.steps(HintPlanner.arrangement_of(session), _follow_target, session)
	if steps.is_empty():
		return NO_CELL
	var cell: Vector2i = steps[0]["from"]
	return cell


## FOLLOW ME: what the demo's start says: "Follow me." and one whole
## sentence per step (a move that is then turned has two). Only the first
## step's names the remove key: the key acts on the framed piece, which is
## that step's (THE LINES STAY TRUE).
func _follow_spoken() -> String:
	var parts: PackedStringArray = PackedStringArray([I18n.t("Follow me.")])
	for step: Dictionary in _follow_steps:
		var kind: StringName = step["kind"]
		var pos: Vector2i = step["pos"]
		var from: Vector2i = step["from"]
		var dir: Vector2i = step["dir"]
		var op_name: String = GameTypes.op_name(int(step["type"]))
		if kind == FollowPlan.KIND_PLACE:
			parts.append(I18n.t("Place the %s on %s, facing %s.") % [op_name, _where(pos), GameTypes.dir_word(dir)])
		elif kind == FollowPlan.KIND_MOVE:
			parts.append(I18n.t("Take the %s from %s and place it on %s.") % [op_name, _where(from), _where(pos)])
			if int(step["taps"]) > 0:
				parts.append(I18n.t("Turn the %s on %s to face %s.") % [op_name, _where(pos), GameTypes.dir_word(dir)])
		elif kind == FollowPlan.KIND_REMOVE:
			parts.append(_follow_remove_sentence(op_name, pos, parts.size() == 1))
		else:
			parts.append(I18n.t("Turn the %s on %s to face %s.") % [op_name, _where(pos), GameTypes.dir_word(dir)])
	return " ".join(parts)


## FOLLOW ME: the spoken sentence of a removal step: the gesture (THE TAP
## CYCLE: tap it until it is gone) and, where the remove action has a key,
## that key (spoken texts keep it, spec 15.23; the written form is
## _follow_guide()'s). `with_key` false: the key would not act on that piece
## now (THE LINES STAY TRUE), so the sentence leaves it out.
func _follow_remove_sentence(op_name: String, pos: Vector2i, with_key: bool = true) -> String:
	if _key_remove.is_empty() or not with_key:
		return I18n.t("Remove the %s on %s: tap it until it is gone.") % [op_name, _where(pos)]
	return I18n.t("Remove the %s on %s: tap it until it is gone, or press %s.") % [op_name, _where(pos), _key_remove]


## FOLLOW ME, THE GUIDE LINE: the next step from the board as it stands
## (FollowPlan.steps()), {} when the marks do not show, the board is the
## stored wave or no step can be played.
func _follow_next_step() -> Dictionary:
	if not _follow_shows() or follow_ready() or session == null:
		return {}
	var now: Array = HintPlanner.arrangement_of(session)
	var key: String = "%d|%s" % [session.turn_index, str(now)]
	if key != _follow_next_key:
		_follow_next_key = key
		var steps: Array[Dictionary] = FollowPlan.steps(now, _follow_target, session)
		_follow_next_cache = {} if steps.is_empty() else steps[0]
	return _follow_next_cache


## FOLLOW ME, THE GUIDE LINE: the status line's sentence for the next step,
## "" without one. It says what a finger does (tap, drag; THE TAP CYCLE),
## names the
## operator as the tray shows it (Names.signed(): "Kin [+]", joined by NBSP)
## and says which ONE cell: the framed cell, THE NOW FRAME on the next
## step's cell (a move's source), follow_frame_cell(). "Framed", not
## "ringed": the Emitters and Observers are drawn as rings; the now frame is
## the one solid, lit rounded frame on the board (the later steps' marks are
## dim and dashed). `form` is FORM_WHOLE (with "Follow me:", and the rotate
## key of a turn that does not cross up while key hints show, spec 15.23, and
## while that key acts on the framed piece, THE LINES STAY TRUE),
## FORM_SHORT (no "Follow me:", no
## key) or FORM_TINY (the fewest words that still say where: "Tap the
## frame.", "Drag from the frame."; the frame says which
## cell and which operator). `written` false: the spoken form, "Follow me." and the step's
## whole sentence with the cell named and the key kept (while it acts on the
## framed piece).
func _follow_guide(written: bool = true, form: int = FORM_WHOLE) -> String:
	var step: Dictionary = _follow_next_step()
	if step.is_empty():
		return ""
	var kind: StringName = step["kind"]
	var pos: Vector2i = step["pos"]
	var from: Vector2i = step["from"]
	var dir: Vector2i = step["dir"]
	var op_type: int = int(step["type"])
	# THE LINES STAY TRUE: a key is named for the framed piece only while it
	# acts on that one: not from another piece the keys have walked to.
	var keys_act: bool = _edit_target() == from
	if not written:
		var op_name: String = GameTypes.op_name(op_type)
		var said: String = ""
		if kind == FollowPlan.KIND_PLACE:
			said = I18n.t("Place the %s on %s, facing %s.") % [op_name, _where(pos), GameTypes.dir_word(dir)]
		elif kind == FollowPlan.KIND_MOVE:
			said = I18n.t("Take the %s from %s and place it on %s.") % [op_name, _where(from), _where(pos)]
		elif kind == FollowPlan.KIND_REMOVE:
			said = _follow_remove_sentence(op_name, pos, keys_act)
		else:
			said = I18n.t("Turn the %s on %s to face %s.") % [op_name, _where(pos), GameTypes.dir_word(dir)] + " " + _tap_to_turn(_key_rotate if keys_act else "")
		return I18n.t("Follow me.") + " " + said
	# ONE WORD: the name and its sign never part at the end of a line
	# ("Kin" / "[+]." in Hebrew): a no-break space joins them in the written
	# line (JoinedWords holds to it on the web), and a left-to-right
	# isolate keeps "Kin [+]" in that order inside a Hebrew line (without it
	# the bidi algorithm draws "[+] Kin"). The spoken form is unchanged.
	var signed: String = signed_written(op_type)
	var facing: String = GameTypes.dir_word(dir)
	if kind == FollowPlan.KIND_PLACE:
		if placing_type_at(pos) != op_type:
			# The tray first (its tile shows the same sign). The tiny form
			# names only the tile, which is where this tap goes; once it is
			# armed the line names the framed cell ("Tap the framed cell."):
			# no form that keeps both fits one line on the smallest phones.
			if form == FORM_WHOLE:
				return I18n.t("Follow me: tap %s, then tap the framed cell.") % signed
			if form == FORM_SHORT:
				return I18n.t("Tap %s, then the framed cell.") % signed
			return I18n.t("Tap %s first.") % signed
		if form == FORM_WHOLE:
			return I18n.t("Follow me: tap the framed cell to place %s.") % signed
		if form == FORM_SHORT:
			return I18n.t("Tap the framed cell to place %s.") % signed
		return I18n.t("Tap the frame.")
	if kind == FollowPlan.KIND_MOVE:
		if form == FORM_TINY:
			return I18n.t("Drag from the frame.")
		if _says_arrow(from, pos):
			return (I18n.t("Follow me: drag the framed %s along its arrow.") if form == FORM_WHOLE else I18n.t("Drag the framed %s along its arrow.")) % signed
		return (I18n.t("Follow me: drag the framed %s to the dashed one.") if form == FORM_WHOLE else I18n.t("Drag the framed %s to the dashed one.")) % signed
	if kind == FollowPlan.KIND_REMOVE:
		# THE TAP CYCLE: taps until the cell is empty (the demo taps; the
		# hold is an untaught shortcut).
		if form == FORM_WHOLE:
			return I18n.t("Follow me: tap the framed %s until it is gone.") % signed
		if form == FORM_SHORT:
			return I18n.t("Tap the framed %s until it is gone.") % signed
		return I18n.t("Tap the frame.")
	if form == FORM_WHOLE:
		# A turn through up (FollowPlan.crosses_up()): the demo's taps clear
		# the cell and place it again on the way; R wraps from up to right
		# instead, another count, so the written line names the taps only
		# (the spoken line keeps the key, which reaches the facing too).
		var through_up: bool = FollowPlan.crosses_up(step["dir_from"], dir)
		var rotate_key: String = "" if through_up or not keys_act else _shown_key(_key_rotate)
		if rotate_key.is_empty():
			return I18n.t("Follow me: tap the framed %s until it faces %s.") % [signed, facing]
		return I18n.t("Follow me: tap the framed %s or press %s until it faces %s.") % [signed, rotate_key, facing]
	if form == FORM_SHORT:
		return I18n.t("Tap the framed %s until it faces %s.") % [signed, facing]
	return I18n.t("Tap the frame.")


## FOLLOW ME, THE GUIDE LINE, ONE WORD: an operator's name and sign as the
## written guide line has them (Names.signed() joined by NBSP inside a
## left-to-right isolate). Pure.
static func signed_written(op_type: int) -> String:
	return PlanLines.signed_written(op_type)


## FOLLOW ME, THE GUIDE LINE: the cell the guide line calls "the framed
## cell": the next step's cell (a move's source), NO_CELL without a step.
func follow_guide_cell() -> Vector2i:
	var step: Dictionary = _follow_next_step()
	if step.is_empty():
		return NO_CELL
	var cell: Vector2i = step["from"]
	return cell


## FOLLOW ME, THE NOW FRAME: the cell the frame is drawn on: the guide
## line's cell (follow_guide_cell()) while the board can be edited and no
## animation plays; NO_CELL otherwise (no follow, a ready board, a
## replay). It does not depend on the focus: a tap on Pulse, the tray or the
## HUD leaves it where the next step is. While a hint shows it is the cell
## the hint's words call framed (VISUAL HINT; NO_CELL on its first press).
func follow_frame_cell() -> Vector2i:
	if not _can_edit() or _follow_time >= 0.0:
		return NO_CELL
	if hint_visible:
		return HintPlanner.framed_cell(_hint_plan, _hint_tier)
	return follow_guide_cell()


## TILE FIRST: the type whose tile the next tap goes to: the step on screen
## (the hint's from its second press, else follow me's) puts a piece on the
## framed cell that is not in hand. The tray frames that tile
## (OperatorTray's WANTED), and the words name it first. -1 for none.
func wanted_tile() -> int:
	var cell: Vector2i = follow_frame_cell()
	if cell == NO_CELL:
		return -1
	# "place" is the same word in both plans.
	var step: Dictionary = _step_on_screen()
	if StringName(step.get("kind", &"")) != FollowPlan.KIND_PLACE:
		return -1
	var type: int = int(step["type"])
	return type if placing_type_at(cell) != type and _in_stock(type) else -1


## The step the now frame stands for: the hint's while it frames a cell, else
## follow me's next one; {} for none.
func _step_on_screen() -> Dictionary:
	if follow_frame_cell() == NO_CELL:
		return {}
	return _hint_plan.get("top", {}) if hint_visible else _follow_next_step()


## FOLLOW ME, THE NOW FRAME: the frame's state now (FollowMarks.step_frame();
## for tests).
func follow_frame() -> Dictionary:
	return _follow_frame.duplicate()


## FOLLOW ME, THE NOW FRAME: moves the frame on by `delta`
## (FollowMarks.step_frame()) towards follow_frame_cell(), and redraws what
## it touches: the Overlay while it rises or glides, the path layer (whose
## lost marks keep off it) when its cell changes. The frame of the tile that
## comes first (wanted_tile()) moves with it.
func _step_follow_frame(delta: float) -> void:
	if _hud != null:
		_hud.operator_tray.set_wanted(wanted_tile())
		_hud.operator_tray.step_wanted(delta)
	var before: Dictionary = _follow_frame
	_follow_frame = FollowMarks.step_frame(before, follow_frame_cell(), delta, _reduced())
	if _follow_frame == before:
		return
	# The frame is drawn on the path layer (with the lost marks that keep off
	# it); the marks' edge on its cell hands over on the Overlay.
	if _path_layer != null:
		_path_layer.queue_redraw()
	if _overlay != null:
		_overlay.queue_redraw()


## FOLLOW ME: the demo starts: the keyboard cursor goes to its first step's
## cell (a move's source), and takes the focus there only when a cell of
## the board already has it (the frame is drawn whatever has the focus).
func _follow_cursor_to_start() -> void:
	var cell: Vector2i = follow_guide_cell()
	if cell == NO_CELL or not _cells.has(cell):
		return
	_cursor = cell
	_cursor_walked = false
	if _focused_cell() != NO_CELL:
		_focus_cursor()
	if _overlay != null:
		_overlay.queue_redraw()


## FOLLOW ME, THE GUIDE LINE: a status line of its own has stood for
## FOLLOW_GUIDE_BACK_SEC: the guide line comes back (not over the cue or the
## upright line, nor while the board cannot be edited).
func _step_follow_guide(delta: float) -> void:
	if _follow_guide_back < 0.0:
		return
	_follow_guide_back -= maxf(delta, 0.0)
	if _follow_guide_back > 0.0:
		return
	_follow_guide_back = -1.0
	_follow_guide_return()


## FOLLOW ME, THE GUIDE LINE: writes the guide line again (over a status
## line of its own, or over the level's cue once the demo has shown, THE CUE
## FIRST: the cue was announced when it was written, and stays in the
## guide line's place only while the demo shows); never over the upright line, nor while
## the board cannot be edited or there is no next step.
func _follow_guide_return() -> void:
	if _upright_shown or not _can_edit() or _follow_guide().is_empty():
		return
	if _cue_shown:
		_dismiss_cue()
		return
	_set_plan_status()


## FOLLOW ME: the sentence the mark on `pos` adds to the cell's description
## ("" without one, before the demo has started and while a hint shows).
func _follow_note(pos: Vector2i) -> String:
	if not _follow_shows():
		return ""
	# THE SWAP CELL: the operator on the cell goes first, then the wanted one
	# comes (FollowPlan's `waits`).
	for mark: Dictionary in _follow_marks:
		var at: Vector2i = mark["pos"]
		if at != pos or StringName(mark["state"]) != FollowPlan.STATE_EMPTY or int(mark.get("waits", -1)) < 0:
			continue
		var wanted: String = GameTypes.op_name(int(mark["type"]))
		var there: String = GameTypes.op_name(int(mark["waits"]))
		var wanted_dir: Vector2i = mark["dir"]
		for other: Dictionary in _follow_marks:
			var source: Vector2i = other["from"]
			var target: Vector2i = other["pos"]
			if StringName(other["state"]) == FollowPlan.STATE_EMPTY and source == pos and target != pos:
				return I18n.t("Follow me: this %s goes to %s first, then place the %s here, facing %s.") % [there, _where(target), wanted, GameTypes.dir_word(wanted_dir)]
		return I18n.t("Follow me: remove this %s first, then place the %s here, facing %s.") % [there, wanted, GameTypes.dir_word(wanted_dir)]
	for mark: Dictionary in _follow_marks:
		var state: StringName = mark["state"]
		var at: Vector2i = mark["pos"]
		var from: Vector2i = mark["from"]
		var dir: Vector2i = mark["dir"]
		var op_name: String = GameTypes.op_name(int(mark["type"]))
		if at == pos:
			if state == FollowPlan.STATE_EMPTY:
				return I18n.t("Follow me: place the %s here, facing %s.") % [op_name, GameTypes.dir_word(dir)]
			if state == FollowPlan.STATE_TURN:
				return I18n.t("Follow me: turn it to face %s.") % GameTypes.dir_word(dir)
			return I18n.t("Follow me: this %s is not needed.") % op_name
		if state == FollowPlan.STATE_EMPTY and from == pos:
			return I18n.t("Follow me: this %s goes to %s.") % [op_name, _where(at)]
	return ""


## AN EDIT on the status line and to screen readers. Written: what happened to
## the operator of `type` (`what`: PlanLines.PLACED, TURNED to `dir`, MOVED,
## REMOVED) in one short sentence, then the next act ("Kin placed. Tap it to
## turn. All set? Press Pulse."). `text` is the edit's full detail (row,
## column, facing, what is left): the announcement (_edit_spoken()) and the
## start of the line's spoken form. Where the line belongs to someone else it
## is the plan status: the ready line, follow me's guide line, a hint's.
func _say_edit(text: String, what: StringName, type: int, dir: Vector2i = GameTypes.DIR_RIGHT) -> void:
	if _ready_cue_on() or hint_visible or not _follow_guide().is_empty():
		_set_plan_status()
	else:
		_write_line(PlanLines.after(_plan_facts(), what, type, dir), text + " " + _plan_status(false))
		_plan_shown = true
	_announce(_edit_spoken(text))


## SPOKEN FORECAST (first world): the forecast and the ready state before an
## edit, kept for _edit_spoken() to compare with the board after it.
var _edit_before: Array[Dictionary] = []
var _edit_was_ready: bool = false
## What a shown hint says after the edit, while nobody has heard it yet
## (_recompute_hint()).
var _hint_news: String = ""


## Takes the snapshot _edit_spoken() compares with. Called by every edit
## right after _can_edit() passed, before the session changes.
func _edit_snapshot() -> void:
	_edit_before = forecast()
	_edit_was_ready = board_ready()


## The whole edit announcement as ONE text (the web's live region has no
## queue): the edit's own sentence, one forecast sentence per Observer whose
## forecast changed ("Observer: 2 of 2 after the pulse."; the tag form with
## more than one; over its need "...: one too many."), then, on the edit that
## makes the board ready, _ready_edit_sentence() ("Ready: tap the Observer,
## or press Enter on it."; "Ready: Pulse, or tap the Observer." where Pulse
## shows) in place of the ready line (never both); while it stays ready, and
## at follow me's wave moment, the ready line _ready_line() as before; last,
## while a hint shows, its next step when the edit changed it (_hint_news).
## The key is spoken, so it is kept on touch phones too.
func _edit_spoken(text: String) -> String:
	var parts: PackedStringArray = PackedStringArray([text])
	var before: Dictionary[int, Dictionary] = {}
	for entry: Dictionary in _edit_before:
		before[entry["zone_index"] as int] = entry
	var many: bool = session != null and session.grid.collectors.size() > 1
	for entry: Dictionary in forecast():
		var zone: int = entry["zone_index"] as int
		var old: Dictionary = before.get(zone, {})
		if not old.is_empty() and old["delivered_after"] == entry["delivered_after"] and old["need_after"] == entry["need_after"]:
			continue
		var who: String = Names.observer_tag(zone) if many else Names.OBSERVER
		parts.append(_forecast_sentence(entry, who))
	if board_ready() and not _edit_was_ready and (not _pulse_hidden() or not _key_accept.is_empty()):
		parts.append(_ready_edit_sentence(many))
	elif _ready_cue_on():
		parts.append(_ready_line(false))
	# The hint went on to its next step. That the wave can go is said once.
	if not _hint_news.is_empty():
		if _hint_tier != HintPlanner.TIER_SOLVED or not _ready_cue_on():
			parts.append(_hint_news)
		_hint_news = ""
	_edit_before = []
	_edit_was_ready = false
	return " ".join(parts)


## The sentence of the edit that makes the board ready (spoken, so its key
## stays on a touch phone too). It says WHERE Confirm goes, since Confirm on
## the piece just edited turns it (THE TAP CYCLE): "Ready: tap the Observer,
## or press Enter on it." ("Ready: tap an Observer, or press Enter on one."
## with more than one) where no Pulse shows (1-13); where Pulse shows, the
## ready line's pattern, "Ready: Pulse, or tap the Observer." (final review
## R3).
func _ready_edit_sentence(many: bool) -> String:
	if not _pulse_hidden():
		return (I18n.t("Ready: Pulse, or tap an %s.") if many else I18n.t("Ready: Pulse, or tap the %s.")) % Names.OBSERVER
	return (I18n.t("Ready: tap an %s, or press %s on one.") if many else I18n.t("Ready: tap the %s, or press %s on it.")) % [Names.OBSERVER, _key_accept]


## One Observer's forecast, spoken: "Observer: 2 of 3 after the pulse.", or
## over its need "Observer: 5 of 3 after the pulse: 2 too many." (the calm
## words of the miss line; "one too many" for one). `entry` is a forecast()
## entry, `who` the Observer's name or tag. The edit announcement and the
## Observer cell's description both say it.
func _forecast_sentence(entry: Dictionary, who: String) -> String:
	var after: int = entry["delivered_after"] as int
	var need: int = entry["need_after"] as int
	if after > need:
		var over: int = after - need
		var form: String = I18n.tn("%s: %d of %d after the pulse: one too many.", "%s: %d of %d after the pulse: %d too many.", over)
		return I18n.fill_over(form, [who, after, need], over)
	return I18n.t("%s: %d of %d after the pulse.") % [who, after, need]


## What the Observer of zone `zone` holds and needs after the planned pulse
## while that differs from now, else GridCell.NO_FORECAST (nothing planned
## too). Read from forecast() and the session, never from the cell, whose fed
## state is one frame behind an edit.
func _forecast_ahead(zone: int) -> Vector2i:
	if session == null or session.is_finished or zone < 0:
		return GridCell.NO_FORECAST
	for entry: Dictionary in forecast():
		if (entry["zone_index"] as int) != zone:
			continue
		var after: Vector2i = Vector2i(entry["delivered_after"] as int, entry["need_after"] as int)
		return GridCell.NO_FORECAST if after == Vector2i(session.zone_delivered(zone), session.zone_need(zone)) else after
	return GridCell.NO_FORECAST


## WHAT A CELL SAYS (ACCESSIBILITY): the name of a cell with no piece and no
## particle on it: what it is, for an Observer with the number its ring shows,
## then where it is. A ready Observer's ends with how to fire it (spoken, key
## kept).
func _cell_name(cell: GridCell) -> String:
	var kind: String = cell.tagged_kind(_forecast_ahead(cell.collector_index))
	if cell.kind == GameTypes.CellKind.COLLECTOR and board_ready() and not _key_accept.is_empty():
		return I18n.t("%s, %s. Ready: tap or press %s to pulse.") % [kind, cell.where(), _key_accept]
	return "%s, %s" % [kind, cell.where()]


## FOLLOW ME on the Overlay, first: the animation's frame while it plays,
## else the still marks. `ghost_cell` semantics as FollowMarks: where the
## board's own placement ghost stands on a target cell, the mark leaves its
## pill out.
func _draw_follow(layer: Control, editable: bool, focused: Vector2i) -> void:
	if not editable or not _follow_shows():
		return
	var form: StringName = follow_form()
	if _follow_time >= 0.0:
		FollowMarks.draw_pose(layer, FollowPlan.pose_at(_follow_steps, _follow_time), _follow_steps, _cell_size, form, NO_CELL, Vector2i.ZERO, Vector2.ZERO, _follow_marks, move_arrow_at)
		return
	if _follow_marks.is_empty():
		return
	FollowMarks.draw_still(layer, _follow_marks, _cell_size, form, _placement_ghost_cell(focused), place_facing(), _follow_frame, Vector2.ZERO, FollowPlan.STILL_ALPHA, move_arrow_at)


## THE MOVE ARROW (header) of a move from the cell `from` to the cell `to` on
## the board as it is drawn now: its tail and its tip, in the path layer's and
## the Overlay's coordinates; empty where neither side of its way is free. It
## stays where it is while that place is free.
func move_arrow_at(from: Vector2i, to: Vector2i) -> PackedVector2Array:
	if session == null or _grid_size.x <= 0 or _path_layer == null:
		return PackedVector2Array()
	var marks: Dictionary = _path_marks()
	var asked: Array = [from, to, _cell_size]
	if asked == _move_arrow_for and is_same(marks, _move_arrow_marks):
		return _move_arrow
	var keep: PackedVector2Array = _move_arrow if asked == _move_arrow_for else PackedVector2Array()
	var room: Rect2 = _lost_mark_room()
	var hud: Array[Rect2] = _hud_rects()
	var taken: Array[Rect2] = marks[&"crosses"].duplicate()
	for plate: Dictionary in marks[&"plates"] as Array[Dictionary]:
		taken.append(plate[&"rect"] as Rect2)
	for note: Dictionary in marks[&"notes"] as Array[Dictionary]:
		taken.append(note[&"rect"] as Rect2)
		taken.append_array(_tail_boxes(note[&"tail"] as PackedVector2Array))
	# The pieces and the ghosts it could touch, but the one that moves (the
	# frame round that is further out), and the cells with a sign or dashes.
	var way: Rect2i = Rect2i(from, Vector2i.ONE).merge(Rect2i(to, Vector2i.ONE)).grow(1)
	var pills: Dictionary[Vector2i, Vector2i] = {}
	for pos: Vector2i in _op_views:
		if pos != from and way.has_point(pos) and session.grid.has_operator(pos):
			pills[pos] = session.grid.get_operator(pos).dir
	var signs: Dictionary[Vector2i, bool] = {}
	for mark: Dictionary in _follow_marks if _follow_shows() else [] as Array[Dictionary]:
		var pos: Vector2i = mark["pos"]
		if pos == from or pos == to or FollowMarks.mark_parts(mark).is_empty():
			continue
		if StringName(mark["state"]) == FollowPlan.STATE_EMPTY:
			pills[pos] = mark["dir"]
		else:
			signs[pos] = true
	var free: Callable = func(box: Rect2) -> bool:
		for pos: Vector2i in pills:
			if not OperatorView.clear_of(_cell_size, pills[pos], Rect2(box.position - Vector2(pos) * _cell_size, box.size)):
				return false
		return _mark_place_free(box, room, hud, taken, signs, false)
	var lines: Array[PackedVector2Array] = []
	for line: Dictionary in marks[&"lines"] as Array[Dictionary]:
		lines.append(line[&"ends"] as PackedVector2Array)
	var reach: float = BoardMarks.lit_frame_reach(_cell_size, FollowMarks.frame_width(LookLevel.GHOST_GLASS, 0.0, _cell_size))
	_move_arrow = BoardMarks.move_arrow(from, to, _cell_size, reach, free, lines, keep)
	_move_arrow_for = asked
	_move_arrow_marks = marks
	return _move_arrow


## THE MOVE ARROW: whether the words for a move from `from` to `to` may speak
## of its arrow (it is drawn), noted for _mind_move_words().
func _says_arrow(from: Vector2i, to: Vector2i) -> bool:
	var drawn: bool = not move_arrow_at(from, to).is_empty()
	_arrow_said = [from, to, drawn, [_preview_count, _cell_size]]
	return drawn


## THE MOVE ARROW: a new layout gave or took the arrow the line on screen
## speaks of: the line is written again. Words that lost it take it back only
## on another board or at another cell size, so a longer line that stands in
## the arrow's way can't write the two in turn.
func _mind_move_words() -> void:
	if _arrow_said.is_empty() or not _can_edit() or not (_plan_shown or hint_visible):
		return
	var drawn: bool = not move_arrow_at(_arrow_said[0], _arrow_said[1]).is_empty()
	if drawn != bool(_arrow_said[2]) and (not drawn or _arrow_said[3] != [_preview_count, _cell_size]):
		_set_plan_status.call_deferred()


## The cell where _draw_overlay() draws the placement ghost's pill now
## (under the pointer, else under the keyboard cursor), NO_CELL when it
## draws none. Only asked while the board can be edited.
func _placement_ghost_cell(focused: Vector2i) -> Vector2i:
	return _placement_ghost(focused).get("cell", NO_CELL)


## The placement ghost _draw_overlay() draws now, {} for none:
## {"cell": Vector2i, "type": int}, the pill of what a tap there places
## (placing_type_at()), facing place_facing(), under the pointer, else under
## the keyboard cursor (`focused`). None while a tap places nothing, a drag
## or the follow-me animation runs, on the now frame's cell and every cell a
## hint marks (the guide's or the hint's own ghost stands there), and
## wherever the piece cannot go: on an operator, a Barrier, an Emitter or an
## Observer (until the phone audit these got a red edge under the pointer, so
## a finger that tapped the Observer to pulse saw it turn red), and (RUNNING
## OUT) while none of the type is left. The one red is a refused tap's edge
## (GridCell.refused()).
func _placement_ghost(focused: Vector2i) -> Dictionary:
	if _dragging or _tray_drag >= 0 or _follow_time >= 0.0:
		return {}
	var cell: Vector2i = _hover if _hover != NO_CELL else _cursor_ghost_cell(focused)
	if cell == NO_CELL or cell == follow_frame_cell():
		return {}
	# VISUAL HINT: the hint's own ghost stands there.
	if HintPlanner.marked_cells(_hint_plan, _hint_tier).has(cell):
		return {}
	var type: int = placing_type_at(cell)
	if not _in_stock(type) or not session.can_place(type, cell):
		return {}
	return {"cell": cell, "type": type}


## The placement ghost drawn now (tests; _placement_ghost() with the
## focused cell), {} while the board cannot be edited.
func placement_ghost_now() -> Dictionary:
	if not _can_edit():
		return {}
	return _placement_ghost(_focused_cell())


## What a tap or Confirm on the empty cell `pos` places (GameTypes.OpType):
## the piece THE TAP CYCLE just took from it, else the type in hand; -1 for
## none. It may be used up (_in_stock()).
func placing_type_at(pos: Vector2i) -> int:
	if _cycle_type < 0 or pos != _cycle_cell or _step_wants_hand(pos):
		return _armed
	return _cycle_type


## IT GOES ON, the exception: `pos` is the framed cell, and the step on
## screen (the hint's, else follow me's next one) puts the type in hand there.
func _step_wants_hand(pos: Vector2i) -> bool:
	if _armed < 0 or pos != follow_frame_cell():
		return false
	var step: Dictionary = _hint_plan.get("top", {}) if hint_visible else _follow_next_step()
	return int(step.get("type", -1)) == _armed


## THE TAP CYCLE GOES ON: the player did something else. What a tap puts into
## the framed cell is the piece in hand again, so the hint's line and follow
## me's are written again: they say whether a tile comes first.
func _end_cycle() -> void:
	if _cycle_type < 0:
		return
	var cell: Vector2i = _cycle_cell
	_cycle_cell = NO_CELL
	_cycle_type = -1
	if session != null and _cells.has(cell):
		_update_cell_a11y(cell)
	if _plan_shown and _can_edit() and (hint_visible or not _follow_guide().is_empty()):
		_set_plan_status()


## THE TAP CYCLE: the facing of every new placement, always right (first
## world, Part C: no remembered direction, and R never turns an armed type).
func place_facing() -> Vector2i:
	return Vector2i.RIGHT


## Places an operator on `pos` like a player would: with feedback, sounds and
## announcements. `op_type` -1 uses the armed type, `dir` ZERO place_facing().
## A refused placement raises the cell's refused edge and emits
## GameEvents.placement_rejected; its line says what to do instead
## (PlanLines.taken(); RUNNING OUT, none of the type left: "No Kin left. Tap
## a placed Kin until it is gone.", spoken with the remove key). The armed
## type stays armed when its stock is used up.
func place_operator_at(pos: Vector2i, op_type: int = -1, dir: Vector2i = Vector2i.ZERO) -> bool:
	if not _can_edit():
		_log_refuse("place", _log_edit_block(), pos)
		return false
	_edit_snapshot()
	var type: int = op_type if op_type >= 0 else _armed
	var facing: Vector2i = dir if dir != Vector2i.ZERO else place_facing()
	if type < 0:
		_log_refuse("place", &"nothing_selected", pos)
		return false
	if not session.place_operator(type, pos, facing):
		var code: StringName = session.placement_code(type, pos)
		_log_refuse("place", code, pos)
		if code == GameSession.GridManager.CODE_NO_STOCK:
			_reject(pos, _none_left_forms(type), _none_left_spoken(type))
		else:
			_reject(pos, _blocked_forms(pos))
		return false
	_selected = pos
	var left: int = session.stock_remaining(type)
	_refresh_selection()
	var view: OperatorView = _op_views.get(pos)
	if view != null:
		view.appear()
	var events: GameEventsScript = _events()
	if events != null:
		events.operator_placed.emit(type, pos)
	var text: String = I18n.t("%s placed on %s, facing %s. %d left.") % [
		GameTypes.op_name(type), _where(pos), GameTypes.dir_word(facing), maxi(0, left)]
	_say_edit(text, PlanLines.PLACED, type, facing)
	_log_add("place", {"op": GameTypes.op_type_key(type), "cell": ActionLog.cell(pos), "dir": GameTypes.DIRECTIONS.find(facing)})
	return true


## "Tap it to turn." ("Tap it or press R to turn." with `rotate_key`): the
## guide line's spoken form ends a turn step with it.
func _tap_to_turn(rotate_key: String) -> String:
	if rotate_key.is_empty():
		return I18n.t("Tap it to turn.")
	return I18n.t("Tap it or press %s to turn.") % rotate_key


## Rotates the operator on `pos` clockwise, like a player would; from up it
## wraps to right (R never clears: only THE TAP CYCLE does,
## _activate_cell()). `by_tap`: the turn is the tap cycle's, announced as
## "Kin facing down." (the piece under the finger or the cursor); R names
## the cell ("Kin on row 1, column 3 now faces down."), since it may act on
## a piece the cursor is not on (THE KEYS' PIECE: the framed one).
func rotate_operator_at(pos: Vector2i, by_tap: bool = false) -> bool:
	if not _can_edit():
		_log_refuse("rotate", _log_edit_block(), pos)
		return false
	_edit_snapshot()
	if not session.rotate_operator(pos):
		_log_refuse("rotate", &"no_operator", pos)
		return false
	var op: OperatorBase = session.get_operator(pos)
	_selected = pos
	_refresh_selection()
	var events: GameEventsScript = _events()
	if events != null:
		events.operator_rotated.emit(pos)
	var text: String = I18n.t("%s on %s now faces %s.") % [op.get_display_name(), _where(pos), GameTypes.dir_word(op.dir)]
	if by_tap:
		text = I18n.t("%s facing %s.") % [op.get_display_name(), GameTypes.dir_word(op.dir)]
	_say_edit(text, PlanLines.TURNED, op.type, op.dir)
	_log_add("rotate", {"cell": ActionLog.cell(pos), "dir": GameTypes.DIRECTIONS.find(op.dir)})
	return true


## Removes the operator on `pos` (back to stock), like a player would. `how`
## is the input path for the action log (ActionLog.REMOVE_HOWS; "" = a direct
## call, as from the debug console, which has none); "cycle" (THE TAP
## CYCLE's tap after up) is announced "Cell cleared.".
func remove_operator_at(pos: Vector2i, how: String = "") -> bool:
	if not _can_edit():
		_log_refuse("remove", _log_edit_block(), pos)
		return false
	_edit_snapshot()
	var op: OperatorBase = session.get_operator(pos)
	if op == null:
		_log_refuse("remove", &"no_operator", pos)
		return false
	var type: int = op.type
	if not session.remove_operator(pos):
		_log_refuse("remove", &"other", pos)
		return false
	if _selected == pos:
		_selected = NO_CELL
	if how == "cycle":
		_cycle_cell = pos
		_cycle_type = type
	else:
		# Before the line is written: it must not say "Tap again to place it."
		# of an older clear.
		_end_cycle()
	_refresh_selection()
	var events: GameEventsScript = _events()
	if events != null:
		events.operator_removed.emit(pos)
	var text: String = I18n.t("%s removed from %s. %d in stock.") % [
		GameTypes.op_name(type), _where(pos), maxi(0, session.stock_remaining(type))]
	if how == "cycle":
		text = I18n.t("Cell cleared.")
	_say_edit(text, PlanLines.REMOVED, type)
	_log_add("remove", {"cell": ActionLog.cell(pos)} if how.is_empty() else {"cell": ActionLog.cell(pos), "how": how})
	return true


## Moves the operator on `from` to the empty cell `to`, like a drag. A refused
## move flashes the target and emits GameEvents.placement_rejected.
func move_operator_to(from: Vector2i, to: Vector2i) -> bool:
	if not _can_edit():
		_log_refuse("move", _log_edit_block(), to)
		return false
	_edit_snapshot()
	var op: OperatorBase = session.get_operator(from)
	if op == null:
		_log_refuse("move", &"no_operator", to)
		return false
	var type: int = op.type
	if from == to:
		return true
	if not session.move_operator(from, to):
		_log_refuse("move", session.move_code(from, to), to)
		_reject(to, _blocked_forms(to))
		return false
	_selected = to
	_refresh_selection()
	var events: GameEventsScript = _events()
	if events != null:
		events.operator_placed.emit(type, to)
	var text: String = I18n.t("%s moved to %s.") % [GameTypes.op_name(type), _where(to)]
	_say_edit(text, PlanLines.MOVED, type)
	_log_add("move", {"op": GameTypes.op_type_key(type), "from": ActionLog.cell(from), "cell": ActionLog.cell(to)})
	return true


## One press of Hint: shows the visual hint for the turn being planned, one
## tier more of the hint already shown, or, after its last tier, puts it away
## (VISUAL HINT, PRESS BY PRESS). Returns the tier now shown
## (HintPlanner.TIER_*; TIER_NONE when there is no hint any more). Free: it
## only counts GameSession.hints_used, and the press that hides is not
## counted.
func show_hint() -> int:
	if level == null or session == null or session.is_finished or _replaying or _ending:
		return HintPlanner.TIER_NONE
	if _dialog_mode != DIALOG_NONE:
		return _hint_tier
	var turn: int = session.turn_index
	if _hint_turn != turn:
		_hint_turn = turn
		_hint_max_tier = HintPlanner.TIER_NONE
	var opening: bool = _hint_tier == HintPlanner.TIER_NONE
	if opening:
		_hint_plan = HintPlanner.plan(session)
	var tier: int = HintPlanner.next_tier(_hint_plan, _hint_tier)
	if tier == HintPlanner.TIER_NONE:
		if opening:
			_hint_plan = {}
			_set_status(I18n.t("No hint for this wave."))
			_announce(I18n.t("No hint for this wave."))
		elif hide_hint("player"):
			_announce(I18n.t("Hint hidden."))
		return tier
	session.note_hint_used()
	if tier != HintPlanner.TIER_SOLVED and tier != HintPlanner.TIER_LOST:
		_hint_max_tier = maxi(_hint_max_tier, tier)
	if opening or _hint_opened == HintPlanner.TIER_SOLVED:
		_hint_opened = tier
	_set_hint_tier(tier)
	if tier == HintPlanner.TIER_EXACT and Keycap.hints_shown():
		_cursor_to_hint()
	_announce(str(_hint_words()["spoken"]))
	_log_add("hint", {"tier": tier})
	return tier


## Hides the visual hint; the board's own line comes back. Returns true when
## one was shown. `by` says who hid it, for the action log: "player" (the
## press after the last one, Escape) or "auto" (the game: a pulse, a rewind,
## the tutorial, the end of the level).
func hide_hint(by: String = "auto") -> bool:
	if _hint_tier == HintPlanner.TIER_NONE:
		return false
	_hint_plan = {}
	_hint_opened = HintPlanner.TIER_NONE
	_set_hint_tier(HintPlanner.TIER_NONE)
	_log_add("hint_close", {"by": by})
	return true


## True while a visual hint is drawn on the board.
func is_hint_visible() -> bool:
	return hint_visible


## The hint shown, for tests and debug tools: {plan: HintPlanner.plan(),
## tier: int} ({} plan and TIER_NONE while hidden).
func get_hint() -> Dictionary:
	return {"plan": _hint_plan, "tier": _hint_tier}


## The overlay node that draws the hint (tests).
func get_hint_overlay() -> HintOverlay:
	return _hint


## True while the tutorial or the intro, hint or error panel is open.
func is_dialog_open() -> bool:
	return _dialog_mode != DIALOG_NONE


## Closes the tutorial or the intro / hint panel (not the "level could not be
## loaded" one).
func close_dialog() -> void:
	_close_dialog()


## What a new board needs to continue this playthrough: pass it as
## setup({"level_number": n, "resume": state}). Holds the operator layout of
## every resolved pulse plus the current layout; the simulation is
## deterministic, so replaying them restores score, chaos and progress.
## "tutorial_step" is the step of the open tutorial, -1 when it is closed
## (spec 15.25: a layout flip keeps it open). "cue" is true while the level's
## cue is on the status line (spec 15.30: a resumed board writes it again).
## "follow_shown" is the wave whose follow-me demo has started, -1 for none
## (FOLLOW ME: a resumed board shows its marks and does not play it again).
## "cursor" is the cell of the keyboard cursor, [x, y], and "cursor_walked"
## whether the keys had moved it there (THE KEYS' PIECE).
## "hint" (VISUAL HINT, only while one is on screen): {tier, opened}, the
## press it is at and the one it began with; how often the player asked is in
## "hint_mark".
## "miss" (RETRY, only after a miss in this visit): {text, count, zones,
## line, follow_on, idle}: the last miss's text and Observers, the visit's
## misses, whether the miss line is on the status line, the visit's demo
## and whether the new try is untouched.
func get_resume_state() -> Dictionary:
	if session == null:
		return {}
	var state: Dictionary = {"level_number": level_number, "turns": _history.duplicate(true), "current": _layout_snapshot()}
	if not _mistakes.is_empty():
		_add_mistakes_data(state)
		state["mistakes_shown"] = _show_mistakes
		state["mistakes_line"] = {"shown": _notes_line == NOTES_LINE_FRAMES, "said": _notes_said, "ahead": _notes_ahead_said}
	state["timing"] = _pacer.resume_data()
	# The hint state of every fired wave and of the wave being planned, so a
	# rewind after Settings still puts it back (spec 15.19).
	state["rewind_marks"] = _rewind_marks.duplicate(true)
	state["hint_mark"] = _hint_mark()
	if hint_visible:
		state["hint"] = {"tier": _hint_tier, "opened": _hint_opened}
	state["tutorial_step"] = _tutorial.step_index() if is_tutorial_open() and _tutorial != null else -1
	state["cue"] = _cue_shown
	state["goal_due"] = _goal_due or _goal_unread()
	state["cursor"] = [_cursor.x, _cursor.y]
	state["cursor_walked"] = _cursor_walked
	state["upright_said"] = _upright_said
	state["upright"] = _upright_shown
	state["guide_spent"] = _guide_spent
	# The raw hold, not guide_hold(): at the timer setting Off guide_hold() is
	# false, and a Settings visit that turns the timer on must still find the
	# first countdown held (final review F1).
	state["guide_hold"] = _guide_hold and session != null and not session.is_finished and session.turn_index == 0
	# FOLLOW ME: the wave whose demo has started (the new board shows its
	# marks, with no replay and no announcement).
	state["follow_shown"] = _follow_shown
	# RETRY: the misses of this visit, the last miss and its line, the
	# visit's demo (on or off as it was: a miss counts a fail, which must not
	# turn the demo on at a flip) and whether the new try is still untouched.
	if _misses > 0:
		state["miss"] = {
			"text": _miss_text(false),
			"count": _misses,
			"zones": _miss_zones.duplicate(true),
			"line": _miss_shown,
			"follow_on": _follow_on,
			"idle": _retry_idle,
			"read_left": _miss_read_left if _follow_pending else 0.0,
		}
	_log_save(state)
	return state


## Main's layout form (spec 15.25): true while a flip of the form must wait,
## because reopening the board now would cut something short: a turn being
## replayed, the end banner, a pointer press, hold or drag (mouse or finger),
## or a rewind hold (button or key). Main flips once it is false again
## (after a miss on a pieces level the banner ends in planning, RETRY, so
## the flip reopens the board with the pieces and the miss line).
func layout_flip_blocked() -> bool:
	if _replaying or _ending:
		return true
	if _pointer_down or _dragging or _touch_index >= 0 or _tray_drag >= 0:
		return true
	if _rewind_key_down:
		return true
	return _hud != null and _hud.rewind_control != null and _hud.rewind_control.is_holding()


# ----------------------------------------------------------------------------
# Rewind and stamina (spec 15.19)
# ----------------------------------------------------------------------------

## The rewind stamina this board uses (LevelManager.rewind_stamina; its own
## when there is no LevelManager).
func get_stamina() -> RewindStamina:
	return _stamina


## Rewinds done in this attempt of the level.
func get_rewinds_used() -> int:
	return _stamina.rewinds_used if _stamina != null else 0


## Why a rewind is not possible right now: RewindStamina.REASON_NONE when it
## is, else REASON_NOT_PLANNING (replay, end, a dialog, no level),
## REASON_FIRST_WAVE or REASON_NO_STAMINA. `to_first` = back to wave 1.
func rewind_refusal(to_first: bool = false) -> StringName:
	if _stamina == null or session == null:
		return RewindStamina.REASON_NOT_PLANNING
	return _stamina.refusal(to_first, session.turn_index, _rewind_planning())


## What rewind(to_first) costs now: RewindStamina.cost() for the wave being
## planned (on wave 2, "to wave 1" is one wave back and costs the same).
func rewind_cost(to_first: bool = false) -> int:
	return RewindStamina.cost(to_first, session.turn_index if session != null else -1)


## True when rewind(to_first) would work now.
func can_rewind(to_first: bool = false) -> bool:
	return rewind_refusal(to_first) == RewindStamina.REASON_NONE


## Goes back to the planning of the previous wave, or of wave 1 with
## `to_first`, with the operators as they were when that wave was fired, and
## pays for it with stamina (see REWIND AND STAMINA in the header). Returns
## false, changes nothing and says why (status line and screen reader) when
## it is refused.
func rewind(to_first: bool = false) -> bool:
	var reason: StringName = rewind_refusal(to_first)
	if reason != RewindStamina.REASON_NONE:
		_say_rewind_refused(reason, to_first)
		_log_rewind_refused(reason)
		return false
	var target: int = 0 if to_first else session.turn_index - 1
	var fresh: GameSession = _rebuild_session(target)
	if fresh == null:
		_write_line(PackedStringArray([I18n.t("Rewind did not work: the earlier waves could not be played again. Nothing was changed."),
			I18n.t("Rewind did not work. Nothing was changed."), I18n.t("Rewind did not work. Nothing was changed.")]), "", true)
		_announce(I18n.t("Rewind did not work. Nothing was changed."))
		_log_rewind_refused(&"other")
		return false
	if not _stamina.spend(to_first, session.turn_index):
		_log_rewind_refused(&"other")
		return false
	var mark: Dictionary = _rewind_marks[target]
	fresh.hints_used = int(mark.get("hints_used", 0))

	# The old session, and with it everything the undone waves earned, goes.
	_cancel_pointer()
	hide_hint()
	_release_session()
	session = fresh
	session.operators_changed.connect(_on_operators_changed)
	var events: GameEventsScript = _events()
	if events != null:
		events.current_session = session
	_history.resize(target)
	_rewind_marks.resize(target)
	_hint_turn = int(mark.get("hint_turn", -1))
	_hint_max_tier = int(mark.get("hint_max_tier", HintPlanner.TIER_NONE))
	_stamina_note = ""
	_shown_points = 0
	_shown_multiplier = 1
	_shown_delivered = _delivered_now()
	_shown_waiting = _waiting_now()
	_banner_left = 0.0
	_banner_holder.visible = false
	# A perfect wave's light left by a skip fades out; it is never cut in one
	# frame (at once only under reduced motion and in high contrast, where it
	# has no fill).
	_crystal.fade_out()
	_particle_layer.clear(true)
	if _selected != NO_CELL and session.get_operator(_selected) == null:
		_selected = NO_CELL

	# A lit operator fades out, never cut; the views stay (same cells) and
	# only those the new session no longer has are freed by the sync. A wave
	# still crossing the board falls the same way.
	for pos: Vector2i in _op_views:
		_op_views[pos].fade_light()
	_light_plan = null
	_wave_layer.fade_out()
	# Every view from the new session.
	_sync_operator_views(false)
	_refresh_hud()
	_pacer.rewound(session)
	_log_rewound(target)
	# GUIDE: the glow does not come back (wave 1's operators return too).
	_arm_silently()
	# FOLLOW ME: the demo of the wave gone back to plays again.
	_follow_shown = -1
	_follow_begin_wave()
	_refresh_selection()
	_mark_preview_dirty()
	_update_all_cell_a11y()
	accessibility_description = _board_description()
	_path_layer.queue_redraw()
	_overlay.queue_redraw()
	_refresh_rewind(true)
	var text: String = I18n.t("Rewound to wave %d of %d. %s") % [session.turn_index + 1, session.turns_total, _stamina.spoken()]
	if _try_is_lost():
		text += " " + dead_end_words(_way_back(), true)
	var ready: PackedStringArray = _plan_forms() if follow_wave_moment() else PackedStringArray()
	_write_line(PlanLines.rewound(_plan_facts(), session.turn_index + 1, session.turns_total, ready), text)
	_announce(text)
	_pacer.say_start()
	if events != null:
		events.wave_rewound.emit(target, to_first)
	_play_rewind_effect()
	if is_inside_tree() and get_viewport().gui_get_focus_owner() == null:
		_focus_cursor()
	return true


## The rewind effect layer (tests).
func get_rewind_effect() -> RewindEffect:
	return _rewind_fx


## The mistake markers that apply to `turn` (1-based; -1 = the turn being
## planned): its own and the whole-level ones. Empty while they are hidden,
## during a replay and once the level is over.
func get_mistake_markers(turn: int = -1) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if not _show_mistakes or session == null or session.is_finished or _replaying or _ending:
		return found
	var wanted: int = turn if turn > 0 else session.turn_index + 1
	for marker: Dictionary in _mistakes:
		var marker_turn: int = marker.get("turn", 0)
		if marker_turn == 0 or marker_turn == wanted:
			found.append(marker)
	return found


## True when the board has markers and shows them.
func mistakes_shown() -> bool:
	return _show_mistakes and not _mistakes.is_empty()


## A safe copy of mistake markers from navigate params: only Dictionaries
## with at least one in-range-looking cell ([x, y] or Vector2i) are kept.
static func clean_mistakes(value: Variant) -> Array[Dictionary]:
	var clean: Array[Dictionary] = []
	if not (value is Array):
		return clean
	var entries: Array = value
	for entry: Variant in entries:
		if not (entry is Dictionary):
			continue
		var marker: Dictionary = entry
		var cells: Array[Vector2i] = []
		var raw_cells: Variant = marker.get("cells", [])
		if raw_cells is Array:
			var cell_list: Array = raw_cells
			for raw: Variant in cell_list:
				var pos: Vector2i = NO_CELL
				if raw is Vector2i:
					pos = raw
				elif raw is Array and (raw as Array).size() >= 2:
					var pair: Array = raw
					if (pair[0] is int or pair[0] is float) and (pair[1] is int or pair[1] is float):
						pos = Vector2i(int(pair[0]), int(pair[1]))
				if pos.x >= 0 and pos.y >= 0 and not cells.has(pos):
					cells.append(pos)
		if cells.is_empty():
			continue
		var turn: Variant = marker.get("turn", 0)
		var text: String = str(marker.get("text", ""))
		var title: String = str(marker.get("title", text))
		clean.append({
			"turn": maxi(0, int(turn)) if (turn is int or turn is float) else 0,
			"cells": cells,
			"kind": str(marker.get("kind", "")),
			"title": title,
			"brief": str(marker.get("brief", title)),
			"text": text,
			"read": marker.get("read", false) == true,
		})
	return clean


# ----------------------------------------------------------------------------
# Building
# ----------------------------------------------------------------------------

func _build_ui() -> void:
	_warm_light_textures()
	_backdrop = EntropyBackdrop.new()  # first child: drawn behind everything
	add_child(_backdrop)

	_grid = GridContainer.new()
	_grid.name = "GridContainer"
	_grid.mouse_filter = Control.MOUSE_FILTER_STOP
	_grid.add_theme_constant_override(&"h_separation", 0)
	_grid.add_theme_constant_override(&"v_separation", 0)
	_grid.gui_input.connect(_on_grid_gui_input)
	_grid.mouse_exited.connect(_on_grid_mouse_exited)
	# Every cell's ground and glass in one draw command, under the cells.
	_grid.draw.connect(_draw_grid_glass)
	add_child(_grid)
	# On the glass and under every cell's Emitter or Observer (F7). Internal,
	# and no Control: the grid does not lay it out or count it as a cell.
	_crystal = CrystalField.new()
	_crystal.name = "CrystalLayer"
	_grid.add_child(_crystal, false, Node.INTERNAL_MODE_FRONT)

	_path_layer = _make_layer("PathLayer")
	_path_layer.draw.connect(_draw_paths)
	_wave_layer = WaveLayer.new()  # over the paths, under the pills
	add_child(_wave_layer)
	_operator_layer = _make_layer("OperatorLayer")
	_particle_layer = ParticleSpawner.new()
	_particle_layer.name = "ParticleLayer"
	_particle_layer.sign_lit = _sign_lit
	add_child(_particle_layer)

	_rewind_fx = RewindEffect.new()  # over the particles, under the cursor
	add_child(_rewind_fx)
	_film = FilmLayer.new()  # over the board's layers, under the cursor and HUD
	add_child(_film)

	_overlay = _make_layer("Overlay")
	_overlay.draw.connect(_draw_overlay)
	_cursor_halo = Node2D.new()
	_cursor_halo.name = "CursorHalo"
	_cursor_halo.material = LightTextures.additive_material()
	_cursor_halo.show_behind_parent = true  # under the ring, over the operators
	_cursor_halo.visible = false
	_cursor_halo.draw.connect(_draw_cursor_halo)
	_overlay.add_child(_cursor_halo)
	_guide_glow = Node2D.new()
	_guide_glow.name = "GuideGlow"
	_guide_glow.material = LightTextures.additive_material()
	_guide_glow.show_behind_parent = true  # like CursorHalo: under the ring
	_guide_glow.visible = false
	_guide_glow.draw.connect(_draw_guide_glow)
	_overlay.add_child(_guide_glow)
	_build_hint()  # drawn under the cursor, over the operators (spec 15.17)

	_hud = HUD_SCENE.instantiate() as Hud
	_hud.name = "HUD"
	add_child(_hud)
	_hud.pulse_pressed.connect(_on_pulse_pressed)
	_hud.hint_pressed.connect(_on_hint_pressed)
	_hud.tutorial_pressed.connect(_on_tutorial_button_pressed)
	_hud.restart_pressed.connect(_on_restart_pressed)
	_hud.menu_pressed.connect(_on_menu_pressed)
	_hud.settings_pressed.connect(_on_settings_pressed)
	_hud.operator_chosen.connect(_on_operator_chosen)
	_hud.pulse_word_changed.connect(_on_pulse_word_changed)
	_hud.mistakes_toggled.connect(_on_mistakes_toggled)
	_hud.board_area_changed.connect(_layout)
	_hud.focus_order_changed.connect(_on_hud_focus_order_changed)
	_hud.operator_tray.drag_moved.connect(_on_tray_drag_moved)
	_hud.operator_tray.drag_ended.connect(_on_tray_drag_ended)
	_hud.rewind_control.rewind_requested.connect(_on_rewind_requested)
	_hud.rewind_control.refused.connect(_on_rewind_refused)
	_wire_focus_sounds(_hud)
	JoinedWords.attach(_hud.help_label())  # "Kin [+]" on one line, on the web too
	_pacer = WavePacer.new()
	_pacer.name = "WavePacer"
	add_child(_pacer)
	_pacer.attach(self, _hud.wave_indicator, _hud.pulse_face)

	_banner_holder = CenterContainer.new()
	_banner_holder.name = "Banner"
	_banner_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_holder.visible = false
	add_child(_banner_holder)
	_banner = PanelContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	_banner.add_theme_stylebox_override(&"panel", UiStyle.panel_box(&"note"))
	_banner_holder.add_child(_banner)
	_banner_label = ThemePalette.make_label("", 20)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_label)

	_flash = ColorRect.new()
	_flash.name = "Flash"
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(0.0, 0.0, 0.0, 0.0)
	_flash.visible = false
	add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_label = ThemePalette.make_label("", 60)
	_flash_label.name = "FlashLabel"
	_flash_label.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	_flash_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flash_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_flash_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_flash.add_child(_flash_label)

	_dialog = Control.new()
	_dialog.name = "Dialog"
	_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialog.visible = false
	add_child(_dialog)
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.gui_input.connect(_on_dialog_gui_input)
	var dim: ColorRect = ColorRect.new()
	dim.name = "Dim"
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.color = Color(UiStyle.color(&"bg.base"), 0.72)
	_dialog.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center: CenterContainer = CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialog.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog_panel = PanelContainer.new()
	_dialog_panel.name = "Panel"
	# Text panels follow the language (the board itself is pinned LTR).
	_dialog_panel.layout_direction = Control.LAYOUT_DIRECTION_APPLICATION_LOCALE
	ThemePalette.style_panel(_dialog_panel)
	center.add_child(_dialog_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	_dialog_panel.add_child(column)
	_dialog_title = ThemePalette.make_label("", 26, ThemePalette.accent())
	_dialog_title.name = "Title"
	_dialog_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_dialog_title)
	_dialog_text = ThemePalette.make_label("", 18)
	_dialog_text.name = "Text"
	_dialog_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_text.visible = false
	column.add_child(_dialog_text)
	_dialog_caps = Keycap.make_rich_label(18)
	_dialog_caps.name = "TextCaps"
	column.add_child(_dialog_caps)
	_dialog_button = ThemePalette.make_button(I18n.t("OK"), "", "", 20, ThemePalette.good())
	_dialog_button.name = "Button"
	_dialog_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dialog_button.custom_minimum_size = Vector2(180.0, 52.0)
	_dialog_button.pressed.connect(_on_dialog_button_pressed)
	# Keep keyboard focus inside the panel while it is open.
	var own_path: NodePath = NodePath(".")
	_dialog_button.focus_next = own_path
	_dialog_button.focus_previous = own_path
	_dialog_button.focus_neighbor_left = own_path
	_dialog_button.focus_neighbor_right = own_path
	_dialog_button.focus_neighbor_top = own_path
	_dialog_button.focus_neighbor_bottom = own_path
	column.add_child(_dialog_button)
	# Only on the Hint panel of a level that has a tutorial (_show_dialog()).
	_dialog_tutorial_button = ThemePalette.make_button(
		I18n.t("Show tutorial"), I18n.t("Show the tutorial again"), I18n.t("Opens the animated tutorial of this level."), 16)
	_dialog_tutorial_button.name = "TutorialButton"
	_dialog_tutorial_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dialog_tutorial_button.visible = false
	_dialog_tutorial_button.pressed.connect(_on_dialog_tutorial_pressed)
	_dialog_tutorial_button.focus_neighbor_left = own_path
	_dialog_tutorial_button.focus_neighbor_right = own_path
	_dialog_tutorial_button.focus_neighbor_bottom = own_path
	column.add_child(_dialog_tutorial_button)

	_tutorial = TutorialPlayer.new()
	_tutorial.name = "Tutorial"
	add_child(_tutorial)
	_tutorial.closed.connect(_on_tutorial_closed)
	# Every way it opens or closes: the HUD's key line is not drawn meanwhile.
	_tutorial.visibility_changed.connect(func() -> void: _hud.set_lesson_open(_tutorial.is_open()))


func _make_layer(layer_name: String) -> Control:
	var layer: Control = Control.new()
	layer.name = layer_name
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.focus_mode = Control.FOCUS_NONE
	add_child(layer)
	return layer


func _wire_focus_sounds(root: Node) -> void:
	if root is Control:
		var control: Control = root
		if control.focus_mode != Control.FOCUS_NONE:
			control.focus_entered.connect(_on_hud_focus_entered)
	for child: Node in root.get_children():
		_wire_focus_sounds(child)


func _clear_grid() -> void:
	for pos: Vector2i in _cells:
		var cell: GridCell = _cells[pos]
		_grid.remove_child(cell)
		cell.queue_free()
	_cells.clear()
	for pos: Vector2i in _op_views:
		var view: OperatorView = _op_views[pos]
		_operator_layer.remove_child(view)
		view.queue_free()
	_op_views.clear()
	_particle_layer.clear(true)
	_particle_cells.clear()
	_path_segments.clear()
	_path_ends.clear()
	_heat.clear()
	_grid_size = Vector2i.ZERO
	_grid.queue_redraw()
	_stage_dirty = true
	_path_layer.queue_redraw()
	_overlay.queue_redraw()


## Makes the light textures now, so the first pulse does not wait for
## them: the halo always (it is cheap), the four auras (about 140 ms of
## pixel loop together, once per launch) only at the Light level, where
## they are drawn. Called when the board is built and when GraphicsGuard
## switches to Light; at Full no aura texture is made.
func _warm_light_textures() -> void:
	LightTextures.halo()
	if LookLevel.of_settings(ThemePalette.settings()) != LookLevel.LIGHT:
		return
	for op_type: int in [GameTypes.OpType.ADDER, GameTypes.OpType.SUBTRACTOR,
			GameTypes.OpType.MULTIPLIER, GameTypes.OpType.DIVIDER]:
		LightTextures.aura(op_type)


func _build_grid() -> void:
	_grid.columns = maxi(1, _grid_size.x)
	var many_sources: bool = session.grid.sources.size() > 1
	var many_collectors: bool = session.grid.collectors.size() > 1
	var asked: Array[int] = []
	for collector: LevelData.CollectorDef in session.grid.collectors:
		asked.append(collector.required)
	var names_needed: bool = GridCell.names_needed(asked)
	for y: int in _grid_size.y:
		for x: int in _grid_size.x:
			var pos: Vector2i = Vector2i(x, y)
			var cell: GridCell = GRID_CELL_SCENE.instantiate() as GridCell
			cell.configure(pos)
			cell.wireframe = _wireframe
			cell.glass_by_grid = true
			# OBSERVER FORECAST (header): the board's Observers show theirs.
			cell.forecast_shown = true
			match session.grid.cell_kind(pos):
				GameTypes.CellKind.WALL:
					cell.set_wall()
				GameTypes.CellKind.SOURCE:
					var source: LevelData.SourceDef = session.grid.source_at(pos)
					cell.set_source(source.index, source.type, source.dir, source.density)
					cell.show_index = many_sources
					cell.only_wave = session.turns_total == 1
				GameTypes.CellKind.COLLECTOR:
					var collector: LevelData.CollectorDef = session.grid.collector_at(pos)
					cell.set_collector(collector.index, collector.accepts, collector.required)
					# A resumed session's marks show at once (spec 15.29).
					cell.set_need(session.zone_need(collector.index), session.zone_waiting(collector.index), true)
					cell.show_index = many_collectors
					cell.draw_index = names_needed
			cell.custom_minimum_size = Vector2(_cell_size, _cell_size)
			cell.activated.connect(_on_cell_activated)
			cell.focus_entered.connect(_on_cell_focus_entered.bind(pos))
			cell.focus_exited.connect(_on_cell_focus_exited)
			_grid.add_child(cell)
			_cells[pos] = cell
	_grid.queue_redraw()
	# Arrow keys walk the grid and stay inside it; Tab leaves it (forward to
	# the first stop after the board, backward to the last before it).
	var first: Control = _hud.first_focus()
	var info_last: Control = _hud.info_last_focus()
	for pos: Vector2i in _cells:
		var cell: GridCell = _cells[pos]
		cell.focus_neighbor_left = _neighbor_path(cell, pos + GameTypes.DIR_LEFT)
		cell.focus_neighbor_right = _neighbor_path(cell, pos + GameTypes.DIR_RIGHT)
		cell.focus_neighbor_top = _neighbor_path(cell, pos + GameTypes.DIR_UP)
		cell.focus_neighbor_bottom = _neighbor_path(cell, pos + GameTypes.DIR_DOWN)
		if first != null:
			cell.focus_next = cell.get_path_to(first)
		if info_last != null:
			cell.focus_previous = cell.get_path_to(info_last)


## The GridContainer's own drawing: every cell's ground and glass (or
## Barrier) in one command (GridGlass), under the cells. Built again only
## when GridGlass.key() changes; nothing in wireframe, where each cell
## draws its own outline.
func _draw_grid_glass() -> void:
	_glass_stats["redraws"] = int(_glass_stats["redraws"]) + 1
	if _wireframe or _cells.is_empty():
		return
	var walls: Dictionary = {}
	for pos: Vector2i in _cells:
		if (_cells[pos] as GridCell).kind == GameTypes.CellKind.WALL:
			walls[pos] = true
	var high_contrast: bool = ThemePalette.high_contrast()
	var key: String = GridGlass.key(_cell_size, _grid_size, walls, high_contrast)
	if key != _glass_key:
		_glass_key = key
		_glass_mesh = GridGlass.build(_cell_size, _grid_size, walls, high_contrast)
		_glass_stats["builds"] = int(_glass_stats["builds"]) + 1
	_glass_stats["draws"] = int(_glass_stats["draws"]) + 1
	GridGlass.draw(_grid.get_canvas_item(), _glass_mesh)


## The grid's ground-and-glass mesh as last built (GridGlass.build(); tests).
func grid_glass_mesh() -> Dictionary:
	return _glass_mesh


## Counts since the board was built (tests): "redraws" (the grid's draw
## signal), "builds" (GridGlass.build() because the key changed) and
## "draws" (the mesh drawn; never in wireframe).
func grid_glass_stats() -> Dictionary:
	return _glass_stats.duplicate()


func _neighbor_path(cell: GridCell, target: Vector2i) -> NodePath:
	var other: GridCell = _cells.get(target)
	if other == null:
		return NodePath(".")
	return cell.get_path_to(other)


## TAB ORDER (spec 15.34): Levels -> the count line in its drawn
## order (wave readout, score, Observers readout, par chip) -> combo goals
## -> gauge (Hud.info_chain()) -> the board
## (the cursor cell) -> tray -> Rewind -> To wave 1 -> Hint -> Tutorial
## -> Restart -> Notes -> Pulse -> flag -> Settings (Hud.control_chain())
## -> Levels. Only shown stops; linked both ways, again whenever a part of
## it shows or hides (the HUD's
## focus_order_changed). Every other cell links like the cursor cell, so Tab from any
## cell leaves the board forward and Shift+Tab backward.
func _on_hud_focus_order_changed() -> void:
	if _hud == null or _cells.is_empty():
		return
	_link_tab_order()


## TAB ORDER: the whole chain as it is now (above); empty before the grid.
func tab_chain() -> Array[Control]:
	var chain: Array[Control] = []
	var cell: GridCell = _cells.get(_cursor)
	if _hud == null or cell == null or not cell.is_inside_tree():
		return chain
	chain.append_array(_hud.info_chain())
	chain.append(cell)
	chain.append_array(_hud.control_chain())
	return chain


func _link_tab_order() -> void:
	var chain: Array[Control] = tab_chain()
	if chain.size() < 2:
		return
	var count: int = chain.size()
	var cell_at: int = chain.find(_cells.get(_cursor))
	for index: int in count:
		var control: Control = chain[index]
		control.focus_next = control.get_path_to(chain[(index + 1) % count])
		control.focus_previous = control.get_path_to(chain[(index - 1 + count) % count])
	var after: Control = chain[(cell_at + 1) % count]
	var before: Control = chain[(cell_at - 1 + count) % count]
	for pos: Vector2i in _cells:
		var other: GridCell = _cells[pos]
		if other.is_inside_tree():
			other.focus_next = other.get_path_to(after)
			other.focus_previous = other.get_path_to(before)


## The cell the player had left the cursor on ("cursor" of the resume state,
## [x, y]) and whether the keys had walked there (THE KEYS' PIECE). Anything
## else leaves the usual one.
func _restore_cursor(resume: Dictionary) -> void:
	var raw: Variant = resume.get("cursor")
	if not raw is Array or (raw as Array).size() != 2:
		return
	for value: Variant in raw as Array:
		if not (value is int or value is float):
			return
	var cell: Vector2i = Vector2i(int(raw[0]), int(raw[1]))
	if not session.grid.in_bounds(cell):
		return
	_cursor = cell
	_cursor_walked = _state_flag(resume, "cursor_walked")


## A yes or no of the resume state; anything else there is no.
static func _state_flag(state: Dictionary, key: String) -> bool:
	var value: Variant = state.get(key)
	return value is bool and value


func _default_cursor() -> Vector2i:
	var guided: Vector2i = guide_cell()
	if guided != NO_CELL:
		return guided
	# FOLLOW ME: the first step's cell.
	var followed: Vector2i = _follow_first_cell()
	if followed != NO_CELL:
		return followed
	if session != null and not session.grid.sources.is_empty():
		var source: LevelData.SourceDef = session.grid.sources[0]
		var ahead: Vector2i = source.pos + source.dir
		if session.grid.in_bounds(ahead):
			return ahead
		return source.pos
	return Vector2i.ZERO


# ----------------------------------------------------------------------------
# Layout
# ----------------------------------------------------------------------------

func _layout() -> void:
	if not _built:
		return
	var total: Vector2 = size
	var portrait: bool = _hud != null and _hud.is_portrait()
	if _dialog_text != null:
		var text_width: float = clampf(total.x - 120.0, 200.0, 560.0)
		if portrait:
			# Portrait (spec 15.25): the panel at most view.x - 32 wide.
			var box: StyleBox = _dialog_panel.get_theme_stylebox(&"panel")
			var box_w: float = box.get_minimum_size().x if box != null else 0.0
			text_width = clampf(total.x - 32.0 - box_w, 120.0, 560.0)
		_dialog_text.custom_minimum_size = Vector2(text_width, 0.0)
		_dialog_title.custom_minimum_size = _dialog_text.custom_minimum_size
		_dialog_caps.custom_minimum_size = _dialog_text.custom_minimum_size
		_fit_dialog_height()
	if _grid_size.x <= 0 or _grid_size.y <= 0 or _hud == null:
		return
	# LAYOUT (spec 15.34): the HUD lays its parts out from
	# BoardLayout.plan(); the cell and the grid's place are the plan's
	# (rects.board is the grid without its margin, in the page's
	# coordinates when the page scrolls). area is the board with its margin.
	_hud.set_grid_size(_grid_size)
	_update_page()
	var plan: Dictionary = _hud.layout_plan()
	var area: Rect2 = _hud.board_area()
	var rects: Dictionary = plan.get("rects", {})
	_cell_size = maxf(1.0, float(plan.get("cell", MIN_CELL_SIZE)))
	var board_rect: Rect2 = rects.get(&"board", area) as Rect2
	var pixels: Vector2 = Vector2(_grid_size) * _cell_size
	_origin = (board_rect.position + (board_rect.size - pixels) * 0.5).floor()
	for pos: Vector2i in _cells:
		var cell: GridCell = _cells[pos]
		cell.custom_minimum_size = Vector2(_cell_size, _cell_size)
		cell.queue_redraw()
	_grid.queue_redraw()
	for pos: Vector2i in _op_views:
		_place_view(_op_views[pos])
	_particle_layer.set_cell_size(_cell_size)
	_float_places.clear()
	_lost_spots.clear()
	_timeout_ways.clear()
	_place_layers()
	if _hint != null and _hint.is_showing():
		_tell_hint_board()
	if _banner_holder.visible:
		_place_banner()
	# Not while it falls (RETRY): it stays where it was read.
	if _flash.visible and _flash_fall < 0.0:
		_place_flash_label()
	var bottom: float = _origin.y + pixels.y
	_floor_room = floor_room(rects, bottom, area.end.y)
	# The floor and its reflection belong to the landscape stage.
	if portrait:
		_backdrop.set_floor(EntropyBackdrop.NO_FLOOR, _cell_size, 0.0)
	else:
		_backdrop.set_floor(bottom, _cell_size, _floor_room)
	_stage_dirty = true
	queue_redraw()
	if not _upright_said and UiStyle.form() == UiStyle.FORM_SIDEWAYS:
		_maybe_upright_line.call_deferred()


## The room under the grid's `bottom` edge, where the stage's floor and its
## reflection lie (StageLight.reflection_shown()): down to the top of the
## nearest part of the layout plan's `rects` below the grid (the control row,
## Pulse, the key line), or to `area_end` (the board area's bottom) when no
## part is below it. The stacked layout centres the board in the height it
## has, so a tall window has room there (spec 15.34).
static func floor_room(rects: Dictionary, bottom: float, area_end: float) -> float:
	var below: float = INF
	for id: Variant in rects:
		if id == &"board":
			continue
		var rect: Rect2 = rects[id]
		if rect.position.y >= bottom - 0.5:
			below = minf(below, rect.position.y)
	return maxf(0.0, (below if below < INF else area_end) - bottom)


## Gives the stage (EntropyBackdrop.set_pills()) each operator's pill box
## in the backdrop's pixels, its light, its type, its fade-in alpha and its
## cell's key. The boxes only when something changed (`_stage_dirty`: a
## layout, an operator placed, turned or removed; the scrolling page moved);
## while a light moves, and once more after the last light came to rest,
## only the lights (set_pill_levels(), in place, no allocation); on a quiet
## frame it does nothing. A removed lit operator fades out on the stage
## (EntropyBackdrop, PILLS THAT GO).
func _feed_stage(force: bool = false) -> void:
	if _backdrop == null:
		return
	var lit: bool = false
	for pos: Vector2i in _op_views:
		var view: OperatorView = _op_views[pos]
		if view.light_level() > 0.0 or view.modulate.a < 1.0:
			lit = true
			break
	var scroll: int = _page_scroll.scroll_vertical if _page_scroll != null else -1
	var boxes: bool = force or _stage_dirty or scroll != _stage_scroll
	if not (boxes or lit or _stage_lit):
		return
	_stage_lit = lit
	var count: int = _op_views.size()
	if boxes:
		_stage_dirty = false
		_stage_scroll = scroll
		_stage_levels.resize(count)
		_stage_kinds.resize(count)
		_stage_weights.resize(count)
		_stage_keys.resize(count)
		_stage_rects.clear()
	var to_stage: Transform2D = _backdrop.get_global_transform().affine_inverse() if boxes else Transform2D.IDENTITY
	var at: int = 0
	for pos: Vector2i in _op_views:
		var view: OperatorView = _op_views[pos]
		if boxes:
			var box: Rect2 = OperatorView.pill_box(Rect2(Vector2.ZERO, view.size), view.dir)
			_stage_rects.append(to_stage * view.get_global_transform() * box)
			_stage_kinds[at] = view.op_type
			_stage_keys[at] = EntropyBackdrop.pill_key(pos)
		_stage_levels[at] = view.light_level()
		_stage_weights[at] = clampf(view.modulate.a, 0.0, 1.0)
		at += 1
	if boxes:
		_backdrop.set_pills(_stage_rects, _stage_levels, _stage_kinds, _stage_weights, _stage_keys)
	else:
		_backdrop.set_pill_levels(_stage_levels, _stage_weights)


## Makes the board screen one page that scrolls (see NODES) while the HUD's
## plan needs more height than the screen has (Hud.page_min_height(), the
## plan's page_scroll step), and undoes it otherwise. The page is as tall as
## that need. Making or undoing the page moves the grid and the HUD to
## another parent, which would cancel a press on them (the release would
## never come), so while a pointer is pressed (_page_held()) the change
## waits and _process() makes it after the release. A re-fit within one
## form does this, for example while a flip waits for the press to end.
func _update_page() -> void:
	var need: float = _hud.page_min_height()
	var wanted: bool = need > size.y + 0.5
	_page_pending = wanted != (_page_scroll != null) and _page_held()
	if _page_pending:
		pass  # the change waits for the release (see above)
	elif wanted and _page_scroll == null:
		_page_scroll = ScrollContainer.new()
		_page_scroll.name = "PageScroll"
		_page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_page_scroll.follow_focus = true
		_page_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(_page_scroll)
		move_child(_page_scroll, _grid.get_index())
		_page_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_page = Control.new()
		_page.name = "Page"
		_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_page_scroll.add_child(_page)
		_move_page_nodes(_page)
	elif not wanted and _page_scroll != null:
		# Cleared before the move: moving the HUD re-fits it, which lays the
		# board out again and calls this once more (it must find no page).
		var scroll: ScrollContainer = _page_scroll
		_page_scroll = null
		_page = null
		_move_page_nodes(self)
		var at: int = scroll.get_index()
		for node: Node in _page_nodes():
			move_child(node, at)
			at += 1
		scroll.queue_free()
		remove_child(scroll)
	if _page != null and not is_equal_approx(_page.custom_minimum_size.y, need):
		_page.custom_minimum_size = Vector2(0.0, need)


## True while a pointer press, a drag or a touch on the board is under way.
func _page_held() -> bool:
	return _pointer_down or _dragging or _touch_index >= 0 or _tray_drag >= 0


## The nodes the page holds, in their drawing order.
func _page_nodes() -> Array[Node]:
	return [_grid, _path_layer, _wave_layer, _operator_layer, _particle_layer, _rewind_fx, _film, _overlay, _hud, _banner_holder]


## Moves the page's nodes under `home`, keeping their order and the focus
## (a cell's comes back in silence: the player did not move the cursor).
func _move_page_nodes(home: Control) -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	# A finger's focus is not drawn, and stays so.
	var drawn: bool = focused != null and focused.has_focus(true)
	for node: Node in _page_nodes():
		AriaSupport.move_subtree(node, home, false)
	_film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if focused is GridCell:
		_focus_cursor.call_deferred()
	elif focused != null and is_instance_valid(focused) and focused.is_inside_tree() and focused.is_visible_in_tree():
		focused.grab_focus.call_deferred(not drawn)


## The room around the grid area: BOARD_MARGIN, or
## UiStyle.COMPACT_BOARD_MARGIN on a screen smaller than 1280x720 (the
## compact layout, spec 15.16), so the 12-row grid keeps 44 px cells at 540.
func board_margin() -> float:
	return UiStyle.compact_or(size, BOARD_MARGIN, UiStyle.COMPACT_BOARD_MARGIN)


func _place_layers() -> void:
	var pixels: Vector2 = Vector2(_grid_size) * _cell_size
	var at: Vector2 = _origin
	_grid.position = at
	_grid.size = pixels
	for layer: Control in [_path_layer, _wave_layer, _operator_layer, _rewind_fx, _overlay]:
		layer.position = at
		layer.size = pixels
		layer.queue_redraw()
	_wave_layer.grid_size = _grid_size
	_crystal.cell_size = _cell_size
	_particle_layer.position = at


func _place_view(view: OperatorView) -> void:
	view.position = Vector2(view.grid_pos) * _cell_size
	view.size = Vector2(_cell_size, _cell_size)
	# The stage's floor (FLOOR_OFFSET cells under the grid; none upright),
	# where the operator's aura shader fades out.
	if _hud != null and _hud.is_portrait():
		view.floor_below = OperatorView.NO_FLOOR
	else:
		view.floor_below = (float(_grid_size.y - view.grid_pos.y) - 0.5 + EntropyBackdrop.FLOOR_OFFSET) * _cell_size
	view.queue_redraw()


func _cell_center(pos: Vector2i) -> Vector2:
	return (Vector2(pos) + Vector2(0.5, 0.5)) * _cell_size


func _cell_rect(pos: Vector2i) -> Rect2:
	return Rect2(Vector2(pos) * _cell_size, Vector2(_cell_size, _cell_size))


func _cell_at_local(local: Vector2) -> Vector2i:
	if _cell_size <= 0.0 or local.x < 0.0 or local.y < 0.0:
		return NO_CELL
	var pos: Vector2i = Vector2i(floori(local.x / _cell_size), floori(local.y / _cell_size))
	if pos.x >= _grid_size.x or pos.y >= _grid_size.y:
		return NO_CELL
	return pos


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), ThemePalette.background(), true)


## The faint "+" socket marks where four cells meet (PathLayer, under the
## predicted paths). None on small cells.
func _draw_sockets(layer: Control) -> void:
	var cell: float = _cell_size
	if cell < 28.0:
		return
	var arm: float = clampf(cell * 0.06, 2.0, 5.0)
	var color: Color = Color(UiStyle.color(&"line.board"), 1.0 if UiStyle.high_contrast() else 0.9)
	var points: PackedVector2Array = PackedVector2Array()
	for column: int in range(1, _grid_size.x):
		for row: int in range(1, _grid_size.y):
			var at: Vector2 = Vector2(float(column), float(row)) * cell
			points.append_array([at - Vector2(arm, 0.0), at + Vector2(arm, 0.0), at - Vector2(0.0, arm), at + Vector2(0.0, arm)])
	if not points.is_empty():
		layer.draw_multiline(points, color, 1.0)


# ----------------------------------------------------------------------------
# Session helpers
# ----------------------------------------------------------------------------

func _events() -> GameEventsScript:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null(^"GameEvents") as GameEventsScript


func _saves() -> SaveScript:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null(^"SaveManager") as SaveScript


func _levels() -> LevelsScript:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null(^"LevelManager") as LevelsScript


func _announce(text: String) -> void:
	var events: GameEventsScript = _events()
	if events != null and not text.is_empty():
		events.announce.emit(text)


## `spoken`: what screen readers hear for the line when it differs from
## `text` (the written form leaves key names out while key hints are hidden,
## spec 15.23; the spoken form keeps them). "" = the same as `text`.
func _set_status(text: String, is_error: bool = false, spoken: String = "") -> void:
	# THE HINT'S LINE (VISUAL HINT): while a hint shows the line says the
	# hint's words, whatever else would be written; only a refusal stands
	# over them, until the next action.
	var hint_speaks: bool = hint_visible and not is_error and not _over_hint
	if _hud != null:
		_hud.set_hint_voice(hint_speaks)
	var own_hint: bool = false
	if hint_speaks:
		var hint_words: Dictionary = _hint_words()
		text = hint_words["long"]
		own_hint = hint_words["own"]
		spoken = hint_words["spoken"]
		_status_bare = hint_words["short"]
		_status_tiny = hint_words["tiny"]
	if not _writing_cue:
		_cue_shown = false
	if not _writing_upright:
		_upright_shown = false
	if not _writing_miss:
		_miss_shown = false
	_plan_shown = false
	_refusal_shown = is_error
	# THE WAY BACK: the light goes with the line that named it.
	if _dead_end_shown:
		_dead_end_shown = false
		_light_way_back()
	# A REFUSAL's red edge goes with its line.
	if not _writing_refusal:
		_let_refused_cell_go()
	if not _writing_notes:
		_notes_line = &""
	# FOLLOW ME, THE GUIDE LINE: a line of its own gives way to the guide line
	# after FOLLOW_GUIDE_BACK_SEC (not the cue, the upright line or the miss
	# line, RETRY: the miss line stays until the next edit or a demo starts).
	var guide: String = "" if _writing_cue or _writing_upright or _writing_miss else _follow_guide()
	_follow_guide_back = FOLLOW_GUIDE_BACK_SEC if not guide.is_empty() and text != guide else -1.0
	var bare: String = cue_bare_text() if _writing_cue else _status_bare
	_line_last = [text, is_error, spoken, _writing_cue, cue_short_text() if _writing_cue else "", bare, "" if _writing_cue else _status_tiny, own_hint]
	_line_lent = false
	_line_keys = _keys_of_line()
	if _hud != null:
		_hud.callv(&"set_status", _line_last)
	_status_bare = ""
	_status_tiny = ""


## A LENT LINE: a hold's or a drag's words ([whole, short, tiny]) stand on
## the status line while the finger is down. Nothing of the line under them
## is forgotten: _return_line() puts it back, and a line that _set_status()
## writes meanwhile (the edit the gesture made) replaces both.
func _lend_line(forms: PackedStringArray) -> void:
	if _hud == null:
		return
	_line_lent = true
	_hud.set_status(forms[PlanLines.WHOLE], false, "", false, "", forms[PlanLines.SHORT], forms[PlanLines.TINY])


func _return_line() -> void:
	if not _line_lent:
		return
	_line_lent = false
	if _hud != null and not _line_last.is_empty():
		_hud.callv(&"set_status", _line_last)
	# The keys may have gone to another piece under the lent words.
	_keep_line_true()


## THE LINES STAY TRUE (THE KEYS' PIECE): the piece a plan line names the
## turn and the remove key for: the one the line speaks of (follow me's framed
## one, else the current one) while the keys act on it; NO_CELL while they act
## on another piece or on none.
func _keys_of_line() -> Vector2i:
	var target: Vector2i = _edit_target()
	if target == NO_CELL:
		return NO_CELL
	var step: Dictionary = _follow_next_step()
	var meant: Vector2i = _selected
	if not step.is_empty():
		meant = step["from"]
	return target if target == meant else NO_CELL


## THE LINES STAY TRUE: the line on screen names the turn and the remove key
## for a piece they no longer act on: the plan status is written again
## without them. `both_ways` (the keyboard cursor came to a cell, or the focus
## left the board, where the keys act on the framed piece): also where
## they act on the line's piece again, and the line names them once more.
## Nothing is said aloud: the line was said when its act was. Only over a plan
## line: never over a cue, a refusal, a note, a lent line or a hint's words,
## which name no such key.
func _keep_line_true(both_ways: bool = false) -> void:
	if not _plan_shown or _line_lent or hint_visible or not _can_edit():
		return
	var now: Vector2i = _keys_of_line()
	if now == _line_keys or (_line_keys == NO_CELL and not both_ways):
		return
	_set_plan_status()


## Puts the level's cue on the status line (spec 15.30); `announce` also
## gives it to screen readers. Nothing when the level has no cue.
func _show_cue(announce: bool = true) -> void:
	var written: String = cue_text(true)
	if written.is_empty():
		return
	_writing_cue = true
	_set_status(written, false, cue_text(false))
	_writing_cue = false
	_cue_shown = true
	if announce:
		_announce(cue_text(false))


## True while UPRIGHT_LINE is on the status line (UPRIGHT LINE).
func is_upright_line_shown() -> bool:
	return _upright_shown


## UPRIGHT LINE: shows it when it is due (sideways, the cell under the
## plan's floor, not yet said on this visit, the board open for planning and
## not touched in this wave, the plain plan status on the line).
func _maybe_upright_line() -> void:
	if _upright_said or _upright_shown or _cue_shown or _miss_shown or hint_visible or not _notes_line.is_empty() or UiStyle.form() != UiStyle.FORM_SIDEWAYS:
		return
	if _hud == null or not _can_edit() or _grid_size.x <= 0 or not _wave_fresh or not _plan_shown:
		return
	var floor_px: float = float(_hud.layout_plan().get(&"floor", 0.0))
	if _cell_size >= floor_px - 0.001 or _try_is_lost():
		return
	if not upright_is_bigger(screen_points(get_viewport_rect().size), _grid_size, _cell_size):
		return
	_show_upright_line(true)


## UPRIGHT LINE, pure: true when a grid of `grid` cells gets cells clearly
## larger than `cell` on a `screen` (short side, long side, in points) held
## upright. An estimate on the safe side: the browser's bars and the HUD take
## their usual share, and a doubt means the line is not said.
static func upright_is_bigger(screen: Vector2, grid: Vector2i, cell: float) -> bool:
	if grid.x <= 0 or grid.y <= 0:
		return false
	var across: float = (screen.x - UPRIGHT_MARGIN) / float(grid.x)
	var down: float = (screen.y * UPRIGHT_VIEW_SHARE - UPRIGHT_HUD) / float(grid.y)
	return minf(across, down) > cell * UPRIGHT_GAIN


## The phone's screen in points as (short side, long side); `view` where the
## page can't say (not on the web).
static func screen_points(view: Vector2) -> Vector2:
	var size: Vector2 = view
	if screen_points_override != Vector2.ZERO:
		size = screen_points_override
	elif OS.has_feature("web"):
		var wide: Variant = JavaScriptBridge.eval("screen.width", true)
		var high: Variant = JavaScriptBridge.eval("screen.height", true)
		if (wide is float or wide is int) and (high is float or high is int) and float(wide) > 0.0 and float(high) > 0.0:
			size = Vector2(float(wide), float(high))
	return Vector2(minf(size.x, size.y), maxf(size.x, size.y))


## Writes UPRIGHT_LINE on the status line (`announce`: and to screen
## readers).
func _show_upright_line(announce: bool) -> void:
	var forms: PackedStringArray = _upright_forms()
	_writing_upright = true
	_write_line(forms)
	_writing_upright = false
	_upright_shown = true
	_upright_said = true
	_upright_left = UPRIGHT_SECONDS
	if announce:
		_announce(forms[PlanLines.WHOLE])


func _upright_forms() -> PackedStringArray:
	var short: String = I18n.t("Turn your phone upright.")
	return PackedStringArray([I18n.t(UPRIGHT_LINE), short, short])


## UPRIGHT LINE: it has stood long enough.
func _step_upright_line(delta: float) -> void:
	if not _upright_shown or not _can_edit():
		return
	_upright_left -= maxf(delta, 0.0)
	if _upright_left <= 0.0:
		_dismiss_upright_line()


## A player action or its time ends the upright line: the plan status comes
## back.
func _dismiss_upright_line() -> void:
	if not _upright_shown:
		return
	_upright_shown = false
	if session != null and not session.is_finished and not _replaying and not _ending:
		_set_plan_status()


## The first board action ends the cue: the plan status comes back, unless
## something else has already written the status line.
func _dismiss_cue() -> void:
	if not _cue_shown:
		return
	_cue_shown = false
	if session != null and not session.is_finished and not _replaying and not _ending:
		_set_plan_status()


## GraphicsGuard switched to Light (it announced it already).
func _on_graphics_switched_to_light(text: String) -> void:
	_warm_light_textures()
	var short: String = I18n.t("Graphics set to Light.")
	_write_line(PackedStringArray([text, short, short]), text)


## The status line says what to do next (_plan_forms()): written without key
## names while key hints are hidden, spoken with them.
func _set_plan_status() -> void:
	_arrow_said = []
	_write_line(_plan_forms(), _plan_status(false))
	_plan_shown = true
	# QUIET PULSE: with the line that says why, also after a lesson.
	_show_pulse_state()


## Writes a line that has three forms ([whole, short, tiny]) on the status
## line; the HUD shows the longest that fits. `spoken` as in _set_status().
func _write_line(forms: PackedStringArray, spoken: String = "", is_error: bool = false) -> void:
	# The HUD takes no short form that is the whole line (Hud.set_status()).
	_status_bare = forms[PlanLines.SHORT] if forms[PlanLines.SHORT] != forms[PlanLines.WHOLE] else forms[PlanLines.TINY]
	_status_tiny = forms[PlanLines.TINY]
	_set_status(forms[PlanLines.WHOLE], is_error, spoken)


func _can_edit() -> bool:
	return (
		session != null and not session.is_finished and not _replaying and not _ending
		and session.phase == GameSession.PHASE_PLAN and _dialog_mode == DIALOG_NONE)


func _where(pos: Vector2i) -> String:
	return I18n.t("row %d, column %d") % [pos.y + 1, pos.x + 1]


func _release_session() -> void:
	if session == null:
		return
	if session.operators_changed.is_connected(_on_operators_changed):
		session.operators_changed.disconnect(_on_operators_changed)
	var events: GameEventsScript = _events()
	if events != null and events.current_session == session:
		events.current_session = null
	session = null


func _stop_everything() -> void:
	# A restart or a new level mid-replay (or while its fronts still cross
	# the board): the old plan lights nothing more, and its live fronts fall
	# through their fade on the new board, never cut.
	_light_plan = null
	if _wave_layer != null:
		_wave_layer.fade_out()
	_replaying = false
	_replay_instant = false
	_replay_result = null
	_replay_moves.clear()
	_replay_landed = true
	_ending = false
	_navigated = false
	_end_left = 0.0
	_pointer_down = false
	_touch_index = -1
	_dragging = false
	_tray_drag = -1
	_long_press_done = false
	_armed = -1
	_cycle_cell = NO_CELL
	_cycle_type = -1
	_selected = NO_CELL
	_hover = NO_CELL
	_history.clear()
	_rewind_marks.clear()
	_stamina_note = ""
	_rewind_key_down = false
	_shown_points = 0
	_shown_multiplier = 1
	_banner_left = 0.0
	_flash_rise = -1.0
	_flash_fall = -1.0
	_preview_dirty = false
	hide_hint()
	if _hint != null:
		_hint.clear(true)
	_hint_turn = -1
	_hint_max_tier = HintPlanner.TIER_NONE
	# FOLLOW ME: nothing plays, waits or marks a cell on a board given up.
	_follow_on = false
	_follow_turn = -1
	_follow_line_ok = false
	_follow_pending = false
	_follow_shown = -1
	_follow_time = -1.0
	_follow_guide_back = -1.0
	_follow_target = []
	_follow_marks = []
	_follow_steps = []
	if _pacer != null:
		_pacer.stop()
	if _built:
		_hud.set_pulse_ready(false)
		_hud.set_pulse_quiet(false)
		_banner_holder.visible = false
		_flash.visible = false
		_flash_label.modulate.a = 1.0
		_crystal.stop()
		_grid.modulate = Color.WHITE
		_operator_layer.modulate = Color.WHITE
		_dialog.visible = false
		_dialog_mode = DIALOG_NONE
		_tutorial.close()
		_rewind_fx.stop()
		_hud.rewind_control.cancel_press()


## The session's committed waiting marks per collector (spec 15.29).
func _waiting_now() -> PackedInt32Array:
	var waiting: PackedInt32Array = PackedInt32Array()
	if session == null:
		return waiting
	waiting.resize(session.grid.collectors.size())
	for index: int in waiting.size():
		waiting[index] = session.zone_waiting(index)
	return waiting


func _delivered_now() -> PackedInt32Array:
	var delivered: PackedInt32Array = PackedInt32Array()
	if session == null:
		return delivered
	delivered.resize(session.grid.collectors.size())
	for index: int in delivered.size():
		delivered[index] = session.zone_delivered(index)
	return delivered


func _layout_snapshot() -> Array:
	var layout: Array = []
	if session != null:
		for op: OperatorBase in session.operators_placed():
			layout.append(op.snapshot())
	return layout


## Makes the operators of `to` (the board's session when null) those of
## `layout` (a _layout_snapshot()).
func _apply_layout(layout: Array, to: GameSession = null) -> void:
	var target: GameSession = to if to != null else session
	for op: OperatorBase in target.operators_placed():
		target.remove_operator(op.pos)
	for entry: Variant in layout:
		if not entry is Dictionary:
			continue
		var data: Dictionary = entry
		var type: Variant = data.get("type")
		var pos: Variant = data.get("pos")
		var dir: Variant = data.get("dir")
		if type is int and pos is Vector2i and dir is Vector2i:
			target.place_operator(type, pos, dir)


## The hint state of the wave being planned, as plain data: {hints_used,
## hint_turn, hint_max_tier}. Recorded when the wave is fired (and in the
## resume state), put back by a rewind to that wave (spec 15.19).
func _hint_mark() -> Dictionary:
	return {
		"hints_used": session.hints_used if session != null else 0,
		"hint_turn": _hint_turn,
		"hint_max_tier": _hint_max_tier,
	}


## A safe copy of a _hint_mark() from outside data.
static func _clean_mark(value: Variant) -> Dictionary:
	var clean: Dictionary = {"hints_used": 0, "hint_turn": -1, "hint_max_tier": HintPlanner.TIER_NONE}
	if value is Dictionary:
		var given: Dictionary = value
		for key: String in clean.keys():
			var entry: Variant = given.get(key)
			if entry is int or entry is float:
				clean[key] = int(entry)
		clean["hints_used"] = maxi(0, int(clean["hints_used"]))
	return clean


## A new GameSession of this level in the state of planning wave `target`
## (0-based) of this playthrough: the first `target` recorded layouts
## resolved in order, then the layout of wave `target` on the grid. Null when
## the recorded waves cannot be played again (they never should not: the
## simulation is deterministic). The board's session is not touched.
func _rebuild_session(target: int) -> GameSession:
	if session == null or level == null or target < 0 or target >= _history.size():
		return null
	var fresh: GameSession = GameSession.create(level)
	if fresh == null:
		return null
	fresh.god_mode = session.god_mode
	fresh.ignore_stock = session.ignore_stock
	for index: int in target:
		var past: Array = _history[index]
		fresh.begin_plan()
		_apply_layout(past, fresh)
		if fresh.resolve_pulse() == null or fresh.is_finished:
			return null
	fresh.begin_plan()
	var now: Array = _history[target]
	_apply_layout(now, fresh)
	return fresh


## True while the board can rewind at all: a wave is being planned, nothing
## covers the board, and the recorded layouts match the session.
func _rewind_planning() -> bool:
	return (session != null and _can_edit() and _history.size() == session.turn_index
		and _rewind_marks.size() == _history.size())


## Tells the HUD's rewind buttons the wave and whether a rewind can happen
## (only when that changed, or with `force`).
func _refresh_rewind(force: bool = false) -> void:
	if _hud == null:
		return
	var index: int = session.turn_index if session != null else 0
	var total: int = session.turns_total if session != null else 0
	var planning: bool = _rewind_planning()
	var state: Vector3i = Vector3i(index, total, 1 if planning else 0)
	if state == _rewind_state and not force:
		return
	_rewind_state = state
	_hud.set_rewind_state(index, total, planning)
	_light_way_back()


func _find_stamina() -> RewindStamina:
	var levels: LevelsScript = _levels()
	if levels != null and levels.rewind_stamina != null:
		return levels.rewind_stamina
	return RewindStamina.new()


## A refused rewind says why, on the status line and to the screen reader.
## NO WAVE FOLLOWS (REWIND AND STAMINA in the header): once the last wave's
## pulse is out no form of the line says to wait for its end, and under the
## end banner the refusal is only announced, as request_tutorial() does
## there: the line says how the try ended.
func _say_rewind_refused(reason: StringName, to_first: bool) -> void:
	var wave_follows: bool = session != null and not session.is_finished and not _ending
	var forms: PackedStringArray = RewindStamina.refusal_forms(reason, wave_follows)
	var text: String = ""
	if session != null and session.turns_total == 1:
		forms = RewindStamina.one_wave_forms()
		text = forms[PlanLines.WHOLE]
	elif _stamina != null:
		text = _stamina.refusal_text(reason, to_first, session.turn_index if session != null else -1)
	if text.is_empty():
		return
	if not _ending:
		_write_line(forms, text, true)
	_announce(text)


func _on_rewind_requested(to_first: bool) -> void:
	rewind(to_first)


func _on_rewind_refused(to_first: bool) -> void:
	_say_rewind_refused(rewind_refusal(to_first), to_first)
	_log_rewind_refused(rewind_refusal(to_first))


## The soft "tape pulled back" look over the board and its pieces (nothing
## under reduced motion or in high contrast: RewindEffect.allowed()).
func _play_rewind_effect() -> void:
	var rects: Array[Rect2] = []
	for pos: Vector2i in _piece_cells():
		rects.append(_cell_rect(pos).grow(-2.0))
	_rewind_fx.play(Rect2(Vector2.ZERO, Vector2(_grid_size) * _cell_size), rects)


## The rewind key (spec 15.19): going down it starts the Rewind button's tap
## or hold, coming up it ends it. Returns true when the event was used.
func _rewind_key_input(event: InputEvent) -> bool:
	if not InputMap.has_action(KeyBindings.REWIND) or _hud == null:
		return false
	if _rewind_key_down and event.is_action_released(KeyBindings.REWIND):
		_rewind_key_down = false
		_hud.rewind_control.press_end()
		return true
	if event.is_echo() or not event.is_action_pressed(KeyBindings.REWIND):
		return false
	if session == null or _dialog_mode != DIALOG_NONE:
		return false
	var reason: StringName = rewind_refusal(false)
	if reason != RewindStamina.REASON_NONE:
		_say_rewind_refused(reason, false)
		_log_rewind_refused(reason)
	elif _hud.rewind_control.press_begin(true):
		_rewind_key_down = true
	return true


## Replays an earlier playthrough from get_resume_state(). Returns true when
## the session now continues that playthrough.
func _restore(resume: Dictionary) -> bool:
	if resume.is_empty():
		return false
	var number: Variant = resume.get("level_number", level_number)
	var turns: Variant = resume.get("turns", [])
	var current: Variant = resume.get("current", [])
	if not (number is int) or int(number) != level_number or not (turns is Array) or not (current is Array):
		return false
	var layouts: Array = turns
	var marks: Variant = resume.get("rewind_marks", [])
	var mark_list: Array = marks if marks is Array else []
	for layout: Variant in layouts:
		if not (layout is Array) or session.is_finished:
			break
		session.begin_plan()
		var past: Array = layout
		_apply_layout(past)
		_history.append(_layout_snapshot())
		var at: int = _rewind_marks.size()
		_rewind_marks.append(_clean_mark(mark_list[at] if at < mark_list.size() else null))
		session.resolve_pulse()
	if session.is_finished:
		# A finished level cannot be continued: start it again instead.
		session = GameSession.create(level)
		_history.clear()
		_rewind_marks.clear()
		return false
	session.begin_plan()
	var now: Array = current
	_apply_layout(now)
	# The hint state of the wave being planned (spec 15.19: a rewind after
	# Settings puts back what was recorded before it).
	if resume.has("hint_mark"):
		var mark: Dictionary = _clean_mark(resume.get("hint_mark"))
		session.hints_used = int(mark["hints_used"])
		_hint_turn = int(mark["hint_turn"])
		_hint_max_tier = int(mark["hint_max_tier"])
	return true


## A REFUSAL (phone audit G3): what stands on `pos` and what to do instead,
## [whole, short, tiny]: "An Emitter stands here. Pick an empty cell."
func _blocked_forms(pos: Vector2i) -> PackedStringArray:
	if session.grid.in_bounds(pos):
		var op: OperatorBase = session.get_operator(pos)
		if op != null:
			return PlanLines.taken(GameTypes.op_name(op.type))
		match session.grid.cell_kind(pos):
			GameTypes.CellKind.WALL:
				return PlanLines.taken(Names.BARRIER)
			GameTypes.CellKind.SOURCE:
				return PlanLines.taken(Names.EMITTER)
			GameTypes.CellKind.COLLECTOR:
				return PlanLines.taken(Names.OBSERVER)
	return PlanLines.pick_empty()


## A refused edit on `pos`: the red refused edge on the cell (the one red,
## GridCell.refused()), `forms` ([whole, short, tiny]) on the status line,
## and `spoken` ("" = the whole form) as its spoken form and the
## announcement. The line and the edge stay until the next action of any sort
## (_end_refusal(); every other line takes the edge with it).
func _reject(pos: Vector2i, forms: PackedStringArray, spoken: String = "") -> void:
	if _refused_cell != pos:
		_let_refused_cell_go()
	var cell: GridCell = _cells.get(pos)
	if cell != null:
		cell.refused()
		_refused_cell = pos
	_writing_refusal = true
	_write_line(forms, spoken, true)
	_writing_refusal = false
	var events: GameEventsScript = _events()
	if events != null:
		events.placement_rejected.emit(pos)
	_announce(forms[PlanLines.WHOLE] if spoken.is_empty() else spoken)


## A REFUSAL: the next action began (a drag, a hold, the keyboard cursor on
## another cell, anything the action log takes for the player's): its line
## gives way to the plan status and its red edge falls.
func _end_refusal() -> void:
	if not _refusal_shown:
		return
	if _can_edit():
		_set_plan_status()
	else:
		_let_refused_cell_go()


## A REFUSAL: the red edge falls now, over its own time (never cut).
func _let_refused_cell_go() -> void:
	if _refused_cell == NO_CELL:
		return
	var cell: GridCell = _cells.get(_refused_cell)
	_refused_cell = NO_CELL
	if cell != null:
		cell.end_refused()


## None of `op_type` can be placed: the level has none, or all of them stand
## on the board (RUNNING OUT).
func _none_left_forms(op_type: int) -> PackedStringArray:
	return PlanLines.not_here(op_type) if session.grid.stock_total(op_type) <= 0 else PlanLines.no_stock(op_type)


func _none_left_spoken(op_type: int) -> String:
	return PlanLines.not_here(op_type)[PlanLines.WHOLE] if session.grid.stock_total(op_type) <= 0 else _no_stock_spoken(op_type)


## RUNNING OUT (INPUT): what a placement of `op_type` with none left says to
## a screen reader: PlanLines.no_stock()'s sentence ("No Kin left. Tap a
## placed Kin until it is gone."), then the remove key, which stays on a
## touch phone too (a spoken text).
func _no_stock_spoken(op_type: int) -> String:
	var text: String = PlanLines.no_stock(op_type)[PlanLines.WHOLE]
	if _key_remove.is_empty():
		return text
	return text + " " + I18n.t("Press %s on a placed %s to take it back.") % [_key_remove, GameTypes.op_name(op_type)]


## RUNNING OUT: true while the armed type can still be placed (some of it
## is left, or the session ignores stock).
func _armed_in_stock() -> bool:
	return _in_stock(_armed)


## True while some of `op_type` is left to place (or the session ignores
## stock); false for -1.
func _in_stock(op_type: int) -> bool:
	return op_type >= 0 and session != null and (session.ignore_stock or session.stock_remaining(op_type) > 0)


## THE HELP SENTENCE: the board as PlanLines needs it. `written`: for the
## status line, which names keys only while key hints show (spec 15.23: on a
## touch phone it reads as if the keys were unbound) and names Pulse only
## where Pulse shows its word; false for the spoken form, which keeps every
## key and names Pulse wherever the level has it (its accessible name).
## Neither form names the turn or the remove key while it would not act on
## the current piece (THE KEYS' PIECE, THE LINES STAY TRUE), and both speak of
## a current piece only while the player can see which one that is (WHICH PIECE).
func _plan_facts(written: bool = true) -> PlanLines.Facts:
	var facts: PlanLines.Facts = PlanLines.Facts.new()
	facts.placed = session.grid.operator_count()
	var op: OperatorBase = session.get_operator(_selected) if _selected != NO_CELL else null
	if op != null and _current_is_clear():
		facts.current = op.type
		facts.current_dir = op.dir
	if _armed_in_stock():
		facts.in_hand = _armed
		facts.picked = not _armed_silent
	facts.again = _cycle_type
	facts.untouched = _wave_untouched()
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if session.stock_remaining(op_type) > 0:
			facts.left.append(op_type)
	facts.observers = session.grid.collectors.size()
	facts.streams = _streams_sent()
	facts.pulse = not _pulse_hidden() and (not written or _hud == null or _hud.pulse_word_shown())
	# THE LINES STAY TRUE: the lines that name these keys speak of the current
	# piece, so they name them only while the keys act on that one.
	var keys_act: bool = _selected != NO_CELL and _edit_target() == _selected
	var rotate_key: String = _key_rotate if keys_act else ""
	var remove_key: String = _key_remove if keys_act else ""
	facts.rotate_key = _shown_key(rotate_key) if written else rotate_key
	facts.remove_key = _shown_key(remove_key) if written else remove_key
	var keys: String = _select_keys()
	facts.select_keys = _shown_key(keys) if written else keys
	facts.spoken = not written
	_fill_outlook(facts)
	return facts


## WHICH PIECE (THE KEYS' PIECE): "the Kin" and "it" can only mean the current
## piece: it is the only one on the board, it has an outline (its own, the now
## frame or the cursor's ring), or the finger is on it.
func _current_is_clear() -> bool:
	return session.grid.operator_count() <= 1 or _pointer_down and _press_cell == _selected or cell_outline(_selected) != BoardMarks.OUTLINE_NONE


## The keys of the pieces the player can still take: "2, 3 or 4" ("" where they
## have none, or no piece is left).
func _select_keys() -> String:
	return KeyBindings.active().select_keys_text(_types_left(), "or")


func _types_left() -> Array[int]:
	var types: Array[int] = []
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if session.stock_remaining(op_type) > 0:
			types.append(op_type)
	return types


## An empty cell with nothing in hand, for a screen reader: how to put a piece
## on it. With none left in the tray (a third of the later waves start so), that
## and how to take one back; RUNNING OUT where the level has one type.
func _pick_spoken() -> String:
	if not _types_left().is_empty():
		var keys: String = _select_keys()
		if keys.is_empty():
			return I18n.t("Choose a piece in the tray, then press %s to place it here.") % _key_accept
		return I18n.t("Press %s to arm a piece, then %s to place it here.") % [keys, _key_accept]
	if _only_type() >= 0:
		return _no_stock_spoken(_only_type())
	var text: String = I18n.t("No piece left. Tap a placed piece until it is gone.")
	return text if _key_remove.is_empty() else text + " " + I18n.t("Press %s on a placed piece to take it back.") % _key_remove


## A later wave whose board still stands as the last pulse left it.
func _wave_untouched() -> bool:
	if session.turn_records.is_empty():
		return false
	var before: Array = session.turn_records[-1]["arrangement"]
	if before.size() != session.grid.operator_count():
		return false
	for entry: Array in before:
		var op: OperatorBase = session.get_operator(Vector2i(int(entry[1]), int(entry[2])))
		if op == null or op.type != int(entry[0]) or op.dir != Vector2i(int(entry[3]), int(entry[4])):
			return false
	return true


## Pulse's look: its halo on a ready board (Hud.set_pulse_ready()) and QUIET
## PULSE, the outline of a pulse that loses the try.
func _show_pulse_state() -> void:
	if _hud == null:
		return
	_hud.set_pulse_ready(_ready_cue_on())
	_hud.set_pulse_quiet(_pulse_loses())


## True while the line above the board would warn of this pulse: it ends the
## try without a win, or leaves one that can't be won (THE OUTLOOK). A pulse
## that only does not win yet is as good a move as any and stays filled.
func _pulse_loses() -> bool:
	if not _can_edit():
		return false
	var facts: PlanLines.Facts = PlanLines.Facts.new()
	_fill_outlook(facts)
	return facts.outlook != PlanLines.SEND


## THE OUTLOOK (PlanLines): what the planned pulse would do where it is no way
## to win, from the preview the board draws. The first reason that holds: the
## try is lost already, chaos ends it, an Observer is over its number, it is
## short after the last wave (or never fills any more), a combo is missing,
## chaos is off the middle zone at the end.
func _fill_outlook(facts: PlanLines.Facts) -> void:
	_ensure_preview()
	if _forecast.is_empty() or _board_ready:
		return
	if _try_is_lost():
		facts.outlook = PlanLines.LOST
		facts.rewind = _way_back() == Hud.WAY_REWIND
		return
	var turn: int = session.turn_index
	var short: Dictionary = {}
	var holds: PackedInt32Array = PackedInt32Array()
	holds.resize(level.collectors.size())
	for entry: Dictionary in _forecast:
		var zone: int = entry["zone_index"]
		holds[zone] = entry["delivered_after"]
		var asked: int = level.collectors[zone].required
		var after: int = session.most_at_end(zone, entry["delivered_after"], turn + 1)
		if short.is_empty() and entry["state"] == GameTypes.ZONE_SHORT and turn + 1 >= session.turns_total:
			short = {"outlook": PlanLines.FEW, "got": entry["delivered_after"], "need": entry["need_after"]}
		elif short.is_empty() and after >= 0 and after < asked:
			short = {"outlook": PlanLines.AT_MOST, "got": after, "need": entry["need_after"]}
	# Two Observers that share one supply: each alone could still fill, both
	# together can't. The first one that is short gives the number.
	if short.is_empty() and session.too_little_left(holds, turn + 1):
		for entry: Dictionary in _forecast:
			if short.is_empty() and entry["state"] == GameTypes.ZONE_SHORT:
				short = {"outlook": PlanLines.FEW, "got": entry["delivered_after"], "need": entry["need_after"]}
	if session.entropy_enabled:
		facts.percent = roundi(_preview_chaos)
		if _preview_outcome == GameTypes.OUTCOME_OVERLOAD:
			facts.outlook = PlanLines.HOT
			return
		if _preview_outcome == GameTypes.OUTCOME_STASIS:
			facts.outlook = PlanLines.COLD
			return
	for entry: Dictionary in _forecast:
		if entry["state"] == GameTypes.ZONE_OVER and _preview_outcome != GameTypes.OUTCOME_NONE:
			facts.outlook = PlanLines.MANY
			facts.got = entry["delivered_after"]
			facts.need = entry["need_after"]
			return
	if not short.is_empty():
		facts.outlook = short["outlook"]
		facts.got = short["got"]
		facts.need = short["need"]
	elif _preview_outcome == GameTypes.OUTCOME_INCOMPLETE:
		if session.entropy_enabled and _preview_chaos > level.equilibrium_max:
			facts.outlook = PlanLines.HOT
		elif session.entropy_enabled and _preview_chaos < level.equilibrium_min:
			facts.outlook = PlanLines.COLD
		else:
			facts.outlook = PlanLines.COMBO


## What to do next, for the status line, as [whole, short, tiny]: the ready
## line, follow me's lines, else PlanLines.plan() (THE HELP SENTENCE).
func _plan_forms() -> PackedStringArray:
	if session == null:
		return PackedStringArray(["", "", ""])
	var word: bool = _hud == null or _hud.pulse_word_shown()
	if board_ready():
		return PackedStringArray([_ready_line(), _ready_short(word), _ready_tiny(word)])
	if follow_wave_moment():
		return PackedStringArray([_follow_wave_line(), _ready_short(word), _ready_tiny(word)])
	# FOLLOW ME: while the moves play, and while they are about to
	# (_follow_due()), nothing is asked for yet, and the frame the guide line
	# speaks of is not there.
	if _follow_time >= 0.0 or _follow_due():
		var watch: String = I18n.t("Watch the moves.")
		return PackedStringArray([I18n.t("Watch the moves, then make them."), watch, watch])
	# FOLLOW ME, THE GUIDE LINE: the next step of the demo.
	if not _follow_guide().is_empty():
		return PackedStringArray([_follow_guide(), _follow_guide(true, FORM_SHORT), _follow_guide(true, FORM_TINY)])
	return PlanLines.plan(_plan_facts())


## What to do next in one string: `written` as the status line writes it
## whole, else as a screen reader hears it (every key kept, and where no
## Pulse shows the key that fires on the Observer).
func _plan_status(written: bool = true) -> String:
	if session == null:
		return ""
	if written:
		return _plan_forms()[PlanLines.WHOLE]
	if board_ready():
		return _ready_line(false)
	if follow_wave_moment():
		return _follow_wave_line(false)
	if _follow_due():
		return I18n.t("Watch the moves, then make them.")
	var guide: String = _follow_guide(false)
	if not guide.is_empty():
		return guide
	var facts: PlanLines.Facts = _plan_facts(false)
	var line: String = PlanLines.spoken(facts)
	return _with_fire_key(line) if _pulse_hidden() and facts.placed > 0 and facts.outlook == PlanLines.SEND else line


## True while this level shows no Pulse button (HudReveal's PulseButton: a
## level with no countdown, "auto_pulse": null). Every line that names Pulse
## has a form for such a board, where the Observer is the on-screen control
## (spec: first world, Part E and the lines that name Pulse).
func _pulse_hidden() -> bool:
	return level != null and not level.has_auto_pulse()


## The spoken form of a line that tells a player of a board with no Pulse
## (1-13) to tap the Observer: `line`, then the key that fires there, "Pressing
## Enter on the Observer also sends the pulse." ("... on an Observer ..."
## with more than one). Spoken texts keep their keys (spec 15.23); the
## written line stays as it is. `line` alone while Confirm has no key.
func _with_fire_key(line: String) -> String:
	if _key_accept.is_empty() or session == null:
		return line
	var many: bool = session.grid.collectors.size() > 1
	var fire: String = (I18n.t("Pressing %s on an %s also sends the pulse.") if many \
		else I18n.t("Pressing %s on the %s also sends the pulse.")) % [_key_accept, Names.OBSERVER]
	return line + " " + fire


## THE READY LINE (OBSERVER TAP, spec 15.30 amendment 2026-12-12: an
## Observer pulses too): "Now Pulse, or tap the Observer." where Pulse shows
## its word ("an Observer" on a level with more than one); where it shows
## only the play triangle and the time (narrow phones, Hud.pulse_word_shown())
## the written line names what is there: "Now tap the Observer to pulse."
## The spoken form is the first ("Pulse" is the button's accessible name).
## Where no Pulse shows (a level with no countdown, 1-13, spec 15.41) the
## line says what the tap does: "Now tap the Observer to send the stream."
## (one wave, 1-10), "... to send this wave." (11-13); spoken "Now tap the
## Observer, or press Enter on it." with the Confirm key. Its shorter forms
## are _ready_short() / _ready_tiny().
func _ready_line(written: bool = true) -> String:
	if _pulse_hidden() and not written and not _key_accept.is_empty():
		# No Pulse: the spoken form names the key that fires it on the Observer.
		var observers: int = session.grid.collectors.size() if session != null else 1
		return (I18n.t("Now tap an %s, or press %s on one.") if observers > 1 else I18n.t("Now tap the %s, or press %s on it.")) % [Names.OBSERVER, _key_accept]
	return _ready_line_for(not written or _hud == null or _hud.pulse_word_shown())


## THE READY LINE in the form for a Pulse that shows its word (`word`) or
## only its triangle.
func _ready_line_for(word: bool) -> String:
	var many: bool = session != null and session.grid.collectors.size() > 1
	if _pulse_hidden():
		return PlanLines.send_now(2 if many else 1, _streams_sent())
	if word:
		return (I18n.t("Now Pulse, or tap an %s.") if many else I18n.t("Now Pulse, or tap the %s.")) % Names.OBSERVER
	return (I18n.t("Now tap an %s to pulse.") if many else I18n.t("Now tap the %s to pulse.")) % Names.OBSERVER


## THE READY LINE's short form, where the whole line would be cut: "Now
## Pulse." beside Pulse's word, else "Tap the Observer." (Hud.set_status()
## `cue_bare`).
func _ready_short(word: bool) -> String:
	if word and not _pulse_hidden():
		return I18n.t("Now Pulse.")
	var many: bool = session != null and session.grid.collectors.size() > 1
	return (I18n.t("Tap an %s.") if many else I18n.t("Tap the %s.")) % Names.OBSERVER


## THE READY LINE's tiny form, where the short one is cut too: "" beside
## Pulse's word ("Now Pulse." is short enough), else "Tap the triangle."
func _ready_tiny(word: bool) -> String:
	return "" if word or _pulse_hidden() else I18n.t("Tap the triangle.")


## OBSERVER TAP: the sentence an Observer cell's accessible description
## ends with: the gesture and the Confirm key (KeyBindings, never typed). A
## spoken text, so it keeps the key on a touch phone too (spec 15.23: screen
## reader texts never change with key hints); "Tap it to pulse." only while
## Confirm has no key.
func observer_pulse_sentence() -> String:
	if not _key_accept.is_empty():
		return I18n.t("Tap it or press %s to pulse.") % _key_accept
	return I18n.t("Tap it to pulse.")


## Pulse's word came or went: a line that says how to send the wave (the
## ready line, THE HELP SENTENCE, a hint's) is written again in the form that
## matches the button.
func _on_pulse_word_changed() -> void:
	if _hud != null and (_plan_shown or hint_visible) and _can_edit():
		_set_plan_status()


## FOLLOW ME's wave moment line: the ready line where Pulse shows its word,
## else "Now tap the Observer to send this wave." (spoken: always the first).
func _follow_wave_line(written: bool = true) -> String:
	return _follow_wave_line_for(not written or _hud == null or _hud.pulse_word_shown())


func _follow_wave_line_for(word: bool) -> String:
	if word and not _pulse_hidden():
		return _ready_line_for(true)
	return PlanLines.send_now(session.grid.collectors.size() if session != null else 1, _streams_sent())


## The streams that leave on a level of one wave, 0 on a level of several
## waves (PlanLines.Facts.streams).
func _streams_sent() -> int:
	if session == null or session.turns_total != 1:
		return 0
	var streams: int = 0
	for source: LevelData.SourceDef in session.level.sources:
		if source.count_for_turn(0) > 0:
			streams += 1
	return streams


func _board_description() -> String:
	return I18n.t("%s by %s. %s move between cells.") % [
		I18n.tn("%d column", "%d columns", _grid_size.x) % _grid_size.x,
		I18n.tn("%d row", "%d rows", _grid_size.y) % _grid_size.y,
		KeyBindings.active().move_keys_text()]


## `key` while key hints show, "" while they are hidden (a touch phone with
## no key pressed yet, KeyHints, spec 15.23): for the written status texts,
## which then use their no-key form. Spoken texts keep the key.
func _shown_key(key: String) -> String:
	return key if Keycap.hints_shown() else ""


## Key hints came back (a key pressed on a touch phone): rewrite them.
func _on_key_hints_changed() -> void:
	_on_key_bindings_changed(&"")
	_fill_dialog_caps()


## Reads the key names the hints use from the current bindings.
func _refresh_key_texts() -> void:
	var bindings: KeyBindings = KeyBindings.active()
	_key_accept = bindings.label_for(KeyBindings.ACCEPT)
	_key_rotate = bindings.label_for(KeyBindings.ROTATE)
	_key_remove = bindings.label_for(KeyBindings.REMOVE)


## The player changed a key: every text that names one is written again.
func _on_key_bindings_changed(_action: StringName) -> void:
	_refresh_key_texts()
	if _hud != null:
		_hud.refresh_key_hints()
	_refresh_hint_note()
	if session == null:
		return
	accessibility_description = _board_description()
	_update_all_cell_a11y()
	if _cue_shown:
		_show_cue(false)
	elif _upright_shown:
		_show_upright_line(false)
	elif _miss_shown:
		_show_miss_line(false)
	elif not _notes_line.is_empty():
		pass  # NOTES ON THE BOARD: these lines name no key.
	elif _can_edit():
		_set_plan_status()


# ----------------------------------------------------------------------------
# Views and HUD
# ----------------------------------------------------------------------------

func _on_operators_changed() -> void:
	if session == null:
		return
	if _selected != NO_CELL and session.get_operator(_selected) == null:
		_selected = NO_CELL
	# RUNNING OUT: the armed type stays armed when its stock is used up.
	# GUIDE: the first placement of a try puts the glow out for good, by
	# any route (a removal does not light it again).
	if session.grid.operator_count() > 0:
		_guide_spent = true
		_guide_hold = false
	# RETRY: a changed board is no longer the one that missed; the cells'
	# notes go (_update_all_cell_a11y() below). The status line is the edit's.
	_miss_zones = []
	_refresh_par()
	_sync_operator_views(true)
	# A Tide's ghost still falling must not draw a sign the grid no longer has.
	if _particle_layer != null:
		_particle_layer.drop_remains_signs()
	_refresh_stock()
	_mark_preview_dirty()
	# FOLLOW ME: any change of the operators ends the animation; the marks
	# are those of the board as it stands now.
	_follow_cut()
	_follow_refresh()
	_recompute_hint()
	_update_all_cell_a11y()
	_refresh_selection()


func _sync_operator_views(_animated: bool) -> void:
	var wanted: Dictionary[Vector2i, OperatorBase] = {}
	for op: OperatorBase in session.operators_placed():
		wanted[op.pos] = op
	for pos: Vector2i in _op_views.keys():
		if not wanted.has(pos):
			var gone: OperatorView = _op_views[pos]
			_op_views.erase(pos)
			_operator_layer.remove_child(gone)
			gone.queue_free()
	for pos: Vector2i in wanted:
		var op: OperatorBase = wanted[pos]
		var view: OperatorView = _op_views.get(pos)
		if view == null:
			view = OperatorView.new()
			view.name = "Operator_%d_%d" % [pos.x, pos.y]
			_operator_layer.add_child(view)
			_op_views[pos] = view
		view.configure(op.type, op.dir, pos)
		view.wireframe = _wireframe
		view.selected = pos == _selected
		view.lifted = _dragging and pos == _press_cell
		_place_view(view)
	_stage_dirty = true


func _refresh_selection() -> void:
	for pos: Vector2i in _op_views:
		var view: OperatorView = _op_views[pos]
		view.selected = pos == _selected
		view.lifted = _dragging and pos == _press_cell
	if _hud != null:
		_hud.operator_tray.set_armed(_armed)
	if _overlay != null:
		_overlay.queue_redraw()
	_update_cell_a11y(_cursor)
	if _selected != NO_CELL:
		_update_cell_a11y(_selected)


func _refresh_stock() -> void:
	var remaining: Array[int] = []
	var totals: Array[int] = []
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		remaining.append(maxi(0, session.stock_remaining(op_type)))
		totals.append(session.grid.stock_total(op_type))
	_hud.operator_tray.set_stock(remaining, totals)


## Shows `delivered` (the replay's running totals, or the session's) against
## each Observer's need. During a replay the need is the one the wave began
## with (_shown_waiting); after it, the session's (spec 15.29), so the marks
## on the cells and the HUD rows change only once the replay is over. Each
## entry also gets "waits" (the Observer is a waiting one), which the HUD
## needs to reserve its row's width from the first wave.
func _refresh_zones(delivered: PackedInt32Array) -> void:
	var progress: Array[Dictionary] = session.zone_progress()
	for zone: Dictionary in progress:
		var index: int = zone.get("zone_index", 0)
		if index >= 0 and index < session.grid.collectors.size():
			zone["waits"] = session.grid.collectors[index].waiting
		if _replaying and index >= 0 and index < _shown_waiting.size():
			var required: int = zone.get("required", 0)
			zone["waiting"] = _shown_waiting[index]
			zone["need"] = required + _shown_waiting[index]
		if index >= 0 and index < delivered.size():
			var need: int = zone.get("need", 0)
			zone["delivered"] = delivered[index]
			# The one formula (GameTypes.zone_state()): the running totals
			# of a replay get the same three states as the session's.
			var state: StringName = GameTypes.zone_state(delivered[index], need)
			zone["state"] = state
			zone["met"] = state == GameTypes.ZONE_EXACT
	_hud.set_zones(progress)
	for zone: Dictionary in progress:
		var index: int = zone.get("zone_index", 0)
		if index < 0 or index >= session.grid.collectors.size():
			continue
		var cell: GridCell = _cells.get(session.grid.collectors[index].pos)
		if cell == null:
			continue
		cell.set_need(int(zone.get("need", 0)), int(zone.get("waiting", 0)))
		if index < delivered.size():
			cell.set_delivered(delivered[index])


## The neutral wave-end line of a wave whose waiting marks changed (spec
## 15.29), from `before` (the marks the wave began with) to the session's
## marks now: one sentence per Observer that changed, "O2 waits for you; it
## now asks for 6." or "You came back to O1; it now asks for 4."; "" when no
## mark changed (always after the last wave, which updates none).
func _waiting_line(before: PackedInt32Array) -> String:
	var sentences: PackedStringArray = PackedStringArray()
	for collector: LevelData.CollectorDef in session.grid.collectors:
		var index: int = collector.index
		var was: int = before[index] if index < before.size() else 0
		var now: int = session.zone_waiting(index)
		if now > was:
			sentences.append(I18n.t("%s waits for you; it now asks for %d.") % [Names.observer_tag(index), session.zone_need(index)])
		elif now < was:
			sentences.append(I18n.t("You came back to %s; it now asks for %d.") % [Names.observer_tag(index), session.zone_need(index)])
	return " ".join(sentences)


## The waiting marks a wave changed (spec 15.29), from `before` (the marks
## the wave began with; a missing entry is 0) to `after`: x = marks gained,
## y = marks lost, counted apart, so one Observer that waits and another
## that is fed in the same wave show both lines although their points cancel.
static func care_marks(before: PackedInt32Array, after: PackedInt32Array) -> Vector2i:
	var change: Vector2i = Vector2i.ZERO
	for i: int in after.size():
		var was: int = before[i] if i < before.size() else 0
		if after[i] > was:
			change.x += after[i] - was
		elif after[i] < was:
			change.y += was - after[i]
	return change


## The care line of a wave's score (spec 15.29) for `gained` and `lost`
## marks (care_marks()): "Waiting: -50" for marks gained, "Care: +50" for
## marks taken back, both when both happened, "" when the wave changed none.
## Calm, like a combo's line; never red.
static func care_line(gained: int, lost: int) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if gained > 0:
		parts.append(I18n.t("Waiting: -%d") % (gained * GameTypes.CARE_POINTS))
	if lost > 0:
		parts.append(I18n.t("Care: +%d") % (lost * GameTypes.CARE_POINTS))
	return BannerPlace.JOIN.join(parts)


## The spoken form of care_line(): whole sentences, "Waiting cost 50
## points." and "Care gave back 50 points."; "" when no mark changed.
static func care_spoken(gained: int, lost: int) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if gained > 0:
		var cost: int = gained * GameTypes.CARE_POINTS
		parts.append(I18n.tn("Waiting cost %d point.", "Waiting cost %d points.", cost) % cost)
	if lost > 0:
		var back: int = lost * GameTypes.CARE_POINTS
		parts.append(I18n.tn("Care gave back %d point.", "Care gave back %d points.", back) % back)
	return " ".join(parts)


## The gain the score display shows after a wave: the wave's points while
## the level runs (the raw score shows), and on the wave that ends the level
## the change of the score on screen, which is floored at 0 then (spec
## 15.29): `raw_after` is the unfloored score after the wave.
static func shown_gain(raw_after: int, score_gained: int, finished: bool) -> int:
	if not finished:
		return score_gained
	return maxi(0, raw_after) - (raw_after - score_gained)


func _refresh_turn_info() -> void:
	# The turn itself is the HUD's WaveIndicator, which the WavePacer drives.
	if session.is_finished:
		_hud.wave_indicator.set_wave_particles([], I18n.t("Waves"), I18n.t("No more waves."))
	else:
		_hud.wave_indicator.set_wave_particles(session.get_wave_preview())
	_hud.set_required_combos(level.required_combos, session.combo_ids_triggered)
	var wave_turn: int = session.turn_index
	if session.god_mode and session.turns_total > 0:
		wave_turn = session.turn_index % session.turns_total
	for source: LevelData.SourceDef in session.grid.sources:
		var cell: GridCell = _cells.get(source.pos)
		if cell != null:
			cell.set_next_count(-1 if session.is_finished else source.count_for_turn(wave_turn))


## The player's "Show controls early" setting (false without SettingsManager).
func _show_all_controls() -> bool:
	var node: Node = ThemePalette.settings()
	return node != null and bool(node.get("show_all_controls"))


## The player's "Auto-pulse timer" setting is Off (HudReveal hides the
## countdown on Pulse then; false without SettingsManager).
func _timer_off() -> bool:
	var node: Node = ThemePalette.settings()
	return node != null and StringName(str(node.get("auto_pulse_timer"))) == WavePacer.WaveClock.TIMER_OFF


## Whether the player has won this level before (a star saved); the par chip
## of a level that stars by pieces shows only after that (HudReveal).
func _won_before() -> bool:
	var saves: SaveScript = _saves()
	return saves != null and level != null and saves.get_stars(level.number) > 0


## PAR (spec 15.38): the number of operators on the board now.
func _operators_now() -> int:
	return session.grid.operator_count() if session != null else 0


## PAR: the count the chip shows now, the session's own (pieces at each
## pulse so far and the board now: GameSession.pieces_used()). A resume or a
## rewind rebuilds the session, so the count follows with no board state.
func par_used() -> int:
	return session.pieces_used() if session != null else 0


## PAR: the stored solution's count (ParCount.of_solution()).
func par_best() -> int:
	return session.par_best if session != null else ParCount.of_solution(level)


## PAR: writes the HUD's par chip again (HudReveal: from level 15 on score levels).
func _refresh_par() -> void:
	if _hud == null or _hud.par_chip == null or level == null:
		return
	_hud.par_chip.set_par(ParCount.label_for(level), par_used(), par_best(), level.total_stock(),
		session != null and session.outcome == GameTypes.OUTCOME_WIN)


## Everything in the HUD from the session's current state.
func _refresh_hud() -> void:
	var world_name: String = ""
	var levels: LevelsScript = _levels()
	if levels != null:
		world_name = levels.world_name(level.world)
	_hud.set_level_title(level.number, I18n.t_data(level.name), world_name)
	_hud.score_display.set_thresholds(level.star_2, level.star_3)
	_hud.score_display.set_score(session.score, false)
	_hud.score_display.set_multiplier(1)
	_hud.score_display.clear_gain()
	_hud.score_display.set_won(session.outcome == GameTypes.OUTCOME_WIN)
	_hud.set_entropy_visible(session.entropy_enabled)
	if session.entropy_enabled:
		_hud.entropy_gauge.configure(session.entropy)
	_backdrop.configure(session.entropy if session.entropy_enabled else null)
	_refresh_turn_info()
	_refresh_zones(_delivered_now())
	_refresh_stock()
	_refresh_par()
	# The controls this level introduces (HudReveal; every one with the
	# "Show controls early" setting). After the stock, which hides the tiles the
	# level does not offer, so the HUD lays out once with both.
	_hud.apply_reveal(HudReveal.shown_controls(level, _show_all_controls(), _timer_off(), _won_before()))
	if session.is_finished:
		_hud.set_mode(Hud.MODE_LOCKED)
	else:
		_hud.set_mode(Hud.MODE_PLAN)
	_hud.operator_tray.set_armed(_armed)


func _update_all_cell_a11y() -> void:
	_pick_text = "" if session == null else _pick_spoken()
	for pos: Vector2i in _cells:
		_update_cell_a11y(pos)
	_pick_text = ""


func _update_cell_a11y(pos: Vector2i) -> void:
	var cell: GridCell = _cells.get(pos)
	if cell == null or session == null:
		return
	var name_text: String = ""
	var description: String = ""
	# A pulse plays or the level is over: Confirm only skips, the other keys
	# do nothing, so no cell says what they do while planning.
	var planned: bool = not (_replaying or _ending or session.is_finished)
	var particles: Array[Particle] = []
	if _replaying:
		particles = _particle_layer.particles_in_cell(pos)
	var op: OperatorBase = session.get_operator(pos)
	if not particles.is_empty():
		name_text = "%s, %s" % [particles[0].describe(), cell.where()]
		if particles.size() > 1:
			var others: PackedStringArray = PackedStringArray()
			for index: int in range(1, particles.size()):
				others.append(particles[index].describe())
			description = I18n.tn("%d particle on this cell; also %s.", "%d particles on this cell; also %s.", particles.size()) % [
				particles.size(), ", ".join(others)] + " "
		if op != null:
			description += I18n.t("%s, piece facing %s.") % [Names.spoken(op.type), GameTypes.dir_word(op.dir)]
		else:
			description += "%s." % cell.describe_kind()
			# A source or collector still says what it does (collector
			# progress, the next wave) under its particles.
			var role: String = cell.describe_role()
			if not role.is_empty():
				description += " " + role
	elif op != null:
		name_text = op.describe()
		if pos == _selected:
			description += I18n.t("Selected.") + " "
		# THE TAP CYCLE: Confirm does what a tap does. The turn and remove
		# keys are named where they act on this piece (THE KEYS' PIECE): not
		# under a cursor that stands here while they act on another.
		var not_here: bool = pos == _cursor and _edit_target() != pos
		if not planned:
			pass
		elif not_here or _key_rotate.is_empty() and _key_remove.is_empty():
			description += I18n.t("%s turns it, and takes it away after up.") % _key_accept
		elif _key_remove.is_empty():
			description += I18n.t("%s turns it, and takes it away after up. %s rotates it.") % [_key_accept, _key_rotate]
		elif _key_rotate.is_empty():
			description += I18n.t("%s turns it, and takes it away after up. %s removes it.") % [_key_accept, _key_remove]
		else:
			description += I18n.t("%s turns it, and takes it away after up. %s rotates it, %s removes it.") % [_key_accept, _key_rotate, _key_remove]
		var cap_loss: int = _cap_marks.get(pos, 0)
		if cap_loss > 0 and planned:
			description += " " + I18n.t("This pulse would destroy %d here: a particle holds at most %d.") % [cap_loss, GameTypes.MAX_DENSITY]
	else:
		name_text = _cell_name(cell)
		description = cell.describe_role()
		if cell.kind == GameTypes.CellKind.COLLECTOR and planned and not board_ready() and _place_first_line().is_empty():
			# OBSERVER TAP: the Observer is a Pulse button too. (A ready one's
			# name says so already, _cell_name(); RETRY: not on an empty board
			# that refuses the pulse.)
			description = (description + " " + observer_pulse_sentence()).strip_edges()
		if cell.kind == GameTypes.CellKind.EMPTY and planned:
			var type: int = placing_type_at(pos)
			if _in_stock(type):
				description = I18n.t("Press %s to place the %s facing %s.") % [_key_accept, GameTypes.op_name(type), GameTypes.dir_word(place_facing())]
			elif type >= 0:
				# RUNNING OUT: a press here is refused; say how to go on.
				description = _no_stock_spoken(type)
			else:
				description = _pick_spoken() if _pick_text.is_empty() else _pick_text
	var notes: String = _mistake_notes(pos)
	if not notes.is_empty():
		description = (description + " " + notes).strip_edges()
	# RETRY: a missed Observer says how it missed while the board is the
	# one that missed.
	var miss: String = _miss_note(pos)
	if not miss.is_empty():
		description = (description + " " + miss).strip_edges()
	var hint_text: String = _hint_note(pos)
	if not hint_text.is_empty():
		description = (description + " " + hint_text).strip_edges()
	var follow_text: String = _follow_note(pos)
	if not follow_text.is_empty():
		description = (description + " " + follow_text).strip_edges()
	cell.set_accessibility(name_text, description)


# ----------------------------------------------------------------------------
# Plan-phase interaction
# ----------------------------------------------------------------------------

## THE KEYS' PIECE: the cell of the piece the turn and remove keys act on,
## NO_CELL for none. Only a piece that is marked on screen for the keys: the one
## on the cell they walked the cursor onto, else the one in the now frame, else
## the one on the cell of the board that has the focus. Never the piece touched
## last on another cell, and none at all while the focus is off the board and
## no frame stands on a piece (the tester's case: X on a ready Observer took a
## Kin two cells away).
func _edit_target() -> Vector2i:
	if session == null:
		return NO_CELL
	var on: Vector2i = _focused_cell()
	var walked_to: Vector2i = on if _cursor_walked and on == _cursor else NO_CELL
	for pos: Vector2i in [walked_to, follow_frame_cell(), on] as Array[Vector2i]:
		if pos != NO_CELL and session.get_operator(pos) != null:
			return pos
	return NO_CELL


func _activate_cell(pos: Vector2i) -> void:
	if not _can_edit() or not session.grid.in_bounds(pos):
		return
	var op: OperatorBase = session.get_operator(pos)
	if op != null:
		# THE TAP CYCLE (INPUT): no select step. A tap (or Confirm) turns the
		# piece clockwise and makes it the current one; the tap after up
		# takes it away.
		if op.dir == GameTypes.DIR_UP:
			remove_operator_at(pos, "cycle")
		else:
			rotate_operator_at(pos, true)
		return
	# OBSERVER TAP (spec 15.30 amendment 2026-12-12): a tap or Confirm on an
	# Observer fires the pulse exactly as Pulse does, armed or not.
	var piece: GridCell = _cells.get(pos)
	if piece != null and piece.kind == GameTypes.CellKind.COLLECTOR:
		# RETRY: no pulse from an empty board on a pieces level
		# (_pulse_by_player()).
		_pulse_by_player()
		return
	# With none left to place, a tap on an Emitter or a Barrier is a look, not
	# a placement: "Pick an empty cell." would ask for what cannot be done.
	var type: int = placing_type_at(pos)
	if type >= 0 and (_in_stock(type) or session.grid.cell_kind(pos) == GameTypes.CellKind.EMPTY):
		place_operator_at(pos, type)
		return
	if _selected != NO_CELL:
		_selected = NO_CELL
		_refresh_selection()
	_announce(_write_cell(pos))
	_log_add("press", {"on": _log_on(pos), "cell": ActionLog.cell(pos), "how": "tap"})


## A tap or a hold on a cell it cannot act on: what stands there in plain
## words (PlanLines, A LOOK; the spoken form, which it returns, is the cell's
## name and all that is known of it: on the web nothing else says the second
## part, WHAT A CELL SAYS). An empty cell has nothing to say for
## itself, so the line says what comes first: "Tap Kin [+] or Tide [-], then an
## empty cell.", or the plan status with one in hand, none left or follow me's
## guide line on it, which names the very piece.
func _write_cell(pos: Vector2i) -> String:
	var cell: GridCell = _cells.get(pos)
	if cell == null:
		return ""
	_update_cell_a11y(pos)
	var spoken: String = CursorSpeech.look_for(cell.accessibility_name, cell.accessibility_description)
	match session.grid.cell_kind(pos):
		GameTypes.CellKind.SOURCE:
			_write_line(PlanLines.emitter(GameTypes.particle_type_name(cell.source_type), cell.source_next_count, session.turns_total == 1), spoken)
			return spoken
		GameTypes.CellKind.COLLECTOR:
			# WHICH OBSERVER: this very one was tapped.
			var tag: String = _drawn_tag(cell.collector_index)
			var who: String = AttemptAnalysis.this_observer() if tag.is_empty() and session.grid.collectors.size() > 1 else tag
			var ring: Vector2i = cell.shown_count()
			_write_line(PlanLines.observer(who, cell.accepts_text(), ring.x, ring.y), spoken)
			return spoken
		GameTypes.CellKind.WALL:
			_write_line(PlanLines.barrier(), spoken)
			return spoken
	var facts: PlanLines.Facts = _plan_facts()
	if facts.in_hand >= 0 or facts.left.is_empty() or not _follow_guide().is_empty():
		_set_plan_status()
	else:
		_write_line(PlanLines.pick_first(facts), spoken)
		_plan_shown = true
	return spoken


## RETRY, NO PULSE FROM AN EMPTY BOARD: the pulse the player asks for (the
## Pulse button, the Pulse key, a tap or Confirm on an Observer). On a
## pieces level with nothing placed it does not fire: the calm line "Place a
## Kin first." is written and announced (no error, no refused edge, no log
## event: the action log has no "pulse" refusal; no try is counted) and it
## returns false. Otherwise it is start_pulse(). The countdown's auto-pulse,
## the debug tools and tests call start_pulse() itself, which never refuses
## for this.
func _pulse_by_player() -> bool:
	var first: String = _place_first_line()
	if first.is_empty():
		return start_pulse()
	_over_hint = true
	_set_status(first)
	_over_hint = false
	_announce(first)
	return false


## RETRY: "Place a Kin first." when a pulse the player asks for must not
## fire because the board of a pieces level is empty: the armed type, else
## the first type the level has in stock. "" when it may fire (a score
## level, a piece on the board, or nothing in stock to name).
func _place_first_line() -> String:
	if not _by_pieces() or session == null or session.grid.operator_count() > 0:
		return ""
	var type: int = _armed if _armed >= 0 else -1
	if type < 0:
		for op_type: int in GameTypes.OP_TYPE_COUNT:
			if session.stock_remaining(op_type) > 0:
				type = op_type
				break
	if type < 0:
		return ""
	var name: String = GameTypes.op_name(type)
	if type == GameTypes.OpType.MULTIPLIER:
		return I18n.t("Place an %s first.") % name
	return I18n.t("Place a %s first.") % name


func _rotate_target() -> void:
	if not _can_edit():
		return
	var target: Vector2i = _edit_target()
	if target != NO_CELL:
		# Wraps from up to right; never clears (THE TAP CYCLE is the tap's).
		rotate_operator_at(target)
	else:
		# An armed type is not turned: every placement faces right.
		_refuse_key(_key_rotate)
		_log_refuse("rotate", &"nothing_selected")


func _remove_target() -> void:
	if not _can_edit():
		return
	var target: Vector2i = _edit_target()
	if _key_emptied == _cursor and not _frame_takes_away():
		target = NO_CELL
	if target != NO_CELL:
		remove_operator_at(target, "key")
		_key_emptied = target if target == _cursor else NO_CELL
	else:
		_refuse_key(_key_remove)
		_log_refuse("remove", &"nothing_selected")


## The turn or the remove key (`key`) with no piece to act on: written, and
## said (A KEY THAT DOES NOTHING SAYS WHY), after the cell where that is if it
## still waits to be said.
func _refuse_key(key: String) -> void:
	var spoken: String = PlanLines.no_piece(key)[PlanLines.WHOLE]
	_write_line(PlanLines.no_piece(_shown_key(key)), spoken, true)
	if _cursor_speech.waits():
		_speak_cursor()
	_announce(spoken)


## THE KEYS' PIECE: true while the step on screen takes the framed piece from
## its cell (away, or to another cell).
func _frame_takes_away() -> bool:
	# Both plans use the same two words.
	return [FollowPlan.KIND_REMOVE, FollowPlan.KIND_MOVE].has(StringName(_step_on_screen().get("kind", &"")))


## THE KEYS' PIECE: true for an event that leaves the player at the piece the
## keys walked to: a turn of that piece, a refusal, the notes, the lesson
## closed again, and a hint that frames no cell (yet).
func _stays_on_walk(kind: String, extra: Dictionary) -> bool:
	match kind:
		"refuse", "rewind_refuse", "marks", "tut_close":
			return true
		"rotate":
			return extra.get("cell", []) == ActionLog.cell(_cursor)
		"hint":
			return follow_frame_cell() == NO_CELL
	return false


## The game itself gives the cursor's cell the focus. `say`: with THE PLACE
## LINE (CURSOR SPEECH) where the focus was elsewhere; false for a pointer, whose
## owner knows where it is.
func _focus_cursor(say: bool = true) -> void:
	var cell: GridCell = _cells.get(_cursor)
	if cell == null or not cell.is_inside_tree() or not cell.is_visible_in_tree():
		return
	var came: bool = not cell.has_focus()
	_silent_focus = true
	cell.grab_focus()
	_silent_focus = false
	if came and say and CursorSpeech.on_web() and not _place_due:
		_place_due = true
		_say_place.call_deferred()


## THE PLACE LINE (CURSOR SPEECH): "You are here: Empty cell, row 2, column
## 2.", after everything else this moment has to say. Put off once more
## (`settled`): Main gives the focus to the flag after a change of the language
## only when the board has asked for this.
func _say_place(settled: bool = false) -> void:
	if not settled:
		_say_place.call_deferred(true)
		return
	_place_due = false
	var cell: GridCell = _cells.get(_cursor)
	if cell == null or not cell.has_focus():
		return
	var line: String = CursorSpeech.line_for(cell.accessibility_name, _mistake_notes(_cursor))
	_announce(I18n.t("You are here: %s.") % line.trim_suffix("."))


func _focused_cell() -> Vector2i:
	if not is_inside_tree():
		return NO_CELL
	var owner_now: Control = get_viewport().gui_get_focus_owner()
	if owner_now is GridCell and owner_now.get_parent() == _grid:
		var cell: GridCell = owner_now
		return cell.grid_pos
	return NO_CELL


func _on_cell_activated(pos: Vector2i) -> void:
	if _replaying or _ending:
		skip_replay()
		return
	_activate_cell(pos)


func _on_cell_focus_entered(pos: Vector2i) -> void:
	var moved: bool = pos != _cursor
	_cursor = pos
	_cursor_walked = _cursor_walked or (moved and not _silent_focus)
	if moved:
		_key_emptied = NO_CELL
	# What it says of the keys is about where they are now.
	_update_cell_a11y(pos)
	_link_tab_order()
	_overlay.queue_redraw()
	_path_layer.queue_redraw()
	if not _silent_focus:
		# A REFUSAL ends when the keyboard cursor goes on to another cell.
		if pos != _refused_cell:
			_end_refusal()
		# THE LINES STAY TRUE: here the keys act on another piece, or on none.
		_keep_line_true(true)
		var events: GameEventsScript = _events()
		if events != null:
			events.ui_focus_moved.emit()
		if CursorSpeech.on_web():
			# CURSOR SPEECH (header): the page has no element for a cell.
			if _cursor_speech.moved():
				_speak_cursor()
		else:
			var notes: String = _mistake_notes(pos)
			if not notes.is_empty():
				_announce("%s: %s" % [_where(pos), notes])
		if moved:
			_note_follows_cursor(pos)
	else:
		_cursor_speech.cancel()


## CURSOR SPEECH (header): says the cursor cell's line (its name now, its
## notes after it).
func _speak_cursor() -> void:
	var cell: GridCell = _cells.get(_cursor)
	if cell == null:
		return
	_cursor_speaking = true
	_announce(CursorSpeech.line_for(cell.accessibility_name, _mistake_notes(_cursor)))
	_cursor_speaking = false


## CURSOR SPEECH (header): another line the game said takes the place of
## a cursor line that waits.
func _on_announced(_text: String) -> void:
	if not _cursor_speaking:
		_cursor_speech.heard()


func _on_cell_focus_exited() -> void:
	# CURSOR SPEECH: a line that waits belongs to the cell left; a move to
	# another cell asks again (focus_entered comes after this).
	_cursor_speech.cancel()
	_overlay.queue_redraw()
	_path_layer.queue_redraw()
	_on_focus_released.call_deferred()


## THE KEYS' PIECE: a cell lost the focus. Where nothing took it (the web addon
## releases it when Tab leaves the page) gui_focus_changed does not come.
func _on_focus_released() -> void:
	if is_inside_tree() and get_viewport().gui_get_focus_owner() == null:
		_on_focus_changed(null)


## THE KEYS' PIECE: the focus went to `to` (null: nowhere). Off the board the keys act on no
## piece but a framed one: what the cursor's piece says of them and the line
## on screen follow (THE LINES STAY TRUE). A cell of the board says so itself
## (_on_cell_focus_entered()).
func _on_focus_changed(to: Control) -> void:
	if not _built or session == null or (to is GridCell and to.get_parent() == _grid):
		return
	_update_cell_a11y(_cursor)
	_keep_line_true(true)


func _on_hud_focus_entered() -> void:
	if _silent_focus:
		return
	var events: GameEventsScript = _events()
	if events != null:
		events.ui_focus_moved.emit()


func _ui_pressed() -> void:
	var events: GameEventsScript = _events()
	if events != null:
		events.ui_pressed.emit()


func _on_pulse_pressed() -> void:
	if _replaying or _ending:
		skip_replay()
	else:
		_pulse_by_player()


func _on_hint_pressed() -> void:
	_ui_pressed()
	show_hint()


func _on_restart_pressed() -> void:
	_ui_pressed()
	_restart_by_player()


## The player starts again. Out of a try that is lost already
## (_try_is_lost()) this counts as a try not won for the help rules
## (TutorialPolicy: the moves shown after one, the tutorial after two): who
## sees "This try can't be won any more" and taps Restart needs that help as
## much as who plays the lost waves to their end. It is no finished try: no
## attempt, no result, nothing sent.
func _restart_by_player() -> void:
	var saves: SaveScript = _saves()
	if saves != null and _can_edit() and _try_is_lost():
		saves.note_fail(level_number)
	restart_level()


func _on_menu_pressed() -> void:
	_ui_pressed()
	_go_menu()


func _on_settings_pressed() -> void:
	_ui_pressed()
	_go_settings()


func _on_operator_chosen(op_type: int) -> void:
	_ui_pressed()
	TapGuard.answered()
	arm_operator(op_type)


func _go_menu() -> void:
	var events: GameEventsScript = _events()
	if events != null:
		events.navigate.emit(&"level_select", {"level_number": level_number})


## Main reopens the board with these params when the language changes
## (spec 15.22): the level and, mid-level, the resume state, as for Settings
## (the mistake markers of "Retry and show my mistakes" stay too, and their
## notes are written again in the new language). Once the level has ended
## (a change during the last replay, which is finished first, or during the
## end banner) the attempt is already recorded, so the params lead on to
## the result screen instead: {"screen": &"level_complete", "params": ...};
## after a miss on a pieces level the board plans again first (RETRY) and
## the params reopen the board with the pieces and the miss line.
func reload_params() -> Dictionary:
	if _replaying:
		skip_replay(false)
	if session != null and (session.is_finished or _ending):
		_begin_ending()
		if _retry_due():
			# RETRY: a miss on a pieces level: the board plans again, and the
			# new board comes back with the pieces and the miss line.
			_begin_retry(false)
		else:
			_navigated = true
			_end_left = 0.0
			return {"screen": &"level_complete", "params": _level_complete_params()}
	var params: Dictionary = {"level_number": level_number}
	if not _mistakes.is_empty():
		_add_mistakes_data(params)
	if session != null:
		_log_hand_over()
		params["resume"] = get_resume_state()
	return params


## Puts the focus on the HUD's language button (after a language change).
func focus_language_picker() -> void:
	if _hud != null and _hud.language_picker != null:
		var target: Control = _hud.language_picker.focus_target()
		if target != null and target.is_inside_tree():
			# A finger that chose a language gets no keyboard ring.
			target.grab_focus(not (InputMode.shared() as InputMode).is_keyboard())


func _go_settings() -> void:
	if _replaying:
		skip_replay(false)
	# RETRY: a miss on a pieces level ends in planning again, so the board
	# that comes back has the pieces and the miss line.
	if _retry_due():
		_begin_retry(false)
	var params: Dictionary = {"level_number": level_number}
	if session != null and not session.is_finished and not _ending:
		# The board that comes back shows no hint: it goes away here.
		hide_hint()
		_log_add("leave", {"to": "settings"})
		_log_hand_over()
		params["resume"] = get_resume_state()
	var events: GameEventsScript = _events()
	if events != null:
		events.navigate.emit(&"settings", {"return_to": &"game", "return_params": params})


# ----------------------------------------------------------------------------
# Keyboard
# ----------------------------------------------------------------------------

func _action(event: InputEvent, action: StringName) -> bool:
	return InputMap.has_action(action) and event.is_action_pressed(action)


func _unhandled_key_input(event: InputEvent) -> void:
	# The rewind key is the one key whose release matters (tap or hold).
	if _rewind_key_input(event):
		get_viewport().set_input_as_handled()
		return
	if not event.is_pressed() or event.is_echo():
		return
	if _action(event, &"ui_cancel"):
		# Consumed here; Main's own Escape fallback is for screens without one.
		if not handle_back():
			_go_menu()
		get_viewport().set_input_as_handled()
		return
	if _dialog_mode != DIALOG_NONE:
		# Only when no button has the focus: a focused button acts on Confirm
		# itself (on release), and the press still arrives here unconsumed.
		var focused: Control = get_viewport().gui_get_focus_owner()
		if _action(event, &"ui_accept") and not (focused is BaseButton and focused.is_visible_in_tree()):
			if _dialog_mode == DIALOG_TUTORIAL:
				_tutorial.next()
			else:
				_on_dialog_button_pressed()
			get_viewport().set_input_as_handled()
		return
	if _replaying or _ending:
		if _action(event, &"ui_accept") or _action(event, &"start_pulse"):
			skip_replay()
			get_viewport().set_input_as_handled()
		elif _action(event, KeyBindings.TUTORIAL):
			# Refused with the gentle line (spec 15.30).
			request_tutorial(&"key")
			get_viewport().set_input_as_handled()
		elif _action(event, &"restart_level"):
			# As the Restart button, which works here too.
			_restart_by_player()
			get_viewport().set_input_as_handled()
		return
	if session == null:
		return
	var handled: bool = true
	if _action(event, &"select_op_1"):
		_arm_from_key(GameTypes.OpType.ADDER)
	elif _action(event, &"select_op_2"):
		_arm_from_key(GameTypes.OpType.SUBTRACTOR)
	elif _action(event, &"select_op_3"):
		_arm_from_key(GameTypes.OpType.MULTIPLIER)
	elif _action(event, &"select_op_4"):
		_arm_from_key(GameTypes.OpType.DIVIDER)
	elif _action(event, &"rotate_operator"):
		_rotate_target()
	elif _action(event, &"remove_operator"):
		_remove_target()
	elif _action(event, &"start_pulse"):
		_pulse_by_player()
	elif _action(event, &"show_hint"):
		show_hint()
	elif _action(event, &"restart_level"):
		_restart_by_player()
	elif _action(event, KeyBindings.TUTORIAL):
		request_tutorial(&"key")
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _arm_from_key(op_type: int) -> void:
	arm_operator(op_type)
	# The next Enter should land on the grid, not on a HUD button.
	if _armed >= 0 and _focused_cell() == NO_CELL:
		_focus_cursor()


# ----------------------------------------------------------------------------
# Pointer (mouse and touch)
# ----------------------------------------------------------------------------

func _is_web_mobile() -> bool:
	return OS.has_feature("web_android") or OS.has_feature("web_ios")


## Spec 13.2: only the first finger counts. Returns true when this touch is the
## first finger's (and keeps _touch_index up to date): a press is taken when no
## finger is held or it is the held finger, a release only for the held finger.
func _take_touch(touch: InputEventScreenTouch) -> bool:
	if touch.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	if touch.pressed:
		if _touch_index != -1 and touch.index != _touch_index:
			return false
		_touch_index = touch.index
		return true
	if touch.index != _touch_index:
		return false
	_touch_index = -1
	return true


func _gui_input(event: InputEvent) -> void:
	# A tap on the empty part of the screen skips the replay too. Fingers are
	# tracked even when nothing is replaying, so a held one keeps others out.
	var first_finger: bool = false
	if event is InputEventScreenTouch:
		first_finger = _take_touch(event as InputEventScreenTouch)
	if not (_replaying or _ending) or (_hud != null and _hud.language_popup_open()):
		return
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT and button.device != InputEvent.DEVICE_ID_EMULATION:
			skip_replay()
			accept_event()
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed and first_finger:
			skip_replay()
			accept_event()


func _on_grid_gui_input(event: InputEvent) -> void:
	# Spec 13.2: only the first finger counts, drag distances are computed from
	# positions, and mouse events emulated from touches are ignored (the touch
	# itself is handled), as is mouse motion on mobile browsers. The first
	# finger is tracked by _take_touch(), whatever its index: browsers number
	# fingers their own way.
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if not _take_touch(touch):
			return
		if touch.pressed:
			_pointer_is_touch = true
			_pointer_press(touch.position)
		else:
			_pointer_release(touch.position, touch.canceled)
			# A finger does not hover: no highlight or ghost stays behind.
			_hover = NO_CELL
			_overlay.queue_redraw()
		_grid.accept_event()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if drag.index != _touch_index or drag.device == InputEvent.DEVICE_ID_EMULATION:
			return
		_pointer_move(drag.position)
		_grid.accept_event()
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				# The mouse takes the gesture over: a held finger no longer
				# drives or ends it.
				_touch_index = -1
				_pointer_is_touch = false
				_pointer_press(button.position)
			else:
				_pointer_release(button.position, button.canceled)
			_grid.accept_event()
		elif button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
			_pointer_secondary(button.position)
			_grid.accept_event()
	elif event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		if motion.device == InputEvent.DEVICE_ID_EMULATION or _is_web_mobile():
			return
		if not _pointer_down:
			_pointer_is_touch = false
		_pointer_move(motion.position)


func _on_grid_mouse_exited() -> void:
	if _hover != NO_CELL and not _pointer_down:
		_hover = NO_CELL
		_overlay.queue_redraw()


func _pointer_press(local: Vector2) -> void:
	# A tap beside the open list of languages closes it and does nothing else.
	# (It still counts as open here: a popup goes after the press.)
	if _hud != null and _hud.language_popup_open():
		return
	if _replaying or _ending:
		skip_replay()
		return
	# One finger at a time: while one slides a piece from the tray, another on
	# the board does nothing.
	if not _can_edit() or _tray_drag >= 0:
		return
	_end_banner()
	# FOLLOW ME: a press ends the animation (a drag logs nothing until its
	# release) and goes on as a press.
	_follow_cut()
	_pointer_down = true
	_pointer_pos = local
	_press_pos = local
	_press_cell = _cell_at_local(local)
	_press_time = 0.0
	_dragging = false
	_long_press_done = false
	_hover = _press_cell
	if _press_cell != NO_CELL:
		_cursor_tapped = true
		if _press_cell != _cursor:
			_cursor = _press_cell
			# THE KEYS' PIECE: no key has walked here.
			_cursor_walked = false
			_key_emptied = NO_CELL
		# Also on the cursor's own cell: the focus may be on a button of the
		# HUD (the flag, after a change of the language).
		if _focused_cell() != _cursor:
			_focus_cursor(false)
	_overlay.queue_redraw()


func _pointer_move(local: Vector2) -> void:
	if FingerScroll.taken(local):
		return
	_pointer_pos = local
	var cell: Vector2i = _cell_at_local(local)
	if _pointer_is_touch and not _pointer_down:
		cell = NO_CELL
	if cell != _hover:
		_hover = cell
		_overlay.queue_redraw()
	if not _pointer_down:
		return
	if not _dragging and not _long_press_done and _press_cell != NO_CELL and _can_edit():
		if session.get_operator(_press_cell) != null and local.distance_to(_press_pos) > DRAG_THRESHOLD:
			_dragging = true
			_selected = _press_cell
			_refresh_selection()
			_begin_drag_line()
	if _dragging:
		_overlay.queue_redraw()


## `canceled`: nothing was tapped or dropped; so also a touch the phone took
## away.
func _pointer_release(local: Vector2, canceled: bool) -> void:
	if not _pointer_down:
		return
	canceled = canceled or FingerScroll.taken(local)
	_pointer_down = false
	_pointer_pos = local
	var from: Vector2i = _press_cell
	var was_dragging: bool = _dragging
	_dragging = false
	if was_dragging:
		_refresh_selection()
		_end_drag_line()
		var target: Vector2i = _cell_at_local(local)
		if not canceled and target != NO_CELL and target != from:
			# A POINTER KEEPS ITS PIECE: the cursor goes where the piece goes
			# (before the move, whose line and descriptions are about it).
			if _can_edit() and session.get_operator(from) != null and session.move_code(from, target) == GameSession.GridManager.CODE_NONE:
				_cursor_goes_to(target)
			move_operator_to(from, target)
		elif not canceled and target == NO_CELL:
			_write_line(PlanLines.drop(), "", true)
			_announce(PlanLines.drop()[PlanLines.WHOLE])
			_log_refuse("move", &"outside")
	elif not canceled and not _long_press_done and from != NO_CELL:
		# A finger that rolls a little over the cell's edge still tapped it.
		if _cell_at_local(local) == from or local.distance_to(_press_pos) <= TAP_SLOP:
			_tap_cell(from)
	# A press that came to nothing may have taken the cursor off the keys' piece.
	_keep_line_true()
	_overlay.queue_redraw()


## A POINTER KEEPS ITS PIECE (THE KEYS' PIECE): the cursor and the focus go to
## `pos`, where the pointer is about to put its piece down, so the keys act on
## that piece next. No walk, and no place line: a pointer's owner knows where
## it is.
func _cursor_goes_to(pos: Vector2i) -> void:
	if not _cells.has(pos):
		return
	if pos != _cursor:
		_cursor = pos
		_cursor_walked = false
		_key_emptied = NO_CELL
	if _focused_cell() != _cursor:
		_focus_cursor(false)


func _pointer_secondary(local: Vector2) -> void:
	if not _can_edit():
		return
	var cell: Vector2i = _cell_at_local(local)
	if cell != NO_CELL and session.get_operator(cell) != null:
		remove_operator_at(cell, "secondary")
	elif _armed >= 0 or _selected != NO_CELL:
		_armed = -1
		_selected = NO_CELL
		_refresh_selection()
		_set_plan_status()
		_log_add("clear", {"how": "secondary"})


func _long_press(cell: Vector2i) -> void:
	if not _can_edit() or cell == NO_CELL:
		return
	if session.get_operator(cell) != null:
		remove_operator_at(cell, "hold")
		return
	_log_add("press", {"on": _log_on(cell), "cell": ActionLog.cell(cell), "how": "hold"})
	if not hint_visible and not _mistake_notes(cell).is_empty():
		_write_note(cell, true)
		return
	_announce(_write_cell(cell))


## A DRAG's words: "Drop it on an empty cell." while the piece is under the
## finger. A refusal ends here (a drag is the next action). Not over follow
## me's guide line or a hint, which say where this very piece goes.
func _begin_drag_line() -> void:
	_end_refusal()
	if _hold_line:
		# A quick drag right out of a hold: its words end here.
		_hold_line = false
		_return_line()
	if not hint_visible and _follow_guide().is_empty():
		_lend_line(PlanLines.drop())


## The drag is over: the line under its words comes back, and where that was
## the plan status it is written again for the piece just held (the current
## one now).
func _end_drag_line() -> void:
	_return_line()
	if _plan_shown and _can_edit():
		_set_plan_status()


## FROM THE TRAY (INPUT): a piece of `op_type` is under the pointer, at `at`
## (global).
func _on_tray_drag_moved(op_type: int, at: Vector2) -> void:
	if _tray_drag != op_type:
		if not _can_edit() or _pointer_down:
			return
		_end_banner()
		_follow_cut()
		_tray_drag = op_type
		_begin_drag_line()
	_tray_drag_at = _grid.get_global_transform().affine_inverse() * at
	_overlay.queue_redraw()


## FROM THE TRAY: let go at `at` (global): on a cell it is placed there (or
## refused as a tap would be), off the board it goes back.
func _on_tray_drag_ended(op_type: int, at: Vector2) -> void:
	if _tray_drag < 0:
		return
	_tray_drag = -1
	_end_drag_line()
	_overlay.queue_redraw()
	var cell: Vector2i = cell_at_position(at)
	if cell == NO_CELL or not _can_edit():
		return
	if _armed != op_type:
		arm_operator(op_type)
	# A POINTER KEEPS ITS PIECE: the cursor goes where the piece goes (before
	# the placement, whose line names the turn key for it). Not where it is
	# refused.
	if session.placement_code(op_type, cell) == GameSession.GridManager.CODE_NONE:
		_cursor_goes_to(cell)
	place_operator_at(cell, op_type)


## FROM THE TRAY: the type under the pointer now, -1 for none (tests).
func tray_drag_type() -> int:
	return _tray_drag


## A HOLD's words (phone audit G8): from the moment its ring shows
## (hold_ring_progress()) the line says what holding on does; let go or drift
## and the line under it comes back. The hold that completes writes its own
## (remove_operator_at()).
func _step_hold_line() -> void:
	var filling: bool = hold_ring_progress() >= 0.0
	if filling and not _hold_line:
		_hold_line = true
		_end_refusal()
		_lend_line(PlanLines.keep_holding())
	elif not filling and _hold_line:
		_hold_line = false
		if not _dragging:
			_return_line()


func _cancel_pointer() -> void:
	var was_dragging: bool = _dragging or _tray_drag >= 0
	_pointer_down = false
	_dragging = false
	_tray_drag = -1
	_long_press_done = false
	if was_dragging:
		_refresh_selection()
		_end_drag_line()
	if _overlay != null:
		_overlay.queue_redraw()


# ----------------------------------------------------------------------------
# Dialog (intro, hint, load error) and tutorial
# ----------------------------------------------------------------------------

## `body` is plain text (spoken, and the hidden "Text" label); `body_tokens`,
## when given, is the same text with key tokens, shown with keycaps.
func _show_dialog(mode: StringName, title: String, body: String, button_text: String, body_tokens: String = "") -> void:
	_cancel_pointer()
	if _dialog_mode == DIALOG_TUTORIAL:
		_dialog_mode = DIALOG_NONE
		_tutorial.close()
	_dialog_mode = mode
	# The Hint panel also leads back to the tutorial; Tab moves between the two.
	var offer_tutorial: bool = mode == DIALOG_HINT and _tutorial_has_steps()
	_dialog_tutorial_button.visible = offer_tutorial
	var other: NodePath = _dialog_button.get_path_to(_dialog_tutorial_button) if offer_tutorial else NodePath(".")
	_dialog_button.focus_next = other
	_dialog_button.focus_previous = other
	_dialog_button.focus_neighbor_bottom = other
	var main: NodePath = _dialog_tutorial_button.get_path_to(_dialog_button)
	_dialog_tutorial_button.focus_next = main
	_dialog_tutorial_button.focus_previous = main
	_dialog_tutorial_button.focus_neighbor_top = main
	_dialog_title.text = title
	_dialog_text.text = body
	_dialog_tokens = body_tokens if not body_tokens.is_empty() else body
	_fill_dialog_caps()
	_dialog_button.text = button_text
	_dialog_button.accessibility_name = button_text
	_dialog_button.accessibility_description = "%s. %s" % [title, body]
	_dialog.accessibility_name = title
	_dialog.accessibility_description = body
	_dialog.visible = true
	_fit_dialog_height()
	_dialog_panel.reset_size()
	if _dialog_button.is_inside_tree() and _dialog_button.is_visible_in_tree():
		_silent_focus = true
		_dialog_button.grab_focus()
		_silent_focus = false


## Portrait form (spec 15.25): a body text taller than the window leaves
## for the title and the buttons scrolls inside the dialog (its own scroll,
## by wheel or drag; screen readers read it whole), so the panel stays on
## screen. Elsewhere the text keeps its full height.
func _fit_dialog_height() -> void:
	if _dialog_caps == null:
		return
	_dialog_caps.fit_content = true
	_dialog_caps.scroll_active = false
	_dialog_caps.custom_minimum_size.y = 0.0
	if _hud == null or not _hud.is_portrait() or not _dialog.visible:
		return
	_dialog_caps.size = Vector2(_dialog_caps.custom_minimum_size.x, _dialog_caps.size.y)
	var content: float = float(_dialog_caps.get_content_height())
	var column: VBoxContainer = _dialog_caps.get_parent() as VBoxContainer
	var gap: float = float(column.get_theme_constant(&"separation"))
	var rest: float = 0.0
	for child: Node in column.get_children():
		var control: Control = child as Control
		if control != null and control != _dialog_caps and control.visible:
			rest += control.get_combined_minimum_size().y + gap
	var box: StyleBox = _dialog_panel.get_theme_stylebox(&"panel")
	var room: float = size.y - 32.0 - rest - (box.get_minimum_size().y if box != null else 0.0)
	if content > room:
		_dialog_caps.fit_content = false
		_dialog_caps.scroll_active = true
		_dialog_caps.custom_minimum_size.y = maxf(UiStyle.SIZE_TARGET, floorf(room))


## Draws the dialog text again (font scale, high contrast).
func _fill_dialog_caps() -> void:
	if _dialog_caps != null:
		Keycap.fill_rich_text(_dialog_caps, _dialog_tokens, 18)
		_fit_dialog_height()


func _close_dialog() -> void:
	if _dialog_mode == DIALOG_NONE or _dialog_mode == DIALOG_ERROR:
		return
	var was_tutorial: bool = _dialog_mode == DIALOG_TUTORIAL
	var was_intro: bool = _dialog_mode == DIALOG_INTRO
	_dialog_mode = DIALOG_NONE
	_dialog.visible = false
	if was_tutorial:
		_tutorial.close()
	_refresh_selection()
	_focus_cursor()
	_show_pulse_state()
	if was_intro:
		_say_opening()
	elif was_tutorial:
		# A pulse or another panel took it away: _on_tutorial_closed() is not asked.
		_say_goal()


## The player skipped or finished the tutorial: the grid is theirs at once.
func _on_tutorial_closed() -> void:
	if _dialog_mode != DIALOG_TUTORIAL:
		return
	_dialog_mode = DIALOG_NONE
	TapGuard.changed()
	_refresh_selection()
	_focus_cursor()
	_show_pulse_state()
	if session != null and not session.is_finished:
		var next: String = _plan_status(false)
		# NOTES ON THE BOARD: what the frames are, now that they show, or again
		# where that line stood behind the lesson.
		if _notes_line == NOTES_LINE_FRAMES:
			_notes_line_due()
		var of_notes: String = _maybe_notes_line(false)
		if not of_notes.is_empty():
			next = of_notes
		elif level.has_cue() and _board_untouched() and _follow_shown != session.turn_index:
			# THE CUE FIRST: on a board nothing has been done to yet the level's
			# "New: ..." line is what the player needs, not the plan status. Once
			# the wave's moves have been shown, it is the next step.
			_show_cue(false)
		else:
			_set_plan_status()
		_announce(I18n.t("Tutorial closed. %s") % next)
		_say_opening()
		_maybe_upright_line.call_deferred()


## True while nothing has been placed or fired in this try, and no miss
## line stands (RETRY).
func _board_untouched() -> bool:
	return session.turn_index == 0 and session.grid.operator_count() == 0 and _history.is_empty() and _miss_zones.is_empty()


func _on_dialog_tutorial_pressed() -> void:
	_ui_pressed()
	_close_dialog()
	_tutorial_by_player = true
	open_tutorial()
	_tutorial_by_player = false


## The HUD's Tutorial pill (spec 15.30).
func _on_tutorial_button_pressed() -> void:
	request_tutorial(&"button")


func _show_load_error(n: int) -> void:
	_grid_size = Vector2i.ZERO
	if _hud != null:
		_hud.set_level_title(n, I18n.t("not available"))
		_hud.set_required_combos([], [])
		_hud.score_display.set_thresholds(0, 0)
		_hud.score_display.set_score(0, false)
		_hud.score_display.set_multiplier(1)
		_hud.score_display.clear_gain()
		_hud.score_display.set_won(false)
		_hud.wave_indicator.set_wave_particles([] as Array[Dictionary])
		_hud.set_zones([])
		_hud.operator_tray.set_stock([0, 0, 0, 0], [0, 0, 0, 0])
		_hud.operator_tray.set_armed(-1)
		_hud.set_mode(Hud.MODE_LOCKED)
		_hud.set_entropy_visible(false)
		_backdrop.configure(null)
		_hud.set_status(I18n.t("Level %d could not be loaded.") % n, true)
	var body: String = I18n.t("Level %d could not be loaded. Its file is missing or contains errors.") % n
	_show_dialog(DIALOG_ERROR, I18n.t("Level not available"), body, I18n.t("Back to level select"))
	_announce(body)


func _on_dialog_button_pressed() -> void:
	_ui_pressed()
	if _dialog_mode == DIALOG_ERROR:
		_go_menu()
	else:
		_close_dialog()


func _on_dialog_gui_input(event: InputEvent) -> void:
	# A tap outside the panel closes the intro / hint.
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			_close_dialog()
			_dialog.accept_event()


# ----------------------------------------------------------------------------
# Predicted paths
# ----------------------------------------------------------------------------

func _mark_preview_dirty() -> void:
	_preview_dirty = true
	_hint_note_due = true
	_hint_note_wait = hint_note_quiet
	if _path_layer != null:
		_path_layer.queue_redraw()
	if _overlay != null:
		# The stream badges are drawn there (THE STREAM).
		_overlay.queue_redraw()


func _ensure_preview() -> void:
	if _preview_dirty:
		_update_preview()


func _update_preview() -> void:
	_preview_dirty = false
	_preview_count += 1
	_forecast = []
	_board_ready = false
	_preview_outcome = GameTypes.OUTCOME_NONE
	_path_segments.clear()
	_path_ends.clear()
	_heat.clear()
	var caps_before: Dictionary[Vector2i, int] = _cap_marks
	_cap_marks = {}
	if _path_layer != null:
		_path_layer.queue_redraw()
	if _overlay != null:
		# The stream badges are drawn there (THE STREAM).
		_overlay.queue_redraw()
	if session == null or session.is_finished or _replaying or _ending:
		_refresh_cap_cells(caps_before)
		return
	var result: TurnResult = session.preview_pulse()
	if result == null:
		_refresh_cap_cells(caps_before)
		return
	_forecast = session.fill_after(result)
	_board_ready = session.would_win(result)
	_preview_outcome = result.outcome
	_preview_chaos = result.chaos_after
	if session.entropy_enabled:
		# While planning, the gauge and the background show where this pulse
		# would leave chaos (spec 15.13).
		_hud.entropy_gauge.set_predicted(result.chaos_after)
		_backdrop.set_chaos(result.chaos_after)
	var types: Dictionary[int, int] = {}
	# Each pair of cells is one line: the index of its segment.
	var seen: Dictionary[Vector4i, int] = {}
	# The cell each particle was in before the one it is in now (LOST MARKS).
	var came_from: Dictionary[int, Vector2i] = {}
	# Those of the last step, for what a loop ends with (hundreds at once).
	var timed_out: Dictionary[int, Vector2i] = {}
	for step: Array in result.steps:
		for event: Dictionary in step:
			var kind: StringName = event["t"]
			match kind:
				&"spawn":
					var spawn_id: int = event["id"]
					var spawn_type: int = event["type"]
					var spawn_pos: Vector2i = event["pos"]
					types[spawn_id] = spawn_type
					_heat[spawn_pos] = _heat.get(spawn_pos, 0) + 1
				&"operate":
					var outputs: Array = event["outputs"]
					for snapshot: Dictionary in outputs:
						var out_id: int = snapshot["id"]
						var out_type: int = snapshot["type"]
						types[out_id] = out_type
					var destroyed: int = TutorialDemo.discarded_density(event)
					if destroyed > 0:
						var cap_pos: Vector2i = event["pos"]
						_cap_marks[cap_pos] = _cap_marks.get(cap_pos, 0) + destroyed
				&"move":
					var move_id: int = event["id"]
					var previous: Vector2i = event["from"]
					var path: Array = event["path"]
					for entered: Vector2i in path:
						var inside: bool = session.grid.in_bounds(entered)
						if inside:
							_heat[entered] = _heat.get(entered, 0) + 1
						var key: Vector4i = Vector4i(previous.x, previous.y, entered.x, entered.y)
						var segment_type: int = types.get(move_id, 0)
						if seen.has(key):
							var shared: Array[int] = _path_segments[seen[key]]["types"]
							if not shared.has(segment_type):
								shared.append(segment_type)
						elif _path_segments.size() < MAX_PATH_SEGMENTS:
							seen[key] = _path_segments.size()
							var first_type: Array[int] = [segment_type]
							_path_segments.append({"from": previous, "to": entered, "type": segment_type, "types": first_type, "exit": not inside})
						came_from[move_id] = previous
						previous = entered
				&"collect":
					var collect_pos: Vector2i = event["pos"]
					var collect_id: int = event.get("id", -1)
					_path_ends.append({"pos": collect_pos, "kind": &"collect", "from": came_from.get(collect_id, collect_pos)})
				&"lost":
					var lost_pos: Vector2i = event["pos"]
					var lost_id: int = event.get("id", -1)
					var lost_from: Vector2i = came_from.get(lost_id, lost_pos)
					if event["reason"] == GameTypes.LOST_TIMEOUT:
						# A loop: the piece it ends at may have made it just now.
						if timed_out.is_empty():
							timed_out = StreamPaths.ways_into(step)
						lost_from = lost_pos - timed_out.get(lost_id, Vector2i.ZERO)
					_path_ends.append({"pos": lost_pos, "kind": &"lost", "from": lost_from})
	_refresh_cap_cells(caps_before)
	# READY: Pulse's halo follows the forecast as soon as it is computed.
	if _built and _hud != null:
		_show_pulse_state()


## The density the upcoming pulse would destroy by the cap of 9, per operator
## cell (CAP LOSS in the header; for tests and the cell descriptions).
func cap_marks() -> Dictionary[Vector2i, int]:
	_ensure_preview()
	return _cap_marks.duplicate()


## Writes the descriptions of the cells whose predicted cap loss changed.
func _refresh_cap_cells(before: Dictionary[Vector2i, int]) -> void:
	var changed: Dictionary[Vector2i, bool] = {}
	for pos: Vector2i in before:
		if _cap_marks.get(pos, 0) != before[pos]:
			changed[pos] = true
	for pos: Vector2i in _cap_marks:
		if before.get(pos, 0) != _cap_marks[pos]:
			changed[pos] = true
	for pos: Vector2i in changed:
		_update_cell_a11y(pos)


## The words for `destroyed` density over the cap: "9 at most: 5 lost".
static func cap_word(destroyed: int) -> String:
	return I18n.t("%d at most: %d lost") % [GameTypes.MAX_DENSITY, destroyed]


## The same where there is no room for them: "5 lost".
static func cap_word_short(destroyed: int) -> String:
	return I18n.t("%d lost") % destroyed


func _draw_paths() -> void:
	_draw_path_lines()
	# FOLLOW ME, THE NOW FRAME: the next step's solid frame, whatever has the
	# focus, last on the path layer: over the streams, UNDER the operator
	# pills, so a pill and its facing chevron on the framed cell stay whole
	# over the frame's dark backing (2026-12-12: the backing on the Overlay
	# cut the chevron of a Kin facing left, "[ +"). The marks' ghost pill and
	# tick and the cursor ring are on the Overlay, over it.
	if session != null and _grid_size.x > 0 and _can_edit():
		FollowMarks.draw_frame(_path_layer, _follow_frame, _cell_size, follow_form(), cursor_ring_width(), _reduced())


func _draw_path_lines() -> void:
	if session != null and _grid_size.x > 0:
		_draw_sockets(_path_layer)
	if session == null or _replaying or _ending or session.is_finished:
		return
	_ensure_preview()
	var layer: Control = _path_layer
	var cell: float = _cell_size
	if _show_heatmap:
		var count_size: int = maxi(8, roundi(cell * 0.2))
		for pos: Vector2i in _heat:
			var visits: int = _heat[pos]
			var heat: float = clampf(float(visits) / 8.0, 0.0, 1.0)
			var color: Color = Color(1.0, 0.85, 0.2).lerp(Color(1.0, 0.15, 0.1), heat)
			layer.draw_rect(_cell_rect(pos).grow(-1.0), Color(color.r, color.g, color.b, 0.18 + 0.4 * heat), true)
			ThemePalette.draw_text_centered(
				layer, _cell_rect(pos).position + Vector2(cell * 0.82, cell * 0.16), str(visits), count_size, Color.WHITE, 3)
	if not _show_paths:
		return
	# THE STREAM (header): every line, arrow head and cross in one list.
	var high_contrast: bool = ThemePalette.high_contrast()
	var width: float = STREAM_WIDTH_HC if high_contrast else STREAM_WIDTH
	var dash: float = _stream_dash()
	var alpha: float = 1.0 if high_contrast else STREAM_ALPHA
	var marks: Dictionary = _path_marks()
	var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(layer))
	# A dark line under every dash, so the stream reads on glass cells and on
	# the entropy patterns alike.
	var under: Color = Color(0.0, 0.0, 0.0, STREAM_UNDER_ALPHA)
	var lines: Array[Dictionary] = []
	for line: Dictionary in marks[&"lines"] as Array[Dictionary]:
		if (line[&"types"] as Array[int]).size() == 1:
			lines.append(line)
	var shared: Array[Dictionary] = []
	for lane: Array[Dictionary] in marks[&"shared"] as Array[Array]:
		shared.append_array(lane)
	for line: Dictionary in lines:
		var ends: PackedVector2Array = line[&"ends"]
		mesh.dashes(ends[0], ends[1], under, width + 2.0, dash, dash)
	for bit: Dictionary in shared:
		if not (bit[&"head"] as bool):
			var ends: PackedVector2Array = bit[&"ends"]
			mesh.segment(ends[0], ends[1], under, width + 2.0)
	var head_length: float = _arrow_length()
	var head_width: float = maxf(cell * StreamPaths.ARROW_WIDTH, StreamPaths.ARROW_WIDTH_LEAST)
	for line: Dictionary in lines:
		var ends: PackedVector2Array = line[&"ends"]
		var tint: Color = _stream_color((line[&"types"] as Array[int])[0], alpha)
		mesh.dashes(ends[0], ends[1], tint, width, dash, dash)
		var middle: Vector2 = line[&"arrow"]
		if middle != Vector2.INF:
			var way: Vector2 = (ends[1] - ends[0]).normalized()
			mesh.arrow(middle + way * head_length * 0.5, way, head_length, head_width, tint)
	for bit: Dictionary in shared:
		var ends: PackedVector2Array = bit[&"ends"]
		var tint: Color = _stream_color(bit[&"type"] as int, alpha)
		if bit[&"head"] as bool:
			mesh.arrow(ends[1], ends[1] - ends[0], head_length, head_width, tint)
		else:
			mesh.segment(ends[0], ends[1], tint, width)
	for box: Rect2 in marks[&"discs"] as Array[Rect2]:
		mesh.disc(box.get_center(), box.size.x * 0.5, UiStyle.color(&"board.bg"))
	var over: Array[Rect2] = marks[&"over"]
	for box: Rect2 in marks[&"crosses"] as Array[Rect2]:
		if not over.has(box):
			_add_cross(mesh, box)
	mesh.draw(layer)


## THE STREAM: a type's colour on its line.
static func _stream_color(type: int, alpha: float) -> Color:
	return Color(ThemePalette.particle_color(type).lightened(0.25), alpha)


## THE STREAM: the length of a dash, and of the gap after it.
func _stream_dash() -> float:
	return maxf(3.0, _cell_size * 0.07)


## THE STREAM: the length of an arrow head on a line.
func _arrow_length() -> float:
	return maxf(_cell_size * StreamPaths.ARROW_LENGTH, StreamPaths.ARROW_LENGTH_LEAST)


## LOST MARKS: a cross that fills `box`, on a dark one a little larger.
func _add_cross(mesh: LineMesh, box: Rect2) -> void:
	var reach: float = box.size.x * 0.5
	var width: float = StreamPaths.cross_line(_cell_size, ThemePalette.high_contrast()) * minf(1.0, reach / lost_mark_reach())
	mesh.cross(box.get_center(), reach - width * 0.5 + 0.75, Color(0.0, 0.0, 0.0, 0.7), width + 2.0)
	mesh.cross(box.get_center(), reach - width * 0.5, ThemePalette.danger(), width)


## THE STREAM, LOST MARKS, CAP LOSS (header): everything the plan draws over
## the cells, placed again only when the plan, the follow marks, the keyboard
## cursor, the cell size, the look or the HUD's own parts changed (its rectangles are read
## live): `lines` [{ends: two points, types, arrow: its head's middle or
## Vector2.INF}], `crosses` [their boxes], `over` [those of them that reach
## over a piece, drawn on the Overlay], `discs` [the boxes of the dark
## discs under those that stand on an Observer's ring], `plates`
## (stream_badges() with `rect` in px and `text`), `notes` [{text, px, rect,
## pos, tail: its two ends, or empty}]. In the path layer's
## coordinates. Tells each Emitter whether its stream carries its count
## (GridCell.stream_plate).
func _path_marks() -> Dictionary:
	_ensure_preview()
	var hud: Array[Rect2] = _hud_rects()
	var key: Array = [_preview_count, _cell_size, _grid_size, get_global_rect(), hud, _follow_keep_off().keys(), _follow_open_cells().keys(),
		_follow_marked_cells().keys(), _note_cells().keys(), follow_frame_cell(), _cursor_ring_cell(_focused_cell()), ThemePalette.high_contrast(), ThemePalette.font_size(12), I18n.language()]
	if key != _marks_key or _marks.is_empty():
		_marks_key = key
		# The Observers' forecast first: what is drawn up to one keeps off the
		# spill of one that gets too many (GridCell.lane_reach()).
		_feed_observer_cells()
		_marks = _place_path_marks(hud)
	return _marks


func _place_path_marks(hud: Array[Rect2]) -> Dictionary:
	var cell: float = _cell_size
	var out: Dictionary = {}
	var sides: Array[Vector2] = StreamPaths.lanes(_path_segments)
	var shift: float = StreamPaths.lane_offset(cell)
	var frame: Vector2i = follow_frame_cell()  # a hint's too (VISUAL HINT)
	var keep_off: Dictionary[Vector2i, bool] = _follow_keep_off()
	keep_off.merge(_note_cells())
	# What the crosses keep off, and which of those cells wait for a piece: a
	# stream behind one ends there. A cell that holds a piece does not, also
	# with the now frame round it: the streams of that piece run on.
	var marked: Dictionary[Vector2i, bool] = _follow_marked_cells()
	var waiting: Dictionary[Vector2i, bool] = {}
	for pos: Vector2i in marked:
		if not session.grid.has_operator(pos):
			waiting[pos] = true
	marked.merge(_note_cells())
	# The cells the lines stop at: the ghosts that stand, the notes' frames.
	var open: Dictionary[Vector2i, bool] = _follow_open_cells()
	open.merge(_note_cells())
	var room: Rect2 = _lost_mark_room()
	# The counts first: an Emitter whose stream carries one may leave its own
	# out, which gives its orb and its path more room.
	var plates: Array[Dictionary] = _place_stream_plates(sides, keep_off)
	out[&"plates"] = plates
	var taken: Array[Rect2] = []
	var plated: Dictionary[int, bool] = {}
	for plate: Dictionary in plates:
		taken.append(plate[&"rect"] as Rect2)
		plated[plate["source"] as int] = true
	for cell_pos: Vector2i in _cells:
		var emitter: GridCell = _cells[cell_pos]
		if emitter.kind == GameTypes.CellKind.SOURCE and emitter.stream_plate != plated.has(emitter.source_index):
			emitter.stream_plate = plated.has(emitter.source_index)
			emitter.queue_redraw()
	# The lines, cut back to what their cells draw.
	var index: Dictionary[Vector4i, int] = {}
	var ends: Array[PackedVector2Array] = []
	var ways: Array[Vector2] = []
	for i: int in _path_segments.size():
		var from: Vector2i = _path_segments[i]["from"]
		var to: Vector2i = _path_segments[i]["to"]
		index[Vector4i(from.x, from.y, to.x, to.y)] = i
		var way: Vector2 = Vector2(to - from)
		ways.append(way)
		var lane: Vector2 = sides[i] * shift
		var start: Vector2 = _cell_center(from) + lane
		var length: float = cell * (0.5 if _path_segments[i]["exit"] else 1.0)
		# Several types in one lane: each dash whole beside a piece, none of
		# its share under it (THE STREAM).
		var tuck: float = StreamPaths.PILL_TUCK if (_path_segments[i]["types"] as Array[int]).size() < 2 else 0.0
		var tail: float = 0.0 if _path_segments[i]["exit"] else _line_stop(to, -way, lane, frame, open, tuck)
		ends.append(StreamPaths.line_ends(start, start + way * length, _line_stop(from, way, lane, frame, open, tuck), tail))
	# The crosses, each where its own stream ends, on a free place.
	var crosses: Array[Rect2] = []
	var over: Array[Rect2] = []
	var discs: Array[Rect2] = []
	var half: float = lost_mark_reach()
	var near: Callable = func(box: Rect2) -> bool: return _mark_place_free(box, room, hud, taken, marked)
	var free: Callable = func(box: Rect2) -> bool: return _off_the_edges(box, marked) and near.call(box)
	var fed: Dictionary[Vector4i, bool] = {}
	for mark: Dictionary in _path_ends:
		if mark["kind"] == &"collect":
			var fed_from: Vector2i = mark["from"]
			var fed_at: Vector2i = mark["pos"]
			fed[Vector4i(fed_from.x, fed_from.y, fed_at.x, fed_at.y)] = true
	var crossed: Dictionary[Vector4i, bool] = {}
	var past: Dictionary[Vector4i, bool] = {}
	for mark: Dictionary in _path_ends:
		if mark["kind"] != &"lost":
			continue
		var pos: Vector2i = mark["pos"]
		var from: Vector2i = mark.get("from", pos)
		var key: Vector4i = Vector4i(from.x, from.y, pos.x, pos.y)
		if crossed.has(key):
			continue
		crossed[key] = true
		var way: Vector2 = Vector2(pos - from)
		var lane: Vector2 = sides[index[key]] * shift if index.has(key) else Vector2.ZERO
		var view: GridCell = _cells.get(pos)
		var spots: Array[Rect2] = []
		var stops: Array[Rect2] = []
		var cross: Rect2 = Rect2()
		if view == null:
			var edge: Vector2 = _cell_center(from) + lane + way * cell * 0.5
			spots = StreamPaths.exit_spots(edge, way, cell, half, StreamPaths.room_past(edge, way, room, hud))
			var before: Vector2i = from * 2 - pos
			var into: Vector4i = Vector4i(before.x, before.y, from.x, from.y)
			if session.grid.cell_kind(from) == GameTypes.CellKind.SOURCE and index.has(into):
				stops = _emitter_spots(from, way, lane, StreamPaths.first_free(spots, free) >= 0, room, hud, taken, marked, frame, open)
				if stops.is_empty():
					past[key] = true
			if not stops.is_empty():
				# Out through an Emitter at the edge of the board, whose picture
				# hides the rest of the line: lost before it.
				if index.has(key):
					ends[index[key]] = PackedVector2Array()
				if crossed.has(into):
					continue
				crossed[into] = true
				key = into
				pos = from
				from = before
				view = _cells[pos]
		var center: Vector2 = _cell_center(pos) + lane
		var refused: bool = view != null and view.kind == GameTypes.CellKind.COLLECTOR and way != Vector2.ZERO
		if refused:
			cross = _refused_cross(pos, way, lane, fed.has(key), free, room, hud, taken, marked)
		elif view != null and view.kind != GameTypes.CellKind.WALL:
			spots = stops if not stops.is_empty() else _loop_spots(pos, way, lane, frame, open)
		var nowhere: bool = refused and not cross.has_area()
		var squeezed: bool = nowhere
		if not spots.is_empty():
			# Out of the board at a piece's tip, or a loop between pieces, which
			# also keeps off the streams that cross it.
			var at_piece: bool = view != null or session.grid.has_operator(from)
			var by_tips: Callable = func(box: Rect2) -> bool: return _off_the_edges(box, marked) and _tip_place_free(box, room, hud, taken, marked)
			var first: Callable = free if view == null else func(box: Rect2) -> bool: return _off_the_crossing(box, way, ways, ends) and by_tips.call(box) as bool
			var at: int = StreamPaths.first_free(spots, first)
			if at < 0 and at_piece:
				at = StreamPaths.first_free(spots, by_tips)
			squeezed = at < 0
			if squeezed:
				# Then the first place that lies on nothing but such an edge.
				at = StreamPaths.first_free(spots, near)
			if at < 0 and at_piece:
				at = StreamPaths.first_free(spots, func(box: Rect2) -> bool: return _off_the_edges(box, marked) and _over_place_free(box, room, hud, taken, marked))
			nowhere = at < 0 and at_piece
			# The last resort: in the last cell, never out on the HUD.
			cross = spots[at] if at >= 0 else StreamPaths.box(keep_mark_in(spots[1].get_center(), half, room), half)
		elif not refused:
			cross = StreamPaths.box(center, half)
		# The line ends at a cross on its lane, also one that stands a cell
		# back; a cross beside it leaves the line whole.
		var cut: Dictionary[int, PackedVector2Array] = {}
		var reach: float = cross.size.x * 0.5
		if way != Vector2.ZERO and index.has(key) and absf((cross.get_center() - center).cross(way)) <= reach + StreamPaths.TOUCH_PX * 0.5:
			var stop: Vector2 = cross.get_center() - way * (reach + StreamPaths.CROSS_GAP)
			var step: Vector2i = pos - from
			var at_from: Vector2i = from
			while index.has(Vector4i(at_from.x, at_from.y, at_from.x + step.x, at_from.y + step.y)):
				var i: int = index[Vector4i(at_from.x, at_from.y, at_from.x + step.x, at_from.y + step.y)]
				cut[i] = StreamPaths.cut_at(ends[i], way, stop)
				if (stop - _cell_center(at_from)).dot(way) >= 0.0:
					break
				at_from -= step
			# A loop has gone on along it before: a gap round the cross.
			var on: int = index.get(Vector4i(pos.x, pos.y, pos.x + step.x, pos.y + step.y), -1)
			if on >= 0 and ends[on].size() == 2:
				cut[on] = StreamPaths.line_ends(ends[on][0], ends[on][1], (cross.get_center() - ends[on][0]).dot(way) + reach + StreamPaths.CROSS_GAP, 0.0)
			# Right between two pieces it stands in both lanes.
			var back: int = index.get(Vector4i(pos.x, pos.y, from.x, from.y), -1)
			if back >= 0 and is_zero_approx((cross.get_center() - _cell_center(pos)).cross(way)):
				cut[back] = PackedVector2Array()
		var behind: Array[int] = _behind_mark(waiting, pos, pos - from, index)
		if not behind.is_empty():
			# Behind a cell that waits for a piece a cross with nothing that
			# leads to it, or squeezed in before it, would read as a mark on
			# that cell: "wrong" beside "tap here". The stream ends there
			# then, and the frame or the ghost says what to do. The line
			# runs on until the ghost that comes up there stands.
			var waits: Vector2i = _path_segments[behind[-1]]["from"]
			var led: float = 0.0
			for i: int in behind:
				var bit: PackedVector2Array = cut.get(i, ends[i])
				led += bit[0].distance_to(bit[1]) if bit.size() == 2 else 0.0
			var leads: bool = led >= cell * StreamPaths.LED_LEAST or session.grid.has_operator(waits)
			if squeezed or not leads or (cross.get_center() - _cell_center(waits)).dot(way) < cell * 0.5:
				if waits == frame or open.has(waits):
					for i: int in behind:
						ends[i] = PackedVector2Array()
				continue
		if nowhere:
			# Between the tip of a piece in the top row and the gauge, or two
			# pieces with no gap at all: no cross rather than one that lies on
			# a number, a sign or the HUD.
			continue
		for i: int in cut:
			ends[i] = cut[i]
		crosses.append(cross)
		taken.append(cross)
		if not _tips_clear(cross, 0.0) or _under_cursor_ring(cross):
			over.append(cross)
		var disc: float = _disc_reach(cross, pos)
		if disc > 0.0:
			discs.append(StreamPaths.box(cross.get_center(), disc))
	out[&"discs"] = discs
	out[&"crosses"] = crosses
	out[&"past"] = past
	out[&"over"] = over
	var lines: Array[Dictionary] = []
	for i: int in ends.size():
		if ends[i].size() != 2:
			continue
		var start: Vector2 = _cell_center(_path_segments[i]["from"] as Vector2i) + sides[i] * shift
		lines.append({&"ends": ends[i], &"types": _path_segments[i]["types"], &"arrow": StreamPaths.arrow_middle(ends[i], start, start + ways[i] * cell, _arrow_length())})
	out[&"shared"] = _shared_lanes(ends)
	out[&"lines"] = lines
	out[&"notes"] = _place_cap_notes(lines, room, hud, taken, keep_off)
	return out


## THE STREAM: the lanes that carry several types (StreamPaths.shared_lane()),
## `ends` the drawn line of each segment: [[{&"ends": two points, &"type",
## &"head": an arrow head's back and tip}]], each lane in its order.
func _shared_lanes(ends: Array[PackedVector2Array]) -> Array[Array]:
	var out: Array[Array] = []
	for run: PackedInt32Array in StreamPaths.shared_runs(_path_segments, ends):
		var types: Array[int] = (_path_segments[run[0]]["types"] as Array[int]).duplicate()
		types.sort()
		var from: Vector2 = ends[run[0]][0]
		var to: Vector2 = ends[run[-1]][1]
		var way: Vector2 = (to - from).normalized()
		var lane: Array[Dictionary] = []
		for bit: Dictionary in StreamPaths.shared_lane(from.distance_to(to), run.size(), _arrow_length(), types.size(), _stream_dash()):
			lane.append({&"ends": PackedVector2Array([from + way * (bit[&"from"] as float), from + way * (bit[&"to"] as float)]), &"type": types[bit[&"turn"] as int], &"head": bit[&"head"]})
		out.append(lane)
	return out


## LOST MARKS: the boxes for the cross of a loop that ends in the cell `pos`
## (StreamPaths.loop_spots()), into which its lane, `lane` px off the middle,
## goes `way`; `frame` and `open` as _line_stop() has them.
func _loop_spots(pos: Vector2i, way: Vector2, lane: Vector2, frame: Vector2i = NO_CELL, open: Dictionary[Vector2i, bool] = {}) -> Array[Rect2]:
	var reach: float = _line_stop(pos, -way, lane, frame, open, 0.0)
	if session.grid.has_operator(pos):
		reach += OperatorView.edge_width(_cell_size, true) * 0.5
	var emitters: Array[int] = []
	for at: Vector2i in [pos, pos - Vector2i(way)]:
		emitters.append(1 if session.grid.cell_kind(at) == GameTypes.CellKind.SOURCE else 0)
	return StreamPaths.loop_spots(_cell_center(pos) + lane, way, _cell_size, lost_mark_reach(), reach, lane != Vector2.ZERO, emitters[0] - emitters[1])


## LOST MARKS: the boxes for the cross of a stream that runs out of the board
## through the Emitter at `pos`: those of _loop_spots() before that Emitter,
## and of them only the ones on the line where the cell before it is empty (one
## beside it would stand in a corner). None when no cross has a place there
## and there is one behind the Emitter (`past`): on the smallest cells the
## count on the stream, or a piece right before the Emitter, fills that bit.
func _emitter_spots(pos: Vector2i, way: Vector2, lane: Vector2, past: bool, room: Rect2, hud: Array[Rect2], taken: Array[Rect2], keep_off: Dictionary[Vector2i, bool], frame: Vector2i = NO_CELL, open: Dictionary[Vector2i, bool] = {}) -> Array[Rect2]:
	var all: Array[Rect2] = _loop_spots(pos, way, lane, frame, open)
	var spots: Array[Rect2] = all
	var before: Vector2i = pos - Vector2i(way)
	if session.grid.cell_kind(before) != GameTypes.CellKind.SOURCE and not session.grid.has_operator(before):
		var line: Vector2 = _cell_center(pos) + lane
		spots = []
		for box: Rect2 in all:
			if absf((box.get_center() - line).cross(way)) <= box.size.x * 0.5 + StreamPaths.TOUCH_PX * 0.5:
				spots.append(box)
	if spots.any(func(box: Rect2) -> bool: return _off_the_edges(box, keep_off) and (_tip_place_free(box, room, hud, taken, keep_off) or _over_place_free(box, room, hud, taken, keep_off))):
		return spots
	if past:
		all.clear()
	return all


## LOST MARKS: the box of the cross for particles on their way `way` that the
## Observer at `pos` does not take (StreamPaths.refused_cross()); no area
## where nothing there is free. `lane`: the stream's shift off the middle;
## `open`: the Observer takes others of the same stream; `free`: a place off
## the ring; the rest as _mark_place_free() has it. `widest`: while a pulse
## changes the number (GridCell.ring_says()).
func _refused_cross(pos: Vector2i, way: Vector2, lane: Vector2, open: bool, free: Callable, room: Rect2, hud: Array[Rect2], taken: Array[Rect2], marked: Dictionary[Vector2i, bool], widest: bool = false) -> Rect2:
	var view: GridCell = _cells[pos]
	var ring: float = maxf(view.lane_reach(-way, lane) - GridCell.LANE_CLEAR_PX, 0.0)
	var words: Array[Rect2] = _ring_words(pos, widest)
	# On cells under 24 px a piece in front keeps its arrow head no longer:
	# better a cross over it than none.
	for signs: bool in [true, false]:
		var on_ring: Array[Callable] = []
		for under: float in [-1.0 - OperatorView.edge_width(_cell_size, true) * 0.5] + StreamPaths.RING_UNDER:
			on_ring.append(func(box: Rect2) -> bool: return _ring_place_free(box, pos, words, room, hud, taken, marked, under, signs))
		var found: Dictionary = StreamPaths.refused_cross(ObserverRing.shape(_cell_size, ThemePalette.high_contrast()), _cell_center(pos), lane, way,
			ring, _cell_size, lost_mark_reach(), open, free, on_ring)
		if not found.is_empty():
			return found[&"box"]
	return Rect2()


## Everything the Observer at `pos` says (GridCell.ring_says()), in the path
## layer's coordinates.
func _ring_words(pos: Vector2i, widest: bool = false) -> Array[Rect2]:
	var words: Array[Rect2] = (_cells[pos] as GridCell).ring_says(widest)
	for i: int in words.size():
		words[i].position += Vector2(pos) * _cell_size
	return words


## LOST MARKS: whether a cross may stand in `box` ON the ring of the Observer
## at `pos`: off its `words`, whole in `room`, off the HUD's parts, the marks
## before it, the edges round marked cells and what the cells beside it draw.
## Its outer tips may reach `under` px over the edge of a piece there
## (StreamPaths.RING_UNDER), which keeps its sign and its arrow head when
## `signs` (OperatorView.sign_clear_of()).
func _ring_place_free(box: Rect2, pos: Vector2i, words: Array[Rect2], room: Rect2, hud: Array[Rect2], taken: Array[Rect2], marked: Dictionary[Vector2i, bool], under: float, signs: bool) -> bool:
	if not StreamPaths.off_words(box, words) or not room.encloses(box) or not _off_the_edges(box, marked):
		return false
	for rect: Rect2 in hud + taken:
		if rect.intersects(box):
			return false
	var gap: float = -under - OperatorView.edge_width(_cell_size, true) * 0.5
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var beside: Vector2i = pos + side
		var view: GridCell = _cells.get(beside)
		if view == null or not _cell_rect(beside).intersects(box):
			continue
		var local: Rect2 = Rect2(box.position - Vector2(beside) * _cell_size, box.size)
		if not view.clear_of(local, 0.0):
			return false
		var piece: OperatorBase = session.get_operator(beside)
		if piece == null:
			continue
		if signs and not OperatorView.sign_clear_of(_cell_size, piece.type, piece.dir, local):
			return false
		for tip: Rect2 in StreamPaths.tips(local, 1.0):
			if not OperatorView.clear_of(_cell_size, piece.dir, tip, gap):
				return false
	return true


## LOST MARKS: how far the dark disc under the cross in `box` reaches when it
## lies on the ring of the Observer at `pos`; 0 for any other cross.
func _disc_reach(box: Rect2, pos: Vector2i, widest: bool = false) -> float:
	var view: GridCell = _cells.get(pos)
	if view == null or view.kind != GameTypes.CellKind.COLLECTOR or view.clear_of(Rect2(box.position - Vector2(pos) * _cell_size, box.size), 0.0):
		return 0.0
	return StreamPaths.disc_reach(box, _ring_words(pos, widest))


## LOST MARKS: the segments (`index`: by their two cells) on which a stream
## runs straight on from the nearest cell of `waiting` to the cell `to`, going
## `step`, the one that leaves that cell last; [] when it does not come from
## one, or another one joins it on the way (a piece's, or an Emitter's own).
func _behind_mark(waiting: Dictionary[Vector2i, bool], to: Vector2i, step: Vector2i, index: Dictionary[Vector4i, int]) -> Array[int]:
	var out: Array[int] = []
	var at: Vector2i = to
	while not waiting.has(at):
		var from: Vector2i = at - step
		var view: GridCell = _cells.get(at)
		if step == Vector2i.ZERO or not index.has(Vector4i(from.x, from.y, at.x, at.y)) or session.grid.has_operator(at):
			return []
		if view != null and view.kind == GameTypes.CellKind.SOURCE and view.source_next_count > 0 and view.source_dir == step:
			return []
		out.append(index[Vector4i(from.x, from.y, at.x, at.y)])
		at = from
	return out


## THE STREAM: how far from the centre of the cell at `pos` a line on its
## side `way` stops: off an Emitter's or an Observer's picture
## (GridCell.lane_reach(), `lane`: the line's shift off the middle), `tuck` px
## under a piece's edge, and at the edge of the now frame's cell and of a cell
## in `open` (_follow_open_cells()), whose ghost piece the path is not drawn
## through (as it is not through a real one).
func _line_stop(pos: Vector2i, way: Vector2, lane: Vector2, frame: Vector2i, open: Dictionary[Vector2i, bool], tuck: float) -> float:
	if pos == frame:
		return maxf(_cell_size * 0.5, BoardMarks.lit_frame_reach(_cell_size, FollowMarks.frame_width(LookLevel.GHOST_GLASS, 0.0, _cell_size)) + 1.5)
	if open.has(pos) and not session.grid.has_operator(pos):
		return _cell_size * (0.5 - GridCell.GLASS_INSET) + 1.0
	if session.grid.has_operator(pos):
		var pill: Rect2 = OperatorView.pill_box(Rect2(Vector2.ZERO, Vector2(_cell_size, _cell_size)), session.grid.get_operator(pos).dir)
		return maxf(StreamPaths.pill_reach(pill.size, way, lane.length()) - tuck, 0.0)
	var view: GridCell = _cells.get(pos)
	return view.lane_reach(way, lane) if view != null else 0.0


## LOST MARKS (header): whether a cross or a note may stand in `box`: whole
## inside `room`, off the HUD's parts, off the marks placed before it
## (`taken`), off what the cells under it draw, off their operators and off
## the cells of the follow marks. An Observer's ring that stands over its cell
## (the smallest cells, ObserverRing.over_cell()) counts in the cells beside it.
## `operators` false: an operator does not keep it away; `over`: nor does an
## Emitter whose arrow points in between the arms of a cross there.
func _mark_place_free(box: Rect2, room: Rect2, hud: Array[Rect2], taken: Array[Rect2], keep_off: Dictionary[Vector2i, bool], operators: bool = true, over: bool = false) -> bool:
	if not room.encloses(box):
		return false
	for rect: Rect2 in hud:
		if rect.intersects(box):
			return false
	for rect: Rect2 in taken:
		if rect.intersects(box):
			return false
	var glass: Rect2 = GridCell.glass_rect(Vector2(_cell_size, _cell_size))
	var ring: float = ObserverRing.over_cell(_cell_size, ThemePalette.high_contrast())
	var first: Vector2i = Vector2i(((box.position - Vector2(ring, ring)) / _cell_size).floor())
	var last: Vector2i = Vector2i(((box.end + Vector2(ring, ring)) / _cell_size).floor())
	for y: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var pos: Vector2i = Vector2i(x, y)
			var view: GridCell = _cells.get(pos)
			if view == null:
				continue
			var local: Rect2 = Rect2(box.position - Vector2(pos) * _cell_size, box.size)
			if not view.clear_of(local) and not (over and view.arrow_between(local) and StreamPaths.tips(local, 1.0).all(func(tip: Rect2) -> bool: return view.clear_of(tip, 0.0))):
				return false
			if keep_off.has(pos) and glass.intersects(local):
				return false
			if operators and session.grid.has_operator(pos) and not OperatorView.clear_of(_cell_size, session.grid.get_operator(pos).dir, local):
				return false
	return true


## LOST MARKS (header): whether a cross may stand in `box` at the tip of a
## piece that turns its stream out of the board, or between two pieces: as
## _mark_place_free() has it, but its own tips may lie a little under the line
## round the current piece (StreamPaths.TIP_UNDER).
func _tip_place_free(box: Rect2, room: Rect2, hud: Array[Rect2], taken: Array[Rect2], keep_off: Dictionary[Vector2i, bool]) -> bool:
	return _mark_place_free(box, room, hud, taken, keep_off, false) and _tips_clear(box, -StreamPaths.TIP_UNDER)


## LOST MARKS (header): whether the least cross may stand in `box` over the
## ends of the pieces there, where nothing else is free (the smallest cells,
## the top row under the gauge): as _mark_place_free() has it, and each piece
## keeps its sign and its arrow head (OperatorView.sign_clear_of()).
func _over_place_free(box: Rect2, room: Rect2, hud: Array[Rect2], taken: Array[Rect2], keep_off: Dictionary[Vector2i, bool]) -> bool:
	if box.size.x > StreamPaths.CROSS_LEAST * 2.0 + 0.01 or not _mark_place_free(box, room, hud, taken, keep_off, false, true):
		return false
	var first: Vector2i = Vector2i((box.position / _cell_size).floor())
	var last: Vector2i = Vector2i((box.end / _cell_size).floor())
	for y: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var piece: OperatorBase = session.get_operator(Vector2i(x, y))
			if piece != null and not OperatorView.sign_clear_of(_cell_size, piece.type, piece.dir, Rect2(box.position - Vector2(x, y) * _cell_size, box.size)):
				return false
	return true


## LOST MARKS: whether the keyboard cursor's ring (with its dark backing)
## would be painted over the cross in `box`; it is drawn above the ring then.
func _under_cursor_ring(box: Rect2) -> bool:
	var ringed: Vector2i = _cursor_ring_cell(_focused_cell())
	if ringed == NO_CELL:
		return false
	var cell: Rect2 = _cell_rect(ringed)
	return cell.intersects(box) and not cell.grow(-cursor_ring_width() * 2.0).encloses(box)


## LOST MARKS: whether the tips of a cross in `box` lie at least `gap` px off
## every piece and the line round it when it is the current one (under 0: at
## most that far under that line's outer edge).
func _tips_clear(box: Rect2, gap: float) -> bool:
	var near: Rect2 = box.grow(OperatorView.edge_width(_cell_size, true))
	var first: Vector2i = Vector2i((near.position / _cell_size).floor())
	var last: Vector2i = Vector2i((near.end / _cell_size).floor())
	for y: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var piece: OperatorBase = session.get_operator(Vector2i(x, y))
			if piece == null:
				continue
			for tip: Rect2 in StreamPaths.tips(Rect2(box.position - Vector2(x, y) * _cell_size, box.size), 1.0):
				if not OperatorView.clear_of(_cell_size, piece.dir, tip, gap):
					return false
	return true


## LOST MARKS (header): whether `box` lies off the edges drawn round the cells
## of `marked`: a follow mark's dashes, the now frame's line, a note's frame.
## They stand in the gutter outside the glass, so off the whole cell.
func _off_the_edges(box: Rect2, marked: Dictionary[Vector2i, bool]) -> bool:
	for pos: Vector2i in marked:
		if _cell_rect(pos).intersects(box):
			return false
	return true


## LOST MARKS: whether `box` lies off the lines (`ends`, going `ways`) of the
## streams that cross one going `way`.
func _off_the_crossing(box: Rect2, way: Vector2, ways: Array[Vector2], ends: Array[PackedVector2Array]) -> bool:
	for i: int in ends.size():
		if ends[i].size() == 2 and is_zero_approx(ways[i].dot(way)) and Rect2(ends[i][0], Vector2.ZERO).expand(ends[i][1]).grow(STREAM_WIDTH * 0.5).intersects(box):
			return false
	return true


## The rectangles of everything the HUD shows now, in the path layer's
## coordinates, read live (its parts move with every layout): each visible
## button, sentence, readout, gauge and the bar beside readouts that scroll,
## not the containers round them, and nothing that lies over the whole grid. Of a part inside a pane that scrolls
## only what the pane shows counts: the rest of it lies unseen over the board.
func _hud_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _hud == null or _path_layer == null or not _hud.is_visible_in_tree():
		return out
	var to_local: Transform2D = _path_layer.get_global_transform().affine_inverse()
	var grid: Rect2 = Rect2(Vector2.ZERO, Vector2(_grid_size) * _cell_size)
	var open: Array[Array] = [[_hud, get_global_rect()]]
	while not open.is_empty():
		var next: Array = open.pop_back()
		var seen: Rect2 = next[1]
		for child: Node in (next[0] as Node).get_children():
			var part: Control = child as Control
			if part == null or not part.visible:
				continue
			var label: Label = part as Label
			if label != null and label.text.is_empty():
				continue
			var drawn: bool = part.get_script() != null or part.draw.has_connections() or label != null or part is BaseButton or part is RichTextLabel
			if part is Container or not drawn:
				var clips: bool = part is ScrollContainer or part.clip_contents
				open.append([part, seen.intersection(part.get_global_rect()) if clips else seen])
				continue
			var rect: Rect2 = to_local * part.get_global_rect().intersection(seen)
			if rect.has_area() and not rect.encloses(grid):
				out.append(rect)
	return out


## CAP LOSS (header): the notes of the Kins whose merge would lose
## something: {text, px, rect, pos, tail}, each on a free place off the
## streams.
func _place_cap_notes(lines: Array[Dictionary], room: Rect2, hud: Array[Rect2], taken: Array[Rect2], keep_off: Dictionary[Vector2i, bool]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _cap_marks.is_empty():
		return out
	var blocked: Array[Rect2] = taken.duplicate()
	for line: Dictionary in lines:
		var ends: PackedVector2Array = line[&"ends"]
		blocked.append(Rect2(ends[0], Vector2.ZERO).expand(ends[1]).grow(STREAM_WIDTH_HC))
	blocked.append_array(_follow_moves())
	var free: Callable = func(box: Rect2) -> bool: return _off_the_edges(box, keep_off) and _mark_place_free(box, room, hud, blocked, keep_off)
	for pos: Vector2i in _cap_marks:
		# A tail in its own Kin's cell need not keep off that Kin.
		var home: Rect2 = _cell_rect(pos)
		var clear: Callable = func(box: Rect2) -> bool: return not blocked.any(box.intersects) if box.intersects(home) else free.call(box) as bool
		var note: Dictionary = _cap_note(pos, free, clear, keep_off.has(pos))
		if not note.is_empty():
			out.append(note)
			blocked.append(note[&"rect"] as Rect2)
			blocked.append_array(_tail_boxes(note[&"tail"] as PackedVector2Array))
	return out


# CAP LOSS: the note of the Kin at `pos` on the first place `free` allows, in
# the order the header gives; {} where there is none. A tail runs where
# `clear` allows, to the Kin, or to the edge of its cell when that is `framed`;
# away from the Kin a place without one is none.
func _cap_note(pos: Vector2i, free: Callable, clear: Callable, framed: bool) -> Dictionary:
	var long: String = cap_word(_cap_marks[pos])
	var short: String = cap_word_short(_cap_marks[pos])
	var near: int = StreamPaths.NOTE_RINGS / 2
	var inset: float = _cell_size * GridCell.GLASS_INSET
	var own: Rect2 = _cell_rect(pos).grow(-inset)
	var others: Array[Rect2] = []
	for beside: Vector2i in _cells:
		if beside != pos and (session.grid.has_operator(beside) or (_cells[beside] as GridCell).kind in [GameTypes.CellKind.SOURCE, GameTypes.CellKind.COLLECTOR]):
			others.append(_cell_rect(beside).grow(-inset))
	var ends_at: Rect2 = _cell_rect(pos) if framed else OperatorView.pill_box(_cell_rect(pos), session.grid.get_operator(pos).dir)
	var round_by: float = _cell_size * (GridCell.GLASS_RADIUS + GridCell.GLASS_INSET) if framed else minf(ends_at.size.x, ends_at.size.y) * 0.5
	var tail_of: Callable = func(box: Rect2) -> PackedVector2Array:
		var line: PackedVector2Array = StreamPaths.note_tail(box, Plate.corner_of(box), ends_at, round_by)
		return line if _tail_boxes(line).all(clear) else PackedVector2Array()
	for way: Array in [[long, 0, 1, false], [short, 0, 1, false], [long, 0, near, true], [short, 0, near, true], [long, near, near, true], [short, near, near, true]]:
		var text: String = way[0]
		var led: bool = way[3]
		var fits: Callable = func(box: Rect2) -> bool:
			if not free.call(box) as bool:
				return false
			return not (tail_of.call(box) as PackedVector2Array).is_empty() if led else StreamPaths.note_is_own(box, own, others, _cell_size)
		for px: int in range(_note_size(), _note_size_least() - 1, -2):
			var spots: Array[Rect2] = StreamPaths.note_spots(_cell_center(pos), _cell_size, Plate.size_of(ThemePalette.font(), text, px), way[1] as int, way[2] as int)
			var at: int = StreamPaths.first_free(spots, fits)
			if at >= 0:
				return {&"text": text, &"px": px, &"rect": spots[at], &"pos": pos, &"tail": tail_of.call(spots[at])}
	return {}


# The boxes a note's tail covers, one after the other, with a little room.
func _tail_boxes(tail: PackedVector2Array) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if tail.size() < 2:
		return out
	var steps: int = maxi(1, ceili(tail[0].distance_to(tail[1]) * 0.5))
	for i: int in range(1, steps + 1):
		out.append(Rect2(tail[0].lerp(tail[1], float(i) / float(steps)), Vector2.ZERO).grow(Plate.EDGE_HC * 0.5 + 0.5))
	return out


## The notes of the wave being planned (CAP LOSS; for tests).
func cap_notes_now() -> Array[Dictionary]:
	if session == null or not _show_paths or _replaying or _ending or session.is_finished:
		return []
	return _path_marks()[&"notes"] as Array[Dictionary]


## FOLLOW ME: the ground a move's ghost slides over, for a note to keep off.
func _follow_moves() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not _follow_shows():
		return out
	for mark: Dictionary in _follow_marks:
		var from: Vector2i = mark["from"]
		var at: Vector2i = mark["pos"]
		if from == at or FollowMarks.mark_parts(mark).is_empty():
			continue
		var steps: int = maxi(1, ceili(Vector2(at - from).length() * 2.0))
		for i: int in steps + 1:
			out.append(Rect2(_cell_center(from).lerp(_cell_center(at), float(i) / float(steps)), Vector2.ZERO).grow(_cell_size * 0.45))
	return out


## The text size of the plates and notes on the board: at least 12 px at the
## player's font scale, but never so large that a plate is wider than a
## small cell for the scale's sake.
func _note_size() -> int:
	return maxi(_note_size_least(), mini(roundi(_cell_size * STREAM_BADGE_TEXT), maxi(UiStyle.MIN_TEXT_PX, roundi(_cell_size * 0.4))))


## The least size of such a text: 12 px at the player's font scale, or what a
## small cell leaves of it.
func _note_size_least() -> int:
	return mini(ThemePalette.font_size(12), maxi(UiStyle.MIN_TEXT_PX, roundi(_cell_size * 0.4)))


## LOST MARKS (header): `at` moved the least way that keeps a mark reaching
## `half` px to every side of its centre inside `room` (centred along an
## axis `room` is too small for). Pure.
static func keep_mark_in(at: Vector2, half: float, room: Rect2) -> Vector2:
	var out: Vector2 = at
	for axis: int in 2:
		var low: float = room.position[axis] + half
		var high: float = room.end[axis] - half
		out[axis] = room.get_center()[axis] if low > high else clampf(at[axis], low, high)
	return out


## Where a mark may be drawn, in the path layer's coordinates: the board's
## own rectangle, which fills the window (where it holds the whole grid).
func _lost_mark_room() -> Rect2:
	var to_local: Transform2D = _path_layer.get_global_transform().affine_inverse()
	var room: Rect2 = to_local * get_global_rect()
	var grid: Rect2 = Rect2(Vector2.ZERO, Vector2(_grid_size) * _cell_size)
	if not room.encloses(grid):
		# A board that scrolls as a page (or is cut by the window): the
		# window is no limit then, the marks stay with their cells.
		room = room.merge(grid.grow(StreamPaths.CROSS_GAP * 2.0 + lost_mark_reach() * 2.0))
	return room


## The boxes of the lost crosses of the wave being planned, in the path
## layer's coordinates (LOST MARKS in the header; for tests).
func lost_marks_now() -> Array[Rect2]:
	if session == null or not _show_paths or _replaying or _ending or session.is_finished:
		return []
	return _path_marks()[&"crosses"] as Array[Rect2]


## The lines of the wave being planned (_path_marks(); for tests).
func stream_lines_now() -> Array[Dictionary]:
	if session == null or not _show_paths or _replaying or _ending or session.is_finished:
		return []
	return _path_marks()[&"lines"] as Array[Dictionary]


## How far a whole lost cross reaches from its centre: its arm and half its
## line (a cross in a tight place is smaller, StreamPaths.CROSS_LEAST).
func lost_mark_reach() -> float:
	return StreamPaths.cross_reach(_cell_size, ThemePalette.high_contrast())


## THE STREAM (header): where the wave is written on each Emitter's stream.
## One entry per Emitter of `wave` (GameSession.get_wave_preview()) that
## emits and whose stream runs straight for two cells or more:
## {at: Vector2 (in cells: the edge between the stream's first and second
## cell), type: int, count: int, source: int}. A stream that is turned or
## ends in its first cell gets none (the Emitter's own count says it), and
## neither does one with an operator in its first or second cell
## (`operators`: a set of cells): the operator's pill is drawn over the path
## layer and would cover the badge, and after an operator the count may be
## another.
## OFF THE NUMBERS (phone audit F6): a badge never lies on or touches an
## Emitter, Observer or Barrier cell (`pieces`), nor a cell of `avoid` (the
## follow-me frame's cell and the cells with a follow mark, whose ghost it
## would hide), nor an earlier badge (`plate`: a badge's size in cells;
## ZERO: only its edge counts). A badge that would moves on along the stream
## to the first edge between two cells of it that is free, as long as the
## stream runs straight there with no operator in either; where there is
## none it is left out. `shifts`: per pair of cells (from.x, from.y, to.x,
## to.y) how far the stream's lane lies off their middle, in cells. Pure.
static func stream_badges(wave: Array[Dictionary], segments: Array[Dictionary], operators: Dictionary[Vector2i, bool] = {}, avoid: Dictionary[Vector2i, bool] = {}, pieces: Dictionary[Vector2i, bool] = {}, plate: Vector2 = Vector2.ZERO, shifts: Dictionary[Vector4i, Vector2] = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var placed: Array[Rect2] = []
	for entry: Dictionary in wave:
		var count: int = entry.get("count", 0)
		var source_index: int = entry.get("source_index", -1)
		if count <= 0 or source_index < 0:
			continue
		var pos: Vector2i = entry["pos"]
		var dir: Vector2i = entry["dir"]
		var type: int = entry["type"]
		var step: int = 1
		while true:
			var first: Vector2i = pos + dir * step
			var second: Vector2i = pos + dir * (step + 1)
			if operators.has(first) or operators.has(second) or not _stream_runs(segments, first, second):
				break
			var at: Vector2 = Vector2(pos) + Vector2(0.5, 0.5) + Vector2(dir) * (float(step) + 0.5) + shifts.get(Vector4i(first.x, first.y, second.x, second.y), Vector2.ZERO)
			var box: Rect2 = Rect2(at - plate * 0.5, plate)
			if avoid.has(first) or avoid.has(second) or pieces.has(first) or pieces.has(second) or not _badge_fits(box, placed, avoid, pieces):
				step += 1
				continue
			out.append({"at": at, "type": type, "count": count, "source": source_index})
			placed.append(box)
			break
	return out


## Whether a badge that covers `box` (in cells) touches none of the badges
## in `placed` and no cell of `avoid` or `pieces` beside its stream (a badge
## can be wider than a small cell). Pure.
static func _badge_fits(box: Rect2, placed: Array[Rect2], avoid: Dictionary[Vector2i, bool], pieces: Dictionary[Vector2i, bool]) -> bool:
	if not box.has_area():
		return true
	for other: Rect2 in placed:
		if other.intersects(box):
			return false
	var first: Vector2i = Vector2i(box.position.floor())
	var last: Vector2i = Vector2i(box.end.floor())
	for y: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var pos: Vector2i = Vector2i(x, y)
			if (avoid.has(pos) or pieces.has(pos)) and Rect2(Vector2(pos), Vector2.ONE).grow(-0.02).intersects(box):
				return false
	return true


## THE STREAM: the preview's line runs from cell `from` to cell `to` (not
## out of the board). Not the segment's type: one line is kept per pair of
## cells, with the type of the first particle that crossed it. Pure.
static func _stream_runs(segments: Array[Dictionary], from: Vector2i, to: Vector2i) -> bool:
	for segment: Dictionary in segments:
		var a: Vector2i = segment["from"]
		var b: Vector2i = segment["to"]
		if a == from and b == to and not segment["exit"]:
			return true
	return false


## The badges of the wave being planned (stream_badges(); for tests): `at`
## in cells.
func stream_badges_now() -> Array[Dictionary]:
	if session == null or not _show_paths or _replaying or _ending or session.is_finished:
		return []
	return _path_marks()[&"plates"] as Array[Dictionary]


## THE STREAM: the badges with their size on this board: each entry of
## stream_badges() with its plate's `rect` in px, whole on the board, and
## its `text`. `sides`: StreamPaths.lanes() of the preview's lines.
func _place_stream_plates(sides: Array[Vector2], keep_off: Dictionary[Vector2i, bool]) -> Array[Dictionary]:
	var wave: Array[Dictionary] = session.get_wave_preview()
	var operators: Dictionary[Vector2i, bool] = {}
	for entry: Dictionary in wave:
		var pos: Vector2i = entry["pos"]
		var dir: Vector2i = entry["dir"]
		var at: Vector2i = pos + dir
		while _cells.has(at):
			if session.grid.has_operator(at):
				operators[at] = true
			at += dir
	var pieces: Dictionary[Vector2i, bool] = {}
	for cell_pos: Vector2i in _cells:
		if (_cells[cell_pos] as GridCell).kind != GameTypes.CellKind.EMPTY:
			pieces[cell_pos] = true
	var shifts: Dictionary[Vector4i, Vector2] = {}
	for i: int in _path_segments.size():
		if sides[i] != Vector2.ZERO:
			var from: Vector2i = _path_segments[i]["from"]
			var to: Vector2i = _path_segments[i]["to"]
			shifts[Vector4i(from.x, from.y, to.x, to.y)] = sides[i] * StreamPaths.lane_offset(_cell_size) / _cell_size
	var px: int = _note_size()
	var face: Font = ThemePalette.mono_font(UiStyle.WEIGHT_BOLD)
	var widest: Vector2 = Vector2.ZERO
	for entry: Dictionary in wave:
		widest = widest.max(Plate.size_of(face, "x%d" % int(entry.get("count", 0)), px))
	var out: Array[Dictionary] = []
	var board: Vector2 = Vector2(_grid_size) * _cell_size
	var badges: Array[Dictionary] = stream_badges(wave, _path_segments, operators, keep_off, pieces, widest / _cell_size, shifts)
	# The keyboard cursor's cell, where a piece to place shows its arrow: a
	# count makes room for it, unless that would cost a count.
	var cursor: Vector2i = _cursor_ring_cell(_focused_cell())
	if cursor != NO_CELL and not keep_off.has(cursor):
		var roomy: Dictionary[Vector2i, bool] = keep_off.duplicate()
		roomy[cursor] = true
		var clear: Array[Dictionary] = stream_badges(wave, _path_segments, operators, roomy, pieces, widest / _cell_size, shifts)
		if clear.size() == badges.size():
			badges = clear
	for badge: Dictionary in badges:
		var text: String = "x%d" % (badge["count"] as int)
		var plate: Vector2 = Plate.size_of(face, text, px)
		var middle: Vector2 = (badge["at"] as Vector2) * _cell_size
		# The whole plate stays on the board.
		if plate.x <= board.x and plate.y <= board.y:
			middle = middle.clamp(plate * 0.5, board - plate * 0.5)
		var entry: Dictionary = badge.duplicate()
		entry[&"rect"] = Rect2(middle - plate * 0.5, plate)
		entry[&"text"] = text
		out.append(entry)
	return out


## FOLLOW ME, KEEP OFF: the cells the stream's badges and the lost marks
## keep off while the follow marks show: the now frame's cell and every cell
## a follow mark is drawn on (its target, a move's source). While a hint
## shows: the cells it marks (VISUAL HINT).
func _follow_keep_off() -> Dictionary[Vector2i, bool]:
	var cells: Dictionary[Vector2i, bool] = {}
	for marked: Vector2i in HintPlanner.marked_cells(_hint_plan, _hint_tier):
		cells[marked] = true
	if not _follow_shows():
		return cells
	var frame: Vector2i = follow_frame_cell()
	if frame != NO_CELL:
		cells[frame] = true
	for mark: Dictionary in _follow_marks:
		if FollowMarks.mark_parts(mark).is_empty():
			continue
		var at: Vector2i = mark["pos"]
		var from: Vector2i = mark["from"]
		cells[at] = true
		cells[from] = true
	return cells


## FOLLOW ME, KEEP OFF: the cells whose ghost the path lines stop at: every
## follow mark's, and while the animation plays only those whose ghost stands
## already (FollowMarks.pose_cells()). The badges keep off all of them from
## the start, so that none moves during the animation.
func _follow_open_cells() -> Dictionary[Vector2i, bool]:
	if _follow_time < 0.0:
		return _follow_keep_off()
	return FollowMarks.pose_cells(follow_pose(), _follow_steps)


## FOLLOW ME, KEEP OFF: the cells the lost marks keep off: every follow
## mark's, and while the animation plays only those whose mark shows already
## (FollowMarks.marked_cells()). Until then a lost stream has its cross where
## it has it without a demo, and never seems to feed an Observer it does not.
func _follow_marked_cells() -> Dictionary[Vector2i, bool]:
	if _follow_time < 0.0:
		return _follow_keep_off()
	return FollowMarks.marked_cells(follow_pose(), _follow_steps)


## Draws each stream's badge: "x3" in the text colour on a dark plate with an
## edge in the particle's colour (never colour alone: the number is the
## news), and the cap notes on plates like them (CAP LOSS). The plates are
## one list, the texts one more.
func _draw_stream_badges(layer: Control) -> void:
	if session == null or not _show_paths or _replaying or _ending or session.is_finished:
		return
	var marks: Dictionary = _path_marks()
	var high_contrast: bool = ThemePalette.high_contrast()
	var px: int = _note_size()
	var plates: Array[Dictionary] = _clear_of_words(marks[&"plates"] as Array[Dictionary])
	var notes: Array[Dictionary] = _clear_of_words(marks[&"notes"] as Array[Dictionary])
	var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(layer))
	# LOST MARKS: the crosses that reach over a piece, whole.
	for box: Rect2 in marks[&"over"] as Array[Rect2]:
		_add_cross(mesh, box)
	for plate: Dictionary in plates:
		Plate.add(mesh, plate[&"rect"] as Rect2, Plate.particle_edge(plate["type"] as int, high_contrast), high_contrast)
	for note: Dictionary in notes:
		mesh.line(note[&"tail"] as PackedVector2Array, UiStyle.color(&"status.warn"), Plate.EDGE_HC if high_contrast else Plate.EDGE)
		Plate.add(mesh, note[&"rect"] as Rect2, UiStyle.color(&"status.warn"), high_contrast)
	mesh.draw(layer)
	var face: Font = ThemePalette.mono_font(UiStyle.WEIGHT_BOLD)
	for plate: Dictionary in plates:
		Plate.write(layer, face, plate[&"rect"] as Rect2, plate[&"text"] as String, px, ThemePalette.text())
	for note: Dictionary in notes:
		ThemePalette.draw_text_centered(layer, (note[&"rect"] as Rect2).get_center(), note[&"text"] as String, note[&"px"] as int, UiStyle.color(&"status.warn"))


## FLOATING TEXTS: those of `marks` (a "rect" each) that lie under no word of
## the replay just over. One that does is drawn when the last word has gone
## (_process()): two plates are never written on each other.
func _clear_of_words(marks: Array[Dictionary]) -> Array[Dictionary]:
	var words: Array[Rect2] = _particle_layer.text_sweeps()
	if words.is_empty():
		return marks
	var out: Array[Dictionary] = marks.filter(func(mark: Dictionary) -> bool: return not words.any((mark[&"rect"] as Rect2).intersects))
	_notes_wait = _notes_wait or out.size() < marks.size()
	return out


# ----------------------------------------------------------------------------
# Overlay: grid border, cursor, ghost, drag
# ----------------------------------------------------------------------------

## The hold ring's fill, 0..1, while a press on an operator is held still
## for HOLD_RING_DELAY or more (spec 15.23); -1 while it is not shown. Eased
## (1 - (1 - p)^2); linear under reduced motion, where it still shows,
## because it is progress, not decoration.
func hold_ring_progress() -> float:
	if not _pointer_down or _dragging or _long_press_done or _press_cell == NO_CELL:
		return -1.0
	if _press_time < HOLD_RING_DELAY or session == null or not _can_edit():
		return -1.0
	if session.get_operator(_press_cell) == null or _pointer_pos.distance_to(_press_pos) > TAP_SLOP:
		return -1.0
	var p: float = clampf(_press_time / LONG_PRESS_SECONDS, 0.0, 1.0)
	return p if _reduced() else 1.0 - (1.0 - p) * (1.0 - p)


## The square the hold ring covers, stroke included, in grid coordinates
## (as _cell_rect(); an empty Rect2 while no ring shows). The radius is 0.46
## of the cell, but never so large that the stroke leaves the cell: on a
## portrait phone's ~31 px cell (spec 15.25) the ring stays inside its
## operator's cell. The stroke is 3 px (font scaled), at most a tenth of a
## cell.
func hold_ring_rect() -> Rect2:
	if hold_ring_progress() < 0.0:
		return Rect2()
	var width: float = _hold_ring_width()
	var radius: float = minf(_cell_size * 0.46, _cell_size * 0.5 - width * 0.5)
	var outer: float = radius + width * 0.5
	var center: Vector2 = _cell_rect(_press_cell).get_center()
	return Rect2(center - Vector2(outer, outer), Vector2(outer, outer) * 2.0)


func _hold_ring_width() -> float:
	return minf(float(UiStyle.px(3)), maxf(1.0, _cell_size * 0.1))


## The hold ring around the held operator: a track and a fill that grows
## clockwise from the top. Existing tokens, no glow.
func _draw_hold_ring(layer: Control) -> void:
	var progress: float = hold_ring_progress()
	_ring_drawn = progress >= 0.0
	if progress < 0.0:
		return
	var ring: Rect2 = hold_ring_rect()
	var width: float = _hold_ring_width()
	var center: Vector2 = ring.get_center()
	var radius: float = (ring.size.x - width) * 0.5
	layer.draw_arc(center, radius, 0.0, TAU, 48, UiStyle.color(&"line.control"), width, true)
	if progress > 0.0:
		var start: float = -PI * 0.5
		var points: int = maxi(4, int(48.0 * progress))
		layer.draw_arc(center, radius, start, start + TAU * progress, points, UiStyle.color(&"text.primary"), width, true)


## The piece under the pointer at `at` (on the grid), and the cell it would stand
## on: free, or `home`, where it came from.
func _draw_held(layer: Control, type: int, dir: Vector2i, at: Vector2, home: Vector2i) -> void:
	var target: Vector2i = _cell_at_local(at)
	if target != NO_CELL:
		var allowed: bool = target == home or session.grid.is_free(target)
		var tint: Color = ThemePalette.good() if allowed else ThemePalette.danger()
		layer.draw_rect(_cell_rect(target).grow(-2.0), Color(tint.r, tint.g, tint.b, 0.22), true)
		layer.draw_rect(_cell_rect(target).grow(-2.0), tint, false, 3.0)
	var half: Vector2 = Vector2(_cell_size, _cell_size) * 0.5
	OperatorView.draw_operator(layer, Rect2(at - half, half * 2.0), type, dir, 0.85, true, _wireframe)


func _draw_overlay() -> void:
	if _grid_size.x <= 0 or session == null:
		return
	var layer: Control = _overlay
	var editable: bool = _can_edit()
	var focused: Vector2i = _focused_cell()

	# OBSERVER TAP: the Observers' ready halo, first, under every mark.
	_draw_observer_halo(layer)
	# FOLLOW ME: the marks, under the placement ghost and the cursor ring
	# (the now frame is on the path layer, under the pills: _draw_paths()).
	_draw_follow(layer, editable, focused)

	if editable and _hover != NO_CELL and not _dragging and not _is_web_mobile():
		layer.draw_rect(_cell_rect(_hover).grow(-1.0), Color(UiStyle.color(&"text.primary"), 0.07), true)

	# Placement ghost under the pointer, or under the keyboard cursor
	# (_placement_ghost() says where there is none, and which piece).
	var ghost: Dictionary = _placement_ghost(focused) if editable else {}
	if not ghost.is_empty():
		OperatorView.draw_operator(layer, _cell_rect(ghost["cell"]), int(ghost["type"]), place_facing(), 0.45, false, _wireframe, 0.0, true)

	if _dragging:
		var op: OperatorBase = session.get_operator(_press_cell)
		if op != null:
			_draw_held(layer, op.type, op.dir, _pointer_pos, _press_cell)
	elif _tray_drag >= 0:
		_draw_held(layer, _tray_drag, place_facing(), _tray_drag_at, NO_CELL)

	_draw_hold_ring(layer)
	_draw_guide_edge(layer)

	# Keyboard cursor: a rounded ring inside the cell's glass square, on a
	# dark backing (its halo is the CursorHalo child, behind this drawing).
	var cursor_cell: Vector2i = _cursor_ring_cell(focused)
	if cursor_cell != NO_CELL:
		var width: float = cursor_ring_width()
		var ring: LineMesh = LineMesh.new(LineMesh.feather_for(layer))
		var pieces: Array[PackedVector2Array] = cursor_ring_pieces(cursor_cell)
		for piece: PackedVector2Array in pieces:
			ring.line(piece, Color(UiStyle.color(&"bg.base"), 0.7), width * 2.0)
		for piece: PackedVector2Array in pieces:
			ring.line(piece, ThemePalette.focus(), width)
		ring.draw(layer)
	# NOTES ON THE BOARD: above the ring, whose corner a picture may stand on.
	_draw_mistakes(layer)
	# THE STREAM: the counts, above the cursor's ring.
	_draw_stream_badges(layer)
	_mind_move_words()


## ONE OUTLINE A CELL (INPUT): the outline `cell` shows now
## (BoardMarks.OUTLINE_...).
func cell_outline(cell: Vector2i) -> StringName:
	return BoardMarks.outline_on(cell, follow_frame_cell(), _current_piece(), _cursor_ring_cell(_focused_cell()))


## ONE OUTLINE A CELL: the cell whose piece would wear the current piece's
## line: the selected one, not while the hold ring is on it, nor, with keys,
## while they act on another (THE KEYS' PIECE).
func _current_piece() -> Vector2i:
	if session == null or _selected == NO_CELL or session.get_operator(_selected) == null:
		return NO_CELL
	if _press_cell == _selected and hold_ring_progress() >= 0.0:
		return NO_CELL
	if Keycap.hints_shown() and _edit_target() != _selected:
		return NO_CELL
	return _selected


## ONE OUTLINE A CELL: hands every operator view its look, once a frame.
func _feed_current_piece(focused: Vector2i) -> void:
	for pos: Vector2i in _op_views:
		var view: OperatorView = _op_views[pos]
		view.selected = cell_outline(pos) == BoardMarks.OUTLINE_PIECE
		view.focus_width = cursor_ring_width() if view.selected and pos == focused and Keycap.hints_shown() else 0.0


## The cell the keyboard cursor's ring is drawn on: the focused cell, unless
## it has the now frame or the current piece's line (ONE OUTLINE A CELL).
## A finger (no key pressed yet, Keycap.hints_shown() false, spec 15.23)
## leaves no mark of its own: a ring only on an Emitter or a Barrier it
## tapped to hear about it; none on an empty cell (a piece just taken away
## there seemed to be still in it, #190), on a piece or on an Observer (a tap
## there pulses: OBSERVER TAP), none before its first press in this visit (A
## FINGER'S OWN CELL, _touch_cursor_hidden()), and none while the follow-me
## demo shows (it sees ONE frame, the one the guide line names, and none on a
## ready board), during a replay or the end banner.
func _cursor_ring_cell(focused: Vector2i) -> Vector2i:
	if focused == NO_CELL or _touch_cursor_hidden():
		return NO_CELL
	if not Keycap.hints_shown():
		var view: GridCell = _cells.get(focused) as GridCell
		if view == null or not [GameTypes.CellKind.SOURCE, GameTypes.CellKind.WALL].has(view.kind):
			return NO_CELL
		if _replaying or is_ending() or follow_frame_cell() != NO_CELL or _follow_begun():
			return NO_CELL
	if BoardMarks.outline_on(focused, follow_frame_cell(), _current_piece(), focused) != BoardMarks.OUTLINE_CURSOR:
		return NO_CELL
	return focused


## The cell the cursor's halo lights: with keys the focused cell, whichever
## outline it shows (the place the keys act on must show); for a finger only
## the ring's.
func _cursor_halo_on(focused: Vector2i) -> Vector2i:
	return focused if Keycap.hints_shown() else _cursor_ring_cell(focused)


## A FINGER'S OWN CELL (2026-12-12, phone screenshots: on a first visit
## the board opened with a white ring and a ghost Kin on a cell the player
## never chose, often not the solution's, which a first-time player read as
## a suggestion): on a touch phone with no key pressed yet
## (Keycap.hints_shown() false, spec 15.23) the keyboard cursor is not
## drawn until a finger has pressed a cell of the board in this visit
## (_cursor_tapped); the placement ghost under it never is
## (_cursor_ghost_cell()). The focus itself, the
## cell's accessible name and every spoken text are unchanged.
func _touch_cursor_hidden() -> bool:
	return not _cursor_tapped and not Keycap.hints_shown()


## The cell the placement ghost may take from the keyboard cursor
## (`focused`): none for a finger (no key pressed yet). A finger's ghost is
## the one under it while it presses (_hover); one left on the cell it
## pressed last looked like a piece in a cell just emptied (#190).
func _cursor_ghost_cell(focused: Vector2i) -> Vector2i:
	return focused if Keycap.hints_shown() else NO_CELL


## Width of the keyboard cursor ring in pixels: the focus border of the
## style spec (5.2), UiStyle.BORDER_FOCUS, or the wider
## BORDER_FOCUS_HIGH_CONTRAST in high contrast. Its dark backing is twice as
## wide.
func cursor_ring_width() -> float:
	return float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST if UiStyle.high_contrast() else UiStyle.BORDER_FOCUS)


## The keyboard cursor's ring round `cell`, for its dark backing and its own
## line alike: open where an Emitter says how many it sends (A11, M5), as the
## refused edge is (GridCell.open_at_texts(); the backing, twice as wide,
## ends where the text begins).
func cursor_ring_pieces(cell: Vector2i) -> Array[PackedVector2Array]:
	var at: Rect2 = _cell_rect(cell)
	var points: PackedVector2Array = BoardMarks.ring_points(Rect2(Vector2.ZERO, at.size), cursor_ring_width())
	var out: Array[PackedVector2Array] = []
	for piece: PackedVector2Array in (_cells[cell] as GridCell).open_at_texts(points, cursor_ring_width()):
		out.append(Transform2D(0.0, at.position) * piece)
	return out


## Whether the cursor's halo may show: never in high contrast, under reduced
## motion or in the debug wireframe.
func cursor_halo_allowed() -> bool:
	return not _wireframe and not UiStyle.high_contrast() and not _reduced()


## Eases the cursor halo towards the focused cell's: in over
## LIGHT_EASE_MIN when a cell takes focus, out the same way when the grid
## loses it; it follows the cursor from cell to cell at its level. Hidden at
## once where it is not allowed. First the current piece's look
## (_feed_current_piece()).
func _step_cursor_halo(delta: float) -> void:
	_feed_current_piece(_focused_cell())
	if _cursor_halo == null:
		return
	var focused: Vector2i = _cursor_halo_on(_focused_cell())
	if focused != NO_CELL:
		_cursor_halo_cell = focused
	var allowed: bool = cursor_halo_allowed()
	if not allowed:
		_cursor_halo_level = 0.0
	else:
		var target: float = 1.0 if focused != NO_CELL else 0.0
		_cursor_halo_level = move_toward(_cursor_halo_level, target, maxf(delta, 0.0) / UiStyle.LIGHT_EASE_MIN)
	var shown: bool = allowed and _cursor_halo_level > 0.0 and _cursor_halo_cell != NO_CELL and _cell_size > 0.0
	if _cursor_halo.visible != shown:
		_cursor_halo.visible = shown
	if not shown:
		return
	var solus: Color = ThemePalette.solus()
	_cursor_halo.position = _cell_center(_cursor_halo_cell)
	var side: float = _cell_size * CURSOR_HALO_SCALE
	_cursor_halo.scale = Vector2.ONE * (side / float(LightTextures.SIZE))
	_cursor_halo.modulate = Color(solus.r, solus.g, solus.b, CURSOR_HALO_ALPHA * _cursor_halo_level)


## OBSERVER TAP: whether the Observers' ready halo may be drawn: while the
## board can be edited, not in high contrast, under reduced motion or in the
## debug wireframe (as Pulse's, Hud._settle_pulse_ready()).
func observer_halo_allowed() -> bool:
	return _can_edit() and not _wireframe and not UiStyle.high_contrast() and not _reduced()


## OBSERVER TAP: the Observers' ready halo's eased level (0..1).
func observer_ready_level() -> float:
	return _observer_ready_level


## OBSERVER TAP: eases the Observers' ready halo towards _ready_cue_on() at
## Pulse's pace (Hud.pulse_ready_step()). Where it is not drawn (a dialog,
## the tutorial, a replay, high contrast, reduced motion) it falls to 0 at
## once, so it is never held lit while hidden: when it may show again it
## rises from nothing over Pulse's ease, never in one frame (LIGHT_EASE_MIN;
## the Observer has no planning halo under it, as Pulse has). Redraws the
## Overlay while it shows (it breathes with Pulse's planning halo).
func step_observer_halo(delta: float) -> void:
	var on: bool = _ready_cue_on()
	var before: float = _observer_ready_level
	if not observer_halo_allowed():
		_observer_ready_level = 0.0
	else:
		_observer_ready_level = Hud.pulse_ready_step(_observer_ready_level, on, delta)
	if _overlay != null and (_observer_ready_level > 0.0 or before > 0.0) and observer_halo_allowed():
		_overlay.queue_redraw()


## OBSERVER FORECAST (header): hands every Observer cell its forecast()
## entry (none: cleared) and board_ready(), and the header's Observers
## readout all of them, once a frame after the preview
## and at the start of a replay. The cells keep what they were given and
## change nothing when it is the same.
func _feed_observer_cells() -> void:
	if session == null or _cells.is_empty():
		return
	var ready: bool = board_ready()
	var by_zone: Dictionary[int, Dictionary] = {}
	var expected: Array[Dictionary] = forecast()
	# The header counts what the rings show.
	_hud.observers_readout.set_forecast(expected)
	for entry: Dictionary in expected:
		by_zone[entry["zone_index"] as int] = entry
	for collector: LevelData.CollectorDef in session.grid.collectors:
		var cell: GridCell = _cells.get(collector.pos) as GridCell
		if cell == null:
			continue
		if by_zone.has(collector.index):
			var entry: Dictionary = by_zone[collector.index]
			cell.set_forecast(entry["delivered_after"] as int, entry["need_after"] as int, entry["state"] as StringName)
		else:
			cell.set_forecast(-1, 0, &"")
		cell.set_ready(ready)
	if ready != _ready_named:
		# The ready Observer's accessible name follows the ready state.
		_ready_named = ready
		for collector: LevelData.CollectorDef in session.grid.collectors:
			_update_cell_a11y(collector.pos)


## OBSERVER TAP: Pulse's ready halo (Hud.observer_ready_halo()) round the
## outline of every Observer (GridCell.outline_box(): its ring on a small
## cell, so the light never lies on its number, the glass square on a large
## one), drawn outside it (no size change), off its "O2" and first on the
## Overlay. Never red: the stage.fill glow of Pulse's halo.
func _draw_observer_halo(layer: Control) -> void:
	if _observer_ready_level <= 0.0 or not observer_halo_allowed() or session == null:
		return
	var clock: float = _hud.glow_clock() if _hud != null else 0.0
	var halo: Color = Hud.observer_ready_halo(UiStyle.glow_color(UiStyle.color(&"stage.fill"), clock), _observer_ready_level)
	if halo.a <= 0.0:
		return
	var width: float = minf(Hud.pulse_ready_halo_width(_observer_ready_level), _cell_size * OBSERVER_HALO_MOST)
	var mesh: LineMesh = LineMesh.new()
	for collector: LevelData.CollectorDef in session.grid.collectors:
		var cell: GridCell = _cells.get(collector.pos) as GridCell
		if cell == null:
			continue
		var at: Vector2 = _cell_rect(collector.pos).position
		var outline: Dictionary = cell.outline_box()
		var box: Rect2 = outline[&"rect"]
		var tag: Rect2 = cell.tag_rect()
		if tag.has_area():
			tag.position += at
		BoardMarks.add_halo(mesh, Rect2(box.position + at, box.size), outline[&"radius"] as float, width, halo, tag)
	mesh.draw(layer)


func _draw_cursor_halo() -> void:
	var half: float = float(LightTextures.SIZE) * 0.5
	_cursor_halo.draw_texture_rect(LightTextures.halo(), Rect2(-half, -half, half * 2.0, half * 2.0), false)


## How the guide glow is drawn now (LookLevel.guide_glow(): breath, steady
## or edge).
func guide_glow_mode() -> StringName:
	return LookLevel.guide_glow(LookLevel.of_settings(ThemePalette.settings()))


## GUIDE: eases the glow towards guide_cell(): up over
## StageLight.RISE_SECONDS, down over FALL_SECONDS (never a cut), on the
## cell it last lit. At Full and Light its halo breathes (StageLight.breath(),
## never below GUIDE_BREATH_FLOOR), under reduced motion it is steady, in
## high contrast it is the focus.ring edge the Overlay draws instead.
func _step_guide_glow(delta: float) -> void:
	if _guide_glow == null:
		return
	var cell: Vector2i = guide_cell()
	if cell == NO_CELL and _guide_level <= 0.0:
		return
	var step: float = maxf(delta, 0.0)
	if cell != NO_CELL:
		_guide_glow_cell = cell
	var before: float = _guide_level
	if cell != NO_CELL:
		_guide_level = move_toward(_guide_level, 1.0, step / StageLight.RISE_SECONDS)
	else:
		_guide_level = move_toward(_guide_level, 0.0, step / StageLight.FALL_SECONDS)
	_guide_time += step
	var mode: StringName = guide_glow_mode()
	if mode == LookLevel.GUIDE_EDGE and before != _guide_level and _overlay != null:
		_overlay.queue_redraw()
	var shown: bool = (mode != LookLevel.GUIDE_EDGE and not _wireframe and _guide_level > 0.0
		and _guide_glow_cell != NO_CELL and _cell_size > 0.0)
	if _guide_glow.visible != shown:
		_guide_glow.visible = shown
	if not shown:
		return
	var breath: float = 1.0
	if mode == LookLevel.GUIDE_BREATH:
		breath = lerpf(GUIDE_BREATH_FLOOR, 1.0, StageLight.breath(_guide_time))
	var solus: Color = ThemePalette.solus()
	_guide_glow.position = _cell_center(_guide_glow_cell)
	_guide_glow.scale = Vector2.ONE * (_cell_size * GUIDE_HALO_SCALE / float(LightTextures.SIZE))
	_guide_glow.modulate = Color(solus.r, solus.g, solus.b, GUIDE_HALO_ALPHA * _guide_level * breath)


func _draw_guide_glow() -> void:
	var half: float = float(LightTextures.SIZE) * 0.5
	_guide_glow.draw_texture_rect(LightTextures.halo(), Rect2(-half, -half, half * 2.0, half * 2.0), false)


## GUIDE in high contrast: a focus.ring edge just outside the cell's glass
## square (the keyboard cursor's ring sits inside it), at the glow's level.
## Never red.
func _draw_guide_edge(layer: Control) -> void:
	if _guide_level <= 0.0 or _guide_glow_cell == NO_CELL or guide_glow_mode() != LookLevel.GUIDE_EDGE:
		return
	# FOLLOW ME, THE NOW FRAME: one frame a cell, handed over with eased
	# alphas: the edge falls while the frame rises there.
	var share: float = FollowMarks.frame_edge_share(_follow_frame, _guide_glow_cell)
	if share <= 0.0:
		return
	var cell_rect: Rect2 = _cell_rect(_guide_glow_cell)
	var width: float = cursor_ring_width()
	var glass: Rect2 = GridCell.glass_rect(cell_rect.size)
	glass.position += cell_rect.position
	var room: float = minf(cell_rect.size.x, cell_rect.size.y) * GridCell.GLASS_INSET
	var grow: float = minf(width * 0.5, maxf(0.0, room - width * 0.5))
	var ring: Rect2 = glass.grow(grow)
	var radius: float = maxf(0.0, _cell_size * GridCell.GLASS_RADIUS + grow)
	var points: PackedVector2Array = GridCell.rounded_points(ring, radius)
	points.append(points[0])
	var ring_color: Color = ThemePalette.focus()
	layer.draw_polyline(points, Color(ring_color, ring_color.a * _guide_level * share), width, true)


# ----------------------------------------------------------------------------
# Replay
# ----------------------------------------------------------------------------

func _reduced() -> bool:
	return ThemePalette.reduced_motion()


func _compute_step_seconds(step_total: int) -> float:
	var steps: float = float(maxi(1, step_total))
	var seconds: float = minf(STEP_SECONDS, MAX_REPLAY_SECONDS / steps) / _speed
	if _reduced():
		seconds = minf(seconds, REDUCED_STEP_SECONDS)
	return maxf(0.001, seconds)


func _begin_replay(result: TurnResult) -> void:
	_replaying = true
	# OBSERVER FORECAST: the plan is over; the cells' forecasts and the
	# triangle go before the replay's first frame.
	_feed_observer_cells()
	# The prediction is over: its marks go (the next plan computes new ones).
	var caps_before: Dictionary[Vector2i, int] = _cap_marks
	_cap_marks = {}
	_cap_shown.clear()
	_float_places.clear()
	_points_shown.clear()
	_lost_spots.clear()
	_timeout_ways.clear()
	_wave_cells = _cells_run_through(result)
	_fed_ways = fed_ways(result)
	_refresh_cap_cells(caps_before)
	_replay_instant = false
	_replay_result = result
	_hud.entropy_gauge.clear_predicted()
	if session.entropy_enabled:
		_backdrop.set_chaos(result.chaos_before)  # then follows the replay
	_replay_step = 0
	_shown_points = 0
	_shown_multiplier = 1
	# A perfect wave's light still on the grid fades out, as on a rewind; it
	# is never cut in one frame (stop() only where the grid is rebuilt).
	_crystal.fade_out()
	# CRYSTAL EFFECTS: between two waves the light runs with the replay's end.
	_perfect_light_due = celebrates(result) and not session.is_finished and not _reduced()
	_armed = -1
	_selected = NO_CELL
	_hover = NO_CELL
	_refresh_selection()
	_refresh_hint_note(false)
	_hud.set_mode(Hud.MODE_REPLAY)
	_hud.score_display.set_multiplier(1)
	_hud.score_display.clear_gain()
	_hud.wave_indicator.set_wave_particles(_spawned_wave(result), I18n.t("This wave"))
	_banner_left = 0.0
	_banner_holder.visible = false
	_particle_layer.clear(true)
	_particle_layer.static_labels = _reduced()
	_particle_layer.wireframe = _wireframe
	_particle_layer.time_scale = _speed
	_particle_layer.number_room = Rect2(Vector2.ZERO, Vector2(_grid_size) * _cell_size)
	_particle_layer.place_free = _number_place_free
	_particle_layer.number_keep_off = _observer_numbers()
	_step_seconds = _compute_step_seconds(result.steps.size())
	_light_plan = ReplayLightPlan.build(result, _step_seconds, _grid_size, _reduced(), _look_clock)
	_wave_layer.show_plan(_light_plan)
	_effect_plan = OperatorEffectPlan.build(result)
	_looks.begin(_effect_plan, _particle_layer, MOVE_FRACTION)
	_path_layer.queue_redraw()
	_overlay.queue_redraw()
	_update_all_cell_a11y()
	_start_step(0)


## The wave of the turn being replayed, in GameSession.get_wave_preview() format.
func _spawned_wave(result: TurnResult) -> Array[Dictionary]:
	var by_source: Dictionary[Vector3i, Dictionary] = {}
	var order: Array[Vector3i] = []
	if result.steps.is_empty():
		return []
	var first: Array = result.steps[0]
	for event: Dictionary in first:
		var kind: StringName = event["t"]
		if kind != &"spawn":
			continue
		var pos: Vector2i = event["pos"]
		var source_index: int = event["source_index"]
		var key: Vector3i = Vector3i(pos.x, pos.y, source_index)
		if not by_source.has(key):
			by_source[key] = {
				"source_index": source_index, "type": event["type"], "count": 0,
				"density": event["density"], "pos": pos, "dir": event["dir"],
			}
			order.append(key)
		var entry: Dictionary = by_source[key]
		var count: int = entry["count"]
		entry["count"] = count + 1
	var wave: Array[Dictionary] = []
	for key: Vector3i in order:
		wave.append(by_source[key])
	return wave


func _emit_cascade(event: Dictionary) -> void:
	var events: GameEventsScript = _events()
	if events != null:
		# A skip's burst is marked on a copy; the turn's own events stay as
		# they are.
		events.cascade_event.emit(event.merged({"skipped": true}) if _skipping else event)


func _start_step(index: int) -> void:
	_replay_step = index
	_replay_t = 0.0
	_replay_landed = false
	_replay_moves.clear()
	var step: Array = _replay_result.steps[index]
	if not _replay_instant:
		var replay_spoken: String = I18n.t("Step %d of %d of the pulse.") % [index, maxi(1, _replay_result.step_count)] if index > 0 else I18n.t("Particles enter the grid.")
		if index == 0 and _pulse_hidden() and not _key_accept.is_empty():
			# No Skip button: Enter (also P and a tap on the board) skips.
			replay_spoken += " " + I18n.t("Press %s to skip.") % _key_accept
		var watch: String = I18n.t("Watch the pulse.")
		# Where no Skip button stands, the line says that a tap skips.
		_write_line(PackedStringArray([I18n.t("Watch the pulse. Tap to skip.") if _pulse_hidden() else watch, watch, watch]), replay_spoken)

	# Everything moves first. Particles heading for the same cell line up on
	# their travel line (THE STACK in the header; ParticleSpawner.line_up()).
	var heading: Dictionary[Vector2i, Array] = {}
	for event: Dictionary in step:
		var kind: StringName = event["t"]
		if kind != &"move":
			continue
		_emit_cascade(event)
		var id: int = event["id"]
		var to: Vector2i = event["to"]
		var particle: Particle = _particle_layer.get_particle(id)
		if particle == null:
			continue
		particle.cell = to
		if not heading.has(to):
			var new_group: Array[Particle] = []
			heading[to] = new_group
		var group: Array[Particle] = heading[to]
		group.append(particle)
	var lost: Dictionary[int, bool] = {}
	# Lost with the next step, out through an Emitter at the board's edge, and
	# the cell it ends in: its cross stands before that Emitter.
	var leaving: Dictionary[int, Vector2i] = {}
	if not _replay_instant and not _reduced():
		for event: Dictionary in step:
			if event["t"] == &"lost" and (event["reason"] == GameTypes.LOST_EXIT or event["reason"] == GameTypes.LOST_REJECTED):
				lost[event["id"] as int] = true
		for event: Dictionary in (_replay_result.steps[index + 1] as Array if index + 1 < _replay_result.steps.size() else []):
			var particle: Particle = _particle_layer.get_particle(event["id"] as int) if event["t"] == &"lost" and event["reason"] == GameTypes.LOST_EXIT else null
			if particle != null and session.grid.cell_kind((event["pos"] as Vector2i) - particle.dir) == GameTypes.CellKind.SOURCE:
				leaving[particle.particle_id] = event["pos"]
	for to: Vector2i in heading:
		var group: Array[Particle] = heading[to]
		_particle_layer.line_up(group)
		for particle: Particle in group:
			particle.move_from = particle.position
			particle.move_to = _particle_layer.cell_center(to) + particle.stack_offset
			_replay_moves.append(particle)
		if not lost.is_empty():
			_particle_layer.stop_short(group.filter(func(particle: Particle) -> bool: return lost.has(particle.particle_id)), func(particle: Particle) -> Rect2: return _lost_spot(particle.cell, particle.dir))
		if not leaving.is_empty() and not session.grid.has_operator(to):
			_particle_layer.stop_short(group.filter(func(particle: Particle) -> bool: return leaving.has(particle.particle_id)), func(particle: Particle) -> Rect2: return _lost_spot(leaving[particle.particle_id], particle.dir), true)
	# The rings' count follows the number on the board, once per step.
	_particle_layer.settle_rings()
	# The step's meetings (a look only); a skipped replay shows none.
	if not _replay_instant:
		_looks.start_step(index)

	if _replay_instant or _reduced() or _replay_moves.is_empty():
		_land_step()


## The particles have arrived: everything else of the step happens.
func _land_step() -> void:
	_replay_landed = true
	for particle: Particle in _replay_moves:
		if is_instance_valid(particle):
			particle.position = particle.move_to
	_replay_moves.clear()
	var show: bool = not _replay_instant
	var touched: Dictionary[Vector2i, bool] = {}
	var step: Array = _replay_result.steps[_replay_step]
	for event: Dictionary in step:
		var kind: StringName = event["t"]
		match kind:
			&"move":
				continue
			&"spawn":
				_show_spawn(event, show)
				var spawn_pos: Vector2i = event["pos"]
				touched[spawn_pos] = true
			&"collect":
				_show_collect(event, show)
			&"lost":
				_show_lost(event, show)
			&"operate":
				_show_operate(event, show)
				var op_pos: Vector2i = event["pos"]
				touched[op_pos] = true
			&"combo":
				_show_combo(event, show)
				if show:
					_float_combo(event)
			&"entropy":
				var chaos: float = event["chaos"]
				_hud.entropy_gauge.set_running(chaos, show)
				_backdrop.set_chaos(chaos, show)
		_emit_cascade(event)
	for pos: Vector2i in touched:
		_restack(pos)
	if show:
		# After the restack: the looks read where the outputs' slots are.
		_looks.land_step(_replay_step)
		_update_particle_a11y()
		if _reduced():
			# Reduced motion: a brief highlight where something is, no sliding.
			for pos: Vector2i in _particle_layer.occupied_cells():
				_particle_layer.add_effect(ParticleSpawner.EFFECT_FLASH, _cell_center(pos), ThemePalette.accent(), "", 0.12)


func _restack(pos: Vector2i) -> void:
	var here: Array[Particle] = _particle_layer.particles_in_cell(pos)
	_particle_layer.line_up(here)
	for particle: Particle in here:
		particle.position = _particle_layer.cell_center(pos) + particle.stack_offset
		particle.move_from = particle.position
		particle.move_to = particle.position


func _effect(kind: StringName, at: Vector2, color: Color, seconds: float = 0.45) -> void:
	_particle_layer.add_effect(kind, at, color, "", seconds)


## FLOATING TEXTS (header): the first of `texts` (long, short) that has a
## free place rises beside the cell at `pos` (outside the board: beside the
## last cell before it). `what` (FLOAT_*): the same thing said there again
## takes the same place. Where there is no place it is not said here: the
## banner, the score and the announcements say it too. `must`: nothing else
## shows it on the board, so it may stand on an operator then.
func _float_text(pos: Vector2i, what: int, texts: PackedStringArray, color: Color, seconds: float = 0.9, must: bool = false) -> void:
	var px: int = _note_size()
	var cell: Vector2i = pos.clamp(Vector2i.ZERO, _grid_size - Vector2i.ONE)
	var key: Vector3i = Vector3i(cell.x, cell.y, what)
	var rise: Vector2 = Vector2(0.0, _float_rise())
	for text: String in texts:
		var box: Rect2 = _float_box(key, Plate.size_of(ThemePalette.font(), text, px) + rise, must and text == texts[texts.size() - 1])
		if box.has_area():
			_float_places[key] = box
			_particle_layer.add_effect(ParticleSpawner.EFFECT_TEXT, box.get_center() + rise * 0.5, color, text, seconds, px)
			return


## FLOATING TEXTS: how far one rises, px.
func _float_rise() -> float:
	return 0.0 if _reduced() else _cell_size * ParticleSpawner.TEXT_RISE


## FLOATING TEXTS: a box of at least `need` px for what `key` (cell and
## FLOAT_*) says: the one it had, else the best free one about its cell, at
## most two cells away and no further off the board than half a cell; else no
## area (above the first row it never stands: the wave's banner does).
## `must`: then the first that covers no number, no picture and no
## part of the HUD, else the nearest.
func _float_box(key: Vector3i, need: Vector2, must: bool) -> Rect2:
	var had: Rect2 = _float_places.get(key, Rect2())
	if need.x <= had.size.x + 0.5 and need.y <= had.size.y + 0.5:
		var others: Array[Rect2] = _particle_layer.text_sweeps(had.get_center() + Vector2(0.0, _float_rise() * 0.5))
		if not others.any(had.intersects):
			return had
	var words: Array[Rect2] = _particle_layer.text_sweeps()
	var hud: Array[Rect2] = _hud_rects()
	if _banner_holder.visible:
		# The holder is placed at once, the banner in it with the next sort.
		var holder: Rect2 = _banner_holder.get_global_rect()
		var banner: Vector2 = _banner.get_combined_minimum_size()
		hud.append(_path_layer.get_global_transform().affine_inverse() * Rect2(holder.get_center() - banner * 0.5, banner))
	# Never over the first row: the wave's banner comes there next.
	var off: float = _cell_size * 0.5
	var room: Rect2 = _lost_mark_room().intersection(Rect2(Vector2.ZERO, Vector2(_grid_size) * _cell_size).grow_individual(off, 0.0, off, off))
	# Room for one digit more: a sum that grows keeps its place.
	var size_wanted: Vector2 = need + Vector2(float(_note_size()) * 0.62, 0.0)
	var spots: Array[Rect2] = StreamPaths.note_spots(_cell_center(Vector2i(key.x, key.y)), _cell_size, size_wanted)
	var nothing: Dictionary[Vector2i, bool] = {}
	var at: int = StreamPaths.first_free(spots, func(box: Rect2) -> bool: return _mark_place_free(box, room, hud, words, _wave_cells))
	if at < 0:
		at = StreamPaths.first_free(spots, func(box: Rect2) -> bool: return _mark_place_free(box, room, hud, words, nothing))
	if at < 0 and must:
		at = StreamPaths.first_free(spots, func(box: Rect2) -> bool: return _mark_place_free(box, room, hud, words, nothing, false))
	if at >= 0:
		return spots[at]
	if not must:
		return Rect2()
	var middle: Vector2 = spots[0].get_center()
	for axis: int in 2:
		var half: float = size_wanted[axis] * 0.5
		middle[axis] = room.get_center()[axis] if room.size[axis] < size_wanted[axis] else clampf(middle[axis], room.position[axis] + half, room.end[axis] - half)
	return Rect2(middle - size_wanted * 0.5, size_wanted)


## ParticleSpawner NUMBERS: whether a number's plate may stand in `box`.
func _number_place_free(box: Rect2) -> bool:
	return session == null or _mark_place_free(box, Rect2(Vector2.ZERO, Vector2(_grid_size) * _cell_size), [], [], {})


## ParticleSpawner NUMBERS: where the Observers' numbers stand.
func _observer_numbers() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for pos: Vector2i in _cells:
		var box: Rect2 = _cells[pos].number_rect()
		if box.has_area():
			out.append(Rect2(Vector2(pos) * _cell_size + box.position, box.size))
	return out


## The cells the particles of `result` move through.
static func _cells_run_through(result: TurnResult) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for step: Array in result.steps:
		for event: Dictionary in step:
			if event["t"] == &"move":
				out[event["to"] as Vector2i] = true
	return out


## LOST MARKS in the replay: the cells of `result` in which an Observer takes
## a particle, each with the way it comes in (x, y: the cell; z, w: the way).
static func fed_ways(result: TurnResult) -> Dictionary[Vector4i, bool]:
	var out: Dictionary[Vector4i, bool] = {}
	var ways: Dictionary[int, Vector2i] = {}
	for step: Array in result.steps:
		for event: Dictionary in step:
			if event["t"] == &"move":
				ways[event["id"] as int] = ((event["to"] as Vector2i) - (event["from"] as Vector2i)).sign()
			elif event["t"] == &"collect":
				var pos: Vector2i = event["pos"]
				var way: Vector2i = ways.get(event["id"] as int, Vector2i.ZERO)
				out[Vector4i(pos.x, pos.y, way.x, way.y)] = true
	return out


func _show_spawn(event: Dictionary, show: bool) -> void:
	var particle: Particle = _particle_layer.spawn(event)
	if show and not _reduced():
		_effect(ParticleSpawner.EFFECT_SPAWN, particle.position, ThemePalette.particle_color(particle.type), 0.35)


func _show_collect(event: Dictionary, show: bool) -> void:
	var id: int = event["id"]
	var pos: Vector2i = event["pos"]
	var zone_index: int = event["zone_index"]
	var points: int = event["points"]
	var density: int = event["density"]
	_particle_layer.remove(id)
	if zone_index >= 0 and zone_index < _shown_delivered.size():
		_shown_delivered[zone_index] += density
	_shown_points += points
	if not show:
		return
	var at: Vector2 = _cell_center(pos)
	var cell: GridCell = _cells.get(pos)
	if cell != null:
		cell.collected()
	if not _reduced():
		_effect(ParticleSpawner.EFFECT_COLLECT, at, _fed_color(zone_index))
	# No points on a level whose stars count pieces: the score is hidden.
	if not _by_pieces():
		# All that arrives there at once is one sum.
		var before: Vector2i = _points_shown.get(pos, Vector2i(-1, 0))
		_points_shown[pos] = Vector2i(_replay_step, points + (before.y if before.x == _replay_step else 0))
		_float_text(pos, FLOAT_POINTS, PackedStringArray(["+%d" % _points_shown[pos].y]), ThemePalette.good())
	_refresh_zones(_shown_delivered)
	_update_cell_a11y(pos)
	_hud.score_display.set_gain(_shown_points * _shown_multiplier)


## The colour of the light that closes on an Observer when a particle
## arrives: "done" green with the one that makes its number exact (F1: green
## only ever means that), else the stage's own light, as the arc it adds to.
func _fed_color(zone_index: int) -> Color:
	if zone_index >= 0 and zone_index < _shown_delivered.size() and zone_index < session.grid.collectors.size():
		var need: int = session.grid.collectors[zone_index].required
		if zone_index < _shown_waiting.size():
			need += _shown_waiting[zone_index]
		if GameTypes.zone_state(_shown_delivered[zone_index], need) == GameTypes.ZONE_EXACT:
			return ThemePalette.good()
	return ThemePalette.solus()


## LOST MARKS in the replay: the box of the cross for a particle that comes
## to the cell `pos` on its way `dir` and is lost there: the place a plan
## gives it, off the words that show.
func _lost_spot(pos: Vector2i, dir: Vector2i) -> Rect2:
	var key: Vector4i = Vector4i(pos.x, pos.y, dir.x, dir.y)
	if _lost_spots.has(key):
		return _lost_spots[key]
	var half: float = lost_mark_reach()
	var way: Vector2 = Vector2(dir)
	var view: GridCell = _cells.get(pos)
	var room: Rect2 = _lost_mark_room()
	var hud: Array[Rect2] = _hud_rects()
	var words: Array[Rect2] = _particle_layer.text_sweeps()
	# The plan's keep off the counts on the streams, which a pulse hides.
	for plate: Dictionary in _marks.get(&"plates", [] as Array[Dictionary]) as Array[Dictionary]:
		words.append(plate[&"rect"] as Rect2)
	var free: Callable = func(box: Rect2) -> bool: return _mark_place_free(box, room, hud, words, {})
	var spots: Array[Rect2] = []
	var stops: Array[Rect2] = []
	var cross: Rect2 = Rect2()
	# The plan draws a stream beside the one it runs against: at a piece that
	# turns it round, and at the Emitter it came out of.
	var lane: Vector2 = Vector2.ZERO
	if view == null:
		var edge: Vector2 = _cell_center(pos) - way * _cell_size * 0.5
		spots = StreamPaths.exit_spots(edge, way, _cell_size, half, StreamPaths.room_past(edge, way, room, hud))
		var last: GridCell = _cells.get(pos - dir)
		# Beside a framed cell the plan has it behind the Emitter.
		var past: bool = (_marks.get(&"past", {}) as Dictionary).has(Vector4i(pos.x - dir.x, pos.y - dir.y, pos.x, pos.y))
		if last != null and last.kind == GameTypes.CellKind.SOURCE and not past:
			var beside: Vector2 = Vector2(-way.y, way.x) * StreamPaths.lane_offset(_cell_size) if last.source_next_count > 0 and last.source_dir == -dir else Vector2.ZERO
			stops = _emitter_spots(pos - dir, way, beside, StreamPaths.first_free(spots, free) >= 0, room, hud, words, {})
			if not stops.is_empty():
				pos -= dir
				view = last
				lane = beside
	elif session.grid.has_operator(pos):
		lane = Vector2(-way.y, way.x) * StreamPaths.lane_offset(_cell_size)
	var center: Vector2 = _cell_center(pos)
	if view != null and view.kind == GameTypes.CellKind.COLLECTOR and dir != Vector2i.ZERO:
		cross = _refused_cross(pos, way, Vector2.ZERO, _fed_ways.has(key), free, room, hud, words, {}, true)
		if not cross.has_area():
			# Nothing is free (the smallest cells): on the ring all the same,
			# for the moment the cross shows.
			cross = StreamPaths.ring_spots(ObserverRing.shape(_cell_size, ThemePalette.high_contrast()), center, Vector2.ZERO, way, StreamPaths.CROSS_LEAST, false)[0]
	elif view != null and view.kind != GameTypes.CellKind.WALL:
		# At a piece beside the lane it came by, as the plan has it: between
		# two of them there is no room in the middle.
		spots = stops if not stops.is_empty() else _loop_spots(pos, way, lane)
	if not spots.is_empty():
		var at: int = StreamPaths.first_free(spots, free) if view == null else -1
		if at < 0 and (view != null or session.grid.has_operator(pos - dir)):
			at = StreamPaths.first_free(spots, func(box: Rect2) -> bool: return _tip_place_free(box, room, hud, words, {}))
			if at < 0:
				at = StreamPaths.first_free(spots, func(box: Rect2) -> bool: return _over_place_free(box, room, hud, words, {}))
			if at < 0:
				# None (the top row under the gauge): on the piece's own tip,
				# for the moment the cross shows, and not on the HUD.
				spots = [StreamPaths.box(center - way * (_cell_size * 0.5 + StreamPaths.CROSS_LEAST), StreamPaths.CROSS_LEAST)]
				at = 0
		cross = spots[at] if at >= 0 else StreamPaths.box(keep_mark_in(spots[1].get_center(), half, room), half)
	elif not cross.has_area():
		cross = StreamPaths.box(center, half)
	_lost_spots[key] = cross
	return cross


func _show_lost(event: Dictionary, show: bool) -> void:
	var id: int = event["id"]
	var pos: Vector2i = event["pos"]
	var reason: StringName = event["reason"]
	var particle: Particle = _particle_layer.get_particle(id)
	var dir: Vector2i = particle.dir if particle != null else Vector2i.ZERO
	if reason == GameTypes.LOST_TIMEOUT:
		# A loop: a piece may have turned it since it came in.
		if _timeout_ways.is_empty():
			_timeout_ways = StreamPaths.ways_into(_replay_result.steps[_replay_step])
		dir = _timeout_ways.get(id, Vector2i.ZERO)
	_particle_layer.remove(id)
	if not show:
		return
	if _reduced():
		_float_text(pos, FLOAT_LOST, PackedStringArray([I18n.t("lost")]), ThemePalette.stage_muted(), 0.6, true)
	else:
		var cross: Rect2 = _lost_spot(pos, dir)
		_particle_layer.add_lost(cross.get_center(), cross.size.x * 0.5, ThemePalette.stage_muted(), 0.6, _disc_reach(cross, pos, true))
	if reason == &"rejected" or reason == &"wall":
		var cell: GridCell = _cells.get(pos)
		if cell != null:
			# An Observer shows it on the side the particle came in at.
			cell.refused(-Vector2(dir))


func _show_operate(event: Dictionary, show: bool) -> void:
	var pos: Vector2i = event["pos"]
	var removed: Array = event["removed"]
	var outputs: Array = event["outputs"]
	var actions: Array = event["actions"]
	for removed_id: int in removed:
		_particle_layer.remove(removed_id)
	for snapshot: Dictionary in outputs:
		var out_id: int = snapshot["id"]
		var existing: Particle = _particle_layer.get_particle(out_id)
		if existing != null:
			existing.apply_snapshot(snapshot)
			existing.cell = pos
		else:
			_particle_layer.spawn(snapshot)
	if not show:
		return
	var at: Vector2 = _cell_center(pos)
	var acted: bool = false
	for action: Dictionary in actions:
		var action_kind: StringName = action["kind"]
		acted = acted or action_kind != GameTypes.KIND_PASS
	# What the operator did shows on the beads, in its light and in what is
	# left behind (WHAT OPERATORS SHOW): no effect is played from here. The
	# pill and that light were started by the light plan (LIGHT IN SYNC), so
	# that they peak on this arrival; only a real act lights them
	# (ReplayLightPlan.acts()).
	# CAP LOSS: density over 9 was destroyed here. Said in words in every
	# motion mode. No cell cue: refused() is the red edge of a refused move.
	var destroyed: int = TutorialDemo.discarded_density(event)
	if destroyed > 0:
		# One text per spot (ParticleSpawner): a Kin that caps again while
		# its words still show gets the sum, as the preview and banner do.
		_cap_shown[pos] = _cap_shown.get(pos, 0) + destroyed
		_float_text(pos, FLOAT_ACTION, PackedStringArray([cap_word(_cap_shown[pos]), cap_word_short(_cap_shown[pos])]), UiStyle.color(&"status.warn"), 1.3, true)
	elif _reduced() and acted:
		# Text labels instead of effects (spec 14.5).
		var dominant: StringName = event["kind"]
		var word: String = I18n.t(ACTION_WORDS[dominant]) if ACTION_WORDS.has(dominant) else String(dominant)
		_float_text(pos, FLOAT_ACTION, PackedStringArray([word]), ThemePalette.text(), 0.7, true)


func _show_combo(event: Dictionary, show: bool) -> void:
	var combo_name: String = GameTypes.combo_title(event)
	var multiplier: int = event["multiplier"]
	var bonus: int = event["bonus"]
	var pos: Vector2i = event["pos"]
	_shown_multiplier = maxi(_shown_multiplier, multiplier)
	var combo_id: Variant = event.get("id")
	if combo_id != null:
		_hud.combo_goals.mark_done(StringName(str(combo_id)))
	if not show:
		return
	_hud.score_display.set_multiplier(_shown_multiplier)
	_hud.score_display.set_gain(_shown_points * _shown_multiplier)
	if not _reduced():
		_effect(ParticleSpawner.EFFECT_RING, _cell_center(pos), UiStyle.color(&"status.warn"), 0.7)
	if _by_pieces():
		# Stars count pieces: the bonus is points, so it is left out.
		_show_banner((I18n.t("COMBO  %s  x%d") % [combo_name, multiplier]).split("  ", false), UiStyle.color(&"status.warn"), 1.6)
		_announce(I18n.t("Combo: %s, multiplier %d.") % [combo_name, multiplier])
		return
	_show_banner((I18n.t("COMBO  %s  x%d  +%d") % [combo_name, multiplier, bonus]).split("  ", false), UiStyle.color(&"status.warn"), 1.6)
	_announce(I18n.t("Combo: %s, multiplier %d, bonus %d.") % [combo_name, multiplier, bonus])


## FLOATING TEXTS: a combo's name beside the cell that made it, written after
## its banner stands, so that it keeps off that too.
func _float_combo(event: Dictionary) -> void:
	var times: String = "x%d" % int(event["multiplier"])
	_float_text(event["pos"] as Vector2i, FLOAT_COMBO, PackedStringArray(["%s %s" % [GameTypes.combo_title(event), times], times]), UiStyle.color(&"status.warn"), 1.3)


func _update_particle_a11y() -> void:
	var now: Dictionary[Vector2i, bool] = _particle_layer.occupied_cells()
	for pos: Vector2i in _particle_cells:
		if not now.has(pos):
			_update_cell_a11y(pos)
	for pos: Vector2i in now:
		_update_cell_a11y(pos)
	_particle_cells = now


## LIGHT IN SYNC (look port T5): the operator lights of the replay come
## from the turn's ReplayLightPlan, not from the landing itself, so each
## pill's StageLight starts rising RISE_SECONDS before its particle arrives
## and peaks on the arrival (the first arrivals of a pulse peak late, never
## faster). Fired from _process() on the look clock, before the replay steps.
func _fire_lights() -> void:
	if _light_plan == null:
		return
	for hit: Dictionary in _light_plan.take_due_hits(_look_clock):
		var cell: Vector2i = hit["cell"]
		var view: OperatorView = _op_views.get(cell)
		if view != null:
			view.light_up()
		# The operator's own light rises with the pill's (THE OPERATORS' LIGHT).
		if _replaying and not _replay_instant:
			_looks.light_up(hit["key"], float(hit["arrival"]) - _look_clock, _step_seconds)


## A new step length mid-replay (a speed change, reduced motion): the plan
## recomputes what is still to come from now.
func _replan_lights() -> void:
	if _light_plan != null and _replaying:
		_light_plan.rebuild_from(_look_clock, _replay_step, _replay_t, _replay_landed, _step_seconds, _reduced())


## The replay ends at once (skip): nothing more lights; lit pills and live
## fronts fall through their fades.
func _end_replay_lights() -> void:
	if _light_plan != null:
		_light_plan.skip(_look_clock)
	for pos: Vector2i in _op_views:
		_op_views[pos].fade_light()
	_wave_layer.fade_out()


## Seconds on the look clock (only forward; the light plan's clock).
func look_clock() -> float:
	return _look_clock


## The light plan of the pulse being replayed (or the last one; null after a
## rewind or before the first pulse).
func light_plan() -> ReplayLightPlan:
	return _light_plan


## The board's WaveLayer.
func wave_layer() -> WaveLayer:
	return _wave_layer


## The effect plan of the pulse being replayed (or the last one; null before
## the first pulse): what each acting operator did (WHAT OPERATORS SHOW).
func effect_plan() -> OperatorEffectPlan:
	return _effect_plan


## The replay position, for tests: {step: int, fraction: float (0..1 of the
## step), landed: bool, land_fraction: float (MOVE_FRACTION)}.
func replay_position() -> Dictionary:
	return {"step": _replay_step, "fraction": _replay_t, "landed": _replay_landed, "land_fraction": MOVE_FRACTION}


# SIGNS (ParticleSpawner): how lit the pill of `cell` is, as its own sign
# is drawn (OperatorView._draw()).
func _sign_lit(cell: Vector2i) -> float:
	var view: OperatorView = _op_views.get(cell)
	return PillColors.page_ease(view.light_level()) if view != null else 0.0


func _process_replay(delta: float) -> void:
	_replay_t += delta / _step_seconds
	if not _replay_landed:
		var travelled: float = clampf(_replay_t / MOVE_FRACTION, 0.0, 1.0)
		for particle: Particle in _replay_moves:
			if is_instance_valid(particle):
				# Dense particles move heavier (Particle.travel_ease()).
				var weighted: float = Particle.travel_ease(travelled, particle.state, particle.density)
				particle.position = particle.move_from.lerp(particle.move_to, weighted)
		if travelled >= 1.0:
			_land_step()
	if _replay_t >= 1.0 and _replaying:
		if _replay_step >= _replay_result.steps.size() - 1:
			_finish_replay()
		else:
			_start_step(_replay_step + 1)
	# WHAT OPERATORS SHOW: the beads' looks follow the replay position.
	if _replaying:
		_looks.frame(_replay_step, _replay_t, _replay_landed)
		_step_perfect_light()


## CRYSTAL EFFECTS: starts a perfect wave's light once what is left of the
## replay is the time it needs, so it is dark again when planning opens.
func _step_perfect_light() -> void:
	if not _perfect_light_due:
		return
	var left: float = (float(_replay_result.steps.size() - _replay_step) - _replay_t) * _step_seconds
	if left <= CrystalField.PERFECT_SECONDS + PERFECT_LIGHT_MARGIN:
		_perfect_light_due = false
		_show_perfect_turn(maxf(0.001, left - PERFECT_LIGHT_MARGIN))


## A perfect turn is celebrated (words, flood, chord) only when it does not
## end the try without a win: a wave that leaves an Observer over its need ends
## the level as incomplete, and the formula's perfect flag ignores the need.
static func celebrates(result: TurnResult) -> bool:
	return GameTypes.celebrates(result.perfect, result.outcome)


## THE WAVE BANNER's parts, which share its lines (BannerPlace.fit()): the
## wave and its points, the care points of waiting Observers, what the cap of
## 9 took (both explain the points), and "PERFECT WAVE". A board whose stars
## count pieces has no points, and a one-wave board (the first stretch) names
## no wave: waves are taught on level 11 (final review J5). It says "NOTHING
## LOST": "PERFECT" alone, beside one star, would read as the best play.
func _wave_parts(result: TurnResult, care_change: Vector2i, celebrate: bool) -> PackedStringArray:
	var parts: PackedStringArray = PackedStringArray()
	if _by_pieces():
		if session.turns_total > 1:
			parts.append(I18n.t("Wave %d") % (result.turn + 1))
	else:
		if result.score_gained < 0:
			parts.append(I18n.t("Wave %d: -%s") % [result.turn + 1, I18n.group_digits(-result.score_gained)])
		else:
			parts.append(I18n.t("Wave %d: +%s") % [result.turn + 1, I18n.group_digits(result.score_gained)])
		parts.append_array(care_line(care_change.x, care_change.y).split(BannerPlace.JOIN, false))
	if result.capped_density > 0:
		parts.append(cap_word(result.capped_density))
	if celebrate:
		parts.append(I18n.t("NOTHING LOST") if session.turns_total == 1 else I18n.t("PERFECT WAVE"))
	return parts


func _finish_replay() -> void:
	var result: TurnResult = _replay_result
	var skipped: bool = _replay_instant
	_replaying = false
	_replay_instant = false
	_replay_moves.clear()
	_replay_landed = true
	_looks.finish()
	# A skip too: lit lights, remains and meetings fall on their own (never
	# cut from lit to nothing); the ones still waiting were never lit and go.
	_particle_layer.clear()
	_particle_layer.drop_waiting()
	var had_particles: Dictionary[Vector2i, bool] = _particle_cells
	_particle_cells = {}
	for pos: Vector2i in had_particles:
		_update_cell_a11y(pos)

	_hud.score_display.set_multiplier(result.multiplier)
	_hud.score_display.set_score(session.score, true)
	var raw_score: int = session.scoring.score if session.scoring != null else session.score
	_hud.score_display.set_gain(shown_gain(raw_score, result.score_gained, session.is_finished))
	if session.entropy_enabled:
		_hud.entropy_gauge.set_chaos(session.chaos, not skipped)
		_backdrop.set_chaos(session.chaos, not skipped)
	# After the session's update: the marks change on screen now (15.29).
	_refresh_zones(_delivered_now())
	var waiting_line: String = _waiting_line(_shown_waiting)
	var care_change: Vector2i = care_marks(_shown_waiting, _waiting_now())
	_shown_waiting = _waiting_now()

	var events: GameEventsScript = _events()
	if events != null:
		events.turn_finished.emit(result)

	# A turn is a wave (spec 15.14): the banner, the status and the screen
	# reader all call it "wave", like the HUD's wave readout.
	var celebrate: bool = celebrates(result)
	var parts: PackedStringArray = _wave_parts(result, care_change, celebrate)
	# Stars that count pieces: no points in the spoken wave either.
	var spoken: String = PulseWords.finished(result, session.turns_total, not _by_pieces())
	var care_said: String = "" if _by_pieces() else care_spoken(care_change.x, care_change.y)
	if not care_said.is_empty():
		spoken += " " + care_said
	if not waiting_line.is_empty():
		spoken += " " + waiting_line
	if celebrate and session.turns_total > 1:
		spoken += " " + I18n.t("Perfect wave.")
	if session.entropy_enabled:
		spoken += " " + I18n.t("Chaos %d percent.") % roundi(session.chaos)
	if not _by_pieces():
		spoken += " " + I18n.t("Score %d.") % session.score
	# The wave's times are said, not written: the banner has the score alone
	# (phone audit G4) and the result screen has them all.
	spoken = ("%s %s" % [spoken, _pacer.replay_finished()]).strip_edges()
	# After a hint was used: say when the next wave needs a change (15.17).
	var nudge: String = _hint_nudge(true)
	var nudge_spoken: String = _hint_nudge(false)
	if not nudge_spoken.is_empty():
		spoken = "%s %s" % [spoken, nudge_spoken]
	elif _try_is_lost():
		# With no hint used the help sentence says so (THE OUTLOOK).
		spoken = "%s %s" % [spoken, dead_end_words(_way_back(), true)]
	# Stamina that came back for this wave (spec 15.19).
	if not _stamina_note.is_empty():
		spoken = "%s %s" % [spoken, _stamina_note]
		_stamina_note = ""
	# NOTES ON THE BOARD: frames that start with the next wave (none on a board
	# that starts it ready).
	if mistakes_shown() and not session.is_finished and nudge.is_empty() and not _notes_said and not _try_is_lost() and not session.would_win(session.preview_pulse()):
		spoken = ("%s %s" % [spoken, _notes_spoken(session.turn_index + 1)]).strip_edges()
	_announce(spoken)
	# CRYSTAL EFFECTS: between two waves the light is over by now; what a skip
	# (or a slow frame) left of it fades. After the last wave nothing opens, so
	# there it starts here. It celebrates, so a perfect last wave of a level
	# that still fails (not enough density in total) does not get it. On the
	# last level's win the finale in _begin_ending replaces it.
	_perfect_light_due = false
	_crystal.fade_out()
	if celebrate and session.is_finished and session.outcome == GameTypes.OUTCOME_WIN:
		_show_perfect_turn()

	if session.is_finished:
		# A last miss on the first stretch has nothing to say here.
		var first: String = "" if parts.is_empty() else parts[0]
		# A line that wraps does it between two parts, never inside one.
		var whole: PackedStringArray = PackedStringArray()
		for part: String in parts:
			whole.append(PlanLines.in_one_piece(part))
		_write_line(PackedStringArray([BannerPlace.JOIN.join(whole), first, first]))
		_begin_ending()
		return
	_show_banner(parts, ThemePalette.good() if celebrate else ThemePalette.text(), BANNER_SECONDS)
	session.begin_plan()
	# The banner shows the wave's result; the status line goes back to what to
	# do next (or the hint's nudge) instead of repeating it.
	_enter_plan(nudge, nudge_spoken)
	# Once more when the new wave's lines stand where they belong.
	_place_banner.call_deferred()


## A perfect wave's light on the grid (spec 8.2 "Equilibrium Wave"; CRYSTAL
## EFFECTS), in ThemePalette.good(). `seconds`: the time it has, 0 = all it
## needs; CrystalField starts none when that is too little.
func _show_perfect_turn(seconds: float = 0.0) -> void:
	_crystal.play(CrystalField.MODE_PERFECT, _grid_size, _cell_size, ThemePalette.good(), _held_cells(), seconds)


## The cells that hold something (an Emitter, an Observer, a Barrier, a
## piece): the crystal's lines stay off them (CrystalField.held).
func _held_cells() -> Dictionary:
	var out: Dictionary = {}
	for pos: Vector2i in _cells:
		if _cells[pos].kind != GameTypes.CellKind.EMPTY or _op_views.has(pos):
			out[pos] = true
	return out


## `status`: the status line instead of _plan_status(); `spoken` its
## screen-reader form (key names kept, spec 15.23), "" = the same.
func _enter_plan(status: String = "", spoken: String = "") -> void:
	TapGuard.changed()
	_hud.set_mode(Hud.MODE_PLAN)
	_wave_fresh = true
	_refresh_turn_info()
	_refresh_stock()
	_arm_silently()
	# FOLLOW ME: this wave's target, and its demo is due.
	_follow_begin_wave()
	_refresh_selection()
	_mark_preview_dirty()
	_update_all_cell_a11y()
	if status.is_empty():
		_set_plan_status()
		_maybe_notes_line(false)
		# A line that waited for the replay (UPRIGHT LINE).
		if not _upright_said and UiStyle.form() == UiStyle.FORM_SIDEWAYS:
			_maybe_upright_line.call_deferred()
	else:
		_status_bare = _hint_nudge_short(status)
		_set_status(status, false, spoken)
		_dead_end_shown = status == dead_end_words(_way_back(), false)
	if is_inside_tree() and get_viewport().gui_get_focus_owner() == null:
		_focus_cursor()
	if not _mistakes.is_empty():
		_overlay.queue_redraw()
	_refresh_rewind()
	_cursor_walked = false
	_log_add("plan")


# ----------------------------------------------------------------------------
# End of level
# ----------------------------------------------------------------------------

func _begin_ending() -> void:
	if _ending or session == null or not session.is_finished:
		return
	_ending = true
	TapGuard.changed()
	_navigated = false
	_cancel_pointer()
	hide_hint()
	_hud.set_mode(Hud.MODE_LOCKED)
	_refresh_turn_info()
	_refresh_rewind()
	_path_layer.queue_redraw()
	_overlay.queue_redraw()
	var won: bool = session.outcome == GameTypes.OUTCOME_WIN
	_hud.score_display.set_won(won)
	_refresh_par()
	var saves: SaveScript = _saves()
	var attempt_no: int = 0
	# Read before record_result() changes the stars (the play count's first_win).
	var first_win: bool = won and saves != null and saves.get_stars(level_number) == 0
	if saves != null:
		if won:
			saves.record_result(level_number, session.score, session.stars)
			if _by_pieces():
				saves.record_pieces(level_number, session.pieces_used())
		# Every finished attempt counts, won or not (spec 15.21).
		attempt_no = saves.note_attempt(level_number)
		# A try that was not won (overload, stasis, goal not met) counts
		# towards opening the tutorial (spec 15.30). Leaving for the menu
		# never gets here.
		if not won:
			saves.note_fail(level_number)
	var summary: Dictionary = session.get_summary()
	# The extras the play report needs (spec 15.21; see GameEvents.level_finished).
	summary["timing"] = _pacer.summary() if _pacer != null else {}
	summary["rewinds_used"] = get_rewinds_used()
	summary["attempt_no"] = attempt_no
	summary["first_win"] = first_win
	summary["attempt_record"] = session.get_attempt_record()
	_log_fill(summary)
	var events: GameEventsScript = _events()
	if events != null:
		events.level_finished.emit(summary)

	var reduced: bool = _reduced()
	var spoken: String = ""
	match session.outcome:
		GameTypes.OUTCOME_WIN:
			var perfect_end: bool = session.last_result != null and session.last_result.perfect and session.entropy_enabled
			_show_flash(Names.EQUILIBRIUM.to_upper() if perfect_end else I18n.t("LEVEL COMPLETE"), ThemePalette.good())
			if _by_pieces():
				spoken = I18n.tn("Level complete. %d star.", "Level complete. %d stars.", session.stars) % session.stars
			else:
				spoken = I18n.tn("Level complete. Score %d, %d star.", "Level complete. Score %d, %d stars.", session.stars) % [session.score, session.stars]
			if is_finale():
				_crystal.play(CrystalField.MODE_FINALE, _grid_size, _cell_size, ThemePalette.good(), _held_cells())
				spoken += " " + I18n.t("The grid crystallizes.")
		GameTypes.OUTCOME_OVERLOAD:
			_show_flash(I18n.t(Names.ENDING_OVERLORD).to_upper(), ThemePalette.stage_chaos())
			spoken = I18n.t("%s at %d percent: chaos rules. This try is over; Retry starts fresh.") % [I18n.t(Names.ENDING_OVERLORD), roundi(session.chaos)]
			_write_line(PlanLines.gauge_end(true, roundi(session.chaos)))
		GameTypes.OUTCOME_STASIS:
			_show_flash(I18n.t(Names.ENDING_BASIS).to_upper(), ThemePalette.muted())
			# Everything greys out.
			var dim: Color = UiStyle.color(&"board.stasis.dim")
			_grid.modulate = dim
			_operator_layer.modulate = dim
			spoken = I18n.t("%s at %d percent chaos: the board is all order. This try is over; Retry starts fresh.") % [I18n.t(Names.ENDING_BASIS), roundi(session.chaos)]
			_write_line(PlanLines.gauge_end(false, roundi(session.chaos)))
		_:
			_show_flash(I18n.t("NOT YET"), ThemePalette.text_dim())
			spoken = I18n.t("Not yet. %s") % _incomplete_reason(summary)
			# "NOT YET" stands on the board; the help sentence says why.
			var why: PackedStringArray = _incomplete_forms(summary)
			if not why[PlanLines.WHOLE].is_empty():
				_write_line(why)
	_announce(spoken)
	_end_left = END_SECONDS_REDUCED if reduced else END_SECONDS
	if _crystal.mode == CrystalField.MODE_FINALE and not reduced:
		_end_left = maxf(_end_left, FINALE_END_SECONDS)


## WHICH OBSERVER: the tag ("O2") that the Observer `index` wears on the board
## now; "" where its cell draws none (GridCell.tag_rect()).
func _drawn_tag(index: int) -> String:
	if session == null or index < 0 or index >= session.grid.collectors.size():
		return ""
	var cell: GridCell = _cells.get(session.grid.collectors[index].pos)
	return cell.index_tag() if cell != null and cell.tag_rect().has_area() else ""


## WHICH OBSERVER: true when a line has to do without the tag of one of
## `missed` ([zone index, ...] each), for `heard` never.
func _untagged(missed: Array, heard: bool) -> bool:
	for entry: Array in missed:
		if not heard and _drawn_tag(int(entry[0])).is_empty():
			return true
	return false


## The reason of the spoken "Not yet." line, every clause of it: "The
## Observer got 0 of 3."
func _incomplete_reason(summary: Dictionary) -> String:
	return _sentence_of(_incomplete_clauses(summary, [], true))


## The same reason for the help sentence while the end plate stands, as
## [whole, short, tiny]: every clause, the first one, the first one in few
## words ("O1: 0 of 2."). Where the chaos alone was the reason, the words of
## an end of the gauge, which say what to do about it.
func _incomplete_forms(summary: Dictionary) -> PackedStringArray:
	var few: Array[String] = []
	var clauses: PackedStringArray = _incomplete_clauses(summary, few, false)
	if clauses.is_empty():
		return PackedStringArray(["", "", ""])
	if few[0].is_empty():
		return PlanLines.gauge_end(session.entropy.chaos > session.entropy.equilibrium_max, roundi(session.entropy.chaos))
	return PackedStringArray([_sentence_of(clauses), _sentence_of(clauses.slice(0, 1)), few[0]])


## The clauses of that reason, `heard` or written (WHICH OBSERVER), and in
## `few` the same ones in few words ("" for the chaos, the last one). EARLY
## END (the exact rule; final review 2026-12-18, spec 15.11): a try that an
## Observer over its number ended before the last wave names only that
## Observer; the waves that never came leave no short Observer, no required
## combo and no chaos to judge.
func _incomplete_clauses(summary: Dictionary, few: Array[String], heard: bool) -> PackedStringArray:
	var parts: PackedStringArray = PackedStringArray()
	var early: bool = int(summary.get("turns_played", 0)) < int(summary.get("turns_total", 0))
	var zones: Array = summary.get("zones", [])
	# The ones without their number: [zone index, delivered, need].
	var missed: Array = []
	for zone: Variant in zones:
		if zone is Dictionary:
			var data: Dictionary = zone
			var delivered: int = data.get("delivered", 0)
			var need: int = data.get("need", data.get("required", 0))
			var state: StringName = data.get("state", GameTypes.zone_state(delivered, need))
			if state == GameTypes.ZONE_OVER or (state != GameTypes.ZONE_EXACT and not early):
				missed.append([int(data.get("zone_index", 0)), delivered, need])
	var several: bool = zones.size() > 1
	var untagged: bool = several and _untagged(missed, heard)
	if untagged and missed.size() > 1:
		parts.append(AttemptAnalysis.the_observers(missed))
		few.append(PlanLines.observer(AttemptAnalysis.one_observer(), "", missed[0][1], missed[0][2])[PlanLines.TINY])
	else:
		for entry: Array in missed:
			var tag: String = AttemptAnalysis.one_observer() if untagged else (Names.observer_tag(entry[0]) if several else "")
			few.append(PlanLines.observer(tag, "", entry[1], entry[2])[PlanLines.TINY])
			parts.append(_missed_clause(entry, several, untagged))
	var missing: Array = [] if early else summary.get("missing_required_combos", [])
	for combo_id: Variant in missing:
		if combo_id is StringName:
			parts.append(I18n.t("combo %s was not triggered") % GameTypes.combo_name(combo_id))
			few.append(PlanLines.no_combo())
	if not early and session.entropy_enabled and not session.entropy.in_equilibrium():
		parts.append(I18n.t("chaos ended outside the %s zone") % Names.EQUILIBRIUM)
		few.append("")
	return parts


## "Observer O1 got 0 of 2" / "One Observer got 5 of 4: one more than it
## asks" (`untagged`) / "The Observer got ..." (not one of `several`): how
## `entry` ([zone index, delivered, need]) missed its number, as a clause.
func _missed_clause(entry: Array, several: bool, untagged: bool) -> String:
	var who: String = I18n.t_noted("The %s (starts a sentence)") % Names.OBSERVER
	if untagged:
		who = AttemptAnalysis.one_observer()
	elif several:
		who = AttemptAnalysis.observer_text(entry[0])
	var over: int = int(entry[1]) - int(entry[2])
	if over > 0:
		# Too many is told calmly, never as a fault.
		return I18n.fill_over(
			I18n.tn("%s got %d of %d: one more than it asks", "%s got %d of %d: %d more than it asks", over),
			[who, entry[1], entry[2]], over)
	return I18n.t("%s got %d of %d") % [who, entry[1], entry[2]]


## Clauses as one sentence ("" for none). Only the first letter is raised:
## String.capitalize() would capitalise every word and take the hyphens out
## of a combo's name. They are joined by a template of their own (a noted
## key, not the one that joins an operator's spoken name), so a language can
## choose its own separator.
func _sentence_of(clauses: PackedStringArray) -> String:
	if clauses.is_empty():
		return ""
	var sentence: String = clauses[0]
	for i: int in range(1, clauses.size()):
		sentence = I18n.t_noted("%s, %s (list of reasons)") % [sentence, clauses[i]]
	return "%s%s." % [sentence.substr(0, 1).to_upper(), sentence.substr(1)]


## The end banner is over (it ran out, or Escape, a tap or Pulse cut it
## short): the result screen opens, once; after a miss on a pieces level
## the board plans again instead (RETRY, _begin_retry()).
func _go_level_complete() -> void:
	if _navigated or session == null:
		return
	# RETRY: after a miss on a pieces level the board is the try again.
	if _retry_due():
		_begin_retry()
		return
	_navigated = true
	_end_left = 0.0
	var events: GameEventsScript = _events()
	if events != null:
		events.navigate.emit(&"level_complete", _level_complete_params())


# ----------------------------------------------------------------------------
# RETRY (first world, Task 5.4): a miss on a pieces level keeps the pieces
# ----------------------------------------------------------------------------

## RETRY: the misses of this visit to the level (tests). A restart keeps the
## visit; another level, or a new board from the menu, starts at 0.
func misses_this_visit() -> int:
	return _misses


## RETRY: true while the end banner of a try that was not won shows on a
## level whose stars count pieces: when it ends the board plans again.
func _retry_due() -> bool:
	return (_ending and session != null and level != null and session.is_finished
		and session.outcome != GameTypes.OUTCOME_WIN and _by_pieces())


## RETRY: the board is the try again. The try that missed was recorded by
## _begin_ending() (note_attempt, note_fail, level_finished, the count) and
## its banner has shown; now the board plans again on a NEW GameSession that
## holds the same pieces (from the level's stock), with a new wave clock, a
## new stamina attempt and a new action log ("restart", one "place" per kept
## piece, "plan"). The miss line goes on the status line and the missed
## Observers' cells keep how they missed. The second miss of the visit turns
## the follow-me demo on and makes it due once (design Q1 a). No tutorial
## policy is asked (it is no fresh start). `announce` false: the board is
## about to be reopened (a language change, a flip, Settings), which writes
## the line again.
func _begin_retry(announce: bool = true) -> void:
	if not _retry_due():
		return
	var layout: Array = _layout_snapshot()
	var zones: Array = _missed_zones()
	var fresh: GameSession = GameSession.create(level)
	if fresh == null:
		return
	fresh.god_mode = session.god_mode
	fresh.ignore_stock = session.ignore_stock
	fresh.begin_plan()
	_apply_layout(layout, fresh)

	# The end is over: its tint, plate and dimming fall over
	# StageLight.FALL_SECONDS (_fade_flash_out(), never cut); lit pills and
	# a flood fall on their own, as for a rewind.
	_ending = false
	_navigated = false
	_end_left = 0.0
	_fade_flash_out()
	_banner_left = 0.0
	_banner_holder.visible = false
	_cancel_pointer()
	_crystal.fade_out()
	_particle_layer.clear(true)
	for pos: Vector2i in _op_views:
		_op_views[pos].fade_light()
	_light_plan = null
	_wave_layer.fade_out()

	# The new try's session, published as a load does.
	_release_session()
	session = fresh
	session.operators_changed.connect(_on_operators_changed)
	_history.clear()
	_rewind_marks.clear()
	_hint_turn = -1
	_hint_max_tier = HintPlanner.TIER_NONE
	_stamina_note = ""
	_shown_points = 0
	_shown_multiplier = 1
	_shown_delivered = _delivered_now()
	_shown_waiting = _waiting_now()
	_armed = -1
	_selected = NO_CELL
	_stamina.begin_attempt(level_number)
	var events: GameEventsScript = _events()
	if events != null:
		events.current_session = session
		events.level_started.emit(session)
	_sync_operator_views(false)
	_refresh_hud()
	_pacer.level_loaded(session, level, null)
	_log_retry(layout)

	# The visit's misses; the second one shows the moves once.
	if _miss_level != level.number:
		_misses = 0
	_miss_level = level.number
	_misses += 1
	_miss_zones = zones
	if _misses == 2:
		_miss_read_left = MISS_READ_SEC
		_follow_on = true
		_follow_shown = -1
	_enter_plan()
	accessibility_description = _board_description()
	_path_layer.queue_redraw()
	_overlay.queue_redraw()
	_refresh_rewind(true)
	_show_miss_line(announce)


## RETRY: the Observers the ended session missed, as [zone index, delivered,
## need] (plain data, for the resume state too).
func _missed_zones() -> Array:
	var zones: Array = []
	for zone: Dictionary in session.zone_progress():
		if StringName(zone.get("state", &"")) == GameTypes.ZONE_EXACT:
			continue
		zones.append([int(zone.get("zone_index", 0)), int(zone.get("delivered", 0)), int(zone.get("need", 0))])
	return zones


## RETRY: how one Observer missed: "0 of 2: 2 short." / "3 of 2: one too
## many." (words of relief: short and too many, never blame). `tagged` puts
## its drawn tag in front ("O2: ..."), for the status line of a level with
## more than one Observer.
func _miss_part(entry: Array, tagged: bool) -> String:
	var delivered: int = int(entry[1])
	var need: int = int(entry[2])
	var text: String = ""
	if delivered < need:
		var short: int = need - delivered
		text = I18n.fill_over(I18n.tn("%d of %d: one short.", "%d of %d: %d short.", short), [delivered, need], short)
	else:
		var over: int = delivered - need
		text = I18n.fill_over(I18n.tn("%d of %d: one too many.", "%d of %d: %d too many.", over), [delivered, need], over)
	if tagged:
		text = I18n.t_noted("%s: %s (a drawn tag, then how it missed)") % [Names.observer_tag(int(entry[0])), text]
	return text


## RETRY: how the last try missed, every missed Observer ("" when the board
## is no longer the one that missed), `heard` or written: WHICH OBSERVER, in
## the end's own words where the board draws no tag ("One Observer got 0 of
## 3.").
func _miss_text(heard: bool) -> String:
	if session == null or _miss_zones.is_empty():
		return ""
	var several: bool = session.grid.collectors.size() > 1
	if several and _untagged(_miss_zones, heard):
		return _sentence_of([AttemptAnalysis.the_observers(_miss_zones) if _miss_zones.size() > 1 else _missed_clause(_miss_zones[0], true, true)])
	var parts: PackedStringArray = PackedStringArray()
	for entry: Variant in _miss_zones:
		parts.append(_miss_part(entry as Array, several))
	return " ".join(parts)


## RETRY: the miss line, `heard` or written: how it missed, then what to do:
## "0 of 2: 2 short. Change the board, then tap the Observer."
func _miss_line(heard: bool) -> String:
	var many: bool = session != null and session.grid.collectors.size() > 1
	var change: String = (I18n.t("Change the board, then tap an %s.") if many else I18n.t("Change the board, then tap the %s.")) % Names.OBSERVER
	var text: String = _miss_text(heard)
	return change if text.is_empty() else "%s %s" % [text, change]


## RETRY: writes the miss line on the status line (its short form keeps both
## halves, how it missed and what to do: "2 short. Try again.";
## `announce`: and to screen readers, whose form adds the key that fires on
## the Observer, _with_fire_key()). Calm, never an error.
func _show_miss_line(announce: bool) -> void:
	var line: String = _miss_line(false)
	var short: String = line
	if not _miss_zones.is_empty():
		var entry: Array = _miss_zones[0]
		var tag: String = _drawn_tag(int(entry[0]))
		if tag.is_empty() and session.grid.collectors.size() > 1:
			tag = AttemptAnalysis.one_observer()
		short = PlanLines.miss_short(int(entry[1]), int(entry[2]), tag)
	var spoken: String = _with_fire_key(_miss_line(true))
	_writing_miss = true
	_write_line(PackedStringArray([line, short, short]), spoken)
	_writing_miss = false
	_miss_shown = true
	if announce:
		_announce(spoken)


## RETRY: the note a missed Observer's cell adds to its description ("" on
## any other cell, and once the board has changed).
func _miss_note(pos: Vector2i) -> String:
	if _miss_zones.is_empty() or session == null:
		return ""
	var index: int = session.grid.collector_index_at(pos)
	if index < 0:
		return ""
	for entry: Variant in _miss_zones:
		if int((entry as Array)[0]) == index:
			return _miss_part(entry as Array, false)
	return ""


## RETRY: a load's part (load_level()). A new visit (another level) starts
## the misses at 0; a restart keeps them. A resume state with "miss" puts
## back the visit's misses, the last miss (zones, from plain data, checked),
## the visit's demo on or off and whether the try is untouched. Returns true
## when the miss line was on the status line.
func _restore_miss(resume: Dictionary) -> bool:
	if level == null or _miss_level != level.number:
		_misses = 0
	_miss_level = level.number if level != null else -1
	_miss_zones = []
	_miss_shown = false
	_miss_read_left = 0.0
	_retry_idle = false
	var value: Variant = resume.get("miss")
	if not value is Dictionary or session == null:
		return false
	var miss: Dictionary = value
	var count: Variant = miss.get("count", 0)
	_misses = maxi(0, int(count)) if count is int or count is float else 0
	var zones: Variant = miss.get("zones", [])
	if zones is Array:
		for entry: Variant in zones:
			if not entry is Array or (entry as Array).size() != 3:
				continue
			var clean: Array = []
			for part: Variant in entry:
				if part is int or part is float:
					clean.append(int(part))
			if clean.size() == 3 and clean[0] >= 0 and clean[0] < session.grid.collectors.size():
				_miss_zones.append(clean)
	var follow: Variant = miss.get("follow_on")
	if follow is bool:
		_follow_on = follow
	_retry_idle = miss.get("idle", false) == true
	var left: Variant = miss.get("read_left", 0.0)
	_miss_read_left = clampf(float(left), 0.0, MISS_READ_SEC) if left is float or left is int else 0.0
	return miss.get("line", false) == true


## The params of the result screen for the ended session (tests read them
## here: test_result_tabs_smoke's par line).
func level_complete_params() -> Dictionary:
	return _level_complete_params()


## The params of the result screen for the ended session.
## True on a level whose stars count pieces ("stars_by": "pieces"): the
## score is hidden there, so no wave line, float text or announcement
## carries points.
func _by_pieces() -> bool:
	return level != null and level.stars_by_pieces


func _level_complete_params() -> Dictionary:
	var best: int = session.score
	var saves: SaveScript = _saves()
	if saves != null:
		best = saves.get_best_score(level_number)
	var params: Dictionary = {
		"level_number": level_number,
		"outcome": session.outcome,
		"score": session.score,
		"stars": session.stars,
		"best_score": best,
		"summary": session.get_summary(),
		# The mistakes of this attempt for "What went wrong" (spec 15.11).
		"analysis": AttemptAnalysis.analyse_session(session),
		# Planning and replay time per wave (spec 15.14, WaveClock.summary()).
		"timing": _pacer.summary(),
		# Rewinds of this attempt (spec 15.19); they change no score.
		"rewinds_used": get_rewinds_used(),
		# For "Retry and show my mistakes": the board analyses it again
		# when the language changes (spec 15.22).
		"attempt_record": session.get_attempt_record(),
		# The score is hidden and the stars count pieces (Task 5.3).
		"by_pieces": _by_pieces(),
	}
	# PAR (spec 15.38): only where the chip shows (HudReveal), and
	# on a score level not with fewer pieces than the best (ParCount, BEATEN).
	if HudReveal.shown(&"ParChip", level, _show_all_controls(), false, _won_before()) \
			and (_by_pieces() or not ParCount.beaten(par_used(), par_best())):
		params["par"] = {"used": par_used(), "best": par_best()}
	return params


# ----------------------------------------------------------------------------
# Banner, flash
# ----------------------------------------------------------------------------

## THE WAVE BANNER (`parts`: _wave_parts(), or a combo's words): a plate of
## the stage's ground over the header for `seconds`, with a rim in its own
## colour. Where it stands and how it is written is BannerPlace's; it takes no
## touch, and the player's next touch or action lets it go (_end_banner()).
func _show_banner(parts: PackedStringArray, color: Color, seconds: float) -> void:
	_banner_parts = parts
	ThemePalette.style_label(_banner_label, BANNER_PX, color)
	var plate: ChamferStyleBox = UiStyle.panel_box(&"note")
	plate.border_color = color
	plate.bg_color = UiStyle.color(&"board.bg")
	plate.set_content_margin_all(BANNER_PAD.y)
	plate.content_margin_left = BANNER_PAD.x
	plate.content_margin_right = BANNER_PAD.x
	_banner.add_theme_stylebox_override(&"panel", plate)
	_place_banner()
	_banner_holder.visible = true
	_banner_left = seconds
	_fade_banner()
	_clear_words_under(_banner_holder)


## FLOATING TEXTS: `plate` (the wave's banner, the end plate) says more than
## the last words of the replay, so those that lie under it go.
func _clear_words_under(plate: Control) -> void:
	var to_layer: Transform2D = _particle_layer.get_global_transform().affine_inverse()
	_particle_layer.end_texts(to_layer * plate.get_global_transform() * Rect2(Vector2.ZERO, plate.size))


## The player touched the board or did something: the banner has been read.
## It fades from now on, never cut.
func _end_banner() -> void:
	_banner_left = minf(_banner_left, BANNER_FADE_SECONDS)


## Shows the banner as it is `_banner_left` seconds before its words are gone.
## The words and the rim go first, over a ground that still covers what is
## under it; when BANNER_LETS_GO of them is left the ground follows.
func _fade_banner() -> void:
	var words: float = clampf(_banner_left / BANNER_FADE_SECONDS, 0.0, 1.0)
	_banner_label.modulate.a = words
	var plate: ChamferStyleBox = _banner.get_theme_stylebox(&"panel") as ChamferStyleBox
	if plate != null and plate.border_color.a != words:
		plate.border_color.a = words
	_banner_holder.modulate.a = clampf(1.0 - BANNER_LETS_GO + _banner_left / BANNER_FADE_SECONDS, 0.0, 1.0)


## Writes and places the banner: over the header, never over a cell, inside
## the window, where the player misses the least of what it covers
## (BannerPlace.rooms() and fit(), read from the HUD as it stands now). Its
## text goes from BANNER_PX down before it takes a second line or a worse
## place, and to the smallest text allowed before it covers a button.
func _place_banner() -> void:
	if _banner_holder == null or _hud == null or _banner_parts.is_empty():
		return
	var sizes: Array[int] = []
	var px: int = ThemePalette.font_size(BANNER_PX)
	while px > UiStyle.MIN_TEXT_PX:
		sizes.append(px)
		px -= maxi(1, roundi(px * 0.1))
	sizes.append(UiStyle.MIN_TEXT_PX)
	var face: Font = UiStyle.font(UiStyle.WEIGHT_BOLD)
	var spacing: float = float(_banner_label.get_theme_constant(&"line_spacing"))
	var grid: Rect2 = Rect2(_origin, Vector2(_grid_size) * _cell_size)
	var form: Dictionary = BannerPlace.fit(
		_banner_parts, BannerPlace.rooms(_hud.layout_plan(), _page_window(), grid), _banner_over(),
		sizes, _least_letters(BANNER_GOOD_PX, BANNER_GOOD_LARGE_PX), _banner.get_theme_stylebox(&"panel").get_minimum_size(),
		func(text: String, at: int) -> float: return face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, at).x,
		func(at: int) -> float: return face.get_height(at) + spacing)
	_banner_label.add_theme_font_override(&"font", face)
	_banner_label.add_theme_font_size_override(&"font_size", form[&"px"])
	_banner_label.text = "\n".join(form[&"lines"] as PackedStringArray)
	var rect: Rect2 = form[&"rect"]
	# The plate fills its place, so no line looks out from under it.
	_banner.custom_minimum_size = rect.size
	_banner_holder.position = rect.position
	_banner_holder.size = rect.size
	# The plate grew with the new letters before they were made to fit, and a
	# minimum size that ends where it was sorts nothing.
	_banner_holder.queue_sort()


## The least letters for which a plate keeps the better place: `base` at font
## scale 1.0; at a large one `large` with that scale is enough, since the
## plates write larger than the lines around them and have less room then.
static func _least_letters(base: int, large: int) -> int:
	return mini(ThemePalette.font_size(base), maxi(base, ThemePalette.font_size(large)))


## What lies around the grid as it stands now, in the page's coordinates: the
## HUD's lines and buttons, and the lost crosses of the wave being planned.
func _banner_over() -> Array[BannerPlace.Part]:
	var out: Array[BannerPlace.Part] = []
	var to_page: Transform2D = (_banner_holder.get_parent() as Control).get_global_transform().affine_inverse()
	_add_hud_parts(_hud, to_page, out)
	for cross: Rect2 in lost_marks_now():
		out.append(BannerPlace.Part.new(to_page * _path_layer.get_global_transform() * cross, BANNER_OVER_CROSS))
	return out


## The visible lines and buttons under `node`: a container's are its
## children's (side by side they are one line), anything else is one part.
func _add_hud_parts(node: Node, to_page: Transform2D, out: Array[BannerPlace.Part]) -> void:
	for child: Node in node.get_children():
		var control: Control = child as Control
		if control == null or not control.visible:
			continue
		if control is Container and not BANNER_OVER.has(control.name):
			var inside: Array[BannerPlace.Part] = []
			_add_hud_parts(control, to_page, inside)
			out.append_array(BannerPlace.rows(inside))
		elif control.size.y >= BANNER_THIN and control.size.x > 0.0:
			var weight: float = BannerPlace.BUTTON if control is BaseButton else (0.0 if control.size.x < BANNER_THIN else float(BANNER_OVER.get(control.name, 1.0)))
			out.append(BannerPlace.Part.new(to_page * control.get_global_transform() * Rect2(Vector2.ZERO, control.size), weight))


## What of the board's page is on screen, in the page's coordinates (the
## whole board screen while nothing scrolls).
func _page_window() -> Rect2:
	return Rect2(Vector2(0.0, float(_page_scroll.scroll_vertical) if _page_scroll != null else 0.0), size)


## The cells that hold a piece: sources, collectors and operators.
func _piece_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if session == null:
		return cells
	for source: LevelData.SourceDef in session.grid.sources:
		cells.append(source.pos)
	for collector: LevelData.CollectorDef in session.grid.collectors:
		cells.append(collector.pos)
	for pos: Vector2i in _op_views:
		cells.append(pos)
	return cells


## The end-of-level flash text is a console plate on the board (not centred
## on the window), in the bold face, wrapped to the board's width; on a phone
## to the free column the board stands in, the window's width or what the
## wings leave of it (BannerPlace.plate_width()). The text is FLASH_TEXT_PX
## (with the font scale) and goes down in steps, not below FLASH_TEXT_MIN_PX,
## until its longest word fits the plate's width and its lines fit the window
## ("CHAOS REACHED OVERLORD" is three words). Down to FLASH_TEXT_BAND_PX it
## also goes down for a place that leaves more free (_flash_keep_off(),
## BannerPlace.plate()).
func _place_flash_label() -> void:
	var window: Rect2 = Rect2(Vector2.ZERO, size)
	# The flash is no part of a page that scrolls: the board stands where the
	# scroll has it.
	var shift: Vector2 = -_page_window().position
	var board: Rect2 = Rect2(_origin + shift, Vector2(_grid_size) * _cell_size)
	var plate: StyleBox = _flash_label.get_theme_stylebox(&"normal")
	var pad: Vector2 = plate.get_minimum_size() if plate != null else Vector2.ZERO
	var face: Font = UiStyle.font(UiStyle.WEIGHT_BOLD)
	var room: Vector2 = window.grow(-BannerPlace.PLATE_EDGE).size
	var least: int = _least_letters(FLASH_TEXT_BAND_PX, FLASH_TEXT_BAND_LARGE_PX)
	room.x = BannerPlace.plate_width(_hud.layout_plan(), window, board.get_center().x)
	if UiStyle.form() == UiStyle.FORM_LANDSCAPE:
		# No wider than the board, but wide enough for its longest word.
		room.x = minf(room.x, maxf(board.size.x - 24.0, _flash_plate_size(face, FLASH_TEXT_BAND_PX, pad, 0.0).x))
	var letters: Array[int] = []
	var sizes: Array[Vector2] = []
	var px: int = ThemePalette.font_size(FLASH_TEXT_PX)
	while px > FLASH_TEXT_MIN_PX and (letters.is_empty() or px >= least):
		var plate_size: Vector2 = _flash_plate_size(face, px, pad, room.x)
		if plate_size.x <= room.x and plate_size.y <= room.y:
			letters.append(px)
			sizes.append(plate_size)
		px = maxi(FLASH_TEXT_MIN_PX, px - 4)
	if letters.is_empty():
		letters.append(FLASH_TEXT_MIN_PX)
		sizes.append(_flash_plate_size(face, FLASH_TEXT_MIN_PX, pad, room.x).min(room))
	var place: Dictionary = BannerPlace.plate(sizes, window, board, _flash_keep_off(shift))
	var index: int = place[&"index"]
	var chosen: Vector2 = sizes[index]
	# The height is measured, not left to the Label: an autowrapped Label
	# reports the minimum height of its previous (narrower) width until it is
	# shaped again at the new one, and a size set against that stale minimum
	# sticks (the plate became as tall as the screen). So the size is set once
	# to reshape at the new width, and again once the minimum is fresh.
	_flash_label.add_theme_font_size_override(&"font_size", letters[index])
	_flash_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_flash_label.custom_minimum_size = chosen
	_flash_label.size = chosen
	_flash_label.update_minimum_size()
	_flash_label.size = chosen
	_flash_label.position = place[&"position"]


## The end plate's size with its text at `px`, wrapped to `width` (wider than
## `width` when a single word is), close around its widest line.
func _flash_plate_size(face: Font, px: int, pad: Vector2, width: float) -> Vector2:
	var text: String = _flash_label.text
	var longest: float = 0.0
	for word: String in text.split(" ", false):
		longest = maxf(longest, face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)
	var one_line: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var wide: float = maxf(minf(one_line + pad.x + 8.0, width), longest + pad.x + 8.0)
	var shaped: Vector2 = face.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, wide - pad.x, px)
	wide = minf(wide, shaped.x + pad.x + 8.0)
	# The Label puts the theme's line spacing between its lines.
	var gaps: int = maxi(0, roundi(shaped.y / maxf(1.0, face.get_height(px))) - 1)
	return Vector2(ceilf(wide), ceilf(shaped.y + pad.y) + float(gaps * _flash_label.get_theme_constant(&"line_spacing")))


## What the end plate leaves free, moved by `shift`, from what matters most:
## the Observers that missed (_flash_cells, set when it came up); the help
## sentence, which says how the try ended, and the gauge; the header's other
## lines and the buttons; the Observers that explain nothing. The box of a
## line may be met by BannerPlace.TOUCH: its letters do not fill it.
func _flash_keep_off(shift: Vector2) -> Array:
	var missed: Array[Rect2] = []
	var fed: Array[Rect2] = []
	for collector: LevelData.CollectorDef in session.grid.collectors:
		var cell: Rect2 = Rect2(_origin + shift + Vector2(collector.pos) * _cell_size, Vector2(_cell_size, _cell_size))
		(missed if _flash_cells.has(collector.pos) else fed).append(cell)
	var lines: Array[Rect2] = []
	var plan: Dictionary = _hud.layout_plan()
	for places: Dictionary in [plan.get(&"rects", {}), plan.get(&"wing_parts", {})]:
		for id: StringName in [&"help", &"gauge"]:
			if places.has(id):
				var rect: Rect2 = places[id]
				lines.append(Rect2(rect.position + shift, rect.size).grow(-BannerPlace.TOUCH))
	var others: Array[Rect2] = []
	for part: BannerPlace.Part in _banner_over():
		if part.weight > 0.0:
			others.append(Rect2(part.rect.position + shift, part.rect.size).grow(-BannerPlace.TOUCH))
	return [missed, lines, others, fed]


func _show_flash(text: String, color: Color) -> void:
	_flash_color = color
	_flash_label.text = text
	_flash_label.add_theme_font_override(&"font", UiStyle.font(UiStyle.WEIGHT_BOLD))
	_flash_label.add_theme_color_override(&"font_color", color.lightened(0.55))
	var plate: ChamferStyleBox = UiStyle.panel_box(&"note")
	plate.border_color = color.lightened(0.3)
	plate.content_margin_left = float(UiStyle.SPACE_6)
	plate.content_margin_right = float(UiStyle.SPACE_6)
	plate.content_margin_top = float(UiStyle.SPACE_3)
	plate.content_margin_bottom = float(UiStyle.SPACE_3)
	_flash_label.add_theme_stylebox_override(&"normal", plate)
	_flash_label.accessibility_name = text
	_flash.visible = true
	_flash_cells.clear()
	for entry: Variant in _missed_zones() if session.outcome == GameTypes.OUTCOME_INCOMPLETE else []:
		_flash_cells.append(session.grid.collectors[int((entry as Array)[0])].pos)
	_place_flash_label()
	_clear_words_under(_flash_label)
	# The tint rises from 0 over LIGHT_EASE_MIN and holds (_process).
	_flash_rise = 0.0
	_flash_fall = -1.0
	_flash_label.modulate.a = 1.0
	_flash.color = Color(color.r, color.g, color.b, 0.0)
	_banner_holder.visible = false
	_banner_left = 0.0


## RETRY: the end's tint, its plate ("NOT YET") and the stasis dimming
## start to fall from where they are (a miss went back to planning). They
## fall over StageLight.FALL_SECONDS in every mode, as the tint rose over
## LIGHT_EASE_MIN in every mode: no light is cut (_step_flash_fall()).
func _fade_flash_out() -> void:
	_flash_rise = -1.0
	if not _flash.visible and _grid.modulate == Color.WHITE:
		_flash_fall = -1.0
		return
	_flash_fall = 0.0
	_flash_fall_from = _flash.color.a if _flash.visible else 0.0
	_dim_fall_from = _grid.modulate


## RETRY: one frame of the fall _fade_flash_out() started; at its end the
## tint is hidden and the plate's alpha is back at 1 for the next end.
func _step_flash_fall(delta: float) -> void:
	if _flash_fall < 0.0:
		return
	_flash_fall += maxf(delta, 0.0)
	var left: float = 1.0 - minf(_flash_fall / StageLight.FALL_SECONDS, 1.0)
	_flash.color.a = _flash_fall_from * left
	_flash_label.modulate.a = left
	var dim: Color = _dim_fall_from.lerp(Color.WHITE, 1.0 - left)
	_grid.modulate = dim
	_operator_layer.modulate = dim
	if left <= 0.0:
		_flash_fall = -1.0
		_flash.visible = false
		_flash_label.modulate.a = 1.0


## Tests: the end tint's alpha now (0 when it is hidden).
func flash_alpha() -> float:
	return _flash.color.a if _flash != null and _flash.visible else 0.0


func _process(delta: float) -> void:
	_log_tick(delta)
	if _page_pending and not _page_held():
		_update_page()
	if _pointer_down and not _dragging and not _long_press_done:
		_press_time += delta
		if _press_time >= LONG_PRESS_SECONDS and _pointer_pos.distance_to(_press_pos) <= TAP_SLOP:
			_long_press_done = true
			_long_press(_press_cell)
	_step_hold_line()
	# Redraw while a ring shows or the last drawn frame still had one (a drift
	# past TAP_SLOP, a release or a remove hides it with no other redraw).
	if _ring_drawn or hold_ring_progress() >= 0.0:
		_overlay.queue_redraw()
	_step_cursor_halo(delta)
	if _cursor_speech.step(delta):
		_speak_cursor()
	_step_guide_glow(delta)
	_step_follow(delta)
	_step_upright_line(delta)
	step_observer_halo(delta)
	_look_clock += maxf(delta, 0.0)
	if _notes_wait and _particle_layer.text_sweeps().is_empty():
		_notes_wait = false
		_overlay.queue_redraw()
	_fire_lights()
	if _replaying:
		_process_replay(delta)
	_wave_layer.advance(_look_clock)
	_feed_stage()
	# Dialogs, the tutorial and debug tools change whether a rewind can happen.
	_refresh_rewind()
	# The control drops a key press whose release was lost.
	if _rewind_key_down and not _hud.rewind_control.is_holding() and not Input.is_action_pressed(KeyBindings.REWIND):
		_rewind_key_down = false
	if _preview_dirty and not _replaying:
		_update_preview()
	if _hint_note_due and not _replaying:
		_hint_note_wait -= delta
		if _hint_note_wait <= 0.0:
			_refresh_hint_note(false)
	_feed_observer_cells()
	if _banner_holder.visible:
		_banner_left -= delta
		_fade_banner()
		if _banner_holder.modulate.a <= 0.0:
			_banner_holder.visible = false
	if _flash_rise >= 0.0:
		_flash_rise += maxf(delta, 0.0)
		var rise: float = minf(_flash_rise / UiStyle.LIGHT_EASE_MIN, 1.0)
		_flash.color.a = FLASH_TINT_ALPHA * rise
		if rise >= 1.0:
			_flash_rise = -1.0
	_step_flash_fall(delta)
	if _ending and not _navigated:
		_end_left -= delta
		if _end_left <= 0.0:
			_go_level_complete()


# ----------------------------------------------------------------------------
# Settings
# ----------------------------------------------------------------------------

func _on_setting_changed(key: StringName, _value: Variant) -> void:
	if not _built:
		return
	if key == &"show_all_controls" or key == &"auto_pulse_timer":
		# The HUD's controls only (the timer setting shows or hides the
		# countdown on Pulse): no reload, so the wave and the placed
		# operators stay as they are.
		_refresh_hud()
		return
	theme = UiStyle.theme()
	_hud.apply_theme()
	# The HUD's parts follow the font scale (Hud.layout_plan()).
	_layout()
	ThemePalette.restyle_tree(_dialog)
	_fill_dialog_caps()
	ThemePalette.restyle_tree(_banner_holder)
	_path_layer.queue_redraw()
	if _flash.visible:
		_place_flash_label()
	_particle_layer.static_labels = _reduced()
	_particle_layer.refresh_style()
	# The crystal effects follow reduced motion, high contrast and the
	# colour-blind modes at once.
	_crystal.restyle(ThemePalette.good())
	if _replaying:
		_step_seconds = _compute_step_seconds(_replay_result.steps.size())
		_replan_lights()
	for pos: Vector2i in _cells:
		var cell: GridCell = _cells[pos]
		cell.queue_redraw()
		# Its lights follow the new look (OBSERVER FORECAST: the breath
		# starts or stops, a halo hides); it settles again by itself.
		cell.set_process(true)
	_grid.queue_redraw()
	for pos: Vector2i in _op_views:
		var view: OperatorView = _op_views[pos]
		view.queue_redraw()
	_layout()
	# FOLLOW ME: with motion now still, the animation ends on its marks.
	if _follow_time >= 0.0 and _follow_motion() == LookLevel.FOLLOW_STILL:
		_follow_cut()
	queue_redraw()
	_overlay.queue_redraw()


# ----------------------------------------------------------------------------
# NOTES ON THE BOARD (header; spec 15.11)
# ----------------------------------------------------------------------------

func _on_mistakes_toggled(shown: bool) -> void:
	_ui_pressed()
	TapGuard.answered()
	_show_mistakes = shown
	# Logged first: an action on the board ends a line about the notes.
	_log_add("marks", {"on": shown})
	_after_mistakes_changed()
	_announce(I18n.t("Notes shown.") if shown else I18n.t("Notes hidden."))


func _after_mistakes_changed() -> void:
	if session != null and session.phase == GameSession.PHASE_PLAN:
		# FOLLOW ME waits while the frames show, and starts when they go; also
		# behind a lesson, where the page's own Notes button still works.
		_follow_begin_wave()
	if _can_edit():
		if _notes_on_wave() and not board_ready() and not _try_is_lost():
			_show_notes_line(false)
		else:
			_set_plan_status()
	if _overlay != null:
		_overlay.queue_redraw()
	if _path_layer != null:
		_path_layer.queue_redraw()
	if session != null:
		_update_all_cell_a11y()


## What of the notes is on the status line now (NOTES_LINE_*; &"" = nothing).
func notes_line_shown() -> StringName:
	return _notes_line


## True while the wave being planned has frames on the board (whether or not
## a hint or a ready board hides them for the moment).
func _notes_on_wave() -> bool:
	if not _show_mistakes or _mistakes.is_empty() or session == null or session.is_finished or _replaying or _ending:
		return false
	for marker: Dictionary in _mistakes:
		if int(marker["turn"]) == 0 or int(marker["turn"]) == session.turn_index + 1:
			return true
	return false


## The first wave after the one being planned that has frames (1-based), 0
## when none has.
func _next_notes_wave() -> int:
	var found: int = 0
	for marker: Dictionary in _mistakes:
		var turn: int = marker["turn"]
		if turn > session.turn_index + 1 and (found == 0 or turn < found):
			found = turn
	return found


## THE LINE, when it is due: what the frames of this wave are, once in the
## visit; on a wave without frames (and without the follow-me demo, which
## leads that wave) the wave they start on. What is read aloud of it, or "" when
## there is nothing to say, so the caller writes its own line; also where that
## says more: on a ready board, and in a try that can't be won any more.
func _maybe_notes_line(announce: bool = true) -> String:
	if not mistakes_shown() or not _can_edit() or board_ready() or _try_is_lost():
		return ""
	if _notes_on_wave():
		if _notes_said:
			return ""
		_show_notes_line(announce)
		return _notes_spoken(session.turn_index + 1)
	var ahead: int = _next_notes_wave()
	if _notes_ahead_said or ahead == 0 or follow_active():
		return ""
	_notes_ahead_said = true
	var line: String = I18n.t("Your notes start at wave %d.") % ahead
	_write_notes_line(line, "", "", "", NOTES_LINE_FRAMES)
	if announce:
		_announce(line)
	return line


## Writes what the frames are, with no colour word (the vision modes change
## it): each form says what a finger does. Read aloud it is about the cells.
func _show_notes_line(announce: bool) -> void:
	var spoken: String = _notes_spoken(session.turn_index + 1)
	if _note_cells().size() == 1:
		_write_notes_line(I18n.t("The frame marks a note from your last try. Tap it to read it."),
			I18n.t("The frame marks a note: tap it."), I18n.t("Tap the frame."), spoken, NOTES_LINE_FRAMES)
	else:
		_write_notes_line(I18n.t("The frames mark notes from your last try. Tap one to read it."),
			I18n.t("The frames mark notes: tap one."), I18n.t("Tap a frame."), spoken, NOTES_LINE_FRAMES)
	_notes_said = true
	if announce:
		_announce(spoken)


## "Notes from your last try are on 3 cells. Move there to hear them.", for
## the frames of wave `turn` (1-based); "" when it has none or they are hidden.
func _notes_spoken(turn: int) -> String:
	if not _show_mistakes:
		return ""
	var cells: Dictionary[Vector2i, bool] = {}
	for marker: Dictionary in _mistakes:
		if int(marker["turn"]) == 0 or int(marker["turn"]) == turn:
			for pos: Vector2i in marker["cells"]:
				cells[pos] = true
	if cells.is_empty():
		return ""
	return I18n.tn("A note from your last try is on %d cell. Move there to hear it.", "Notes from your last try are on %d cells. Move there to hear them.", cells.size()) % cells.size()


## A resumed board (Settings, another language, a flip): what was said of the
## notes stays said, whichever line the board comes back with. True when their
## line stood there.
func _resume_notes(resume: Dictionary) -> bool:
	var state: Variant = resume.get("mistakes_line")
	if not state is Dictionary:
		return false
	_notes_said = (state as Dictionary).get("said", false) == true
	_notes_ahead_said = (state as Dictionary).get("ahead", false) == true
	return (state as Dictionary).get("shown", false) == true


## THE LINE stood there before a lesson or a board that opens again took its
## place: it is due once more.
func _notes_line_due() -> void:
	if _notes_on_wave():
		_notes_said = false
	else:
		_notes_ahead_said = false


## Writes `line` about the notes with its shorter forms (`kind`: NOTES_LINE_*).
func _write_notes_line(line: String, short: String, tiny: String, spoken: String, kind: StringName) -> void:
	_status_bare = short
	_status_tiny = tiny
	_writing_notes = true
	_set_status(line, false, spoken)
	_writing_notes = false
	_notes_line = kind
	_notes_line_cell = NO_CELL


## An action on the board, or the cursor leaving the cell, ends the line: the
## plan's own line comes back.
func _dismiss_notes_line() -> void:
	if _notes_line.is_empty():
		return
	_notes_line = &""
	if session != null and not session.is_finished and not _replaying and not _ending:
		_set_plan_status()
	# The upright line waited for this one (UPRIGHT LINE).
	if not _upright_said and UiStyle.form() == UiStyle.FORM_SIDEWAYS:
		_maybe_upright_line.call_deferred()


## A TAP (or a click) on the cell `pos`: the first one on a frame reads its
## note, every other one is _activate_cell(). Under a hint and on a ready
## board no frame shows, so there is nothing to read. The second tap of a
## double tap reads too: nobody has read the line by then.
func _tap_cell(pos: Vector2i) -> void:
	if _can_edit() and not hint_visible and not board_ready() and (_note_unread(pos) or _reads_first(pos)):
		_log_add("press", {"on": _log_on(pos), "cell": ActionLog.cell(pos), "how": "tap"})
		_write_note(pos, true)
		TapGuard.answered()
		return
	_activate_cell(pos)


## `note` with what one more tap on its cell `pos` does; `note` alone where
## it would do nothing.
func _again_words(note: String, pos: Vector2i) -> String:
	var op: OperatorBase = session.get_operator(pos)
	if op != null:
		return (I18n.t("%s Tap again to take it back.") if op.dir == GameTypes.DIR_UP else I18n.t("%s Tap again to turn it.")) % note
	if session.grid.cell_kind(pos) == GameTypes.CellKind.COLLECTOR:
		return I18n.t("%s One more tap sends the wave.") % note
	var type: int = placing_type_at(pos)
	if type >= 0 and _in_stock(type) and session.can_place(type, pos):
		return I18n.t("%s Tap again to place %s.") % [note, signed_written(type)]
	return note


## Whether a tap on the framed cell `pos` reads its note again: while the line
## asks for just that ("Tap one to read it."), and on an Observer whenever its
## note is not on the line now (THE OBSERVER'S FRAME, header).
func _reads_first(pos: Vector2i) -> bool:
	if not _note_cells().has(pos):
		return false
	if _notes_line == NOTES_LINE_FRAMES:
		return true
	return session.grid.cell_kind(pos) == GameTypes.CellKind.COLLECTOR and (_notes_line != NOTES_LINE_CELL or _notes_line_cell != pos)


func _note_unread(pos: Vector2i) -> bool:
	for marker: Dictionary in get_mistake_markers():
		if (marker["cells"] as Array).has(pos) and not bool(marker["read"]):
			return true
	return false


## Writes the notes of the framed cell `pos` and marks them as read.
## `only_read`: a tap or a hold, so it is heard as well, and the line says
## what the next tap does (_again_words()). Where the line is cut, that goes
## before the note does, but on an Observer never: there the next tap sends
## the wave, so the letters get smaller instead.
func _write_note(pos: Vector2i, only_read: bool) -> void:
	var titles: PackedStringArray = PackedStringArray()
	var heard: PackedStringArray = PackedStringArray()
	var brief: String = ""
	for marker: Dictionary in get_mistake_markers():
		if not (marker["cells"] as Array).has(pos):
			continue
		marker["read"] = true
		var title: String = marker["title"]
		if not titles.has(title):
			titles.append(title)
			heard.append(marker["text"])
		if brief.is_empty():
			brief = marker["brief"]
	if titles.is_empty():
		return
	var whole: String = I18n.t("Last try. %s") % " ".join(titles)
	var short: String = titles[0]
	if only_read:
		whole = _again_words(whole, pos)
		short = _again_words(brief, pos)
		if session.grid.cell_kind(pos) == GameTypes.CellKind.COLLECTOR:
			brief = short
	_write_notes_line(whole, short, brief, "", NOTES_LINE_CELL)
	if only_read:
		_notes_line_cell = pos
		# WHICH OBSERVER: it is said with the tag.
		_announce(whole.replace(I18n.t("Last try. %s") % " ".join(titles), " ".join(heard)))


## The keyboard cursor came to `pos`: the line shows the cell's notes, as they
## are heard, and the plan again once the cursor has left them.
func _note_follows_cursor(pos: Vector2i) -> void:
	if not _can_edit():
		return
	if not _mistake_notes(pos).is_empty():
		_write_note(pos, false)
	elif _notes_line == NOTES_LINE_CELL:
		_dismiss_notes_line()


## The notes of the markers on `pos` for the turn being planned, as one
## sentence group ("" when none or hidden).
func _mistake_notes(pos: Vector2i) -> String:
	if _mistakes.is_empty():
		return ""
	var notes: PackedStringArray = PackedStringArray()
	for marker: Dictionary in get_mistake_markers():
		var cells: Array[Vector2i] = marker.get("cells", [] as Array[Vector2i])
		var text: String = marker.get("text", "")
		if cells.has(pos) and not text.is_empty() and not notes.has(text):
			notes.append(text)
	return " ".join(notes)


## The framed cells of the wave being planned.
func _note_cells() -> Dictionary[Vector2i, bool]:
	var found: Dictionary[Vector2i, bool] = {}
	for marker: Dictionary in get_mistake_markers():
		for pos: Vector2i in marker["cells"]:
			if pos.x < _grid_size.x and pos.y < _grid_size.y:
				found[pos] = true
	return found


## What _draw_mistakes() draws now, in the board's coordinates: {&"frames":
## Array[Rect2], &"sides": their lines as pairs of points, &"badges":
## [{&"at", &"radius", &"kind"}]} (NoteMarks). All are empty while a hint
## shows its own frame and once the board is ready: the notes have done their
## work.
func note_marks_now() -> Dictionary:
	var frames: Array[Rect2] = []
	var badges: Array[Dictionary] = []
	var marks: Dictionary = {&"frames": frames, &"sides": PackedVector2Array(), &"badges": badges}
	if _hint_tier != HintPlanner.TIER_NONE or not _notes_on_wave() or board_ready():
		return marks
	var kinds_at: Dictionary[Vector2i, Array] = {}
	for marker: Dictionary in get_mistake_markers():
		for pos: Vector2i in marker["cells"]:
			if pos.x >= _grid_size.x or pos.y >= _grid_size.y:
				continue
			if not kinds_at.has(pos):
				kinds_at[pos] = []
			if not kinds_at[pos].has(marker["kind"]):
				kinds_at[pos].append(marker["kind"])
	var room: Rect2 = _lost_mark_room()
	var ringed: Vector2i = _cursor_ring_cell(_focused_cell())
	var sides: PackedVector2Array = PackedVector2Array()
	for pos: Vector2i in kinds_at:
		var kinds: Array = kinds_at[pos]
		var texts: Array[Rect2] = _texts_around(pos)
		if pos != ringed:
			frames.append(NoteMarks.frame(_cell_rect(pos)))
			sides.append_array(NoteMarks.sides(frames[-1], texts))
		var on_ring: bool = session.grid.cell_kind(pos) == GameTypes.CellKind.COLLECTOR
		var discs: Array[Dictionary] = badges.duplicate()
		for beside: GridCell in _cells_around(pos):
			if beside.kind == GameTypes.CellKind.COLLECTOR and beside.grid_pos != pos:
				discs.append({&"at": _cell_center(beside.grid_pos), &"radius": NoteMarks.ring_reach(_cell_size)})
		var places: Array[Dictionary] = NoteMarks.badges(_cell_rect(pos), kinds.size(), on_ring, room, texts, discs)
		for i: int in places.size():
			places[i][&"kind"] = str(kinds[i])
			badges.append(places[i])
	marks[&"sides"] = sides
	return marks


## The cell `pos` and the up to eight around it.
func _cells_around(pos: Vector2i) -> Array[GridCell]:
	var found: Array[GridCell] = []
	for y: int in range(pos.y - 1, pos.y + 2):
		for x: int in range(pos.x - 1, pos.x + 2):
			var cell: GridCell = _cells.get(Vector2i(x, y))
			if cell != null:
				found.append(cell)
	return found


## The boxes of what the cell `pos` and its neighbours write
## (GridCell.drawn_labels()), in the board's coordinates.
func _texts_around(pos: Vector2i) -> Array[Rect2]:
	var found: Array[Rect2] = []
	for cell: GridCell in _cells_around(pos):
		for text: Dictionary in cell.drawn_labels():
			var box: Rect2 = text[&"rect"]
			found.append(Rect2(_cell_rect(cell.grid_pos).position + box.position, box.size))
	return found


## The red dashed frames and their pictures (note_marks_now()). They stand
## still: no animation at all.
func _draw_mistakes(layer: Control) -> void:
	var marks: Dictionary = note_marks_now()
	var line_color: Color = ThemePalette.danger()
	var backing: Color = Color(UiStyle.color(&"bg.base"), 0.85 if ThemePalette.high_contrast() else 0.6)
	var width: float = 3.0 if ThemePalette.high_contrast() else 2.0
	var dash: float = maxf(4.0, _cell_size * 0.08)
	var sides: PackedVector2Array = marks[&"sides"]
	for i: int in range(0, sides.size(), 2):
		layer.draw_line(sides[i], sides[i + 1], backing, width + 2.0)
		layer.draw_dashed_line(sides[i], sides[i + 1], line_color, width, dash)
	for badge: Dictionary in marks[&"badges"]:
		var at: Vector2 = badge[&"at"]
		var radius: float = badge[&"radius"]
		layer.draw_circle(at, radius, line_color)
		layer.draw_circle(at, radius - 1.5, ThemePalette.panel())
		var side: float = (radius - 1.5) * 1.44
		MistakePictogram.draw_pictogram(layer, badge[&"kind"], Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), ThemePalette.text())


## Puts the markers into navigate params or a resume state, with the attempt
## record they came from and the language of their notes (spec 15.22).
func _add_mistakes_data(into: Dictionary) -> void:
	into["mistakes"] = _mistakes_as_data()
	if not _mistakes_record.is_empty():
		into["mistakes_record"] = _mistakes_record.duplicate(true)
		into["mistakes_language"] = _mistakes_language


## Language (spec 15.22): the markers' notes were written when the result
## screen analysed the attempt. When the board opens in another language and
## has that attempt's record, it analyses the record again, so the notes
## follow the language (the cells and kinds come out the same).
func _retranslate_mistakes() -> void:
	if _mistakes.is_empty() or _mistakes_record.is_empty() or level == null:
		return
	var now: String = String(I18n.language())
	if _mistakes_language == now:
		return
	var markers: Variant = AttemptAnalysis.analyse(level, _mistakes_record).get("markers", [])
	var fresh: Array[Dictionary] = clean_mistakes(markers)
	if not fresh.is_empty():
		for i: int in mini(fresh.size(), _mistakes.size()):
			fresh[i]["read"] = _mistakes[i]["read"]
		_mistakes = fresh
	_mistakes_language = now


func _mistakes_as_data() -> Array:
	var data: Array = []
	for marker: Dictionary in _mistakes:
		var cells: Array = []
		var own: Array[Vector2i] = marker.get("cells", [] as Array[Vector2i])
		for pos: Vector2i in own:
			cells.append([pos.x, pos.y])
		data.append({"turn": marker["turn"], "cells": cells, "kind": marker["kind"], "title": marker["title"],
			"brief": marker["brief"], "text": marker["text"], "read": marker["read"]})
	return data


# ----------------------------------------------------------------------------
# Visual hint (spec 15.17)
# ----------------------------------------------------------------------------

func _build_hint() -> void:
	_hint = HintOverlay.new()
	_overlay.add_child(_hint)
	_hint.light_layer = _path_layer
	# The counts the light keeps off are placed by the cells' own size.
	_grid.sort_children.connect(_tell_hint_board)


## Shows `tier` of _hint_plan (TIER_NONE hides it) and keeps everything that
## depends on it in step: the marks, the pips and the lit way back, the cell
## descriptions, hint_visible, and the status line (THE HINT'S LINE; the
## board's own line when it goes).
func _set_hint_tier(tier: int) -> void:
	_hint_tier = tier
	var showing: bool = tier != HintPlanner.TIER_NONE and _hint != null
	if _hint != null:
		if showing:
			_tell_hint_board()
			_hint.show_plan(_hint_plan, tier, _grid_size)
		else:
			_hint.clear()
	if _hud != null:
		_hud.set_hint_pips(HintPlanner.pips(_hint_opened, tier, HintPlanner.next_tier(_hint_plan, tier)))
		_light_way_back()
	if session != null:
		_update_all_cell_a11y()
	if hint_visible != showing:
		hint_visible = showing
		# The now frame changes with it, and so what the cursor's piece says
		# of the keys (THE KEYS' PIECE).
		_update_cell_a11y(_cursor)
		hint_visibility_changed.emit(showing)
	# FOLLOW ME: a visible hint hides the follow marks. The stream's counts
	# and the lost crosses keep off the marked cells.
	if _overlay != null:
		_overlay.queue_redraw()
	if _path_layer != null:
		_path_layer.queue_redraw()
	if _can_edit():
		if _hud != null:
			_show_pulse_state()
		_set_plan_status()


## THE WAY BACK (Rewind, else Restart) is lit while the line on screen names
## it: while a hint finds no way to win from here (TIER_LOST), while a wave's
## opening line says so after a used hint (`_dead_end_shown`), and while the
## try itself is lost, which the planning line says (PlanLines, LOST). Asked
## with every hint (_set_hint_tier()), with every wave that starts, plays, ends
## or is taken back (_refresh_rewind()), and when the opening line goes.
func _light_way_back() -> void:
	if _hud == null:
		return
	var lost: bool = _hint_tier == HintPlanner.TIER_LOST or _hint_tier == HintPlanner.TIER_NONE and _can_edit() and (_dead_end_shown or _try_is_lost())
	_hud.set_way_back(_way_back() if lost else &"")


## True when the Emitters have too little left for the Observers, whatever
## stands on the board (GameSession.too_little_left()).
func _try_is_lost() -> bool:
	if session == null or session.is_finished:
		return false
	var holds: PackedInt32Array = PackedInt32Array()
	for index: int in level.collectors.size():
		holds.append(session.zone_delivered(index))
	return session.too_little_left(holds, session.turn_index)


## _try_is_lost() for the wave before the one being planned, as a rewind would
## bring it back: with what each Observer held before the last pulse (what it
## holds now less what that pulse brought). False on wave 1.
func _wave_before_is_lost() -> bool:
	if session == null or session.is_finished or session.turn_index < 1 or session.last_result == null:
		return false
	var brought: PackedInt32Array = session.last_result.zone_delivered
	var held: PackedInt32Array = PackedInt32Array()
	for index: int in level.collectors.size():
		held.append(session.zone_delivered(index) - brought[index])
	return session.too_little_left(held, session.turn_index - 1)


## Tells the hint overlay what a plan does not know: the Emitters' and
## Observers' cells; where a move's arrow stands (move_arrow_at()); and the
## lost cross at the end of the hinted stream with the glow it has room for
## (off those cells' texts and off the help sentence, where the hint speaks);
## and where the player's pieces stand. Again whenever the grid is laid out.
func _tell_hint_board() -> void:
	if _hint == null or session == null or _hint_tier == HintPlanner.TIER_NONE:
		return
	var counts: Dictionary[Vector2i, bool] = {}
	var texts: Array[Rect2] = []
	for pos: Vector2i in _cells:
		var piece: GridCell = _cells[pos]
		if piece.kind != GameTypes.CellKind.SOURCE and piece.kind != GameTypes.CellKind.COLLECTOR:
			continue
		counts[pos] = true
		var corner: Vector2 = _cell_rect(pos).position
		for text: Dictionary in piece.drawn_labels():
			var rect: Rect2 = text[&"rect"]
			texts.append(Rect2(corner + rect.position, rect.size))
	if _hud != null and _hud.help_label() != null:
		texts.append(_overlay.get_global_transform().affine_inverse() * _hud.help_label().get_global_rect())
	var cross: Vector2 = _hint_cross()
	var glow: float = 0.0 if cross == Vector2.INF else HintStream.glow_radius(cross, _cell_size * HintStream.GLOW_SHARE, texts)
	var pieces: Dictionary[Vector2i, bool] = {}
	for op: OperatorBase in session.grid.operators_row_major():
		pieces[op.pos] = true
	_hint.set_board(counts, move_arrow_at, cross, glow, pieces)


## The centre of the lost cross that already stands at the end of the
## stream the hint is about (lost_marks_now()); Vector2.INF when that stream
## is not lost or no crosses are drawn. Found by its place, the nearest one
## to where the stream leaves its last cell: two streams can be lost on one
## cell, each with a cross on its own side. A stream that runs out through an
## Emitter has it before that Emitter, seldom behind it (LOST MARKS).
func _hint_cross() -> Vector2:
	if _hint_tier != HintPlanner.TIER_BROAD or not HintPlanner.has_stream(_hint_plan):
		return Vector2.INF
	var path: Dictionary = _hint_plan["path"]
	var end: StringName = StringName(path["end"])
	if end == &"collect" or end == &"":
		return Vector2.INF
	var last: Vector2i = path["end_from"]
	var half: Vector2 = (_cell_center(path["end_cell"]) - _cell_center(last)) * 0.5
	var edges: Array[Vector2] = [_cell_center(last) + half]
	if end == &"exit" and session.grid.cell_kind(last) == GameTypes.CellKind.SOURCE:
		edges.push_front(_cell_center(last) - half)
	for edge: Vector2 in edges:
		var found: Vector2 = Vector2.INF
		for cross: Rect2 in lost_marks_now():
			var at: Vector2 = cross.get_center()
			if at.distance_to(edge) < found.distance_to(edge):
				found = at
		if found.distance_to(edge) <= _cell_size * 1.2:
			return found
	return Vector2.INF


## THE HINT'S LINE: what the shown hint says (HintPlanner.words(): `long`,
## `short`, `tiny`), `own` (true while `long` is the level's own hint) and
## `spoken`, the same with row, column and keys for a screen reader.
func _hint_words() -> Dictionary:
	var names: PackedStringArray = PackedStringArray()
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		names.append(signed_written(op_type))
	var text: String = _level_hint_text() if HintPlanner.text_is_for(level, _hint_plan) else ""
	var types: Array[int] = ParCount.offered_types(level)
	var rewind_first: bool = _way_back() == Hud.WAY_REWIND
	var move: Dictionary = HintOverlay.mark_of(_hint_plan, _hint_tier)
	var words: Dictionary = HintPlanner.words(_hint_plan, _hint_tier, {
		"names": names,
		"text": text,
		"only": types[0] if types.size() == 1 else -1,
		"pulse": not _pulse_hidden() and _hud != null and _hud.pulse_word_shown(),
		"collectors": session.grid.collectors.size() if session != null else 1,
		"rewind": rewind_first,
		"lost": _try_is_lost(),
		"hand": placing_type_at(HintPlanner.framed_cell(_hint_plan, _hint_tier)),
		"arrow": not move.is_empty() and move["from"] != move["pos"] and _says_arrow(move["from"], move["pos"]),
	})
	var spoken: String = HintPlanner.describe(_hint_plan, _hint_tier, rewind_first)
	words["own"] = _hint_tier == HintPlanner.TIER_BROAD and not text.is_empty()
	words["spoken"] = "%s %s" % [text, spoken] if words["own"] else spoken
	return words


## The level's own hint text, in the player's language and with their keys.
func _level_hint_text() -> String:
	return KeyBindings.active().expand(I18n.t_data(level.hint).strip_edges()) if level != null else ""


## The way back from a try that can't be won any more: Hud.WAY_REWIND where
## the level shows Rewind, the stamina is there for a wave back and the wave
## before this one is not lost as well (_wave_before_is_lost()), else
## Hud.WAY_RESTART.
func _way_back() -> StringName:
	if session == null or _stamina == null or not HudReveal.shown(&"RewindControl", level, _show_all_controls()):
		return Hud.WAY_RESTART
	if _wave_before_is_lost():
		return Hud.WAY_RESTART
	return Hud.WAY_REWIND if _stamina.refusal(false, session.turn_index, true) == RewindStamina.REASON_NONE else Hud.WAY_RESTART


## The keyboard cursor goes to the cell the hint's last press names, so
## Enter works there; the focus only when a cell of the board has it.
func _cursor_to_hint() -> void:
	var cell: Vector2i = HintPlanner.framed_cell(_hint_plan, _hint_tier)
	if cell == NO_CELL or not _cells.has(cell):
		return
	_cursor = cell
	_link_tab_order()
	if _focused_cell() != NO_CELL:
		_focus_cursor()
	_overlay.queue_redraw()


## The hint that was on screen when the board was reopened (`given`: "hint" of
## the resume state): the same press of the same hint, since the arrangement
## is the same. Not a use of the hint: not counted, logged or announced; the
## cursor stays where the player has gone since (_restore_cursor()).
## False, and no hint, when `given` holds none that this board has.
func _resume_hint(given: Variant) -> bool:
	if not given is Dictionary or not _can_edit():
		return false
	var tier: Variant = (given as Dictionary).get("tier")
	var opened: Variant = (given as Dictionary).get("opened")
	if not tier is int or not opened is int:
		return false
	var plan: Dictionary = HintPlanner.plan(session)
	if not HintPlanner.has_tier(plan, tier):
		return false
	_hint_plan = plan
	_hint_opened = opened
	_set_hint_tier(tier)
	return true


## The arrangement changed while a hint is shown: plan again and keep the
## tier (a solved arrangement shows SOLVED, a lost level LOST; one that is no
## longer solved or lost goes back to the tier the player had asked for). Not
## counted as a hint use. What it now says goes out with the edit's own
## announcement (_edit_spoken()), else by itself at the end of the frame.
func _recompute_hint() -> void:
	if _hint_tier == HintPlanner.TIER_NONE or session == null:
		return
	if session.is_finished or _replaying or _ending:
		hide_hint()
		return
	var said: String = _hint_words()["spoken"]
	_hint_plan = HintPlanner.plan(session)
	var first: int = HintPlanner.first_tier(_hint_plan)
	if first == HintPlanner.TIER_NONE:
		hide_hint()
		return
	var tier: int = _hint_tier
	if first == HintPlanner.TIER_SOLVED or first == HintPlanner.TIER_LOST:
		tier = first
	elif tier == HintPlanner.TIER_SOLVED or tier == HintPlanner.TIER_LOST:
		tier = maxi(first, mini(_hint_max_tier, HintPlanner.TIER_EXACT))
		if _hint_opened == HintPlanner.TIER_SOLVED or _hint_opened == HintPlanner.TIER_LOST:
			_hint_opened = first
	_set_hint_tier(tier)
	var says: String = _hint_words()["spoken"]
	if says != said:
		_hint_news = says
		_say_hint_news.call_deferred()


## The hint's next step, when no edit's announcement took it along.
func _say_hint_news() -> void:
	var news: String = _hint_news
	_hint_news = ""
	_announce(news)


## The hint sentence for `pos` when the shown hint marks that cell ("").
func _hint_note(pos: Vector2i) -> String:
	if not HintPlanner.marked_cells(_hint_plan, _hint_tier).has(pos):
		return ""
	return HintPlanner.describe(_hint_plan, _hint_tier)


## The level's written hint is part of the Hint button's description while a
## first press of Hint would write it (_hint_note_text()). Asked again in the
## frame after every change of the board, of the wave or of the session
## (_mark_preview_dirty()), and as a pulse begins. `always` false writes it
## only when it is another text.
func _refresh_hint_note(always: bool = true) -> void:
	_hint_note_due = false
	var text: String = _hint_note_text()
	if not always and _hint != null and _hint.accessibility_description == text:
		return
	if _hud != null:
		_hud.set_hint_note(text)
	if _hint != null:
		_hint.accessibility_description = text


## The level's own hint text while the first press of Hint would write it for
## the board as it stands, else "" (also while nothing is planned: Hint does
## nothing then). A wave the text is not about, and one from which the stored
## line wins no more, are answered without a plan, whose search for another
## line is slow.
func _hint_note_text() -> String:
	if level == null or session == null or session.is_finished or _replaying or _ending:
		return ""
	if not HintPlanner.text_is_for(level, {"route": HintPlanner.ROUTE_SOLUTION, "turn": session.turn_index}) or not _follow_line_wins(session.turn_index):
		return ""
	var plan: Dictionary = HintPlanner.plan(session)
	var first: int = HintPlanner.next_tier(plan, HintPlanner.TIER_NONE)
	return _level_hint_text() if first == HintPlanner.TIER_BROAD and HintPlanner.text_is_for(level, plan) else ""


## What the status line says when no way to win is known any more (spec
## 15.39): the way back is `way` (_way_back()); `sure` when the try itself is
## lost (_try_is_lost()), not only the hint's lines (HintPlanner.dead_end()).
static func dead_end_words(way: StringName, sure: bool) -> String:
	return HintPlanner.dead_end(way == Hud.WAY_REWIND, sure)


## The status line when a new turn starts, the player has used a hint in this
## attempt and the board as it stands is not what the hint would pulse with
## ("" otherwise): the hints of a level are not over after the first wave,
## and a pulse hides them. A board that wins as it stands needs no change,
## whatever the hint would play, and neither does one whose pulse still leads
## to a win (_still_leads_to_a_win()). `written`: no key name while key hints are
## hidden (spec 15.23); false for the spoken form.
func _hint_nudge(written: bool = true) -> String:
	if session == null or session.is_finished or session.hints_used <= 0 or session.turn_index <= 0:
		return ""
	if session.would_win(session.preview_pulse()):
		return ""
	var tier: int = HintPlanner.first_tier(HintPlanner.plan(session))
	if tier == HintPlanner.TIER_LOST:
		return dead_end_words(_way_back(), _try_is_lost())
	if tier != HintPlanner.TIER_BROAD and tier != HintPlanner.TIER_CELL:
		return ""
	if _still_leads_to_a_win():
		return ""
	var key: String = KeyBindings.label(KeyBindings.HINT)
	if written:
		key = _shown_key(key)
	var ask: String = I18n.t("Tap the bulb to see where.") if key.is_empty() else I18n.t("Press %s for the hint.") % key
	return I18n.t("The hint has a change.") + " " + ask


## True where this wave can be pulsed as the board stands and the level still
## be won: with the board held to the end, or with the stored line's waves
## after this one. The hint may have a better board for the wave all the same
## (level 35, wave 2: 2 stars this way, 3 with the change).
func _still_leads_to_a_win() -> bool:
	var line: Array = HintPlanner.target_arrangements(level, 0, session.turns_total - 1).slice(session.turn_index)
	if line.is_empty():
		return false
	line[0] = HintPlanner.arrangement_of(session)
	return HintPlanner.line_wins(session, line) or HintPlanner.line_wins(session, [line[0]])


## The shorter form of a nudge on the status line (`text`), where the whole
## one would be cut ("" for any other line).
func _hint_nudge_short(text: String) -> String:
	return I18n.t("The hint has a change.") if text.begins_with(I18n.t("The hint has a change.")) else ""


# ----------------------------------------------------------------------------
# Action log (spec 15.28): the helper block. Nothing above knows `_log`; it
# only calls these.
# ----------------------------------------------------------------------------

var _log: ActionLog = null
## The level `_log` belongs to.
var _log_level: int = 0
## This board handed its log on (Settings, language, flip) or sent it (the
## level ended, or it was left): it adds no "leave" and emits no level_left.
var _log_left: bool = false
## The player agreed to the log's sending for every event in `_log` (see
## ONLY WHAT WAS AGREED TO in the header).
var _log_agreed: bool = false


## The action log of this visit to the level (tests, the debug console). Null
## before the first level is loaded.
func get_action_log() -> ActionLog:
	return _log


# The last input kind seen (touch / mouse / key) is stamped on every event.
func _input(event: InputEvent) -> void:
	if _log == null:
		return
	var kind: String = ActionLog.via_of(event)
	if not kind.is_empty():
		_log.via = kind


# The wave an event belongs to, from 1: the one planned, or during a replay
# the one that was fired.
func _log_wave() -> int:
	return _pacer.clock.wave + 1 if _pacer != null else 0


func _log_add(kind: String, extra: Dictionary = {}) -> void:
	var acted: bool = kind == "pulse" or ActionLog.PLAYER_KINDS.has(kind)
	# The first board action ends the level's cue (spec 15.30). Closing the
	# tutorial is none: the cue comes back with the board then
	# (_on_tutorial_closed()).
	if _cue_shown and acted and kind != "tut_close":
		_dismiss_cue()
	if acted and kind != "tut_close":
		_wave_fresh = false
	if _upright_shown and acted:
		_dismiss_upright_line()
	# A REFUSAL goes with the next action (an action that wrote its own line
	# has ended it already); a refused one brings its own.
	if acted and kind != "refuse" and kind != "rewind_refuse":
		_end_refusal()
	if acted:
		_end_banner()
		if not _stays_on_walk(kind, extra):
			_cursor_walked = false
			_key_emptied = NO_CELL
			# The act wrote its line while the walk still held: from now on
			# the keys may act on the framed piece (THE LINES STAY TRUE).
			_keep_line_true(true)
		# Which keys its description names hangs on this.
		_update_cell_a11y(_cursor)
		_armed_used = kind != "select"
		if not (kind == "remove" and extra.get("how", "") == "cycle"):
			_end_cycle()
	# NOTES ON THE BOARD: closing the tutorial is no action on the board.
	if not _notes_line.is_empty() and (kind == "pulse" or ActionLog.PLAYER_KINDS.has(kind) and kind != "tut_close"):
		_dismiss_notes_line()
	# FOLLOW ME: the first board action ends the animation (never the wait
	# for one that has not started: "tut_close" is a player kind too). A
	# pulse also takes the marks and the ready cue away.
	if acted:
		_follow_cut()
		if kind == "pulse":
			_follow_refresh()
			# The cells' notes go with the marks (nothing else writes the
			# cells again before the replay, or after a level's last wave).
			if _follow_on and session != null:
				_update_all_cell_a11y()
	# RETRY: any event but the game's own bookkeeping is the new try's first.
	if not RETRY_QUIET_KINDS.has(kind):
		_retry_idle = false
	if _log != null:
		_log.add(kind, _log_wave(), extra)


# What the cell holds, as one of ActionLog.ONS.
func _log_on(pos: Vector2i) -> String:
	if session == null or not session.grid.in_bounds(pos):
		return ActionLog.ON_OUTSIDE
	if session.grid.has_operator(pos):
		return ActionLog.ON_OPERATOR
	match session.grid.cell_kind(pos):
		GameTypes.CellKind.WALL:
			return ActionLog.ON_BARRIER
		GameTypes.CellKind.SOURCE:
			return ActionLog.ON_EMITTER
		GameTypes.CellKind.COLLECTOR:
			return ActionLog.ON_OBSERVER
	return ActionLog.ON_EMPTY


# A refused edit: `what` (ActionLog.WHATS) and the rule's code `why` (a code
# that is no ActionLog.WHYS word, &"" too, becomes "other"). With a cell, what
# it holds and where; "outside" without a cell is a drop off the grid.
func _log_refuse(what: String, why: StringName, pos: Vector2i = NO_CELL) -> void:
	var reason: String = String(why)
	if not ActionLog.WHYS.has(reason):
		reason = "other"
	var extra: Dictionary = {"what": what, "why": reason}
	if pos != NO_CELL:
		extra["on"] = _log_on(pos)
		extra["cell"] = ActionLog.cell(pos)
	elif reason == "outside":
		extra["on"] = ActionLog.ON_OUTSIDE
	_log_add("refuse", extra)


# Why _can_edit() is false, as a code.
func _log_edit_block() -> StringName:
	return &"dialog" if _dialog_mode != DIALOG_NONE else &"locked"


# First line of load_level(), while session, level_number and _ending still
# belong to the level shown: another level on this board (the debug console)
# leaves that one.
func _log_level_change(n: int) -> void:
	if _log != null and n != _log_level:
		_log_leave()


# After a level was loaded: finds the log of this visit (see ACTION LOG in the
# header). _stop_everything() has already hidden a hint and closed a tutorial
# through their own hooks.
func _log_begin(resume: Dictionary, resumed: bool) -> void:
	var language: String = String(I18n.language())
	var form: String = "portrait" if UiStyle.portrait_form() else "landscape"
	if not resume.is_empty():
		# A new board that continues a playthrough, also when _restore()
		# could not continue it. A log of another level is not this visit's.
		var number: Variant = resume.get("level_number", level_number)
		var mine: bool = (number is int or number is float) and int(number) == level_number
		_log = ActionLog.restore(resume.get("action_log") if mine else null) as ActionLog
		var agreed: bool = _log_agreed_now()
		if _log.size() == 0 or (agreed and resume.get("action_log_agreed", false) != true):
			# Unreadable, or made before the player agreed to its sending.
			_log = ActionLog.new()
			_log_add("plan")
			_log_agreed = agreed
		else:
			_log_agreed = agreed
			if not _log.language.is_empty() and _log.language != language:
				_log_add("lang", {"code": language})
			if not _log.form.is_empty() and _log.form != form:
				_log_add("flip", {"form": form})
			if not resumed:
				_log_add("plan")
	elif _log != null and _log_level == level_number and not _log_left:
		# The same board, the same level, the visit goes on: a restart.
		_log_add("restart")
		_log_add("plan")
	else:
		_log = ActionLog.new()
		_log_add("plan")
		_log_agreed = _log_agreed_now()
	_log.language = language
	_log.form = form
	_log_level = level_number
	_log_left = false


func _log_rewound(target: int) -> void:
	_log_add("rewind", {"to": target + 1})
	_log_add("plan")


func _log_rewind_refused(reason: StringName) -> void:
	var why: String = String(reason)
	_log_add("rewind_refuse", {"why": why if ActionLog.REWIND_WHYS.has(why) else "other"})


func _log_tick(delta: float) -> void:
	if _log != null:
		_log.advance(delta)


# The interface as it is now, in fixed words (spec 15.28, section 4.2).
func _log_context() -> Dictionary:
	return {
		"lang": String(I18n.language()),
		"form": "portrait" if UiStyle.portrait_form() else "landscape",
		"compact": UiStyle.is_compact(size),
		"font_scale": ThemePalette.font_scale(),
		"touch_only": (KeyHints.shared() as KeyHints).is_touch_only(),
		"reduced_motion": _reduced(),
		"timer": String(_pacer.timer_mode()) if _pacer != null else "standard",
		"tutorial": "opened" if _log != null and _log.tutorial_opened() else "none",
	}


# The log's part of a level_finished / level_left summary. The log is sent
# with it: this visit is over.
func _log_fill(summary: Dictionary) -> void:
	var none: Array[Dictionary] = []
	summary["actions"] = _log.events() if _log != null else none
	summary["actions_overflow"] = _log.overflow() if _log != null else {}
	summary["context"] = _log_context()
	_log_left = true


# RETRY: the log of the new try (the last one went with level_finished):
# "restart", then one "place" per kept piece; the caller's _enter_plan()
# adds "plan". Until the player acts the try is untouched (_retry_idle).
func _log_retry(layout: Array) -> void:
	var via: String = _log.via if _log != null else ""
	_log = ActionLog.new()
	_log.via = via
	_log.language = String(I18n.language())
	_log.form = "portrait" if UiStyle.portrait_form() else "landscape"
	_log_agreed = _log_agreed_now()
	_log_level = level_number
	_log_left = false
	_log_add("restart")
	for entry: Variant in layout:
		if not entry is Dictionary:
			continue
		var data: Dictionary = entry
		var pos: Vector2i = data.get("pos", NO_CELL)
		var dir: Vector2i = data.get("dir", GameTypes.DIR_RIGHT)
		_log_add("place", {"op": GameTypes.op_type_key(int(data.get("type", 0))), "cell": ActionLog.cell(pos), "dir": GameTypes.DIRECTIONS.find(dir)})
	_retry_idle = true


# No side effect: a board whose resume state was read may stay in use.
func _log_save(state: Dictionary) -> void:
	if _log != null:
		state["action_log"] = _log.to_data()
		state["action_log_agreed"] = _log_agreed and _log_agreed_now()


# True while an attempt's log would be sent: Detailed under the current
# terms, after a "Yes" to the age question (PlayTelemetry's rule; spec 15.28
# 4.4). False without a SettingsManager.
func _log_agreed_now() -> bool:
	if not is_inside_tree():
		return false
	var manager: Node = get_tree().root.get_node_or_null(^"SettingsManager")
	if manager == null:
		return false
	var share: Variant = manager.get(&"share_play_data")
	var terms: Variant = manager.get(&"play_data_terms")
	var age: Variant = manager.get(&"play_data_age_ok")
	return share != null and StringName(str(share)) == PlayReport.DETAIL_DETAILED \
		and terms is int and int(terms) >= PlayReport.TERMS_VERSION \
		and age is int and int(age) == SettingsScript.AGE_YES


# This board is given up for a new one, which continues the log.
func _log_hand_over() -> void:
	_log_left = true


# The player leaves an unfinished level for the menu. Emits level_left once,
# and only when the player did something on the level.
func _log_leave() -> void:
	if _log == null or _log_left or session == null or session.is_finished or _ending:
		return
	_log_add("leave", {"to": "menu"})
	# RETRY: the retry's own "restart" and "place" are not the player's.
	var acted: bool = _log.has_player_action() and not _retry_idle
	var events: GameEventsScript = _events()
	if not acted or events == null:
		_log_left = true
		return
	var summary: Dictionary = session.get_summary()
	summary["outcome"] = GameTypes.OUTCOME_INCOMPLETE
	summary["won"] = false
	summary["timing"] = _pacer.summary() if _pacer != null else {}
	summary["rewinds_used"] = get_rewinds_used()
	# The number the try would have had: nothing is saved or counted.
	var saves: SaveScript = _saves()
	summary["attempt_no"] = saves.get_attempts(level_number) + 1 if saves != null else 0
	summary["first_win"] = false
	summary["attempt_record"] = session.get_attempt_record()
	_log_fill(summary)
	events.level_left.emit(summary)


func _log_wire() -> void:
	_tutorial.step_changed.connect(_on_log_tutorial_step)
	_tutorial.closed.connect(_on_log_tutorial_closed)


# After _tutorial.open() succeeded. The player's open() has already emitted
# step_changed for its first step, which _on_log_tutorial_step() ignored: the
# order in the log is always tut_open, tut_step. A tutorial reopened by a
# resume (the restored log says it is open) adds neither. `again` (spec
# 15.30) is true when the player opened it (_tutorial_by_player) or it was
# opened before in this visit; the game's own openings say false.
func _log_tutorial_opened() -> void:
	if _log == null or _log.tutorial_open():
		return
	_log_add("tut_open", {"again": _tutorial_by_player or _log.tutorial_opened()})
	_log_add("tut_step", {"step": _tutorial.step_index()})


func _on_log_tutorial_step(index: int) -> void:
	if _log == null or not _log.tutorial_open() or index == _log.last_tutorial_step():
		return
	_log_add("tut_step", {"step": index})


# `closed` comes after the player marked itself closed (its step_count() is
# 0 by then): the number of steps is that opening's (opened_step_count(), the
# steps of its timer mode), the step reached the log's.
func _on_log_tutorial_closed() -> void:
	if _log == null or not _log.tutorial_open() or level == null:
		return
	_log_add("tut_close", {"skipped": _log.last_tutorial_step() < _tutorial.opened_step_count() - 1})
