extends Control
## Draws the visual hint on the board (spec 15.17): a soft region, a ghost
## operator with a dashed outline, a direction arrow, and a small chip with
## the tier pips and the Hide / Tutorial buttons. No sentence of hint text is
## drawn: what to change is shown, the words go to the screen reader.
##
##     const HintOverlay := preload("res://src/ui/hint_overlay.gd")
##     var hint: HintOverlay = HintOverlay.new()
##     overlay.add_child(hint)                  # the board's Overlay layer
##     hint.show_plan(plan, HintPlanner.TIER_CELL, level.grid_size, has_tutorial)
##     hint.clear()
##
## It fills its parent (the board's Overlay, which covers the grid exactly),
## so a cell is size / grid_size pixels. It draws behind the parent's own
## drawing (show_behind_parent), so the keyboard cursor stays on top, and
## above the operators, so a ghost can sit on an occupied cell.
##
## WHAT EACH TIER DRAWS (HintPlanner.TIER_*)
##   BROAD   the region (a row, a column or a 3x3 area): glowing fill, dotted
##           outline and diagonal hatching, plus the wrong particle path as a
##           dotted line in the particle's colour with its shape at the start
##           and a cross (lost) or a ring (collected) at the end
##   CELL    the cell: dashed outline, glow, and a ghost of the operator type
##           without its arrow (a cross over it for &"remove", a curved arrow
##           for &"rotate", a dashed arrow from the source cell for &"move")
##   EXACT   the same with the direction: the ghost's arrow plus a bold arrow
##   SOLVED  nothing to change this turn: a check mark badge and a dashed
##           ring around the grid; the chip says "Ready to pulse", or "Pulse,
##           then ask again" when the next wave needs a new arrangement
##   LOST    no known way to win from here: a cross badge and a dashed ring
##           around the grid; the chip says "No way to win now" and shows a
##           Restart button (node "HintRestartButton")
## Shapes carry the meaning, never colour alone. With reduced motion nothing
## moves (the glow is steady); otherwise the glow breathes slowly. High
## contrast: thicker lines and opaque backings. The chip's text follows the
## font scale.
##
## The chip: "Hint" with three tier pips (SOLVED and LOST: the few words
## above instead, without pips), a Restart button on LOST only, a Hide button
## whose keycap is the Back key, and a Tutorial button (node
## "HintTutorialButton") on levels with a tutorial. It sits at the top or the
## bottom edge of the grid, away from the hinted cell. focus_buttons() lists
## its visible buttons in Tab order.

