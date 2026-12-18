extends Control
## The Observers readout of the HUD's count line (spec 15.34, design
## docs/superpowers/specs/2026-11-30-first-run-clean-board-design.md B.3).
## It replaces the per-Observer rows ("ZoneProgress"): each Observer's own
## "d/need" is on its ring on the board, and the count line says only how
## many are satisfied:
##
##     ◎ 1/2        Observers satisfied / all (text_for())
##
## THE WAIT CHIP (spec 15.29, levels 57-59). A cell under WAIT_CHIP_BELOW
## (GridCell.MARKS_MIN_EXTENT, 48 px) draws no waiting marks, so on a waiting
## level the HUD sets the chip form there (chip_form_for(zones, cell)); while
## an Observer holds marks the readout then shows "O2 waits ◔◔" in place of
## the count (chip_parts(); the tag is Names.observer_tag(), the marks are
## GridCell.draw_waiting_mark()). With no marks it shows the count.
##
##     const ObserversReadout := preload("res://src/ui/observers_readout.gd")
##     readout.set_zones(session_zone_entries)   # GameSession.zone_progress() + "waits"
##     readout.set_chip_form(ObserversReadout.chip_form_for(zones, cell))
##     readout.reset_reserve()                   # a new level
##
## Every count is the zone's `need` (required + its waiting marks), never
## `required`.
##
## SIZE. Mono at 12 px (ThemePalette.font_size(TEXT_PX)). Its width is
## reserved per level and only grows: the widest count the level can show
## and, on a waiting level, the chip of every waiting Observer with three
## marks, all on one line. So a change of form or of marks never moves the
## count line. reset_reserve() (the HUD calls it for a new level) starts
## again.
##
## LINES. Where that one line is wider than the room (two waiting Observers
## in a narrow wing, level 59 at 960x540), the chips wrap, whole, onto more
## lines (chip_lines(), a greedy flow CHIP_GAP apart), never cut and never
## smaller than 12 px: strip_size(max_width) gives the wrapped width and
## height, and the HUD sets that width as custom_minimum_size.x. The height
## is the lines at that width (_lines_at(), in _get_minimum_size() too), in
## both forms, so the count form keeps the chip form's height (SIZE). No
## readout is narrower than its widest single chip or its count
## (least_width()), so the size it asks for is the size it draws.
##
## BASELINE. In a row taller than one line the text is drawn on the row's
## baseline (row_baseline, set by the HUD: the score's), not on the middle
## of the readout's height; see src/ui/row_baseline.gd.
##
## SCREEN READERS. Focusable (an info control of the HUD). accessibility_name
## is short ("Observers: 1 of 2 satisfied."); accessibility_description
## is spoken_for(zones): each Observer's progress sentence and, with marks,
## its waiting sentence, the keys the old rows used. The tooltip is the same.
## Both forms speak the same. Right to left (Hebrew) the drawing is mirrored.

