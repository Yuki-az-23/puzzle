extends "res://tests/test_base.gd"
## An Observer says one thing at a glance (phone audit F1, F2), while
## planning and during the replay (GridCell, WHAT IT SAYS in its header):
##   nothing reaches it   the thin quiet ring, the count in text.primary
##   still short          the quiet ring and an open arc for its share in the
##                        forecast's look, the count as strong as any count
##   exactly its number   one closed ring in status.good, as thick as a
##                        delivered ring, the count in status.good
##   too many             one closed even ring with the spill clear outside
##                        it, never status.good, an exclamation mark where the
##                        types' marks were, the count in light.solus
## The number is never dimmed, and never smaller for a mark. Every light of it
## eases (StageLight).

const GridCell := preload("res://src/grid/grid_cell.gd")
const ObserverRing := preload("res://src/grid/observer_ring.gd")
const SettingsScript := preload("res://src/autoload/settings_manager.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const SETTINGS_PATH: String = "user://test_observer_states_settings.cfg"
const EXTENTS: Array[float] = [22.0, 28.0, 38.0, 52.0, 64.0, 96.0]
## Too many, from the smallest cell of a phone held sideways to the largest.
const OVER_EXTENTS: Array[float] = [15.0, 18.0, 22.0, 26.0, 27.0, 28.0, 29.0, 30.0, 31.0, 35.0, 39.0, 43.0, 47.0, 52.0, 57.0, 61.0, 64.0, 66.0, 82.0, 104.0]
## The dark on each side of its exclamation mark, px.
const MARK_FREE: float = 1.2

var _settings: Node = null
var _own_settings: bool = false
var _was: Array[bool] = [false, false]


func before_each() -> void:
	_settings = tree.root.get_node_or_null(^"SettingsManager")
	_own_settings = _settings == null
	if _own_settings:
		_settings = SettingsScript.new()
		_settings.set(&"settings_path", SETTINGS_PATH)
		_settings.name = "SettingsManager"
		tree.root.add_child(_settings)
	_was = [_settings.get(&"high_contrast_mode") as bool, _settings.get(&"reduced_motion") as bool]
	_look(false, false)


func after_each() -> void:
	_look(_was[0], _was[1])
	if _own_settings:
		tree.root.remove_child(_settings)
		_settings.free()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))


func _look(contrast: bool, reduced: bool) -> void:
	_settings.set(&"high_contrast_mode", contrast)
	_settings.set(&"reduced_motion", reduced)


func _observer(need: int, extent: float, on_board: bool = true, types: Array[int] = [GameTypes.ParticleType.RED]) -> GridCell:
	var cell: GridCell = GridCell.new()
	cell.configure(Vector2i(2, 2))
	cell.set_collector(0, types, need)
	cell.forecast_shown = on_board
	cell.size = Vector2(extent, extent)
	tree.root.add_child(cell)
	return cell


