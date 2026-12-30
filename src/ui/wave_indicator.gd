extends Control
## Wave indicator of the HUD (spec 15.14, 5.3): the game's one wave / turn
## readout. One line: a heading ("NEXT WAVE" while planning, "THIS WAVE"
## while that wave's pulse replays, "WAVES" once the level is played to its
## end, "WAVE" once the try has ended in an earlier wave), the wave
## number ("4 of 5") and one pip per wave. Pure UI: the board's WavePacer
## (src/main/wave_pacer.gd) feeds it.
##
##     const WaveIndicator := preload("res://src/ui/wave_indicator.gd")
##     var indicator: WaveIndicator = WaveIndicator.new()
##     indicator.set_waves(session.turn_index, session.turns_total)   # planning wave 1
##     indicator.set_waves(turn, total, true)                         # wave `turn` replays
##     indicator.set_waves(turn, total, false, true)                  # over, in wave `turn`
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
##   ended     THE ENDED WAVE (fault M18): the current wave's pill with a
##             "stop" square cut into it. A try that ended before the last
##             wave keeps the wave it ended in ("WAVE 3 of 4"), ticks before
##             it, empty sockets after it.
##   The same shapes as the tutorial's StepProgress (StepProgress.draw_pip(),
##   which has no ended step). They follow the text on the same line.
## NARROW (a wing 186 px wide, font scale 2.0, many waves; narrow_form(),
##   _fit()): a count without its word tells a newcomer nothing (mobile audit
##   design 2026-12-22, E6), so every form keeps one. &"line": heading,
##   readout and pips on one line. Where that does not fit, &"word": "Wave 1
##   of 3" and the pips on one line, the type down to WORD_SHARE of the
##   wanted one (the current pip's play arrow still tells a replay). Where
##   that does not fit either, &"under": the heading and the readout, their
##   type lowered until they fit, and ALL the pips on rows of their own under
##   them: a pip is never left alone beside the text. No type goes under
##   UiStyle.MIN_TEXT_PX. The choice uses the widest texts of the level (as
##   strip_size()), so it does not change between planning, replay and the
##   end.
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
## CENTRED (`centred`, set by the HUD while its header is centred): in the
## &"under" form, whose width is the whole row's, text and pips stand as one
## block in the middle of it; the block is as wide as the level's widest, so
## a replay does not move it.
## BASELINE: in the count line the heading and the readout are drawn on the
## row's baseline (row_baseline, set by the HUD), see text_baseline(), and
## the pips on the middle of that text.
## Every text (heading, readout, speech) is in the active language (I18n,
## spec 15.22); `extra_speech` is read as given, so pass it translated. The
## drawn "Next wave" is a key of its own (next_caption()), so a language with
## a long word for it can shorten what is drawn and still speak it in full.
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
const STATE_ENDED: StringName = &"ended"
const BASE_FONT: int = 15
## The heading's size: UiStyle.TYPE_SCALE's "section" step (tested equal).
const HEADING_FONT: int = 12
const GAP: float = 6.0
## NARROW, the word form: the least share of the wanted type, and the gaps
## between the pips and before them.
const WORD_SHARE: float = 0.75
const WORD_PIP_GAP: float = 4.0
const WORD_GAP: float = 10.0
## The caption of a wave sentence when set_wave_particles() is given none.
const DEFAULT_CAPTION: String = "Next wave"
## The sentence of a level with no wave left (passed translated by callers
## that give their own).
const EMPTY_TEXT: String = "Nothing enters this turn."

## Waves of the level.
var total: int = 0
## The wave being planned or replayed, or the one the try ended in (0-based);
## `total` once the level is played to its end.
var current: int = 0
## True while the current wave's replay runs.
var replaying: bool = false
## True once the level is over: every pip is done, or ended_early().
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

## CENTRED in the header.
var centred: bool = false:
	set(value):
		if centred != value:
			centred = value
			queue_redraw()

var _layout_width: float = -1.0
## The wave the description reads (set_wave_particles()).
var _wave_entries: Array[Dictionary] = []
var _wave_caption: String = DEFAULT_CAPTION
var _wave_empty_text: String = EMPTY_TEXT


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_PASS
	# No wider than its strip_size(): alone on a row of the count line it is
	# centred there (HEADER TEXT in hud.gd).
	size_flags_horizontal = Control.SIZE_FILL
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
## replays, `p_finished` once the level is over (`index` is then the wave it
## ended in).
func set_waves(index: int, p_total: int, p_replaying: bool = false, p_finished: bool = false) -> void:
	var was: int = total
	total = maxi(0, p_total)
	finished = p_finished
	current = total if finished and index >= total - 1 else clampi(index, 0, maxi(0, total - 1))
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
			text = I18n.tn("%s worth %d", "%s worth %d each", count) % [text, density]
		if source_index >= 0:
			text = I18n.t("%s from %s %d") % [text, Names.EMITTER, source_index + 1]
		text = I18n.t("%s, moving %s") % [text, GameTypes.dir_word(dir)]
		parts.append(text)
	return I18n.t_noted("%s: %s. (wave preview: its heading, the particles)") % [shown_caption, "; ".join(parts)]


