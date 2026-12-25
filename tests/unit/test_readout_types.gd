extends "res://tests/test_base.gd"
## The HUD's readouts in a phone's side column (mobile audit design
## 2026-12-22, E4 and E6; faults 80, 128, 158, 217): the wave readout and the
## needed combos keep their words at every width and font scale, in every
## language: they lower their own type, never under 12 px, before they would
## drop a word or cut a name.

const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
const ComboGoals := preload("res://src/ui/combo_goals.gd")
const ParChip := preload("res://src/ui/par_chip.gd")
const ObserversReadout := preload("res://src/ui/observers_readout.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const I18n := preload("res://src/systems/i18n.gd")
const SettingsScript := preload("res://src/autoload/settings_manager.gd")

const SCRATCH_SETTINGS: String = "user://test_readout_types_settings.cfg"

const WIDTHS: Array[float] = [186.0, 230.0, 300.0, 340.0, 382.0, 900.0]
const SCALES: Array[float] = [0.8, 1.0, 1.5, 2.0]
const COMBOS: Array = [
	[&"perfect_loop"], [&"fragment_gather_resolve"], [&"full_spectrum"],
	[&"perfect_loop", &"quantum_collapse", &"fragment_gather_resolve"],
]

var _settings: Node = null
var _settings_added: bool = false
var _old_scale: float = 1.0


func after_each() -> void:
	I18n.apply(I18n.ENGLISH)
	if _settings != null:
		_settings.set(&"font_scale", _old_scale)
		if _settings_added:
			_settings.free()
	_settings = null


## The font scale UiStyle reads, in memory only.
func _use_font_scale(scale: float) -> void:
	if _settings == null:
		_settings = tree.root.get_node_or_null(^"SettingsManager")
		_settings_added = _settings == null
		if _settings_added:
			_settings = SettingsScript.new()
			_settings.set(&"settings_path", SCRATCH_SETTINGS)
			_settings.call(&"load_from_disk")
			_settings.name = "SettingsManager"
			tree.root.add_child(_settings)
		_old_scale = float(_settings.get(&"font_scale"))
	_settings.set(&"font_scale", scale)


func test_the_wave_readout_keeps_its_word_at_every_width() -> void:
	for scale: float in SCALES:
		_use_font_scale(scale)
		for code: StringName in I18n.LANGUAGES:
			I18n.apply(code)
			for total: int in [2, 3, 4, 5]:
				var wave: WaveIndicator = WaveIndicator.new()
				wave.set_waves(0, total)
				for width: float in WIDTHS:
					_check_wave(wave, width, "%s, %d waves, font %.1f, %.0f wide" % [code, total, scale, width])
				wave.free()


func _check_wave(wave: WaveIndicator, width: float, label: String) -> void:
	var strip: Vector2 = wave.strip_size(width)
	assert_true(strip.x <= width + 0.5, "%s: strip %s" % [label, strip])
	for state: Array in [[0, false, false], [wave.total - 1, true, false], [wave.total - 1, false, true], [0, false, true]]:
		wave.set_waves(int(state[0]), wave.total, bool(state[1]), bool(state[2]))
		assert_eq(wave.strip_size(width), strip, label + ": the same size in every state")
		var layout: Dictionary = wave._layout(strip.x)
		assert_true(int(layout["px"]) >= UiStyle.MIN_TEXT_PX, "%s: type %d" % [label, layout["px"]])
		assert_true(not String(layout["text"]).is_empty())
		var words: float = float(layout["text_x"]) + float(layout["text_w"])
		assert_true(words <= strip.x + 0.5, "%s: the words end at %.0f of %.0f (%s)" % [label, words, strip.x, layout["text"]])
		assert_true(float(layout["heading_w"]) > 0.0 or String(layout["text"]).length() > wave.short_title_text().length(),
			"%s: a word says what is counted ('%s')" % [label, layout["text"]])
		for pip: Rect2 in layout["pips"]:
			assert_true(pip.position.x >= -0.5 and pip.end.x <= strip.x + 0.5 and pip.end.y <= strip.y + 0.5, "%s: pip %s inside %s" % [label, pip, strip])


## A try that ended before the last wave keeps the wave it ended in (fault
## M18: it read "WAVES 4 of 4" with four ticks): ticks for the waves played
## through, a mark of its own on that wave, the later ones empty. A level
## played to its end has every wave done.
func test_a_try_that_ended_early_says_in_which_wave() -> void:
	var wave: WaveIndicator = WaveIndicator.new()
	wave.set_waves(2, 4, false, true)
	assert_eq(wave.caption_text(), "Wave")
	assert_eq(wave.short_title_text(), "3 of 4")
	assert_eq(wave.title_text(), "Wave 3 of 4")
	assert_eq(_states(wave), [WaveIndicator.STATE_DONE, WaveIndicator.STATE_DONE, WaveIndicator.STATE_ENDED, WaveIndicator.STATE_UPCOMING])
	assert_eq(wave.accessibility_name, "Wave 3 of 4, the try ended here. 2 done.")
	assert_eq(String(wave._layout(186.0)["text"]), "Wave 3 of 4", "in a side column")
	wave.set_waves(0, 2, false, true)
	assert_eq(_states(wave), [WaveIndicator.STATE_ENDED, WaveIndicator.STATE_UPCOMING])
	assert_eq(wave.accessibility_name, "Wave 1 of 2, the try ended here. 0 done.")
	for total: int in [1, 4] as Array[int]:
		wave.set_waves(total - 1, total, false, true)
		assert_eq(wave.caption_text(), "Waves", "%d waves, all played" % total)
		assert_eq(wave.short_title_text(), "4 of 4" if total == 4 else "done")
		assert_false(_states(wave).any(func(state: StringName) -> bool: return state != WaveIndicator.STATE_DONE), "%d waves, all played" % total)
	wave.free()


func _states(wave: WaveIndicator) -> Array[StringName]:
	var out: Array[StringName] = []
	for index: int in wave.total:
		out.append(wave.pip_state(index))
	return out


## At font scale 1.0 a side column holds "Wave 1 of 3" and its pips on one
## line, and a phone held upright the heading, the readout and the pips.
func test_the_wave_readout_at_font_scale_one() -> void:
	var wave: WaveIndicator = WaveIndicator.new()
	for total: int in [2, 3, 4, 5]:
		wave.set_waves(0, total)
		assert_eq(wave.narrow_form(186.0), &"word", "%d waves" % total)
		assert_eq(String(wave._layout(186.0)["text"]), "Wave 1 of %d" % total)
		assert_eq(wave.narrow_form(340.0), &"line", "%d waves upright" % total)
	wave.free()


## The heading is short in every language: on a phone 375 wide (a line of
## 355 px) the readout of four waves leaves room beside it for one of the two
## small readouts, the Observers where one waits ("0/22" and three marks,
## 83 px) or the short piece count; the other one stands beside the score. A
## language may shorten what is drawn, as Russian does; what is spoken keeps
## its words.
func test_the_wave_heading_is_short_in_every_language() -> void:
	_use_font_scale(1.0)
	for code: StringName in I18n.LANGUAGES:
		I18n.apply(code)
		var wave: WaveIndicator = WaveIndicator.new()
		wave.set_waves(0, 4)
		var chip: ParChip = ParChip.new()
		chip.set_par("", 0, 2, 3)
		var beside: float = minf(83.0, chip.width_for(ParChip.FORM_SHORT))
		var width: float = wave.strip_size(355.0).x
		assert_eq(wave.narrow_form(355.0), &"line", String(code))
		assert_true(width + 12.0 + beside <= 355.0, "%s: '%s' makes the readout %.0f px wide, and %.0f px go beside it" % [code, wave.caption_text(), width, beside])
		assert_true(wave.accessibility_description.begins_with(I18n.t("Next wave")), "%s speaks: %s" % [code, wave.accessibility_description])
		chip.free()
		wave.free()


func test_combo_names_are_whole_at_every_width() -> void:
	for scale: float in SCALES:
		_use_font_scale(scale)
		for code: StringName in I18n.LANGUAGES:
			I18n.apply(code)
			for combos: Array in COMBOS:
				var goals: ComboGoals = ComboGoals.new()
				var ids: Array[StringName] = []
				ids.assign(combos)
				goals.set_goals(ids)
				for width: float in WIDTHS:
					var label: String = "%s %s, font %.1f, %.0f wide" % [code, combos, scale, width]
					var strip: Vector2 = goals.strip_size(width)
					assert_true(strip.x <= width + 0.5, "%s: strip %s" % [label, strip])
					goals.size = strip
					assert_eq(goals.cut_names(), PackedStringArray(), label)
					assert_true(goals.px_for(strip.x) >= UiStyle.MIN_TEXT_PX, label)
				goals.free()


## The rows under the first start at one edge, never some under the first
## name and some under the word before it.
func test_combo_rows_share_one_edge() -> void:
	var rows: int = 0
	for scale: float in SCALES:
		_use_font_scale(scale)
		for code: StringName in I18n.LANGUAGES:
			I18n.apply(code)
			for combos: Array in COMBOS:
				var goals: ComboGoals = ComboGoals.new()
				var ids: Array[StringName] = []
				ids.assign(combos)
				goals.set_goals(ids)
				for width: float in WIDTHS:
					var layout: Dictionary = goals._layout(width)
					var starts: Array[float] = []
					var row: float = 0.0
					for entry: Rect2 in layout["entries"]:
						if entry.position.y > row + 0.5:
							row = entry.position.y
							starts.append(width - entry.end.x if goals.is_layout_rtl() else entry.position.x)
					rows += starts.size()
					for start: float in starts:
						assert_eq(start, starts[0], "%s %s, font %.1f, %.0f wide: %s" % [code, combos, scale, width, layout["entries"]])
				goals.free()
	assert_true(rows > 0, "some of them wrap")


# --- the piece count ---------------------------------------------------------

## Both forms of the piece count fit a side column at every font scale, in
## every language: the type gives way, never under 12 px, and never the word
## "best".
func test_the_piece_count_lowers_its_type_to_fit() -> void:
	for scale: float in SCALES:
		_use_font_scale(scale)
		for code: StringName in I18n.LANGUAGES:
			I18n.apply(code)
			var chip: ParChip = ParChip.new()
			chip.set_par("", 0, 11, 14)
			for form: int in ParChip.FORMS:
				chip.set_form(form)
				for width: float in WIDTHS:
					var label: String = "%s, form %d, font %.1f, %.0f wide" % [code, form, scale, width]
					var strip: Vector2 = chip.strip_size(width)
					assert_true(chip.px_in(form, width) >= UiStyle.MIN_TEXT_PX, label)
					if form == ParChip.FORM_FULL and width < 230.0:
						continue
					assert_true(strip.x <= width + 0.5, "%s: asks for %.0f" % [label, strip.x])
					# Drawn as it was measured: the HUD gives it that width.
					chip.custom_minimum_size.x = strip.x
					chip.size = Vector2(strip.x, strip.y)
					assert_true(chip.get_minimum_size().x <= strip.x + 0.5, "%s: its least width %.0f" % [label, chip.get_minimum_size().x])
					assert_eq(chip.drawn_px(), chip.px_in(form, width), "%s: the type it was measured in" % label)
					chip.custom_minimum_size.x = 0.0
			chip.free()


## What the piece count offers its row (choices()): in full, shortened, then
## shortened in an ever smaller type down to 12 px, each drawn as it was
## measured. At font scale 1.0 its type is the smallest already.
func test_the_piece_count_offers_a_smaller_type_last() -> void:
	_use_font_scale(1.0)
	var chip: ParChip = ParChip.new()
	chip.set_par("", 0, 2, 9)
	var forms: Array = chip.choices(600.0).map(func(choice: Dictionary) -> int: return choice[&"form"])
	assert_eq(forms, [ParChip.FORM_FULL, ParChip.FORM_SHORT], "font scale 1.0")
	_use_font_scale(2.0)
	var choices: Array[Dictionary] = chip.choices(600.0)
	assert_eq(choices.size(), 2 + 12, "24 px in full and shortened, then 23 to 12")
	assert_eq(choices[0][&"form"], ParChip.FORM_FULL)
	chip.set_form(ParChip.FORM_SHORT)
	for index: int in range(1, choices.size()):
		assert_eq(choices[index][&"form"], ParChip.FORM_SHORT)
		var given: Vector2 = choices[index][&"size"]
		assert_true(given.x < (choices[index - 1][&"size"] as Vector2).x, "choice %d is narrower" % index)
		chip.custom_minimum_size.x = given.x
		assert_eq(chip.drawn_px(), 25 - index, "drawn in its type")
		assert_eq(chip.get_minimum_size(), given, "as large as it was measured")
	assert_eq(chip.choices(150.0)[0][&"form"], ParChip.FORM_SHORT, "in full it is wider than the row")
	assert_eq(chip.choices(20.0).size(), 1, "always something, in the smallest type")
	chip.free()


## The short piece count is short in every language: on a phone 375 wide (a
## line of 355 px) it stands beside the stars and the score, 12 px apart, also
## beside the widest score, the Romansh one (245 px). "0 · il meglier 4" was
## as long as the English form in full, and gave the header a third row.
func test_the_short_piece_count_is_short_in_every_language() -> void:
	_use_font_scale(1.0)
	for code: StringName in I18n.LANGUAGES:
		I18n.apply(code)
		var chip: ParChip = ParChip.new()
		chip.set_par("", 0, 4, 9)
		chip.set_form(ParChip.FORM_SHORT)
		assert_true(chip.width_for(ParChip.FORM_SHORT) <= 355.0 - 12.0 - 245.0, "%s: %s is %.0f px" % [code, chip.shown_text(), chip.width_for(ParChip.FORM_SHORT)])
		chip.free()


# --- the Observers -----------------------------------------------------------

## The Observers readout of a level whose Observers wait: a chip ("O1 waits",
## or "0/42 waits" where the board draws no tags, and three marks) wider than
## a side column lowers the type, never under 12 px; it is never cut and never
## sticks out of the wing (level 57 at 667x325, font scale 2.0).
func test_the_wait_chips_lower_their_type_to_fit() -> void:
	for scale: float in SCALES:
		for second: int in [42, 36] as Array[int]:
			_check_wait_chips(scale, 42, second)


func _check_wait_chips(scale: float, first: int, second: int) -> void:
	_use_font_scale(scale)
	for code: StringName in I18n.LANGUAGES:
		I18n.apply(code)
		var readout: ObserversReadout = ObserversReadout.new()
		readout.set_zones([
			{"zone_index": 0, "delivered": 0, "required": first, "need": first, "waits": true, "waiting": 0},
			{"zone_index": 1, "delivered": 0, "required": second, "need": second, "waits": true, "waiting": 0},
		] as Array[Dictionary])
		for at: int in WIDTHS.size() * 2:
			# In both rooms the HUD can give it: with "waits" in every chip, and
			# without.
			var width: float = WIDTHS[floori(at / 2.0)]
			var chip_word: bool = at % 2 == 0
			readout.set_worded(false, chip_word)
			var label: String = "%s, %d and %d, font %.1f, %.0f wide%s" % [code, first, second, scale, width, "" if chip_word else ", the word gone"]
			var strip: Vector2 = readout.strip_size(width)
			assert_true(strip.x <= width + 0.5, "%s: asks for %.0f" % [label, strip.x])
			assert_true(readout.px_at(width) >= UiStyle.MIN_TEXT_PX, "%s: type %d" % [label, readout.px_at(width)])
			readout.custom_minimum_size.x = strip.x
			readout.size = strip
			var least: Vector2 = readout.get_minimum_size()
			assert_true(least.x <= strip.x + 0.5 and least.y <= strip.y + 0.5, "%s: its least size %s in %s" % [label, least, strip])
			assert_eq(readout.drawn_px(), readout.px_at(width), "%s: the type it was measured in" % label)
			readout.custom_minimum_size.x = 0.0
		readout.free()


## The widths follow the font scale both ways: nothing is kept from a larger
## one (a phone whose text size is turned down again).
func test_readouts_remember_no_font_scale() -> void:
	var zones: Array[Dictionary] = [
		{"zone_index": 0, "delivered": 0, "required": 2, "need": 2, "waits": true, "waiting": 0},
		{"zone_index": 1, "delivered": 0, "required": 2, "need": 2, "waits": true, "waiting": 0},
	]
	_use_font_scale(1.0)
	var chip: ParChip = ParChip.new()
	chip.set_par("", 0, 3, 5)
	var readout: ObserversReadout = ObserversReadout.new()
	readout.set_zones(zones)
	var before: Array[Vector2] = [chip.strip_size(1000.0), readout.strip_size(1000.0)]
	_use_font_scale(2.0)
	chip.apply_theme()
	readout.apply_theme()
	assert_true(chip.strip_size(1000.0).x > before[0].x * 1.5 and readout.strip_size(1000.0).x > before[1].x * 1.5, "larger with a larger text")
	_use_font_scale(1.0)
	chip.apply_theme()
	readout.apply_theme()
	assert_eq(chip.strip_size(1000.0), before[0], "the piece count")
	assert_eq(readout.strip_size(1000.0), before[1], "the Observers readout")
	chip.free()
	readout.free()


## The reserved width does not move while pieces are placed.
func test_the_piece_count_keeps_its_width_in_a_level() -> void:
	var chip: ParChip = ParChip.new()
	chip.set_par("", 0, 3, 12)
	var width: float = chip.strip_size(1000.0).x
	for used: int in [1, 9, 10, 12]:
		chip.set_par("", used, 3, 12)
		assert_eq(chip.strip_size(1000.0).x, width, "%d used" % used)
	chip.reset_reserve()
	chip.set_par("", 0, 3, 4)
	assert_true(chip.strip_size(1000.0).x < width, "a new level with a smaller stock takes less")
	chip.free()
