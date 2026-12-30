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
## - The name of a control ("[pulse:Pulse]", "[gauge:gauge]") is drawn the
##   same way in the light of the stage (light.solus): the Pulse button's
##   play triangle, a plain gauge. It is neither the tick nor the red arrow
##   of "heats".
## - "heats" and "cools" ("[chaos:...]", "[order:...]") carry the gauge's own
##   arrows (EntropyGauge.draw_sign()): hotter is to its right, cooler to its
##   left, in every language.
## - A key token ("{key:rotate_operator}") is drawn as a key cap holding the
##   key as it is bound right now, in the shared keycap look (Keycap.draw_cap()).
## With `instant` (reduced motion) every word is simply there.
##
## Parts: the part after "|" follows the first after one space when the
## whole caption fits on one line; when it has to wrap anyway, it starts on
## a line of its own.
## LINE ENDS. A caption takes as few lines as its words need, and among those
## the line ends where the sentence breathes: after a full stop or a colon,
## else after a comma, else where the lines come out most even, so no word is
## left alone under a long line (_line_starts()).
## NO WORD LEAVES ITS LINE (audit design 2026-12-22, C8): a word or an
## emphasised run is one piece, and moves to the next line whole. One that is
## wider than a whole line breaks after its hyphens ("Fragment-" /
## "Gather-Resolve") or at its spaces; its picture stands before the first
## piece only, and each piece has its line under it. What still does not fit
## is told (lay_out()'s "fits"), and the card gives the caption a smaller
## font (TutorialLayout).
## Lines lead (owner 2026-12-02): each line starts at the leading edge of
## the control, the left in left to right, never centred (line_extents()).
## Right to left (is_layout_rtl(), Hebrew): the words run from the right,
## the picture of an emphasised word sits on its right (in front of it) and
## its line grows from the right; the texts are shaped right to left.
##
## THE FONT is `font_px`, chosen by the card's layout for every step
## (TutorialLayout.plan()); 0 is BASE_FONT_SIZE with the font scale.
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
const HudIcons := preload("res://src/ui/hud_icons.gd")
const EntropyGauge := preload("res://src/ui/entropy_gauge.gd")
const EntropyMood := preload("res://src/systems/entropy_mood.gd")

## Seconds between two words starting to appear.
const WORD_SECONDS: float = 0.17
## Seconds one word takes to appear.
const APPEAR_SECONDS: float = 0.26
## Font size before the font scale (spec 14.4) is applied.
const BASE_FONT_SIZE: int = 30
## The height of a line, the space between two words, the side of a word's
## picture and the gap after it, as shares of the font size.
const LINE_SHARE: float = 1.5
const SPACE_SHARE: float = 0.3
const ICON_SHARE: float = 0.95
const ICON_GAP_SHARE: float = 0.18
## A key cap's text as a share of the font size.
const KEY_SHARE: float = 0.82

const NEVER: float = 1.0e9
## LINE ENDS: the marks a line ends after best, and next best.
const FULL_RESTS: String = ".:;?!"
const SHORT_RESTS: String = ",)"

var _words: Array[TutorialData.Word] = []
## Per piece, in reading order (one per word, more for a word that breaks):
## {word: int (its index in _words), rect: Rect2 (the whole piece), mark:
## Rect2 (the marked part without pre / post), text: String (the part of the
## word it shows), pre: String, post: String (the plain text directly before
## and after it), icon: float (side of the picture in front, 0 for none),
## text_px: int (font size of the word's own text; smaller in a key cap)}.
var _boxes: Array[Dictionary] = []
var _reveal_at: PackedFloat32Array = PackedFloat32Array()
var _time: float = 0.0
var _instant: bool = true
var _laid_out_width: float = -1.0
var _content_height: float = 0.0

## The font size in pixels (0: BASE_FONT_SIZE with the font scale).
var font_px: int = 0:
	set(value):
		if font_px != value:
			font_px = value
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


## The marked part of word number `nth` (from 0) of emphasis `kind`, in this
## control's coordinates: its last piece when it is broken. Empty when the
## caption has no such word.
func mark_rect(kind: StringName, nth: int = 0) -> Rect2:
	var index: int = _word_of(kind, nth)
	var mark: Rect2 = Rect2()
	for box: Dictionary in _boxes:
		if box["word"] == index:
			mark = box["mark"]
			mark.position.y += _offset_y()
	return mark


## How far word number `nth` of emphasis `kind` has appeared, 0 to 1.
func mark_progress(kind: StringName, nth: int = 0) -> float:
	var index: int = _word_of(kind, nth)
	return _progress(index) if index >= 0 else 0.0


