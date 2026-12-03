extends Control
## The creator splash's picture: a small figure sitting under a blanket that
## drapes over its head like a tent, wearing large headphones, holding a
## small lit screen, eyes closed. An original picture drawn in code as SCAN
## LINES: thin horizontal lines of different length and density straight on
## the near-black stage (no panel, no box behind it), like a low-resolution
## CRT picture. No outlines, no filled shapes, no image file.
##
##     const BlanketIllustration := preload("res://src/ui/blanket_illustration.gd")
##     var picture: BlanketIllustration = BlanketIllustration.new()
##     picture.side = 240.0          # its square minimum size, in px
##
## TWO COLOURS
##   Every line is drawn in the INK token (text.primary) on the DARK token
##   (board.bg, the ground the picture really sits on: the creator splash's
##   ground is the stage in that token, flat in high contrast;
##   palette_tokens()). The picture paints no
##   ground of its own: a DARK shape is a gap in the lines, where the ground
##   shows, so no edge and no lighter square can show round it. A screen
##   that shows it paints that token behind it. The only other thing drawn
##   is the GLOW role: the ink at a low alpha, extra faint rows around the
##   screen. High contrast therefore needs no code of its own: the tokens
##   change, and the glow is left out.
##
## THE PICTURE AS DATA
##   1. The mask. shapes(glow) is pure: the subject as a list of plain shapes
##      in a 100 x 100 unit square, back to front. A shape: {kind: &"polygon"
##      | &"line" | &"circle" | &"arc", role: INK | DARK | GLOW, tone: 0..1,
##      points (polygon, line), center + radius (circle, arc), from + to in
##      radians (arc), width in units (line, arc)}. A later shape covers an
##      earlier one. `tone` is how much ink the area gets (0 for DARK: a
##      gap). A GLOW shape covers nothing; it marks the area the screen
##      lights. The mask itself is never drawn.
##   2. The rows. scan_rows(count) is pure and deterministic: it cuts the
##      mask into `count` rows and returns the line segments of every row,
##      each {row, y, x0, x1 (units), level 1..LEVELS, glow, stray}. `level`
##      is the tone in steps (line_px() says how a level is drawn: how thick
##      the line is and on which rows it appears). The segment ends carry a
##      small jitter and a few rows are pushed a little to the right, both
##      from a fixed hash of the row and position (never a random number
##      generator, never the time), and a few short "stray" segments trail
##      off to the right of the figure, as if the signal drifted. The result
##      is cached per row count.
##   3. _draw() picks the row pitch for its size on the screen (row_pitch():
##      whole screen pixels, at least 3, which gives 56 to 72 rows from
##      168 px up and 32 rows at 96 px; screen_zoom() is the window's
##      stretch), and draws each segment as one rect on the screen's pixel
##      grid. A thick line is always thinner than the pitch, so rows never
##      join into a filled area.
##
## MOTION (the game promises a gentle experience)
##   The picture is static: the same rows every frame. The only motion is a
##   slow breath of the screen's glow: the alpha of the GLOW rows moves
##   between UiStyle.GLOW_ALPHA_MIN and GLOW_ALPHA_MAX on a cosine of
##   BREATH_PERIOD seconds. Nothing flashes, flickers or scrolls. Under
##   reduced motion and in high contrast there is no glow and the control
##   does not process (glow_alpha() is 0, is_breathing() false), as for every
##   other glow in the game (UiStyle.glow_color()). It follows the settings
##   live. Tests drive the breath with advance(delta) after
##   set_process(false).
##
## ACCESSIBILITY
##   The picture is decoration with a description in words:
##   accessibility_name is NAME ("Drawing"), accessibility_description is
##   DESCRIPTION. It takes no focus and no mouse input.

const UiStyle := preload("res://src/ui/ui_style.gd")
const I18n := preload("res://src/systems/i18n.gd")

const NAME: String = "Drawing"
const DESCRIPTION: String = "A small figure sits under a blanket, wearing large headphones, eyes closed, lit by a small screen. The picture is made of thin horizontal lines, like an old television."

