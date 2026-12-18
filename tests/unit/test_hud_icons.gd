extends "res://tests/test_base.gd"
## HudIcons (src/ui/hud_icons.gd): the HUD's icons drawn in code. Every id
## gives at least one polyline inside its rect, an unknown id gives nothing
## (and no error), the strokes never depend on where the rect is (a rect and
## its twin mirrored across a view give the same picture, never a flipped
## one: arrows that mean time are not mirrored in Hebrew), and attach() makes
## a plain button an icon button that keeps its accessible name.
##
## THE BOX (HudIcons' header): no detail finer than the stroke, and one
## optical size. box_faults() measures an icon in the unit square:
##   gap     sample points every SAMPLE_STEP along the strokes, and the dots.
##           Two of them nearer than MIN_GAP_STROKES strokes (centre line to
##           centre line; a dot counts from where it is wider than a stroke)
##           are a fault unless they belong to one joint: the way from one
##           to the other along the strokes is at most JOINT_RATIO times
##           their distance. So strokes that meet at 37 degrees or more
##           pass, and a narrow channel between strokes does not, whether
##           they are joined somewhere far off or not at all.
##   centre  the middle of the box round the centre lines and the dots is
##           within CENTRE_REACH of (0.5, 0.5).
##   extent  that box's longer side is EXTENT_MIN to EXTENT_MAX.
## BOX_EXCEPTIONS lists the one id that does not hold it, on purpose.

const HudIcons := preload("res://src/ui/hud_icons.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## The icon that breaks THE BOX on purpose: hint, the bulb, whose two base
## lines and neck run together. The owner keeps the bulb as it is
## (2026-12-03), so it is the one deliberate exception; settings, the gear
## of the same audit, was redrawn as two slider tracks the same day and
## holds THE BOX. test_box_exceptions_are_exactly_hint fails when this list
## changes, and test_exceptions_still_break_the_box fails when the bulb is
## redrawn and left here. Every other id must hold THE BOX.
const BOX_EXCEPTIONS: Array[StringName] = [&"hint"]

const STROKE: float = 0.09
const MIN_GAP_STROKES: float = 2.2
const JOINT_RATIO: float = 3.0
const CENTRE_REACH: float = 0.04
const EXTENT_MIN: float = 0.56
const EXTENT_MAX: float = 0.72
const SAMPLE_STEP: float = 0.02
const UNIT: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)

const RECTS: Array[Rect2] = [Rect2(0.0, 0.0, 24.0, 24.0), Rect2(10.0, 7.0, 40.0, 40.0), Rect2(3.5, 2.0, 26.0, 18.0)]


func test_every_id_draws_inside_its_rect() -> void:
	for id: StringName in HudIcons.IDS:
		for rect: Rect2 in RECTS:
			var lines: Array[PackedVector2Array] = HudIcons.strokes(id, rect)
			var dots: Array[Vector3] = HudIcons.dots(id, rect)
			assert_true(lines.size() + dots.size() >= 1, "%s gives at least one polyline or dot" % id)
			for line: PackedVector2Array in lines:
				assert_true(line.size() >= 2, "%s: a polyline has two points or more" % id)
				for point: Vector2 in line:
					assert_true(rect.grow(0.01).has_point(point), "%s: %s inside %s" % [id, str(point), str(rect)])
			for dot: Vector3 in dots:
				assert_true(dot.z > 0.0, "%s: a dot has a radius" % id)
				assert_true(rect.grow(0.01).has_point(Vector2(dot.x - dot.z, dot.y - dot.z)) and rect.grow(0.01).has_point(Vector2(dot.x + dot.z, dot.y + dot.z)), "%s: dot %s inside %s" % [id, str(dot), str(rect)])


func test_levels_is_four_dots() -> void:
	# 2 x 2 filled dots and no outline: a grid of squares ran together into
	# one block at 22 px.
	assert_eq(HudIcons.strokes(&"levels", UNIT).size(), 0, "levels has no outline")
	var dots: Array[Vector3] = HudIcons.dots(&"levels", UNIT)
	assert_eq(dots.size(), 4)
	for dot: Vector3 in dots:
		assert_true(dot.z >= STROKE, "a dot is at least two strokes across")
	assert_eq(HudIcons.dots(&"no_such_icon", UNIT).size(), 0)
	assert_eq(HudIcons.dots(&"menu", UNIT).size(), 0, "an icon of lines has no dots")