## The boxes the words stand in, line by line, in this control's
## coordinates: the pointer lines of a wide window keep off them.
func word_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for box: Dictionary in _boxes:
		var rect: Rect2 = box["rect"]
		rect.position.y += _offset_y()
		rects.append(rect)
	return rects


func _word_of(kind: StringName, nth: int) -> int:
	var seen: int = 0
	for i: int in _words.size():
		if _words[i].kind == kind:
			if seen == nth:
				return i
			seen += 1
	return -1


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


## The font size in pixels the caption is drawn with right now.
func font_pixels() -> int:
	return font_px if font_px > 0 else ThemePalette.font_size(BASE_FONT_SIZE)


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
			# As pale as the ring the board draws round them.
			return UiStyle.color(&"stage.ink")
		&"chaos", &"bad":
			return ThemePalette.chaos_color() if kind == &"chaos" else ThemePalette.danger()
		&"order":
			return ThemePalette.order_color()
		&"good":
			return ThemePalette.good()
		&"combo":
			return UiStyle.color(&"status.warn")
		&"pulse", &"gauge":
			return UiStyle.color(&"light.solus")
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
## wall, a collector ring, a source arrow, the gauge's arrows for chaos and
## order, a tick, a cross, a star for a combo, the play triangle of the Pulse
## button, a gauge (a bar with its marker).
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
			# As on the board: a ring with a bead in it.
			canvas.draw_arc(center, half * 0.84, 0.0, TAU, 28, color, stroke * 0.7, true)
			canvas.draw_circle(center, half * 0.34, color)
		&"source":
			# As on the board: a ringed bead with an arrow head going out.
			var middle: Vector2 = center - Vector2(half * 0.22, 0.0)
			canvas.draw_arc(middle, half * 0.66, 0.0, TAU, 24, color, stroke * 0.7, true)
			canvas.draw_circle(middle, half * 0.3, color)
			ThemePalette.draw_arrow_head(canvas, center + Vector2(half * 0.98, 0.0), Vector2.RIGHT, half * 0.55, half * 0.8, ink)
		&"chaos", &"order":
			EntropyGauge.draw_sign(canvas, center.x - half, center.y, extent / 1.6, EntropyMood.PUSH_CHAOS if kind == &"chaos" else EntropyMood.PUSH_ORDER, color)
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
		&"pulse":
			var play: Rect2 = Rect2(center - Vector2(half, half), Vector2(extent, extent))
			HudIcons.draw_icon(canvas, &"play", play, color, HudIcons.stroke_width(extent))
		&"gauge":
			# A bar with round ends and the marker standing across it.
			var line: float = HudIcons.stroke_width(extent)
			var bar: Rect2 = Rect2(center - Vector2(half * 0.92, half * 0.36), Vector2(extent * 0.92, extent * 0.36))
			var ring: float = bar.size.y * 0.5
			for side: float in [-1.0, 1.0]:
				var at: Vector2 = Vector2(center.x + side * (bar.size.x * 0.5 - ring), center.y)
				canvas.draw_arc(at, ring, PI * 0.5 if side < 0.0 else -PI * 0.5, PI * 1.5 if side < 0.0 else PI * 0.5, 14, color, line, true)
				canvas.draw_line(Vector2(bar.position.x + ring, center.y + side * ring), Vector2(bar.end.x - ring, center.y + side * ring), color, line, true)
			var marker_x: float = center.x + half * 0.16
			canvas.draw_line(Vector2(marker_x, center.y - half * 0.74), Vector2(marker_x, center.y + half * 0.74), color, line * 1.4, true)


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
	var laid: Dictionary = lay_out(_words, width, font_pixels(), is_layout_rtl())
	_boxes.assign(laid["boxes"])
	_content_height = laid["height"]
	if not is_equal_approx(custom_minimum_size.y, _content_height):
		custom_minimum_size = Vector2(0.0, _content_height)
	queue_redraw()


## Lines are centred vertically in the control.
func _offset_y() -> float:
	return maxf(0.0, (size.y - _content_height) * 0.5)


