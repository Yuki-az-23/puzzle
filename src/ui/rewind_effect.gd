extends Control
## RewindEffect: the short, soft "tape pulled back" look of a rewind (spec
## 15.19). A layer of the game board ("RewindLayer", above the particles,
## under the Overlay) that draws for DURATION seconds and then hides itself.
##
##     const RewindEffect := preload("res://src/ui/rewind_effect.gd")
##     _rewind_fx = RewindEffect.new()
##     add_child(_rewind_fx)
##     _rewind_fx.play(board_rect, piece_rects)   # false = nothing is shown
##
## WHAT IT DRAWS (and what it never does)
##   A small horizontal colour split: the outline of the board plate and of
##   every piece on it (operators, sources, collectors) is drawn twice, one
##   copy shifted left in the `accent` token and one shifted right in the
##   `signal` token. The shift starts at SPLIT_PX (4 px) and eases out to 0;
##   the copies start at MAX_ALPHA (faint) and fade to nothing. Over them
##   LINE_COUNT thin horizontal scan-lines drift up the board once, each
##   1 px, at LINE_ALPHA.
##   Everything is a thin line: no filled area, no full-screen colour, no
##   shake, nothing that switches on and off. The brightness of each line
##   rises once (it appears) and then only falls, so nothing flashes or
##   strobes. The whole effect lasts DURATION (0.5 s, under the 0.6 s limit).
##
## OFF under reduced motion and in high contrast: play() returns false and
## draws nothing at all (allowed()); the rewind is then only the state change
## and its announcement. A settings change during the effect stops it.
##
## Time moves with step(delta); _process() calls it. Tests call
## set_process(false) and step() themselves. `draw_calls` counts the lines
## of the last redraw (0 while hidden), `peak_alpha` is the strongest alpha
## that redraw used.
##
## mouse_filter IGNORE; not focusable; no accessible text (the board
## announces the rewind).

const UiStyle := preload("res://src/ui/ui_style.gd")

## Seconds from start to nothing.
const DURATION: float = 0.5
## Largest shift of each colour copy, px.
const SPLIT_PX: float = 4.0
## Alpha of the copies at the start.
const MAX_ALPHA: float = 0.3
## Thin lines that drift up the board once.
const LINE_COUNT: int = 4
const LINE_ALPHA: float = 0.12

## Lines drawn by the last redraw (tests).
var draw_calls: int = 0
## Strongest alpha the last redraw used (tests).
var peak_alpha: float = 0.0

var _left: float = 0.0
var _area: Rect2 = Rect2()
var _rects: Array[Rect2] = []


func _init() -> void:
	name = "RewindLayer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	step(delta)


## True when the effect may be shown: not under reduced motion and not in
## high contrast.
static func allowed() -> bool:
	return not UiStyle.reduced_motion() and not UiStyle.high_contrast()


## Starts the effect over `area` (the board plate) and `rects` (one per piece
## on the board), all in this layer's coordinates. Returns false, and shows
## nothing, when allowed() is false or the area is empty.
func play(area: Rect2, rects: Array[Rect2]) -> bool:
	if not allowed() or area.size.x <= 0.0 or area.size.y <= 0.0:
		stop()
		return false
	_area = area
	_rects = rects.duplicate()
	_left = DURATION
	visible = true
	set_process(true)
	queue_redraw()
	return true


## Ends the effect at once.
func stop() -> void:
	_left = 0.0
	_rects.clear()
	draw_calls = 0
	peak_alpha = 0.0
	visible = false
	set_process(false)
	queue_redraw()


## True while the effect is on screen.
func is_playing() -> bool:
	return _left > 0.0


## Seconds the effect still runs (0 when it is over).
func time_left() -> float:
	return maxf(0.0, _left)


## Moves the effect on by `delta` seconds.
func step(delta: float) -> void:
	if _left <= 0.0:
		return
	if not allowed():
		stop()
		return
	_left -= maxf(0.0, delta)
	if _left <= 0.0:
		stop()
		return
	queue_redraw()


## How strong the effect is right now, 1 at the start falling to 0 (ease
## out: fast at first, slow at the end).
func strength() -> float:
	if _left <= 0.0:
		return 0.0
	var t: float = clampf(_left / DURATION, 0.0, 1.0)
	return t * t


func _draw() -> void:
	draw_calls = 0
	peak_alpha = 0.0
	var power: float = strength()
	if power <= 0.0:
		return
	var shift: float = SPLIT_PX * power
	var alpha: float = MAX_ALPHA * power
	var left_ink: Color = Color(UiStyle.color(&"accent"), alpha)
	var right_ink: Color = Color(UiStyle.color(&"signal"), alpha)
	var shapes: Array[Rect2] = [_area]
	shapes.append_array(_rects)
	for rect: Rect2 in shapes:
		if rect.size.x < 2.0 or rect.size.y < 2.0:
			continue
		_outline(Rect2(rect.position - Vector2(shift, 0.0), rect.size), left_ink)
		_outline(Rect2(rect.position + Vector2(shift, 0.0), rect.size), right_ink)
	peak_alpha = alpha
	# The scan-lines: evenly spaced, drifting up by one spacing over the run.
	var spacing: float = _area.size.y / float(LINE_COUNT)
	var drift: float = (1.0 - clampf(_left / DURATION, 0.0, 1.0)) * spacing
	var line_ink: Color = Color(UiStyle.color(&"text.primary"), LINE_ALPHA * power)
	for index: int in LINE_COUNT:
		var y: float = roundf(_area.end.y - float(index) * spacing - drift) - 0.5
		if y <= _area.position.y or y >= _area.end.y:
			continue
		draw_line(Vector2(_area.position.x, y), Vector2(_area.end.x, y), line_ink, 1.0)
		draw_calls += 1


func _outline(rect: Rect2, ink: Color) -> void:
	draw_rect(rect, ink, false, 1.0)
	draw_calls += 4
