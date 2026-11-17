extends Control
## Wave indicator of the HUD (spec 15.14, 5.3): the game's one wave / turn
## readout. One line: a heading that also titles the HUD's per-source wave
## list below it ("NEXT WAVE" while planning, "THIS WAVE" while that wave's
## pulse replays, "WAVES" once the level is over), the wave number ("4 of 5")
## and one pip per wave. Pure UI: the board's WavePacer
## (src/main/wave_pacer.gd) feeds it.
##
##     const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
##     var indicator: WaveIndicator = WaveIndicator.new()
##     indicator.set_waves(session.turn_index, session.turns_total)   # planning wave 1
##     indicator.set_waves(turn, total, true)                         # wave `turn` replays
##     indicator.set_waves(total, total, false, true)                 # level over
##     indicator.extra_speech = "Auto-pulse in 23 seconds."           # optional
##
## What the wave brings is NOT drawn here: the HUD's WavePreview
## (src/ui/wave_preview.gd), right below, lists it per source. The static
## helpers wave_types() / preview_types() / types_text() sum a wave per
## particle type for spoken text (the pacer's "Next: wave 4 of 5, ...").
##
## THE PIPS (never colour alone, spec 14)
##   done      a small filled circle with a tick cut into it
##   current   a wide filled pill with an outline; while its replay runs it
##             carries a "play" arrow head
##   upcoming  a hollow ring
##   The same shapes as the tutorial's StepProgress. They follow the text on
##   the same line and wrap onto more rows only when the panel is too narrow
##   (font scale 2.0, many waves).
##
## Focusable (an info control of the HUD, reached by Tab after the score, the
## required combos and the entropy gauge, those that are shown). Its
## accessibility_name reads the readout, e.g. "Wave 3 of 8, next to pulse. 2
## done, 5 to come." plus `extra_speech`; the particles are read by the
## WavePreview. Sizes follow the font scale, colours ThemePalette (high
## contrast, colour-blind palettes); call apply_theme() after a change. The
## height follows the width it is given (the pips wrap).

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const LevelData := preload("res://src/levels/level_data.gd")

const STATE_DONE: StringName = &"done"
const STATE_CURRENT: StringName = &"current"
const STATE_UPCOMING: StringName = &"upcoming"
const BASE_FONT: int = 15
## The heading has the size of the HUD's section titles.
const HEADING_FONT: int = 12
const GAP: float = 6.0

## Waves of the level.
var total: int = 0
## The wave being planned or replayed (0-based); `total` once the level is over.
var current: int = 0
## True while the current wave's replay runs.
var replaying: bool = false
## True once the level is over: every pip is done.
var finished: bool = false
## Appended to the accessible text (the pacer puts the timer there).
var extra_speech: String = "":
	set(value):
		if extra_speech != value:
			extra_speech = value
			_update_speech()

var _layout_width: float = -1.0


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _ready() -> void:
	_update_min_size()
	_update_speech()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and not is_equal_approx(size.x, _layout_width):
		_update_min_size()
		queue_redraw()


# ----------------------------------------------------------------------------
# Public API
# ----------------------------------------------------------------------------

## Which wave is shown and how: `index` 0-based, `p_replaying` while its pulse
## replays, `p_finished` once the level is over.
func set_waves(index: int, p_total: int, p_replaying: bool = false, p_finished: bool = false) -> void:
	total = maxi(0, p_total)
	finished = p_finished
	current = total if finished else clampi(index, 0, maxi(0, total - 1))
	replaying = p_replaying and not finished
	_refresh()


## Re-reads font scale and colours.
func apply_theme() -> void:
	_refresh()


## STATE_DONE, STATE_CURRENT or STATE_UPCOMING for pip `index`.
func pip_state(index: int) -> StringName:
	if finished or index < current:
		return STATE_DONE
	if index == current:
		return STATE_CURRENT
	return STATE_UPCOMING


