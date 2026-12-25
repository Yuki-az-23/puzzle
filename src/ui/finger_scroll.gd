extends RefCounted
## A finger scrolls a page from anywhere on it (level select, Settings).
##
##     const FingerScroll := preload("res://src/ui/finger_scroll.gd")
##     FingerScroll.open(_scroll)         # once, when its content is built
##     FingerScroll.open(_scroll, self)   # parts outside it that may move in
##
## A ScrollContainer moves with a finger only when the press reaches it.
## Buttons and panels keep a press to themselves (MOUSE_FILTER_STOP), so on
## a page full of cards or rows a swipe moved nothing: only the thin gaps
## between them and the scroll bar did. open() changes these things, none of
## them for a key or a screen reader:
##
##   - every control that stops the pointer passes it on (MOUSE_FILTER_PASS).
##     A tap still presses it, and the engine takes the press back when the
##     page starts to move (NOTIFICATION_SCROLL_BEGIN), so a swipe opens no
##     level and turns no switch;
##   - the page starts to move after SLOP px: a tap of a finger that trembles
##     stays a tap. A page that shows whole never starts (can_move(), asked at
##     every press): the engine takes the press back also when there is nothing
##     to scroll, and a finger that wandered by 9 px pressed nothing;
##   - an OptionButton opens its list when the finger leaves it, not when it
##     lands (touch screens only: a mouse keeps press, slide and let go), and
##     the lines of a list that a finger has opened take no tap for
##     ListTouch.WAIT_SEC: the second tap of a double tap chose the line that
##     had come under it (the list is a window of its own, which TapGuard
##     never sees);
##   - a slider takes a finger that moves along it, the page one that moves
##     across it, and until then nothing changes (SliderTouch): the text size
##     does not jump because a swipe began on its slider;
##   - a press moves the focus to the control under it, and a page that follows
##     the focus then jumped to show the whole of a card or row that is cut off
##     at its edge: the page stays where it is under a press (PressStill). It
##     follows the focus of a key or a screen reader as before;
##   - a touch that stops a page which glides on after a swipe only stops it,
##     as in every list on a phone: it presses nothing (watch(), gliding()),
##     also when the glide has ended less than STILL_SEC before: nobody can
##     have chosen what came to rest under the finger in that time.
##
## A page whose parts read the press themselves (the result screen's cards)
## calls watch() alone and asks gliding() when a press comes, and tap_reach()
## when it lifts.
##
## Two things about every finger, for Main, which sees each event first (an
## OwnWay of its own, feed()):
##   - a movement is as long as the finger's own way. The web engine measures
##     it from the finger's place in the browser's list of fingers, so with a
##     second finger down a page jumped by the distance between the two;
##   - a touch the system takes away (a call, the swipe that leaves the
##     browser) is no tap. The browser reports it as "touchcancel" and the
##     engine reads that as a lift: it sent the wave when a finger came up
##     over Pulse from the screen's lower edge. The page's head script
##     (export_presets.cfg) moves such a touch far off the screen before it
##     lifts it (taken()): no button is pressed, no page or slider follows.
##
## Call it again after adding controls. Tests: tests/unit/test_finger_scroll.gd
## and the swipes of tests/ui/test_menus_smoke.gd (level select),
## tests/ui/test_settings_tabs_smoke.gd and tests/ui/test_result_tabs_smoke.gd
## (each -- --finger).

const Self := preload("res://src/ui/finger_scroll.gd")

## How far a finger moves before a tap is a swipe, px.
const SLOP: int = 8

## How far a finger may wander on something that is no button and still tap it,
## where nothing scrolls: as far as on a button of the usual size.
const TAP_REACH: float = 22.0
## A page with this deadzone never takes a press back.
const NEVER: int = 1 << 20
## Farther than this off the window no finger can be: the touch was taken away.
const FAR: float = 20000.0
## A touch sooner than this after a page's glide presses nothing.
const STILL_SEC: float = 0.15
## Where a slider keeps its SliderTouch, a page its Glide, an option its
## ListTouch.
const META_TOUCH: StringName = &"finger_scroll_touch"
const META_GLIDE: StringName = &"finger_scroll_glide"
const META_LIST: StringName = &"finger_scroll_list"


