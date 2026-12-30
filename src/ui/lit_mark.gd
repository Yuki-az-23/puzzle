extends Control
## LitMark: the lit look of a HUD button, "this one": a light.solus edge and
## a soft halo round the button (phone audit 2026-12-22, D2). The Hint button
## has it while a hint shows, and Restart or Rewind while the hint says that
## this try can't be won any more.
##
##     const LitMark := preload("res://src/ui/lit_mark.gd")
##     LitMark.of(restart_button).set_lit(true)
##
## It is a child of the button (of() makes it once), as large as the button
## and with its corners, and it draws over it, under whatever else stands on
## the button (the hint's pips): the button's own box, icon and states stay as
## they are, and the mouse goes through. It eases by itself
## (StageLight: up over 0.5 s, down over 0.8 s; step() for tests) and is there
## at once under reduced motion and in high contrast, where it has no halo:
## there the edge is as heavy as the focus ring's.

const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const NODE_NAME: String = "LitMark"
## The edge's width in px (high contrast: the focus ring's).
const EDGE_WIDTH: float = 2.0
## The halo's reach in px and its strength at full.
const HALO_WIDTH: float = 10.0
const HALO_ALPHA: float = 0.45

var lit: bool = false
## 0 dark .. 1 fully lit.
var level: float = 0.0


func _init() -> void:
	name = NODE_NAME
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	set_process(false)


## The lit mark of `button`, made on the first call.
static func of(button: Button) -> Control:
	var mark: Control = button.get_node_or_null(NODE_NAME) as Control
	if mark == null:
		mark = new()
		button.add_child(mark)
		button.move_child(mark, 0)
	return mark


func set_lit(on: bool) -> void:
	if lit == on:
		return
	lit = on
	step(0.0)
	set_process(visible and level != (1.0 if lit else 0.0))


func _process(delta: float) -> void:
	step(delta)
	if level == (1.0 if lit else 0.0):
		set_process(false)


## Moves the light by `delta` seconds towards lit or dark.
func step(delta: float) -> void:
	level = level_after(level, lit, delta, _still())
	visible = lit or level > 0.0
	queue_redraw()


## `value` (0..1) after `delta` seconds on its way to lit (`on`) or dark; at
## once when `still`. Pure.
static func level_after(value: float, on: bool, delta: float, still: bool) -> float:
	if still:
		return 1.0 if on else 0.0
	return StageLight.toward(value, on, delta)


static func _still() -> bool:
	return UiStyle.reduced_motion() or UiStyle.high_contrast()


func _draw() -> void:
	if level <= 0.0:
		return
	var box: GlassPillBox = GlassPillBox.new()
	var ink: Color = UiStyle.color(&"light.solus")
	box.fill = Color(0, 0, 0, 0)
	box.highlight = Color(0, 0, 0, 0)
	box.edge = Color(ink, level)
	box.edge_width = float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST) if UiStyle.high_contrast() else EDGE_WIDTH
	if not _still():
		box.halo = Color(ink, HALO_ALPHA * level)
		box.halo_width = HALO_WIDTH
	# The button's own corners.
	var button: Button = get_parent() as Button
	var pill: GlassPillBox = button.get_theme_stylebox(&"normal") as GlassPillBox if button != null else null
	box.max_radius = pill.max_radius if pill != null else -1.0
	var ring: Rect2 = ring_rect(size, UiStyle.high_contrast())
	if box.max_radius >= 0.0:
		box.max_radius += -ring.position.x
	draw_style_box(box, ring)


## Where the ring of a button of `button_size` is drawn: in high contrast it
## is wider and grows outward, off the word under the button's icon.
static func ring_rect(button_size: Vector2, high_contrast: bool) -> Rect2:
	var box: Rect2 = Rect2(Vector2.ZERO, button_size)
	return box.grow(float(UiStyle.BORDER_FOCUS_HIGH_CONTRAST) - EDGE_WIDTH) if high_contrast else box
