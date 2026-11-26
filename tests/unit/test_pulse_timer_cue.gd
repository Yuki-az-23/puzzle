extends "res://tests/test_base.gd"
## The wave timer's cue slot (PulseTimer cue_slot, spec 15.30 amendment
## 2026-11-25): in every language its compact minimum width fits each line
## the timer shows while a level's start cue is up, held or not: planning,
## and on an auto-pulse level the break before wave 1 ("Next wave in %d"),
## the countdown and its warning form.

const PulseTimer := preload("res://src/ui/pulse_timer.gd")
const WaveClock := preload("res://src/systems/wave_clock.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const I18n := preload("res://src/systems/i18n.gd")


func _need(timer: PulseTimer) -> float:
	var px: int = timer._compact_px()
	var width: float = ThemePalette.font().get_string_size(timer.main_text(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	return timer._compact_lead() + 8.0 + width + 2.0


func _check_fits(timer: PulseTimer, what: String) -> void:
	for held: bool in [false, true]:
		timer.clock.held = held
		assert_true(timer.compact_width() + 0.5 >= _need(timer),
			"%s %s%s: \"%s\" fits the cue slot (%.0f >= %.0f)" % [I18n.language(), what, " held" if held else "", timer.main_text(), timer.compact_width(), _need(timer)])
	timer.clock.held = false


func test_cue_slot_fits_every_planning_line_in_every_language() -> void:
	for code: StringName in I18n.LANGUAGES:
		I18n.apply(code)
		for auto: bool in [true, false]:
			var clock: WaveClock = WaveClock.new()
			clock.configure(3, 180 if auto else 0)
			clock.begin_wave(0)
			var timer: PulseTimer = PulseTimer.new()
			timer.compact = true
			timer.clock = clock
			timer.cue_slot = true
			if auto:
				assert_eq(clock.phase, WaveClock.PHASE_BREAK, "an auto-pulse level starts with the break")
				_check_fits(timer, "break")
				clock.advance(WaveClock.BREAK_SECONDS + 0.1)
				_check_fits(timer, "countdown")
				clock.advance(171.0)
				assert_true(timer.is_warning(), "the warning form")
				_check_fits(timer, "warning")
			else:
				_check_fits(timer, "planning")
			timer.free()
	I18n.apply(I18n.ENGLISH)
	I18n.clear_cache()
