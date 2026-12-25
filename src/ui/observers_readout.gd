extends Control
## The Observers readout of the HUD's count line (spec 15.34, design
## docs/superpowers/specs/2026-11-30-first-run-clean-board-design.md B.3).
## It replaces the per-Observer rows ("ZoneProgress"): each Observer's own
## "d/need" is on its ring on the board, and the count line says only how
## many are satisfied:
##
##     ◎ Observers 1/2    satisfied / all (text_for())
##     ◎ 1/2              where there is no room for the word
##
## THE FORECAST (fault M2: a green ring beside "0/2"). While a wave is planned
## a ring on the board shows what its Observer will have after the pulse, and
## is green when that is exactly its number; the count is of those rings
## (set_forecast(), met_count()). Without a forecast, so while a pulse runs
## and once the level is over, it is of the zones as they are.
##
## THE WORD (mobile audit design 2026-12-22; fault 76: "a target icon with
## 0/2 and nothing that says what it means"). The name of what is counted
## stands between the sign and the count where it costs the count line
## nothing: the HUD asks for its size (room_size() `with_word`) and says
## whether it is shown (set_worded()). The name is a proper name, English in
## every language (Names); one Observer is "Observer 0/1".
##
## THE WAIT CHIP (spec 15.29, levels 57-59). A cell under WAIT_CHIP_BELOW
## (GridCell.MARKS_MIN_EXTENT, 48 px) draws no waiting marks, so on a waiting
## level the HUD sets the chip form there (chip_form_for(zones, cell)); while
## an Observer holds marks the readout then shows "0/20 waits ◔◔" in place of
## the count (chip_parts(); the marks are GridCell.draw_waiting_mark()). With
## no marks it shows the count. The Observer's name there is what the board
## draws in its ring (fault M19: "O2 waits" beside a board without an O2): the
## count, with the forecast, and the tag "O2" (Names.observer_tag()) only
## where two Observers ask for the same number (GridCell.names_needed()).
##
## THE CHIPS' WORD (level 57 at 375x553: the room for "22/22 waits" and three
## marks broke the header's row, and the score went under the fold). The HUD
## has two rooms to choose from: one that holds "waits" in every chip, or the
## smaller one of the chips without it, "0/20 ◔◔", which is what a larger cell
## draws in its ring (room_size()'s and set_worded()'s `chip_word`). In the
## smaller one the word is still written while the chips of now fit with it
## (_chips_say_waits()): on level 57 at 375 wide for one mark. All chips have
## the word or none. It goes by the marks, which change between waves only,
## never by the count, which changes with every piece of a plan.
##
##     const ObserversReadout := preload("res://src/ui/observers_readout.gd")
##     readout.set_zones(session_zone_entries)   # GameSession.zone_progress() + "waits"
##     readout.set_forecast(board.forecast())    # GameSession.fill_after(); [] for none
##     readout.set_chip_form(ObserversReadout.chip_form_for(zones, cell))
##     readout.set_worded(true, false)           # what the HUD had room for
##     readout.reset_reserve()                   # a new level
##
## Every count is the zone's `need` (required + its waiting marks), never
## `required`.
##
## SIZE. Mono at 12 px (ThemePalette.font_size(TEXT_PX)). Its width is
## reserved per level and only grows: the widest count the level can show
## (with its word where it has one) and, on a waiting level, the chip of every
## waiting Observer with three marks, all on one line, with THE CHIPS' WORD or
## without it as the HUD chose for the level. So a change of form or of marks
## never moves the count line. reset_reserve() (the HUD calls it for a new
## level) and apply_theme() (another font scale) start again.
##
## LINES. Where that one line is wider than the room (two waiting Observers
## in a narrow wing, level 59 at 960x540), the chips wrap, whole, onto more
## lines (chip_lines(), a greedy flow CHIP_GAP apart), never cut and never
## smaller than 12 px: strip_size(max_width) gives the wrapped width and
## height, and the HUD sets that width as custom_minimum_size.x. The height
## is the lines at that width (_lines_at(), in _get_minimum_size() too), in
## both forms, so the count form keeps the chip form's height (SIZE).
## TYPE. A single chip (or the count) wider than the room lowers the type to
## the largest it fits in, never under UiStyle.MIN_TEXT_PX (px_at(); a wing
## 189 px wide at font scale 2.0). The readout draws in the type of the width
## it was given, so the size it asked for is the size it draws.
##
## BASELINE. In a row taller than one line the text is drawn on the row's
## baseline (row_baseline, set by the HUD), not on the middle
## of the readout's height; see src/ui/row_baseline.gd.
##
## SCREEN READERS. Focusable (an info control of the HUD). accessibility_name
## is short ("Observers: 1 of 2 satisfied.", with a forecast "... satisfied
## after the pulse."); accessibility_description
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

