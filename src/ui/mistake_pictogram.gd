extends Control
## A small pictogram for one kind of mistake (AttemptAnalysis.KIND_*), drawn
## with lines only: no assets, no text. Each kind has its own SHAPE, so the
## pictograms never rely on colour (spec 14); the colour only follows the
## theme. Decorative: the label next to it carries the meaning, so it ignores
## the mouse and is not announced.
##
##     const MistakePictogram := preload("res://src/ui/mistake_pictogram.gd")
##     var icon: MistakePictogram = MistakePictogram.create("wall", 28.0, color)
##     # or draw one on any CanvasItem (the board's Overlay does):
##     MistakePictogram.draw_pictogram(canvas, "wall", rect, color)
##
## KIND_PATTERN ("pattern", a magnifier) is not a mistake: it is the "Pattern
## you missed" block's picture for a pattern without operators (level_complete),
## a shape no mistake kind uses. Unknown kinds draw a plain ring.

const Self := preload("res://src/ui/mistake_pictogram.gd")

const KIND_PATTERN: String = "pattern"

## The kind drawn (AttemptAnalysis.KIND_*).
var kind: String = "":
	set(value):
		kind = value
		queue_redraw()
## Line colour.
var color: Color = Color.WHITE:
	set(value):
		color = value
		queue_redraw()


## A pictogram control of `side` x `side` pixels.
static func create(p_kind: String, side: float, p_color: Color) -> Self:
	var icon: Self = Self.new()
	icon.kind = p_kind
	icon.color = p_color
	icon.custom_minimum_size = Vector2(side, side)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.focus_mode = Control.FOCUS_NONE
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return icon


func _draw() -> void:
	var side: float = minf(size.x, size.y)
	draw_pictogram(self, kind, Rect2(Vector2.ZERO, Vector2(side, side)), color)