## The Hide button was pressed.
signal hide_pressed()
## The Tutorial button was pressed.
signal tutorial_pressed()
## The Restart button (shown on TIER_LOST) was pressed.
signal restart_pressed()

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const HintPlanner := preload("res://src/systems/hint_planner.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const Keycap := preload("res://src/ui/keycap.gd")

## Seconds for one slow breath of the glow (without reduced motion).
const BREATH_SECONDS: float = 2.4

## The plan being shown ({} = nothing).
var plan: Dictionary = {}
## The tier being shown (HintPlanner.TIER_*; TIER_NONE = hidden).
var tier: int = HintPlanner.TIER_NONE
## Grid size in cells.
var grid_size: Vector2i = Vector2i.ONE

var chip: PanelContainer = null
var hide_button: Button = null
var restart_button: Button = null
var tutorial_button: Button = null
var _pips: Control = null
var _chip_label: Label = null
var _time: float = 0.0


func _init() -> void:
	name = "HintOverlay"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	show_behind_parent = true
	visible = false
	accessibility_name = "Hint"
	_build_chip()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ThemePalette.connect_changed(_on_setting_changed)
	set_process(false)


func _exit_tree() -> void:
	ThemePalette.disconnect_changed(_on_setting_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_place_chip()
		queue_redraw()


## Shows `p_plan` (HintPlanner.plan()) at `p_tier` on a grid of `p_grid_size`
## cells. `has_tutorial` shows the Tutorial button.
func show_plan(p_plan: Dictionary, p_tier: int, p_grid_size: Vector2i, has_tutorial: bool) -> void:
	plan = p_plan
	tier = p_tier
	grid_size = Vector2i(maxi(1, p_grid_size.x), maxi(1, p_grid_size.y))
	visible = tier != HintPlanner.TIER_NONE
	tutorial_button.visible = has_tutorial
	restart_button.visible = tier == HintPlanner.TIER_LOST
	_pips.visible = tier != HintPlanner.TIER_SOLVED and tier != HintPlanner.TIER_LOST
	_chip_label.text = chip_text(plan, tier)
	accessibility_name = _chip_label.text
	_refresh_keys()
	_pips.queue_redraw()
	chip.reset_size()
	_place_chip()
	set_process(visible and not ThemePalette.reduced_motion())
	queue_redraw()


## Hides everything.
func clear() -> void:
	plan = {}
	tier = HintPlanner.TIER_NONE
	visible = false
	set_process(false)
	queue_redraw()


## The few words on the chip for `p_tier` of `p_plan`.
static func chip_text(p_plan: Dictionary, p_tier: int) -> String:
	match p_tier:
		HintPlanner.TIER_SOLVED:
			return "Pulse, then ask again" if bool(p_plan.get("next_changes", false)) else "Ready to pulse"
		HintPlanner.TIER_LOST:
			return "No way to win now"
	return "Hint"


## True while a hint is drawn.
func is_showing() -> bool:
	return visible and tier != HintPlanner.TIER_NONE


## The cell the hint points at (Vector2i(-1, -1) when none).
func hinted_cell() -> Vector2i:
	var top: Dictionary = plan.get("top", {})
	if top.is_empty():
		return Vector2i(-1, -1)
	return top["pos"]


## Re-reads the key names (call after the bindings change).
func refresh_keys() -> void:
	_refresh_keys()


## The chip's visible buttons, in Tab order (empty while hidden).
func focus_buttons() -> Array[Button]:
	var found: Array[Button] = []
	if not is_showing():
		return found
	if restart_button.visible:
		found.append(restart_button)
	found.append(hide_button)
	if tutorial_button.visible:
		found.append(tutorial_button)
	return found


func _process(delta: float) -> void:
	_time = fmod(_time + delta, BREATH_SECONDS * 8.0)
	queue_redraw()


# ----------------------------------------------------------------------------
# Chip
# ----------------------------------------------------------------------------

func _build_chip() -> void:
	chip = PanelContainer.new()
	chip.name = "HintChip"
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	ThemePalette.style_panel(chip)
	add_child(chip)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Row"
	row.add_theme_constant_override(&"separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	chip.add_child(row)
	_chip_label = ThemePalette.make_label("Hint", 15, ThemePalette.accent())
	_chip_label.name = "Title"
	_chip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_chip_label)
	_pips = Control.new()
	_pips.name = "Pips"
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.custom_minimum_size = Vector2(54.0, 18.0)
	_pips.draw.connect(_draw_pips)
	row.add_child(_pips)
	restart_button = Keycap.make_button("Restart", "Restart the level", "Starts this level again from the first wave.", 14)
	restart_button.name = "HintRestartButton"
	restart_button.visible = false
	restart_button.pressed.connect(func() -> void: restart_pressed.emit())
	row.add_child(restart_button)
	hide_button = Keycap.make_button("Hide", "Hide the hint", "Hides the hint. It does not cost anything.", 14)
	hide_button.name = "HideButton"
	hide_button.pressed.connect(func() -> void: hide_pressed.emit())
	row.add_child(hide_button)
	tutorial_button = ThemePalette.make_button("Tutorial", "Show the tutorial again", "Opens the animated tutorial of this level.", 14)
	tutorial_button.name = "HintTutorialButton"
	tutorial_button.visible = false
	tutorial_button.pressed.connect(func() -> void: tutorial_pressed.emit())
	row.add_child(tutorial_button)


func _refresh_keys() -> void:
	if hide_button == null:
		return
	var key: String = KeyBindings.label(KeyBindings.BACK)
	hide_button.text = "Hide"
	Keycap.set_button_key(hide_button, key)
	var shortcut: String = "" if key.is_empty() else " Shortcut: %s." % KeyBindings.keys_text(KeyBindings.BACK)
	hide_button.accessibility_description = "Hides the hint. It does not cost anything.%s" % shortcut
	var restart_key: String = KeyBindings.label(KeyBindings.RESTART)
	restart_button.text = "Restart"
	Keycap.set_button_key(restart_button, restart_key)
	var restart_shortcut: String = "" if restart_key.is_empty() else " Shortcut: %s." % KeyBindings.keys_text(KeyBindings.RESTART)
	restart_button.accessibility_description = "Starts this level again from the first wave.%s" % restart_shortcut


## At the top or the bottom edge of the grid, whichever is further from the
## hinted cell; centred, and kept inside the grid when it fits.
func _place_chip() -> void:
	if chip == null:
		return
	chip.reset_size()
	var chip_size: Vector2 = chip.get_combined_minimum_size()
	var cell: Vector2i = hinted_cell()
	var at_top: bool = cell.y < 0 or cell.y >= grid_size.y / 2
	var x: float = (size.x - chip_size.x) * 0.5
	var margin: float = 4.0
	var y: float = margin if at_top else size.y - chip_size.y - margin
	chip.position = Vector2(x, y).floor()
	chip.size = chip_size


func _draw_pips() -> void:
	var shown: int = 0
	match tier:
		HintPlanner.TIER_BROAD:
			shown = 1
		HintPlanner.TIER_CELL:
			shown = 2
		HintPlanner.TIER_EXACT, HintPlanner.TIER_SOLVED:
			shown = 3
	var side: float = minf(_pips.size.y, _pips.size.x / 3.0 - 4.0)
	var color: Color = ThemePalette.accent()
	for i: int in 3:
		var center: Vector2 = Vector2(side * 0.5 + float(i) * (side + 4.0), _pips.size.y * 0.5)
		var radius: float = side * 0.36
		if i < shown:
			_pips.draw_circle(center, radius, color)
		else:
			# Empty pips are rings: filled vs. hollow, not colour alone.
			_pips.draw_arc(center, radius, 0.0, TAU, 20, ThemePalette.text_dim(), 2.0)


# ----------------------------------------------------------------------------
# Board drawing
# ----------------------------------------------------------------------------

func _draw() -> void:
	if not is_showing():
		return
	var cell_size: float = minf(size.x / float(grid_size.x), size.y / float(grid_size.y))
	if cell_size < 4.0:
		return
	var glow: float = 1.0
	if not ThemePalette.reduced_motion():
		glow = 0.72 + 0.28 * sin(_time / BREATH_SECONDS * TAU)
	var high: bool = ThemePalette.high_contrast()
	var accent: Color = ThemePalette.accent()
	var width: float = 4.0 if high else 2.5
	if tier == HintPlanner.TIER_SOLVED:
		_draw_solved(cell_size, glow, width)
		return
	if tier == HintPlanner.TIER_LOST:
		_draw_lost(cell_size, glow, width)
		return
	var top: Dictionary = plan.get("top", {})
	if top.is_empty():
		return
	if tier == HintPlanner.TIER_BROAD:
		_draw_region(cell_size, glow, width, accent, high)
		_draw_path(cell_size, width, high)
		return
	var pos: Vector2i = top["pos"]
	var rect: Rect2 = _cell_rect(pos, cell_size)
	var kind: StringName = top["kind"]
	var op_type: int = int(top["type"])
	var exact: bool = tier == HintPlanner.TIER_EXACT
	var dir: Vector2i = top["dir"] if exact else Vector2i.ZERO
	# Glow and dashed outline around the cell.
	draw_rect(rect.grow(-1.0), Color(accent.r, accent.g, accent.b, (0.32 if high else 0.22) * glow), true)
	_dashed_rect(rect.grow(-3.0), accent, width, cell_size)
	if kind == HintPlanner.KIND_MOVE:
		var from: Vector2i = top["from"]
		var from_rect: Rect2 = _cell_rect(from, cell_size)
		_dashed_rect(from_rect.grow(-6.0), ThemePalette.text_dim(), width * 0.8, cell_size)
		_dashed_arrow(from_rect.get_center(), rect.get_center(), accent, width, cell_size)
	match kind:
		HintPlanner.KIND_REMOVE:
			OperatorView.draw_operator(self, rect, op_type, Vector2i.ZERO, 0.35)
			_cross(rect.get_center(), cell_size * 0.32, ThemePalette.danger(), width + 1.5)
		HintPlanner.KIND_ROTATE:
			_turn_glyph(rect, accent, width)
			if exact:
				_bold_arrow(rect, dir, accent, width)
		_:
			OperatorView.draw_operator(self, rect.grow(-cell_size * 0.06), op_type, dir, 0.62)
			if exact:
				_bold_arrow(rect, dir, accent, width)


func _draw_region(cell_size: float, glow: float, width: float, accent: Color, high: bool) -> void:
	var region: Dictionary = plan.get("region", {})
	var cells: Rect2i = region.get("rect", Rect2i())
	if cells.size.x <= 0 or cells.size.y <= 0:
		return
	var rect: Rect2 = Rect2(Vector2(cells.position) * cell_size, Vector2(cells.size) * cell_size)
	draw_rect(rect, Color(accent.r, accent.g, accent.b, (0.24 if high else 0.14) * glow), true)
	# Diagonal hatching: the region reads as a region without its colour.
	var hatch: Color = Color(accent.r, accent.g, accent.b, 0.35 if high else 0.22)
	var step: float = maxf(8.0, cell_size * 0.28)
	var offset: float = 0.0
	while offset < rect.size.x + rect.size.y:
		var a: Vector2 = rect.position + Vector2(offset, 0.0)
		var b: Vector2 = rect.position + Vector2(0.0, offset)
		var clipped: PackedVector2Array = _clip_diagonal(a, b, rect)
		if clipped.size() == 2:
			draw_line(clipped[0], clipped[1], hatch, 1.5)
		offset += step
	var backing: Color = Color(UiStyle.color(&"bg.base"), 0.85 if high else 0.5)
	var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i: int in 4:
		draw_line(corners[i], corners[(i + 1) % 4], backing, width + 2.0)
		ThemePalette.draw_dotted_line(self, corners[i], corners[(i + 1) % 4], accent, width, maxf(5.0, cell_size * 0.12), maxf(4.0, cell_size * 0.08))


func _draw_path(cell_size: float, width: float, high: bool) -> void:
	var path: Dictionary = plan.get("path", {})
	var cells: Array = path.get("cells", [])
	if cells.size() < 1:
		return
	var particle_type: int = int(path.get("type", 0))
	var color: Color = ThemePalette.particle_color(particle_type)
	var backing: Color = Color(UiStyle.color(&"bg.base"), 0.85 if high else 0.6)
	var points: PackedVector2Array = PackedVector2Array()
	for cell_value: Variant in cells:
		var cell: Vector2i = cell_value
		points.append((Vector2(cell) + Vector2(0.5, 0.5)) * cell_size)
	for i: int in range(1, points.size()):
		draw_line(points[i - 1], points[i], backing, width + 3.0)
		ThemePalette.draw_dotted_line(self, points[i - 1], points[i], color, width + 1.0, maxf(4.0, cell_size * 0.1), maxf(4.0, cell_size * 0.1))
	_shape_marker(points[0], cell_size * 0.16, particle_type, color, backing)
	var end_point: Vector2 = points[points.size() - 1]
	var end: StringName = StringName(path.get("end", &""))
	if end == &"collect":
		draw_arc(end_point, cell_size * 0.22, 0.0, TAU, 24, backing, width + 4.0)
		draw_arc(end_point, cell_size * 0.22, 0.0, TAU, 24, color, width + 1.0)
	elif end != &"":
		_cross(end_point, cell_size * 0.2, ThemePalette.danger(), width + 1.5)


func _draw_solved(cell_size: float, glow: float, width: float) -> void:
	var good: Color = ThemePalette.good()
	var whole: Rect2 = Rect2(Vector2.ZERO, Vector2(grid_size) * cell_size).grow(-3.0)
	_dashed_rect(whole, Color(good.r, good.g, good.b, 0.6 + 0.4 * glow), width, cell_size)
	var radius: float = clampf(cell_size * 0.42, 14.0, 40.0)
	var center: Vector2 = Vector2(whole.end.x - radius - 6.0, whole.end.y - radius - 6.0)
	draw_circle(center, radius + 2.0, Color(UiStyle.color(&"bg.base"), 0.8))
	draw_circle(center, radius, good)
	var ink: Color = ThemePalette.contrast_on(good)
	var tick: PackedVector2Array = PackedVector2Array([
		center + Vector2(-radius * 0.45, 0.0), center + Vector2(-radius * 0.1, radius * 0.38), center + Vector2(radius * 0.5, -radius * 0.38)])
	draw_polyline(tick, ink, maxf(3.0, radius * 0.18))


## LOST: a dashed ring in the danger colour and a cross badge, in the same
## places as the check of _draw_solved() (shape, not colour, tells them apart).
func _draw_lost(cell_size: float, glow: float, width: float) -> void:
	var bad: Color = ThemePalette.danger()
	var whole: Rect2 = Rect2(Vector2.ZERO, Vector2(grid_size) * cell_size).grow(-3.0)
	_dashed_rect(whole, Color(bad.r, bad.g, bad.b, 0.6 + 0.4 * glow), width, cell_size)
	var radius: float = clampf(cell_size * 0.42, 14.0, 40.0)
	var center: Vector2 = Vector2(whole.end.x - radius - 6.0, whole.end.y - radius - 6.0)
	draw_circle(center, radius + 2.0, Color(UiStyle.color(&"bg.base"), 0.8))
	draw_circle(center, radius, bad)
	var ink: Color = ThemePalette.contrast_on(bad)
	var arm: Vector2 = Vector2(radius * 0.42, radius * 0.42)
	var cross_width: float = maxf(3.0, radius * 0.18)
	draw_line(center - arm, center + arm, ink, cross_width)
	draw_line(center + Vector2(arm.x, -arm.y), center + Vector2(-arm.x, arm.y), ink, cross_width)


# ----------------------------------------------------------------------------
# Drawing helpers
# ----------------------------------------------------------------------------

func _cell_rect(pos: Vector2i, cell_size: float) -> Rect2:
	return Rect2(Vector2(pos) * cell_size, Vector2(cell_size, cell_size))


func _dashed_rect(rect: Rect2, color: Color, width: float, cell_size: float) -> void:
	var backing: Color = Color(UiStyle.color(&"bg.base"), 0.85 if ThemePalette.high_contrast() else 0.6)
	var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	var dash: float = maxf(5.0, cell_size * 0.12)
	for i: int in 4:
		draw_line(corners[i], corners[(i + 1) % 4], backing, width + 2.5)
		draw_dashed_line(corners[i], corners[(i + 1) % 4], color, width, dash)


func _dashed_arrow(from: Vector2, to: Vector2, color: Color, width: float, cell_size: float) -> void:
	var direction: Vector2 = to - from
	if direction.length() < 2.0:
		return
	var forward: Vector2 = direction.normalized()
	var tip: Vector2 = to - forward * cell_size * 0.34
	var start: Vector2 = from + forward * cell_size * 0.34
	var backing: Color = Color(UiStyle.color(&"bg.base"), 0.7)
	draw_line(start, tip, backing, width + 3.0)
	draw_dashed_line(start, tip, color, width + 0.5, maxf(5.0, cell_size * 0.12))
	ThemePalette.draw_arrow_head(self, tip + forward * 2.0, forward, cell_size * 0.2 + 3.0, cell_size * 0.22 + 5.0, backing)
	ThemePalette.draw_arrow_head(self, tip, forward, cell_size * 0.18, cell_size * 0.2, color)


## A bold arrow from the cell centre past its edge in `dir`.
func _bold_arrow(rect: Rect2, dir: Vector2i, color: Color, width: float) -> void:
	if dir == Vector2i.ZERO:
		return
	var facing: Vector2 = Vector2(dir)
	var extent: float = minf(rect.size.x, rect.size.y)
	var start: Vector2 = rect.get_center() + facing * extent * 0.5
	var tip: Vector2 = rect.get_center() + facing * extent * 0.95
	var backing: Color = Color(UiStyle.color(&"bg.base"), 0.85)
	draw_line(start, tip, backing, width * 2.0 + 3.0)
	draw_line(start, tip - facing * extent * 0.12, color, width * 2.0)
	ThemePalette.draw_arrow_head(self, tip + facing * 2.0, facing, extent * 0.26 + 3.0, extent * 0.34 + 5.0, backing)
	ThemePalette.draw_arrow_head(self, tip, facing, extent * 0.24, extent * 0.3, color)


## A curved "turn it" arrow around the cell (for &"rotate").
func _turn_glyph(rect: Rect2, color: Color, width: float) -> void:
	var center: Vector2 = rect.get_center()
	var radius: float = minf(rect.size.x, rect.size.y) * 0.44
	var backing: Color = Color(UiStyle.color(&"bg.base"), 0.8)
	draw_arc(center, radius, -PI * 0.85, PI * 0.35, 28, backing, width + 3.0)
	draw_arc(center, radius, -PI * 0.85, PI * 0.35, 28, color, width + 0.5)
	var end_angle: float = PI * 0.35
	var tip: Vector2 = center + Vector2(cos(end_angle), sin(end_angle)) * radius
	var tangent: Vector2 = Vector2(-sin(end_angle), cos(end_angle))
	ThemePalette.draw_arrow_head(self, tip + tangent * radius * 0.18, tangent, radius * 0.32, radius * 0.36, color)


func _cross(at: Vector2, arm: float, color: Color, width: float) -> void:
	var backing: Color = Color(UiStyle.color(&"bg.base"), 0.85)
	var a: Vector2 = Vector2(arm, arm)
	var b: Vector2 = Vector2(arm, -arm)
	draw_line(at - a, at + a, backing, width + 3.0)
	draw_line(at - b, at + b, backing, width + 3.0)
	draw_line(at - a, at + a, color, width)
	draw_line(at - b, at + b, color, width)


## The particle's shape (circle, square, triangle, diamond) at `at`.
func _shape_marker(at: Vector2, radius: float, particle_type: int, color: Color, backing: Color) -> void:
	var r: float = maxf(4.0, radius)
	var points: PackedVector2Array = PackedVector2Array()
	match GameTypes.particle_shape(particle_type):
		&"square":
			points = PackedVector2Array([at + Vector2(-r, -r), at + Vector2(r, -r), at + Vector2(r, r), at + Vector2(-r, r)])
		&"triangle":
			points = PackedVector2Array([at + Vector2(0.0, -r * 1.15), at + Vector2(r, r * 0.8), at + Vector2(-r, r * 0.8)])
		&"diamond":
			points = PackedVector2Array([at + Vector2(0.0, -r * 1.2), at + Vector2(r * 1.2, 0.0), at + Vector2(0.0, r * 1.2), at + Vector2(-r * 1.2, 0.0)])
	if points.is_empty():
		draw_circle(at, r + 2.0, backing)
		draw_circle(at, r, color)
		return
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, backing, 4.0)
	draw_colored_polygon(points, color)


## The part of the line a-b inside `rect` (a on the top edge side, b on the
## left edge side of the diagonal). Empty when it misses.
func _clip_diagonal(a: Vector2, b: Vector2, rect: Rect2) -> PackedVector2Array:
	# The line x + y = c (relative to rect.position).
	var c: float = (a.x - rect.position.x) + (a.y - rect.position.y)
	var w: float = rect.size.x
	var h: float = rect.size.y
	var start: Vector2 = Vector2(minf(c, w), c - minf(c, w))
	var stop: Vector2 = Vector2(c - minf(c, h), minf(c, h))
	if start.y > h or stop.x > w:
		return PackedVector2Array()
	return PackedVector2Array([rect.position + start, rect.position + stop])


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	if chip == null:
		return
	ThemePalette.restyle_tree(chip)
	ThemePalette.style_panel(chip)
	_pips.custom_minimum_size = Vector2(54.0, 18.0) * ThemePalette.font_scale()
	_refresh_keys()
	_place_chip()
	set_process(is_showing() and not ThemePalette.reduced_motion())
	queue_redraw()
