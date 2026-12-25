extends "res://tests/test_base.gd"
## ScoreDisplay (mobile audit design 2026-12-22, E6, faults 51 and 76): the
## three stars and the score on one line, and under them what two and three
## stars ask ("★★ 940   ★★★ 1,400"), readable (12 px or more, in the ink of
## the help sentence) and never cut; in a phone's narrow side column the
## last gain stands at the end of the second line, and the type gives way
## (never under 12 px) before anything leaves the column.

const ScoreDisplay := preload("res://src/ui/score_display.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const I18n := preload("res://src/systems/i18n.gd")
const SettingsScript := preload("res://src/autoload/settings_manager.gd")

const SCRATCH_SETTINGS: String = "user://test_score_display_settings.cfg"
const PARTS: Array[StringName] = [&"stars", &"score", &"marks", &"gain"]

var _score: ScoreDisplay = null
var _settings: Node = null
var _settings_added: bool = false
var _old_scale: float = 1.0


func after_each() -> void:
	I18n.apply(I18n.ENGLISH)
	if _score != null and is_instance_valid(_score):
		_score.free()
	_score = null
	if _settings != null:
		_settings.set(&"font_scale", _old_scale)
		if _settings_added:
			_settings.free()
	_settings = null


func _built(star_2: int, star_3: int, compact: bool = true) -> ScoreDisplay:
	if _score != null and is_instance_valid(_score):
		_score.free()
	_score = ScoreDisplay.new()
	_score.theme = UiStyle.build_theme()
	_score.compact = compact
	tree.root.add_child(_score)
	# The headless runner's tree is not running yet, so nothing calls
	# _ready() on what a test adds.
	if not _score.is_node_ready():
		_score._ready()
	_score.set_thresholds(star_2, star_3)
	return _score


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


func test_the_marks_say_what_two_and_three_stars_ask() -> void:
	var score: ScoreDisplay = _built(940, 1400)
	assert_eq(score.star_marks(), PackedStringArray(["940", "1,400"]))
	assert_true(score.star_marks_text().contains("940 points") and score.star_marks_text().contains("1400 points"), score.star_marks_text())
	var ink: Color = UiStyle.color(&"stage.ink")
	assert_true(UiStyle.contrast_ratio(ink, UiStyle.color(&"board.bg")) >= 7.0, "the marks' ink is as readable as the help sentence")
	assert_eq(score.mark_color(false), ink)
	assert_eq(score.mark_color(true), UiStyle.color(&"light.solus"), "a reached mark lights with its star")


## The stars fill from the leading side (fault 33-48-18: past the two-star
## mark only the MIDDLE one was lit): none, two or three while the level is
## played, at least one once it is won.
func test_the_stars_fill_from_the_leading_side() -> void:
	for case: Array in [
		# score, won, stars
		[0, false, 0], [829, false, 0], [830, false, 2], [840, false, 2], [1199, false, 2], [1200, false, 3],
		[0, true, 1], [829, true, 1], [830, true, 2], [1200, true, 3],
	] as Array[Array]:
		assert_eq(ScoreDisplay.stars_lit(case[0], 830, 1200, case[1]), int(case[2]), str(case))
	assert_eq(ScoreDisplay.stars_lit(500, 0, 0, false), 0, "a level that has no marks lights none")
	assert_eq(ScoreDisplay.stars_lit(500, 0, 0, true), 1)


## Every part inside the width, apart from each other, no type under 12 px,
## at every font scale, from a phone's side column to a wide window.
func test_parts_fit_every_width() -> void:
	for fs: float in [0.8, 1.0, 1.5, 2.0] as Array[float]:
		_use_font_scale(fs)
		for code: StringName in I18n.LANGUAGES:
			I18n.apply(code)
			for marks: Array in [[200, 280], [940, 1400], [7750, 11550]]:
				var score: ScoreDisplay = _built(marks[0], marks[1])
				for width: float in [186.0, 230.0, 300.0, 382.0, 700.0] as Array[float]:
					var plan: Dictionary = score.places(width)
					var label: String = "%s %s at %s, %.0f wide: %s" % [code, str(marks), fs, width, str(plan)]
					var size: Vector2 = plan[&"size"]
					assert_true(size.x <= width + 0.5, label)
					for px: StringName in [&"px", &"mark_px", &"gain_px"] as Array[StringName]:
						assert_true(int(plan[px]) >= UiStyle.MIN_TEXT_PX, "%s: %s" % [label, px])
					for i: int in PARTS.size():
						var part: Rect2 = plan[PARTS[i]]
						assert_true(Rect2(Vector2.ZERO, size).grow(0.5).encloses(part), "%s: %s inside" % [label, PARTS[i]])
						for j: int in range(i + 1, PARTS.size()):
							if int(plan[&"form"]) == ScoreDisplay.FORM_SWAP and PARTS[i] == &"marks" and PARTS[j] == &"gain":
								# They take turns there (test_the_marks_wait_for_a_gain).
								continue
							assert_false(part.grow(-0.5).intersects((plan[PARTS[j]] as Rect2).grow(-0.5)), "%s: %s and %s apart" % [label, PARTS[i], PARTS[j]])
					assert_eq(score.strip_size(width), size, "strip_size() is the size of the places")


func test_the_gain_stands_beside_the_score_or_under_it() -> void:
	var score: ScoreDisplay = _built(940, 1400)
	var wide: Dictionary = score.places(400.0)
	assert_true((wide[&"gain"] as Rect2).position.y < (wide[&"marks"] as Rect2).position.y, "beside the score where there is room")
	var wing: Dictionary = score.places(186.0)
	assert_near((wing[&"gain"] as Rect2).position.y, (wing[&"marks"] as Rect2).position.y, "at the end of the second line in a side column", 6.0)
	assert_near((wing[&"size"] as Vector2).y, (wide[&"size"] as Vector2).y, "and no line more", 1.0)
	assert_eq(int(wing[&"px"]), int(wide[&"px"]), "at font scale 1.0 a side column holds the full type")


## SWAP: five-digit scores in a phone's side column: the gain has no room
## beside the marks, so it stands in their place and they wait, never both.
func test_the_marks_wait_for_a_gain() -> void:
	var score: ScoreDisplay = _built(7750, 11550)
	assert_eq(int(score.places(186.0)[&"form"]), ScoreDisplay.FORM_SWAP)
	assert_eq(int(score.places(382.0)[&"form"]), ScoreDisplay.FORM_LINE, "no such thing in a phone held upright")
	score.size = Vector2(186.0, 40.0)
	score._place_parts()
	assert_eq(score._marks.modulate.a, 1.0, "the marks show")
	score.set_gain(4175)
	assert_eq(score._gain_label.modulate.a, 1.0)
	assert_eq(score._marks.modulate.a, 0.0, "and wait while the gain shows")
	score.set_process(false)
	score.step(ScoreDisplay.GAIN_SECONDS + 0.1)
	assert_eq(score._gain_label.modulate.a, 0.0)
	assert_eq(score._marks.modulate.a, 1.0, "and are back after it")


## The size and the places depend on the level and the font only: nothing
## moves while the score counts and a gain comes and goes.
func test_nothing_moves_with_the_score() -> void:
	var score: ScoreDisplay = _built(440, 680)
	var before: Dictionary = score.places(300.0)
	score.set_score(9999)
	score.set_gain(4175)
	score.set_multiplier(3)
	assert_eq(score.places(300.0), before)


## TRAILING ROOM: what the display keeps free at its end for a longer score
## and the gain; the same whatever the score.
func test_trailing_room() -> void:
	var score: ScoreDisplay = _built(440, 680)
	var wide: float = (score.places(400.0)[&"size"] as Vector2).x
	var room: float = score.trailing_room(wide)
	assert_true(room >= (score.places(400.0)[&"gain"] as Rect2).size.x and room < wide * 0.7, "the gain's slot and the digits a longer score needs (%.0f of %.0f)" % [room, wide])
	score.set_score(9999)
	assert_eq(score.trailing_room(wide), room, "the score does not change it")


func test_the_row_baseline_is_the_scores() -> void:
	var score: ScoreDisplay = _built(440, 680)
	var plan: Dictionary = score.places(300.0)
	var slot: Rect2 = plan[&"score"]
	assert_true(score.text_baseline() > slot.position.y and score.text_baseline() < slot.end.y, "on the first line (%.1f in %s)" % [score.text_baseline(), str(slot)])


## "+120" on its own has no letter that tells a right-to-left line which way
## it runs: in Hebrew it was drawn "120+" (phone audit 2026-12-22).
func test_the_gain_s_sign_stays_before_its_number() -> void:
	var score: ScoreDisplay = _built(440, 680)
	var gain: Label = score.find_child("GainLabel", true, false) as Label
	assert_eq(gain.text_direction, Control.TEXT_DIRECTION_LTR)
