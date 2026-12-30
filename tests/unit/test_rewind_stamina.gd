extends "res://tests/test_base.gd"
## RewindStamina (src/systems/rewind_stamina.gd, spec 15.19): costs, caps,
## refusals, the furthest-wave recovery rule (and that it cannot be farmed:
## not by rewinding, not by restarting, not by hopping between levels; the
## mark is kept per level for the whole launch), the wave-2 price of "to wave
## 1", attempts, and the texts. Also the two neighbours that carry a rewind
## through the pure code: WaveClock.rewind_to() and the "rewind" entries of
## the key bindings, the sound table and the vibration plan.

const RewindStamina := preload("res://src/systems/rewind_stamina.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const HapticsPlan := preload("res://src/systems/haptics_plan.gd")
const AudioSynth := preload("res://src/systems/audio_synth.gd")
const DebugCommands := preload("res://src/debug/debug_commands.gd")


## A stand-in for the board: all the debug command needs is get_stamina().
class StaminaHolder:
	extends Node
	var held: RewindStamina = RewindStamina.new()

	func get_stamina() -> RewindStamina:
		return held


func test_starts_full() -> void:
	var stamina: RewindStamina = RewindStamina.new()
	assert_eq(stamina.stamina, 3)
	assert_eq(RewindStamina.MAX_STAMINA, 3)
	assert_eq(stamina.furthest, 0)
	assert_eq(stamina.rewinds_used, 0)
	assert_eq(stamina.count_text(), "3 of 3")
	assert_eq(stamina.spoken(), "Stamina 3 of 3.")


func test_costs() -> void:
	assert_eq(RewindStamina.cost(false), 1, "one wave back costs 1")
	assert_eq(RewindStamina.cost(true), 2, "back to wave 1 costs 2")
	var stamina: RewindStamina = RewindStamina.new()
	assert_true(stamina.spend(false))
	assert_eq(stamina.stamina, 2)
	assert_true(stamina.spend(true))
	assert_eq(stamina.stamina, 0)
	assert_eq(stamina.rewinds_used, 2, "both kinds count as one rewind")
	assert_false(stamina.spend(false), "nothing left")
	assert_false(stamina.spend(true))
	assert_eq(stamina.stamina, 0, "a refused spend changes nothing")
	assert_eq(stamina.rewinds_used, 2)


func test_on_wave_two_wave_one_is_one_wave_back() -> void:
	# Planning wave 2 (index 1): the tap, the hold and To wave 1 all land on
	# wave 1, so they all cost 1.
	assert_eq(RewindStamina.cost(true, 1), RewindStamina.COST_ONE, "to wave 1 from wave 2 costs what a tap costs")
	assert_eq(RewindStamina.cost(false, 1), RewindStamina.COST_ONE)
	assert_eq(RewindStamina.cost(true, 2), RewindStamina.COST_FIRST, "from wave 3 on it costs 2")
	assert_eq(RewindStamina.cost(true, 4), RewindStamina.COST_FIRST)
	var stamina: RewindStamina = RewindStamina.new()
	stamina.set_stamina(1)
	assert_eq(stamina.refusal(true, 1, true), RewindStamina.REASON_NONE, "1 stamina pays for wave 1 from wave 2")
	assert_eq(stamina.refusal(true, 2, true), RewindStamina.REASON_NO_STAMINA, "not from wave 3")
	assert_true(stamina.describe(true, 1, true).contains("Costs 1 stamina here, the same as one wave back, 1 of 3 left."), stamina.describe(true, 1, true))
	assert_false(stamina.describe(true, 1, true).begins_with("Not enough"), "and the button is not described as refused")
	assert_true(stamina.describe(false, 1, true).contains("does the same here and also costs 1"), stamina.describe(false, 1, true))
	assert_true(stamina.spend(true, 1), "the spend agrees")
	assert_eq(stamina.stamina, 0)
	assert_eq(stamina.rewinds_used, 1)
	# With nothing left the refusal names the price that applies.
	var text: String = stamina.refusal_text(RewindStamina.REASON_NO_STAMINA, true, 1)
	assert_true(text.begins_with("Not enough stamina: a rewind costs 1, 0 of 3 left."), text)
	assert_false(stamina.spend(true, 1))


func test_spend_first_needs_two() -> void:
	var stamina: RewindStamina = RewindStamina.new()
	stamina.set_stamina(1)
	assert_false(stamina.spend(true), "1 does not pay for wave 1")
	assert_eq(stamina.stamina, 1)
	assert_true(stamina.spend(false))
	assert_eq(stamina.stamina, 0)


func test_refusals() -> void:
	var stamina: RewindStamina = RewindStamina.new()
	assert_eq(stamina.refusal(false, 2, false), RewindStamina.REASON_NOT_PLANNING, "replay or end")
	assert_eq(stamina.refusal(true, 2, false), RewindStamina.REASON_NOT_PLANNING)
	assert_eq(stamina.refusal(false, 0, true), RewindStamina.REASON_FIRST_WAVE, "wave 1")
	assert_eq(stamina.refusal(true, 0, true), RewindStamina.REASON_FIRST_WAVE)
	assert_eq(stamina.refusal(false, 1, true), RewindStamina.REASON_NONE)
	assert_eq(stamina.refusal(true, 1, true), RewindStamina.REASON_NONE)
	assert_true(stamina.can_rewind(false, 1, true))
	stamina.set_stamina(1)
	assert_eq(stamina.refusal(false, 3, true), RewindStamina.REASON_NONE)
	assert_eq(stamina.refusal(true, 3, true), RewindStamina.REASON_NO_STAMINA, "wave 1 costs 2")
	stamina.set_stamina(0)
	assert_eq(stamina.refusal(false, 3, true), RewindStamina.REASON_NO_STAMINA)
	assert_false(stamina.can_rewind(false, 3, true))
	# Not planning wins over everything, the first wave over the stamina.
	assert_eq(stamina.refusal(false, 0, false), RewindStamina.REASON_NOT_PLANNING)
	assert_eq(stamina.refusal(false, 0, true), RewindStamina.REASON_FIRST_WAVE)


func test_set_stamina_is_clamped() -> void:
	var stamina: RewindStamina = RewindStamina.new()
	stamina.set_stamina(9)
	assert_eq(stamina.stamina, 3)
	stamina.set_stamina(-4)
	assert_eq(stamina.stamina, 0)


func test_recovery_only_for_a_wave_further_than_before() -> void:
	var stamina: RewindStamina = RewindStamina.new()
	stamina.begin_attempt(7)
	stamina.set_stamina(0)
	assert_true(stamina.note_wave_resolved(1), "wave 1 is new")
	assert_eq(stamina.stamina, 1)
	assert_true(stamina.note_wave_resolved(2))
	assert_eq(stamina.stamina, 2)
	assert_eq(stamina.furthest, 2)
	# Rewind one wave and play wave 2 again: nothing comes back.
	assert_true(stamina.spend(false))
	assert_eq(stamina.stamina, 1)
	assert_false(stamina.note_wave_resolved(2), "wave 2 was reached before")
	assert_eq(stamina.stamina, 1)
	assert_true(stamina.note_wave_resolved(3), "wave 3 is new")
	assert_eq(stamina.stamina, 2)


func test_recovery_cannot_be_farmed() -> void:
	var stamina: RewindStamina = RewindStamina.new()
	stamina.begin_attempt(3)
	for wave: int in range(1, 4):
		stamina.note_wave_resolved(wave)
	assert_eq(stamina.stamina, 3)
	# Back to wave 1 and through the same three waves, again and again.
	for _round: int in 3:
		if stamina.spend(true):
			for wave: int in range(1, 4):
				assert_false(stamina.note_wave_resolved(wave), "an old wave gives nothing")
	assert_eq(stamina.stamina, 1, "3 - 2, and the second and third time it was refused")
	assert_eq(stamina.rewinds_used, 1)
	assert_eq(stamina.furthest, 3)


func test_recovery_is_capped_and_not_banked() -> void:
	var stamina: RewindStamina = RewindStamina.new()
	stamina.begin_attempt(1)
	assert_false(stamina.note_wave_resolved(1), "already full: nothing to give back")
	assert_eq(stamina.stamina, 3)
	assert_eq(stamina.furthest, 1, "the wave still counts as reached")
	stamina.spend(false)
	assert_false(stamina.note_wave_resolved(1), "and is not paid later")
	assert_eq(stamina.stamina, 2)


func test_a_new_attempt_resets_the_count_not_the_mark_or_the_stamina() -> void:
	var stamina: RewindStamina = RewindStamina.new()
	stamina.begin_attempt(4)
	stamina.note_wave_resolved(1)
	stamina.note_wave_resolved(2)
	stamina.spend(true)
	assert_eq(stamina.stamina, 1)
	assert_eq(stamina.rewinds_used, 1)
	stamina.begin_attempt(4)  # restart
	assert_eq(stamina.stamina, 1, "stamina is not per level and not per attempt")
	assert_eq(stamina.furthest, 2, "the level's mark outlives the restart")
	assert_eq(stamina.rewinds_used, 0, "the rewind count is the attempt's")
	assert_false(stamina.note_wave_resolved(1), "wave 1 after a restart was reached before")
	assert_false(stamina.note_wave_resolved(2))
	assert_eq(stamina.stamina, 1)
	assert_true(stamina.note_wave_resolved(3), "a wave further than ever on this level still pays")
	stamina.begin_attempt(5)  # another level
	assert_eq(stamina.stamina, 2)
	assert_eq(stamina.attempt_level, 5)
	assert_eq(stamina.furthest, 0, "a level not played yet has no mark")


func test_restart_loops_give_nothing() -> void:
	# The farm of the review: resolve wave 1, restart, resolve wave 1, ...
	var stamina: RewindStamina = RewindStamina.new()
	stamina.set_stamina(0)
	stamina.begin_attempt(5)
	assert_true(stamina.note_wave_resolved(1), "the first time wave 1 pays")
	for _round: int in 5:
		stamina.begin_attempt(5)
		assert_false(stamina.note_wave_resolved(1), "wave 1 after a restart gives nothing")
	assert_eq(stamina.stamina, 1, "0 + 1, however often the level is restarted")
	assert_eq(stamina.furthest_of(5), 1)


func test_level_hopping_gives_nothing() -> void:
	var stamina: RewindStamina = RewindStamina.new()
	stamina.set_stamina(0)
	stamina.begin_attempt(1)
	assert_true(stamina.note_wave_resolved(1), "level 1, wave 1: +1")
	stamina.begin_attempt(2)
	assert_true(stamina.note_wave_resolved(1), "level 2, wave 1: +1 (another level, its own mark)")
	assert_eq(stamina.stamina, 2)
	stamina.set_stamina(0)
	for _round: int in 4:
		stamina.begin_attempt(1)
		assert_eq(stamina.furthest, 1, "level 1 remembers its mark")
		assert_false(stamina.note_wave_resolved(1))
		stamina.begin_attempt(2)
		assert_false(stamina.note_wave_resolved(1))
	assert_eq(stamina.stamina, 0, "hopping between two levels refills nothing")
	# Each wave of each level pays once per launch, no more.
	stamina.begin_attempt(1)
	assert_true(stamina.note_wave_resolved(2), "level 1, wave 2 is new")
	stamina.begin_attempt(2)
	stamina.begin_attempt(1)
	assert_false(stamina.note_wave_resolved(2), "and only once")
	assert_eq(stamina.furthest_of(1), 2)
	assert_eq(stamina.furthest_of(2), 1)
	assert_eq(stamina.furthest_of(3), 0)
	assert_eq(RewindStamina.new().furthest_of(1), 0, "a new launch (a new instance) starts without marks")


func test_resume_continues_the_attempt() -> void:
	var stamina: RewindStamina = RewindStamina.new()
	stamina.begin_attempt(9)
	stamina.set_stamina(1)
	stamina.note_wave_resolved(1)
	stamina.note_wave_resolved(2)
	stamina.note_wave_resolved(3)
	stamina.set_stamina(1)
	stamina.spend(false)
	# Settings and back: the board replays two waves to get to wave 3.
	stamina.resume_attempt(9, 2)
	assert_eq(stamina.furthest, 3, "the mark is kept")
	assert_eq(stamina.rewinds_used, 1)
	assert_eq(stamina.stamina, 0)
	assert_false(stamina.note_wave_resolved(3), "wave 3 was reached before Settings")
	assert_true(stamina.note_wave_resolved(4))
	# A resume state of another level is a new attempt whose replayed waves
	# are not new either.
	stamina.resume_attempt(10, 2)
	assert_eq(stamina.rewinds_used, 0)
	assert_eq(stamina.furthest, 2)
	assert_false(stamina.note_wave_resolved(2))
	# Back on level 9 its mark is still there, also through a resume.
	stamina.resume_attempt(9, 1)
	assert_eq(stamina.furthest, 4, "level 9 keeps its mark")
	assert_false(stamina.note_wave_resolved(4))


func test_changed_is_emitted() -> void:
	var stamina: RewindStamina = RewindStamina.new()
	var seen: Array[int] = [0]
	stamina.changed.connect(func() -> void: seen[0] += 1)
	stamina.begin_attempt(1)
	stamina.set_stamina(2)
	stamina.note_wave_resolved(1)
	stamina.spend(false)
	stamina.spend(true)
	assert_eq(seen[0], 5)
	stamina.set_stamina(0)
	stamina.spend(false)  # refused: no signal
	assert_eq(seen[0], 6)


func test_texts() -> void:
	var stamina: RewindStamina = RewindStamina.new()
	stamina.set_stamina(2)
	assert_eq(stamina.describe(false, 2, true),
		"Rewind one wave. Costs 1 stamina, 2 of 3 left. Hold, or use To wave 1, to go back to the first wave for 2.")
	assert_true(stamina.describe(true, 2, true).contains("Costs 2 stamina, 2 of 3 left."))
	assert_true(stamina.describe(false, 0, true).begins_with("This is wave 1"), "a refused control says why first")
	assert_true(stamina.describe(false, 2, false).begins_with("Rewind works only while you plan a wave."))
	stamina.set_stamina(1)
	var poor: String = stamina.describe(true, 2, true)
	assert_true(poor.begins_with("Not enough stamina: going back to wave 1 costs 2, 1 of 3 left."), poor)
	assert_eq(stamina.refusal_text(RewindStamina.REASON_NONE, false), "")
	for reason: StringName in [RewindStamina.REASON_NOT_PLANNING, RewindStamina.REASON_FIRST_WAVE, RewindStamina.REASON_NO_STAMINA]:
		assert_false(stamina.refusal_text(reason, false).is_empty(), String(reason))


func test_hold_time_and_bar_delay() -> void:
	assert_near(RewindStamina.HOLD_SECONDS, 0.7)
	assert_true(RewindStamina.HOLD_BAR_DELAY > 0.0 and RewindStamina.HOLD_BAR_DELAY < RewindStamina.HOLD_SECONDS,
		"the bar starts to fill before the hold completes")


# ----------------------------------------------------------------------------
# WaveClock.rewind_to()
# ----------------------------------------------------------------------------

func _played_clock(seconds: int, waves: int) -> WaveClock:
	var clock: WaveClock = WaveClock.new()
	clock.configure(5, seconds, WaveClock.TIMER_STANDARD)
	clock.begin_wave(0)
	for wave: int in waves:
		clock.advance(WaveClock.BREAK_SECONDS + 10.0 + float(wave))
		clock.mark_pulse(false)
		clock.advance(2.0)
		clock.mark_replay_done()
		clock.begin_wave(wave + 1)
	return clock


func test_clock_rewind_drops_the_undone_waves() -> void:
	var clock: WaveClock = _played_clock(0, 3)
	clock.advance(6.0)
	assert_eq(clock.records.size(), 3)
	clock.rewind_to(2)
	assert_eq(clock.wave, 2)
	assert_eq(clock.records.size(), 2, "the record of the undone wave is gone")
	assert_near(clock.plan_elapsed, 0.0, "planning starts fresh")
	assert_eq(clock.phase, WaveClock.PHASE_PLAN)
	clock.rewind_to(0)
	assert_eq(clock.wave, 0)
	assert_true(clock.records.is_empty())
	assert_near(float(clock.totals()["total"]), 0.0, "undone waves leave no time behind")


func test_clock_rewind_restarts_the_countdown() -> void:
	var clock: WaveClock = _played_clock(120, 2)
	clock.advance(WaveClock.BREAK_SECONDS + 50.0)
	assert_true(clock.time_left() < 100.0)
	clock.rewind_to(1)
	assert_eq(clock.wave, 1)
	assert_eq(clock.phase, WaveClock.PHASE_BREAK, "the wave starts with its break again")
	assert_near(clock.countdown_elapsed, 0.0)
	assert_near(clock.time_left(), 120.0)
	# The countdown of the wave returned to can fire again, once.
	var fired: int = 0
	for _step: int in 200:
		for event: Dictionary in clock.advance(1.0):
			if event["kind"] == WaveClock.EVENT_FIRE:
				fired += 1
	assert_eq(fired, 1)


func test_clock_rewind_is_refused_forward_and_after_the_end() -> void:
	var clock: WaveClock = _played_clock(0, 2)
	clock.rewind_to(4)
	assert_eq(clock.wave, 2, "never forward")
	assert_eq(clock.records.size(), 2)
	clock.finish()
	clock.rewind_to(0)
	assert_eq(clock.phase, WaveClock.PHASE_ENDED)
	assert_eq(clock.records.size(), 2)


# ----------------------------------------------------------------------------
# Key, sound, vibration
# ----------------------------------------------------------------------------

func test_rewind_is_a_rebindable_action_with_a_free_default_key() -> void:
	assert_true(KeyBindings.action_ids().has(KeyBindings.REWIND))
	var bindings: KeyBindings = KeyBindings.new()
	var keys: Array[Key] = bindings.all_keys(KeyBindings.REWIND)
	assert_eq(keys.size(), 1)
	for action: StringName in KeyBindings.action_ids():
		if action != KeyBindings.REWIND:
			assert_false(bindings.all_keys(action).has(keys[0]), "the default rewind key is free of %s" % action)
	assert_false(KeyBindings.label(KeyBindings.REWIND).is_empty())
	assert_true(bindings.rebind(KeyBindings.REWIND, KEY_U).ok, "it can be rebound")


func test_rewind_sound_exists_and_is_short() -> void:
	assert_true(AudioSynth.SFX_NAMES.has(&"rewind"))
	var job: AudioSynth.Job = AudioSynth.build(&"rewind")
	assert_not_null(job)
	job.finish()
	assert_true(job.stream.get_length() <= 0.6, "at most 0.6 s (%f)" % job.stream.get_length())


func test_rewind_vibration_is_one_soft_pulse_within_the_caps() -> void:
	assert_true(HapticsPlan.EVENTS.has(HapticsPlan.EVENT_REWIND))
	assert_true(HapticsPlan.pattern(HapticsPlan.EVENT_REWIND, HapticsPlan.LEVEL_OFF).is_empty())
	for level: StringName in [HapticsPlan.LEVEL_SOFT, HapticsPlan.LEVEL_STRONG]:
		var pattern: Dictionary = HapticsPlan.pattern(HapticsPlan.EVENT_REWIND, level)
		assert_eq(int(pattern["pulses"]), 1, "one pulse")
		assert_true(float(pattern["weak"]) <= HapticsPlan.MAX_WEAK and float(pattern["strong"]) <= HapticsPlan.MAX_STRONG)
		assert_true(int(pattern["handheld_ms"]) <= HapticsPlan.MAX_HANDHELD_MS)
		assert_true(float(pattern["seconds"]) <= HapticsPlan.MAX_SECONDS)
	var soft: Dictionary = HapticsPlan.pattern(HapticsPlan.EVENT_REWIND, HapticsPlan.LEVEL_SOFT)
	var pulse: Dictionary = HapticsPlan.pattern(HapticsPlan.EVENT_PULSE, HapticsPlan.LEVEL_SOFT)
	assert_true(float(soft["weak"]) <= float(pulse["weak"]), "not stronger than the pulse")


# ----------------------------------------------------------------------------
# Debug console: stamina [n]
# ----------------------------------------------------------------------------

func test_debug_stamina_command() -> void:
	assert_true(DebugCommands.command_names().has("stamina"))
	assert_eq(DebugCommands.parse("stamina"), {"ok": true, "cmd": "stamina", "mode": "show", "value": 0})
	assert_eq(DebugCommands.parse("stamina 2"), {"ok": true, "cmd": "stamina", "mode": "set", "value": 2})
	for bad: String in ["stamina 4", "stamina -1", "stamina x", "stamina 1 2"]:
		assert_false(bool(DebugCommands.parse(bad)["ok"]), bad)
	var holder: StaminaHolder = StaminaHolder.new()
	var ctx: DebugCommands.Context = DebugCommands.make_context(null, holder)
	assert_true(DebugCommands.run("stamina", ctx).contains("3 of 3"))
	assert_true(DebugCommands.run("stamina 1", ctx).contains("1 of 3"))
	assert_eq(holder.held.stamina, 1)
	assert_true(DebugCommands.run("stamina 0", ctx).contains("0 of 3"))
	assert_eq(holder.held.stamina, 0)
	DebugCommands.run("stamina 9", ctx)
	assert_eq(holder.held.stamina, 0, "an out-of-range number changes nothing")
	holder.free()
	assert_true(DebugCommands.run("stamina 2", DebugCommands.make_context(null)).contains("no rewind stamina"))


## The short forms send the player to wait for the pulse's end only while a
## wave follows that pulse. After the last one nothing can be rewound: the
## whole sentence stands in every length.
func test_no_form_says_to_wait_where_no_wave_follows() -> void:
	var whole: String = "Rewind works only while you plan a wave."
	var wait: String = "Wait for the pulse to end."
	assert_eq(RewindStamina.refusal_forms(RewindStamina.REASON_NOT_PLANNING, true), PackedStringArray([whole, wait, wait]))
	assert_eq(RewindStamina.refusal_forms(RewindStamina.REASON_NOT_PLANNING), PackedStringArray([whole, wait, wait]), "a wave follows unless the caller says otherwise")
	assert_eq(RewindStamina.refusal_forms(RewindStamina.REASON_NOT_PLANNING, false), PackedStringArray([whole, whole, whole]))
	for reason: StringName in [RewindStamina.REASON_FIRST_WAVE, RewindStamina.REASON_NO_STAMINA, RewindStamina.REASON_NONE]:
		assert_eq(RewindStamina.refusal_forms(reason, false), RewindStamina.refusal_forms(reason, true), "%s does not depend on it" % reason)


## Waves are taught on level 11: on a level with one wave a refused rewind
## says so without the word, in every form.
func test_a_level_with_one_wave_names_none() -> void:
	var forms: PackedStringArray = RewindStamina.one_wave_forms()
	assert_eq(forms, PackedStringArray(["There is nothing to rewind on this level.", "Nothing to rewind.", "Nothing to rewind."]))
	for form: String in forms:
		assert_false(form.to_lower().contains("wave"), form)