const GameTypes := preload("res://src/systems/game_types.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const Names := preload("res://src/systems/names.gd")
const I18n := preload("res://src/systems/i18n.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const RowBaseline := preload("res://src/ui/row_baseline.gd")

## Under this cell size (px) a waiting level shows the wait chip.
const WAIT_CHIP_BELOW: float = GridCell.MARKS_MIN_EXTENT
## The text size (before the font scale): the count line's mono 12 px.
const TEXT_PX: int = 12
## The ring sign before the count, written for tests and tooltips; drawn as
## shapes (a ring round a dot), so no font needs the glyph.
const RING_SIGN: String = "◎"
## A waiting mark, written for tests; drawn by GridCell.draw_waiting_mark().
const MARK_SIGN: String = "◔"
## Gaps: between the sign and the count, between marks, between chips.
const SIGN_GAP: float = 4.0
const MARK_GAP: float = 3.0
const CHIP_GAP: float = 12.0

## ROW BASELINE (src/ui/row_baseline.gd): where the row this part sits in
## draws its text, from the part's top; below 0 (the default) the part
## centres its text on its own height. The HUD sets it for the count line.
var row_baseline: float = -1.0:
	set(value):
		if is_equal_approx(row_baseline, value):
			return
		row_baseline = value
		queue_redraw()

var _zones: Array[Dictionary] = []
var _chip_form: bool = false
## The widest width this level has asked for (SIZE).
var _reserve_w: float = 0.0
## LINES: the reserved width of each waiting Observer's chip (three marks),
## in Observer order, and the count's; the widest of them is the least
## width (least_width()). Set again with the reserve.
var _chip_ws: Array[float] = []
var _count_w: float = 0.0
## reset_reserve() was called: the next set_zones() starts the reserve again.
var _reserve_fresh: bool = false


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


# ----------------------------------------------------------------------------
# Pure rules
# ----------------------------------------------------------------------------

## "◎ 1/2": `satisfied` of `total` Observers.
static func text_for(satisfied_count: int, total: int) -> String:
	return "%s %d/%d" % [RING_SIGN, satisfied_count, total]


## How many of `zones` are satisfied: exactly met (their `state`, else
## GameTypes.zone_state() of delivered and need). Too many is not satisfied.
static func satisfied(zones: Array[Dictionary]) -> int:
	var count: int = 0
	for zone: Dictionary in zones:
		if _is_met(zone):
			count += 1
	return count


## Each Observer's progress and waiting sentence, as one text:
## "Observers: Observer 1 for Amplitude, 1 of 3 delivered; Observer 2 for
## Frequency, 1 of 6 delivered O2 has waited 2 waves; it now asks for 6.."
static func spoken_for(zones: Array[Dictionary]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for zone: Dictionary in zones:
		var progress: String = progress_text(zone)
		var waited: String = waited_text(zone)
		parts.append(progress if waited.is_empty() else "%s %s" % [progress, waited])
	return I18n.t_noted("%s: %s. (HUD delivery list: its heading, each one's progress)") % [Names.OBSERVERS, "; ".join(parts)]


## "Observer 1 for Amplitude, 3 of 6 delivered" (of its need); an Observer
## with too many says "Observer 1 got 9 of 7: 2 more than it asks".
static func progress_text(zone: Dictionary) -> String:
	var index: int = zone.get("zone_index", 0)
	var delivered: int = zone.get("delivered", 0)
	var accepts: Array[int] = _accepts(zone)
	var names: PackedStringArray = PackedStringArray()
	for type: int in accepts:
		names.append(GameTypes.particle_type_name(type))
	var accepts_text: String = I18n.t("any type")
	if not names.is_empty() and names.size() < GameTypes.PARTICLE_TYPE_COUNT:
		accepts_text = I18n.join_list(names)
	if GameTypes.zone_state(delivered, _need(zone)) == GameTypes.ZONE_OVER:
		# Too many is said in words, calmly (the catalog key of the board's reason).
		var over: int = delivered - _need(zone)
		return I18n.fill_over(
			I18n.tn("%s got %d of %d: one more than it asks", "%s got %d of %d: %d more than it asks", over),
			["%s %d" % [Names.OBSERVER, index + 1], delivered, _need(zone)], over)
	return I18n.t("%s %d for %s, %d of %d delivered") % [Names.OBSERVER, index + 1, accepts_text, delivered, _need(zone)]


## "O2 has waited 2 waves; it now asks for 6." ("" without marks).
static func waited_text(zone: Dictionary) -> String:
	var marks: int = _marks(zone)
	if marks <= 0:
		return ""
	return GridCell.waited_text(int(zone.get("zone_index", 0)), marks, _need(zone))


## The chip form: a waiting Observer on the level and a cell under
## WAIT_CHIP_BELOW (where the cell draws no marks).
static func chip_form_for(zones: Array[Dictionary], cell: float) -> bool:
	return has_waiting(zones) and cell < WAIT_CHIP_BELOW


## True when one of `zones` is a waiting Observer (`waits`).
static func has_waiting(zones: Array[Dictionary]) -> bool:
	for zone: Dictionary in zones:
		if bool(zone.get("waits", false)):
			return true
	return false


## The chips of the chip form: [{text: "O2 waits", marks: 2}] for each
## Observer that holds marks now, in Observer order.
static func chip_parts(zones: Array[Dictionary]) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	for zone: Dictionary in zones:
		var marks: int = _marks(zone)
		if marks > 0:
			chips.append({"text": I18n.t("%s waits") % Names.observer_tag(int(zone.get("zone_index", 0))), "marks": marks})
	return chips


## LINES: which line (0 first) each of `widths` takes in a flow at most
## `max_w` wide, `gap` apart; a part wider than `max_w` takes a line alone.
static func chip_lines(widths: Array[float], max_w: float, gap: float) -> Array[int]:
	var lines: Array[int] = []
	var line: int = 0
	var used: float = -1.0
	for width: float in widths:
		if used >= 0.0 and used + gap + width > max_w + 0.5:
			line += 1
			used = -1.0
		used = width if used < 0.0 else used + gap + width
		lines.append(line)
	return lines


static func _need(zone: Dictionary) -> int:
	var required: int = zone.get("required", 0)
	return int(zone.get("need", required + _marks(zone)))


static func _marks(zone: Dictionary) -> int:
	return clampi(int(zone.get("waiting", 0)), 0, GameTypes.WAITING_CAP)


static func _is_met(zone: Dictionary) -> bool:
	var state: StringName = StringName(zone.get("state", &""))
	if state == &"":
		state = GameTypes.zone_state(int(zone.get("delivered", 0)), _need(zone))
	return state == GameTypes.ZONE_EXACT


static func _accepts(zone: Dictionary) -> Array[int]:
	var accepts: Array[int] = []
	var raw: Array = zone.get("accepts", [])
	for value: Variant in raw:
		if value is int:
			accepts.append(value)
	return accepts


# ----------------------------------------------------------------------------
# The node
# ----------------------------------------------------------------------------

## The board's zone entries (GameSession.zone_progress() plus `waits`).
func set_zones(zones: Array[Dictionary]) -> void:
	_zones = zones.duplicate()
	visible = not _zones.is_empty()
	if _reserve_fresh:
		_reserve_fresh = false
		_reserve_w = 0.0
	_refresh()


## Shows the wait chip (true) or the count (THE WAIT CHIP).
func set_chip_form(chip: bool) -> void:
	if _chip_form == chip:
		return
	_chip_form = chip
	queue_redraw()


func chip_form() -> bool:
	return _chip_form


## A new level: the next set_zones() sets the reserved width again (SIZE);
## until then the readout keeps its size.
func reset_reserve() -> void:
	_reserve_fresh = true


## The waiting marks Observer `index` holds (0 for an unknown one).
func waiting_marks(index: int) -> int:
	for zone: Dictionary in _zones:
		if int(zone.get("zone_index", -1)) == index:
			return _marks(zone)
	return 0


## What the readout shows, written out: "◎ 1/2" or "O2 waits ◔◔".
func shown_text() -> String:
	var chips: Array[Dictionary] = _shown_chips()
	if chips.is_empty():
		return text_for(satisfied(_zones), _zones.size())
	var parts: PackedStringArray = PackedStringArray()
	for chip: Dictionary in chips:
		parts.append("%s %s" % [chip["text"], MARK_SIGN.repeat(int(chip["marks"]))])
	return "  ".join(parts)


## Re-reads font scale and colours.
func apply_theme() -> void:
	_refresh()


## The size the readout needs in a line at most `max_width` wide (the HUD's
## header lines): its reserved width on one line where that fits, else its
## chips wrapped at `max_width` (LINES); never narrower than least_width().
func strip_size(max_width: float) -> Vector2:
	if _zones.is_empty():
		return Vector2.ZERO
	var width: float = _width_at(max_width)
	return Vector2(width, _line_height() * float(_lines_at(width)))


## LINES: the narrowest the readout can be drawn (its widest chip, or the
## count), whatever room it is given.
func least_width() -> float:
	var least: float = _count_w
	for width: float in _chip_ws:
		least = maxf(least, width)
	return ceilf(least + 2.0)


## LINES: the width the readout takes in at most `max_width`: the reserve,
## or the widest line of its chips wrapped there.
func _width_at(max_width: float) -> float:
	if _reserve_w <= max_width + 0.5 or _chip_ws.is_empty():
		return _reserve_w
	var room: float = maxf(max_width, least_width()) - 2.0
	var lines: Array[int] = chip_lines(_chip_ws, room, CHIP_GAP)
	var widest: float = _count_w
	var used: float = 0.0
	for index: int in _chip_ws.size():
		if index > 0 and lines[index] != lines[index - 1]:
			used = 0.0
		used += (CHIP_GAP if used > 0.0 else 0.0) + _chip_ws[index]
		widest = maxf(widest, used)
	return ceilf(widest + 2.0)


## LINES: the lines the reserved chips take at `width` (1 where they fit).
func _lines_at(width: float) -> int:
	if _chip_ws.is_empty() or _reserve_w <= width + 0.5:
		return 1
	var lines: Array[int] = chip_lines(_chip_ws, maxf(width, least_width()) - 2.0, CHIP_GAP)
	return lines.back() + 1


func _get_minimum_size() -> Vector2:
	if _zones.is_empty():
		return Vector2.ZERO
	# The width the HUD gave it (strip_size()), else the reserve; never under
	# the least width, and as many lines as that width takes (LINES).
	var width: float = custom_minimum_size.x if custom_minimum_size.x > 0.0 else _reserve_w
	width = maxf(width, least_width())
	return Vector2(width, _line_height() * float(_lines_at(width)))


func _shown_chips() -> Array[Dictionary]:
	if not _chip_form:
		return []
	return chip_parts(_zones)


func _refresh() -> void:
	accessibility_name = I18n.t("%s: %d of %d satisfied.") % [Names.OBSERVERS, satisfied(_zones), _zones.size()]
	accessibility_description = spoken_for(_zones)
	tooltip_text = accessibility_description
	_reserve_w = maxf(_reserve_w, _widest())
	update_minimum_size()
	queue_redraw()


func _font_px() -> int:
	return ThemePalette.font_size(TEXT_PX)


func _face() -> Font:
	return UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)


func _line_height() -> float:
	return ceilf(maxf(_face().get_height(_font_px()), float(_font_px()) * 1.4))


func _sign_size() -> float:
	return float(_font_px())


func _mark_radius() -> float:
	return float(_font_px()) * 0.42


func _marks_w(marks: int) -> float:
	return float(marks) * (_mark_radius() * 2.0 + MARK_GAP)


## The widest the level's readout can be: the count at its widest and, on a
## waiting level, every waiting Observer's chip with three marks (SIZE).
func _widest() -> float:
	if _zones.is_empty():
		return 0.0
	var face: Font = _face()
	var px: int = _font_px()
	var total: int = _zones.size()
	var count_w: float = _sign_size() + SIGN_GAP + face.get_string_size("%d/%d" % [total, total], HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var chips_w: float = 0.0
	var chip_ws: Array[float] = []
	for zone: Dictionary in _zones:
		if not bool(zone.get("waits", false)):
			continue
		var text: String = I18n.t("%s waits") % Names.observer_tag(int(zone.get("zone_index", 0)))
		if chips_w > 0.0:
			chips_w += CHIP_GAP
		var chip_w: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + SIGN_GAP + _marks_w(GameTypes.WAITING_CAP)
		chip_ws.append(chip_w)
		chips_w += chip_w
	# LINES: kept with the reserve (they only grow with it, as it does).
	var one_line: float = ceilf(maxf(count_w, chips_w) + 2.0)
	if one_line >= _reserve_w:
		_chip_ws = chip_ws
		_count_w = count_w
	return one_line


## Where something `w` wide whose left edge is `left` in a left-to-right
## drawing is drawn: there, or mirrored right to left.
func _x(left: float, w: float) -> float:
	return size.x - left - w if is_layout_rtl() else left


## The baseline the text is drawn on (ROW BASELINE): the row's, or centred
## on the readout's own height. The ring sign and the marks are centred on
## that text's middle. Wrapped (LINES), that is the first line's; each
## further line is one line height lower.
func text_baseline() -> float:
	var height: float = size.y if _lines_at(size.x) <= 1 else _line_height()
	return RowBaseline.resolve(row_baseline, height, _face(), _font_px())


func _draw() -> void:
	if _zones.is_empty():
		return
	var face: Font = _face()
	var px: int = _font_px()
	var baseline: float = text_baseline()
	var mid: float = RowBaseline.middle(baseline, face, px)
	var ink: Color = ThemePalette.text()
	var dim: Color = ThemePalette.text_dim()
	var chips: Array[Dictionary] = _shown_chips()
	var x: float = 0.0
	if chips.is_empty():
		# The ring sign (a ring round a dot), then "1/2".
		var ring_w: float = _sign_size()
		var center: Vector2 = Vector2(_x(x, ring_w) + ring_w * 0.5, mid)
		draw_arc(center, ring_w * 0.42, 0.0, TAU, 24, dim, maxf(1.2, ring_w * 0.1), true)
		draw_circle(center, ring_w * 0.14, dim, true, -1.0, true)
		x += ring_w + SIGN_GAP
		var met: int = satisfied(_zones)
		var count: String = "%d/%d" % [met, _zones.size()]
		var count_w: float = face.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
		var color: Color = ThemePalette.good() if met == _zones.size() else ink
		draw_string(face, Vector2(_x(x, count_w), baseline), count, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, color)
	else:
		var radius: float = _mark_radius()
		# LINES: the shown chips flow at the drawn width, a line apart.
		var widths: Array[float] = []
		for chip: Dictionary in chips:
			widths.append(face.get_string_size(String(chip["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + SIGN_GAP + _marks_w(int(chip["marks"])))
		var lines: Array[int] = chip_lines(widths, size.x - 2.0, CHIP_GAP)
		var step: float = _line_height()
		for index: int in chips.size():
			var chip: Dictionary = chips[index]
			if index > 0 and lines[index] != lines[index - 1]:
				x = 0.0
			var line_base: float = baseline + step * float(lines[index])
			var line_mid: float = mid + step * float(lines[index])
			var text: String = chip["text"]
			var text_w: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
			draw_string(face, Vector2(_x(x, text_w), line_base), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ink)
			x += text_w + SIGN_GAP
			for k: int in int(chip["marks"]):
				GridCell.draw_waiting_mark(self, Vector2(_x(x, radius * 2.0) + radius, line_mid), radius)
				x += radius * 2.0 + MARK_GAP
			x += CHIP_GAP - MARK_GAP
	if has_focus(true):
		UiStyle.focus_box(UiStyle.CUT_S).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
