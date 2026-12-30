extends RefCounted
## What every step of a tutorial keeps on its card (audit design 2026-12-22,
## section C), asked of a live TutorialPlayer: used by
## tests/ui/test_tutorial_card_smoke.gd (every step of every level on the
## phone windows) and by tests/ui/test_hud_layout_smoke.gd on the real board.
##
##     const TutorialCard := preload("res://tests/tutorial_card.gd")
##     var problems: PackedStringArray = TutorialCard.problems(player)
##     var cell: float = TutorialCard.cell_points(player, Vector2(402, 679))

const TutorialPlayer := preload("res://src/ui/tutorial_player.gd")
const TutorialLayout := preload("res://src/ui/tutorial_layout.gd")
const TutorialStage := preload("res://src/ui/tutorial_stage.gd")
const TutorialCaption := preload("res://src/ui/tutorial_caption.gd")
const TutorialPicture := preload("res://src/ui/tutorial_picture.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## The least caption, by form (C1).
const LEAST_CAPTION: Dictionary = {
	UiStyle.FORM_UPRIGHT: 18, UiStyle.FORM_SIDEWAYS: 16, UiStyle.FORM_LANDSCAPE: 18,
}
const TOUCH: float = 43.5
const BUTTONS: Array[String] = ["SkipButton", "BackButton", "ReplayButton", "NextButton"]
## The windows of the work order (points), and the least cell of any
## picture there, in points, at font scale 1.0 in English.
const LEAST_CELLS: Dictionary[Vector2, float] = {
	Vector2(402.0, 679.0): 44.0, Vector2(390.0, 664.0): 44.0, Vector2(412.0, 795.0): 44.0, Vector2(360.0, 640.0): 44.0,
	Vector2(375.0, 553.0): 40.0, Vector2(320.0, 460.0): 30.0,
	Vector2(752.0, 290.0): 36.0, Vector2(844.0, 390.0): 36.0, Vector2(870.0, 350.0): 36.0, Vector2(740.0, 300.0): 36.0,
	Vector2(667.0, 325.0): 36.0, Vector2(568.0, 270.0): 28.0,
}
## The least at any font scale and in any language.
const LEAST_EVER: float = 24.0


## The form a phone's window of `points` has.
static func form_of(points: Vector2) -> StringName:
	return UiStyle.FORM_UPRIGHT if points.y > points.x else UiStyle.FORM_SIDEWAYS


## The size the game is laid out at in a phone's window of `points`.
static func view_of(points: Vector2) -> Vector2:
	return Vector2(UiStyle.content_base_size(points, 1.0, form_of(points)))


## The cell of the step's picture in points of a window of `points`; 0 for a
## step without a demonstration.
static func cell_points(player: TutorialPlayer, points: Vector2) -> float:
	if player.current_step() == null or player.current_step().demo == null:
		return 0.0
	return player.get_stage().cell_size() * points.x / player.size.x


## Everything that is wrong with the step on screen; empty when it is right.
static func problems(player: TutorialPlayer) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var plan: Dictionary = player.layout_plan()
	if not bool(plan["fits"]):
		out.append("the card does not hold the step")
	var window: Rect2 = Rect2(Vector2.ZERO, player.size)
	var panel: Control = player.get_node("Panel") as Control
	var card: Rect2 = Rect2(panel.position, panel.size)
	if not window.grow(0.5).encloses(card):
		out.append("the card %s leaves the window %s" % [card, window.size])
	_check_parts(player, panel, out)
	_check_caption(player, out)
	_check_picture(player, out)
	_check_frame(player, card, out)
	_check_control(player, out)
	_check_lines(player, out)
	return out


## The card's visible parts by name, on the card.
static func parts(player: TutorialPlayer) -> Dictionary[String, Rect2]:
	var out: Dictionary[String, Rect2] = {}
	var panel: Control = player.get_node("Panel") as Control
	for part_name: String in ["Title", "Caption", "Stage", "StepProgress"] + BUTTONS:
		var part: Control = panel.get_node(part_name) as Control
		if part.visible:
			out[part_name] = Rect2(part.position, part.size)
	return out


static func _check_parts(player: TutorialPlayer, panel: Control, out: PackedStringArray) -> void:
	var card: Rect2 = Rect2(Vector2.ZERO, panel.size).grow(0.5)
	var rects: Dictionary[String, Rect2] = parts(player)
	var names: Array[String] = rects.keys()
	for a: int in names.size():
		var rect: Rect2 = rects[names[a]]
		if not card.encloses(rect):
			out.append("%s %s is off the card %s" % [names[a], rect, panel.size])
		for b: int in range(a + 1, names.size()):
			if rect.grow(-0.5).intersects(rects[names[b]]):
				out.append("%s %s and %s %s" % [names[a], rect, names[b], rects[names[b]]])
	# C9: two buttons never come closer than the gap, focus ring included.
	var reach: float = float(UiStyle.BORDER_FOCUS + UiStyle.FOCUS_GAP)
	for part_name: String in BUTTONS:
		if not rects.has(part_name):
			out.append("no %s" % part_name)
			continue
		var button: Button = panel.get_node(part_name) as Button
		var needs: Vector2 = button.get_combined_minimum_size()
		if button.size.x < needs.x - 0.5 or button.size.y < needs.y - 0.5:
			out.append("%s %s is smaller than its words need %s" % [part_name, button.size, needs])
		if button.size.x < TOUCH or button.size.y < TOUCH:
			out.append("%s %s is under 44 px" % [part_name, button.size])
		if button.get_theme_font_size(&"font_size") < UiStyle.MIN_TEXT_PX:
			out.append("%s has words of %d px" % [part_name, button.get_theme_font_size(&"font_size")])
		if part_name != "NextButton" and rects.has("NextButton"):
			var next: Rect2 = rects["NextButton"]
			var rect: Rect2 = rects[part_name]
			if next.position.y >= rect.end.y - 0.5 and next.position.y - reach - rect.end.y < 9.5:
				out.append("%s is only %.0f px above Next's focus ring" % [part_name, next.position.y - reach - rect.end.y])
	var title: Label = panel.get_node("Title") as Label
	if title.visible:
		var wide: float = title.get_theme_font(&"font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, title.get_theme_font_size(&"font_size")).x
		if wide > title.size.x + 0.5:
			out.append("the level's name '%s' is cut" % title.text)


## C8 and C1: every word inside the caption's own box, no smaller than the
## form's least size.
static func _check_caption(player: TutorialPlayer, out: PackedStringArray) -> void:
	var caption: TutorialCaption = player.get_caption()
	var least: int = LEAST_CAPTION[UiStyle.form()]
	if caption.font_pixels() < least:
		out.append("the caption has %d px, at least %d" % [caption.font_pixels(), least])
	var box: Rect2 = Rect2(Vector2.ZERO, caption.size).grow(1.0)
	for rect: Rect2 in caption.word_rects():
		if not box.encloses(rect):
			out.append("a word %s runs out of the caption %s" % [rect, caption.size])


## Everything the picture draws is inside the picture's box.
static func _check_picture(player: TutorialPlayer, out: PackedStringArray) -> void:
	var stage: TutorialStage = player.get_stage()
	if not stage.visible:
		return
	var box: Rect2 = Rect2(Vector2.ZERO, stage.size).grow(1.0)
	for part: Dictionary in stage.drawn_parts():
		if not box.encloses(part["rect"]):
			out.append("the picture's %s %s runs out of its box %s" % [part["is"], part["rect"], stage.size])
	# C5: at rest every piece the step is about has its frame.
	var about: int = stage._subjects.size()
	if stage.frames().size() != about:
		out.append("%d frames for %d pieces" % [stage.frames().size(), about])


## C3: the frame round a control is whole, on the screen and off the card.
static func _check_frame(player: TutorialPlayer, card: Rect2, out: PackedStringArray) -> void:
	var frame: Rect2 = player.control_frame()
	if not frame.has_area():
		return
	if not Rect2(Vector2.ZERO, player.size).grow(0.01).encloses(frame):
		out.append("the control's frame %s leaves the window" % frame)
	var window: Rect2 = Rect2(Vector2.ZERO, player.size).grow(-TutorialLayout.FRAME_EDGE + 0.01)
	if window.encloses(player.named_rect()) and not window.encloses(frame):
		out.append("the control's frame %s is nearer than %.0f px to the window's edge" % [frame, TutorialLayout.FRAME_EDGE])
	if frame.intersects(card):
		out.append("the control's frame %s and the card %s" % [frame, card])


## C3: a step that is only about a control shows it: the frame round its live
## place, else its small picture on the card, never both and never neither.
static func _check_control(player: TutorialPlayer, out: PackedStringArray) -> void:
	var point: StringName = player.named_control()
	if point == &"" or player.current_step().demo != null:
		return
	var frame: Rect2 = player.control_frame()
	var pictured: bool = player.get_stage().visible and player.get_stage().shown_control() == point
	if frame.has_area() == pictured:
		out.append("the control '%s' has %s" % [point, "a frame and a small picture" if pictured else "neither a frame nor a small picture"])
	if frame.has_area() and not frame.grow(0.5).encloses(player.named_rect().intersection(Rect2(Vector2.ZERO, player.size))):
		out.append("the frame %s is not round '%s' %s" % [frame, point, player.named_rect()])


## C4: no pointer line on a phone; elsewhere every piece the caption names has
## its line or none has, and no line crosses a word, a number or a piece.
static func _check_lines(player: TutorialPlayer, out: PackedStringArray) -> void:
	var lines: Array[Dictionary] = player.pointer_lines()
	if lines.is_empty():
		return
	if UiStyle.form() == UiStyle.FORM_SIDEWAYS or player.size.x < 600.0:
		out.append("%d pointer lines on a phone" % lines.size())
	var stage: TutorialStage = player.get_stage()
	var named: int = 0
	var seen: Dictionary[StringName, int] = {}
	for kind: StringName in TutorialPicture.caption_kinds(player.get_caption().words()):
		var nth: int = seen.get(kind, 0)
		seen[kind] = nth + 1
		named += stage.places_of(kind, nth, true).size()
	if lines.size() != named:
		out.append("%d pointer lines for %d named pieces" % [lines.size(), named])
	var panel: Control = player.get_node("Panel") as Control
	var words: Array[Rect2] = []
	for rect: Rect2 in player.get_caption().word_rects():
		words.append(Rect2(rect.position + player.get_caption().position + panel.position, rect.size))
	for part: Dictionary in stage.drawn_parts():
		if [&"count", &"label", &"combo", &"trail", &"gauge_name", &"note"].has(part["is"]):
			words.append(Rect2((part["rect"] as Rect2).position + stage.position + panel.position, (part["rect"] as Rect2).size))
	for piece: Rect2 in stage.piece_boxes():
		words.append(Rect2(piece.position + stage.position + panel.position, piece.size))
	for line: Dictionary in lines:
		for word: Rect2 in words:
			if TutorialLayout.crosses(line["from"], line["to"], word):
				out.append("the line from %s to %s crosses %s" % [line["from"], line["to"], word])
