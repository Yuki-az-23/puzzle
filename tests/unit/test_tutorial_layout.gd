extends "res://tests/test_base.gd"
## Where everything on the tutorial's card stands (src/ui/tutorial_layout.gd;
## audit design 2026-12-22, section C): the plan itself, with made-up sizes:
## what gives way in which order, the two columns of a sideways phone, a card
## that stands beside the control it talks about, the gap between two lines
## of buttons, right to left. Every step of every level on the real card:
## tests/ui/test_tutorial_card_smoke.gd (it needs the live scene tree).

const TutorialLayout := preload("res://src/ui/tutorial_layout.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const REACH: float = 5.0


## What the card is asked for, with simple rules: a caption of `letters`
## letters half as wide as high, a picture of `grid` cells.
func _ask(view: Vector2, form: StringName, changes: Dictionary = {}) -> Dictionary:
	var letters: float = changes.get("letters", 40.0)
	var grid: Vector2 = changes.get("grid", Vector2(5.0, 3.0))
	var text: Array[float] = [56.0, 60.0, 73.0, 77.0]
	text.assign(changes.get("texts", text))
	var ask: Dictionary = {
		"view": view, "form": form, "scale": 1.0, "pad": 13.0, "reach": REACH, "title": 20.0,
		"top": 30, "step": 2, "comfort": 24 if form == UiStyle.FORM_UPRIGHT else 22, "floor": 18 if form == UiStyle.FORM_UPRIGHT else 16,
		"last": 18 if form == UiStyle.FORM_UPRIGHT else 16,
		"caption": func(width: float, font: int) -> Dictionary:
			var lines: int = ceili(letters * float(font) * 0.5 / width)
			return {"height": float(lines * font) * 1.5, "lines": lines, "fits": float(font) * 6.0 <= width},
		"picture": func(box: Vector2) -> Dictionary:
			var cell: float = clampf(floorf(minf(box.x / grid.x, (box.y - 20.0) / grid.y)), 18.0, 72.0)
			return {"cell": cell, "height": cell * grid.y + 20.0},
		"control": func(_width: float) -> Vector2: return Vector2(80.0, 60.0),
		"pips": func(width: float) -> Vector2: return Vector2(220.0 if width >= 220.0 else 136.0, 44.0),
		"buttons": func(share: float) -> Array[Vector2]:
			var sizes: Array[Vector2] = []
			for wide: float in text:
				sizes.append(Vector2(wide * share, 44.0))
			return sizes,
		"next": 150.0, "target": Rect2(), "rtl": false,
	}
	if form == UiStyle.FORM_LANDSCAPE:
		ask["comfort"] = 30
	for key: String in changes:
		if ask.has(key):
			ask[key] = changes[key]
	return ask


## Every part of `plan` in the window's own pixels, by name.
static func _parts(plan: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var at: Vector2 = (plan["panel"] as Rect2).position
	for part: String in ["title", "caption", "picture", "pips"]:
		var rect: Rect2 = plan[part]
		if rect.has_area():
			out[part] = Rect2(rect.position + at, rect.size)
	var buttons: Array = plan["buttons"]
	for index: int in buttons.size():
		var rect: Rect2 = buttons[index]
		out[["skip", "back", "replay", "next"][index]] = Rect2(rect.position + at, rect.size)
	return out


## The rules every plan keeps: the card inside the window, every part inside
## the card, no part over another.
func _check_plan(plan: Dictionary, view: Vector2, where: String) -> void:
	var panel: Rect2 = plan["panel"]
	assert_true(Rect2(Vector2.ZERO, view).encloses(panel), "%s: the card %s is inside the window" % [where, panel])
	var parts: Dictionary = _parts(plan)
	for part: String in parts:
		assert_true(panel.grow(0.5).encloses(parts[part]), "%s: %s %s is on the card %s" % [where, part, parts[part], panel])
	var names: Array = parts.keys()
	for a: int in names.size():
		for b: int in range(a + 1, names.size()):
			var first: Rect2 = parts[names[a]]
			assert_false(first.grow(-0.5).intersects(parts[names[b]]), "%s: %s %s and %s %s" % [where, names[a], first, names[b], parts[names[b]]])


# ----------------------------------------------------------------------------
# 1. The plan: upright
# ----------------------------------------------------------------------------

func test_upright_the_card_is_as_tall_as_it_needs() -> void:
	var view: Vector2 = Vector2(402.0, 679.0)
	var plan: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_UPRIGHT))
	_check_plan(plan, view, "upright")
	var panel: Rect2 = plan["panel"]
	assert_eq(panel.position.x, TutorialLayout.EDGE)
	assert_eq(panel.size.x, view.x - 2.0 * TutorialLayout.EDGE, "the window's width less 8 on each side")
	assert_eq(panel.end.y, view.y - TutorialLayout.EDGE, "it stands at the bottom, so the buttons stay under the thumb")
	assert_true(panel.size.y < view.y - 100.0, "no taller than it needs (%.0f)" % panel.size.y)
	assert_eq(plan["cell"], 72.0, "the picture as wide as the card")
	assert_eq(plan["font"], 30, "the caption at its full size")
	var parts: Dictionary = _parts(plan)
	var from: float = -1.0
	for part: String in ["title", "caption", "picture", "pips", "skip"]:
		assert_true((parts[part] as Rect2).position.y >= from, "%s follows from top to bottom" % part)
		from = (parts[part] as Rect2).end.y
	for button: String in ["back", "replay", "next"]:
		assert_eq((parts[button] as Rect2).position.y, (parts["skip"] as Rect2).position.y, "one line of buttons")
	assert_near((parts["next"] as Rect2).end.x, panel.end.x - 13.0, "Next takes what is left of the line", 0.5)


