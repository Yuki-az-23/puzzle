extends Control
## ContextButtons: Turn and Remove beside the operator they act on (spec 15.34
## draft, design docs/superpowers/specs/2026-11-30-first-run-clean-board-design.md
## B.3, "Context buttons"). Two round 44 px icon buttons (HudIcons `rotate`
## and `remove`, UiStyle.BUTTON_ICON), "RotateButton" and "RemoveButton", the
## ids HudReveal shows them by (Rotate from level 14, Remove from level 29).
## The HUD owns one (Hud.context_buttons), names them, writes their tooltips
## and descriptions with their keys (Hud.refresh_key_hints()) and sets each
## button's `visible` from the reveal; this control is shown only while the
## board has a target (GameBoard.context_target(): a selected operator, or the
## keyboard cursor resting on one while planning) and at least one button is
## revealed.
##
##     const ContextButtons := preload("res://src/ui/context_buttons.gd")
##     buttons.place(op_rect, board_rect, view_rect, blocked, pieces, keep_off)   # HUD coordinates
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
##   KEEP OFF THE HUD (2026-12-12). With `keep_off` (the HUD gives the rects
##   of its own parts: the help sentence, the header lines, the gauge, the
##   buttons and the tray) the chosen rect never touches one of them: before
##   this, a pair with no side free on the board went "above" clamped into
##   the whole view, which on an upright phone put Turn and Remove over the
##   help sentence (level 35, an operator on the top row). When the side the
##   rules above choose touches a kept-off rect, rescue_rect() takes the
##   first side (trailing, leading, above, below) that, clamped into the
##   view, is clear of the operator, the other operators and the kept-off
##   rects; else the side, clamped into the board, that covers least of the
##   other operators and then of the pieces (never the operator itself, and
##   inside the board, so never a part of the HUD).
##   PIECES (owner 2026-12-03). With `pieces` (the board gives the Emitter,
##   Observer and Barrier cells) a side must be clear of them too, and the
##   order is trailing, leading, above, &"below" (under the operator, GAP
##   away, centred on its column; clamped like "above", and above instead
##   when the clamp would push it onto the operator). When no side is clear
##   of the pieces they give way: trailing or leading clear of the other
##   operators, else above, as without pieces.
## THE GROUND  The buttons are glass pills, and the board's dotted stream
##   runs under them; so each shown button stands on an opaque plate in the
##   board's ground colour (token board.bg), drawn by this control under its
##   buttons. The stream is never seen through a button.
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
const SIDE_BELOW: StringName = &"below"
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
## With `pieces` (the Emitter, Observer and Barrier cells): a side must be
## clear of them too, and above and below are tried as well; only when no
## side is clear of the pieces do they give way (an operator never does).
static func side_for(op: Rect2, board: Rect2, view: Rect2, blocked: Array[Rect2], size_wanted: Vector2, rtl: bool = false, pieces: Array[Rect2] = []) -> StringName:
	var all: Array[Rect2] = blocked.duplicate()
	all.append_array(pieces)
	for candidate: StringName in [SIDE_TRAILING, SIDE_LEADING]:
		if _free(rect_for(candidate, op, size_wanted, rtl), op, board, view, all):
			return candidate
	if pieces.is_empty():
		return SIDE_ABOVE
	for candidate: StringName in [SIDE_ABOVE, SIDE_BELOW]:
		if _free(rect_for(candidate, op, size_wanted, rtl), op, board, view, all):
			return candidate
	for candidate: StringName in [SIDE_TRAILING, SIDE_LEADING]:
		if _free(rect_for(candidate, op, size_wanted, rtl), op, board, view, blocked):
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
		SIDE_BELOW:
			rect = Rect2(Vector2(center.x - size_wanted.x * 0.5, op.end.y + GAP), size_wanted)
		_:
			rect = Rect2(Vector2(center.x - size_wanted.x * 0.5, op.position.y - GAP - size_wanted.y), size_wanted)
	if not view.has_area():
		return rect
	var clamped: Rect2 = _clamped(rect, view)
	if chosen == SIDE_ABOVE and clamped.intersects(op):
		var below: Rect2 = Rect2(Vector2(rect.position.x, op.end.y + GAP), size_wanted)
		clamped = _clamped(below, view)
	elif chosen == SIDE_BELOW and clamped.intersects(op):
		var above: Rect2 = Rect2(Vector2(rect.position.x, op.position.y - GAP - size_wanted.y), size_wanted)
		clamped = _clamped(above, view)
	return clamped