func test_dots_move_with_the_rect_and_are_never_flipped() -> void:
	for id: StringName in HudIcons.IDS:
		var here: Array[Vector3] = HudIcons.dots(id, Rect2(12.0, 30.0, 28.0, 28.0))
		var there: Array[Vector3] = HudIcons.dots(id, Rect2(320.0, 30.0, 28.0, 28.0))
		assert_eq(there.size(), here.size())
		for index: int in mini(here.size(), there.size()):
			assert_true(there[index].is_equal_approx(here[index] + Vector3(308.0, 0.0, 0.0)), "%s: dot %d moved, not flipped" % [id, index])


func test_every_icon_holds_the_box() -> void:
	for id: StringName in HudIcons.IDS:
		if BOX_EXCEPTIONS.has(id):
			continue
		var faults: PackedStringArray = box_faults(id)
		assert_true(faults.is_empty(), "%s holds THE BOX: %s" % [id, ", ".join(faults)])


func test_box_exceptions_are_exactly_hint() -> void:
	# Nothing joins this list silently: a new icon holds THE BOX.
	assert_eq(BOX_EXCEPTIONS, [&"hint"] as Array[StringName], "the bulb is the one exception (owner 2026-12-03)")
	for id: StringName in BOX_EXCEPTIONS:
		assert_true(HudIcons.IDS.has(id), "%s is an icon" % id)


func test_exceptions_still_break_the_box() -> void:
	# Once the bulb is redrawn to hold THE BOX, take it off the list.
	for id: StringName in BOX_EXCEPTIONS:
		assert_false(box_faults(id).is_empty(), "%s is on the list because it breaks THE BOX" % id)


## settings (owner 2026-12-03): two horizontal tracks, each with one filled
## knob on it, the knobs at different places along them.
func test_settings_is_two_slider_tracks() -> void:
	var lines: Array[PackedVector2Array] = HudIcons.strokes(&"settings", UNIT)
	var dots: Array[Vector3] = HudIcons.dots(&"settings", UNIT)
	assert_eq(lines.size(), 2, "two tracks")
	assert_eq(dots.size(), 2, "two knobs")
	for index: int in mini(lines.size(), dots.size()):
		var track: PackedVector2Array = lines[index]
		assert_eq(track.size(), 2, "a track is one straight line")
		assert_near(track[0].y, track[1].y, "track %d is horizontal" % index)
		assert_near(dots[index].y, track[0].y, "knob %d sits on its track" % index)
		assert_true(dots[index].x > track[0].x and dots[index].x < track[1].x, "knob %d inside its track" % index)
		assert_true(dots[index].z >= STROKE, "knob %d is at least two strokes across" % index)
	if dots.size() == 2:
		assert_true(absf(dots[0].x - dots[1].x) >= 0.2, "the knobs stand at different places")
	assert_true(box_faults(&"settings").is_empty(), "settings holds THE BOX: %s" % ", ".join(box_faults(&"settings")))


func test_stroke_is_the_brand_weight() -> void:
	assert_near(HudIcons.STROKE_SHARE, STROKE)
	assert_near(HudIcons.stroke_width(22.0), 2.0)
	assert_near(HudIcons.stroke_width(44.0), 4.0)


func test_ends_and_joints_are_rounded() -> void:
	# A triangle: its three corners. The closing corner is both ends.
	var triangle: PackedVector2Array = HudIcons.strokes(&"play", UNIT)[0]
	var rounded: PackedVector2Array = HudIcons.round_points(triangle)
	for corner: int in 3:
		assert_true(rounded.has(triangle[corner]), "corner %d of the play triangle is rounded" % corner)
	# An arrowhead: its tip.
	var quit: Array[PackedVector2Array] = HudIcons.strokes(&"quit", UNIT)
	var head: PackedVector2Array = quit[quit.size() - 1]
	assert_eq(HudIcons.round_points(head).size(), 3, "both ends and the tip")
	# An arc's gentle steps are not joints; its ends are.
	var hook: PackedVector2Array = HudIcons.strokes(&"tutorial", UNIT)[0]
	var hook_round: PackedVector2Array = HudIcons.round_points(hook)
	assert_true(hook_round.has(hook[0]) and hook_round.has(hook[hook.size() - 1]), "both ends of the hook")
	assert_true(hook_round.size() < hook.size(), "not every step of an arc")
	assert_eq(HudIcons.round_points(PackedVector2Array()).size(), 0)