## Whether this level counts its Observers here (HudReveal,
## &"ObserversReadout": only where there are several). The readout shows while
## it does and the board has handed it zones; the zones of a later wave never
## bring back a readout the level does not have.
var revealed: bool = true:
	set(value):
		revealed = value
		visible = revealed and not _zones.is_empty()

var _zones: Array[Dictionary] = []
## THE FORECAST: each Observer after the pulse (zone index -> {&"state":
## GameTypes.ZONE_*, &"count": (held, need)}); empty without one.
var _after: Dictionary[int, Dictionary] = {}
var _chip_form: bool = false
## THE WORD: the count is shown with the name of what it counts.
var _worded: bool = false
## THE CHIPS' WORD: the readout has the room for it in every chip.
var _chip_word: bool = true
## The widest width this level has asked for, in the wanted type (SIZE), with
## the room for the chips' word (true) and without it (false).
var _reserve_w: Dictionary[bool, float] = {true: 0.0, false: 0.0}
## What stands in the readout in a type ((px, 1 with the chips' word) ->
## _measure()); cleared with the zones and the theme.
var _measured: Dictionary[Vector2i, Dictionary] = {}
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

## "◎ 1/2": `satisfied` of `total` Observers; `worded` "◎ Observers 1/2"
## (THE WORD).
static func text_for(satisfied_count: int, total: int, worded: bool = false) -> String:
	return "%s %s%d/%d" % [RING_SIGN, word_for(total) + " " if worded else "", satisfied_count, total]


## THE WORD for `total` Observers.
static func word_for(total: int) -> String:
	return Names.OBSERVER if total == 1 else Names.OBSERVERS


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


## The chips of the chip form: [{text: "0/20 waits", marks: 2}] for each
## Observer that holds marks now, in Observer order. `counts`: zone index ->
## (held, need) of a ring that shows a forecast; without one a ring shows
## what its Observer has. `worded` false: "0/20" alone (THE CHIPS' WORD).
static func chip_parts(zones: Array[Dictionary], counts: Dictionary[int, Vector2i] = {}, worded: bool = true) -> Array[Dictionary]:
	var chips: Array[Dictionary] = []
	var tagged: bool = _tags_drawn(zones)
	for zone: Dictionary in zones:
		var marks: int = _marks(zone)
		if marks > 0:
			var index: int = zone.get("zone_index", 0)
			var now: Vector2i = Vector2i(int(zone.get("delivered", 0)), _need(zone))
			var shown_as: String = Names.observer_tag(index) if tagged else count_text(counts.get(index, now))
			chips.append({"text": chip_text(shown_as) if worded else shown_as, "marks": marks})
	return chips


## "0/20 waits": an Observer as the board shows it (THE WAIT CHIP), with THE
## CHIPS' WORD.
static func chip_text(shown_as: String) -> String:
	return I18n.t("%s waits") % shown_as


## (held, need) as a ring draws it.
static func count_text(count: Vector2i) -> String:
	return "%d/%d" % [count.x, count.y]


## Whether the board draws its Observers' tags.
static func _tags_drawn(zones: Array[Dictionary]) -> bool:
	var asked: Array[int] = []
	for zone: Dictionary in zones:
		asked.append(int(zone.get("required", 0)))
	return GridCell.names_needed(asked)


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

## The board's zone entries (GameSession.zone_progress() plus `waits`). The
## readout shows while there are any and the level counts them (`revealed`).
func set_zones(zones: Array[Dictionary]) -> void:
	_zones = zones.duplicate()
	visible = revealed and not _zones.is_empty()
	if _reserve_fresh:
		_reserve_fresh = false
		_forget_reserve()
	_refresh()


## THE FORECAST: the board's entries (GameSession.fill_after(): zone_index,
## state, delivered_after, need_after), [] for none. May be called every frame.
func set_forecast(entries: Array[Dictionary]) -> void:
	var after: Dictionary[int, Dictionary] = {}
	for entry: Dictionary in entries:
		after[int(entry.get("zone_index", -1))] = {
			&"state": StringName(entry.get("state", &"")),
			&"count": Vector2i(int(entry.get("delivered_after", 0)), int(entry.get("need_after", 0))),
		}
	if after == _after:
		return
	_after = after
	_refresh()