## C1: the card covers the HUD first, then the caption steps down, then the
## title goes, and only then the cell gets smaller.
func test_what_gives_way_upright() -> void:
	var seen: Array[String] = []
	var cell_before: float = 100.0
	for height: float in range(700, 260, -5):
		var view: Vector2 = Vector2(402.0, height)
		var plan: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_UPRIGHT, {"letters": 60.0}))
		if not bool(plan["fits"]):
			break
		_check_plan(plan, view, "%.0f high" % height)
		var titled: bool = (plan["title"] as Rect2).has_area()
		var state: String = "small cell" if float(plan["cell"]) < TutorialLayout.GOAL else ("no title" if not titled else ("small caption" if int(plan["font"]) < 24 else "comfortable"))
		if seen.is_empty() or seen[seen.size() - 1] != state:
			seen.append(state)
		assert_true(float(plan["cell"]) <= cell_before + 0.5 or state != "small cell", "%.0f high: the cell never grows as the window shrinks" % height)
		cell_before = plan["cell"]
		if state == "small cell":
			assert_eq(plan["font"], 18, "%.0f high: the caption is at its least before the cell gives way" % height)
			assert_false(titled, "%.0f high: and the title is gone" % height)
	assert_eq(seen, ["comfortable", "small caption", "no title", "small cell"] as Array[String])


## A caption a little smaller that needs a line less reads better than a
## large one with a word or two alone on its last line; under its comfortable
## size it only goes where room is short.
func test_a_caption_gives_a_little_for_a_line_less() -> void:
	var view: Vector2 = Vector2(402.0, 679.0)
	# 360 px of words: 26 letters need 390 px at 30, 364 at 28, 338 at 26.
	var plan: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_UPRIGHT, {"letters": 26.0}))
	_check_plan(plan, view, "26 letters")
	assert_eq(plan["font"], 26, "one line at 26 px, not two at 30")
	assert_eq(plan["cell"], 72.0)
	# 31 letters need 372 px at 24: two lines at every comfortable size.
	assert_eq(TutorialLayout.plan(_ask(view, UiStyle.FORM_UPRIGHT, {"letters": 31.0}))["font"], 30, "no smaller size in reach helps: the largest")
	# The same on a card with the words alone, and sideways.
	var words: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_UPRIGHT, {"letters": 26.0, "picture": Callable(), "control": Callable()}))
	assert_eq(words["font"], 26, "words alone")
	var side: Dictionary = TutorialLayout.plan(_ask(Vector2(752.0, 290.0), UiStyle.FORM_SIDEWAYS, {"letters": 26.0, "grid": Vector2(5.0, 3.0)}))
	_check_plan(side, Vector2(752.0, 290.0), "sideways")
	assert_true(int(side["font"]) >= 22 and side["fits"], "sideways: %d px" % side["font"])


