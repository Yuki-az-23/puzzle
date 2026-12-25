extends Control
## HintPips: the small pips on the Hint button while a hint shows, one for
## each press there is, lit for the ones done (phone audit 2026-12-22, D1:
## the hint's box left the board, so its button says how much more there is;
## (2, 0) on a board that wins already: two more presses for a better play).
## A child of the button, named "HintPips", drawn over it:
##
##     const HintPips := preload("res://src/ui/hint_pips.gd")
##     var pips: HintPips = HintPips.new()
##     hint_button.add_child(pips)
##     pips.set_pips(HintPlanner.pips(opened, tier))    # (3, 1): the first of three
##     pips.set_pips(Vector2i.ZERO)                     # no hint
##
## The pips are the HUD's capsule pips (StepProgress.draw_capsule_pip(): lit
## = filled in light.solus, not yet = a hollow socket, so never by colour
## alone). Where they stand (rects(), plate(), pure; they grow with the
## button):
##   the round button   on its lower edge, under the bulb, on a small dark
##                      plate that keeps the lit ring off them and reaches a
##                      little out of the button, less than the gap to the
##                      row below;
##   the low pill       (HudIcons: a small word under a smaller icon, drawn
##                      by a sibling named "IconWord") in the word's line.
##                      The word gives them its place while they show.
## In right to left the first pip is the right one. The mouse goes through
## to the button; screen readers hear the hint's own announcements.

const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const StepProgress := preload("res://src/ui/step_progress.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## The sibling that makes room (the word under the button's icon).
const WORD_NODE: StringName = &"IconWord"
## A pip and the gap between two, on a button whose short side is
## BUTTON_SIDE px; they grow with the button.
const PIP_SIZE: Vector2 = Vector2(8.0, 6.0)
const PIP_GAP: float = 3.0
const BUTTON_SIDE: float = 44.0
## How far the plate reaches past the pips: at each end, and over and under
## them.
const PLATE_PAD: Vector2 = Vector2(4.0, 3.0)
## The middle of the word's line in a low pill, as a share of its height.
const WORD_MIDDLE: float = 0.7

## The pips there are (x) and the ones lit (y); ZERO while no hint shows.
var pips: Vector2i = Vector2i.ZERO
## The pips hid the word: it comes back when they go.
var _took_word: bool = false


func _init() -> void:
	name = "HintPips"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


## The word may be made after the pips (a button that gets one on a wider
## window), also while they show; and it may come or go with the layout, which
## draws the button again.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PARENTED:
		get_parent().child_order_changed.connect(_make_room)
		(get_parent() as CanvasItem).draw.connect(queue_redraw)
	elif what == NOTIFICATION_UNPARENTED and get_parent() != null and get_parent().child_order_changed.is_connected(_make_room):
		get_parent().child_order_changed.disconnect(_make_room)
		(get_parent() as CanvasItem).draw.disconnect(queue_redraw)


## Shows `value` (HintPlanner.pips()); ZERO puts the pips away and gives the
## word its place back (only a word that the pips took it from).
func set_pips(value: Vector2i) -> void:
	pips = value
	visible = value.x > 0
	_make_room()
	queue_redraw()


## True when the button is a low pill, so the pips stand in its word's line:
## it has the word's node and a word to draw there.
func in_word_line() -> bool:
	return _word() != null and not HudIcons.word_of(get_parent() as Control).is_empty()


func _word() -> CanvasItem:
	return get_parent().get_node_or_null(NodePath(WORD_NODE)) as CanvasItem if get_parent() != null else null


func _make_room() -> void:
	var word: CanvasItem = _word()
	if word == null:
		return
	if visible and word.visible:
		word.visible = false
		_took_word = true
	elif not visible and _took_word:
		word.visible = true
		_took_word = false


## Where `count` pips stand on a button of `size`, left to right: on its
## lower edge, or (`in_word`) in the line of the word under its icon. Pure.
static func rects(size: Vector2, count: int, in_word: bool = false) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var unit: float = _unit(size)
	if count <= 0 or unit <= 0.0:
		return out
	var pip: Vector2 = (PIP_SIZE * unit).round()
	var gap: float = roundf(PIP_GAP * unit)
	var total: float = pip.x * float(count) + gap * float(count - 1)
	var top: float = size.y * WORD_MIDDLE - pip.y * 0.5 if in_word else size.y - pip.y
	var at: Vector2 = Vector2((size.x - total) * 0.5, top).round()
	for index: int in count:
		out.append(Rect2(at + Vector2(float(index) * (pip.x + gap), 0.0), pip))
	return out


## The dark plate behind `count` pips on a round button's lower edge. Pure.
static func plate(size: Vector2, count: int) -> Rect2:
	var places: Array[Rect2] = rects(size, count)
	if places.is_empty():
		return Rect2()
	var pad: Vector2 = (PLATE_PAD * _unit(size)).round()
	return places[0].merge(places[places.size() - 1]).grow_individual(pad.x, pad.y, pad.x, pad.y)


static func _unit(size: Vector2) -> float:
	return minf(size.x, size.y) / BUTTON_SIDE


func _draw() -> void:
	var in_word: bool = in_word_line()
	if not in_word and pips.x > 0:
		var ground: GlassPillBox = GlassPillBox.new()
		ground.fill = UiStyle.color(&"board.bg")
		ground.edge = Color(0, 0, 0, 0)
		ground.highlight = Color(0, 0, 0, 0)
		ground.draw(get_canvas_item(), plate(size, pips.x))
	var places: Array[Rect2] = rects(size, pips.x, in_word)
	for index: int in places.size():
		var nth: int = places.size() - 1 - index if is_layout_rtl() else index
		StepProgress.draw_capsule_pip(self, places[index], UiStyle.color(&"light.solus"), nth < pips.y)