## How many Observers the count says are satisfied (THE FORECAST).
func met_count() -> int:
	if _after.is_empty():
		return satisfied(_zones)
	var count: int = 0
	for zone: Dictionary in _zones:
		if _after.get(int(zone.get("zone_index", -1)), {}).get(&"state", &"") == GameTypes.ZONE_EXACT:
			count += 1
	return count


## Shows the wait chip (true) or the count (THE WAIT CHIP).
func set_chip_form(chip: bool) -> void:
	if _chip_form == chip:
		return
	_chip_form = chip
	queue_redraw()


func chip_form() -> bool:
	return _chip_form


## What the HUD had room for: `worded`, the name of what is counted before the
## count (THE WORD); `chip_word`, "waits" in every chip (THE CHIPS' WORD). It
## asked room_size(max_width, worded, chip_word) for the size.
func set_worded(worded: bool, chip_word: bool = true) -> void:
	if _worded == worded and _chip_word == chip_word:
		return
	_worded = worded
	_chip_word = chip_word
	update_minimum_size()
	queue_redraw()


func worded() -> bool:
	return _worded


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


## What the readout shows, written out: "◎ 1/2" or "0/20 waits ◔◔".
func shown_text() -> String:
	var chips: Array[Dictionary] = _shown_chips()
	if chips.is_empty():
		return text_for(met_count(), _zones.size(), _worded)
	var parts: PackedStringArray = PackedStringArray()
	for chip: Dictionary in chips:
		parts.append("%s %s" % [chip["text"], MARK_SIGN.repeat(int(chip["marks"]))])
	return "  ".join(parts)


## Re-reads font scale and colours; the reserve starts again (another font
## scale is another width).
func apply_theme() -> void:
	_forget_reserve()
	_refresh()


## The size the readout needs in a line at most `max_width` wide, with THE
## CHIPS' WORD as it stands now (set_worded()); `with_word`: with THE WORD.
func strip_size(max_width: float, with_word: bool = false) -> Vector2:
	return room_size(max_width, with_word, _chip_word)


## The size the HUD chooses from for a line at most `max_width` wide (its
## header lines): the reserved width on one line where that fits, else the
## chips wrapped at `max_width` (LINES); never narrower than least_width().
## `with_word`: with THE WORD, where that fits `max_width` on one line (else
## the size without it). `chip_word`: with the room for THE CHIPS' WORD.
func room_size(max_width: float, with_word: bool, chip_word: bool) -> Vector2:
	if _zones.is_empty():
		return Vector2.ZERO
	if with_word:
		var worded_w: float = maxf(_reserve_w[chip_word], _worded_width())
		if worded_w <= max_width + 0.5:
			return Vector2(worded_w, _line_height(_wanted_px()))
	var px: int = _px_for(max_width, chip_word)
	var width: float = _width_at(max_width, px, chip_word)
	return Vector2(width, _line_height(px) * float(_lines_at(width, px, chip_word)))


## Whether the count fits `width` with THE WORD.
func fits_word(width: float) -> bool:
	return _worded_width() <= width + 0.5


## The count's width with THE WORD, in the wanted type.
func _worded_width() -> float:
	return ceilf(_count_width(true, _wanted_px()) + 2.0)


## LINES: the narrowest the readout can be drawn in type `px` (its widest
## chip, or the count) in the room it was given; in the smallest type without
## it.
func least_width(px: int = UiStyle.MIN_TEXT_PX) -> float:
	return _least_width(px, _chip_word)


func _least_width(px: int, chip_word: bool) -> float:
	var measured: Dictionary = _measure(px, chip_word)
	var least: float = measured[&"count"]
	for width: float in measured[&"chips"]:
		least = maxf(least, width)
	return ceilf(least + 2.0)


## TYPE: the type (px) of a readout `width` wide.
func px_at(width: float) -> int:
	return _px_for(width, _chip_word)


func _px_for(width: float, chip_word: bool) -> int:
	var px: int = _wanted_px()
	while px > UiStyle.MIN_TEXT_PX and _least_width(px, chip_word) > width + 0.5:
		px -= 1
	return px


## TYPE at the size the readout has now.
func drawn_px() -> int:
	return px_at(size.x)


## One line of the level's readout at its widest (SIZE) in type `px`.
func _reserve_at(px: int, chip_word: bool) -> float:
	return _reserve_w[chip_word] if px == _wanted_px() else float(_measure(px, chip_word)[&"line"])