## Draws the pictogram for `p_kind` inside `rect` on `canvas`.
static func draw_pictogram(canvas: CanvasItem, p_kind: String, rect: Rect2, p_color: Color) -> void:
	var s: float = minf(rect.size.x, rect.size.y)
	var o: Vector2 = rect.position + (rect.size - Vector2(s, s)) * 0.5
	var w: float = maxf(1.5, s * 0.09)
	var c: Vector2 = o + Vector2(s, s) * 0.5
	var p: Callable = func(x: float, y: float) -> Vector2: return o + Vector2(x * s, y * s)
	match p_kind:
		"collector":
			# A cup, a quarter full.
			canvas.draw_polyline(PackedVector2Array([p.call(0.2, 0.2), p.call(0.25, 0.82), p.call(0.75, 0.82), p.call(0.8, 0.2)]), p_color, w)
			canvas.draw_line(p.call(0.27, 0.66), p.call(0.73, 0.66), p_color, w)
		"too_many":
			# A cup filled to the brim, one bead above it.
			canvas.draw_polyline(PackedVector2Array([p.call(0.2, 0.3), p.call(0.25, 0.86), p.call(0.75, 0.86), p.call(0.8, 0.3)]), p_color, w)
			canvas.draw_line(p.call(0.27, 0.36), p.call(0.73, 0.36), p_color, w)
			canvas.draw_circle(p.call(0.5, 0.14), s * 0.08, p_color)
		"required_combo":
			# A star with a padlock bar under it.
			_star(canvas, p.call(0.5, 0.42), s * 0.34, p_color, w, false)
			canvas.draw_line(p.call(0.2, 0.88), p.call(0.8, 0.88), p_color, w)
		"overload":
			# Warning triangle.
			canvas.draw_polyline(PackedVector2Array([p.call(0.5, 0.12), p.call(0.9, 0.86), p.call(0.1, 0.86), p.call(0.5, 0.12)]), p_color, w)
			canvas.draw_line(p.call(0.5, 0.38), p.call(0.5, 0.62), p_color, w)
			canvas.draw_circle(p.call(0.5, 0.74), w * 0.7, p_color)
		"stasis":
			# Snowflake.
			for i: int in 3:
				var angle: float = PI / 3.0 * float(i) + PI / 2.0
				var arm: Vector2 = Vector2(cos(angle), sin(angle)) * s * 0.38
				canvas.draw_line(c - arm, c + arm, p_color, w)
		"balance":
			# A gauge with its band and the needle outside it.
			canvas.draw_line(p.call(0.1, 0.62), p.call(0.9, 0.62), p_color, w)
			canvas.draw_line(p.call(0.35, 0.5), p.call(0.35, 0.74), p_color, w)
			canvas.draw_line(p.call(0.65, 0.5), p.call(0.65, 0.74), p_color, w)
			canvas.draw_polyline(PackedVector2Array([p.call(0.74, 0.18), p.call(0.84, 0.42), p.call(0.94, 0.18), p.call(0.74, 0.18)]), p_color, w)
		"wall":
			# Bricks.
			canvas.draw_rect(Rect2(p.call(0.12, 0.2), Vector2(s * 0.76, s * 0.6)), p_color, false, w)
			canvas.draw_line(p.call(0.12, 0.5), p.call(0.88, 0.5), p_color, w)
			canvas.draw_line(p.call(0.5, 0.2), p.call(0.5, 0.5), p_color, w)
			canvas.draw_line(p.call(0.32, 0.5), p.call(0.32, 0.8), p_color, w)
			canvas.draw_line(p.call(0.68, 0.5), p.call(0.68, 0.8), p_color, w)
		"exit":
			# An arrow crossing the edge of the board.
			canvas.draw_line(p.call(0.62, 0.1), p.call(0.62, 0.9), p_color, w)
			canvas.draw_line(p.call(0.12, 0.5), p.call(0.88, 0.5), p_color, w)
			canvas.draw_polyline(PackedVector2Array([p.call(0.72, 0.36), p.call(0.9, 0.5), p.call(0.72, 0.64)]), p_color, w)
		"rejected":
			# A crossed circle.
			canvas.draw_arc(c, s * 0.38, 0.0, TAU, 28, p_color, w)
			canvas.draw_line(p.call(0.34, 0.34), p.call(0.66, 0.66), p_color, w)
			canvas.draw_line(p.call(0.66, 0.34), p.call(0.34, 0.66), p_color, w)
		"timeout":
			# A loop arrow.
			canvas.draw_arc(c, s * 0.34, -PI * 0.35, PI * 1.45, 24, p_color, w)
			var tip: Vector2 = c + Vector2(cos(-PI * 0.35), sin(-PI * 0.35)) * s * 0.34
			canvas.draw_polyline(PackedVector2Array([tip + Vector2(-s * 0.2, -s * 0.02), tip, tip + Vector2(-s * 0.02, s * 0.2)]), p_color, w)
		"cap":
			# An open box spilling over.
			canvas.draw_polyline(PackedVector2Array([p.call(0.2, 0.36), p.call(0.2, 0.86), p.call(0.8, 0.86), p.call(0.8, 0.36)]), p_color, w)
			canvas.draw_line(p.call(0.2, 0.46), p.call(0.8, 0.46), p_color, w)
			canvas.draw_circle(p.call(0.5, 0.2), s * 0.08, p_color)
			canvas.draw_circle(p.call(0.86, 0.22), s * 0.06, p_color)
		"half_combo":
			# Three links: two done, the last one missing.
			canvas.draw_line(p.call(0.18, 0.5), p.call(0.5, 0.5), p_color, w)
			canvas.draw_circle(p.call(0.18, 0.5), s * 0.11, p_color)
			canvas.draw_circle(p.call(0.5, 0.5), s * 0.11, p_color)
			canvas.draw_arc(p.call(0.82, 0.5), s * 0.11, 0.0, TAU, 16, p_color, w * 0.8)
			canvas.draw_dashed_line(p.call(0.6, 0.5), p.call(0.7, 0.5), p_color, w * 0.8, s * 0.04)
		"combo_missed":
			_star(canvas, c, s * 0.4, p_color, w, false)
		"perfect":
			# A tick in a dashed circle.
			canvas.draw_polyline(PackedVector2Array([p.call(0.26, 0.52), p.call(0.44, 0.7), p.call(0.76, 0.32)]), p_color, w)
			for i: int in 8:
				var start: float = TAU / 8.0 * float(i)
				canvas.draw_arc(c, s * 0.42, start, start + TAU / 16.0, 4, p_color, w * 0.7)
		"near_miss":
			# A target.
			canvas.draw_arc(c, s * 0.4, 0.0, TAU, 28, p_color, w)
			canvas.draw_arc(c, s * 0.22, 0.0, TAU, 20, p_color, w)
			canvas.draw_circle(c, s * 0.07, p_color)
		"efficiency":
			# A stack with one too many.
			for i: int in 3:
				canvas.draw_rect(Rect2(p.call(0.18, 0.18 + 0.24 * float(i)), Vector2(s * 0.5, s * 0.16)), p_color, false, w * 0.8)
			canvas.draw_line(p.call(0.74, 0.5), p.call(0.94, 0.5), p_color, w)
		"unused":
			# An empty, dashed operator slot.
			var corners: Array[Vector2] = [p.call(0.18, 0.18), p.call(0.82, 0.18), p.call(0.82, 0.82), p.call(0.18, 0.82)]
			for i: int in 4:
				canvas.draw_dashed_line(corners[i], corners[(i + 1) % 4], p_color, w * 0.8, s * 0.1)
		"pattern":
			# A magnifier over three small squares in a row.
			canvas.draw_arc(p.call(0.42, 0.42), s * 0.27, 0.0, TAU, 28, p_color, w)
			canvas.draw_line(p.call(0.62, 0.62), p.call(0.88, 0.88), p_color, w * 1.3)
			for i: int in 3:
				canvas.draw_rect(Rect2(p.call(0.25 + 0.12 * float(i), 0.37), Vector2(s * 0.09, s * 0.09)), p_color, true)
		_:
			canvas.draw_arc(c, s * 0.36, 0.0, TAU, 24, p_color, w)


static func _star(canvas: CanvasItem, center: Vector2, radius: float, p_color: Color, width: float, filled: bool) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in 11:
		var r: float = radius if i % 2 == 0 else radius * 0.45
		var angle: float = -PI / 2.0 + PI / 5.0 * float(i)
		points.append(center + Vector2(cos(angle), sin(angle)) * r)
	if filled:
		canvas.draw_colored_polygon(points.slice(0, 10), p_color)
	else:
		canvas.draw_polyline(points, p_color, width)
