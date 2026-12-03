extends Control
## Wave indicator of the HUD (spec 15.14, 5.3): the game's one wave / turn
## readout. One line: a heading ("NEXT WAVE" while planning, "THIS WAVE"
## while that wave's pulse replays, "WAVES" once the level is over), the wave
## number ("4 of 5") and one pip per wave. Pure UI: the board's WavePacer
## (src/main/wave_pacer.gd) feeds it.
##
##     const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
##     var indicator: WaveIndicator = WaveIndicator.new()
##     indicator.set_waves(session.turn_index, session.turns_total)   # planning wave 1
##     indicator.set_waves(turn, total, true)                         # wave `turn` replays
##     indicator.set_waves(total, total, false, true)                 # level over
##     indicator.extra_speech = "Auto-pulse in 23 seconds."           # optional
##
## What the wave brings is SPOKEN here, not drawn (spec 15.34: the per-source
## chips are gone; the Emitters' own plates show the counts on the board):
## set_wave_particles(entries, caption, empty_text) takes the entries of
## GameSession.get_wave_preview() and the accessibility_description reads
## them, one sentence part per Emitter ("Next wave: 3 Amplitude circle
## particles from Emitter 1, moving down; ..."); next_wave_spoken(session)
## is the same text for a session's next wave. The static helpers
## wave_types() / preview_types() / types_text() sum a wave per particle type
## for spoken text (the pacer's "Next: wave 4 of 5, ...").
##
## THE PIPS (never colour alone, spec 14): Synth Console LEDs
##   done      a lit LED with a tick cut into it
##   current   a wide chamfered pill with an outline; while its replay runs it
##             carries a "play" arrow head
##   upcoming  a dark, unlit LED socket with a rim (hollow)
##   The same shapes as the tutorial's StepProgress (StepProgress.draw_pip()). They follow the text on
##   the same line.
## NARROW (a wing 186 px wide, font scale 2.0, many waves; _layout()): when
##   the heading, the readout and the pips do not fit on one line, the
##   heading is dropped first ("4 of 5" and the pips on one line; the
##   heading stays in the accessible name, and the current pip's play arrow
##   still tells a replay). When even that does not fit, the heading comes
##   back and ALL the pips go under the text, on rows of their own: a pip is
##   never left alone beside the text. The choice uses the widest heading and
##   readout of the level (as strip_size()), so it does not change between
##   planning, replay and the end. heading_shown() tells which form is drawn.
##
## Focusable (an info control of the HUD, reached by Tab after the score, the
## required combos and the entropy gauge, those that are shown). Its
## accessibility_name reads the readout, e.g. "Wave 3 of 8, next to pulse. 2
## done, 5 to come." plus `extra_speech`; its accessibility_description reads
## the wave's particles. Sizes follow the font scale, colours the UiStyle tokens (high
## contrast, colour-blind modes). The heading is small JetBrains Mono Bold
## capitals at UiStyle's "section" type step (12 px at font scale 1.0, in
## text.secondary; the rail has no section titles since style spec 4.3 item
## 5), the readout ("4 of 5") JetBrains Mono; call apply_theme() after a
## change. The
## height follows the width it is given (the pips wrap). STRIP: the HUD's
## count line gives it the width of strip_size() (the same all level long;
## total_changed tells the HUD when it changes).
## BASELINE: in the count line the heading and the readout are drawn on the
## row's baseline (row_baseline, the score's), see text_baseline().
## Every text (heading, readout, speech) is in the active language (I18n,
## spec 15.22); `extra_speech` is read as given, so pass it translated.
## Right to left (is_layout_rtl(), Hebrew) the line is mirrored: heading at
## the right edge, the readout left of it, the pips running leftwards.

## The number of waves changed: strip_size() changed (the HUD lays its
## count line out again).
signal total_changed

