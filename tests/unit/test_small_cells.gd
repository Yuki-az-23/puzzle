extends "res://tests/test_base.gd"
## SMALL CELLS on the real boards (phone audit F6; GridCell's header): every
## Emitter and Observer of all 64 levels at the cell sizes of phones. No two
## parts of a cell overlap (orb, density digit, arrow, count, tag; ring,
## digits, type icons, triangle, exclamation mark, tag), no text is under the
## 12 px floor, and
## an Emitter always shows its orb, its digit and its direction, an Observer
## its ring and its number.

const GridCell := preload("res://src/grid/grid_cell.gd")
const LevelArgs := preload("res://tests/level_args.gd")
const ObserverRing := preload("res://src/grid/observer_ring.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const EXTENTS: Array[float] = [22.0, 24.0, 26.0, 28.0, 30.0, 34.0, 50.0]


func _levels() -> Array[LevelData]:
	var out: Array[LevelData] = []
	for number: int in range(1, GameTypes.LEVEL_COUNT + 1):
		out.append(LevelData.load_from_file(LevelArgs.level_path(number)))
	return out


## The counts Emitter `source` shows over its level's waves ("x0" in a
## silent one), and "" (its stream carries the count).
func _counts(level: LevelData, source: LevelData.SourceDef) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray([""])
	for turn: int in level.turns:
		var text: String = "x%d" % source.count_for_turn(turn)
		if not (text in out):
			out.append(text)
	return out


func test_every_emitter_of_every_level_at_every_phone_size() -> void:
	var seen: Dictionary = {}
	for level: LevelData in _levels():
		assert_true(level.is_valid(), "level %d" % level.number)
		for source: LevelData.SourceDef in level.sources:
			for count: String in _counts(level, source):
				for extent: float in EXTENTS:
					var key: String = "%s|%s|%s|%d" % [extent, source.dir, count, source.density]
					if seen.has(key):
						continue
					seen[key] = true
					_check_emitter("level %d %d px %s %s density %d" % [level.number, extent, source.dir, count, source.density],
						extent, Vector2(source.dir), count, source.density)
	assert_true(seen.size() > 100, "many kinds of Emitter (%d)" % seen.size())


func _check_emitter(what: String, extent: float, facing: Vector2, count: String, density: int) -> void:
	var parts: Dictionary = GridCell.emitter_labels(extent, facing, count, density)
	var cell: Rect2 = Rect2(0.0, 0.0, extent, extent).grow(0.01)
	var orb_at: Vector2 = parts[&"orb_at"]
	var orb: float = (parts[&"orb_radius"] as float) + (parts[&"orb_line"] as float) * 0.5
	assert_true(orb >= 5.0, "%s: an orb that is seen (%.1f px)" % [what, orb])
	assert_true(cell.encloses(Rect2(orb_at - Vector2(orb, orb), Vector2(orb, orb) * 2.0)), "%s: the orb stays on its cell" % what)
	# The arrow: whole on the cell, in front of the orb's middle.
	var head: Dictionary = parts[&"arrow"]
	var tip: Vector2 = head[&"tip"]
	var side: Vector2 = Vector2(facing.y, facing.x).abs()
	var base: Vector2 = tip - facing * (head[&"length"] as float)
	var arrow: Rect2 = Rect2(tip, Vector2.ZERO).expand(base + side * (head[&"width"] as float) * 0.5).expand(base - side * (head[&"width"] as float) * 0.5)
	assert_true(cell.encloses(arrow), "%s: the arrow stays on its cell (%s)" % [what, arrow])
	assert_true((head[&"length"] as float) >= 3.4 and (head[&"width"] as float) >= 6.9, "%s: an arrow that is seen" % what)
	assert_true((tip - orb_at).dot(facing) > orb, "%s: its tip is outside the orb" % what)
	# The texts: at the floor or over it, on the cell, and off each other,
	# the arrow and (the count) the orb.
	var size: int = parts[&"size"]
	assert_true(size >= UiStyle.MIN_TEXT_PX, "%s: the floor" % what)
	var boxes: Dictionary = {}
	assert_eq(parts[&"digit_shown"], density > 1, "%s: the density digit is always there" % what)
	if density > 1:
		boxes[&"digit"] = parts[&"digit_rect"]
		assert_true((parts[&"digit_size"] as int) == 0 or (parts[&"digit_size"] as int) >= UiStyle.MIN_TEXT_PX, "%s: the digit holds the floor" % what)
		assert_true((parts[&"digit_rect"] as Rect2).size.y >= 12.0 * 0.72 - 0.01, "%s: the digit's box is a digit's" % what)
	assert_eq((parts[&"count_rect"] as Rect2).has_area(), not count.is_empty(), "%s: the count is drawn when there is one" % what)
	if not count.is_empty():
		boxes[&"count"] = parts[&"count_rect"]
	boxes[&"arrow"] = arrow
	for name: StringName in boxes:
		var box: Rect2 = boxes[name]
		assert_true(cell.encloses(box), "%s: the %s stays on its cell (%s)" % [what, name, box])
		if name == &"count":
			var nearest: Vector2 = Vector2(clampf(orb_at.x, box.position.x, box.end.x), clampf(orb_at.y, box.position.y, box.end.y))
			assert_true(nearest.distance_to(orb_at) >= orb + 0.3, "%s: the %s is off the orb (%.2f, %.2f)" % [what, name, nearest.distance_to(orb_at), orb])
		for other: StringName in boxes:
			if other != name:
				assert_false(box.intersects(boxes[other] as Rect2), "%s: the %s and the %s overlap (%s, %s)" % [what, name, other, box, boxes[other]])


## The late boards on a small phone held sideways: 15 to 21 px (568x270,
## 667x325). Not every part has a place there: the density digit goes before
## it lies on the count, which is the number a player plans with. From 20 px
## up both are there.
func test_an_emitter_on_the_smallest_cells() -> void:
	for extent: float in [15.0, 16.0, 17.0, 18.0, 19.0, 20.0, 21.0]:
		for facing: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			for count: String in ["", "x0", "x1", "x9"]:
				for density: int in [1, 2, 9]:
					var what: String = "%d px %s '%s' density %d" % [extent, facing, count, density]
					var parts: Dictionary = GridCell.emitter_labels(extent, facing, count, density)
					var cell: Rect2 = Rect2(0.0, 0.0, extent, extent).grow(0.01)
					var count_rect: Rect2 = parts[&"count_rect"]
					assert_eq(count_rect.has_area(), not count.is_empty(), "%s: the count is there" % what)
					if count_rect.has_area():
						assert_true(cell.grow_individual(1.0, 0.0, 1.0, 0.0).encloses(count_rect), "%s: the count stays on its cell (%s)" % [what, count_rect])
					# The arrow in front: at most a hair over the cell's edge.
					var head: Dictionary = parts[&"arrow"]
					var tip: Vector2 = head[&"tip"]
					var out: float = (tip - Vector2(extent, extent) * 0.5).dot(facing) - extent * 0.5
					assert_true(out <= GridCell.ARROW_OVER_PX + 0.001, "%s: the arrow is %.2f px over the edge" % [what, out])
					var side: Vector2 = Vector2(facing.y, facing.x).abs() * (head[&"width"] as float) * 0.5
					var base: Vector2 = tip - facing * (head[&"length"] as float)
					var arrow: Rect2 = Rect2(tip, Vector2.ZERO).expand(base + side).expand(base - side)
					assert_false(count_rect.has_area() and arrow.grow(-0.01).intersects(count_rect), "%s: the arrow is off the count (%s, %s)" % [what, arrow, count_rect])
					var room: bool = count.is_empty() or extent >= (20.0 if facing.y != 0.0 else 18.0)
					if density == 1:
						assert_false(parts[&"digit_shown"] as bool, "%s: no digit for density 1" % what)
					elif room:
						assert_true(parts[&"digit_shown"] as bool, "%s: the digit has room" % what)
					if parts[&"digit_shown"] as bool:
						var digit: Rect2 = parts[&"digit_rect"]
						assert_eq(parts[&"digit_size"], UiStyle.MIN_TEXT_PX, "%s: at the floor" % what)
						assert_true(cell.encloses(digit), "%s: the digit stays on its cell (%s)" % [what, digit])
						assert_false(count_rect.has_area() and digit.intersects(count_rect), "%s: the digit is off the count (%s, %s)" % [what, digit, count_rect])
						assert_false(digit.intersects(arrow), "%s: the digit is off the arrow (%s, %s)" % [what, digit, arrow])
					else:
						assert_eq(parts[&"digit_size"], 0, "%s: a digit that is not shown has no size" % what)


## An Observer there: its ring round its number, never a bare plate.
func test_an_observer_on_the_smallest_cells() -> void:
	for extent: float in [15.0, 16.0, 17.0, 18.0, 19.0, 20.0, 21.0]:
		for hc: bool in [false, true]:
			for accepts: int in [0, 1, 2, 3]:
				for need: int in [1, 9, 29, 63]:
					for after: int in [0, need - 1, need, need + 9]:
						_check_observer("%d px hc=%s accepts %d %d/%d" % [extent, hc, accepts, after, need], extent, accepts, after, need, hc)


func test_every_observer_of_every_level_at_every_phone_size() -> void:
	var seen: Dictionary = {}
	for level: LevelData in _levels():
		for collector: LevelData.CollectorDef in level.collectors:
			var most: int = collector.required + (GameTypes.WAITING_CAP if collector.waiting else 0)
			var accepts: int = 0 if collector.accepts.size() >= GameTypes.PARTICLE_TYPE_COUNT else collector.accepts.size()
			for need: int in range(collector.required, most + 1):
				for after: int in [0, 1, need - 1, need, need + 1, need + 9]:
					for hc: bool in [false, true]:
						for extent: float in EXTENTS:
							var key: String = "%s|%d|%d|%d|%s" % [extent, accepts, need, after, hc]
							if after < 0 or seen.has(key):
								continue
							seen[key] = true
							_check_observer("level %d %d px hc=%s accepts %d %d/%d" % [level.number, extent, hc, accepts, after, need], extent, accepts, after, need, hc)
	assert_true(seen.size() > 500, "many kinds of Observer (%d)" % seen.size())


func _check_observer(what: String, extent: float, accepts: int, after: int, need: int, hc: bool) -> void:
	var text: String = "%d/%d" % [after, need]
	var layout: Dictionary = GridCell.observer_layout(
		extent, accepts, 0, text, "ANY" if accepts == 0 else "", hc, GridCell.count_reserve(0, need, after, need))
	var ring: Dictionary = layout[&"ring"]
	assert_ne(layout[&"form"], GridCell.FORM_PLATE, "%s: no plate over the ring" % what)
	var size: int = layout[&"count_size"]
	assert_true(size >= UiStyle.MIN_TEXT_PX, "%s: the floor" % what)
	var parts: Dictionary = {}
	var lines: Array[Dictionary] = layout[&"lines"]
	for i: int in lines.size():
		var wide: Vector2 = Vector2(ThemePalette.font().get_string_size(lines[i][&"text"] as String, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x, float(size) * 0.72)
		parts["row %d" % i] = Rect2((lines[i][&"at"] as Vector2) - wide * 0.5, wide)
	if layout[&"any_word"] as bool:
		var wide: Vector2 = Vector2(ThemePalette.font().get_string_size("ANY", HORIZONTAL_ALIGNMENT_LEFT, -1.0, layout[&"any_size"] as int).x, float(layout[&"any_size"] as int) * 0.72)
		parts["word"] = Rect2(Vector2(0.0, layout[&"any_y"] as float) - wide * 0.5, wide)
	var radius: float = layout[&"icon_radius"]
	for at: Vector2 in layout[&"icons"] as Array[Vector2]:
		parts["icon %s" % at] = Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
	# Nothing inside touches the ring's full line: the digits' own boxes
	# against the line's inner edge.
	var inner: PackedVector2Array = ObserverRing.path(ring, ring[&"stroke"] as float, -PI * 0.5, PI * 1.5)
	for name: String in parts:
		var box: Rect2 = parts[name]
		if name.begins_with("icon"):
			assert_true(ObserverRing.clears_disc(ring, box.get_center(), radius), "%s: %s is inside the ring" % [what, name])
		else:
			for corner: Vector2 in [box.position, box.end, Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y)]:
				assert_true(Geometry2D.is_point_in_polygon(corner, inner), "%s: %s is inside the ring" % [what, name])
				assert_true(ObserverRing.clears(ring, Rect2(corner, Vector2.ZERO)), "%s: %s keeps its gap from the ring" % [what, name])
		for other: String in parts:
			if other != name:
				assert_false(box.intersects(parts[other] as Rect2), "%s: %s and %s overlap (%s, %s)" % [what, name, other, box, parts[other]])
	# Too many (33-48-4): the exclamation mark takes the types' place, whole in
	# the ring and off the number, on every cell from 30 px up.
	var over: Rect2 = layout[&"over"]
	if extent >= 30.0 and layout[&"form"] != GridCell.FORM_PLATE:
		assert_true(over.has_area(), "%s: room for an exclamation mark" % what)
	if over.has_area():
		assert_true(ObserverRing.clears(ring, over), "%s: the mark %s is whole in the ring" % [what, over])
		for name: String in parts:
			if name.begins_with("row"):
				assert_false(over.intersects(parts[name] as Rect2), "%s: the mark %s is off the number" % [what, over])
	# What it takes is always told: by the word, by shapes, or by the ring.
	var told: int = (layout[&"icons"] as Array[Vector2]).size()
	if told > 0:
		assert_eq(told, accepts if accepts > 0 else GameTypes.PARTICLE_TYPE_COUNT, "%s: a shape for every type" % what)
	# A shape under 8 px across is no news on a phone: the ring says it too.
	assert_eq(layout[&"type_ring"], radius < 4.0 and not (layout[&"any_word"] as bool), "%s: the ring tells it where the shapes are small (radius %.1f)" % [what, radius])
	if extent < 34.0:
		assert_true(layout[&"type_ring"] as bool, "%s: a small cell's ring tells the types" % what)
	var tag: bool = layout[&"tag_shown"]
	assert_false(tag, "%s: no tag under 60 px" % what)


## On a larger cell the tag is there again, off the ring.
func test_an_observer_tag_never_lies_on_the_ring() -> void:
	for extent: float in [60.0, 64.0, 68.0, 75.0, 85.0, 96.0, 104.0, 140.0]:
		var layout: Dictionary = GridCell.observer_layout(extent, 1, 0, "0/4", "", false, "00/4")
		if extent >= 68.0:
			assert_true(layout[&"tag_shown"] as bool, "%d px shows its tag" % extent)
		if not (layout[&"tag_shown"] as bool):
			continue
		var size: int = layout[&"tag_size"]
		var wide: Vector2 = Vector2(ThemePalette.font().get_string_size("O8", HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x, float(size) * 0.72)
		var box: Rect2 = Rect2((layout[&"tag_at"] as Vector2) - wide * 0.5, wide)
		assert_true(Rect2(-extent * 0.5, -extent * 0.5, extent, extent).encloses(box), "%d px: on its cell" % extent)
		assert_true(box.end.length() >= (layout[&"ring"][&"half"] as float) + 0.99, "%d px: off the ring (%.1f)" % [extent, box.end.length()])