## Shape roles (see TWO COLOURS).
const INK: StringName = &"ink"
const DARK: StringName = &"dark"
const GLOW: StringName = &"glow"
## Role -> UiStyle token. GLOW is the ink token at glow_alpha().
const ROLE_TOKENS: Dictionary = {
	INK: &"text.primary",
	DARK: &"board.bg",
	GLOW: &"text.primary",
}

## The picture's coordinate square.
const UNIT: float = 100.0
## One breath of the glow, in seconds (slow: never under 4 s).
const BREATH_PERIOD: float = 6.0
## Line widths of the mask in units: gaps between parts, and the finer ones.
const STROKE: float = 2.4
const STROKE_FINE: float = 2.0
## The face lines (closed eyes, smile): the thinnest gaps in the picture.
const FACE_STROKE: float = 1.5

## Tones of the mask. level = round(tone x LEVELS).
const TONE_FAINT: float = 0.2
const TONE_LOW: float = 0.4
const TONE_MID: float = 0.6
const TONE_HIGH: float = 0.8
const TONE_FULL: float = 1.0
## The number of tone steps; line_px() says how each is drawn.
const LEVELS: int = 5
## Rows aimed for across the picture, and the smallest row pitch in px.
const ROWS_TARGET: float = 66.0
const MIN_PITCH_PX: int = 3
## The largest jitter of a segment end and the largest push of a drifting
## row, in units; the share of rows that drift, and the share that trail a
## stray line.
const JITTER: float = 0.55
const DRIFT: float = 1.6
const DRIFT_SHARE: float = 0.12
const STRAY_SHARE: float = 0.15
## Every STRAY_EVERY-th row trails one too, so a small picture has some.
const STRAY_EVERY: int = 7
## A segment shorter than this (units) is not drawn.
const MIN_SEGMENT: float = 0.5

## scan_rows() results by row count.
static var _row_cache: Dictionary = {}

## The square minimum size in px.
var side: float = 240.0:
	set(value):
		side = maxf(8.0, value)
		update_minimum_size()
		queue_redraw()

## Seconds of breath played so far (advance()).
var breath_time: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	accessibility_name = I18n.t(NAME)
	accessibility_description = I18n.t(DESCRIPTION)


func _ready() -> void:
	var settings_node: Node = UiStyle.settings()
	if settings_node != null and settings_node.has_signal(&"setting_changed"):
		settings_node.connect(&"setting_changed", _on_setting_changed)
	_apply_settings()
	# The rows are laid out in screen pixels, so a window stretch that keeps
	# this control's size still needs a redraw.
	get_viewport().size_changed.connect(queue_redraw)


func _process(delta: float) -> void:
	advance(delta)


func _get_minimum_size() -> Vector2:
	return Vector2(side, side)


func _draw() -> void:
	var extent: float = minf(size.x, size.y)
	if extent < 8.0:
		return
	# Rows are counted in screen pixels, so they stay even when the window
	# stretches the canvas by a fraction (UiStyle.content_base_size()).
	var zoom: float = screen_zoom()
	var pitch: int = row_pitch(extent * zoom)
	var count: int = row_count(extent * zoom)
	var px: float = 1.0 / zoom
	var span: float = float(pitch * count) * px
	var unit: float = span / UNIT
	var origin: Vector2 = _snapped((size - Vector2(span, span)) * 0.5)
	var alpha: float = glow_alpha()
	var colors: Dictionary = palette(UiStyle.high_contrast(), UiStyle.color_blind_mode(), alpha)
	var ink: Color = colors[INK]
	var glow: Color = colors[GLOW]
	var thin: int = thin_px(pitch)
	var thick: int = thick_px(pitch)
	for segment: Dictionary in scan_rows(count):
		var row: int = segment["row"]
		var level: int = segment["level"]
		var stray: bool = segment["stray"]
		var height: int = line_px(level, row, stray, thin, thick)
		var tint: Color = ink
		if height == 0:
			# A row this level leaves empty: the glow may light it faintly.
			var lit: bool = segment["glow"]
			if alpha <= 0.0 or not lit:
				continue
			height = thin
			tint = glow
		var from: float = segment["x0"]
		var to: float = segment["x1"]
		var x0: float = roundf(from * unit * zoom)
		var x1: float = maxf(x0 + 1.0, roundf(to * unit * zoom))
		@warning_ignore("integer_division")
		var y: float = float(row * pitch + (pitch - height) / 2)
		draw_rect(Rect2(origin + Vector2(x0, y) * px, Vector2(x1 - x0, float(height)) * px), tint)