func test_a_picture_as_wide_as_the_card_is_large_enough() -> void:
	# Seven columns in 280 px give 40 at most: the caption does not shrink
	# for a cell the window's width cannot give.
	var plan: Dictionary = TutorialLayout.plan(_ask(Vector2(322.0, 640.0), UiStyle.FORM_UPRIGHT, {"grid": Vector2(7.0, 3.0)}))
	assert_eq(plan["cell"], 40.0)
	assert_true(int(plan["font"]) >= 24, "the caption keeps its size (%d)" % plan["font"])


## C9: at least 10 points between two lines of buttons, focus ring included.
func test_two_lines_of_buttons_keep_apart() -> void:
	for texts: Array in [[110.0, 60.0, 100.0, 77.0], [120.0, 70.0, 130.0, 90.0]]:
		var view: Vector2 = Vector2(360.0, 640.0)
		var plan: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_UPRIGHT, {"texts": texts}))
		_check_plan(plan, view, str(texts))
		var parts: Dictionary = _parts(plan)
		assert_eq(plan["button_lines"], 2, str(texts))
		assert_true((parts["next"] as Rect2).position.y > (parts["skip"] as Rect2).end.y, "Next is on the second line")
		assert_true((parts["next"] as Rect2).position.y - REACH - (parts["skip"] as Rect2).end.y >= 10.0,
			"%s: %.0f px between the lines" % [texts, (parts["next"] as Rect2).position.y - (parts["skip"] as Rect2).end.y])
		assert_near((parts["next"] as Rect2).end.x, (plan["panel"] as Rect2).end.x - 13.0, "the last line is as wide as the card", 0.5)


# ----------------------------------------------------------------------------
# 1. The plan: sideways
# ----------------------------------------------------------------------------

func test_sideways_the_picture_leads_and_the_words_follow() -> void:
	var view: Vector2 = Vector2(752.0, 290.0)
	var plan: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_SIDEWAYS))
	_check_plan(plan, view, "sideways")
	var panel: Rect2 = plan["panel"]
	assert_eq(panel, Rect2(Vector2.ZERO, view).grow(-TutorialLayout.EDGE), "the card is the window less 8 all round")
	var parts: Dictionary = _parts(plan)
	var picture: Rect2 = parts["picture"]
	assert_near(picture.size.y, panel.size.y - 26.0, "the picture is as tall as the card", 0.5)
	for part: String in ["title", "caption", "pips", "skip", "back", "replay", "next"]:
		assert_true((parts[part] as Rect2).position.x >= picture.end.x, "%s stands beside the picture" % part)
	for button: String in ["skip", "back", "replay", "next"]:
		assert_true((parts[button] as Rect2).size.y >= 44.0, "%s is 44 high" % button)
		assert_true((parts[button] as Rect2).size.x >= 44.0, "%s is 44 wide" % button)
	assert_true(float(plan["cell"]) >= 60.0, "a large picture (%.0f)" % plan["cell"])


## Sideways the words' column always holds the row of pips: their touch
## targets do not shrink (six steps on the smallest phone).
func test_sideways_the_words_have_room_for_the_pips() -> void:
	var plan: Dictionary = TutorialLayout.plan(_ask(Vector2(568.0, 270.0), UiStyle.FORM_SIDEWAYS, {
		"grid": Vector2(7.0, 3.0), "texts": [40.0, 44.0, 50.0, 60.0], "letters": 20.0,
		"pips": func(_width: float) -> Vector2: return Vector2(264.0, 44.0),
	}))
	_check_plan(plan, Vector2(568.0, 270.0), "six pips")
	assert_near((plan["pips"] as Rect2).size.x, 264.0, "the row keeps its width")
	assert_true(plan["fits"], "the card holds the step")


