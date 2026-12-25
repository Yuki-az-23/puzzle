extends "res://tests/test_base.gd"
## The picture of a tutorial step as the stage lays it out and plays it
## (src/ui/tutorial_stage.gd; audit design 2026-12-22, section C): everything
## it draws lies inside its own box on every demo of every level, a phone's
## gauge has its three names, the words of the animation come up where the
## still picture has them, the frame stands on the piece the step is about,
## and a control without room of its own is shown as a small picture.

const TutorialData := preload("res://src/levels/tutorial_data.gd")
const TutorialDemo := preload("res://src/systems/tutorial_demo.gd")
const TutorialPicture := preload("res://src/ui/tutorial_picture.gd")
const TutorialStage := preload("res://src/ui/tutorial_stage.gd")
const PictureTest := preload("res://tests/unit/test_tutorial_picture.gd")
const Names := preload("res://src/systems/names.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const FontScale := preload("res://tests/font_scale_settings.gd")

var _stage: TutorialStage = null


func before_each() -> void:
	_stage = TutorialStage.new()
	_stage.phone = true
	tree.root.add_child(_stage)
	if _stage._ops_root == null:
		_stage._ready()


func after_each() -> void:
	tree.root.remove_child(_stage)
	_stage.free()
	_stage = null


## Shows `run`'s still picture in a box of `box` px.
func _put(run: TutorialDemo, box: Vector2, kinds: Array[StringName] = [], before: TutorialDemo = null) -> void:
	_stage.size = box
	_stage.show_run(run, false, 0.0, kinds, before)


func _demo_at(where: String) -> Dictionary:
	for demo: Dictionary in PictureTest.all_demos():
		if demo["where"] == where:
			return demo
	fail("no demo %s" % where)
	return {}


# ----------------------------------------------------------------------------
# The box
# ----------------------------------------------------------------------------

func test_everything_drawn_lies_inside_the_stage() -> void:
	var problems: PackedStringArray = PackedStringArray()
	for phone: bool in [true, false]:
		_stage.phone = phone
		for box: Vector2 in ([Vector2(362.0, 330.0), Vector2(280.0, 240.0), Vector2(400.0, 250.0)] if phone else [Vector2(840.0, 400.0), Vector2(700.0, 260.0)]) as Array[Vector2]:
			for demo: Dictionary in PictureTest.all_demos():
				_put(demo["run"], box)
				var frame: Rect2 = Rect2(Vector2.ZERO, box).grow(0.5)
				for part: Dictionary in _stage.drawn_parts():
					if not frame.encloses(part["rect"]):
						problems.append("%s in %s: %s %s" % [demo["where"], box, part["is"], part["rect"]])
	assert_true(problems.is_empty(), "%d parts outside, first %s" % [problems.size(), problems.slice(0, 5)])


func test_measure_tells_the_cell_the_stage_then_has() -> void:
	var problems: PackedStringArray = PackedStringArray()
	for box: Vector2 in [Vector2(362.0, 330.0), Vector2(280.0, 220.0), Vector2(410.0, 250.0)] as Array[Vector2]:
		for demo: Dictionary in PictureTest.all_demos():
			var told: Dictionary = _stage.measure(demo["run"], box)
			_put(demo["run"], box)
			if absf(float(told["cell"]) - _stage.cell_size()) > 1.01:
				problems.append("%s in %s: told %d, has %d" % [demo["where"], box, told["cell"], _stage.cell_size()])
			if float(told["height"]) > box.y + 0.5:
				problems.append("%s in %s: %.0f high" % [demo["where"], box, told["height"]])
	assert_true(problems.is_empty(), "%d wrong, first %s" % [problems.size(), problems.slice(0, 5)])


## Sideways the words beside the picture get what the picture leaves: a box as
## narrow as the told width shows the same picture, its gauge with all names.
func test_the_told_width_is_enough() -> void:
	var problems: PackedStringArray = PackedStringArray()
	for box: Vector2 in [Vector2(410.0, 250.0), Vector2(320.0, 285.0)] as Array[Vector2]:
		for demo: Dictionary in PictureTest.all_demos():
			var told: Dictionary = _stage.measure(demo["run"], box)
			_put(demo["run"], Vector2(told["width"], box.y))
			if _stage.cell_size() != float(told["cell"]):
				problems.append("%s in %s: %d px at %.0f wide, %d at the whole box" % [demo["where"], box, _stage.cell_size(), told["width"], told["cell"]])
			if _stage._gauge.visible and _gauge_names().size() != 3:
				problems.append("%s in %s: %d names at %.0f wide" % [demo["where"], box, _gauge_names().size(), told["width"]])
	assert_true(problems.is_empty(), "%d wrong, first %s" % [problems.size(), problems.slice(0, 5)])


func test_a_phone_s_cell_stops_at_72_points() -> void:
	var run: TutorialDemo = _demo_at("L1.2")["run"]
	_put(run, Vector2(900.0, 900.0))
	assert_eq(_stage.cell_size(), TutorialStage.PHONE_CELL)
	_stage.phone = false
	_put(run, Vector2(900.0, 900.0))
	assert_eq(_stage.cell_size(), TutorialStage.MAX_CELL)


# ----------------------------------------------------------------------------
# The gauge
# ----------------------------------------------------------------------------

## Where the lesson's gauge writes its names (drawn_parts()).
func _gauge_names() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for part: Dictionary in _stage.drawn_parts():
		if part["is"] == &"gauge_name":
			out.append(part["rect"])
	return out


## Fault 112: the gauge of a step had no names on a phone. Now it is the
## board's own thermometer at every width, on a phone and on a computer.
func test_the_gauge_has_its_three_names_everywhere() -> void:
	var gauges: int = 0
	for box: Vector2 in [Vector2(280.0, 330.0), Vector2(320.0, 330.0), Vector2(362.0, 330.0), Vector2(400.0, 330.0), Vector2(700.0, 260.0), Vector2(840.0, 400.0)] as Array[Vector2]:
		_stage.phone = box.x < 600.0
		for demo: Dictionary in PictureTest.all_demos():
			var run: TutorialDemo = demo["run"]
			if not run.entropy_enabled:
				continue
			gauges += 1
			_put(run, box)
			var where: String = "%s in %s" % [demo["where"], box]
			assert_eq(_stage._gauge.names_drawn(), PackedStringArray([Names.BASIS, Names.EQUILIBRIUM, Names.OVERLORD]), where)
			var names: Array[Rect2] = _gauge_names()
			assert_eq(names.size(), 3, "%s: three names" % where)
			var gauge: Rect2 = Rect2(_stage._gauge.position, _stage._gauge.size)
			for index: int in names.size():
				assert_true(gauge.grow(0.5).encloses(names[index]), "%s: %s on the gauge %s" % [where, names[index], gauge])
				if index > 0:
					assert_true(names[index].position.x >= names[index - 1].end.x + 3.0, "%s: the names keep apart" % where)
	assert_true(gauges > 40, "the demos have gauges (%d)" % gauges)


## At a large font scale the gauge's sentence gives way before the cells
## do: one line, as small as it must be, but never under 12 px.
func test_the_note_gives_way_before_the_cells() -> void:
	var settings: Array = FontScale.start(tree, 2.0)
	_stage.refresh_theme()
	var gauges: int = 0
	for demo: Dictionary in PictureTest.all_demos():
		var run: TutorialDemo = demo["run"]
		if not run.entropy_enabled:
			continue
		gauges += 1
		# The picture's column on a small phone held sideways.
		_put(run, Vector2(300.0, 238.0))
		assert_true(_stage.cell_size() >= 36.0, "%s: cells of %.0f" % [demo["where"], _stage.cell_size()])
		assert_true(int(_stage._at["note_px"]) >= UiStyle.MIN_TEXT_PX, "%s: a note of %d px" % [demo["where"], _stage._at["note_px"]])
		# With room for both it keeps its size.
		_put(run, Vector2(360.0, 420.0))
		assert_true(int(_stage._at["note_px"]) >= 24, "%s: %d px where there is room" % [demo["where"], _stage._at["note_px"]])
	assert_true(gauges >= 12, "%d pictures with a gauge" % gauges)
	FontScale.stop(settings)


# ----------------------------------------------------------------------------
# The frame (C5)
# ----------------------------------------------------------------------------

func test_the_frame_stands_in_the_gap_round_its_cell() -> void:
	# Level 27, step 1: "Tap until it faces up" turns the Kin at (3, 1); the
	# frame stood on the Kin at the top left (fault 62).
	var demo: Dictionary = _demo_at("L27.1")
	var step: TutorialData.Step = demo["step"]
	_put(demo["run"], Vector2(362.0, 330.0), TutorialPicture.caption_kinds(step.shown_words()), demo["before"])
	var frames: Array[Dictionary] = _stage.frames()
	assert_eq(frames.size(), 1)
	if frames.is_empty():
		return
	assert_eq(frames[0]["cell"], Vector2i(3, 1))
	assert_eq(frames[0]["level"], 1.0, "whole at rest")
	var cell: float = _stage.cell_size()
	var line: Rect2 = frames[0]["rect"]
	var half: float = float(frames[0]["width"]) * 0.5
	var square: Rect2 = Rect2(Vector2(3.0, 1.0) * cell, Vector2(cell, cell))
	assert_true(square.encloses(line.grow(half - 0.01)), "inside its cell: %s in %s" % [line, square])
	assert_true(line.grow(-half + 0.01).encloses(square.grow(-cell * 0.07 - 1.0)), "round the glass, not over it")


func test_the_frame_follows_its_word() -> void:
	var demo: Dictionary = _demo_at("L22.1")
	_stage.frame_level = func(_kind: StringName, _nth: int) -> float: return 0.25
	_put(demo["run"], Vector2(362.0, 330.0), [&"adder"], null)
	assert_eq(_stage.frames()[0]["level"], 0.25)
	_stage.frame_level = func(_kind: StringName, _nth: int) -> float: return 0.0
	assert_true(_stage.frames().is_empty(), "no frame before its word")


## While the demo plays, the frame waits for the piece.
func test_no_frame_on_an_empty_cell_while_it_plays() -> void:
	var demo: Dictionary = _demo_at("L1.2")
	_stage.size = Vector2(362.0, 330.0)
	_stage.show_run(demo["run"], true, 0.05, [&"adder"] as Array[StringName], null)
	assert_true(_stage.is_playing())
	assert_true(_stage.frames().is_empty(), "the Kin is not placed yet")
	var guard: int = 0
	while _stage._views.is_empty() and guard < 600:
		_stage._process(1.0 / 60.0)
		guard += 1
	assert_eq(_stage.frames().size(), 1, "and there it is")


# ----------------------------------------------------------------------------
# The animation's words
# ----------------------------------------------------------------------------

## The words of the animation use the still picture's places, so they cover
## nothing (C7), and none is under the text floor.
func test_the_animation_s_words_stand_where_the_picture_has_them() -> void:
	var played: int = 0
	for demo: Dictionary in PictureTest.all_demos():
		var where: String = demo["where"]
		var run: TutorialDemo = demo["run"]
		var still: Dictionary = TutorialPicture.plan(run, -1, 44.0, 362.0)
		if (still["labels"] as Array).is_empty() and (still["combos"] as Array).is_empty():
			continue
		played += 1
		_stage.size = Vector2(362.0, 330.0)
		_stage.show_run(run, true, 0.05)
		var said: Dictionary = {}
		var guard: int = 0
		while _stage.is_playing() and guard < 6000:
			_stage._process(1.0 / 60.0)
			_stage._particles._process(1.0 / 60.0)
			guard += 1
			for word: Dictionary in _stage.said():
				said[word["text"]] = word["rect"]
				assert_true(int(word["px"]) >= UiStyle.MIN_TEXT_PX, "%s: '%s' is %d px" % [where, word["text"], word["px"]])
		assert_true(_stage.is_static(), "%s plays to its end" % where)
		var plan: Dictionary = _stage.picture_plan()
		var places: Dictionary = {}
		for label: Dictionary in plan["labels"]:
			places[label["text"]] = (places.get(label["text"], []) as Array) + [label["rect"]]
		for combo: Dictionary in plan["combos"]:
			places[combo["text"]] = [combo["rect"]]
		assert_false(said.is_empty(), "%s: the animation has words" % where)
		if run.beats.size() > 1:
			continue
		for text: String in said:
			if text.begins_with("+") or text.begins_with("-"):
				continue
			assert_true(places.has(text), "%s: '%s' is in the picture too" % [where, text])
			if places.has(text):
				assert_true(said[text] in places[text], "%s: '%s' at %s, the picture has it at %s" % [where, text, said[text], places[text]])
	assert_true(played > 30, "many demos have words (%d)" % played)


## "+20" stands in the note's line, under the gauge, never on the grid.
func test_the_gauge_s_change_stands_in_the_note_s_line() -> void:
	var seen: int = 0
	for demo: Dictionary in PictureTest.all_demos():
		var run: TutorialDemo = demo["run"]
		if not run.entropy_enabled or seen >= 6:
			continue
		seen += 1
		_stage.size = Vector2(362.0, 330.0)
		_stage.show_run(run, true, 0.05)
		var guard: int = 0
		var changes: int = 0
		while _stage.is_playing() and guard < 6000:
			_stage._process(1.0 / 60.0)
			guard += 1
			for word: Dictionary in _stage.said():
				if String(word["text"]).begins_with("+") or String(word["text"]).begins_with("-"):
					changes += 1
					var rect: Rect2 = word["rect"]
					rect.position += _stage.board_origin()
					assert_true(rect.position.y >= _stage._gauge.position.y + _stage._gauge.size.y - 0.5, "%s: under the gauge" % demo["where"])
					assert_true(Rect2(Vector2.ZERO, _stage.size).encloses(rect), "%s: inside" % demo["where"])
		assert_true(changes > 0 or is_equal_approx(run.chaos_end, run.entropy.chaos), "%s: the change is said" % demo["where"])


## The sentence under the gauge takes that line over: the last "+6" is gone
## with the frame that writes it (review 2026-12-22: it faded over the word
## "Overlord").
func test_the_note_and_the_change_never_share_the_line() -> void:
	var seen: int = 0
	for demo: Dictionary in PictureTest.all_demos():
		var run: TutorialDemo = demo["run"]
		if not run.entropy_enabled:
			continue
		seen += 1
		_stage.size = Vector2(362.0, 330.0)
		_stage.show_run(run, true, 0.05)
		var guard: int = 0
		while guard < 6000 and (_stage.is_playing() or guard < 60):
			_stage._process(1.0 / 60.0)
			guard += 1
			if _stage._note.text.is_empty() or not _stage._note.visible:
				continue
			for word: Dictionary in _stage.said():
				var text: String = String(word["text"])
				if text.begins_with("+") or text.begins_with("-"):
					assert_true(false, "%s: '%s' lies on '%s'" % [demo["where"], text, _stage._note.text])
					guard = 6000
	assert_true(seen > 10, "many lessons have a gauge (%d)" % seen)


# ----------------------------------------------------------------------------
# A control's small picture (C3)
# ----------------------------------------------------------------------------

func test_every_control_has_a_small_picture() -> void:
	for point: StringName in TutorialData.POINT_TARGETS:
		var needs: Vector2 = _stage.control_size(point, 320.0)
		assert_true(needs.x > 20.0 and needs.x <= 320.0 and needs.y > 20.0 and needs.y < 160.0, "%s: %s" % [point, needs])
		_stage.size = Vector2(320.0, needs.y)
		_stage.show_control(point)
		assert_eq(_stage.shown_control(), point)
		var parts: Array[Dictionary] = _stage.drawn_parts()
		assert_false(parts.is_empty(), "%s: something is drawn" % point)
		for part: Dictionary in parts:
			assert_true(Rect2(Vector2.ZERO, _stage.size).grow(0.5).encloses(part["rect"]), "%s: %s %s inside %s" % [point, part["is"], part["rect"], _stage.size])
	_stage.clear()
	assert_eq(_stage.shown_control(), &"")
	assert_true(_stage.drawn_parts().is_empty())


# ----------------------------------------------------------------------------
# 5. High contrast
# ----------------------------------------------------------------------------

## The white edges of the cells must not run through the letters.
func test_a_word_has_a_plate_in_high_contrast_only() -> void:
	var box: Rect2 = Rect2(10.0, 20.0, 60.0, 14.0)
	assert_false(TutorialStage.word_plate(box).has_area(), "on the dark glass a word needs none")
	var settings: Array = FontScale.start(tree, 1.0)
	(settings[0] as Node).set(&"high_contrast_mode", true)
	var plate: Rect2 = TutorialStage.word_plate(box)
	(settings[0] as Node).set(&"high_contrast_mode", false)
	FontScale.stop(settings)
	assert_eq(plate, box, "its own box, which nothing else stands in")


# ----------------------------------------------------------------------------
# 6. What the pointer lines of a wide window keep off
# ----------------------------------------------------------------------------

## The same while the picture plays as when it rests, so no line comes and goes.
func test_the_lines_plan_is_the_same_while_it_plays() -> void:
	var kinds: Array[StringName] = [&"adder", &"multiplier", &"subtractor", &"divider", &"source", &"collector"]
	_stage.size = Vector2(700.0, 420.0)
	for demo: Dictionary in PictureTest.all_demos():
		_stage.show_run(demo["run"], true, 0.0, kinds, demo["before"])
		var words: Array[Rect2] = _stage.word_boxes()
		var pieces: Array[Rect2] = _stage.piece_boxes()
		var places: Array[Array] = []
		for kind: StringName in kinds:
			places.append(_stage.places_of(kind))
		_stage.finish()
		assert_eq(_stage.word_boxes(), words, "%s: its words" % demo["where"])
		assert_eq(_stage.piece_boxes(), pieces, "%s: its pieces" % demo["where"])
		for index: int in kinds.size():
			assert_eq(_stage.places_of(kinds[index]), places[index], "%s: %s" % [demo["where"], kinds[index]])
			assert_eq(_stage.places_of(kinds[index], 0, true), places[index], "%s: %s at rest" % [demo["where"], kinds[index]])