func test_restart_and_rotate_are_a_ring_round_the_middle() -> void:
	for id: StringName in [&"restart", &"rotate"]:
		var ring: PackedVector2Array = HudIcons.strokes(id, UNIT)[0]
		# All but the last point (the straight run into the arrowhead).
		for index: int in ring.size() - 1:
			assert_near(ring[index].distance_to(Vector2(0.5, 0.5)), 0.3, "%s: ring point %d" % [id, index])
		var head: PackedVector2Array = HudIcons.strokes(id, UNIT)[1]
		assert_eq(head.size(), 3)
		assert_near(head[0].distance_to(head[1]), 0.16, "%s: arrowhead arm" % id)
		assert_near(head[2].distance_to(head[1]), 0.16, "%s: arrowhead arm" % id)
		assert_true(head[1].is_equal_approx(ring[ring.size() - 1]), "%s: the head sits on the ring's end" % id)
	assert_eq(HudIcons.dots(&"rotate", UNIT).size(), 1, "rotate turns round a dot")
	assert_eq(HudIcons.dots(&"restart", UNIT).size(), 0)


func test_labelled_row_shares_one_width() -> void:
	var short: Button = Button.new()
	var long: Button = Button.new()
	HudIcons.attach_labelled(short, &"quit", "Quit")
	HudIcons.attach_labelled(long, &"settings", "Settings and more")
	var alone: float = HudIcons.labelled_size(short).x
	assert_true(HudIcons.labelled_size(long).x > alone, "a longer word needs more")
	var row: Array[Button] = [short, long]
	HudIcons.share_labelled_width(row)
	assert_near(HudIcons.labelled_size(short).x, HudIcons.labelled_size(long).x, "one width for the row")
	assert_near(HudIcons.labelled_size(short).y, HudIcons.labelled_size(long).y)
	# A freed peer is no longer counted (weak references).
	long.free()
	assert_near(HudIcons.labelled_size(short).x, alone, "the row's widest is gone")
	short.free()


func test_ids_are_the_fourteen() -> void:
	# The thirteen of the simpler start's brief and the board's Notes toggle
	# (spec 15.34, design B.3).
	assert_eq(HudIcons.IDS.size(), 14)
	for id: StringName in [&"menu", &"restart", &"settings", &"hint", &"tutorial", &"rewind", &"to_first", &"rotate", &"remove", &"skip", &"play", &"levels", &"quit", &"notes"]:
		assert_true(HudIcons.IDS.has(id), "%s is an id" % id)


func test_notes_has_strokes() -> void:
	var lines: Array[PackedVector2Array] = HudIcons.strokes(&"notes", Rect2(0.0, 0.0, 40.0, 40.0))
	assert_true(lines.size() >= 2, "notes draws a page and its lines (%d polylines)" % lines.size())


func test_unknown_id_gives_nothing() -> void:
	assert_eq(HudIcons.strokes(&"no_such_icon", Rect2(0.0, 0.0, 24.0, 24.0)).size(), 0)
	assert_eq(HudIcons.strokes(&"", Rect2(0.0, 0.0, 24.0, 24.0)).size(), 0)


func test_mirrored_twin_draws_the_same_picture() -> void:
	# A rect on the left of a 360 px view and its twin mirrored to the right:
	# the twin's strokes are the same strokes moved, never flipped.
	var view_width: float = 360.0
	for id: StringName in HudIcons.IDS:
		var rect: Rect2 = Rect2(12.0, 30.0, 28.0, 28.0)
		var twin: Rect2 = Rect2(view_width - rect.end.x, rect.position.y, rect.size.x, rect.size.y)
		var shift: Vector2 = twin.position - rect.position
		var lines: Array[PackedVector2Array] = HudIcons.strokes(id, rect)
		var twin_lines: Array[PackedVector2Array] = HudIcons.strokes(id, twin)
		assert_eq(twin_lines.size(), lines.size(), "%s: same number of polylines" % id)
		for index: int in mini(lines.size(), twin_lines.size()):
			assert_eq(twin_lines[index].size(), lines[index].size(), "%s: same points" % id)
			for point: int in mini(lines[index].size(), twin_lines[index].size()):
				assert_true(twin_lines[index][point].is_equal_approx(lines[index][point] + shift), "%s: point %d moved, not flipped" % [id, point])


