extends RefCounted
## The give-way driver of the sideways menus (spec 15.35, amended
## 2026-12-04, ONE FULL ROW): level select and Settings each own one. While
## the screen's `short` callable says the part that scrolls shows less than
## one full row, the next of `steps` is taken, ONE A FRAME (the containers
## sort between two frames, so a step is measured after it is laid out),
## and `apply` places the screen's parts for the steps taken. Each step is
## kept; the same steps always give the same screen.
##
##     _give = GiveWay.new(self, [&"gaps", &"one_line"], list_short, _apply_steps)
##     _give.restart()             # on entry, a font scale or contrast change
##     _give.resized(old, new)     # a resize within one form
##     if _give.has(&"one_line"): ...
##
## A resize within one form (a browser toolbar that shows or hides) keeps the
## steps already taken and only adds steps while the screen is short, so
## the player sees no frame in between, keeps the scroll and keeps the
## focus; it starts again from no step only when the view grew by more than
## REGROW_SHARE of its height or width (a real change of phone size), where
## a fresh fit may need fewer steps. `settled` (optional) is called once the
## fit has had SETTLE_FRAMES more measures with nothing short.
##
## A NEW PAGE WAITS FOR ITS LAYOUT. Containers sort when the engine flushes its
## queue: in a physics step, or in a frame after `process_frame`. A tap comes
## between two frames, so where no physics step follows it the next
## `process_frame` comes before the sort, and the rows of a page shown for the
## first time still stand 136 px wide and over 1000 px high; a step taken for
## them stayed (Settings had another head on each tab). measure_new_page() lets
## one `process_frame` pass; after it a flush has run for certain.
##
## fit_px() is the one routine the menus use to shrink a type until a text
## fits a line (and a height): from `px` down, never under MIN_TEXT_PX.

const UiStyle := preload("res://src/ui/ui_style.gd")

## Frames the fit is measured again once nothing more is short (wrapped
## text settles a frame late).
const SETTLE_FRAMES: int = 2
## A resize that grows the view by more than this share of its height (or
## width) starts again from no step; a smaller one keeps the steps.
const REGROW_SHARE: float = 0.15

var steps: Array[StringName] = []
## How many of `steps` are taken.
var taken: int = 0

var _owner: Node = null
var _short: Callable
var _apply: Callable
var _settled: Callable
var _checks: int = 0
## A NEW PAGE WAITS FOR ITS LAYOUT: the next `process_frame` measures nothing.
var _unsorted: bool = false


func _init(owner: Node, step_list: Array[StringName], short: Callable, apply: Callable, settled: Callable = Callable()) -> void:
	_owner = owner
	steps = step_list
	_short = short
	_apply = apply
	_settled = settled


## Whether `step` is taken.
func has(step: StringName) -> bool:
	var index: int = steps.find(step)
	return index >= 0 and taken > index


## The steps taken, in order.
func taken_steps() -> Array[StringName]:
	return steps.slice(0, taken)


## From no step again: the steps are taken anew, one a frame, while short.
func restart() -> void:
	taken = 0
	_apply.call()
	measure()


## A resize within one form from `old` to `now` (view sizes): see the header.
func resized(old: Vector2, now: Vector2) -> void:
	if old.x < 1.0 or old.y < 1.0 \
			or now.y > old.y * (1.0 + REGROW_SHARE) or now.x > old.x * (1.0 + REGROW_SHARE):
		restart()
		return
	_apply.call()
	measure()


## Measures again over the next frames (another tab, a status line that
## says something): takes more steps while short, never fewer.
func measure() -> void:
	_checks = maxi(_checks, SETTLE_FRAMES)
	_queue()


## measure() for a page that has just been shown and is not laid out yet.
func measure_new_page() -> void:
	_unsorted = true
	measure()


func _queue() -> void:
	if _owner != null and is_instance_valid(_owner) and _owner.is_inside_tree() \
			and not _owner.get_tree().process_frame.is_connected(_fit):
		_owner.get_tree().process_frame.connect(_fit, CONNECT_ONE_SHOT)


func _fit() -> void:
	if _owner == null or not is_instance_valid(_owner) or not _owner.is_inside_tree():
		return
	if _unsorted:
		_unsorted = false
		_queue()
		return
	if taken < steps.size() and bool(_short.call()):
		taken += 1
		_apply.call()
		_checks = SETTLE_FRAMES
		_queue()
		return
	if _checks > 0:
		_checks -= 1
		_queue()
		return
	if _settled.is_valid():
		_settled.call()


## The largest type from `px` down to MIN_TEXT_PX at which `text` in `face`
## is one line of at most `width` px (plus `pad_x`) and, when `height` is
## given, at most `height` px high (plus `pad_y`). MIN_TEXT_PX when nothing
## larger fits.
static func fit_px(face: Font, text: String, px: int, width: float, height: float = INF,
		pad_x: float = 0.0, pad_y: float = 0.0) -> int:
	if face == null:
		return px
	var fitted: int = px
	while fitted > UiStyle.MIN_TEXT_PX and (ceilf(face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fitted).x) + 1.0 + pad_x > width
			or face.get_height(fitted) + pad_y > height):
		fitted -= 1
	return maxi(fitted, UiStyle.MIN_TEXT_PX) if px >= UiStyle.MIN_TEXT_PX else px