## Lays `words` out at `font_size` in lines from the leading edge of `width`
## pixels: {boxes: Array[Dictionary] (see _boxes), lines: int, height: float,
## fits: bool (no piece is wider than its line)}.
static func lay_out(words: Array[TutorialData.Word], width: float, font_size: int, rtl: bool = false) -> Dictionary:
	var face: Font = ThemePalette.font()
	var line_height: float = float(font_size) * LINE_SHARE
	var space: float = float(font_size) * SPACE_SHARE
	var whole: Array[Dictionary] = []
	var one_line: float = 0.0
	for i: int in words.size():
		var word: TutorialData.Word = words[i]
		var piece: Dictionary = _piece(face, word, word.shown_text(), word.pre, word.post, true, font_size)
		piece["word"] = i
		whole.append(piece)
		one_line += float(piece["total"]) + (space if i > 0 else 0.0)
	# The part after "|" starts on a line of its own when the caption has to
	# wrap anyway; on one line it follows after one ordinary space.
	var wraps: bool = one_line > width
	var boxes: Array[Dictionary] = []
	var fits: bool = true
	# The pieces between two forced line ends (a new part, a broken word)
	# share the lines they need.
	var line: int = -1
	var row: Array[Dictionary] = []
	for i: int in words.size():
		var pieces: Array[Dictionary] = [whole[i]]
		if float(whole[i]["total"]) > width:
			pieces = _broken(face, words[i], i, width, font_size)
		for k: int in pieces.size():
			var forced: bool = k > 0 or (wraps and i > 0 and words[i].segment != words[i - 1].segment)
			if forced:
				line = _set_lines(row, width, space, line)
				row.clear()
			row.append(pieces[k])
			boxes.append(pieces[k])
			fits = fits and float(pieces[k]["total"]) <= width + 0.01
	line = _set_lines(row, width, space, line)
	for box: Dictionary in boxes:
		var top: float = float(int(box["line"])) * line_height
		var x: float = box["x"]
		box["rect"] = Rect2(x, top, box["total"], line_height)
		box["mark"] = Rect2(x + float(box["pre_width"]), top, box["mark_width"], line_height)
	if rtl:
		# Right to left: every line mirrored, so the first word is on the right.
		for box: Dictionary in boxes:
			for key: String in ["rect", "mark"]:
				var rect: Rect2 = box[key]
				rect.position.x = width - rect.end.x
				box[key] = rect
	var lines: int = line + 1
	return {"boxes": boxes, "lines": lines, "height": maxf(line_height, float(lines) * line_height), "fits": fits}


## Gives the pieces of `row` their line and place ("line", "x"), from the
## line after `last`; returns the last line taken.
static func _set_lines(row: Array[Dictionary], width: float, space: float, last: int) -> int:
	if row.is_empty():
		return last
	var starts: Array[int] = _line_starts(row, width, space)
	var x: float = 0.0
	for k: int in row.size():
		if starts.has(k):
			last += 1
			x = 0.0
		row[k]["line"] = last
		row[k]["x"] = x
		x += float(row[k]["total"]) + space
	return last


## LINE ENDS: the pieces of `row` that start a line. The fewest lines, then
## the best ends (_rest_cost()), then the most even lines (the least sum of
## the squares of the room left on them).
static func _line_starts(row: Array[Dictionary], width: float, space: float) -> Array[int]:
	var count: int = row.size()
	# From each piece to the end: [lines, cost of their ends, unevenness], and
	# the piece the next line starts with.
	var best: Array[Vector3] = []
	var next: Array[int] = []
	best.resize(count + 1)
	next.resize(count)
	best[count] = Vector3.ZERO
	for from: int in range(count - 1, -1, -1):
		var found: bool = false
		var x: float = -space
		for to: int in range(from, count):
			x += space + float(row[to]["total"])
			if to > from and x > width:
				break
			var after: Vector3 = best[to + 1]
			var ends: float = 0.0 if to + 1 == count else _rest_cost(row[to])
			var cost: Vector3 = Vector3(after.x + 1.0, after.y + ends, after.z + (width - x) * (width - x))
			# Vector3 compares x, then y, then z.
			if not found or cost < best[from]:
				found = true
				best[from] = cost
				next[from] = to + 1
	var starts: Array[int] = []
	var at: int = 0
	while at < count:
		starts.append(at)
		at = next[at]
	return starts


## What it costs to end a line after `piece`: nothing after a full stop or a
## colon, a little after a comma, more between two words of one thought.
static func _rest_cost(piece: Dictionary) -> float:
	var shown: String = String(piece["post"]) if not String(piece["post"]).is_empty() else String(piece["text"])
	if shown.is_empty():
		return 2.0
	if FULL_RESTS.contains(shown.right(1)):
		return 0.0
	return 1.0 if SHORT_RESTS.contains(shown.right(1)) else 2.0


## One piece of `word` showing `text`, measured; `leads`: it carries the
## word's picture.
static func _piece(face: Font, word: TutorialData.Word, text: String, pre: String, post: String, leads: bool, font_size: int) -> Dictionary:
	var icon: float = 0.0
	var text_px: int = font_size
	if word.kind == TutorialData.WORD_KEY:
		text_px = maxi(8, roundi(float(font_size) * KEY_SHARE))
	elif word.kind != &"" and leads:
		icon = float(font_size) * ICON_SHARE
	var mark_width: float = Keycap.cap_size(text, text_px).x if word.kind == TutorialData.WORD_KEY else _text_width(face, text, text_px)
	if icon > 0.0:
		mark_width += icon + float(font_size) * ICON_GAP_SHARE
	var pre_width: float = _text_width(face, pre, font_size)
	return {
		"text": text, "pre": pre, "post": post, "icon": icon, "text_px": text_px,
		"pre_width": pre_width, "mark_width": mark_width, "total": pre_width + mark_width + _text_width(face, post, font_size),
	}