const GameTypes := preload("res://src/systems/game_types.gd")
const GameSession := preload("res://src/systems/game_session.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const RowBaseline := preload("res://src/ui/row_baseline.gd")
const StepProgress := preload("res://src/ui/step_progress.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")

const STATE_DONE: StringName = &"done"
const STATE_CURRENT: StringName = &"current"
const STATE_UPCOMING: StringName = &"upcoming"
const BASE_FONT: int = 15
## The heading's size: UiStyle.TYPE_SCALE's "section" step (tested equal).
const HEADING_FONT: int = 12
const GAP: float = 6.0
## The caption of a wave sentence when set_wave_particles() is given none.
const DEFAULT_CAPTION: String = "Next wave"
## The sentence of a level with no wave left (passed translated by callers
## that give their own).
const EMPTY_TEXT: String = "Nothing enters this turn."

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

## ROW BASELINE (src/ui/row_baseline.gd): where the row this indicator sits
## in draws its text, from the indicator's top; below 0 (the default) the
## text is centred on its own first line. The HUD sets it for the count line.
var row_baseline: float = -1.0:
	set(value):
		if is_equal_approx(row_baseline, value):
			return
		row_baseline = value
		queue_redraw()

var _layout_width: float = -1.0
## The wave the description reads (set_wave_particles()).
var _wave_entries: Array[Dictionary] = []
var _wave_caption: String = DEFAULT_CAPTION
var _wave_empty_text: String = EMPTY_TEXT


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
	var was: int = total
	total = maxi(0, p_total)
	finished = p_finished
	current = total if finished else clampi(index, 0, maxi(0, total - 1))
	replaying = p_replaying and not finished
	_refresh()
	if total != was:
		total_changed.emit()


## The particles the description reads: the Array from
## GameSession.get_wave_preview() ({source_index, type, count, density, pos,
## dir} per emitting source). `caption` starts the sentence ("Next wave",
## "This wave"; passed translated unless it is the default); `empty_text` is
## read when `entries` is empty and is not the default.
func set_wave_particles(entries: Array[Dictionary], caption: String = DEFAULT_CAPTION, empty_text: String = EMPTY_TEXT) -> void:
	_wave_entries = entries.duplicate()
	_wave_caption = caption
	_wave_empty_text = empty_text
	_update_speech()


## The next wave of `session` as the description reads it.
static func next_wave_spoken(session: GameSession) -> String:
	if session == null:
		return wave_spoken([] as Array[Dictionary])
	return wave_spoken(session.get_wave_preview())


## One wave as a sentence per Emitter: "Next wave: 3 Amplitude circle
## particles from Emitter 1, moving down; ...", or "Next wave: nothing enters
## the grid." (`empty_text`, when given and not the default, replaces it).
static func wave_spoken(entries: Array[Dictionary], caption: String = DEFAULT_CAPTION, empty_text: String = EMPTY_TEXT) -> String:
	var shown_caption: String = I18n.t(DEFAULT_CAPTION) if caption == DEFAULT_CAPTION else caption
	if entries.is_empty():
		if empty_text != EMPTY_TEXT:
			return empty_text
		return I18n.t("%s: nothing enters the grid.") % shown_caption
	var parts: PackedStringArray = PackedStringArray()
	for entry: Dictionary in entries:
		var type: int = entry.get("type", 0)
		var count: int = entry.get("count", 0)
		var density: int = entry.get("density", 1)
		var source_index: int = entry.get("source_index", -1)
		var dir: Vector2i = entry.get("dir", GameTypes.DIR_RIGHT)
		var text: String = I18n.tn("%d %s particle", "%d %s particles", count) % [count, GameTypes.particle_phrase(type)]
		if density > 1:
			text = I18n.t("%s of density %d") % [text, density]
		if source_index >= 0:
			text = I18n.t("%s from %s %d") % [text, Names.EMITTER, source_index + 1]
		text = I18n.t("%s, moving %s") % [text, GameTypes.dir_word(dir)]
		parts.append(text)
	return I18n.t_noted("%s: %s. (wave preview: its heading, the particles)") % [shown_caption, "; ".join(parts)]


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
		return I18n.t("No waves")
	if finished:
		if total == 1:
			return I18n.t("The wave is done")
		return I18n.tn("All %d wave done", "All %d waves done", total) % total
	return I18n.t("Wave %d of %d") % [current + 1, total]


## The heading: "Next wave" / "This wave" / "Waves" (level over). Drawn in
## capitals.
func caption_text() -> String:
	if finished or total <= 0:
		return I18n.t("Waves")
	if replaying:
		return I18n.t("This wave")
	return I18n.t("Next wave")


## The readout after the heading: "4 of 5", "none". A finished level keeps
## the planning form ("5 of 5", all pips done; "done" for one wave), so the
## count line keeps no room for a longer end text; title_text() and
## describe() still say "All 5 waves done".
func short_title_text() -> String:
	if total <= 0:
		return I18n.t("none")
	if finished:
		if total == 1:
			return I18n.t("done")
		return I18n.t("%d of %d") % [total, total]
	return I18n.t("%d of %d") % [current + 1, total]


## Everything as one sentence group for screen readers.
func describe() -> String:
	var parts: PackedStringArray = PackedStringArray()
	if total > 0 and not finished:
		if replaying:
			parts.append(I18n.t("%s, its pulse is running.") % title_text())
		else:
			parts.append(I18n.t("%s, next to pulse.") % title_text())
		var to_come: int = total - current - 1
		parts.append(I18n.t("%d done, %d to come.") % [current, to_come])
	else:
		parts.append(I18n.t_noted("%s. (the wave readout as a sentence)") % title_text())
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


## "3 Amplitude circle particles, 2 Resonance triangle particles" or "nothing enters
## the grid".
static func types_text(types: Array[Dictionary]) -> String:
	if types.is_empty():
		return I18n.t("nothing enters the grid")
	var parts: PackedStringArray = PackedStringArray()
	for entry: Dictionary in types:
		var type: int = int(entry.get("type", 0))
		var count: int = int(entry.get("count", 0))
		parts.append(I18n.tn("%d %s particle", "%d %s particles", count) % [count, GameTypes.particle_phrase(type)])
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
	accessibility_description = wave_spoken(_wave_entries, _wave_caption, _wave_empty_text)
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


## The widest heading and the widest readout of the level, in px (the
## headings of planning, replay and level over; "N of N" and "done").
func _widest_texts() -> Vector2:
	var heading: float = 0.0
	for caption: String in [I18n.t("Next wave"), I18n.t("This wave"), I18n.t("Waves")]:
		heading = maxf(heading, _heading_face().get_string_size(caption.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _heading_px()).x)
	var readouts: Array[String] = [I18n.t("%d of %d") % [total, total]]
	if total == 1:
		readouts.append(I18n.t("done"))
	var text_w: float = 0.0
	for readout: String in readouts:
		text_w = maxf(text_w, _number_face().get_string_size(readout, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _font_px()).x)
	return Vector2(heading, text_w)


## The width of all the pips on one line: one current pip (2.2 sides wide),
## the rest one side, GAP apart.
func _pips_width() -> float:
	var side: float = _pip_side()
	return side * (2.2 + float(maxi(0, total - 1))) + GAP * float(maxi(0, total - 1))


## NARROW: the form for `width`: &"line" (heading, readout and pips on one
## line), &"bare" (no heading: readout and pips on one line) or &"under"
## (heading and readout, all the pips on rows under them). Pure in the
## level's widest texts, so the form holds through a level.
func narrow_form(width: float) -> StringName:
	if total <= 0:
		return &"line"
	var widest: Vector2 = _widest_texts()
	var pips_w: float = _pips_width()
	if widest.x + 8.0 + widest.y + 12.0 + pips_w + 2.0 <= width + 0.5:
		return &"line"
	if widest.y + 12.0 + pips_w + 2.0 <= width + 0.5:
		return &"bare"
	return &"under"


## Whether the heading is drawn at the indicator's own width (NARROW).
func heading_shown() -> bool:
	return narrow_form(size.x) != &"bare"


## Lays the line out for width `width`: {line_h, heading_w (0 when the
## heading is dropped), text_x, pips: [Rect2], height, form} (NARROW in the
## header: the pips follow the text on its line, or all go under it).
func _layout(width: float) -> Dictionary:
	var face: Font = _number_face()
	var line_h: float = face.get_height(_font_px())
	var form: StringName = narrow_form(width)
	var heading_w: float = 0.0
	if form != &"bare":
		heading_w = _heading_face().get_string_size(caption_text().to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _heading_px()).x
	var text_x: float = heading_w + 8.0 if heading_w > 0.0 else 0.0
	var text_w: float = face.get_string_size(short_title_text(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _font_px()).x
	var side: float = _pip_side()
	var pips: Array[Rect2] = []
	var x: float = text_x + text_w + 12.0
	var y: float = (line_h - side) * 0.5
	var bottom: float = line_h
	if form == &"under":
		# All the pips under the text, from the leading edge.
		x = 2.0
		y = bottom + GAP * 0.5
	var avail: float = maxf(side * 3.0, width - 2.0)
	for index: int in total:
		var w: float = _pip_width(index)
		if form == &"under" and x > 2.0 and x + w > avail:
			# More rows of pips: each starts at the leading edge.
			x = 2.0
			y = bottom + GAP * 0.5
		pips.append(Rect2(x, y, w, side))
		bottom = maxf(bottom, y + side)
		x += w + GAP
	if is_layout_rtl():
		# Right to left (Hebrew): heading at the right, the pips run leftwards.
		for index: int in pips.size():
			var rect: Rect2 = pips[index]
			rect.position.x = width - rect.end.x
			pips[index] = rect
	return {"line_h": line_h, "heading_w": heading_w, "text_x": text_x, "text_w": text_w, "pips": pips, "height": bottom + 2.0, "form": form}


func _update_min_size() -> void:
	var width: float = size.x if size.x > 1.0 else 300.0
	_layout_width = size.x
	var height: float = float(_layout(width)["height"])
	if not is_equal_approx(custom_minimum_size.y, height):
		# The width is the HUD's (STRIP): only the height follows the layout.
		custom_minimum_size = Vector2(custom_minimum_size.x, height)


## STRIP: the size the HUD's count line gives it (Hud._line_size()): the
## heading, the readout and every pip on one line, at most `max_width`
## wide (the pips wrap inside that width). The same for every state of the
## level (the widest heading and readout of planning, replay and level
## over), so the count line does not move between waves.
func strip_size(max_width: float) -> Vector2:
	if total <= 0:
		return Vector2.ZERO
	var widest: Vector2 = _widest_texts()
	# The pips, and the 2 px _layout() keeps at the end.
	var width: float = ceilf(widest.x + 8.0 + widest.y + 12.0 + _pips_width() + 2.0)
	var fit: float = minf(width, maxf(1.0, max_width))
	if narrow_form(fit) == &"bare":
		# No heading: the readout and the pips alone, on one line.
		fit = minf(fit, ceilf(widest.y + 12.0 + _pips_width() + 2.0))
	return Vector2(fit, float(_layout(fit)["height"]))


## The face of the heading: JetBrains Mono Bold (the "section" step's face).
static func _heading_face() -> Font:
	return UiStyle.mono_font(UiStyle.WEIGHT_BOLD)


## The face of the readout: JetBrains Mono.
static func _number_face() -> Font:
	return UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)


## The baseline the heading and the readout are drawn on (ROW BASELINE):
## the row's, or centred on the indicator's own first line. The pips keep
## their place on that line.
func text_baseline() -> float:
	var face: Font = _number_face()
	var font_px: int = _font_px()
	var own: float = RowBaseline.centred(face.get_height(font_px), face, font_px)
	if row_baseline < 0.0 or row_baseline + face.get_descent(font_px) > size.y + 0.5:
		return own
	return row_baseline


func _draw() -> void:
	var face: Font = _number_face()
	var layout: Dictionary = _layout(size.x)
	var font_px: int = _font_px()
	var baseline: float = text_baseline()
	# Heading (mono capitals, "section" step, text.secondary), then the readout.
	var heading_w: float = float(layout["heading_w"])
	var heading_x: float = 0.0
	var text_x: float = float(layout["text_x"])
	if is_layout_rtl():
		heading_x = size.x - heading_w
		text_x = maxf(0.0, size.x - text_x - float(layout["text_w"]))
	if heading_w > 0.0:
		draw_string(_heading_face(), Vector2(heading_x, baseline), caption_text().to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _heading_px(), ThemePalette.text_dim())
	draw_string(face, Vector2(text_x, baseline), short_title_text(), HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, size.x - text_x), font_px, ThemePalette.text())
	var pips: Array[Rect2] = []
	pips.assign(layout["pips"])
	for index: int in pips.size():
		_draw_pip(pips[index], pip_state(index))
	if has_focus(true):
		UiStyle.focus_box(UiStyle.CUT_S).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))


func _draw_pip(rect: Rect2, state: StringName) -> void:
	# The shapes are shared with the tutorial's step progress (LEDs).
	var unit: float = rect.size.y / 1.3 if state == STATE_CURRENT else rect.size.y / 1.2
	StepProgress.draw_pip(self, rect.get_center(), unit, state, replaying and state == STATE_CURRENT,
		UiStyle.color(&"light.solus"))