func test_time_arrows_point_their_own_way() -> void:
	# Play and Skip point forward (right), Rewind and To wave 1 back (left),
	# whatever the language's direction.
	var rect: Rect2 = Rect2(0.0, 0.0, 40.0, 40.0)
	assert_true(_tip_x(HudIcons.strokes(&"play", rect)) > rect.get_center().x, "play points right")
	assert_true(_tip_x(HudIcons.strokes(&"skip", rect)) > rect.get_center().x, "skip points right")
	assert_true(_left_x(HudIcons.strokes(&"to_first", rect)) < rect.get_center().x - 8.0, "to wave 1 reaches left")
	# Rewind's arrowhead is on the left; skip's and to wave 1's triangles
	# point at their bars.
	var rewind: Array[PackedVector2Array] = HudIcons.strokes(&"rewind", rect)
	assert_true(rewind[rewind.size() - 1][1].x < rect.get_center().x, "rewind's head is on the left")
	var skip: Array[PackedVector2Array] = HudIcons.strokes(&"skip", rect)
	assert_true(skip[0][1].x > skip[0][0].x and skip[1][0].x > skip[0][1].x, "skip: the tip, then the bar, to the right")
	var first: Array[PackedVector2Array] = HudIcons.strokes(&"to_first", rect)
	assert_true(first[1][1].x < first[1][0].x and first[0][0].x < first[1][1].x, "to wave 1: the tip, then the bar, to the left")


func test_attach_makes_an_icon_button() -> void:
	var button: Button = Button.new()
	button.text = "Menu"
	button.accessibility_name = "Menu"
	HudIcons.attach(button, &"menu")
	assert_eq(button.text, "", "no word on the button")
	assert_eq(button.accessibility_name, "Menu", "the accessible name stays")
	assert_eq(button.theme_type_variation, UiStyle.BUTTON_ICON)
	assert_eq(HudIcons.icon_of(button), &"menu")
	assert_true(button.has_meta(HudIcons.META), "marked as an icon button")
	assert_eq(button.size_flags_horizontal, Control.SIZE_SHRINK_CENTER)
	assert_true(button.icon == null, "Button.icon is left alone")
	# Attaching again only changes the id (one draw connection).
	HudIcons.attach(button, &"restart")
	assert_eq(HudIcons.icon_of(button), &"restart")
	button.free()


func test_attach_with_word_keeps_the_word_and_takes_it_off() -> void:
	var button: Button = Button.new()
	HudIcons.attach_with_word(button, &"play", "Pulse")
	assert_eq(button.text, "", "the button draws the word itself")
	assert_eq(HudIcons.word_of(button), "Pulse")
	var with_word: float = HudIcons.content_width(button)
	HudIcons.set_word(button, "")
	assert_eq(HudIcons.word_of(button), "")
	assert_true(HudIcons.content_width(button) < with_word, "the icon alone is narrower")
	button.free()


func test_attach_labelled_keeps_one_small_word() -> void:
	var button: Button = Button.new()
	button.accessibility_name = "Levels"
	HudIcons.attach_labelled(button, &"levels", "Levels")
	assert_eq(button.text, "")
	assert_eq(HudIcons.word_of(button), "Levels")
	assert_eq(button.accessibility_name, "Levels")
	assert_eq(HudIcons.icon_of(button), &"levels")
	button.free()


func test_ink_follows_the_state() -> void:
	var button: Button = Button.new()
	HudIcons.attach(button, &"menu")
	button.add_theme_color_override(&"font_color", Color.RED)
	button.add_theme_color_override(&"font_disabled_color", Color.BLUE)
	assert_eq(HudIcons.ink_of(button), Color.RED)
	button.disabled = true
	assert_eq(HudIcons.ink_of(button), Color.BLUE, "disabled ink")
	button.free()


static func _tip_x(lines: Array[PackedVector2Array]) -> float:
	var out: float = -INF
	for line: PackedVector2Array in lines:
		for point: Vector2 in line:
			out = maxf(out, point.x)
	return out


static func _left_x(lines: Array[PackedVector2Array]) -> float:
	var out: float = INF
	for line: PackedVector2Array in lines:
		for point: Vector2 in line:
			out = minf(out, point.x)
	return out