## Screen pixels per unit of this control (the window's stretch included);
## 1 outside the tree.
func screen_zoom() -> float:
	if not is_inside_tree():
		return 1.0
	var zoom: float = get_screen_transform().get_scale().y
	return zoom if zoom > 0.05 else 1.0


# `point` (local) moved onto the screen's pixel grid.
func _snapped(point: Vector2) -> Vector2:
	if not is_inside_tree():
		return point.floor()
	var to_screen: Transform2D = get_screen_transform()
	if absf(to_screen.determinant()) < 0.000001:
		return point.floor()
	return to_screen.affine_inverse() * (to_screen * point).round()


## The UiStyle tokens the picture is drawn with: the light ink and the dark.
static func palette_tokens() -> Array[StringName]:
	var tokens: Array[StringName] = [ROLE_TOKENS[INK], ROLE_TOKENS[DARK]]
	return tokens


## Role -> Color for contrast mode `hc` and colour-blind mode `mode`; GLOW is
## the ink at `glow` alpha. Pure.
static func palette(hc: bool, mode: StringName = &"off", glow: float = 0.0) -> Dictionary:
	var ink: Color = UiStyle.color_for(ROLE_TOKENS[INK], hc, mode)
	return {
		INK: ink,
		DARK: UiStyle.color_for(ROLE_TOKENS[DARK], hc, mode),
		GLOW: Color(ink, clampf(glow, 0.0, 1.0)),
	}


## The glow's alpha `seconds` into the breath: a cosine between
## UiStyle.GLOW_ALPHA_MIN and GLOW_ALPHA_MAX with period BREATH_PERIOD. Pure.
static func breath_alpha(seconds: float) -> float:
	var level: float = 0.5 - 0.5 * cos(TAU * seconds / BREATH_PERIOD)
	return lerpf(UiStyle.GLOW_ALPHA_MIN, UiStyle.GLOW_ALPHA_MAX, level)


## The glow's alpha right now: 0 in high contrast and under reduced motion.
func glow_alpha() -> float:
	if UiStyle.high_contrast() or UiStyle.reduced_motion():
		return 0.0
	return breath_alpha(breath_time)


## True while the glow breathes (motion on, normal contrast).
func is_breathing() -> bool:
	return not UiStyle.high_contrast() and not UiStyle.reduced_motion()


## Moves the breath on by `delta` seconds (nothing happens while it is off).
func advance(delta: float) -> void:
	if not is_breathing():
		return
	breath_time = fmod(breath_time + maxf(0.0, delta), BREATH_PERIOD)
	queue_redraw()


## The height of one row in px for a picture `extent` px across: a whole
## number, so every row lands on the pixel grid. Pure.
static func row_pitch(extent: float) -> int:
	return maxi(MIN_PITCH_PX, roundi(extent / ROWS_TARGET))


## The number of rows drawn for a picture `extent` px across. Pure.
static func row_count(extent: float) -> int:
	return maxi(1, floori(extent / float(row_pitch(extent))))


## The px height of a thin and of a thick line at row pitch `pitch`. From a
## pitch of 3 px up (MIN_PITCH_PX) a thick line leaves a 1 px gap to the next row.
static func thin_px(pitch: int) -> int:
	return maxi(1, roundi(float(pitch) * 0.3))


static func thick_px(pitch: int) -> int:
	return pitch - 1 if pitch >= 3 else pitch


