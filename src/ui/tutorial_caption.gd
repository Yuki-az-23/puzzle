extends Control
## The animated caption of a tutorial step (spec 15.10): a few large words
## that appear one after another, in step with the demonstration next to them.
##
##     const TutorialCaption := preload("res://src/ui/tutorial_caption.gd")
##     caption.set_words(step.shown_words())   # in the active language
##     caption.start(false)          # part 1 appears word by word
##     caption.reveal_segment(1)     # part 2 (after "|"), when the cue happens
##     caption.words()               # the words it draws (set_words())
##
## - A plain word is drawn in the text colour.
## - An emphasised word ("[adder:Kin]") is drawn in the colour of the thing
##   it names, with a small picture of that thing in front of it and a line
##   under it, so it never relies on colour alone (spec 14.3).
## - A key token ("{key:rotate_operator}") is drawn as a key cap holding the
##   key as it is bound right now, in the shared keycap look (Keycap.draw_cap()).
## With `instant` (reduced motion) every word is simply there.
##
## Parts: the part after "|" follows the first after one space when the
## whole caption fits on one line; when it has to wrap anyway, it starts on
## a line of its own.
## Lines lead (owner 2026-12-02): each line starts at the leading edge of
## the control, the left in left to right, never centred (line_extents()).
## Right to left (is_layout_rtl(), Hebrew): the words run from the right,
## the picture of an emphasised word sits on its right (in front of it) and
## its line grows from the right; the texts are shaped right to left.
##
## The control wraps its words to its own width and reports the height it
## needs through custom_minimum_size. It never takes input or focus; the
## tutorial player gives the sentence to screen readers.
##
## The static helpers kind_color() and draw_kind_icon() are also used by the
## player for the lines that tie a word to the thing on screen.

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const TutorialData := preload("res://src/levels/tutorial_data.gd")
const Particle := preload("res://src/particles/particle.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const Keycap := preload("res://src/ui/keycap.gd")

## Seconds between two words starting to appear.
const WORD_SECONDS: float = 0.17
## Seconds one word takes to appear.
const APPEAR_SECONDS: float = 0.26
## Font size before the font scale (spec 14.4) is applied.
const BASE_FONT_SIZE: int = 30
## The caption shrinks its font, down to this share of the wanted size, to
## stay within max_lines lines (MAX_LINES unless the player asks for fewer)
## and within max_height when that is set.
## Never below ThemePalette.font_size(14), the text floor.
const MIN_SHRINK: float = 0.6
## The deeper share the player allows as its last resort (a phone held
## upright at a large font scale with a long translation, spec 15.25).
const MIN_SHRINK_DEEP: float = 0.45
const MAX_LINES: int = 3

const NEVER: float = 1.0e9

var _words: Array[TutorialData.Word] = []
## Per word: {rect: Rect2 (the whole piece), mark: Rect2 (the marked part
## without pre / post), pre_width: float, icon: float (icon box side, 0 for
## none), text_px: int (font size of the word's own text; smaller in a key cap)}.
var _boxes: Array[Dictionary] = []
var _reveal_at: PackedFloat32Array = PackedFloat32Array()
var _time: float = 0.0
var _instant: bool = true
var _font_px: int = 30
var _lines: int = 1
var _laid_out_width: float = -1.0
var _content_height: float = 0.0

## The caption never asks for less height than this, and centres its lines
## in what it gets (the player reserves room for its longest caption, so the
## picture below does not jump between steps).
var reserve_height: float = 0.0:
	set(value):
		reserve_height = value
		_layout(_laid_out_width if _laid_out_width >= 0.0 else size.x)

## The most lines the caption wraps to before it shrinks its font (the
## tutorial player lowers it to 2 when a compact window is short of room).
var max_lines: int = MAX_LINES:
	set(value):
		max_lines = maxi(1, value)
		_layout(_laid_out_width if _laid_out_width >= 0.0 else size.x)

## The most height the caption asks for before it shrinks its font (0: no
## limit). The tutorial player sets it on a sideways phone when the words
## column is what keeps the panel from fitting (SIDEWAYS PHONES there); the
## font still never goes below min_shrink or the text floor.
var max_height: float = 0.0:
	set(value):
		value = maxf(0.0, value)
		if is_equal_approx(max_height, value):
			return
		max_height = value
		_layout(_laid_out_width if _laid_out_width >= 0.0 else size.x)

## How far the font may shrink to stay within max_lines: MIN_SHRINK, or
## MIN_SHRINK_DEEP when the tutorial player is out of other room.
var min_shrink: float = MIN_SHRINK:
	set(value):
		if is_equal_approx(min_shrink, value):
			return
		min_shrink = clampf(value, 0.1, 1.0)
		_layout(_laid_out_width if _laid_out_width >= 0.0 else size.x)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		if not is_equal_approx(size.x, _laid_out_width):
			_layout()
		queue_redraw()


## Wraps the words to `width` now, before a container gives the caption
## that width, so the height it asks for is already the right one (the
## tutorial player calls it with the width the panel is about to give).
## A different width arriving later wraps again.
func fit_width(width: float) -> void:
	if not is_equal_approx(width, _laid_out_width):
		_layout(width)


## The words set_words() was last given: what the caption draws.
func words() -> Array[TutorialData.Word]:
	return _words


## Shows a new caption, fully visible. Call start() to animate it.
func set_words(words: Array[TutorialData.Word]) -> void:
	_words = words
	_reveal_at.resize(_words.size())
	_reveal_at.fill(0.0)
	_time = NEVER
	_instant = true
	set_process(false)
	_layout(_laid_out_width if _laid_out_width >= 0.0 else size.x)


## Restarts the reveal. `instant` shows every word of every part at once;
## otherwise the first part appears word by word and the second part waits
## for reveal_segment(1).
func start(instant: bool) -> void:
	_instant = instant
	_time = 0.0
	if instant:
		_reveal_at.fill(0.0)
		_time = NEVER
		set_process(false)
	else:
		var index: int = 0
		for i: int in _words.size():
			if _words[i].segment == 0:
				_reveal_at[i] = WORD_SECONDS * float(index) + 0.05
				index += 1
			else:
				_reveal_at[i] = NEVER
		set_process(true)
	queue_redraw()


## Lets the words of part `segment` appear, starting now. Does nothing when
## they are already on their way.
func reveal_segment(segment: int) -> void:
	if _instant:
		return
	var index: int = 0
	for i: int in _words.size():
		if _words[i].segment == segment and _reveal_at[i] >= NEVER:
			_reveal_at[i] = _time + WORD_SECONDS * float(index)
			index += 1
	if index > 0:
		set_process(true)
		queue_redraw()


## Shows every word at once (the animation was skipped).
func finish() -> void:
	_reveal_at.fill(0.0)
	_time = NEVER
	set_process(false)
	queue_redraw()


## True when no word is still appearing or waiting for its cue.
func is_done() -> bool:
	for i: int in _words.size():
		if _progress(i) < 1.0:
			return false
	return true


## True when the words of part `segment` have been released.
func is_segment_revealed(segment: int) -> bool:
	for i: int in _words.size():
		if _words[i].segment == segment and _reveal_at[i] >= NEVER and not _instant:
			return false
	return true


## Seconds until the first part is fully on screen (for pacing the demo).
func first_part_seconds() -> float:
	if _instant:
		return 0.0
	var count: int = 0
	for word: TutorialData.Word in _words:
		if word.segment == 0:
			count += 1
	return WORD_SECONDS * float(maxi(0, count - 1)) + APPEAR_SECONDS + 0.05


## The marked part of the first word of emphasis `kind`, in this control's
## coordinates. An empty rectangle when the caption has no such word.
func mark_rect(kind: StringName) -> Rect2:
	for i: int in _words.size():
		if _words[i].kind == kind and i < _boxes.size():
			var mark: Rect2 = _boxes[i]["mark"]
			mark.position.y += _offset_y()
			return mark
	return Rect2()


## How far the first word of emphasis `kind` has appeared, 0 to 1.
func mark_progress(kind: StringName) -> float:
	for i: int in _words.size():
		if _words[i].kind == kind:
			return _progress(i)
	return 0.0


## Each drawn line's horizontal extent in the control's own coordinates,
## top to bottom: Vector2(from x, to x). The lines lead (see the header):
## from x is 0 in left to right, to x is the width in right to left.
func line_extents() -> Array[Vector2]:
	var by_line: Dictionary = {}
	for box: Dictionary in _boxes:
		var rect: Rect2 = box["rect"]
		var key: int = roundi(rect.position.y)
		var span: Vector2 = by_line.get(key, Vector2(rect.position.x, rect.end.x))
		by_line[key] = Vector2(minf(span.x, rect.position.x), maxf(span.y, rect.end.x))
	var keys: Array = by_line.keys()
	keys.sort()
	var spans: Array[Vector2] = []
	for key: int in keys:
		spans.append(by_line[key])
	return spans


## The height this caption needs at `width` pixels.
func height_for(words: Array[TutorialData.Word], width: float) -> float:
	var measured: Dictionary = _measure(words, width)
	var height: float = measured["height"]
	return height


## The font size in pixels the caption is drawn with right now.
func font_pixels() -> int:
	return _font_px


# ----------------------------------------------------------------------------
# Shared look of the emphasis kinds
# ----------------------------------------------------------------------------

## The colour of an emphasis kind (TutorialData.EMPHASIS_KINDS).
static func kind_color(kind: StringName) -> Color:
	var op_type: int = GameTypes.OP_TYPE_KEYS.find(String(kind))
	if op_type >= 0:
		return ThemePalette.operator_color(op_type)
	var particle_type: int = GameTypes.PARTICLE_TYPE_KEYS.find(String(kind))
	if particle_type >= 0:
		return ThemePalette.particle_color(particle_type)
	match kind:
		&"wall":
			return ThemePalette.wall().lightened(0.45)
		&"source", &"collector":
			return ThemePalette.accent()
		&"chaos", &"bad":
			return ThemePalette.chaos_color() if kind == &"chaos" else ThemePalette.danger()
		&"order":
			return ThemePalette.order_color()
		&"good":
			return ThemePalette.good()
		&"combo":
			return UiStyle.color(&"status.warn")
	return ThemePalette.text()


## The same colour made light enough to read as text on a dark panel.
static func kind_text_color(kind: StringName) -> Color:
	var color: Color = kind_color(kind)
	if color.get_luminance() < 0.45:
		color = color.lightened(0.45)
	elif color.get_luminance() < 0.6:
		color = color.lightened(0.2)
	return color


## Draws the small picture of an emphasis kind inside a square of `extent`
## pixels centred on `center`: the operator tile, the particle shape, a brick
## wall, a collector ring, a source arrow, an up / down triangle for chaos /
## order, a tick, a cross, a star for a combo.
static func draw_kind_icon(canvas: CanvasItem, kind: StringName, center: Vector2, extent: float, alpha: float = 1.0) -> void:
	if extent < 6.0:
		return
	var color: Color = kind_color(kind)
	color.a = alpha
	var half: float = extent * 0.5
	var op_type: int = GameTypes.OP_TYPE_KEYS.find(String(kind))
	if op_type >= 0:
		var box: Rect2 = Rect2(center - Vector2(half, half) * 1.12, Vector2(extent, extent) * 1.12)
		OperatorView.draw_operator(canvas, box, op_type, Vector2i.ZERO, alpha)
		return
	var particle_type: int = GameTypes.PARTICLE_TYPE_KEYS.find(String(kind))
	if particle_type >= 0:
		Particle.draw_icon(canvas, center, half * 0.8, particle_type, GameTypes.ParticleState.DRIFTING, "", alpha)
		return
	var stroke: float = maxf(2.0, extent * 0.13)
	var ink: Color = Color(UiStyle.color(&"text.primary"), alpha)
	match kind:
		&"wall":
			var wall: Rect2 = Rect2(center - Vector2(half, half) * 0.86, Vector2(extent, extent) * 0.86)
			var fill: Color = ThemePalette.wall()
			fill.a = alpha
			canvas.draw_rect(wall, fill, true)
			var dark: Color = Color(UiStyle.color(&"bg.base"), 0.55 * alpha)
			var row: float = wall.size.y / 3.0
			for i: int in range(1, 3):
				canvas.draw_line(Vector2(wall.position.x, wall.position.y + row * float(i)), Vector2(wall.end.x, wall.position.y + row * float(i)), dark, 2.0)
			for i: int in 3:
				var x: float = wall.position.x + wall.size.x * (0.33 if i % 2 == 0 else 0.66)
				canvas.draw_line(Vector2(x, wall.position.y + row * float(i)), Vector2(x, wall.position.y + row * float(i + 1)), dark, 2.0)
			canvas.draw_rect(wall, color, false, 2.0)
		&"collector":
			canvas.draw_arc(center, half * 0.82, 0.0, TAU, 28, color, stroke * 0.8, true)
			canvas.draw_arc(center, half * 0.4, 0.0, TAU, 20, color, stroke * 0.6, true)
		&"source":
			var frame: Rect2 = Rect2(center - Vector2(half, half) * 0.82, Vector2(extent, extent) * 0.82)
			canvas.draw_rect(frame, color, false, stroke * 0.7)
			ThemePalette.draw_arrow_head(canvas, center + Vector2(half * 0.5, 0.0), Vector2.RIGHT, half * 0.8, half * 0.9, ink)
		&"chaos":
			ThemePalette.draw_arrow_head(canvas, center + Vector2(0.0, -half * 0.75), Vector2.UP, half * 1.4, half * 1.5, color)
		&"order":
			ThemePalette.draw_arrow_head(canvas, center + Vector2(0.0, half * 0.75), Vector2.DOWN, half * 1.4, half * 1.5, color)
		&"good":
			canvas.draw_polyline(PackedVector2Array([
				center + Vector2(-half * 0.75, 0.0), center + Vector2(-half * 0.2, half * 0.55), center + Vector2(half * 0.8, -half * 0.6),
			]), color, stroke, true)
		&"bad":
			var arm: float = half * 0.65
			canvas.draw_line(center + Vector2(-arm, -arm), center + Vector2(arm, arm), color, stroke, true)
			canvas.draw_line(center + Vector2(-arm, arm), center + Vector2(arm, -arm), color, stroke, true)
		&"combo":
			var points: PackedVector2Array = PackedVector2Array()
			for i: int in 8:
				var angle: float = TAU * float(i) / 8.0 - PI * 0.5
				var reach: float = half * (0.95 if i % 2 == 0 else 0.38)
				points.append(center + Vector2(cos(angle), sin(angle)) * reach)
			canvas.draw_colored_polygon(points, color)


# ----------------------------------------------------------------------------
# Layout
# ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	var waiting: bool = false
	for i: int in _words.size():
		if _reveal_at[i] < NEVER and _progress(i) < 1.0:
			waiting = true
	if not waiting:
		set_process(false)


func _progress(index: int) -> float:
	if _instant or index >= _reveal_at.size():
		return 1.0
	if _reveal_at[index] >= NEVER:
		return 0.0
	return clampf((_time - _reveal_at[index]) / APPEAR_SECONDS, 0.0, 1.0)


func _layout(width: float = -1.0) -> void:
	if width < 0.0:
		width = size.x
	_laid_out_width = width
	var measured: Dictionary = _measure(_words, width)
	_boxes = measured["boxes"]
	_font_px = measured["font"]
	_lines = measured["lines"]
	_content_height = measured["height"]
	var height: float = maxf(_content_height, reserve_height)
	if not is_equal_approx(custom_minimum_size.y, height):
		custom_minimum_size = Vector2(0.0, height)
	queue_redraw()


## Lines are centred vertically in the control.
func _offset_y() -> float:
	return maxf(0.0, (size.y - _content_height) * 0.5)


## Lays `words` out in lines from the leading edge of `width` pixels:
## {boxes: Array[Dictionary], font: int, lines: int, height: float}.
func _measure(words: Array[TutorialData.Word], width: float) -> Dictionary:
	var wanted: int = ThemePalette.font_size(BASE_FONT_SIZE)
	var smallest: int = maxi(ThemePalette.font_size(14), roundi(float(wanted) * min_shrink))
	var font_px: int = wanted
	var result: Dictionary = _wrap(words, maxf(60.0, width), font_px)
	while (int(result["lines"]) > max_lines or (max_height > 0.0 and float(result["height"]) > max_height + 0.01)) and font_px > smallest:
		font_px = maxi(smallest, font_px - maxi(1, roundi(float(wanted) * 0.08)))
		result = _wrap(words, maxf(60.0, width), font_px)
	return result


func _wrap(words: Array[TutorialData.Word], width: float, font_px: int) -> Dictionary:
	var face: Font = ThemePalette.font()
	var line_height: float = float(font_px) * 1.5
	var space: float = float(font_px) * 0.3
	var boxes: Array[Dictionary] = []
	var line_start: int = 0
	var x: float = 0.0
	var line: int = 0
	var segment: int = 0
	var sizes: Array[Dictionary] = []
	var one_line: float = 0.0
	for i: int in words.size():
		var word: TutorialData.Word = words[i]
		var icon: float = 0.0
		var text_px: int = font_px
		if word.kind == TutorialData.WORD_KEY:
			text_px = maxi(8, roundi(float(font_px) * 0.82))
		elif word.kind != &"":
			icon = float(font_px) * 0.95
		var pre_width: float = _text_width(face, word.pre, font_px)
		var mark_width: float = _text_width(face, word.shown_text(), text_px)
		if word.kind == TutorialData.WORD_KEY:
			mark_width = Keycap.cap_size(word.shown_text(), text_px).x
		if icon > 0.0:
			mark_width += icon + float(font_px) * 0.18
		var total: float = pre_width + mark_width + _text_width(face, word.post, font_px)
		sizes.append({"icon": icon, "text_px": text_px, "pre": pre_width, "mark": mark_width, "total": total})
		one_line += total + (space if i > 0 else 0.0)
	# The part after "|" starts on a line of its own when the caption has to
	# wrap anyway; on one line it follows after one ordinary space.
	var wraps: bool = one_line > width
	for i: int in words.size():
		var word: TutorialData.Word = words[i]
		var icon: float = sizes[i]["icon"]
		var text_px: int = sizes[i]["text_px"]
		var pre_width: float = sizes[i]["pre"]
		var mark_width: float = sizes[i]["mark"]
		var total: float = sizes[i]["total"]
		var gap: float = space if i > line_start else 0.0
		var new_part: bool = word.segment != segment and i > line_start
		if i > line_start and (x + gap + total > width or (new_part and wraps)):
			line += 1
			line_start = i
			x = 0.0
			gap = 0.0
		segment = word.segment
		x += gap
		var top: float = float(line) * line_height
		boxes.append({
			"rect": Rect2(x, top, total, line_height),
			"mark": Rect2(x + pre_width, top, mark_width, line_height),
			"icon": icon, "text_px": text_px,
		})
		x += total
	if is_layout_rtl():
		# Right to left: every line mirrored, so the first word is on the right.
		for box: Dictionary in boxes:
			var rect: Rect2 = box["rect"]
			var mark: Rect2 = box["mark"]
			rect.position.x = width - rect.end.x
			mark.position.x = width - mark.end.x
			box["rect"] = rect
			box["mark"] = mark
	var lines: int = line + 1 if not words.is_empty() else 0
	return {"boxes": boxes, "font": font_px, "lines": lines, "height": maxf(line_height, float(lines) * line_height)}


static func _text_width(face: Font, text: String, font_px: int) -> float:
	if text.is_empty():
		return 0.0
	return face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px).x


