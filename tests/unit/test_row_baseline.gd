extends "res://tests/test_base.gd"
## RowBaseline: the one text baseline of the HUD's count line. The pure
## rule, and that the wave readout, the Observers readout and the par chip
## all draw on the baseline the score label draws on.

const RowBaseline := preload("res://src/ui/row_baseline.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
const ObserversReadout := preload("res://src/ui/observers_readout.gd")
const ParChip := preload("res://src/ui/par_chip.gd")
const ScoreDisplay := preload("res://src/ui/score_display.gd")


func _face() -> Font:
	return UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)


func test_no_row_baseline_centres_on_the_part() -> void:
	var face: Font = _face()
	assert_near(RowBaseline.resolve(-1.0, 40.0, face, 12), RowBaseline.centred(40.0, face, 12))
	assert_near(RowBaseline.middle(RowBaseline.centred(40.0, face, 12), face, 12), 20.0, "the middle of centred text is the part's middle", 0.001)


func test_row_baseline_is_taken_when_the_text_fits() -> void:
	var face: Font = _face()
	assert_near(RowBaseline.resolve(16.0, 39.0, face, 12), 16.0)
	assert_near(RowBaseline.resolve(16.0, 39.0, face, 15), 16.0, "another size takes the same baseline")


func test_text_never_leaves_its_part() -> void:
	var face: Font = _face()
	# A 12 px part alone on a 17 px line: a baseline at 16 would push its
	# descent under the part, so it keeps its own middle.
	var alone: float = RowBaseline.resolve(16.0, 17.0, face, 12)
	assert_near(alone, RowBaseline.centred(17.0, face, 12))
	assert_true(alone + face.get_descent(12) <= 17.5, "the descent stays inside (%.1f)" % alone)


## The three drawn parts of the count line, each in a row as tall as the
## stars make it, draw on the score label's baseline.
func test_count_line_parts_share_the_score_baseline() -> void:
	var score: ScoreDisplay = ScoreDisplay.new()
	score.theme = UiStyle.build_theme()
	tree.root.add_child(score)
	# The headless runner's tree is not running yet, so nothing calls
	# _ready() on what a test adds.
	if not score.is_node_ready():
		score._ready()
	var row_baseline: float = score.text_baseline()
	assert_true(row_baseline > 8.0 and row_baseline < 30.0, "the score label has a baseline (%.1f)" % row_baseline)
	var wave: WaveIndicator = WaveIndicator.new()
	var observers: ObserversReadout = ObserversReadout.new()
	var chip: ParChip = ParChip.new()
	for part: Control in [wave, observers, chip]:
		tree.root.add_child(part)
		part.size = Vector2(200.0, 39.0)
		part.set(&"row_baseline", row_baseline)
		assert_near(float(part.call(&"text_baseline")), row_baseline, "%s draws on the row's baseline" % part.name, 0.001)
		part.set(&"row_baseline", -1.0)
		if part != wave:
			assert_near(float(part.call(&"text_baseline")), RowBaseline.centred(39.0, _face(), int(part.call(&"_font_px"))),
				"%s without a row baseline centres on its own height" % part.name, 0.001)
		part.queue_free()
	score.queue_free()