## Lets a finger scroll `scroll` from every control inside `within` (default:
## `scroll` itself). See the header.
static func open(scroll: ScrollContainer, within: Node = null) -> void:
	if scroll == null:
		return
	scroll.scroll_deadzone = SLOP
	watch(scroll)
	_let_through(scroll if within == null else within, scroll)


## A touch that stops `scroll` while it glides presses none of its buttons, a
## press does not move it to the control that gets the focus, and it starts to
## move only when it has something to scroll.
static func watch(scroll: ScrollContainer) -> void:
	if not scroll.has_meta(META_GLIDE):
		scroll.set_meta(META_GLIDE, Glide.new(scroll))
		var still: PressStill = PressStill.new()
		still.name = "PressStill"
		scroll.add_child(still, false, Node.INTERNAL_MODE_BACK)


## True while a watched page is on its way after a swipe, and for STILL_SEC
## after.
static func gliding(scroll: ScrollContainer) -> bool:
	return Glide.of(scroll)


## True while `scroll` has something to scroll.
static func can_move(scroll: ScrollContainer) -> bool:
	var up: VScrollBar = scroll.get_v_scroll_bar()
	var across: HScrollBar = scroll.get_h_scroll_bar()
	return (scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and up.max_value - up.page > 0.5) \
		or (scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and across.max_value - across.page > 0.5)


## How far from its press a finger may lift on a part of `scroll` that is no
## button and still tap it: the swipe's slop where the page can move, else
## TAP_REACH.
static func tap_reach(scroll: ScrollContainer) -> float:
	return float(SLOP) if scroll != null and can_move(scroll) else TAP_REACH


## True for the place of a touch that the system has taken away (see the
## header).
static func taken(at: Vector2) -> bool:
	return absf(at.x) > FAR or absf(at.y) > FAR