## The px height of a segment of `level` on row `row` (0: this row stays
## empty). Level 1 is a thin line on every third row, 2 a thin line on every
## second row, 3 a thin line on every row, 4 thick and thin rows in turn,
## 5 a thick line on every row. A stray segment is always thin. Pure.
static func line_px(level: int, row: int, stray: bool, thin: int, thick: int) -> int:
	if stray:
		return thin
	match level:
		1:
			return thin if row % 3 == 0 else 0
		2:
			return thin if row % 2 == 0 else 0
		3:
			return thin
		4:
			return thick if row % 2 == 0 else thin
		5:
			return thick
	return 0


## The whole subject as a mask, back to front, in the UNIT square (see THE
## PICTURE AS DATA). The GLOW shapes are left out when `glow` is 0. Pure.
static func shapes(glow: float = 0.0) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	# The blanket: one big dome with its top over the figure's head.
	list.append(_polygon(TONE_MID, _mound(Vector2(46, 90), 43.0, 76.0, 2.0)))
	# Folds running down from the top (gaps in the lines).
	list.append(_line(0.0, [Vector2(39, 17), Vector2(29, 27), Vector2(21, 40), Vector2(16, 54)], STROKE_FINE))
	list.append(_line(0.0, [Vector2(53, 17), Vector2(63, 27), Vector2(71, 40), Vector2(76, 54)], STROKE_FINE))
	# The opening of the tent: the dim inside.
	list.append(_polygon(0.0, _mound(Vector2(46, 90), 32.5, 64.0, 2.4)))
	list.append(_polygon(TONE_FAINT, _mound(Vector2(46, 90), 31.0, 62.0, 2.4)))
	# The screen's light on the inside of the tent: two half-discs.
	if glow > 0.0:
		list.append(_polygon(-1.0, _half_disc(Vector2(46, 90), 27.0)))
		list.append(_polygon(-1.0, _half_disc(Vector2(46, 90), 18.0)))
	# Small shoulders under a big head.
	list.append(_polygon(TONE_LOW, [
		Vector2(29, 90), Vector2(31, 78), Vector2(38, 72), Vector2(54, 72), Vector2(61, 78), Vector2(63, 90),
	]))
	list.append(_circle(0.0, Vector2(46, 56), 16.6))
	list.append(_circle(TONE_FULL, Vector2(46, 56), 15.0))
	# Large headphones: the band over the head, and a tall padded cup on each
	# ear (a gap around a full-tone cup).
	list.append(_arc(0.0, Vector2(46, 56), 19.0, PI * 1.08, PI * 1.92, STROKE + 4.4))
	list.append(_arc(TONE_FULL, Vector2(46, 56), 19.0, PI * 1.1, PI * 1.9, STROKE + 1.4))
	for x: float in [27.5, 64.5]:
		list.append(_polygon(0.0, _capsule(Vector2(x, 58.0), 6.6, 11.6)))
		list.append(_polygon(TONE_FULL, _capsule(Vector2(x, 58.0), 5.0, 10.0)))
	# A calm face: closed eyes and a small smile, as gaps in the lines.
	# Kept small and curved (two short lashes, one wide smile) so the gaps
	# read as a sleeping face and never as dark sockets.
	list.append(_arc(0.0, Vector2(40.0, 53.6), 2.3, PI * 0.15, PI * 0.85, FACE_STROKE))
	list.append(_arc(0.0, Vector2(52.0, 53.6), 2.3, PI * 0.15, PI * 0.85, FACE_STROKE))
	list.append(_arc(0.0, Vector2(46, 58.6), 4.6, PI * 0.22, PI * 0.78, FACE_STROKE))
	# The screen, held in front: a gap around a lit face, two hands.
	list.append(_polygon(0.0, [Vector2(35.5, 75.5), Vector2(56.5, 75.5), Vector2(58, 90), Vector2(34, 90)]))
	list.append(_polygon(TONE_FULL, [Vector2(38, 78), Vector2(54, 78), Vector2(55, 88.4), Vector2(37, 88.4)]))
	list.append(_circle(0.0, Vector2(34.5, 84), 4.2))
	list.append(_circle(0.0, Vector2(57.5, 84), 4.2))
	list.append(_circle(TONE_FULL, Vector2(34.5, 84), 3.0))
	list.append(_circle(TONE_FULL, Vector2(57.5, 84), 3.0))
	# The floor.
	list.append(_polygon(TONE_FULL, [Vector2(2, 90.2), Vector2(98, 90.2), Vector2(98, 92.6), Vector2(2, 92.6)]))
	# The sound: two notes around the tent.
	list.append_array(_note(Vector2(84, 26), 1.25))
	list.append_array(_note(Vector2(8, 34), 1.0))
	return list


