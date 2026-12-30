extends "res://tests/test_base.gd"
## The animated tutorial's data and demos (spec 15.10): parsing and
## validation of a level's "tutorial" (src/levels/tutorial_data.gd, through
## LevelData), the demos played by the real simulation
## (src/systems/tutorial_demo.gd), and every shipped level's tutorial: each
## step loads cleanly, each demo plays as written, and what each demo really
## does agrees with the words of its caption. On the stage itself
## (src/ui/tutorial_stage.gd), a demo action that turns an operator does not
## light its pill: only an act on a particle does (Dark Stage). The stage
## shows what an operator does as the board does (spec 15.33, particles plan
## T9): it drives the same ReplayLooks from its own queue clock, starts the
## operators' lights at the landing and leaves a Tide's remains; the old
## effect kinds (merge, shatter, ping, shards) are gone from the spawner.

const TutorialData := preload("res://src/levels/tutorial_data.gd")
const TutorialDemo := preload("res://src/systems/tutorial_demo.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const TutorialStage := preload("res://src/ui/tutorial_stage.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const Names := preload("res://src/systems/names.gd")
const ParCount := preload("res://src/systems/par_count.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const Particle := preload("res://src/particles/particle.gd")

## Levels whose captions are held to 2-7 words here: 1-29 (64-level
## numbering, first world Task 6.1; the 55-level 1-20). Later levels are
## written separately; the parser still warns there above MAX_CAPTION_WORDS.
const SHORT_CAPTION_LEVELS: int = 29


func _path(n: int) -> String:
	return "res://src/levels/data/world_%d/level_%02d.json" % [GameTypes.world_of(n), n]


## A 5x3 demo: red source at [0, 1] going right, red collector at [4, 1].
func _demo(overrides: Dictionary = {}) -> Dictionary:
	var demo: Dictionary = {
		"grid_size": [5, 3],
		"sources": [{"position": [0, 1], "type": "red", "direction": "right"}],
		"collection_zones": [{"position": [4, 1], "accepts": ["red"]}],
	}
	for key: Variant in overrides:
		demo[key] = overrides[key]
	return demo


func _level_with(tutorial: Variant, overrides: Dictionary = {}) -> LevelData:
	var data: Dictionary = level_dict(overrides)
	data["intro"] = "The full sentence."
	data["tutorial"] = tutorial
	return LevelData.from_dict(data)


func _expect_error(tutorial: Variant, fragment: String) -> void:
	var level: LevelData = _level_with(tutorial)
	assert_false(level.is_valid(), "expected an error containing '%s'" % fragment)
	assert_any_contains(level.errors, fragment)


func _expect_warning(tutorial: Variant, fragment: String, overrides: Dictionary = {}) -> void:
	var level: LevelData = _level_with(tutorial, overrides)
	assert_true(level.is_valid(), "a warning must not make the level invalid: %s" % [level.errors])
	assert_any_contains(level.warnings, fragment)


func _run_step(step: Dictionary) -> TutorialDemo:
	var level: LevelData = _level_with([step])
	assert_true(level.is_valid(), "the demo level is valid: %s" % [level.errors])
	if not level.is_valid() or level.tutorial.steps.is_empty():
		return TutorialDemo.new()
	var parsed: TutorialData.Step = level.tutorial.steps[0]
	return TutorialDemo.run(parsed.demo, parsed.cue)


# ----------------------------------------------------------------------------
# Parsing
# ----------------------------------------------------------------------------

func test_no_tutorial_is_an_empty_one() -> void:
	var level: LevelData = make_level()
	assert_not_null(level.tutorial)
	assert_false(level.tutorial.has_steps())


func test_caption_markup_is_split_into_words() -> void:
	var level: LevelData = _level_with([{"caption": "A [adder:Kin] turns them | ([good:collected]),"}])
	assert_true(level.is_valid(), str(level.errors))
	var step: TutorialData.Step = level.tutorial.steps[0]
	assert_eq(step.kind(), TutorialData.KIND_TEXT)
	assert_eq(step.segments, 2)
	assert_eq(step.words.size(), 5)
	assert_eq(step.words[1].kind, &"adder")
	assert_eq(step.words[1].text, "Kin")
	assert_eq(step.words[1].segment, 0)
	var last: TutorialData.Word = step.words[4]
	assert_eq(last.kind, &"good")
	assert_eq(last.pre, "(")
	assert_eq(last.post, "),")
	assert_eq(last.segment, 1)
	assert_eq(step.emphasis_kinds(), [&"adder", &"good"] as Array[StringName])
	assert_eq(step.word_count(), 5)
	# Markup removed, a full stop instead of the trailing comma.
	assert_eq(step.plain_caption(), "A Kin turns them (collected).")


func test_multi_word_emphasis_counts_every_word() -> void:
	var level: LevelData = _level_with([{"caption": "End inside the [good:Equilibrium zone]"}])
	var step: TutorialData.Step = level.tutorial.steps[0]
	assert_eq(step.words.size(), 4)
	assert_eq(step.words[3].text, "Equilibrium zone")
	assert_eq(step.word_count(), 5)


func test_key_token_shows_the_current_binding() -> void:
	var previous: KeyBindings = KeyBindings.active()
	var mine: KeyBindings = KeyBindings.new()
	KeyBindings.set_active(mine)
	var level: LevelData = _level_with([{"caption": "Tap again, or {key:rotate_operator}"}])
	var step: TutorialData.Step = level.tutorial.steps[0]
	var key: TutorialData.Word = step.words[3]
	assert_eq(key.kind, TutorialData.WORD_KEY)
	assert_eq(key.action, KeyBindings.ROTATE)
	assert_eq(key.shown_text(), "R")
	assert_eq(step.plain_caption(), "Tap again, or R.")
	mine.rebind(KeyBindings.ROTATE, KEY_Q)
	assert_eq(key.shown_text(), "Q", "the caption follows a rebinding")
	assert_eq(step.plain_caption(), "Tap again, or Q.")
	mine.clear(KeyBindings.ROTATE)
	assert_eq(key.shown_text(), KeyBindings.NO_KEY_TEXT)
	KeyBindings.set_active(previous)


func test_touch_caption_is_parsed_and_key_free() -> void:
	var level: LevelData = _level_with([{"caption": "Tap again, or {key:rotate_operator}: | it turns",
		"caption_touch": "Tap [adder:again]: | it turns", "cue": "start"}])
	assert_true(level.is_valid(), "valid: %s" % [level.errors])
	var step: TutorialData.Step = level.tutorial.steps[0]
	assert_true(step.has_touch_caption())
	assert_true(step.names_a_key())
	assert_eq(step.caption_touch, "Tap [adder:again]: | it turns")
	var touch: Array[TutorialData.Word] = step.shown_words(true)
	assert_eq(touch.size(), 4)
	for word: TutorialData.Word in touch:
		assert_ne(word.kind, TutorialData.WORD_KEY, "no key in the touch caption")
	assert_eq(touch[3].segment, 1, "the touch caption keeps the bar")
	assert_eq(step.emphasis_kinds(true), [&"adder"] as Array[StringName])
	assert_eq(step.word_count(true), 4)
	assert_true(step.shown_words(false) == step.words, "the key caption otherwise")
	assert_true(step.plain_caption().begins_with("Tap again, or "), "screen readers keep the key")


func test_touch_caption_falls_back_to_the_caption_when_missing() -> void:
	var level: LevelData = _level_with([{"caption": "Just words"}])
	var step: TutorialData.Step = level.tutorial.steps[0]
	assert_false(step.has_touch_caption())
	assert_true(step.shown_words(true) == step.words)


func test_error_touch_caption_names_a_key() -> void:
	_expect_error([{"caption": "Tap, or {key:ui_accept}", "caption_touch": "Tap or {key:ui_accept}"}],
		"tutorial[0].caption_touch: names a key")


func test_error_touch_caption_other_parts() -> void:
	_expect_error([{"caption": "Tap, or {key:ui_accept} | then", "caption_touch": "Tap"}],
		"tutorial[0].caption_touch: has 1 part(s), the caption 2")


func test_error_touch_caption_not_a_string() -> void:
	_expect_error([{"caption": "Tap, or {key:ui_accept}", "caption_touch": 3}], "tutorial[0].caption_touch: must be a non-empty string")


func test_error_touch_caption_bad_markup() -> void:
	_expect_error([{"caption": "Tap, or {key:ui_accept}", "caption_touch": "Tap [nope:x]"}], "tutorial[0].caption_touch: unknown emphasis")


func test_warning_key_caption_without_touch_caption() -> void:
	_expect_warning([{"caption": "Tap, or {key:ui_accept}"}], "tutorial[0].caption: names a key but has no \"caption_touch\"")


func test_every_key_caption_has_a_key_free_touch_caption() -> void:
	var checked: int = 0
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = _path(n)
		if not FileAccess.file_exists(path):
			continue
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not raw is Dictionary or not (raw as Dictionary).get("tutorial") is Array:
			continue
		var list: Array = (raw as Dictionary)["tutorial"]
		for i: int in list.size():
			if not list[i] is Dictionary:
				continue
			var entry: Dictionary = list[i]
			var caption: String = str(entry.get("caption", ""))
			if not caption.contains("{key:") and not caption.contains("{keys:"):
				continue
			checked += 1
			var touch: String = str(entry.get("caption_touch", ""))
			assert_false(touch.strip_edges().is_empty(), "level %d step %d names a key and needs a caption_touch" % [n, i + 1])
			assert_false(touch.contains("{key:") or touch.contains("{keys:"), "level %d step %d: caption_touch names no key" % [n, i + 1])
	# Level 15 (turn) names a key today; 14 says "Tap Pulse or the Observer"
	# since the audit of 2026-12-22.
	assert_true(checked >= 1, "the key caption of level 15 is checked (%d)" % checked)


func test_point_step() -> void:
	var level: LevelData = _level_with([{"caption": "Then [good:Pulse]", "point": "Pulse"}])
	assert_true(level.is_valid(), str(level.errors))
	assert_eq(level.tutorial.steps[0].kind(), TutorialData.KIND_POINT)
	assert_eq(level.tutorial.steps[0].point, &"pulse")


func test_demo_step_becomes_a_valid_miniature_level() -> void:
	var level: LevelData = _level_with([{"caption": "Watch | this", "cue": "collect", "demo": _demo({
		"operators": [{"type": "adder", "pos": [2, 1], "dir": "right"}],
		"turns": [{"actions": [{"op": "rotate", "pos": [2, 1], "dir": "right"}]}, {"actions": []}],
	})}])
	assert_true(level.is_valid(), str(level.errors))
	var step: TutorialData.Step = level.tutorial.steps[0]
	assert_eq(step.kind(), TutorialData.KIND_DEMO)
	assert_eq(step.cue, &"collect")
	assert_eq(step.demo.preplaced, 1)
	assert_eq(step.demo.turns, 2)
	var mini: LevelData = step.demo.level as LevelData
	assert_not_null(mini)
	assert_true(mini.is_valid(), str(mini.errors))
	assert_eq(mini.grid_size, Vector2i(5, 3))
	# One particle every turn when "wave" is left out; stock = what is placed.
	assert_eq(mini.turns, 2)
	assert_eq(mini.solution_actions(0).size(), 2)
	assert_false(mini.tutorial.has_steps(), "a demo never holds a tutorial itself")


func test_steps_with_errors_are_left_out_and_reported_with_their_index() -> void:
	var level: LevelData = _level_with([{"caption": "Fine"}, {"caption": ""}, {"caption": "Also fine"}])
	assert_false(level.is_valid())
	assert_any_contains(level.errors, "tutorial[1].caption: required")
	assert_eq(level.tutorial.steps.size(), 2)
	assert_eq(level.tutorial.steps[1].index, 1)
	assert_eq(level.tutorial.steps[1].source_index, 2)


# ----------------------------------------------------------------------------
# Validation: errors
# ----------------------------------------------------------------------------

func test_error_tutorial_not_an_array() -> void:
	_expect_error({"caption": "x"}, "tutorial: must be an array")


func test_error_step_not_an_object() -> void:
	_expect_error(["just words"], "tutorial[0]: must be an object")


func test_error_two_bars() -> void:
	_expect_error([{"caption": "a | b | c"}], "more than one \"|\"")


func test_error_empty_part() -> void:
	_expect_error([{"caption": "a |"}], "the part after \"|\" is empty")


func test_error_unknown_emphasis() -> void:
	_expect_error([{"caption": "A [purple:thing]"}], "unknown emphasis 'purple'")


func test_error_emphasis_without_colon() -> void:
	_expect_error([{"caption": "A [adder]"}], "needs a kind and a colon")


func test_error_unclosed_bracket() -> void:
	_expect_error([{"caption": "A [adder:Kin"}], "is missing its ']'")


func test_error_unknown_key_action() -> void:
	_expect_error([{"caption": "Press {key:jump}"}], "names no action")


func test_error_demo_and_point() -> void:
	_expect_error([{"caption": "x", "point": "tray", "demo": _demo()}], "has both \"demo\" and \"point\"")


func test_error_unknown_point() -> void:
	_expect_error([{"caption": "x", "point": "minimap"}], "tutorial[0].point: unknown target 'minimap'")


func test_error_unknown_cue() -> void:
	_expect_error([{"caption": "a | b", "cue": "later", "demo": _demo()}], "tutorial[0].cue: unknown cue 'later'")


func test_error_demo_grid_too_big() -> void:
	_expect_error([{"caption": "x", "demo": _demo({"grid_size": [9, 3]})}], "a demo grid is 3x3 to 7x5")


func test_error_demo_without_grid_size() -> void:
	var demo: Dictionary = _demo()
	demo.erase("grid_size")
	_expect_error([{"caption": "x", "demo": demo}], "tutorial[0].demo.grid_size: required")


func test_error_demo_action_outside_grid() -> void:
	_expect_error([{"caption": "x", "demo": _demo({"operators": [{"type": "adder", "pos": [6, 1], "dir": "up"}]})}],
		"[6, 1] is outside the 5x3 demo grid")


func test_error_demo_unknown_operator() -> void:
	_expect_error([{"caption": "x", "demo": _demo({"operators": [{"type": "rotator", "pos": [2, 1], "dir": "up"}]})}],
		"unknown operator 'rotator'")


func test_error_demo_too_many_turns() -> void:
	var turns: Array = [{"actions": []}, {"actions": []}, {"actions": []}, {"actions": []}]
	_expect_error([{"caption": "x", "demo": _demo({"turns": turns})}], "4 turns; a demo has at most 3")


func test_error_demo_no_pulse_with_two_turns() -> void:
	_expect_error([{"caption": "x", "demo": _demo({"pulse": false, "turns": [{"actions": []}, {"actions": []}]})}],
		"false shows one plan only")


func test_error_demo_wave_longer_than_turns() -> void:
	_expect_error([{"caption": "x", "demo": _demo({
		"sources": [{"position": [0, 1], "type": "red", "direction": "right", "wave": [1, 1]}]})}],
		"a wave has 2 entries but the demo has 1 turn")


func test_error_invalid_miniature_level_is_prefixed() -> void:
	# Placing on the source cell: caught by LevelData's own solution rules.
	_expect_error([{"caption": "x", "demo": _demo({"operators": [{"type": "adder", "pos": [0, 1], "dir": "up"}]})}],
		"tutorial[0].demo: ")


# ----------------------------------------------------------------------------
# Validation: warnings
# ----------------------------------------------------------------------------

func test_warning_empty_tutorial() -> void:
	_expect_warning([], "has no steps, the intro text is shown instead")


func test_warning_too_many_steps() -> void:
	var steps: Array = []
	for i: int in TutorialData.MAX_STEPS + 1:
		steps.append({"caption": "Step %d" % i})
	_expect_warning(steps, "keep it to %d or fewer" % TutorialData.MAX_STEPS)


func test_warning_long_caption() -> void:
	_expect_warning([{"caption": "one two three four five six seven eight nine ten"}], "10 words; aim for 2 to 7")


func test_warning_cue_without_bar() -> void:
	_expect_warning([{"caption": "No bar here", "cue": "collect", "demo": _demo()}], "has no effect, the caption has no \"|\"")


func test_warning_unknown_step_key() -> void:
	_expect_warning([{"caption": "x", "colour": "red"}], "tutorial[0]: unknown key 'colour'")


func test_warning_gauge_on_a_level_without_entropy() -> void:
	_expect_warning([{"caption": "The gauge", "point": "gauge"}], "has no entropy gauge", {"entropy": null})


# ----------------------------------------------------------------------------
# TIMER MODES (first world, fix round 1 of Task 6.3): a step's "timer"
# ----------------------------------------------------------------------------

## "timer": "on" / "off" keeps a step to one Auto-pulse timer mode;
## steps_for() is the list a player shows, in order; a step without the key
## is in both; Step.index stays the place in `steps`.
func test_timer_steps_are_filtered_by_mode() -> void:
	var level: LevelData = _level_with([
		{"caption": "Every time", "point": "pulse"},
		{"caption": "A clock | on Pulse", "point": "pulse", "timer": "on"},
		{"caption": "Clock is off", "point": "pulse", "timer": "OFF"},
		{"caption": "Also a clock", "timer": "on"},
	])
	assert_true(level.is_valid(), str(level.errors))
	assert_eq(level.warnings, PackedStringArray(), "known modes, both modes have steps")
	assert_eq(level.tutorial.steps.size(), 4, "every valid step is kept")
	var on: Array[TutorialData.Step] = level.tutorial.steps_for(false)
	var off: Array[TutorialData.Step] = level.tutorial.steps_for(true)
	assert_eq(on.size(), 3, "with a countdown: the plain step and the two on steps")
	assert_eq(off.size(), 2, "at Off: the plain step and the off step")
	assert_eq(on[0].caption, "Every time")
	assert_eq(on[1].caption, "A clock | on Pulse")
	assert_eq(on[2].caption, "Also a clock")
	assert_eq(off[0].caption, "Every time")
	assert_eq(off[1].caption, "Clock is off")
	assert_eq(off[1].timer, TutorialData.TIMER_OFF, "the mode is read case-blind")
	assert_eq(off[1].index, 2, "Step.index stays the place in the whole list")
	assert_eq(level.tutorial.steps[0].timer, &"", "no key: both modes")
	assert_true(level.tutorial.steps[0].shows_at(true) and level.tutorial.steps[0].shows_at(false))
	assert_true(on[1].shows_at(false) and not on[1].shows_at(true))
	# A tutorial with no timer step shows the same steps in both modes.
	var plain: LevelData = _level_with([{"caption": "One"}, {"caption": "Two"}])
	assert_eq(plain.tutorial.steps_for(true).size(), 2)
	assert_eq(plain.tutorial.steps_for(false).size(), 2)


## step_in() clamps a requested or resumed step into the shown list, so a
## step index taken in one mode stays valid in the other.
func test_timer_step_index_is_clamped_into_the_shown_list() -> void:
	assert_eq(TutorialData.step_in(0, 3), 0)
	assert_eq(TutorialData.step_in(2, 3), 2)
	assert_eq(TutorialData.step_in(4, 2), 1, "step 5 of the on list is the last of two at Off")
	assert_eq(TutorialData.step_in(-3, 2), 0)
	assert_eq(TutorialData.step_in(0, 0), -1, "no step to show")


func test_warning_unknown_timer_mode() -> void:
	_expect_warning([{"caption": "x", "timer": "sometimes"}], "tutorial[0].timer: unknown mode 'sometimes' (use on, off); the step always shows")
	_expect_warning([{"caption": "x", "timer": 1}], "tutorial[0].timer: unknown mode '1'")
	var level: LevelData = _level_with([{"caption": "x", "timer": "never"}])
	assert_eq(level.tutorial.steps.size(), 1, "the step is kept")
	assert_eq(level.tutorial.steps_for(true).size(), 1, "and shows in both modes")
	assert_eq(level.tutorial.steps_for(false).size(), 1)


func test_warning_a_timer_mode_with_no_step() -> void:
	_expect_warning([{"caption": "On only", "timer": "on"}], "tutorial: no step shows while the Auto-pulse timer is off")
	_expect_warning([{"caption": "Off only", "timer": "off"}], "tutorial: no step shows while the Auto-pulse timer is on")
	var both: LevelData = _level_with([{"caption": "On", "timer": "on"}, {"caption": "Off", "timer": "off"}])
	assert_eq(both.warnings, PackedStringArray(), "one step for each mode is enough")


# ----------------------------------------------------------------------------
# Demos played by the real simulation
# ----------------------------------------------------------------------------

func test_demo_particle_flies_straight_and_is_collected() -> void:
	var run: TutorialDemo = _run_step({"caption": "Straight | in", "demo": _demo()})
	assert_true(run.is_ok(), str(run.problems))
	assert_eq(run.beats.size(), 1)
	var result: TurnResult = run.beats[0].result
	assert_not_null(result)
	assert_eq(result.collected_count, 1)
	assert_eq(result.lost_count, 0)
	assert_eq(run.cue_kind, TutorialData.CUE_COLLECT, "auto picks the collection when nothing else happens")
	assert_eq(run.cue_beat, 0)
	assert_true(run.cue_step >= 0)
	var picture: TutorialDemo.Frame = run.frame()
	assert_true(picture.pulsed)
	assert_eq(picture.ends.size(), 1)
	assert_eq(picture.ends[0]["kind"], TutorialDemo.END_COLLECT)
	assert_true(run.describe().contains("1 particle collected"), run.describe())


func test_demo_adder_merges_what_arrives_together() -> void:
	var run: TutorialDemo = _run_step({"caption": "Together | they add up", "demo": _demo({
		"sources": [{"position": [0, 0], "type": "red", "direction": "right", "wave": [3]}],
		"collection_zones": [{"position": [3, 2], "accepts": ["red"], "required": 3}],
		"operators": [{"type": "adder", "pos": [3, 0], "dir": "down"}],
	})})
	assert_true(run.is_ok(), str(run.problems))
	var merges: Array[Dictionary] = []
	for event: Dictionary in run.beats[0].result.events_of(&"operate"):
		if event["kind"] == GameTypes.KIND_MERGE:
			merges.append(event)
	assert_eq(merges.size(), 1)
	assert_eq(run.cue_kind, TutorialData.CUE_OPERATE)
	assert_eq(run.beats[0].delivered_after, PackedInt32Array([3]))
	var picture: TutorialDemo.Frame = run.frame()
	assert_eq(picture.labels.size(), 1)
	assert_eq(picture.labels[0]["text"], "merge")
	assert_true(run.describe().contains("merges 3 particles into Amplitude 3"), run.describe())


func test_demo_wrong_colour_is_rejected() -> void:
	var run: TutorialDemo = _run_step({"caption": "Other kinds | are lost", "demo": _demo({
		"sources": [{"position": [0, 1], "type": "blue", "direction": "right"}]})})
	assert_true(run.is_ok(), str(run.problems))
	var lost: Array[Dictionary] = run.beats[0].result.events_of(&"lost")
	assert_eq(lost.size(), 1)
	assert_eq(lost[0]["reason"], GameTypes.LOST_REJECTED)
	assert_eq(run.cue_kind, TutorialData.CUE_LOST)


func test_demo_shown_actions_and_no_pulse() -> void:
	var run: TutorialDemo = _run_step({"caption": "Tap again: | it turns", "cue": "end", "demo": _demo({
		"operators": [{"type": "adder", "pos": [2, 1], "dir": "right"}],
		"turns": [{"actions": [{"op": "rotate", "pos": [2, 1], "dir": "down"}]}],
		"pulse": false,
	})})
	assert_true(run.is_ok(), str(run.problems))
	var beat: TutorialDemo.Beat = run.beats[0]
	assert_null(beat.result, "nothing is fired")
	assert_eq(beat.before.size(), 1, "the operator that was already there")
	assert_eq(beat.actions.size(), 1, "only the rotation is shown being done")
	assert_eq(beat.actions[0]["op"], "rotate")
	assert_eq(beat.actions[0]["dir"], DOWN)
	assert_eq(run.cue_kind, TutorialData.CUE_END)
	assert_eq(run.cue_action, 0)
	assert_false(run.frame().pulsed)
	assert_eq(run.describe(), "The Kin on row 2, column 3 is turned to face down.")


## THE TAP CYCLE: one tap ring per tap of the cycle for every action of the
## tutorials of levels 1-14 (the 55-level 1-5 are 1 and 11-14 since the
## first world's renumbering, Task 6.1; a place is one tap facing right, a
## turn the taps from its facing, a removal the taps until the cell is
## empty).
func test_demo_taps_follow_the_cycle() -> void:
	var checked: int = 0
	for n: int in shipped_levels():
		if n > 14:
			break
		var level: LevelData = LevelData.load_from_file(_path(n))
		assert_true(level.is_valid(), "level %d loads" % n)
		for i: int in level.tutorial.steps.size():
			var step: TutorialData.Step = level.tutorial.steps[i]
			if step.demo == null:
				continue
			var run: TutorialDemo = TutorialDemo.run(step.demo, step.cue)
			assert_true(run.is_ok(), "level %d step %d: %s" % [n, i, str(run.problems)])
			for beat: TutorialDemo.Beat in run.beats:
				for action: Dictionary in beat.actions:
					var dir: Vector2i = action["dir"]
					if action["op"] == "place":
						assert_eq(dir, GameTypes.DIR_RIGHT, "level %d step %d places facing right" % [n, i])
						assert_eq(TutorialStage.tap_count(action), 1, "a place is one tap")
					assert_true(TutorialStage.tap_count(action) >= 1)
					checked += 1
	assert_true(checked > 0, "some action was checked")
	# The cycle itself, on shown actions.
	assert_eq(TutorialDemo._cycle_taps("place", Vector2i.ZERO, GameTypes.DIR_RIGHT), 1)
	assert_eq(TutorialDemo._cycle_taps("place", Vector2i.ZERO, GameTypes.DIR_DOWN), 2)
	assert_eq(TutorialDemo._cycle_taps("rotate", GameTypes.DIR_RIGHT, GameTypes.DIR_LEFT), 2, "a turn of two steps is two rings")
	assert_eq(TutorialDemo._cycle_taps("rotate", GameTypes.DIR_UP, GameTypes.DIR_RIGHT), 2, "through the clear: tap up, tap to place again")
	assert_eq(TutorialDemo._cycle_taps("remove", GameTypes.DIR_RIGHT, GameTypes.DIR_RIGHT), 4)
	assert_eq(TutorialDemo._cycle_taps("remove", GameTypes.DIR_UP, GameTypes.DIR_UP), 1)


## "End near the zone's edge: bonus points" and "This time the hot edge: bonus
## points" stood over the level's own gauge, whose dot was outside the zone
## then (fourth phone round, N14): each shows an end just inside that edge,
## and the word under the gauge says so.
func test_a_step_about_the_zone_s_edge_ends_inside_it() -> void:
	for at: Array in [[42, false], [43, true]]:
		var level: LevelData = LevelData.load_from_file(level_path(at[0]))
		var step: TutorialData.Step = level.tutorial.steps[0]
		assert_not_null(step.demo, "level %d, step 1 plays" % at[0])
		if step.demo == null:
			continue
		var run: TutorialDemo = TutorialDemo.run(step.demo, step.cue)
		var low: float = run.entropy.equilibrium_min
		var high: float = run.entropy.equilibrium_max
		assert_eq([low, high], [level.equilibrium_min, level.equilibrium_max], "level %d: the zone of its own gauge" % at[0])
		var off: float = high - run.chaos_end if at[1] else run.chaos_end - low
		assert_true(off >= 0.0 and off <= GameTypes.NEAR_MISS_MARGIN, "level %d ends at %.0f, zone %.0f to %.0f" % [at[0], run.chaos_end, low, high])
		assert_eq(run.outcome, GameTypes.OUTCOME_WIN, "level %d: the example wins" % at[0])
		assert_true(run.gauge_note().ends_with("inside the zone"), run.gauge_note())


func test_demo_two_pulses() -> void:
	var run: TutorialDemo = _run_step({"caption": "Re-arrange | each pulse", "demo": _demo({
		"turns": [{"actions": [{"op": "place", "type": "adder", "pos": [2, 1], "dir": "down"}]},
			{"actions": [{"op": "rotate", "pos": [2, 1], "dir": "right"}]}],
		"collection_zones": [{"position": [4, 1], "accepts": ["red"]}, {"position": [2, 2], "accepts": ["red"]}],
	})})
	assert_true(run.is_ok(), str(run.problems))
	assert_eq(run.beats.size(), 2)
	assert_eq(run.beats[0].result.collected_count, 1)
	assert_eq(run.beats[1].result.collected_count, 1)
	assert_eq(run.beats[1].delivered_after, PackedInt32Array([1, 1]))
	assert_true(run.describe().begins_with("Pulse 1: "), run.describe())


func test_demo_cue_that_never_happens_is_a_problem() -> void:
	var run: TutorialDemo = _run_step({"caption": "No | combo here", "cue": "combo", "demo": _demo()})
	assert_false(run.is_ok())
	assert_any_contains(run.problems, "cue 'combo' never happens")
	assert_eq(run.cue_kind, TutorialData.CUE_END, "the second part still appears, at the end")


func test_demo_action_that_cannot_be_applied_is_a_problem() -> void:
	# Valid in shape, but there is nothing to rotate on [2, 1].
	var run: TutorialDemo = _run_step({"caption": "x", "demo": _demo({
		"turns": [{"actions": [{"op": "rotate", "pos": [2, 1]}]}]})})
	assert_false(run.is_ok())
	assert_any_contains(run.problems, "turn 0, action 0")


func test_demo_gauge_note() -> void:
	var run: TutorialDemo = _run_step({"caption": "Lost | pushes chaos up", "demo": _demo({
		"sources": [{"position": [0, 1], "type": "red", "direction": "right", "wave": [3]}],
		"collection_zones": [{"position": [2, 0], "accepts": ["red"]}],
		"entropy": entropy_dict(),
	})})
	assert_true(run.is_ok(), str(run.problems))
	assert_true(run.entropy_enabled)
	assert_true(run.chaos_end > 50.0, "lost particles push chaos up (%.1f)" % run.chaos_end)
	assert_true(run.gauge_note().begins_with("Chaos 50 to "), run.gauge_note())
	assert_true(run.describe().contains("Chaos goes from 50 to"), run.describe())
	# The verdict in the thermometer's words; the end that was reached by name.
	run.outcome = GameTypes.OUTCOME_INCOMPLETE
	for shown: Array in [[50.0, "inside the zone"], [run.entropy.equilibrium_max + 1.0, "too hot"], [run.entropy.equilibrium_min - 1.0, "too cold"]]:
		run.chaos_end = shown[0]
		assert_eq(run.gauge_note(), "Chaos 50 to %d: %s" % [roundi(shown[0]), shown[1]])
	run.outcome = GameTypes.OUTCOME_OVERLOAD
	assert_true(run.gauge_note().ends_with(": too hot, " + Names.OVERLORD), run.gauge_note())
	run.outcome = GameTypes.OUTCOME_STASIS
	assert_true(run.gauge_note().ends_with(": too cold, " + Names.BASIS), run.gauge_note())


## A picture says what its words say: a caption that names an end of the
## gauge shows a try that ends there (levels 42 and 43 said "too cold is
## Basis" over a pointer that stood at 28, with Basis at 5).
func test_a_caption_that_ends_the_try_shows_the_end() -> void:
	var checked: int = 0
	for demo: Dictionary in preload("res://tests/unit/test_tutorial_picture.gd").all_demos():
		var words: String = " ".join((demo["step"] as TutorialData.Step).shown_words().map(func(word: TutorialData.Word) -> String: return word.text)).to_lower()
		for pair: Array in [["too hot ends the try", GameTypes.OUTCOME_OVERLOAD], ["too cold ends the try", GameTypes.OUTCOME_STASIS], ["is overlord", GameTypes.OUTCOME_OVERLOAD], ["is basis", GameTypes.OUTCOME_STASIS]]:
			if words.contains(pair[0]):
				checked += 1
				assert_eq((demo["run"] as TutorialDemo).outcome, pair[1], "%s: \"%s\"" % [demo["where"], words])
	assert_true(checked >= 2, "%d captions name an end" % checked)


func test_demo_runs_are_deterministic() -> void:
	var step: Dictionary = {"caption": "Same | every time", "demo": _demo({
		"sources": [{"position": [0, 1], "type": "red", "direction": "right", "density": 6}],
		"operators": [{"type": "divider", "pos": [2, 1], "dir": "right"}],
		"collection_zones": [{"position": [4, 1], "accepts": ["red", "blue"], "required": 6}],
	})}
	var first: TutorialDemo = _run_step(step)
	var second: TutorialDemo = _run_step(step)
	assert_true(first.is_ok(), str(first.problems))
	assert_eq(first.describe(), second.describe())
	assert_eq(first.beats[0].result.all_events().size(), second.beats[0].result.all_events().size())


func test_operate_word() -> void:
	assert_eq(TutorialDemo.operate_word({"kind": GameTypes.KIND_PASS}), "")
	assert_eq(TutorialDemo.operate_word({"kind": GameTypes.KIND_MERGE, "actions": [{"kind": GameTypes.KIND_MERGE, "discarded": 3}]}), "9 at most: 3 lost")
	assert_eq(TutorialDemo.operate_word({"kind": GameTypes.KIND_FRAGMENT, "removed": [], "actions": []}), "", "a Prism that breaks nothing only turns: no word, as for a Kin")
	assert_eq(TutorialDemo.operate_word({"kind": GameTypes.KIND_DUPLICATE, "actions": []}), "copy")


## A combo's line in the picture says what its number does (a fresh reader of
## level 38 read "x2" and could not tell what is doubled).
func test_a_combo_s_line_says_what_is_multiplied() -> void:
	var level: LevelData = LevelData.load_from_file(_path(38))
	var texts: PackedStringArray = PackedStringArray()
	for label: Dictionary in TutorialDemo.run(level.tutorial.steps[0].demo).frame(-1).labels:
		if label["kind"] == &"combo":
			texts.append(label["text"])
	assert_eq(texts, PackedStringArray(["Perfect Loop: points x2"]))


## An Echo copies only a particle of density 1; a bigger one it splits, and
## nothing is added (multiplier.gd). Its word in the picture says which.
func test_an_echo_says_copy_or_split() -> void:
	for density: int in [1, 2, 3, 6, 9] as Array[int]:
		var run: TutorialDemo = _run_step({"caption": "An Echo | at work", "demo": _demo({
			"sources": [{"position": [0, 1], "type": "red", "direction": "right", "density": density}],
			"operators": [{"type": "multiplier", "pos": [2, 1], "dir": "right"}],
			"collection_zones": [{"position": [4, 1], "accepts": ["red"], "required": maxi(2, density)}],
		})})
		assert_true(run.is_ok(), str(run.problems))
		var words: PackedStringArray = PackedStringArray()
		for label: Dictionary in run.frame(0).labels:
			if label["kind"] == GameTypes.KIND_DUPLICATE:
				words.append(label["text"])
		assert_eq(words, PackedStringArray(["copy" if density == 1 else "split"]), "an Echo that gets a %d" % density)


## Fault 141 (level 49): the caption said "split" and the picture "copy". A
## caption's marked word for what an operator does stands in its picture too.
func test_the_picture_uses_the_caption_s_word() -> void:
	var named: int = 0
	for n: int in shipped_levels():
		var level: LevelData = LevelData.load_from_file(level_path(n))
		for step: TutorialData.Step in level.tutorial.steps:
			if step.demo == null:
				continue
			var shown: PackedStringArray = PackedStringArray()
			for label: Dictionary in TutorialDemo.run(step.demo, step.cue).frame(-1).labels:
				shown.append(label["text"])
			for word: TutorialData.Word in step.words:
				var said: String = word.text.to_lower().trim_suffix("s")
				if word.kind != &"" and said in ["merge", "copy", "split", "refine", "collapse", "shatter"]:
					named += 1
					assert_true(shown.has(said), "level %d step %d says '%s', its picture %s" % [n, step.index + 1, word.text, shown])
	assert_true(named >= 4, "%d captions name what a piece does" % named)


# ----------------------------------------------------------------------------
# Every shipped level
# ----------------------------------------------------------------------------

## Disagreements between a demo step's caption and what its demo really does:
## an operator named in the caption is on the stage, a colour named is there,
## a [wall:...] has a wall, [chaos:...] / [order:...] / [gauge:...] have a gauge, a
## [combo:...] really triggers a combo, and a [bad:...] really shows something
## going wrong (a loss, a shatter, density thrown away, a gauge outside its
## zone).
func _caption_mismatches(step: TutorialData.Step, run: TutorialDemo, touch: bool = false) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var op_types: Dictionary[int, bool] = {}
	var colours: Dictionary[int, bool] = {}
	var combos: int = 0
	var bad: bool = run.outcome == GameTypes.OUTCOME_OVERLOAD or run.outcome == GameTypes.OUTCOME_STASIS
	if run.entropy_enabled and not run.in_zone:
		bad = true
	for beat: TutorialDemo.Beat in run.beats:
		for entry: Dictionary in beat.layout + beat.before:
			op_types[int(entry["type"])] = true
		if beat.result == null:
			continue
		for event: Dictionary in beat.result.all_events():
			match event["t"]:
				&"spawn":
					colours[int(event["type"])] = true
				&"operate":
					for snapshot: Dictionary in event["outputs"]:
						colours[int(snapshot["type"])] = true
					if event["kind"] == GameTypes.KIND_SHATTER or TutorialDemo.discarded_density(event) > 0:
						bad = true
					var removed: Array = event.get("removed", [])
					if event["kind"] != GameTypes.KIND_FRAGMENT and not removed.is_empty():
						bad = true
				&"combo":
					combos += 1
				&"lost":
					bad = true
	var mini: LevelData = run.level
	for kind: StringName in step.emphasis_kinds(touch):
		var op_type: int = GameTypes.OP_TYPE_KEYS.find(String(kind))
		var particle_type: int = GameTypes.PARTICLE_TYPE_KEYS.find(String(kind))
		if op_type >= 0 and not op_types.has(op_type):
			out.append("names [%s] but the demo has no such operator" % kind)
		elif particle_type >= 0 and not colours.has(particle_type):
			out.append("names [%s] but no such particle appears" % kind)
		elif kind == &"wall" and mini.walls.is_empty():
			out.append("names [wall] but the demo has no wall")
		elif (kind == &"chaos" or kind == &"order" or kind == &"gauge") and not run.entropy_enabled:
			out.append("names [%s] but the demo has no gauge" % kind)
		elif kind == &"combo" and combos == 0:
			out.append("names [combo] but no combo is triggered")
		elif kind == &"bad" and not bad:
			out.append("names [bad] but nothing goes wrong in the demo")
	return out


func test_every_level_tutorial_loads_plays_and_matches_its_captions() -> void:
	var levels_with_tutorial: int = 0
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var path: String = _path(n)
		if not FileAccess.file_exists(path):
			continue
		var level: LevelData = LevelData.load_from_file(path)
		assert_true(level.is_valid(), "level %d is valid: %s" % [n, level.errors])
		for warning: String in level.warnings:
			assert_false(warning.begins_with("tutorial"), "level %d: %s" % [n, warning])
		if not level.tutorial.has_steps():
			continue
		levels_with_tutorial += 1
		assert_false(level.intro.strip_edges().is_empty(), "level %d keeps its intro sentence for screen readers" % n)
		assert_true(level.tutorial.steps.size() <= TutorialData.MAX_STEPS, "level %d: at most %d steps" % [n, TutorialData.MAX_STEPS])
		for step: TutorialData.Step in level.tutorial.steps:
			var where: String = "level %d step %d (%s)" % [n, step.index + 1, step.plain_caption()]
			var words: int = step.word_count()
			if n <= SHORT_CAPTION_LEVELS:
				assert_true(words >= 2 and words <= 7, "%s: %d words, captions are 2 to 7" % [where, words])
			# The touch caption (spec 15.23) has the same length rule, on
			# point steps too.
			if step.has_touch_caption() and n <= SHORT_CAPTION_LEVELS:
				var touch_words: int = step.word_count(true)
				assert_true(touch_words >= 2 and touch_words <= 7, "%s touch caption: %d words, captions are 2 to 7" % [where, touch_words])
			if step.demo == null:
				continue
			var run: TutorialDemo = TutorialDemo.run(step.demo, step.cue)
			assert_true(run.is_ok(), "%s plays as written: %s" % [where, run.problems])
			assert_false(run.describe().is_empty(), "%s is described for screen readers" % where)
			for problem: String in _caption_mismatches(step, run):
				fail("%s %s" % [where, problem])
			# The touch caption names only what the demo shows, too.
			if step.has_touch_caption():
				for problem: String in _caption_mismatches(step, run, true):
					fail("%s touch caption %s" % [where, problem])
	assert_true(levels_with_tutorial >= SHORT_CAPTION_LEVELS, "levels 1-%d have a tutorial (%d found)" % [SHORT_CAPTION_LEVELS, levels_with_tutorial])


## frame_of() is frame()'s particle part for a turn on its own (the title's
## still picture, entry menu plan 2.4 item 6).
func test_frame_of_draws_a_turn_as_frame_does() -> void:
	var level: LevelData = LevelData.load_from_file(_path(1))
	var compared: int = 0
	for step: TutorialData.Step in level.tutorial.steps:
		if step.demo == null:
			continue
		var run: TutorialDemo = TutorialDemo.run(step.demo, step.cue)
		for index: int in run.beats.size():
			var beat: TutorialDemo.Beat = run.beats[index]
			if beat.result == null:
				continue
			var whole: TutorialDemo.Frame = run.frame(index)
			var alone: TutorialDemo.Frame = TutorialDemo.frame_of(beat.result, run.level.grid_size, beat.layout)
			assert_eq(str(alone.segments), str(whole.segments))
			assert_eq(str(alone.ghosts), str(whole.ghosts))
			assert_eq(str(alone.ends), str(whole.ends))
			assert_eq(str(alone.labels), str(whole.labels))
			assert_eq(str(alone.layout), str(whole.layout))
			assert_true(alone.pulsed)
			compared += 1
	assert_true(compared > 0, "level 1 has a demo that pulses")
	var empty: TutorialDemo.Frame = TutorialDemo.frame_of(null, Vector2i(5, 3))
	assert_false(empty.pulsed)
	assert_true(empty.ghosts.is_empty())


func test_mismatch_check_catches_a_wrong_caption() -> void:
	# The consistency check above must be able to fail.
	var level: LevelData = _level_with([{"caption": "The [subtractor:Tide] | [bad:shatters] it", "demo": _demo()}])
	var step: TutorialData.Step = level.tutorial.steps[0]
	var problems: PackedStringArray = _caption_mismatches(step, TutorialDemo.run(step.demo, step.cue))
	assert_any_contains(problems, "no such operator")
	assert_any_contains(problems, "nothing goes wrong")


func test_turning_an_operator_in_a_demo_does_not_light_it() -> void:
	var stage: TutorialStage = TutorialStage.new()
	tree.root.add_child(stage)
	if stage._ops_root == null:
		stage._ready()  # the unit runner has no frames, so _ready may not have run
	var cell: Vector2i = Vector2i(2, 1)
	var before: Array[Dictionary] = [{"type": ADDER, "pos": cell, "dir": RIGHT}]
	stage._sync_views(before, cell)
	var view: Variant = stage._views.get(cell)
	assert_not_null(view, "the placed operator has a view")
	if view != null:
		view._process(1.0)
		var after: Array[Dictionary] = [{"type": ADDER, "pos": cell, "dir": DOWN}]
		stage._sync_views(after, cell)
		assert_eq(view.dir, DOWN, "the view turned")
		view._process(0.3)
		assert_eq(view.light_level(), 0.0, "a turn is not an act: the pill stays dark")
		view.light_up()
		view._process(0.3)
		assert_true(view.light_level() > 0.0, "a real act still lights it")
	tree.root.remove_child(stage)
	stage.free()


## The waiting step (spec 15.29 section 7): the lowest level with a waiting
## Observer (57, the old 19) teaches it with one 3-turn demo of 2 Observers, one of them
## waiting and served late, so its mark appears and then shrinks. The run
## keeps the marks per beat, screen readers hear both changes, and the
## stage draws the mark after the wave's replay and takes it away again.
## The first waiting picture of level 57: passed by on both waves that
## count, the waiting Observer asks for one more each time.
func _check_skipped_grows(step: TutorialData.Step) -> void:
	var index: int = -1
	for collector: LevelData.CollectorDef in step.demo.level.collectors:
		if collector.waiting:
			index = collector.index
	var run: TutorialDemo = TutorialDemo.run(step.demo, step.cue)
	assert_true(run.is_ok(), str(run.problems))
	var marks: Array[int] = []
	for beat: TutorialDemo.Beat in run.beats:
		marks.append(int(beat.waiting_after[index]))
	assert_eq(marks, [1, 2, 2] as Array[int], "skipped twice: one more each time; the last wave changes nothing")


func test_waiting_step_shows_a_mark_that_shrinks() -> void:
	var lowest: int = 0
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		if FileAccess.file_exists(_path(n)) and LevelData.load_from_file(_path(n)).has_waiting():
			lowest = n
			break
	assert_eq(lowest, 57, "the lowest level with a waiting Observer")
	var level: LevelData = LevelData.load_from_file(_path(57))
	var found: Array[TutorialData.Step] = []
	for step: TutorialData.Step in level.tutorial.steps:
		if step.demo != null and step.demo.level != null and step.demo.level.has_waiting():
			found.append(step)
	# Two pictures (audit 2026-12-22, H): skipped it asks for more, fed for less.
	assert_eq(found.size(), 2, "level 57 has two waiting steps")
	if found.size() != 2:
		return
	_check_skipped_grows(found[0])
	var step: TutorialData.Step = found[1]
	var mini: LevelData = step.demo.level
	assert_eq(mini.collectors.size(), 2, "two Observers")
	assert_eq(mini.turns, 3, "three turns")
	var waiting_index: int = -1
	for collector: LevelData.CollectorDef in mini.collectors:
		if collector.waiting:
			waiting_index = collector.index
	var run: TutorialDemo = TutorialDemo.run(step.demo, step.cue)
	assert_true(run.is_ok(), str(run.problems))
	assert_eq(run.beats.size(), 3)
	if run.beats.size() != 3 or waiting_index < 0:
		return
	assert_eq(run.beats[0].waiting_before[waiting_index], 0, "no mark at the start")
	assert_eq(run.beats[0].waiting_after[waiting_index], 1, "passed by on wave 1: one mark")
	assert_eq(run.beats[1].waiting_after[waiting_index], 0, "reached on wave 2: the mark goes")
	assert_eq(run.beats[2].waiting_after[waiting_index], 0, "the last wave changes nothing")
	assert_eq(run.frame(0).waiting[waiting_index], 1, "the still picture of wave 1 shows the mark")
	# The settled still picture (reduced motion, a skip) keeps the lesson:
	# the trail shows the mark that came and went.
	var trail: Dictionary[int, PackedInt32Array] = run.frame(-1).waiting_trail
	assert_true(trail.has(waiting_index), "the last still picture has the waiting Observer's trail")
	if trail.has(waiting_index):
		assert_eq(Array(trail[waiting_index]), [0, 1, 0], "no mark -> one mark -> no mark")
	assert_eq(trail.size(), 1, "only the waiting Observer has a trail")
	assert_false(run.frame(0).waiting_trail.is_empty(), "wave 1's still picture has a trail too")
	var tag: String = Names.observer_tag(waiting_index)
	var told: String = run.describe()
	assert_true(told.contains("%s waits for you" % tag), told)
	assert_true(told.contains("You came back to %s" % tag), told)
	assert_eq(run.outcome, GameTypes.OUTCOME_WIN, "the demo ends well")
	# The stage: the mark appears after wave 1's replay and goes after wave 2's.
	var stage: TutorialStage = TutorialStage.new()
	tree.root.add_child(stage)
	if stage._ops_root == null:
		stage._ready()
	stage.show_run(run, false)
	var cell: Variant = stage._cells.get(mini.collectors[waiting_index].pos)
	assert_not_null(cell, "the waiting Observer has a cell")
	if cell != null:
		assert_eq(cell.waiting_marks(), 0, "the settled picture: no mark after the last wave")
		assert_true(stage._frame != null and stage._frame.waiting_trail.has(waiting_index),
			"the static picture draws the trail of marks")
		stage._enter({"k": &"marks", "beat": 0, "s": 0.0})
		assert_eq(cell.waiting_marks(), 1, "after wave 1 the stage draws one mark")
		assert_eq(cell.need, mini.collectors[waiting_index].required + 1, "and the need is one more")
		stage._enter({"k": &"marks", "beat": 1, "s": 0.0})
		assert_eq(cell.waiting_marks(), 0, "after wave 2 it is gone")
	tree.root.remove_child(stage)
	stage.free()


# ----------------------------------------------------------------------------
# The stage shows what operators do (spec 15.33, particles plan T9)
# ----------------------------------------------------------------------------

## Plays `run` on a stage frame by frame (1/60 s) and returns what was seen:
##   kinds        every effect kind that played {kind: true}
##   changed      a particle's look was not neutral at some frame
##   counted      a digit other than the real one was shown at some frame
##   over         a shown digit was above the particle's real density
##   signs        a sign was drawn over a bead at some frame
##   remains      the most remains alive at once
##   crossed      a look was not neutral in a later queue entry than the one
##                it began in (the window crosses from step to step)
##   end_neutral  every particle was neutral on the last frame with particles
##   frames       frames played; `finished` whether the stage said so
func _watch_stage(run: TutorialDemo) -> Dictionary:
	var seen: Dictionary = {
		"kinds": {}, "changed": false, "counted": false, "over": false, "signs": false,
		"remains": 0, "crossed": false, "end_neutral": true, "frames": 0, "finished": false,
	}
	var stage: TutorialStage = TutorialStage.new()
	tree.root.add_child(stage)
	if stage._ops_root == null:
		stage._ready()
	stage.size = Vector2(640.0, 360.0)
	stage.finished.connect(func() -> void: seen["finished"] = true)
	stage.show_run(run, true, 0.05)
	var spawner: ParticleSpawner = stage._particles
	var began_in: Dictionary[int, int] = {}
	var entries: int = 0
	var last_entry: Dictionary = {}
	while stage.is_playing() and int(seen["frames"]) < 6000:
		stage._process(1.0 / 60.0)
		spawner._process(1.0 / 60.0)
		seen["frames"] = int(seen["frames"]) + 1
		if not is_same(stage._entry, last_entry):
			last_entry = stage._entry
			entries += 1
		for effect: Dictionary in spawner._effects:
			(seen["kinds"] as Dictionary)[effect["kind"]] = true
		if not spawner.signs().is_empty():
			seen["signs"] = true
		seen["remains"] = maxi(int(seen["remains"]), spawner.remains_count())
		var all: Array[Particle] = spawner.all_particles()
		if not all.is_empty():
			seen["end_neutral"] = true
		for particle: Particle in all:
			if particle.look_is_neutral():
				began_in.erase(particle.particle_id)
				continue
			seen["changed"] = true
			seen["end_neutral"] = false
			if not began_in.has(particle.particle_id):
				began_in[particle.particle_id] = entries
			elif began_in[particle.particle_id] != entries:
				seen["crossed"] = true
			if particle.shown_density >= 0 and particle.shown_density != particle.density:
				seen["counted"] = true
			if particle.shown_density > particle.density:
				seen["over"] = true
	tree.root.remove_child(stage)
	stage.free()
	return seen


func test_stage_shows_a_merge_on_the_bead_and_lights_the_operator() -> void:
	var run: TutorialDemo = _run_step({"caption": "Together | they add up", "demo": _demo({
		"sources": [{"position": [0, 0], "type": "red", "direction": "right", "wave": [3]}],
		"collection_zones": [{"position": [3, 2], "accepts": ["red"], "required": 3}],
		"operators": [{"type": "adder", "pos": [3, 0], "dir": "down"}],
	})})
	assert_true(run.is_ok(), str(run.problems))
	var seen: Dictionary = _watch_stage(run)
	assert_true(seen["finished"], "the animation ends (%d frames)" % seen["frames"])
	var kinds: Dictionary = seen["kinds"]
	assert_true(kinds.has(ParticleSpawner.EFFECT_GATHER), "the operator's own light plays: %s" % [kinds.keys()])
	for old: StringName in [&"merge", &"shatter", &"ping", &"shards"]:
		assert_false(kinds.has(old), "the old effect '%s' is not played" % old)
	assert_true(seen["changed"], "the bead shows the change")
	assert_true(seen["counted"], "the digit counts through the partial sums")
	assert_false(seen["over"], "a shown digit is never above the real density")
	assert_true(seen["signs"], "the operator's sign is drawn over the bead in its glass")
	assert_true(seen["crossed"], "the window crosses from one step entry into the next")
	assert_true(seen["end_neutral"], "every look is neutral again before the picture settles")


func test_stage_leaves_what_a_shatter_leaves_behind() -> void:
	var run: TutorialDemo = _run_step({"caption": "The [subtractor:Tide] | takes it", "demo": _demo({
		"operators": [{"type": "subtractor", "pos": [2, 1], "dir": "right"}],
		"collection_zones": [{"position": [4, 1], "accepts": ["red"], "required": 1}],
	})})
	var shatters: int = 0
	for event: Dictionary in run.beats[0].result.events_of(&"operate"):
		if event["kind"] == GameTypes.KIND_SHATTER:
			shatters += 1
	assert_eq(shatters, 1, "the demo shatters one particle: %s" % [run.problems])
	var seen: Dictionary = _watch_stage(run)
	var kinds: Dictionary = seen["kinds"]
	assert_true(seen["finished"], "the animation ends")
	assert_true(kinds.has(ParticleSpawner.EFFECT_SHED), "the operator's own light plays: %s" % [kinds.keys()])
	assert_eq(seen["remains"], 1, "one ghost is left behind")
	assert_true(seen["changed"], "the bead goes into the glass before it is gone")


## Risk "three replay copies": everything new is in ReplayLooks, and the
## board and the stage make the same calls (the stage through its replay
## loop, src/particles/log_replay.gd, entry-menu plan T4a). The old
## operator effects are gone.
func test_stage_and_board_drive_the_same_looks() -> void:
	var stage_source: String = FileAccess.get_file_as_string("res://src/ui/tutorial_stage.gd")
	var loop_source: String = FileAccess.get_file_as_string("res://src/particles/log_replay.gd")
	var board_source: String = FileAccess.get_file_as_string("res://src/main/game_board.gd")
	assert_true(stage_source.contains("LogReplay.new("), "the stage replays through LogReplay")
	for call: String in ["_looks.begin(", "_looks.start_step(", "_looks.land_step(", "_looks.frame(", "_looks.finish(", "_looks.light_up("]:
		assert_true(loop_source.contains(call), "the stage's loop calls %s" % call)
		assert_true(board_source.contains(call), "the board calls %s" % call)
	var constants: Dictionary = (ParticleSpawner as Script).get_script_constant_map()
	for old: String in ["EFFECT_MERGE", "EFFECT_SHATTER", "EFFECT_PING", "EFFECT_SHARDS"]:
		assert_false(constants.has(old), "the spawner has no %s any more" % old)
		assert_false(stage_source.contains(old), "the stage does not name %s" % old)
	assert_true(constants.has("EFFECT_RING"), "the combo's ring stays")


## Spec 15.39 (Part F): a demo that ends in Overlord or Basis tells screen
## readers that the level ends, never that it is lost. Every shipped step
## that ends a miniature level is checked (level 57, the old 19, has both endings).
func test_demo_endings_say_the_level_ends() -> void:
	var endings: Dictionary = {}
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		if not FileAccess.file_exists(_path(n)):
			continue
		var level: LevelData = LevelData.load_from_file(_path(n))
		for step: TutorialData.Step in level.tutorial.steps:
			if step.demo == null:
				continue
			var run: TutorialDemo = TutorialDemo.run(step.demo, step.cue)
			if run.outcome != GameTypes.OUTCOME_OVERLOAD and run.outcome != GameTypes.OUTCOME_STASIS:
				continue
			endings[run.outcome] = true
			var told: String = run.describe().to_lower()
			assert_false(told.contains("is lost"), "level %d: %s" % [n, told])
			assert_true(told.contains("and the level ends."), "level %d: %s" % [n, told])
	assert_true(endings.has(GameTypes.OUTCOME_OVERLOAD), "a shipped demo ends in Overlord")
	assert_true(endings.has(GameTypes.OUTCOME_STASIS), "a shipped demo ends in Basis")


## Level 10's lesson shows one Kin beating two on a small board, but the level
## itself cannot be won with one: its caption must not name a number under the
## level's best.
func test_level_10_s_lesson_promises_no_win_with_one_kin() -> void:
	var level: LevelData = LevelData.load_from_file(_path(10))
	assert_eq(ParCount.of_solution(level), 2, "the best is two Kin")
	assert_eq(level.tutorial.steps[1].caption, "Fewer [adder:Kin] | is [good:better]")