## A place beside a control that is narrower than the row of pips is no
## place for the card.
func test_no_card_beside_a_control_narrower_than_its_pips() -> void:
	var view: Vector2 = Vector2(568.0, 270.0)
	var changes: Dictionary = {"picture": Callable(), "letters": 20.0, "texts": [40.0, 40.0, 44.0, 60.0],
		"target": Rect2(4.0, 60.0, 290.0, 60.0),
		"pips": func(_width: float) -> Vector2: return Vector2(264.0, 44.0)}
	var plan: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_SIDEWAYS, changes))
	_check_plan(plan, view, "250 px beside the control")
	assert_eq(plan["stands"], &"alone", "250 px are too few for six pips")
	changes["target"] = Rect2(4.0, 60.0, 200.0, 60.0)
	var beside: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_SIDEWAYS, changes))
	_check_plan(beside, view, "340 px beside the control")
	assert_eq(beside["stands"], &"right", "340 px are enough")


## The small picture of a control cannot get narrower than the control's
## parts: the caption gives way instead. With no room for it at all the
## words stand alone.
func test_the_small_picture_of_a_control_is_whole() -> void:
	var view: Vector2 = Vector2(568.0, 270.0)
	var needs: Vector2 = Vector2(200.0, 60.0)
	var changes: Dictionary = {"picture": Callable(), "letters": 48.0,
		"control": func(_width: float) -> Vector2: return needs}
	var plan: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_SIDEWAYS, changes))
	_check_plan(plan, view, "a control 200 px wide")
	assert_true(plan["fits"] and (plan["picture"] as Rect2).size.x >= needs.x, "the picture is whole (%s)" % plan["picture"])
	needs = Vector2(420.0, 60.0)
	changes["control"] = func(_width: float) -> Vector2: return Vector2(420.0, 60.0)
	var alone: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_SIDEWAYS, changes))
	_check_plan(alone, view, "a control 420 px wide")
	assert_true(alone["fits"] and not (alone["picture"] as Rect2).has_area(), "no room for the picture: the words alone (%s)" % alone["picture"])
	assert_eq(alone["stands"], &"alone")


## Long button words (Russian, Dutch) do not take the picture's width: the
## buttons go on two lines beside a picture that needs it, and only there.
func test_sideways_two_lines_of_buttons_make_room_for_the_picture() -> void:
	var view: Vector2 = Vector2(667.0, 325.0)
	var texts: Array = [118.0, 73.0, 83.0, 107.0]
	var wide: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_SIDEWAYS, {"grid": Vector2(7.0, 3.0), "texts": texts}))
	_check_plan(wide, view, "seven columns")
	assert_true(wide["fits"])
	assert_eq(wide["button_lines"], 2)
	assert_true(float(wide["cell"]) >= 44.0, "seven columns get their 44 points (%.0f)" % wide["cell"])
	var narrow: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_SIDEWAYS, {"grid": Vector2(3.0, 3.0), "texts": texts}))
	_check_plan(narrow, view, "three columns")
	assert_eq(narrow["button_lines"], 1, "a picture with room enough leaves the buttons on one line")
	assert_eq(narrow["cell"], 72.0)


func test_sideways_right_to_left_is_the_mirror() -> void:
	var view: Vector2 = Vector2(752.0, 290.0)
	var left: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_SIDEWAYS))
	var right: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_SIDEWAYS, {"rtl": true}))
	var width: float = (left["panel"] as Rect2).size.x
	for part: String in ["title", "caption", "picture", "pips"]:
		var there: Rect2 = left[part]
		assert_near((right[part] as Rect2).position.x, width - there.end.x, part, 0.01)
	for index: int in 4:
		assert_near((right["buttons"][index] as Rect2).position.x, width - (left["buttons"][index] as Rect2).end.x, "button %d" % index, 0.01)


# ----------------------------------------------------------------------------
# 1. The plan: beside a control (C3)
# ----------------------------------------------------------------------------

func _no_picture(target: Rect2, more: Dictionary = {}) -> Dictionary:
	var changes: Dictionary = {"picture": Callable(), "target": target}
	changes.merge(more)
	return changes