static func _let_through(node: Node, scroll: ScrollContainer) -> void:
	for child: Node in node.get_children():
		if child is Slider:
			if not child.has_meta(META_TOUCH):
				child.set_meta(META_TOUCH, SliderTouch.new(child as Slider, scroll))
			continue
		if child is Control and child != scroll and (child as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		if child is OptionButton:
			if DisplayServer.is_touchscreen_available():
				(child as OptionButton).action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
			if not child.has_meta(META_LIST):
				child.set_meta(META_LIST, ListTouch.new(child as OptionButton))
		_let_through(child, scroll)


## Sees a press before the page and the control under it do. It keeps the page
## from following the focus while the press is on its way, and lets it take the
## press back for a swipe only when there is something to scroll.
class PressStill:
	extends Node


	func _input(event: InputEvent) -> void:
		var press: InputEventMouseButton = event as InputEventMouseButton
		if press == null or not press.pressed or press.button_index != MOUSE_BUTTON_LEFT:
			return
		var page: ScrollContainer = get_parent() as ScrollContainer
		page.scroll_deadzone = SLOP if Self.can_move(page) else NEVER
		if page.follow_focus:
			page.follow_focus = false
			page.set_deferred(&"follow_focus", true)


## The way of the one finger the game follows (see the header): `relative` of
## the mouse movement the engine makes from it becomes the way from where it
## was last, and no way at all once the touch has been taken away.
class OwnWay:
	extends RefCounted

	var _at: Vector2 = Vector2.INF


	func feed(event: InputEvent) -> void:
		var mouse: InputEventMouse = event as InputEventMouse
		if mouse == null or mouse.device != InputEvent.DEVICE_ID_EMULATION:
			return
		var motion: InputEventMouseMotion = mouse as InputEventMouseMotion
		if motion != null and _at != Vector2.INF:
			motion.relative = Vector2.ZERO if Self.taken(motion.position) else motion.position - _at
		_at = mouse.position


## The list of one option (see the header): opened by a finger, its lines take
## no tap for WAIT_SEC. They look as ever meanwhile (no line of these lists is
## ever switched off for another reason). The time is real time and counts from
## the first frame that shows the list, as TapGuard's does: a phone may take a
## tenth of a second and more to build it, and the taps made meanwhile arrive
## after it. It is longer than TapGuard.TWICE_SEC because a line is chosen when
## the finger lifts.
class ListTouch:
	extends RefCounted

	const WAIT_SEC: float = 0.5
	## The frame that builds the list and the one that draws it.
	const SETTLE_FRAMES: int = 2

	var _option: OptionButton = null
	var _by_finger: bool = false
	## Frames since the list opened, -1 while nothing is waited for.
	var _frames: int = -1
	var _since: int = 0


	func _init(option: OptionButton) -> void:
		_option = option
		option.gui_input.connect(_on_input)
		option.get_popup().about_to_popup.connect(_on_open)


	func _on_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			_by_finger = (event as InputEventMouseButton).device == InputEvent.DEVICE_ID_EMULATION
		elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
			_by_finger = false


	func _on_open() -> void:
		var by_finger: bool = _by_finger
		_by_finger = false
		if not by_finger or not _option.is_inside_tree():
			return
		var list: PopupMenu = _option.get_popup()
		list.add_theme_color_override(&"font_disabled_color", list.get_theme_color(&"font_color"))
		_switch(false)
		if _frames < 0:
			_option.get_tree().process_frame.connect(_on_frame)
		_frames = 0


	func _on_frame() -> void:
		_frames += 1
		if _frames <= SETTLE_FRAMES:
			_since = Time.get_ticks_msec()
			return
		if Time.get_ticks_msec() - _since < roundi(WAIT_SEC * 1000.0) and is_instance_valid(_option):
			return
		_frames = -1
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_on_frame)
		_switch(true)


	func _switch(on: bool) -> void:
		if not is_instance_valid(_option):
			return
		var list: PopupMenu = _option.get_popup()
		for i: int in list.item_count:
			list.set_item_disabled(i, not on)


## Knows whether a page is on its way. A press reaches a button first and the
## page after it: while the page glides the press is taken back
## (NOTIFICATION_SCROLL_BEGIN, what the engine sends when a drag begins), and
## for STILL_SEC after the glide has ended by itself.
class Glide:
	extends RefCounted

	var _scroll: ScrollContainer = null
	var _moving: bool = false
	var _ended_at: int = -1000000


	func _init(scroll: ScrollContainer) -> void:
		_scroll = scroll
		scroll.scroll_started.connect(_on_started)
		scroll.scroll_ended.connect(_on_ended)
		scroll.gui_input.connect(_on_input)
		for bar: ScrollBar in [scroll.get_v_scroll_bar(), scroll.get_h_scroll_bar()]:
			bar.gui_input.connect(_on_bar_input.bind(bar))


	static func of(scroll: ScrollContainer) -> bool:
		return scroll != null and scroll.has_meta(META_GLIDE) and (scroll.get_meta(META_GLIDE) as Glide).on()


	func on() -> bool:
		return _moving or Time.get_ticks_msec() - _ended_at < roundi(STILL_SEC * 1000.0)


	func _on_started() -> void:
		_moving = true


	func _on_ended() -> void:
		_moving = false
		_ended_at = Time.get_ticks_msec()


	func _on_input(event: InputEvent) -> void:
		var press: InputEventMouseButton = event as InputEventMouseButton
		if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT and on():
			_scroll.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)


	## The engine's scroll bar goes where the finger is, so a touch that was
	## taken away would throw the page to its start.
	func _on_bar_input(event: InputEvent, bar: ScrollBar) -> void:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if motion != null and Self.taken(motion.global_position):
			bar.accept_event()


