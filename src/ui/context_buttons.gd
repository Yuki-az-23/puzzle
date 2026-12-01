extends Control
## ContextButtons: Turn and Remove beside the operator they act on (spec 15.34
## draft, design docs/superpowers/specs/2026-11-30-first-run-clean-board-design.md
## B.3, "Context buttons"). Two round 44 px icon buttons (HudIcons `rotate`
## and `remove`, UiStyle.BUTTON_ICON), "RotateButton" and "RemoveButton", the
## ids HudReveal shows them by (Rotate from level 2, Remove from level 5).
## The HUD owns one (Hud.context_buttons), names them, writes their tooltips
## and descriptions with their keys (Hud.refresh_key_hints()) and sets each
## button's `visible` from the reveal; this control is shown only while the
## board has a target (GameBoard.context_target(): a selected operator, or the
## keyboard cursor resting on one while planning) and at least one button is
## revealed.
##
##     const ContextButtons := preload("res://src/ui/context_buttons.gd")
##     buttons.place(op_rect, board_rect, view_rect, blocked)   # HUD coordinates
##     buttons.hide_buttons()
##
## PLACE (pure, static; side_for() and rect_for(), ruling F4)
##   side_for(op, board, view, blocked, size, rtl) picks &"trailing" (right
##   of the operator, left in right to left), else &"leading", else &"above":
##   a side is free when its rect lies inside `board` and `view` and touches
##   neither the operator nor any `blocked` rect (the other operators).
##   rect_for(side, op, size, rtl, view) gives that rect: beside the operator
##   GAP away and centred on its row, or above it GAP away and centred on its
##   column. Given a `view`, the rect is clamped inside it; an "above" that the
##   clamp would push onto the operator (an operator at the view's top edge)
##   goes below it instead, clamped too. So the chosen rect never covers the
##   operator, stays inside the view, and touches no other operator unless no
##   side is free and an operator sits above too.
## ORDER  Turn, then Remove, always left to right (layout_direction LTR) in
##   every language; Tab order and arrow keys run the same way. The board
##   links them into the Tab chain: cell -> Turn -> Remove -> the next control
##   (GameBoard._link_context_tab()).
## The control itself takes no pointer input (MOUSE_FILTER_IGNORE); its
## buttons do. Its own size is the pair's size (pair_size()).