## The line segments of the picture cut into `count` rows (see THE PICTURE AS
## DATA, 2). Pure and deterministic; cached per `count`, so do not change the
## returned list.
static func scan_rows(count: int) -> Array[Dictionary]:
	count = maxi(1, count)
	if _row_cache.has(count):
		var cached: Array[Dictionary] = _row_cache[count]
		return cached
	var parts: Array[Dictionary] = _primitives(shapes(1.0))
	var segments: Array[Dictionary] = []
	for row: int in count:
		var y: float = (float(row) + 0.5) * UNIT / float(count)
		var spans: Array[Array] = _row_spans(parts, y)
		if spans.is_empty():
			continue
		var push: float = 0.0
		if _hash01(row, 7) < DRIFT_SHARE:
			push = (0.4 + 0.6 * _hash01(row, 11)) * DRIFT
		var right: float = 0.0
		for i: int in spans.size():
			var span: Array = spans[i]
			var from: float = span[0]
			var to: float = span[1]
			var x0: float = clampf(from + push + (_hash01(row, 100 + 2 * i) - 0.5) * 2.0 * JITTER, 0.0, UNIT)
			var x1: float = clampf(to + push + (_hash01(row, 101 + 2 * i) - 0.5) * 2.0 * JITTER, 0.0, UNIT)
			if x1 - x0 < MIN_SEGMENT:
				continue
			segments.append({"row": row, "y": y, "x0": x0, "x1": x1, "level": span[2], "glow": span[3], "stray": false})
			right = maxf(right, x1)
		# The signal drifting: a short line (sometimes two) off to the right.
		if right > 0.0 and right < UNIT - 14.0 and (row % STRAY_EVERY == 3 or _hash01(row, 23) < STRAY_SHARE):
			var start: float = right + 1.2 + 2.5 * _hash01(row, 29)
			var length: float = 2.0 + 7.0 * _hash01(row, 31)
			segments.append({"row": row, "y": y, "x0": start, "x1": minf(start + length, UNIT - 1.0), "level": 3, "glow": false, "stray": true})
			var again: float = start + length + 1.5 + 2.0 * _hash01(row, 41)
			if _hash01(row, 37) < 0.4 and again + 1.5 < UNIT - 1.0:
				segments.append({"row": row, "y": y, "x0": again, "x1": minf(again + 1.0 + 2.5 * _hash01(row, 43), UNIT - 1.0), "level": 3, "glow": false, "stray": true})
	_row_cache[count] = segments
	return segments


## The smallest rect (in units) that holds every shape of `list`, line widths
## included. Pure; tests use it to check the mask stays inside the square.
static func bounds(list: Array[Dictionary]) -> Rect2:
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for shape: Dictionary in list:
		var reach: float = float(shape.get("width", 0.0)) * 0.5
		var points: PackedVector2Array = PackedVector2Array()
		if shape.has("points"):
			points = shape["points"]
		else:
			var center: Vector2 = shape["center"]
			var radius: float = shape["radius"]
			points = PackedVector2Array([center - Vector2(radius, radius), center + Vector2(radius, radius)])
		for point: Vector2 in points:
			low = low.min(point - Vector2(reach, reach))
			high = high.max(point + Vector2(reach, reach))
	if low.x > high.x:
		return Rect2()
	return Rect2(low, high - low)


static func _role_of(tone: float) -> StringName:
	if tone < 0.0:
		return GLOW
	return INK if tone > 0.0 else DARK


## Mask shapes. `tone` 0 makes a DARK shape (a gap), below 0 a GLOW shape.
static func _polygon(tone: float, points: Array) -> Dictionary:
	return {"kind": &"polygon", "role": _role_of(tone), "tone": maxf(0.0, tone), "points": PackedVector2Array(points)}