func _parts(cell: GridCell, part: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for op: Dictionary in cell.observer_ops():
		if op[&"part"] == part:
			out.append(op)
	return out


## The turn an Observer's ops of `part` cover together, 0..1.
func _turn(ops: Array[Dictionary]) -> float:
	var sum: float = 0.0
	for op: Dictionary in ops:
		if op[&"op"] == &"arc":
			sum += (op[&"to"] as float) - (op[&"from"] as float)
	return sum / TAU


func _no_green(cell: GridCell, what: String) -> void:
	for op: Dictionary in cell.observer_ops():
		assert_ne(op[&"token"], &"status.good", "%s: nothing of it is green (%s)" % [what, op[&"part"]])
	assert_ne(cell.count_token(), &"status.good", "%s: nor its number" % what)


func test_nothing_reaches_it_a_thin_quiet_ring() -> void:
	for extent: float in EXTENTS:
		for hc: bool in [false, true]:
			_look(hc, false)
			var cell: GridCell = _observer(3, extent)
			cell.set_forecast(0, 3, GameTypes.ZONE_SHORT)
			cell._process(2.0)
			var what: String = "%d px hc=%s" % [extent, hc]
			assert_eq(cell.shown_count_text(), "0/3", what)
			assert_eq(cell.count_token(), &"text.primary", what)
			var pieces: Array[Dictionary] = _parts(cell, &"quiet")
			if pieces[0].get(&"type", -1) as int >= 0:
				# In the type's colour it is never one closed ring: that says
				# "exactly its number".
				assert_eq(pieces.size(), GridCell.TYPE_PIECES, "%s: the coloured ring is in pieces" % what)
				assert_true(_turn(pieces) > 0.8 and _turn(pieces) < 0.95, "%s: with a gap between any two (%.2f of a turn)" % [what, _turn(pieces)])
			else:
				assert_near(_turn(pieces), 1.0, "%s: the quiet ring is whole" % what, 0.01)
			for part: StringName in [&"fill", &"ghost", &"done", &"spill", &"over", &"play"]:
				assert_true(_parts(cell, part).is_empty(), "%s: no %s" % [what, part])
			var stroke: float = ObserverRing.shape(extent, hc)[&"stroke"]
			for op: Dictionary in _parts(cell, &"quiet"):
				assert_true((op[&"width"] as float) <= stroke + 0.001, "%s: thin (%.2f of %.2f px)" % [what, op[&"width"], stroke])
			_no_green(cell, what)
			cell.free()


## The main fault of the audit: at 2 of 43 the Observer looked done.
func test_short_of_its_number_it_has_an_open_arc_and_a_strong_count() -> void:
	for extent: float in EXTENTS:
		for hc: bool in [false, true]:
			_look(hc, false)
			for after: int in [1, 2, 20, 42]:
				var cell: GridCell = _observer(43, extent)
				cell.set_forecast(after, 43, GameTypes.ZONE_SHORT)
				cell._process(2.0)
				var what: String = "%d px hc=%s %d/43" % [extent, hc, after]
				assert_eq(cell.shown_count_text(), "%d/43" % after, what)
				assert_eq(cell.count_token(), &"text.primary", "%s: as strong as a count" % what)
				var arcs: Array[Dictionary] = _parts(cell, &"ghost")
				assert_false(arcs.is_empty(), "%s: an arc for its share" % what)
				var turn: float = _turn(arcs) / (2.0 if hc else 1.0)
				assert_true(turn >= 0.08, "%s: seen at a glance (%.3f of a turn)" % [what, turn])
				assert_true(turn <= 0.93, "%s: never closed (%.3f of a turn)" % [what, turn])
				var stroke: float = ObserverRing.shape(extent, hc)[&"stroke"]
				for op: Dictionary in arcs:
					assert_true((op[&"width"] as float) < stroke, "%s: not the thick ring" % what)
					assert_true((op[&"alpha"] as float) >= 0.6, "%s: strong enough to see (%.2f)" % [what, op[&"alpha"]])
				_no_green(cell, what)
				assert_true(_parts(cell, &"done").is_empty() and _parts(cell, &"spill").is_empty() and _parts(cell, &"over").is_empty(), what)
				cell.free()


func test_exactly_its_number_is_one_closed_green_ring() -> void:
	for extent: float in EXTENTS:
		for hc: bool in [false, true]:
			_look(hc, false)
			var cell: GridCell = _observer(3, extent)
			cell.set_forecast(3, 3, GameTypes.ZONE_EXACT)
			cell._process(2.0)
			var what: String = "%d px hc=%s" % [extent, hc]
			assert_eq(cell.shown_count_text(), "3/3", what)
			assert_eq(cell.count_token(), &"status.good", what)
			var rings: Array[Dictionary] = _parts(cell, &"done")
			assert_eq(rings.size(), 1, "%s: one ring" % what)
			assert_near(_turn(rings), 1.0, "%s: closed" % what, 0.001)
			for op: Dictionary in rings:
				assert_eq(op[&"token"], &"status.good", what)
				assert_near(op[&"alpha"] as float, 1.0, what)
				assert_near(op[&"width"] as float, ObserverRing.shape(extent, hc)[&"stroke"] as float, "%s: as thick as a delivered ring" % what)
			assert_true(_parts(cell, &"spill").is_empty() and _parts(cell, &"over").is_empty(), what)
			cell.free()


## Phone round 2, 33-48-4: 76 of 64 and 20 of 14 looked almost full. The
## ring is one closed line of one width and one light, and what is too much
## stands clear outside it, with a dark gap one can see.
func test_too_many_spills_and_is_never_green() -> void:
	for extent: float in OVER_EXTENTS:
		for hc: bool in [false, true]:
			for held: int in [0, 3]:
				_look(hc, false)
				var cell: GridCell = _observer(4, extent)
				cell.set_delivered(held)
				cell.set_forecast(5, 4, GameTypes.ZONE_OVER)
				cell._process(2.0)
				var what: String = "%d px hc=%s, %d of 4 there" % [extent, hc, held]
				assert_eq(cell.shown_count_text(), "5/4", what)
				assert_eq(cell.count_token(), &"light.solus", "%s: the too many ink" % what)
				var ring_ops: Array[Dictionary] = _parts(cell, &"fill")
				ring_ops.append_array(_parts(cell, &"ghost"))
				assert_near(_turn(ring_ops), 1.0, "%s: one closed ring" % what, 0.01)
				for op: Dictionary in ring_ops:
					assert_near(op[&"width"] as float, ring_ops[0][&"width"] as float, "%s: of one width" % what)
					assert_near(op[&"alpha"] as float, 1.0, "%s: and one light" % what)
				var spill: Array[Dictionary] = _parts(cell, &"spill")
				assert_false(spill.is_empty(), "%s: the spill" % what)
				for op: Dictionary in spill:
					assert_eq(op[&"token"], &"collector.fill", "%s: in the ring's own light" % what)
					if op[&"op"] != &"arc":
						continue
					assert_true(_inner(op, extent) - _outer(ring_ops[0], extent) >= 0.99, "%s: clear of the ring (%.2f px)" % [what, _inner(op, extent) - _outer(ring_ops[0], extent)])
					# On the cell, or on the dark rim between two cells: never on
					# the glass beside it. (Under 22 px the ring itself is over it.)
					if extent >= 22.0:
						assert_true(_outer(op, extent) <= extent * (0.5 + GridCell.GLASS_INSET) + 0.01, "%s: off the next cell's glass (%.2f)" % [what, _outer(op, extent)])
				_no_green(cell, what)
				cell.free()


## Where its types' marks stand (over the number, beside two rows) an
## Observer over its number has an exclamation mark, whole in its ring and
## off the number, which keeps its size.
func test_too_many_has_an_exclamation_mark() -> void:
	for extent: float in OVER_EXTENTS:
		for hc: bool in [false, true]:
			for types: Array in [[0], [0, 1], [0, 1, 2, 3]]:
				for pair: Array in [[5, 4], [20, 14], [76, 64]]:
					_look(hc, false)
					var accepts: Array[int] = []
					accepts.assign(types)
					var what: String = "%d px hc=%s %d types %d/%d" % [extent, hc, types.size(), pair[0], pair[1]]
					var exact: GridCell = _observer(pair[1], extent, true, accepts)
					exact.set_forecast(pair[1], pair[1], GameTypes.ZONE_EXACT)
					var cell: GridCell = _observer(pair[1], extent, true, accepts)
					cell.set_forecast(pair[0], pair[1], GameTypes.ZONE_OVER)
					cell._process(2.0)
					var layout: Dictionary = cell._collector_layout(extent)
					assert_eq(layout[&"count_size"], exact._collector_layout(extent)[&"count_size"], "%s: the number keeps its size" % what)
					var marks: Array[Dictionary] = _parts(cell, &"over")
					if extent >= 30.0:
						assert_eq(marks.size(), 1, "%s: a mark" % what)
					if marks.is_empty():
						assert_near(cell._types_alpha(layout), 1.0, "%s: no room for it, so the types stay" % what)
						exact.free()
						cell.free()
						continue
					assert_near(cell._types_alpha(layout), 0.0, "%s: in the types' place" % what)
					var mark: Dictionary = marks[0]
					assert_eq(mark[&"token"], &"collector.fill", "%s: in the ring's own light" % what)
					assert_near(mark[&"alpha"] as float, 1.0, what)
					var strokes: Array[PackedVector2Array] = mark[&"strokes"]
					var width: float = mark[&"width"]
					assert_eq(strokes.size(), 2, "%s: a bar and a dot" % what)
					var bar: float = strokes[0][0].distance_to(strokes[0][1])
					var dot: float = strokes[1][0].distance_to(strokes[1][1])
					assert_true(width >= 1.5 and bar >= dot * 2.0, "%s: seen as one (%.1f px wide, a bar of %.1f, a dot of %.1f)" % [what, width, bar, dot])
					assert_true(strokes[1][0].y - strokes[0][1].y >= 1.5, "%s: the dot stands apart (%.1f px)" % [what, strokes[1][0].y - strokes[0][1].y])
					var box: Rect2 = Rect2(strokes[0][0], Vector2.ZERO)
					for stroke: PackedVector2Array in strokes:
						for point: Vector2 in stroke:
							box = box.expand(point)
					box = box.grow_individual(width * 0.5, 0.0, width * 0.5, 0.0)
					# Free on both sides: a mark that touches the ring or the line
					# between two rows is a thick spot on it (the clear region ends
					# gap_of() px off the ring's line).
					assert_true(ObserverRing.clears(layout[&"ring"] as Dictionary, box.grow(MARK_FREE - ObserverRing.gap_of(extent))), "%s: whole in its ring and free of its line (%s)" % [what, box])
					assert_false(box.grow(MARK_FREE).intersects(Rect2(cell.number_rect().position - cell.size * 0.5, cell.number_rect().size)), "%s: and free of the number" % what)
					assert_true(cell.ring_says().any(func(word: Rect2) -> bool: return word.grow(0.01).encloses(Rect2(box.position + cell.size * 0.5, box.size))), "%s: a lost cross on the ring keeps off it" % what)
					exact.free()
					cell.free()


## The mark is a held light like the spill: it comes in over 0.5 s as the
## types' marks go, and falls over 0.8 s; at once under reduced motion.
func test_the_exclamation_mark_eases_as_a_light() -> void:
	var cell: GridCell = _observer(3, 52.0)
	cell._process(1.0)
	cell.set_forecast(4, 3, GameTypes.ZONE_OVER)
	assert_true(_parts(cell, &"over").is_empty(), "it does not jump on")
	cell._process(0.25)
	assert_near(_parts(cell, &"over")[0][&"alpha"] as float, 0.5, "half lit after 0.25 s", 0.01)
	assert_near(cell._types_alpha(cell._collector_layout(52.0)), 0.5, "the types' marks half gone", 0.01)
	cell._process(0.25)
	cell.set_forecast(3, 3, GameTypes.ZONE_EXACT)
	cell._process(0.4)
	assert_near(_parts(cell, &"over")[0][&"alpha"] as float, 0.5, "it falls over 0.8 s", 0.01)
	cell._process(1.0)
	assert_true(_parts(cell, &"over").is_empty(), "and is gone")
	assert_near(cell._types_alpha(cell._collector_layout(52.0)), 1.0, "the types' marks are back")
	cell.free()
	_look(false, true)
	var still: GridCell = _observer(3, 52.0)
	still.set_forecast(4, 3, GameTypes.ZONE_OVER)
	assert_near(_parts(still, &"over")[0][&"alpha"] as float, 1.0, "reduced motion: at once")
	still.set_forecast(3, 3, GameTypes.ZONE_EXACT)
	assert_true(_parts(still, &"over").is_empty(), "and gone at once")
	still.free()


## A stream's line ends before the spill where that stands in its way, and
## runs to the ring on a side that has none.
func test_a_line_stops_at_the_spill() -> void:
	for extent: float in OVER_EXTENTS:
		var cell: GridCell = _observer(20, extent)
		cell.set_forecast(19, 20, GameTypes.ZONE_SHORT)
		var usual: float = cell.lane_reach(Vector2.UP)
		cell.set_forecast(23, 20, GameTypes.ZONE_OVER)
		cell._process(2.0)
		var out: float = 0.0
		for op: Dictionary in _parts(cell, &"spill"):
			out = maxf(out, _outer(op, extent))
		var what: String = "%d px" % extent
		assert_true(cell.lane_reach(Vector2.UP) >= out + 0.99, "%s: from above it stops before the spill (%.1f, %.1f)" % [what, cell.lane_reach(Vector2.UP), out])
		assert_near(cell.lane_reach(Vector2.LEFT), usual, "%s: from the left there is none" % what)
		var middle: Vector2 = Vector2(extent, extent) * 0.5
		assert_false(cell.clear_of(Rect2(middle + Vector2(-1.0, -out - 1.5), Vector2(2.0, 2.0)), 0.0), "%s: no mark stands on it" % what)
		assert_true(cell.clear_of(Rect2(middle + Vector2(-1.0, -out - 3.5), Vector2(2.0, 2.0)), 0.0), "%s: one may stand before it" % what)
		cell.free()


func _outer(op: Dictionary, extent: float) -> float:
	return (ObserverRing.shape(extent)[&"half"] as float) - (op[&"inset"] as float) + (op[&"width"] as float) * 0.5


func _inner(op: Dictionary, extent: float) -> float:
	return (ObserverRing.shape(extent)[&"half"] as float) - (op[&"inset"] as float) - (op[&"width"] as float) * 0.5


## The same four states without a forecast: a replay's counts, and the
## cells of the tutorial and the title, which show no forecast at all.
func test_the_replay_tells_the_same_four_states() -> void:
	for on_board: bool in [true, false]:
		var cell: GridCell = _observer(3, 52.0, on_board)
		var what: String = "on the board" if on_board else "in the tutorial"
		cell._process(2.0)
		assert_eq(cell.shown_state(), GameTypes.ZONE_SHORT, what)
		_no_green(cell, "0 of 3 " + what)
		cell.set_delivered(2)
		cell._process(2.0)
		assert_eq(cell.count_token(), &"text.primary", what)
		var turn: float = _turn(_parts(cell, &"fill"))
		assert_near(turn, 2.0 / 3.0, "%s: two thirds of the ring" % what, 0.01)
		_no_green(cell, "2 of 3 " + what)
		cell.set_delivered(3)
		cell._process(2.0)
		assert_eq(cell.count_token(), &"status.good", what)
		assert_near(_turn(_parts(cell, &"done")), 1.0, "%s: done, closed" % what, 0.001)
		cell.set_delivered(4)
		cell._process(2.0)
		assert_eq(cell.count_token(), &"light.solus", what)
		assert_true(_parts(cell, &"done").is_empty(), "%s: one too many is not done" % what)
		assert_false(_parts(cell, &"spill").is_empty(), "%s: it spills" % what)
		assert_eq(_parts(cell, &"over").size(), 1, "%s: with its mark" % what)
		_no_green(cell, "4 of 3 " + what)
		cell.free()


## 42 of 43 delivered looks like a whole ring if it is drawn as one: the
## arc stays open until the number is right.
func test_a_delivered_arc_stays_open_until_the_number_is_right() -> void:
	var cell: GridCell = _observer(43, 52.0)
	cell.set_delivered(42)
	cell._process(3.0)
	assert_near(cell.observer_light(), 42.0 / 43.0, "the light itself is the share")
	assert_true(_turn(_parts(cell, &"fill")) <= 0.93, "drawn open (%.3f)" % _turn(_parts(cell, &"fill")))
	cell.set_delivered(1)
	cell._process(3.0)
	assert_true(_turn(_parts(cell, &"fill")) >= 0.08, "one of 43 is still seen")
	# The rule itself runs on without a jump and never backwards.
	var last: float = 0.0
	for k: int in 201:
		var share: float = GridCell.arc_share(float(k) / 200.0)
		assert_true(share >= last - 0.0001 and share - last <= 0.05, "%.3f -> %.3f" % [last, share])
		last = share
	assert_near(GridCell.arc_share(0.0), 0.0)
	assert_near(GridCell.arc_share(1.0), 1.0)


func test_the_done_ring_eases_as_a_light() -> void:
	var cell: GridCell = _observer(3, 52.0)
	cell._process(1.0)
	cell.set_forecast(3, 3, GameTypes.ZONE_EXACT)
	assert_near(cell.done_level(), 0.0, "it does not jump on")
	cell._process(0.25)
	assert_near(cell.done_level(), 0.5, "half lit after 0.25 s", 0.01)
	cell._process(0.25)
	assert_near(cell.done_level(), 1.0, "whole after 0.5 s", 0.01)
	cell.set_forecast(2, 3, GameTypes.ZONE_SHORT)
	assert_near(cell.done_level(), 1.0, "it is not cut", 0.01)
	cell._process(0.4)
	assert_near(cell.done_level(), 0.5, "it falls over 0.8 s", 0.01)
	cell._process(1.0)
	assert_near(cell.done_level(), 0.0, "and is gone")
	cell.free()
	_look(false, true)
	var still: GridCell = _observer(3, 52.0)
	still.set_forecast(3, 3, GameTypes.ZONE_EXACT)
	assert_near(still.done_level(), 1.0, "reduced motion: at once")
	still.set_forecast(-1, 0, &"")
	assert_near(still.done_level(), 0.0, "and gone at once")
	still.free()


## An Observer that asks for nothing is never "done" by itself.
func test_a_need_of_nothing_is_not_done() -> void:
	var cell: GridCell = _observer(0, 52.0)
	cell._process(1.0)
	assert_eq(cell.count_token(), &"text.primary")
	assert_true(_parts(cell, &"done").is_empty())
	cell.free()


## Where the type dots are small or have no room the quiet ring takes their
## colours, one arc a type, so what it takes is seen at a glance on a small
## cell.
func test_the_quiet_ring_takes_the_types_colours_where_the_dots_are_small() -> void:
	var types: Array[int] = [GameTypes.ParticleType.RED, GameTypes.ParticleType.BLUE]
	for extent: float in [24.0, 37.0]:
		var small: GridCell = _observer(43, extent, true, types)
		small._process(1.0)
		var seen: Array[int] = []
		for op: Dictionary in _parts(small, &"quiet"):
			seen.append(op.get(&"type", -1) as int)
		assert_eq(seen, [GameTypes.ParticleType.BLUE, GameTypes.ParticleType.RED] as Array[int], "%d px: two arcs, one a type, blue on the right" % extent)
		small.free()
	var roomy: GridCell = _observer(43, 64.0, true, types)
	roomy._process(1.0)
	for op: Dictionary in _parts(roomy, &"quiet"):
		assert_eq(op.get(&"type", -1) as int, -1, "the dots say it: the ring is quiet")
	roomy.free()
	# The arcs and the ring under them never carry a type once it is done.
	var done: GridCell = _observer(3, 24.0, true, types)
	done.set_forecast(3, 3, GameTypes.ZONE_EXACT)
	done._process(1.0)
	assert_true(_parts(done, &"quiet").is_empty(), "the done ring is the whole ring")
	done.free()


## Every arc is on the side where its type's dot stands (the first half of
## the types on the left, from the top down), so ring and dots say one thing.
func test_a_type_s_arc_and_its_dot_are_on_one_side() -> void:
	var all: Array[int] = [GameTypes.ParticleType.RED, GameTypes.ParticleType.BLUE, GameTypes.ParticleType.GREEN, GameTypes.ParticleType.YELLOW]
	for count: int in [2, 3, 4]:
		var types: Array[int] = all.slice(0, count)
		var layout: Dictionary = GridCell.observer_layout(39.0, count, 0, "16/41")
		var icons: Array[Vector2] = layout[&"icons"]
		assert_eq(icons.size(), count, "39 px holds %d small dots" % count)
		var arcs: Array[Dictionary] = GridCell.type_arcs(types)
		assert_eq(arcs.size(), count, "one arc a type")
		var before: float = (arcs[-1][&"to"] as float) - TAU
		for arc: Dictionary in arcs:
			var from: float = arc[&"from"]
			var to: float = arc[&"to"]
			assert_true(from > before and to > from, "%d types: %s after the one before" % [count, arc])
			assert_near(to - from, TAU / float(count) - GridCell.TYPE_SPLIT * 2.0, "%d types: equal shares" % count, 0.001)
			before = to
			var dot: Vector2 = icons[types.find(arc[&"type"] as int)]
			var turn: float = fposmod(dot.angle() + PI * 0.5 - from, TAU)
			assert_true(turn < to - from, "%d types: the ring beside the dot of %d has its colour (%s, %s)" % [count, arc[&"type"], dot, arc])


## On a small cell the ring alone says what the Observer takes. The light of
## what it holds, or will hold, covers the types' own line part by part, so
## the middle of each part keeps its type's colour on the light: at 9 of 18
## an Observer of two types still shows both.
func test_the_light_never_hides_a_type_on_a_small_ring() -> void:
	var all: Array[int] = [GameTypes.ParticleType.RED, GameTypes.ParticleType.BLUE, GameTypes.ParticleType.GREEN, GameTypes.ParticleType.YELLOW]
	for hc: bool in [false, true]:
		_look(hc, false)
		for extent: float in [22.0, 28.0, 38.0]:
			var least: float = 4.0 / (extent * 0.5)
			for count: int in [1, 2, 3, 4]:
				for given: int in [0, 4, 11, 21, 32, 42]:
					for expected: int in [0, 6]:
						var cell: GridCell = _observer(43, extent, true, all.slice(0, count))
						cell.set_delivered(given)
						if expected > 0 and given + expected < 43:
							cell.set_forecast(given + expected, 43, GameTypes.ZONE_SHORT)
						cell._process(3.0)
						var what: String = "%d px hc=%s, %d types, %d and %d of 43" % [extent, hc, count, given, expected]
						var seen: Dictionary[int, float] = _seen_turns(cell)
						for type: int in all.slice(0, count):
							assert_true(seen.get(type, 0.0) >= least, "%s: type %d shows for %.2f rad" % [what, type, seen.get(type, 0.0)])
						cell.free()
	# Never a part of the light that is not there yet.
	_look(false, false)
	var little: GridCell = _observer(43, 28.0, true, [GameTypes.ParticleType.RED, GameTypes.ParticleType.BLUE])
	little.set_delivered(5)
	little._process(3.0)
	assert_true(_parts(little, &"types").is_empty(), "5 of 43 has not reached the middle of a part")
	little.free()
	# The done ring is one ring in one colour.
	var done: GridCell = _observer(3, 28.0, true, [GameTypes.ParticleType.RED, GameTypes.ParticleType.BLUE])
	done.set_delivered(3)
	done._process(3.0)
	assert_true(_parts(done, &"types").is_empty(), "exactly its number: nothing on the green ring")
	done.free()
	# Where the dots can be told the light is one plain arc.
	var roomy: GridCell = _observer(43, 64.0, true, [GameTypes.ParticleType.RED, GameTypes.ParticleType.BLUE])
	roomy.set_delivered(30)
	roomy._process(3.0)
	assert_true(_parts(roomy, &"types").is_empty(), "the dots say it")
	roomy.free()


## How much of the ring (radians) shows each type's colour: what is drawn
## last at an angle is what is seen there.
func _seen_turns(cell: GridCell) -> Dictionary[int, float]:
	var steps: int = 180
	var arcs: Array[Dictionary] = []
	for op: Dictionary in cell.observer_ops():
		if op[&"op"] == &"arc" and (op[&"alpha"] as float) > 0.5:
			arcs.append(op)
	arcs.reverse()
	var out: Dictionary[int, float] = {}
	for i: int in steps:
		var angle: float = TAU * (float(i) + 0.5) / float(steps)
		for op: Dictionary in arcs:
			if fposmod(angle - (op[&"from"] as float), TAU) < (op[&"to"] as float) - (op[&"from"] as float):
				var type: int = op.get(&"type", -1) as int
				out[type] = out.get(type, 0.0) + TAU / float(steps)
				break
	return out


## One type alone: its ring is in pieces, a green one above all, for a
## closed ring in one colour means exactly its number (F1).
func test_one_type_s_ring_is_never_closed() -> void:
	for type: int in GameTypes.PARTICLE_TYPE_COUNT:
		var arcs: Array[Dictionary] = GridCell.type_arcs([type] as Array[int])
		assert_eq(arcs.size(), GridCell.TYPE_PIECES)
		for i: int in arcs.size():
			assert_eq(arcs[i][&"type"], type)
			var next: float = (arcs[(i + 1) % arcs.size()][&"from"] as float) + (TAU if i == arcs.size() - 1 else 0.0)
			assert_true(next - (arcs[i][&"to"] as float) > 0.15, "a gap that is seen after piece %d" % i)
	# At 16 px from the middle, the ring of a 34 px cell, that is over 2 px.
	assert_true(GridCell.TYPE_SPLIT * 2.0 * 16.0 >= 2.0, "a gap of 2 px or more")