## Word number `index`, wider than a line, in the fewest pieces that fit
## `width`: broken after a hyphen (which stays on the upper line) or at a
## space. A key cap, and a word with no such place, stays whole.
static func _broken(face: Font, word: TutorialData.Word, index: int, width: float, font_size: int) -> Array[Dictionary]:
	var pieces: Array[Dictionary] = []
	var text: String = word.shown_text()
	var from: int = 0
	while from < text.length():
		# The longest part from here that fits; the shortest when none does.
		var best: Dictionary = {}
		var next: int = text.length()
		for at: int in range(from + 1, text.length() + 1):
			var ends: bool = at == text.length()
			if not ends and (word.kind == TutorialData.WORD_KEY or (text[at - 1] != "-" and text[at] != " ")):
				continue
			var piece: Dictionary = _piece(face, word, text.substr(from, at - from), word.pre if from == 0 else "",
				word.post if ends else "", from == 0, font_size)
			if not best.is_empty() and float(piece["total"]) > width:
				break
			best = piece
			next = at if ends or text[at] != " " else at + 1
		best["word"] = index
		pieces.append(best)
		from = next
	return pieces


static func _text_width(face: Font, text: String, text_px: int) -> float:
	if text.is_empty():
		return 0.0
	return face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_px).x


# ----------------------------------------------------------------------------
# Drawing
# ----------------------------------------------------------------------------

func _draw() -> void:
	var face: Font = ThemePalette.font()
	var high_contrast: bool = ThemePalette.high_contrast()
	var outline: int = 4 if high_contrast else 0
	var rtl: bool = is_layout_rtl()
	var direction: TextServer.Direction = TextServer.DIRECTION_RTL if rtl else TextServer.DIRECTION_AUTO
	var px: int = font_pixels()
	for box: Dictionary in _boxes:
		var index: int = box["word"]
		var progress: float = _progress(index)
		if progress <= 0.0 or index >= _words.size():
			continue
		var word: TutorialData.Word = _words[index]
		var rect: Rect2 = box["rect"]
		var mark: Rect2 = box["mark"]
		rect.position.y += _offset_y()
		mark.position.y += _offset_y()
		var icon: float = box["icon"]
		var text_px: int = box["text_px"]
		var eased: float = 1.0 - pow(1.0 - progress, 3.0)
		var rise: float = (1.0 - eased) * float(px) * 0.4
		var alpha: float = eased
		var plain: Color = ThemePalette.text()
		plain.a = alpha
		var baseline: float = rect.position.y + rect.size.y * 0.5 + (face.get_ascent(px) - face.get_descent(px)) * 0.5 + rise
		# Left to right: pre | mark | post. Right to left: post | mark | pre.
		var pre: String = box["pre"]
		var post: String = box["post"]
		if not pre.is_empty():
			var pre_x: float = mark.end.x if rtl else rect.position.x
			_draw_text(face, Vector2(pre_x, baseline), pre, px, plain, outline, direction)
		var shown: String = box["text"]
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
				var used: float = icon + float(px) * ICON_GAP_SHARE
				if rtl:
					text_to -= used
				else:
					text_from += used
			_draw_text(face, Vector2(text_from, baseline), shown, px, color, outline, direction)
			# The line under the word grows from where the reading starts.
			var line_color: Color = kind_color(word.kind)
			line_color.a = alpha
			var under_y: float = rect.position.y + rect.size.y * 0.5 + float(px) * 0.62 + rise
			var under_width: float = (text_to - text_from) * eased
			var under_start: float = text_to if rtl else text_from
			var under_end: float = text_to - under_width if rtl else text_from + under_width
			draw_line(Vector2(under_start, under_y), Vector2(under_end, under_y), line_color, maxf(3.0, float(px) * 0.1))
		else:
			_draw_text(face, Vector2(mark.position.x, baseline), shown, px, plain, outline, direction)
		if not post.is_empty():
			var post_x: float = rect.position.x if rtl else mark.end.x
			_draw_text(face, Vector2(post_x, baseline), post, px, plain, outline, direction)


func _draw_text(face: Font, origin: Vector2, text: String, text_px: int, color: Color, outline: int,
		direction: TextServer.Direction = TextServer.DIRECTION_AUTO) -> void:
	if outline > 0:
		draw_string_outline(face, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_px, outline,
			Color(UiStyle.color(&"bg.base"), color.a), 3, direction)
	draw_string(face, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_px, color, 3, direction)