# ----------------------------------------------------------------------------
# Drawing
# ----------------------------------------------------------------------------

func _draw() -> void:
	var face: Font = ThemePalette.font()
	var high_contrast: bool = ThemePalette.high_contrast()
	var outline: int = 4 if high_contrast else 0
	var rtl: bool = is_layout_rtl()
	var direction: TextServer.Direction = TextServer.DIRECTION_RTL if rtl else TextServer.DIRECTION_AUTO
	for i: int in mini(_words.size(), _boxes.size()):
		var progress: float = _progress(i)
		if progress <= 0.0:
			continue
		var word: TutorialData.Word = _words[i]
		var box: Dictionary = _boxes[i]
		var rect: Rect2 = box["rect"]
		var mark: Rect2 = box["mark"]
		rect.position.y += _offset_y()
		mark.position.y += _offset_y()
		var icon: float = box["icon"]
		var text_px: int = box["text_px"]
		var eased: float = 1.0 - pow(1.0 - progress, 3.0)
		var rise: float = (1.0 - eased) * float(_font_px) * 0.4
		var alpha: float = eased
		var plain: Color = ThemePalette.text()
		plain.a = alpha
		var baseline: float = rect.position.y + rect.size.y * 0.5 + (face.get_ascent(_font_px) - face.get_descent(_font_px)) * 0.5 + rise
		# Left to right: pre | mark | post. Right to left: post | mark | pre.
		if not word.pre.is_empty():
			var pre_x: float = mark.end.x if rtl else rect.position.x
			_draw_text(face, Vector2(pre_x, baseline), word.pre, _font_px, plain, outline, direction)
		var shown: String = word.shown_text()
		if word.kind == TutorialData.WORD_KEY:
			# A key cap in the shared keycap look: its own face in a raised,
			# outlined box, so a key never looks like an ordinary word.
			var cap_height: float = Keycap.cap_size(shown, text_px).y
			var cap: Rect2 = Rect2(mark.position.x, rect.position.y + (rect.size.y - cap_height) * 0.5 + rise, mark.size.x, cap_height)
			Keycap.draw_cap(get_canvas_item(), cap, shown, text_px, Color(1.0, 1.0, 1.0, alpha))
		elif word.kind != &"":
			var color: Color = kind_text_color(word.kind)
			color.a = alpha
			# The text's span inside the mark: after the picture, which leads.
			var text_from: float = mark.position.x
			var text_to: float = mark.end.x
			if icon > 0.0:
				# The picture pops in a little larger, then settles.
				var pop: float = 1.0 + 0.35 * sin(progress * PI)
				var icon_x: float = mark.end.x - icon * 0.5 if rtl else mark.position.x + icon * 0.5
				draw_kind_icon(self, word.kind, Vector2(icon_x, rect.position.y + rect.size.y * 0.5 + rise), icon * pop, alpha)
				var used: float = icon + float(_font_px) * 0.18
				if rtl:
					text_to -= used
				else:
					text_from += used
			_draw_text(face, Vector2(text_from, baseline), shown, _font_px, color, outline, direction)
			# The line under the word grows from where the reading starts.
			var line_color: Color = kind_color(word.kind)
			line_color.a = alpha
			var under_y: float = rect.position.y + rect.size.y * 0.5 + float(_font_px) * 0.62 + rise
			var under_width: float = (text_to - text_from) * eased
			var under_start: float = text_to if rtl else text_from
			var under_end: float = text_to - under_width if rtl else text_from + under_width
			draw_line(Vector2(under_start, under_y), Vector2(under_end, under_y), line_color, maxf(3.0, float(_font_px) * 0.1))
		else:
			_draw_text(face, Vector2(mark.position.x, baseline), shown, _font_px, plain, outline, direction)
		if not word.post.is_empty():
			var post_x: float = rect.position.x if rtl else mark.end.x
			_draw_text(face, Vector2(post_x, baseline), word.post, _font_px, plain, outline, direction)


func _draw_text(face: Font, origin: Vector2, text: String, font_px: int, color: Color, outline: int,
		direction: TextServer.Direction = TextServer.DIRECTION_AUTO) -> void:
	if outline > 0:
		draw_string_outline(face, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px, outline,
			Color(UiStyle.color(&"bg.base"), color.a), 3, direction)
	draw_string(face, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px, color, 3, direction)