## Upright the card stands above or under the control, sideways beside it;
## its frame is whole, inside the window and not under the card.
func test_the_card_stands_aside() -> void:
	var cases: Array[Dictionary] = [
		{"view": Vector2(402.0, 679.0), "form": UiStyle.FORM_UPRIGHT, "target": Rect2(220.0, 600.0, 150.0, 60.0), "stands": &"above"},
		{"view": Vector2(402.0, 679.0), "form": UiStyle.FORM_UPRIGHT, "target": Rect2(20.0, 60.0, 360.0, 30.0), "stands": &"below"},
		{"view": Vector2(752.0, 290.0), "form": UiStyle.FORM_SIDEWAYS, "target": Rect2(600.0, 200.0, 140.0, 60.0), "stands": &"left"},
		{"view": Vector2(752.0, 290.0), "form": UiStyle.FORM_SIDEWAYS, "target": Rect2(4.0, 100.0, 130.0, 40.0), "stands": &"right"},
		{"view": Vector2(1280.0, 720.0), "form": UiStyle.FORM_LANDSCAPE, "target": Rect2(560.0, 640.0, 170.0, 60.0), "stands": &"above"},
	]
	for case: Dictionary in cases:
		var view: Vector2 = case["view"]
		var target: Rect2 = case["target"]
		var plan: Dictionary = TutorialLayout.plan(_ask(view, case["form"], _no_picture(target)))
		var where: String = "%s %s" % [case["form"], case["stands"]]
		_check_plan(plan, view, where)
		assert_eq(plan["stands"], case["stands"], where)
		var frame: Rect2 = plan["frame"]
		assert_true(frame.encloses(target), "%s: the frame %s goes round the control" % [where, frame])
		assert_true(Rect2(Vector2.ZERO, view).encloses(frame), "%s: the frame %s is whole" % [where, frame])
		assert_false(frame.intersects(plan["panel"]), "%s: the card %s keeps off the frame" % [where, plan["panel"]])
		assert_false((plan["picture"] as Rect2).has_area(), "%s: no picture of its own" % where)


## The frame keeps FRAME_EDGE to every edge of the window (round corners of a
## phone cut what lies there) and hugs the control tighter on that side; on
## the others it stands as far out as ever. It never cuts into the control.
func test_the_frame_keeps_off_the_window_s_edges() -> void:
	var view: Vector2 = Vector2(752.0, 290.0)
	# The gauge at the bottom left (level 35), with the air of a readout.
	assert_eq(TutorialLayout.frame_of(Rect2(5.0, 241.0, 241.0, 44.0), view), Rect2(2.0, 237.0, 248.0, 51.0), "bottom left")
	assert_eq(TutorialLayout.frame_of(Rect2(600.0, 6.0, 146.0, 40.0), view), Rect2(596.0, 2.0, 154.0, 48.0), "top right")
	assert_eq(TutorialLayout.frame_of(Rect2(300.0, 100.0, 80.0, 40.0), view), Rect2(296.0, 96.0, 88.0, 48.0), "in the middle: as before")
	var flush: Rect2 = Rect2(0.0, 100.0, 80.0, 40.0)
	assert_true(TutorialLayout.frame_of(flush, view).encloses(flush), "a control on the edge is still whole in its frame")


## No room beside the control: no frame, and a small picture on the card.
func test_no_room_aside_shows_a_small_picture() -> void:
	var view: Vector2 = Vector2(320.0, 460.0)
	var plan: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_UPRIGHT, _no_picture(Rect2(20.0, 180.0, 280.0, 100.0))))
	_check_plan(plan, view, "no room")
	assert_eq(plan["stands"], &"alone")
	assert_false((plan["frame"] as Rect2).has_area(), "no frame is drawn under the card")
	assert_true((plan["picture"] as Rect2).size.y >= 60.0, "the control's small picture is on the card")
	# The same for a control that is not on the screen, or half out of it.
	for target: Rect2 in [Rect2(300.0, 100.0, 80.0, 40.0), Rect2()]:
		var gone: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_UPRIGHT, _no_picture(target)))
		assert_false((gone["frame"] as Rect2).has_area(), str(target))
		assert_true((gone["picture"] as Rect2).size.y >= 60.0, str(target))


## A demo step that names a control ([pulse:]) keeps its picture; the
## control gets its frame only where the card leaves it free.
func test_a_demo_frames_a_control_only_outside_the_card() -> void:
	var view: Vector2 = Vector2(402.0, 900.0)
	var free: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_UPRIGHT, {"target": Rect2(100.0, 40.0, 100.0, 50.0)}))
	assert_true((free["frame"] as Rect2).has_area(), "the control is above the card")
	assert_true((free["picture"] as Rect2).has_area())
	var hidden: Dictionary = TutorialLayout.plan(_ask(view, UiStyle.FORM_UPRIGHT, {"target": Rect2(100.0, 820.0, 100.0, 50.0)}))
	assert_false((hidden["frame"] as Rect2).has_area(), "the card stands on it")