## Re-reads font scale and colours.
func apply_theme() -> void:
	_refresh()


## THE ENDED WAVE: the try is over, and wave `current` was not the last.
func ended_early() -> bool:
	return finished and current < total


## STATE_DONE, STATE_CURRENT, STATE_ENDED or STATE_UPCOMING for pip `index`.
func pip_state(index: int) -> StringName:
	if index < current:
		return STATE_DONE
	if index == current:
		return STATE_ENDED if finished else STATE_CURRENT
	return STATE_UPCOMING


## "Wave 3 of 8" (or "All 8 waves done").
func title_text() -> String:
	if total <= 0:
		return I18n.t("No waves")
	if finished and not ended_early():
		if total == 1:
			return I18n.t("The wave is done")
		return I18n.tn("All %d wave done", "All %d waves done", total) % total
	return I18n.t("Wave %d of %d") % [current + 1, total]


## The heading: "Next wave" / "This wave" / "Waves" (level over) / "Wave"
## (over before its last wave). Drawn in capitals.
func caption_text() -> String:
	if ended_early():
		return I18n.t("Wave")
	if finished or total <= 0:
		return I18n.t("Waves")
	if replaying:
		return I18n.t("This wave")
	return next_caption()


## The heading while planning, as drawn. It is the widest of the four
## headings, so its length decides what stands beside the readout on a phone.
static func next_caption() -> String:
	return I18n.t_noted("Next wave (the heading over the board, short)")


## The readout after the heading: "4 of 5", "none". A level played to its
## end keeps the planning form ("5 of 5", all pips done; "done" for one wave), so the
## count line keeps no room for a longer end text; title_text() and
## describe() still say "All 5 waves done".
func short_title_text() -> String:
	if total <= 0:
		return I18n.t("none")
	if finished and not ended_early():
		if total == 1:
			return I18n.t("done")
		return I18n.t("%d of %d") % [total, total]
	return I18n.t("%d of %d") % [current + 1, total]


## Everything as one sentence group for screen readers.
func describe() -> String:
	var parts: PackedStringArray = PackedStringArray()
	if ended_early():
		parts.append(I18n.t("%s, the try ended here. %d done.") % [title_text(), current])
	elif total > 0 and not finished:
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


## The heading's type beside a readout in `px`.
func _heading_px(px: int) -> int:
	return maxi(UiStyle.MIN_TEXT_PX, roundi(float(ThemePalette.font_size(HEADING_FONT)) * float(px) / float(_font_px())))


## The gap between the heading and a readout in `px`: it grows with the type,
## so the two never read as one word.
static func heading_gap(px: int) -> float:
	return maxf(8.0, roundf(float(px) * 0.5))


static func _pip_side(px: int) -> float:
	return maxf(12.0, float(px) * 0.85)


func _pip_width(index: int, px: int) -> float:
	var side: float = _pip_side(px)
	return side * 2.2 if index == current else side


## The widest heading and the widest readout of the level, in px (the
## headings of planning, replay and level over; "N of N" and "done").
func _widest_texts(px: int) -> Vector2:
	var heading: float = 0.0
	for caption: String in [next_caption(), I18n.t("This wave"), I18n.t("Waves"), I18n.t("Wave")]:
		heading = maxf(heading, _text_width(_heading_face(), caption.to_upper(), _heading_px(px)))
	var readouts: Array[String] = [I18n.t("%d of %d") % [total, total]]
	if total == 1:
		readouts.append(I18n.t("done"))
	var text_w: float = 0.0
	for readout: String in readouts:
		text_w = maxf(text_w, _text_width(_number_face(), readout, px))
	return Vector2(heading, text_w)


## The width of all the pips on one line: one current pip (2.2 sides wide),
## the rest one side, `gap` apart.
func _pips_width(px: int, gap: float = GAP) -> float:
	return _pip_side(px) * (2.2 + float(maxi(0, total - 1))) + gap * float(maxi(0, total - 1))


