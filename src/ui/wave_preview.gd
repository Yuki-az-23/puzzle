extends HBoxContainer
## Wave preview (spec 5.3): what will enter the grid on the upcoming turn, one
## chip per emitting source - the particle shape in its type colour, how many,
## their density, the source number and an arrow for the travel direction.
## The HUD's only list of a wave's particles; its heading ("NEXT WAVE" /
## "THIS WAVE") is the WaveIndicator line right above it.
##
##     const WavePreview := preload("res://src/ui/wave_preview.gd")
##     wave_preview.set_wave(session.get_wave_preview())                # planning
##     wave_preview.set_wave(spawned, "This wave")                      # replay
##     wave_preview.set_wave([], "Waves", "No more waves.")             # level over
##
## COMPACT (`compact`, set by the HUD's compact layout): chips at 13 px text
## with a 22 px particle icon (the normal ones are 15 px / 26 px), so a wave
## of several sources takes less height. Rows are CHIP_GAP apart.
##
## Focusable; accessibility_name reads the whole wave, e.g.
## "Next wave: 3 Amplitude circle particles from Emitter 1, moving right."
##
## Languages (spec 15.22): every text is shown in the active language. A
## caption or empty text passed to set_wave() is shown as given, so callers
## pass it translated (I18n.t("This wave")); the defaults (DEFAULT_CAPTION,
## EMPTY_TEXT) are translated here.

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const Particle := preload("res://src/particles/particle.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")

## Shown when no source emits.
const EMPTY_TEXT: String = "Nothing enters this turn."
## The caption when set_wave() is given none.
const DEFAULT_CAPTION: String = "Next wave"
## Gap between chips and between rows of chips.
const CHIP_GAP: int = 4
## Chip text size and smallest icon, normal and compact.
const CHIP_FONT: int = 15
const CHIP_ICON: float = 26.0
const COMPACT_CHIP_FONT: int = 13
const COMPACT_CHIP_ICON: float = 22.0

var _entries: Array[Dictionary] = []
var _flow: HFlowContainer = null
var _empty_label: Label = null
var _caption: String = DEFAULT_CAPTION
var _empty_text: String = EMPTY_TEXT
## The compact form (see the header).
var compact: bool = false:
	set(value):
		if compact != value:
			compact = value
			apply_theme()


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	_flow = HFlowContainer.new()
	_flow.name = "Chips"
	_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_flow.add_theme_constant_override(&"h_separation", CHIP_GAP)
	_flow.add_theme_constant_override(&"v_separation", CHIP_GAP)
	add_child(_flow)
	_empty_label = ThemePalette.make_label(_empty_text, 14, ThemePalette.text_dim())
	_empty_label.visible = false
	_flow.add_child(_empty_label)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_rebuild()


## Shows a wave: the Array from GameSession.get_wave_preview()
## ({source_index, type, count, density, pos, dir} per emitting source).
## `caption` starts the screen-reader text ("Next wave", "This wave");
## `empty_text` is shown (and read) when `entries` is empty.
func set_wave(entries: Array[Dictionary], caption: String = DEFAULT_CAPTION, empty_text: String = EMPTY_TEXT) -> void:
	_entries = entries.duplicate()
	_caption = caption
	_empty_text = empty_text
	if is_inside_tree():
		_rebuild()


## Re-reads font scale and colours.
func apply_theme() -> void:
	if is_inside_tree():
		_rebuild()


## The whole wave as one sentence for screen readers.
func describe() -> String:
	if _entries.is_empty():
		if _empty_text != EMPTY_TEXT:
			return _empty_text
		return I18n.t("%s: nothing enters the grid.") % _shown_caption()
	var parts: PackedStringArray = PackedStringArray()
	for entry: Dictionary in _entries:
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
	return I18n.t_noted("%s: %s. (wave preview: its heading, the particles)") % [_shown_caption(), "; ".join(parts)]