# ----------------------------------------------------------------------------
# 1. The pointer lines of a wide window (C4)
# ----------------------------------------------------------------------------

func test_a_line_that_would_cross_a_word_is_not_drawn() -> void:
	var frame: Rect2 = Rect2(300.0, 300.0, 60.0, 60.0)
	var line: PackedVector2Array = TutorialLayout.pointer_line(Vector2(120.0, 100.0), frame, [Rect2(0.0, 40.0, 500.0, 50.0)] as Array[Rect2])
	assert_eq(line.size(), 2)
	if line.size() == 2:
		assert_eq(line[0], Vector2(120.0, 100.0))
		assert_true(line[1].y <= frame.position.y and line[1].x >= frame.position.x and line[1].x <= frame.end.x, "it ends at the top of the frame (%s)" % line[1])
	assert_true(TutorialLayout.pointer_line(Vector2(120.0, 100.0), frame, [Rect2(180.0, 180.0, 60.0, 30.0)] as Array[Rect2]).is_empty(), "a word is in the way")
	assert_true(TutorialLayout.pointer_line(Vector2(120.0, 296.0), frame, [] as Array[Rect2]).is_empty(), "nothing to draw beside it")


## One word with a line and the next without reads like a mistake.
func test_every_named_piece_has_its_line_or_none_has() -> void:
	var starts: Array[Vector2] = [Vector2(120.0, 100.0), Vector2(320.0, 100.0)]
	var named: Array[Rect2] = [Rect2(100.0, 300.0, 60.0, 60.0), Rect2(300.0, 300.0, 60.0, 60.0)]
	var none: Array[Rect2] = []
	assert_eq(TutorialLayout.pointer_lines(starts, named, none, none).size(), 2)
	assert_eq(TutorialLayout.pointer_lines(starts, named, none, named).size(), 2, "the named pieces are not in their own way")
	assert_true(TutorialLayout.pointer_lines(starts, named, [Rect2(290.0, 180.0, 60.0, 20.0)] as Array[Rect2], none).is_empty(), "a word is in the way of the second")
	assert_true(TutorialLayout.pointer_lines(starts, named, none, [Rect2(290.0, 180.0, 60.0, 60.0)] as Array[Rect2]).is_empty(), "another piece is in the way of the second")
	var one_word: Array[Vector2] = [Vector2(220.0, 100.0), Vector2(220.0, 100.0)]
	assert_eq(TutorialLayout.pointer_lines(one_word, named, none, named).size(), 2, "one word for two pieces")
	var many: Array[Vector2] = []
	var pieces: Array[Rect2] = []
	for index: int in TutorialLayout.LINES_MOST + 1:
		many.append(Vector2(50.0 + 100.0 * index, 100.0))
		pieces.append(Rect2(20.0 + 100.0 * index, 300.0, 60.0, 60.0))
	assert_true(TutorialLayout.pointer_lines(many, pieces, none, none).is_empty(), "too many lines at once")


func test_two_lines_never_cross() -> void:
	var none: Array[Rect2] = []
	var named: Array[Rect2] = [Rect2(100.0, 300.0, 60.0, 60.0), Rect2(300.0, 300.0, 60.0, 60.0)]
	assert_true(TutorialLayout.pointer_lines([Vector2(340.0, 100.0), Vector2(120.0, 100.0)] as Array[Vector2], named, none, none).is_empty())
	assert_true(TutorialLayout.lines_cross(Vector2(0.0, 0.0), Vector2(10.0, 10.0), Vector2(10.0, 0.0), Vector2(0.0, 10.0)))
	assert_false(TutorialLayout.lines_cross(Vector2(0.0, 0.0), Vector2(0.0, 10.0), Vector2(5.0, 0.0), Vector2(5.0, 10.0)))
	assert_false(TutorialLayout.lines_cross(Vector2(0.0, 0.0), Vector2(4.0, 4.0), Vector2(10.0, 0.0), Vector2(6.0, 4.0)), "they stop before they meet")