## The widths of the three forms (NARROW) with the readout in `px`; 2 px stay
## free at the end.
func _line_width(px: int) -> float:
	var widest: Vector2 = _widest_texts(px)
	return ceilf(widest.x + heading_gap(px) + widest.y + 12.0 + _pips_width(px) + 2.0)


func _word_width(px: int) -> float:
	return ceilf(_text_width(_number_face(), I18n.t("Wave %d of %d") % [total, total], px) + WORD_GAP + _pips_width(px, WORD_PIP_GAP) + 2.0)


func _under_width(px: int) -> float:
	var widest: Vector2 = _widest_texts(px)
	return ceilf(widest.x + heading_gap(px) + widest.y)


## NARROW: {form, px} for `width`: &"line", &"word" or &"under", and the
## readout's type.
func _fit(width: float) -> Dictionary:
	var wanted: int = _font_px()
	if total <= 0 or _line_width(wanted) <= width + 0.5:
		return {"form": &"line", "px": wanted}
	var px: int = wanted
	while px >= UiStyle.MIN_TEXT_PX and float(px) >= float(wanted) * WORD_SHARE:
		if _word_width(px) <= width + 0.5:
			return {"form": &"word", "px": px}
		px -= 1
	px = wanted
	while px > UiStyle.MIN_TEXT_PX and _under_width(px) > width + 0.5:
		px -= 1
	return {"form": &"under", "px": px}


## NARROW: the form drawn at `width`.
func narrow_form(width: float) -> StringName:
	return _fit(width)["form"]


static func _text_width(face: Font, text: String, px: int) -> float:
	return face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x


## Lays the line out for width `width`: {line_h, px (the readout's type),
## heading_w (0 when the readout carries its word itself), text (the
## readout), inset (CENTRED: what stays free before the heading), text_x,
## text_w, pips: [Rect2], height, form} (NARROW in the header: the pips
## follow the text on its line, on its middle (BASELINE), or all go under it).
func _layout(width: float) -> Dictionary:
	var face: Font = _number_face()
	var fit: Dictionary = _fit(width)
	var px: int = fit["px"]
	var form: StringName = fit["form"]
	var line_h: float = face.get_height(px)
	var heading_w: float = 0.0
	var text: String = short_title_text()
	if form == &"word":
		text = I18n.t("Wave %d of %d") % [mini(current + 1, total), total]
	else:
		heading_w = _text_width(_heading_face(), caption_text().to_upper(), _heading_px(px))
	var text_x: float = heading_w + heading_gap(px) if heading_w > 0.0 else 0.0
	var text_w: float = _text_width(face, text, px)
	var side: float = _pip_side(px)
	var gap: float = WORD_PIP_GAP if form == &"word" else GAP
	var pips: Array[Rect2] = []
	var x: float = text_x + text_w + (WORD_GAP if form == &"word" else 12.0)
	var y: float = (line_h - side) * 0.5
	var bottom: float = line_h
	if form == &"under":
		# All the pips under the text, from the leading edge.
		x = 2.0
		y = bottom + GAP * 0.5
	var avail: float = maxf(side * 3.0, width - 2.0)
	for index: int in total:
		var w: float = _pip_width(index, px)
		if form == &"under" and x > 2.0 and x + w > avail:
			# More rows of pips: each starts at the leading edge.
			x = 2.0
			y = bottom + GAP * 0.5
		pips.append(Rect2(x, y, w, side))
		bottom = maxf(bottom, y + side)
		x += w + gap
	var inset: float = 0.0
	if centred and form == &"under":
		var block: float = _under_width(px)
		for pip: Rect2 in pips:
			block = maxf(block, pip.end.x)
		inset = maxf(0.0, floorf((width - block) * 0.5))
	# The pips go where the text goes.
	var lower: Vector2 = Vector2(inset, text_baseline() - own_baseline())
	for index: int in pips.size():
		pips[index].position += lower
	if is_layout_rtl():
		# Right to left (Hebrew): heading at the right, the pips run leftwards.
		for index: int in pips.size():
			var rect: Rect2 = pips[index]
			rect.position.x = width - rect.end.x
			pips[index] = rect
	return {"line_h": line_h, "px": px, "heading_w": heading_w, "text": text, "inset": inset, "text_x": inset + text_x, "text_w": text_w, "pips": pips, "height": bottom + 2.0, "form": form}


func _update_min_size() -> void:
	var width: float = size.x if size.x > 1.0 else 300.0
	_layout_width = size.x
	var height: float = float(_layout(width)["height"])
	if not is_equal_approx(custom_minimum_size.y, height):
		# The width is the HUD's (STRIP): only the height follows the layout.
		custom_minimum_size = Vector2(custom_minimum_size.x, height)