func _forget_reserve() -> void:
	_reserve_w = {true: 0.0, false: 0.0}


## LINES: the width the readout takes in at most `max_width` in type `px`:
## the reserve, or the widest line of its chips wrapped there.
func _width_at(max_width: float, px: int, chip_word: bool) -> float:
	var measured: Dictionary = _measure(px, chip_word)
	var chips: Array[float] = measured[&"chips"]
	if _reserve_at(px, chip_word) <= max_width + 0.5 or chips.is_empty():
		return _reserve_at(px, chip_word)
	var room: float = maxf(max_width, _least_width(px, chip_word)) - 2.0
	var lines: Array[int] = chip_lines(chips, room, CHIP_GAP)
	var widest: float = measured[&"count"]
	var used: float = 0.0
	for index: int in chips.size():
		if index > 0 and lines[index] != lines[index - 1]:
			used = 0.0
		used += (CHIP_GAP if used > 0.0 else 0.0) + chips[index]
		widest = maxf(widest, used)
	return minf(ceilf(widest + 2.0), room + 2.0)


## LINES: the lines the reserved chips take at `width` in type `px` (1 where
## they fit).
func _lines_at(width: float, px: int, chip_word: bool) -> int:
	var chips: Array[float] = _measure(px, chip_word)[&"chips"]
	if chips.is_empty() or _reserve_at(px, chip_word) <= width + 0.5:
		return 1
	var lines: Array[int] = chip_lines(chips, maxf(width, _least_width(px, chip_word)) - 2.0, CHIP_GAP)
	return lines.back() + 1


func _get_minimum_size() -> Vector2:
	if _zones.is_empty():
		return Vector2.ZERO
	# The width the HUD gave it (strip_size()), else the reserve; never under
	# the least width, and as many lines as that width takes (LINES).
	var width: float = custom_minimum_size.x if custom_minimum_size.x > 0.0 else _reserve_w[_chip_word]
	width = maxf(width, maxf(least_width(), _worded_width() if _worded else 0.0))
	var px: int = px_at(width)
	return Vector2(width, _line_height(px) * float(_lines_at(width, px, _chip_word)))


## THE CHIPS' WORD in the chips of now: always in the room made for it, else
## while they fit the readout with it, each count at its widest.
func _chips_say_waits() -> bool:
	if _chip_word:
		return true
	var px: int = drawn_px()
	var room: float = size.x - 2.0
	var widths: Array[float] = []
	for zone: Dictionary in _zones:
		if _marks(zone) > 0:
			widths.append(_chip_width(zone, _marks(zone), px, true))
			if widths.back() > room + 0.5:
				return false
	return widths.is_empty() or chip_lines(widths, room, CHIP_GAP).back() < _lines_at(size.x, px, false)


func _shown_chips() -> Array[Dictionary]:
	if not _chip_form:
		return []
	var counts: Dictionary[int, Vector2i] = {}
	for index: int in _after:
		counts[index] = _after[index][&"count"]
	return chip_parts(_zones, counts, _chips_say_waits())


func _refresh() -> void:
	var said: String = I18n.t("%s: %d of %d satisfied.") if _after.is_empty() else I18n.t("%s: %d of %d satisfied after the pulse.")
	accessibility_name = said % [Names.OBSERVERS, met_count(), _zones.size()]
	accessibility_description = spoken_for(_zones)
	tooltip_text = accessibility_description
	_measured.clear()
	if not _zones.is_empty():
		for chip_word: bool in [true, false] as Array[bool]:
			_reserve_w[chip_word] = maxf(_reserve_w[chip_word], float(_measure(_wanted_px(), chip_word)[&"line"]))
	update_minimum_size()
	queue_redraw()


func _wanted_px() -> int:
	return ThemePalette.font_size(TEXT_PX)


func _face() -> Font:
	return UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)


func _line_height(px: int) -> float:
	return ceilf(maxf(_face().get_height(px), float(px) * 1.4))


static func _mark_radius(px: int) -> float:
	return float(px) * 0.42


static func _marks_w(marks: int, px: int) -> float:
	return float(marks) * (_mark_radius(px) * 2.0 + MARK_GAP)