static func _line(tone: float, points: Array, width: float) -> Dictionary:
	return {"kind": &"line", "role": _role_of(tone), "tone": maxf(0.0, tone), "points": PackedVector2Array(points), "width": width}


static func _circle(tone: float, center: Vector2, radius: float) -> Dictionary:
	return {"kind": &"circle", "role": _role_of(tone), "tone": maxf(0.0, tone), "center": center, "radius": radius}


static func _arc(tone: float, center: Vector2, radius: float, from: float, to: float, width: float) -> Dictionary:
	return {"kind": &"arc", "role": _role_of(tone), "tone": maxf(0.0, tone), "center": center, "radius": radius, "from": from, "to": to, "width": width}


## A mound standing on the horizontal line through `base`: `half_width` to
## each side, `height` tall, its top rounder the larger `power` is.
static func _mound(base: Vector2, half_width: float, height: float, power: float) -> Array:
	var points: Array = []
	for i: int in 33:
		var d: float = -1.0 + 2.0 * float(i) / 32.0
		points.append(base + Vector2(d * half_width, -height * (1.0 - pow(absf(d), power))))
	return points


## An upright capsule: `half_width` wide each way with round ends,
## `half_height` tall each way.
static func _capsule(center: Vector2, half_width: float, half_height: float) -> Array:
	var points: Array = []
	var reach: float = maxf(0.0, half_height - half_width)
	for i: int in 9:
		var angle: float = PI + PI * float(i) / 8.0
		points.append(center + Vector2(0.0, -reach) + Vector2(cos(angle), sin(angle)) * half_width)
	for i: int in 9:
		var angle: float = PI * float(i) / 8.0
		points.append(center + Vector2(0.0, reach) + Vector2(cos(angle), sin(angle)) * half_width)
	return points


## The upper half of a disc standing on the horizontal line through `center`.
static func _half_disc(center: Vector2, radius: float) -> Array:
	var points: Array = []
	for i: int in 13:
		var angle: float = PI + PI * float(i) / 12.0
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points


## A music note with its head at `at`: head, stem and flag.
static func _note(at: Vector2, scale_by: float) -> Array[Dictionary]:
	var top: Vector2 = at + Vector2(2.4, -11.0) * scale_by
	var parts: Array[Dictionary] = [
		_circle(TONE_FULL, at, 2.8 * scale_by),
		_line(TONE_FULL, [at + Vector2(2.4, 0.0) * scale_by, top], STROKE_FINE),
		_line(TONE_FULL, [top + Vector2(0.0, 1.0), top + Vector2(5.0, 3.6) * scale_by], STROKE + 0.6),
	]
	return parts


## A fixed pseudo-random number in 0..1 for two integers (no state).
static func _hash01(a: int, b: int) -> float:
	var h: int = ((a + 1) * 73856093) ^ ((b + 1) * 19349663)
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	h = (h ^ (h >> 16)) & 0xffff
	return float(h) / 65535.0


## The mask as polygons and discs only, in the same order: a line or an arc
## becomes one quad per piece and a disc per joint. Each part is {level,
## glow, top, bottom, points | center + radius}.
static func _primitives(mask: Array[Dictionary]) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	for shape: Dictionary in mask:
		var glow: bool = shape["role"] == GLOW
		var tone: float = shape["tone"]
		var level: int = clampi(roundi(tone * float(LEVELS)), 0, LEVELS)
		var kind: StringName = shape["kind"]
		match kind:
			&"polygon":
				parts.append(_poly_part(level, glow, shape["points"]))
			&"circle":
				parts.append(_disc_part(level, glow, shape["center"], shape["radius"]))
			&"line":
				_stroke_parts(parts, level, glow, shape["points"], shape["width"])
			&"arc":
				var center: Vector2 = shape["center"]
				var radius: float = shape["radius"]
				var from: float = shape["from"]
				var to: float = shape["to"]
				var path: PackedVector2Array = PackedVector2Array()
				for i: int in 17:
					var angle: float = lerpf(from, to, float(i) / 16.0)
					path.append(center + Vector2(cos(angle), sin(angle)) * radius)
				_stroke_parts(parts, level, glow, path, shape["width"])
	return parts