## "Wave 3 of 8" (or "All 8 waves done").
func title_text() -> String:
	if total <= 0:
		return "No waves"
	if finished:
		return "All %d waves done" % total if total != 1 else "The wave is done"
	return "Wave %d of %d" % [current + 1, total]


## The heading: "Next wave" / "This wave" / "Waves" (level over). Drawn in
## capitals; it titles the HUD's per-source wave list too.
func caption_text() -> String:
	if finished or total <= 0:
		return "Waves"
	return "This wave" if replaying else "Next wave"


## The readout after the heading: "4 of 5", "all 8 done", "none".
func short_title_text() -> String:
	if total <= 0:
		return "none"
	if finished:
		return "all %d done" % total if total != 1 else "done"
	return "%d of %d" % [current + 1, total]


## Everything as one sentence group for screen readers.
func describe() -> String:
	var parts: PackedStringArray = PackedStringArray()
	if total > 0 and not finished:
		parts.append("%s, %s." % [title_text(), "its pulse is running" if replaying else "next to pulse"])
		var to_come: int = total - current - 1
		parts.append("%d done, %d to come." % [current, to_come])
	else:
		parts.append(title_text() + ".")
	if not extra_speech.is_empty():
		parts.append(extra_speech)
	return " ".join(parts)


## The particles of wave `turn` of `level`, summed per type in type order:
## [{type, count}]. Types that emit nothing are left out.
static func wave_types(level: LevelData, turn: int) -> Array[Dictionary]:
	var counts: Dictionary[int, int] = {}
	if level != null:
		for source: LevelData.SourceDef in level.sources:
			var count: int = source.count_for_turn(turn)
			if count > 0:
				counts[source.type] = counts.get(source.type, 0) + count
	return _sorted(counts)


## The same from GameSession.get_wave_preview() entries ({type, count, ...}).
static func preview_types(entries: Array[Dictionary]) -> Array[Dictionary]:
	var counts: Dictionary[int, int] = {}
	for entry: Dictionary in entries:
		var type: int = int(entry.get("type", 0))
		var count: int = int(entry.get("count", 0))
		if count > 0:
			counts[type] = counts.get(type, 0) + count
	return _sorted(counts)


## "3 Red circle particles, 2 Blue triangle particles" or "nothing enters
## the grid".
static func types_text(types: Array[Dictionary]) -> String:
	if types.is_empty():
		return "nothing enters the grid"
	var parts: PackedStringArray = PackedStringArray()
	for entry: Dictionary in types:
		var type: int = int(entry.get("type", 0))
		var count: int = int(entry.get("count", 0))
		parts.append("%d %s %s particle%s" % [count, GameTypes.particle_type_name(type),
			String(GameTypes.particle_shape(type)), "" if count == 1 else "s"])
	return ", ".join(parts)


static func _sorted(counts: Dictionary[int, int]) -> Array[Dictionary]:
	var types: Array[int] = []
	types.assign(counts.keys())
	types.sort()
	var list: Array[Dictionary] = []
	for type: int in types:
		list.append({"type": type, "count": counts[type]})
	return list


# ----------------------------------------------------------------------------
# Layout and drawing
# ----------------------------------------------------------------------------

func _refresh() -> void:
	_update_min_size()
	_update_speech()
	queue_redraw()


func _update_speech() -> void:
	accessibility_name = describe()
	accessibility_description = "Waves of this level: which one comes next and how many are left. The particles it brings are listed below, per source."
	tooltip_text = accessibility_name


func _font_px() -> int:
	return ThemePalette.font_size(BASE_FONT)


func _heading_px() -> int:
	return ThemePalette.font_size(HEADING_FONT)


func _pip_side() -> float:
	return maxf(12.0, float(_font_px()) * 0.85)


func _pip_width(index: int) -> float:
	var side: float = _pip_side()
	return side * 2.2 if pip_state(index) == STATE_CURRENT else side