## What the level's readout holds in type `px` (SIZE), its chips with THE
## CHIPS' WORD or without it: &"count", the count at its widest; &"chips",
## every waiting Observer's chip with three marks, in Observer order; &"line",
## the widest of both on one line.
func _measure(px: int, chip_word: bool) -> Dictionary:
	var key: Vector2i = Vector2i(px, int(chip_word))
	if _measured.has(key):
		return _measured[key]
	var chips: Array[float] = []
	var chips_w: float = 0.0
	for zone: Dictionary in _zones:
		if bool(zone.get("waits", false)):
			chips.append(_chip_width(zone, GameTypes.WAITING_CAP, px, chip_word))
			chips_w += chips.back() + (CHIP_GAP if chips_w > 0.0 else 0.0)
	var count_w: float = _count_width(false, px)
	_measured[key] = {&"count": count_w, &"chips": chips, &"line": ceilf(maxf(count_w, chips_w) + 2.0)}
	return _measured[key]


## The width of `zone`'s chip with `marks` marks in type `px`, its count at its
## widest: a ring that holds all it can ask for.
func _chip_width(zone: Dictionary, marks: int, px: int, worded: bool) -> float:
	var most: int = int(zone.get("required", 0)) + GameTypes.WAITING_CAP
	var shown_as: String = Names.observer_tag(int(zone.get("zone_index", 0))) if _tags_drawn(_zones) else count_text(Vector2i(most, most))
	return _face().get_string_size(chip_text(shown_as) if worded else shown_as, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + SIGN_GAP + _marks_w(marks, px)


## The width of the sign and the count at its widest in type `px`, with THE
## WORD or without it.
func _count_width(with_word: bool, px: int) -> float:
	var total: int = _zones.size()
	var text: String = text_for(total, total, with_word).trim_prefix(RING_SIGN + " ")
	return float(px) + SIGN_GAP + _face().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x


## Where something `w` wide whose left edge is `left` in a left-to-right
## drawing is drawn: there, or mirrored right to left.
func _x(left: float, w: float) -> float:
	return size.x - left - w if is_layout_rtl() else left


## The baseline of the text on a line of its own height (ROW BASELINE).
func own_baseline() -> float:
	return RowBaseline.centred(_line_height(drawn_px()), _face(), drawn_px())


## The baseline the text is drawn on (ROW BASELINE): the row's, or centred
## on the readout's own height. The ring sign and the marks are centred on
## that text's middle. Wrapped (LINES), that is the first line's; each
## further line is one line height lower.
func text_baseline() -> float:
	var px: int = drawn_px()
	var further: float = _line_height(px) * float(_lines_at(size.x, px, _chip_word) - 1)
	return RowBaseline.resolve(row_baseline, size.y - further, _face(), px)


func _draw() -> void:
	if _zones.is_empty():
		return
	var face: Font = _face()
	var px: int = drawn_px()
	var baseline: float = text_baseline()
	var mid: float = RowBaseline.middle(baseline, face, px)
	var ink: Color = ThemePalette.text()
	var dim: Color = ThemePalette.text_dim()
	var chips: Array[Dictionary] = _shown_chips()
	var x: float = 0.0
	if chips.is_empty():
		# The ring sign (a ring round a dot), the word, then "1/2".
		var ring_w: float = float(px)
		var center: Vector2 = Vector2(_x(x, ring_w) + ring_w * 0.5, mid)
		draw_arc(center, ring_w * 0.42, 0.0, TAU, 24, dim, maxf(1.2, ring_w * 0.1), true)
		draw_circle(center, ring_w * 0.14, dim, true, -1.0, true)
		x += ring_w + SIGN_GAP
		var met: int = met_count()
		if _worded:
			var word: String = word_for(_zones.size()) + " "
			var word_w: float = face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
			# Right to left the word stands before the count too, at its right.
			draw_string(face, Vector2(_x(x, word_w) + (word_w - face.get_string_size(word.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x if is_layout_rtl() else 0.0), baseline),
				word.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ink)
			x += word_w
		var count: String = "%d/%d" % [met, _zones.size()]
		var count_w: float = face.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
		var color: Color = ThemePalette.good() if met == _zones.size() else ink
		draw_string(face, Vector2(_x(x, count_w), baseline), count, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, color)
	else:
		var radius: float = _mark_radius(px)
		# LINES: the shown chips flow at the drawn width, a line apart.
		var widths: Array[float] = []
		for chip: Dictionary in chips:
			widths.append(face.get_string_size(String(chip["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + SIGN_GAP + _marks_w(int(chip["marks"]), px))
		var lines: Array[int] = chip_lines(widths, size.x - 2.0, CHIP_GAP)
		var step: float = _line_height(px)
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