static func _poly_part(level: int, glow: bool, points: PackedVector2Array) -> Dictionary:
	var top: float = INF
	var bottom: float = -INF
	for point: Vector2 in points:
		top = minf(top, point.y)
		bottom = maxf(bottom, point.y)
	return {"level": level, "glow": glow, "top": top, "bottom": bottom, "points": points}


static func _disc_part(level: int, glow: bool, center: Vector2, radius: float) -> Dictionary:
	return {"level": level, "glow": glow, "top": center.y - radius, "bottom": center.y + radius, "center": center, "radius": radius}


static func _stroke_parts(parts: Array[Dictionary], level: int, glow: bool, path: PackedVector2Array, width: float) -> void:
	var half: float = width * 0.5
	for i: int in path.size():
		parts.append(_disc_part(level, glow, path[i], half))
		if i == 0:
			continue
		var a: Vector2 = path[i - 1]
		var b: Vector2 = path[i]
		if a.is_equal_approx(b):
			continue
		var normal: Vector2 = (b - a).normalized().orthogonal() * half
		parts.append(_poly_part(level, glow, PackedVector2Array([a + normal, b + normal, b - normal, a - normal])))


## The mask along the horizontal line at `y`: [x0, x1, level, glow] spans
## with level > 0, left to right, later parts painted over earlier ones,
## equal neighbours merged.
static func _row_spans(parts: Array[Dictionary], y: float) -> Array[Array]:
	var spans: Array[Array] = []
	for part: Dictionary in parts:
		var top: float = part["top"]
		var bottom: float = part["bottom"]
		if y <= top or y >= bottom:
			continue
		var level: int = part["level"]
		var glow: bool = part["glow"]
		if part.has("radius"):
			var center: Vector2 = part["center"]
			var radius: float = part["radius"]
			var reach: float = sqrt(maxf(0.0, radius * radius - (y - center.y) * (y - center.y)))
			if reach > 0.0:
				spans = _paint(spans, center.x - reach, center.x + reach, level, glow)
			continue
		var points: PackedVector2Array = part["points"]
		var crossings: PackedFloat32Array = PackedFloat32Array()
		for i: int in points.size():
			var a: Vector2 = points[i]
			var b: Vector2 = points[(i + 1) % points.size()]
			if (a.y <= y) != (b.y <= y):
				crossings.append(a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y))
		crossings.sort()
		for i: int in range(0, crossings.size() - 1, 2):
			if crossings[i + 1] > crossings[i]:
				spans = _paint(spans, crossings[i], crossings[i + 1], level, glow)
	spans.sort_custom(_span_before)
	var merged: Array[Array] = []
	for span: Array in spans:
		if not merged.is_empty():
			var before: Array = merged[merged.size() - 1]
			var before_end: float = before[1]
			var start: float = span[0]
			if absf(before_end - start) < 0.001 and before[2] == span[2] and before[3] == span[3]:
				before[1] = span[1]
				continue
		merged.append(span)
	return merged


static func _span_before(a: Array, b: Array) -> bool:
	var a_start: float = a[0]
	var b_start: float = b[0]
	return a_start < b_start


## Paints [from, to] onto `spans`. A glow part only marks what is there; any
## other part replaces it (level 0 leaves a gap).
static func _paint(spans: Array[Array], from: float, to: float, level: int, glow: bool) -> Array[Array]:
	var out: Array[Array] = []
	for span: Array in spans:
		var x0: float = span[0]
		var x1: float = span[1]
		if x1 <= from or x0 >= to:
			out.append(span)
			continue
		if x0 < from:
			out.append([x0, from, span[2], span[3]])
		if x1 > to:
			out.append([to, x1, span[2], span[3]])
		if glow:
			out.append([maxf(x0, from), minf(x1, to), span[2], true])
	if not glow and level > 0:
		out.append([from, to, level, false])
	return out


func _apply_settings() -> void:
	set_process(is_breathing())
	queue_redraw()


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	_apply_settings()