## Lays the line out for width `width`: {line_h, heading_w, pips: [Rect2],
## height}. The pips follow the text and wrap onto rows of their own.
func _layout(width: float) -> Dictionary:
	var face: Font = ThemePalette.font()
	var line_h: float = face.get_height(_font_px())
	var heading_w: float = face.get_string_size(caption_text().to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _heading_px()).x
	var text_w: float = face.get_string_size(short_title_text(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _font_px()).x
	var side: float = _pip_side()
	var pips: Array[Rect2] = []
	var left: float = heading_w + 8.0 + text_w + 12.0
	var x: float = left
	var y: float = (line_h - side) * 0.5
	var bottom: float = line_h
	var avail: float = maxf(side * 3.0, width - 2.0)
	for index: int in total:
		var w: float = _pip_width(index)
		if x > 2.0 and x + w > avail:
			# Wrap: the next rows start at the left edge.
			x = 2.0
			y = bottom + GAP * 0.5
		pips.append(Rect2(x, y, w, side))
		bottom = maxf(bottom, y + side)
		x += w + GAP
	return {"line_h": line_h, "heading_w": heading_w, "pips": pips, "height": bottom + 2.0}


func _update_min_size() -> void:
	var width: float = size.x if size.x > 1.0 else 300.0
	_layout_width = size.x
	var height: float = float(_layout(width)["height"])
	if not is_equal_approx(custom_minimum_size.y, height):
		custom_minimum_size = Vector2(0.0, height)


func _draw() -> void:
	var face: Font = ThemePalette.font()
	var layout: Dictionary = _layout(size.x)
	var font_px: int = _font_px()
	var line_h: float = float(layout["line_h"])
	var baseline: float = line_h * 0.5 + (face.get_ascent(font_px) - face.get_descent(font_px)) * 0.5
	# Heading, in the style of the HUD's section titles, then the readout.
	draw_string(face, Vector2(0.0, baseline), caption_text().to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _heading_px(), ThemePalette.text_dim())
	var text_x: float = float(layout["heading_w"]) + 8.0
	draw_string(face, Vector2(text_x, baseline), short_title_text(), HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, size.x - text_x), font_px, ThemePalette.text())
	var pips: Array[Rect2] = []
	pips.assign(layout["pips"])
	for index: int in pips.size():
		_draw_pip(pips[index], pip_state(index))
	if has_focus():
		draw_rect(Rect2(Vector2(-3.0, -3.0), size + Vector2(6.0, 6.0)), ThemePalette.focus(), false, 2.0)


func _draw_pip(rect: Rect2, state: StringName) -> void:
	var center: Vector2 = rect.get_center()
	var radius: float = rect.size.y * 0.5
	var line: float = maxf(2.0, radius * 0.28)
	match state:
		STATE_DONE:
			var fill: Color = ThemePalette.good()
			draw_circle(center, radius * 0.82, fill, true, -1.0, true)
			# A tick cut into the disc.
			var cut: Color = ThemePalette.panel()
			var a: Vector2 = center + Vector2(-radius * 0.42, 0.0)
			var b: Vector2 = center + Vector2(-radius * 0.1, radius * 0.34)
			var c: Vector2 = center + Vector2(radius * 0.46, -radius * 0.36)
			draw_polyline(PackedVector2Array([a, b, c]), cut, maxf(1.6, radius * 0.26), true)
		STATE_CURRENT:
			var box: StyleBoxFlat = StyleBoxFlat.new()
			box.bg_color = ThemePalette.accent()
			box.border_color = ThemePalette.text()
			box.set_border_width_all(int(maxf(2.0, line * 0.8)))
			box.set_corner_radius_all(int(radius))
			box.anti_aliasing = true
			draw_style_box(box, rect)
			if replaying:
				var on_fill: Color = ThemePalette.contrast_on(ThemePalette.accent())
				ThemePalette.draw_arrow_head(self, center + Vector2(radius * 0.45, 0.0), Vector2.RIGHT, radius * 0.9, radius * 0.95, on_fill)
		_:
			draw_arc(center, radius * 0.78, 0.0, TAU, 24, ThemePalette.text_dim(), line, true)