## STRIP: the size the HUD's count line gives it (Hud._count_fit()) in a row
## at most `max_width` wide (NARROW): the width of its form, the same for
## every state of the level (the widest texts of planning, replay and level
## over), so the count line does not move between waves.
func strip_size(max_width: float) -> Vector2:
	if total <= 0:
		return Vector2.ZERO
	var fit: Dictionary = _fit(max_width)
	var width: float = maxf(1.0, max_width)
	if fit["form"] == &"line":
		width = _line_width(int(fit["px"]))
	elif fit["form"] == &"word":
		width = _word_width(int(fit["px"]))
	return Vector2(width, float(_layout(width)["height"]))


## The face of the heading: JetBrains Mono Bold (the "section" step's face).
static func _heading_face() -> Font:
	return UiStyle.mono_font(UiStyle.WEIGHT_BOLD)


## The face of the readout: JetBrains Mono.
static func _number_face() -> Font:
	return UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)


## The baseline the heading and the readout are drawn on (ROW BASELINE):
## the row's, or centred on the indicator's own first line. The pips stand
## on the middle of the text.
func text_baseline() -> float:
	var face: Font = _number_face()
	var font_px: int = _fit(size.x)["px"]
	if row_baseline < 0.0 or row_baseline + face.get_descent(font_px) > size.y + 0.5:
		return own_baseline()
	return row_baseline


## The baseline of the first line on its own height (ROW BASELINE).
func own_baseline() -> float:
	var font_px: int = _fit(size.x)["px"]
	return RowBaseline.centred(_number_face().get_height(font_px), _number_face(), font_px)


## What the readout draws now, in its own pixels: less than its size, which
## keeps room for the widest state of the level (STRIP). A frame round the
## readout goes round this (TutorialPlayer.shown_rect()).
func drawn_rect() -> Rect2:
	var layout: Dictionary = _layout(size.x)
	var wide: float = float(layout["text_x"]) + float(layout["text_w"])
	var pips: Array[Rect2] = []
	pips.assign(layout["pips"])
	for pip: Rect2 in pips:
		wide = maxf(wide, size.x - pip.position.x if is_layout_rtl() else pip.end.x)
	wide = minf(wide + 2.0, size.x)
	var inset: float = layout["inset"]
	return Rect2(size.x - wide if is_layout_rtl() else inset, 0.0, wide - inset, size.y)


func _draw() -> void:
	var face: Font = _number_face()
	var layout: Dictionary = _layout(size.x)
	var font_px: int = layout["px"]
	var baseline: float = text_baseline()
	# Heading (mono capitals, "section" step, text.secondary), then the readout.
	var heading_w: float = float(layout["heading_w"])
	var heading_x: float = float(layout["inset"])
	var text_x: float = float(layout["text_x"])
	if is_layout_rtl():
		heading_x = size.x - heading_x - heading_w
		text_x = maxf(0.0, size.x - text_x - float(layout["text_w"]))
	if heading_w > 0.0:
		draw_string(_heading_face(), Vector2(heading_x, baseline), caption_text().to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, _heading_px(font_px), ThemePalette.text_dim())
	draw_string(face, Vector2(text_x, baseline), layout["text"] as String, HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, size.x - text_x), font_px, ThemePalette.text())
	var pips: Array[Rect2] = []
	pips.assign(layout["pips"])
	for index: int in pips.size():
		_draw_pip(pips[index], pip_state(index))
	if has_focus(true):
		UiStyle.focus_box(UiStyle.CUT_S).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))


func _draw_pip(rect: Rect2, state: StringName) -> void:
	if state == STATE_ENDED:
		# The current wave's pill, with the "stop" square where a running
		# pulse has its "play" arrow.
		StepProgress.draw_pip(self, rect.get_center(), rect.size.y / 1.3, STATE_CURRENT, false, UiStyle.color(&"light.solus"))
		var side: float = maxf(4.0, roundf(rect.size.y * 0.42))
		draw_rect(Rect2(rect.get_center() - Vector2(side, side) * 0.5, Vector2(side, side)), UiStyle.color(&"surface.panel"))
		return
	# The shapes are shared with the tutorial's step progress (LEDs).
	var unit: float = rect.size.y / 1.3 if state == STATE_CURRENT else rect.size.y / 1.2
	StepProgress.draw_pip(self, rect.get_center(), unit, state, replaying and state == STATE_CURRENT,
		UiStyle.color(&"light.solus"))