## One slider under a finger. The engine's Slider takes the value of the
## place that is touched at once; here a touch waits until it is a tap (the
## value of that place), a move along the slider (the value follows, with
## drag_started and drag_ended as the engine emits them) or a swipe across
## it (the page moves, the value stays). The value is read off the place the
## slider had when it was touched: the text size slider moves its own row
## while it is dragged. Only the mouse events made from a touch are taken
## (DEVICE_ID_EMULATION).
class SliderTouch:
	extends RefCounted

	var _slider: Slider = null
	var _scroll: ScrollContainer = null
	## &"" no finger, &"wait", &"slide" or &"scroll".
	var _mode: StringName = &""
	## The touch stopped a gliding page: lifted where it is, it sets nothing.
	var _stopped: bool = false
	var _from: Vector2 = Vector2.ZERO
	var _rect_from: Rect2 = Rect2()
	var _scroll_from: int = 0
	var _value_from: float = 0.0


	## What a finger that has moved by `moved` does on a horizontal slider: &""
	## (nothing yet), &"slide" or &"scroll".
	static func way(moved: Vector2) -> StringName:
		if maxf(absf(moved.x), absf(moved.y)) < float(SLOP):
			return &""
		return &"slide" if absf(moved.x) >= absf(moved.y) else &"scroll"


	## The ratio (0-1) of a horizontal slider `width` px wide with the finger at
	## `x`, its grabber `grabber` px wide, as the engine's Slider counts it.
	static func ratio_at(x: float, width: float, grabber: float, rtl: bool) -> float:
		var room: float = width - grabber
		var ratio: float = clampf((x - grabber * 0.5) / room, 0.0, 1.0) if room > 0.0 else 0.0
		return 1.0 - ratio if rtl else ratio


	func _init(slider: Slider, scroll: ScrollContainer) -> void:
		_slider = slider
		_scroll = scroll
		slider.gui_input.connect(_on_input)


	func _on_input(event: InputEvent) -> void:
		if event.device != InputEvent.DEVICE_ID_EMULATION or not _slider.editable:
			return
		var press: InputEventMouseButton = event as InputEventMouseButton
		if press != null and press.button_index == MOUSE_BUTTON_LEFT:
			_slider.accept_event()
			if press.pressed:
				_mode = &"wait"
				_stopped = Glide.of(_scroll)
				if _stopped:
					# The page never sees this press: setting its place ends its glide.
					_scroll.scroll_vertical = _scroll.scroll_vertical
				_from = press.global_position
				_rect_from = _slider.get_global_rect()
				_scroll_from = _scroll.scroll_vertical
				_value_from = _slider.value
			else:
				if _mode == &"wait" and (_stopped or Self.taken(press.global_position)):
					_mode = &""
				if _mode == &"wait":
					_slider.drag_started.emit()
					_follow(press.global_position.x)
				if _mode == &"wait" or _mode == &"slide":
					_slider.drag_ended.emit(not is_equal_approx(_slider.value, _value_from))
				_mode = &""
			return
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if motion == null or _mode == &"":
			return
		_slider.accept_event()
		if Self.taken(motion.global_position):
			return
		var moved: Vector2 = motion.global_position - _from
		if _mode == &"wait":
			var next: StringName = way(moved)
			if next == &"":
				return
			_mode = next
			if _mode == &"slide":
				_slider.drag_started.emit()
		if _mode == &"slide":
			_follow(motion.global_position.x)
		else:
			_scroll.scroll_vertical = _scroll_from - roundi(moved.y)


	func _follow(global_x: float) -> void:
		var grabber: Texture2D = _slider.get_theme_icon(&"grabber")
		_slider.ratio = ratio_at(global_x - _rect_from.position.x, _rect_from.size.x, float(grabber.get_width()) if grabber != null else 0.0, _slider.is_layout_rtl())