const HudIcons := preload("res://src/ui/hud_icons.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const I18n := preload("res://src/systems/i18n.gd")

const SIDE_TRAILING: StringName = &"trailing"
const SIDE_LEADING: StringName = &"leading"
const SIDE_ABOVE: StringName = &"above"
## Space between the operator's cell and the buttons.
const GAP: float = 4.0
## Space between Turn and Remove (the HUD's row gap).
const BUTTON_GAP: float = 8.0

var rotate_button: Button = null
var remove_button: Button = null
## The side the last place() chose ("" while hidden).
var side: StringName = &""
## The last place() arguments, for refit() after a reveal or a theme change.
var _last: Array = []


func _init() -> void:
	name = "ContextButtons"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	visible = false
	rotate_button = _make_button("RotateButton", &"rotate")
	remove_button = _make_button("RemoveButton", &"remove")
	rotate_button.focus_neighbor_right = NodePath("../RemoveButton")
	remove_button.focus_neighbor_left = NodePath("../RotateButton")


func _make_button(node_name: String, icon: StringName) -> Button:
	var button: Button = Keycap.KeyButton.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_ALL
	HudIcons.attach(button, icon)
	add_child(button)
	return button


# ----------------------------------------------------------------------------
# Pure placement rules
# ----------------------------------------------------------------------------

## The side the buttons take beside `op` (see PLACE in the header): trailing,
## else leading, else above.
static func side_for(op: Rect2, board: Rect2, view: Rect2, blocked: Array[Rect2], size_wanted: Vector2, rtl: bool = false) -> StringName:
	for candidate: StringName in [SIDE_TRAILING, SIDE_LEADING]:
		var rect: Rect2 = rect_for(candidate, op, size_wanted, rtl)
		if _free(rect, op, board, view, blocked):
			return candidate
	return SIDE_ABOVE


## The buttons' rect on `chosen` side of `op` (see PLACE): clamped inside
## `view` when it has an area.
static func rect_for(chosen: StringName, op: Rect2, size_wanted: Vector2, rtl: bool = false, view: Rect2 = Rect2()) -> Rect2:
	var center: Vector2 = op.get_center()
	var right: Rect2 = Rect2(Vector2(op.end.x + GAP, center.y - size_wanted.y * 0.5), size_wanted)
	var left: Rect2 = Rect2(Vector2(op.position.x - GAP - size_wanted.x, center.y - size_wanted.y * 0.5), size_wanted)
	var rect: Rect2
	match chosen:
		SIDE_TRAILING:
			rect = left if rtl else right
		SIDE_LEADING:
			rect = right if rtl else left
		_:
			rect = Rect2(Vector2(center.x - size_wanted.x * 0.5, op.position.y - GAP - size_wanted.y), size_wanted)
	if not view.has_area():
		return rect
	var clamped: Rect2 = _clamped(rect, view)
	if chosen == SIDE_ABOVE and clamped.intersects(op):
		var below: Rect2 = Rect2(Vector2(rect.position.x, op.end.y + GAP), size_wanted)
		clamped = _clamped(below, view)
	return clamped


static func _free(rect: Rect2, op: Rect2, board: Rect2, view: Rect2, blocked: Array[Rect2]) -> bool:
	if not board.grow(0.5).encloses(rect) or not view.grow(0.5).encloses(rect) or rect.intersects(op):
		return false
	for other: Rect2 in blocked:
		if rect.intersects(other):
			return false
	return true


static func _clamped(rect: Rect2, view: Rect2) -> Rect2:
	var at: Vector2 = rect.position
	at.x = clampf(at.x, view.position.x, maxf(view.position.x, view.end.x - rect.size.x))
	at.y = clampf(at.y, view.position.y, maxf(view.position.y, view.end.y - rect.size.y))
	return Rect2(at, rect.size)


# ----------------------------------------------------------------------------
# Showing
# ----------------------------------------------------------------------------

## The revealed buttons, Turn first.
func shown_buttons() -> Array[Button]:
	var result: Array[Button] = []
	for button: Button in [rotate_button, remove_button]:
		if button.visible:
			result.append(button)
	return result


## True while at least one button is revealed (there is something to show).
func has_shown_button() -> bool:
	return not shown_buttons().is_empty()


## The size of the revealed buttons side by side, BUTTON_GAP apart, each at
## least 44 x 44 (UiStyle.icon_button_side()).
func pair_size() -> Vector2:
	var total: Vector2 = Vector2.ZERO
	for button: Button in shown_buttons():
		var one: Vector2 = _button_size(button)
		total.x += one.x + (BUTTON_GAP if total.x > 0.0 else 0.0)
		total.y = maxf(total.y, one.y)
	return total


func _button_size(button: Button) -> Vector2:
	var side_px: float = UiStyle.icon_button_side()
	return button.get_combined_minimum_size().max(Vector2(side_px, side_px)).ceil()


## Shows the buttons beside `op` (all rects in this control's parent's
## coordinates): `board` is the board's area, `view` the screen, `blocked`
## the other operators' cells. Hides them when no button is revealed.
func place(op: Rect2, board: Rect2, view: Rect2, blocked: Array[Rect2]) -> void:
	_last = [op, board, view, blocked]
	var wanted: Vector2 = pair_size()
	if wanted.x <= 0.0:
		hide_buttons(false)
		return
	var rtl: bool = I18n.is_rtl()
	side = side_for(op, board, view, blocked, wanted, rtl)
	var rect: Rect2 = rect_for(side, op, wanted, rtl, view)
	size = rect.size
	position = rect.position.round()
	var x: float = 0.0
	for button: Button in shown_buttons():
		var one: Vector2 = _button_size(button)
		button.size = one
		button.position = Vector2(x, floorf((rect.size.y - one.y) * 0.5))
		x += one.x + BUTTON_GAP
	visible = true


## Places the buttons again with the last place() arguments (a reveal or a
## theme changed their size); nothing while hidden.
func refit() -> void:
	if not visible or _last.size() != 4:
		return
	var blocked: Array[Rect2] = []
	blocked.assign(_last[3])
	place(_last[0] as Rect2, _last[1] as Rect2, _last[2] as Rect2, blocked)


## Hides the buttons. `forget`: the last placement is dropped too.
func hide_buttons(forget: bool = true) -> void:
	visible = false
	side = &""
	if forget:
		_last = []


## True while one of the buttons has the keyboard focus.
func has_focus_inside() -> bool:
	return rotate_button.has_focus() or remove_button.has_focus()