func _shown_caption() -> String:
	return I18n.t(DEFAULT_CAPTION) if _caption == DEFAULT_CAPTION else _caption


func _shown_empty_text() -> String:
	return I18n.t(EMPTY_TEXT) if _empty_text == EMPTY_TEXT else _empty_text


func _rebuild() -> void:
	if _flow == null:
		return
	for child: Node in _flow.get_children():
		if child != _empty_label:
			_flow.remove_child(child)
			child.queue_free()
	_empty_label.visible = _entries.is_empty()
	_empty_label.text = _shown_empty_text()
	ThemePalette.style_label(_empty_label, 14, ThemePalette.text_dim())
	for entry: Dictionary in _entries:
		_flow.add_child(_make_chip(entry))
	accessibility_name = describe()
	accessibility_description = I18n.t("Particles that the %s emit when you start the pulse.") % Names.EMITTERS
	queue_redraw()


func _chip_text(entry: Dictionary) -> String:
	var count: int = entry.get("count", 0)
	var density: int = entry.get("density", 1)
	var source_index: int = entry.get("source_index", -1)
	var text: String = "x%d" % count
	if density > 1:
		text = I18n.t("%s d%d") % [text, density]
	if source_index >= 0:
		text = "%s %s" % [text, I18n.t("S%d") % (source_index + 1)]
	return text


func _chip_font() -> int:
	return ThemePalette.font_size(COMPACT_CHIP_FONT if compact else CHIP_FONT)


func _chip_icon() -> float:
	return maxf(COMPACT_CHIP_ICON if compact else CHIP_ICON, float(_chip_font()) * 1.7)


func _make_chip(entry: Dictionary) -> Control:
	var chip: Control = Control.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font_size: int = _chip_font()
	var icon: float = _chip_icon()
	var text_width: float = ThemePalette.font().get_string_size(_chip_text(entry), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	chip.custom_minimum_size = Vector2(icon + 4.0 + text_width + 4.0 + icon * 0.5 + 6.0, icon + 6.0)
	chip.draw.connect(_draw_chip.bind(chip, entry))
	return chip


func _draw_chip(chip: Control, entry: Dictionary) -> void:
	var type: int = entry.get("type", 0)
	var dir: Vector2i = entry.get("dir", GameTypes.DIR_RIGHT)
	var font_size: int = _chip_font()
	var icon: float = _chip_icon()
	var height: float = chip.size.y
	var color: Color = ThemePalette.particle_color(type)
	var box: ThemePalette.ChamferStyleBox = ThemePalette.panel_stylebox(Color(color.r, color.g, color.b, 0.12), Color(color.r, color.g, color.b, 0.8), 8, 0)
	box.draw(chip.get_canvas_item(), Rect2(Vector2.ZERO, chip.size))
	Particle.draw_icon(chip, Vector2(icon * 0.5 + 4.0, height * 0.5), icon * 0.36, type)
	var face: Font = ThemePalette.font()
	var text: String = _chip_text(entry)
	var text_width: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var baseline: float = height * 0.5 + (face.get_ascent(font_size) - face.get_descent(font_size)) * 0.5
	chip.draw_string(face, Vector2(icon + 4.0, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, ThemePalette.text())
	# Travel direction.
	var arrow_center: Vector2 = Vector2(icon + 4.0 + text_width + 4.0 + icon * 0.25, height * 0.5)
	var facing: Vector2 = Vector2(dir)
	ThemePalette.draw_arrow_head(chip, arrow_center + facing * icon * 0.26, facing, icon * 0.36, icon * 0.42, ThemePalette.text())
	chip.draw_line(arrow_center - facing * icon * 0.26, arrow_center, ThemePalette.text(), 2.0)


func _draw() -> void:
	if has_focus():
		UiStyle.focus_box(UiStyle.CUT_S).draw(get_canvas_item(), Rect2(Vector2.ZERO, size))