## KEEP OFF THE HUD (header): the rect for the pair when the chosen side's
## rect (`chosen_rect`) touches a rect of `keep_off`; `chosen_rect` itself
## when it touches none.
static func rescue_rect(chosen_rect: Rect2, op: Rect2, board: Rect2, view: Rect2, blocked: Array[Rect2], size_wanted: Vector2, rtl: bool = false, pieces: Array[Rect2] = [], keep_off: Array[Rect2] = []) -> Rect2:
	if not _touches(chosen_rect, keep_off):
		return chosen_rect
	var sides: Array[StringName] = [SIDE_TRAILING, SIDE_LEADING, SIDE_ABOVE, SIDE_BELOW]
	for candidate: StringName in sides:
		var rect: Rect2 = rect_for(candidate, op, size_wanted, rtl, view)
		if not rect.intersects(op) and not _touches(rect, blocked) and not _touches(rect, keep_off):
			return rect
	var inside: Rect2 = board.intersection(view) if view.has_area() else board
	var best: Rect2 = Rect2()
	var best_cost: float = INF
	for candidate: StringName in sides:
		var rect: Rect2 = rect_for(candidate, op, size_wanted, rtl, inside)
		if rect.intersects(op):
			continue
		var cost: float = _cover(rect, blocked) * 1000.0 + _cover(rect, pieces)
		if cost < best_cost:
			best_cost = cost
			best = rect
	if best_cost < INF:
		return best
	return chosen_rect


static func _touches(rect: Rect2, others: Array[Rect2]) -> bool:
	for other: Rect2 in others:
		if rect.intersects(other):
			return true
	return false


## The area of `rect` that `others` cover (overlaps counted once each).
static func _cover(rect: Rect2, others: Array[Rect2]) -> float:
	var total: float = 0.0
	for other: Rect2 in others:
		total += rect.intersection(other).get_area()
	return total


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
## the other operators' cells, `pieces` the Emitter, Observer and Barrier
## cells, `keep_off` the HUD's own parts (KEEP OFF THE HUD). Hides them when
## no button is revealed.
func place(op: Rect2, board: Rect2, view: Rect2, blocked: Array[Rect2], pieces: Array[Rect2] = [], keep_off: Array[Rect2] = []) -> void:
	_last = [op, board, view, blocked, pieces, keep_off]
	var wanted: Vector2 = pair_size()
	if wanted.x <= 0.0:
		hide_buttons(false)
		return
	var rtl: bool = I18n.is_rtl()
	side = side_for(op, board, view, blocked, wanted, rtl, pieces)
	var rect: Rect2 = rescue_rect(rect_for(side, op, wanted, rtl, view), op, board, view, blocked, wanted, rtl, pieces, keep_off)
	size = rect.size
	position = rect.position.round()
	var x: float = 0.0
	for button: Button in shown_buttons():
		var one: Vector2 = _button_size(button)
		button.size = one
		button.position = Vector2(x, floorf((rect.size.y - one.y) * 0.5))
		x += one.x + BUTTON_GAP
	visible = true
	queue_redraw()


## Places the buttons again with the last place() arguments (a reveal or a
## theme changed their size); nothing while hidden.
func refit() -> void:
	if not visible or _last.size() != 6:
		return
	var blocked: Array[Rect2] = []
	blocked.assign(_last[3])
	var pieces: Array[Rect2] = []
	pieces.assign(_last[4])
	var keep_off: Array[Rect2] = []
	keep_off.assign(_last[5])
	place(_last[0] as Rect2, _last[1] as Rect2, _last[2] as Rect2, blocked, pieces, keep_off)


## Hides the buttons. `forget`: the last placement is dropped too.
func hide_buttons(forget: bool = true) -> void:
	visible = false
	side = &""
	if forget:
		_last = []


## THE GROUND: an opaque plate in the board's ground colour under each
## shown button, in the button's own shape (a glass pill lets what is under
## it show through, and the buttons stand on the board).
func _draw() -> void:
	var ground: Color = UiStyle.color(&"board.bg")
	ground.a = 1.0
	for button: Button in shown_buttons():
		var rect: Rect2 = Rect2(button.position, button.size)
		var radius: float = minf(rect.size.x, rect.size.y) * 0.5
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = ground
		style.set_corner_radius_all(int(ceilf(radius)))
		style.anti_aliasing = true
		draw_style_box(style, rect)


## True while one of the buttons has the keyboard focus.
func has_focus_inside() -> bool:
	return rotate_button.has_focus() or remove_button.has_focus()