## What breaks THE BOX for icon `id` (the header says how it is measured);
## empty when it holds.
static func box_faults(id: StringName) -> PackedStringArray:
	var faults: PackedStringArray = PackedStringArray()
	# The sample points; `extra` is how far a point's ink reaches past a
	# stroke's half width (a dot's radius less half a stroke).
	var points: PackedVector2Array = PackedVector2Array()
	var extra: PackedFloat32Array = PackedFloat32Array()
	var links: Array[PackedInt32Array] = []
	var box: Rect2 = Rect2()
	var first: bool = true
	for line: PackedVector2Array in HudIcons.strokes(id, UNIT):
		for index: int in line.size():
			box = Rect2(line[index], Vector2.ZERO) if first else box.expand(line[index])
			first = false
			if index == 0:
				points.append(line[0])
				extra.append(0.0)
				links.append(PackedInt32Array())
				continue
			var from: Vector2 = line[index - 1]
			var steps: int = maxi(1, ceili(from.distance_to(line[index]) / SAMPLE_STEP))
			for step: int in range(1, steps + 1):
				points.append(from.lerp(line[index], float(step) / float(steps)))
				extra.append(0.0)
				links.append(PackedInt32Array())
				links[points.size() - 1].append(points.size() - 2)
				links[points.size() - 2].append(points.size() - 1)
	for dot: Vector3 in HudIcons.dots(id, UNIT):
		var center: Vector2 = Vector2(dot.x, dot.y)
		var reach: Rect2 = Rect2(center - Vector2(dot.z, dot.z), Vector2(dot.z, dot.z) * 2.0)
		box = reach if first else box.merge(reach)
		first = false
		points.append(center)
		extra.append(maxf(0.0, dot.z - STROKE * 0.5))
		links.append(PackedInt32Array())
	if first:
		faults.append("nothing drawn")
		return faults
	# Strokes that touch or cross are joined there.
	for a: int in points.size():
		for b: int in range(a + 1, points.size()):
			if points[a].distance_to(points[b]) <= SAMPLE_STEP * 0.75 and not links[a].has(b):
				links[a].append(b)
				links[b].append(a)
	var min_gap: float = MIN_GAP_STROKES * STROKE
	var worst: float = INF
	var worst_at: String = ""
	for a: int in points.size():
		var near: PackedInt32Array = PackedInt32Array()
		for b: int in range(a + 1, points.size()):
			if points[a].distance_to(points[b]) - extra[a] - extra[b] < min_gap:
				near.append(b)
		if near.is_empty():
			continue
		# The way along the strokes from `a`, as far as a joint may reach.
		var way: Dictionary = {a: 0.0}
		var queue: Array[int] = [a]
		while not queue.is_empty():
			var at: int = queue.pop_front()
			for next: int in links[at]:
				var length: float = float(way[at]) + points[at].distance_to(points[next])
				if length <= min_gap * JOINT_RATIO and length < float(way.get(next, INF)):
					way[next] = length
					queue.append(next)
		for b: int in near:
			var apart: float = points[a].distance_to(points[b])
			if float(way.get(b, INF)) <= apart * JOINT_RATIO + SAMPLE_STEP:
				continue
			var gap: float = apart - extra[a] - extra[b]
			if gap < worst:
				worst = gap
				worst_at = "%s and %s" % [str(points[a].snappedf(0.01)), str(points[b].snappedf(0.01))]
	if worst < min_gap:
		faults.append("a gap of %.3f (under %.3f) between %s" % [worst, min_gap, worst_at])
	var middle: Vector2 = box.get_center()
	if absf(middle.x - 0.5) > CENTRE_REACH + 0.0001 or absf(middle.y - 0.5) > CENTRE_REACH + 0.0001:
		faults.append("its middle is %s" % str(middle.snappedf(0.001)))
	var extent: float = maxf(box.size.x, box.size.y)
	if extent < EXTENT_MIN - 0.0001 or extent > EXTENT_MAX + 0.0001:
		faults.append("its longer side is %.3f (%.2f to %.2f)" % [extent, EXTENT_MIN, EXTENT_MAX])
	return faults


## ink_box() (the Observer's ready triangle reuses the play strokes, GridCell
## READY): the box round an icon's centre lines and dots, placed like
## strokes(); Rect2() for an unknown id.
func test_ink_box_holds_the_strokes_and_dots() -> void:
	var rect: Rect2 = Rect2(10.0, 20.0, 50.0, 50.0)
	var play: Rect2 = HudIcons.ink_box(&"play", rect)
	for line: PackedVector2Array in HudIcons.strokes(&"play", rect):
		for point: Vector2 in line:
			assert_true(play.grow(0.001).has_point(point), "the box holds %s" % point)
	assert_true(play.position.is_equal_approx(Vector2(10.0 + 0.27 * 50.0, 20.0 + 0.2 * 50.0)), "the triangle's top left (%s)" % play.position)
	assert_true(play.end.is_equal_approx(Vector2(10.0 + 0.79 * 50.0, 20.0 + 0.8 * 50.0)), "and its tip and foot (%s)" % play.end)
	var levels: Rect2 = HudIcons.ink_box(&"levels", Rect2(0.0, 0.0, 100.0, 100.0))
	assert_true(levels.is_equal_approx(Rect2(21.0, 21.0, 58.0, 58.0)), "dots count as their discs (%s)" % levels)
	assert_eq(HudIcons.ink_box(&"nothing", rect), Rect2(), "an unknown id has no ink")
