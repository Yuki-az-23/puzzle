extends "res://tests/test_base.gd"
## A finger that scrolls a page from anywhere on it (src/ui/finger_scroll.gd):
## when a move is a swipe and which way it goes, the value a slider takes
## under a finger, and what open() changes in a page. The swipes on the real
## screens are in tests/ui/test_menus_smoke.gd and test_settings_tabs_smoke.gd.

const FingerScroll := preload("res://src/ui/finger_scroll.gd")


func test_a_trembling_tap_is_no_swipe() -> void:
	var slop: float = float(FingerScroll.SLOP)
	assert_eq(FingerScroll.SliderTouch.way(Vector2.ZERO), &"", "no move")
	assert_eq(FingerScroll.SliderTouch.way(Vector2(slop - 1.0, 1.0 - slop)), &"", "a move under the slop both ways")
	assert_true(slop >= 6.0 and slop <= 12.0, "the slop is a finger's tremble, not a distance (%d px)" % FingerScroll.SLOP)


func test_a_move_goes_the_way_it_is_longest() -> void:
	assert_eq(FingerScroll.SliderTouch.way(Vector2(20.0, 5.0)), &"slide", "right")
	assert_eq(FingerScroll.SliderTouch.way(Vector2(-20.0, -5.0)), &"slide", "left")
	assert_eq(FingerScroll.SliderTouch.way(Vector2(5.0, 20.0)), &"scroll", "down")
	assert_eq(FingerScroll.SliderTouch.way(Vector2(-5.0, -20.0)), &"scroll", "up")


## The grabber's middle is where the finger is; past the ends the value stays
## at them; right to left counts from the right.
func test_the_value_under_the_finger() -> void:
	assert_near(FingerScroll.SliderTouch.ratio_at(10.0, 220.0, 20.0, false), 0.0, "the left end")
	assert_near(FingerScroll.SliderTouch.ratio_at(110.0, 220.0, 20.0, false), 0.5, "the middle")
	assert_near(FingerScroll.SliderTouch.ratio_at(210.0, 220.0, 20.0, false), 1.0, "the right end")
	assert_near(FingerScroll.SliderTouch.ratio_at(-50.0, 220.0, 20.0, false), 0.0, "past the left end")
	assert_near(FingerScroll.SliderTouch.ratio_at(900.0, 220.0, 20.0, false), 1.0, "past the right end")
	assert_near(FingerScroll.SliderTouch.ratio_at(60.0, 220.0, 20.0, true), 0.75, "right to left")
	assert_near(FingerScroll.SliderTouch.ratio_at(5.0, 10.0, 20.0, false), 0.0, "a slider with no room")


## open(): buttons and panels pass a press on, a part that lets everything
## through stays so, the slider keeps its press (SliderTouch), and the page
## waits for the slop.
func test_open_lets_a_press_through() -> void:
	var scroll := ScrollContainer.new()
	var row := PanelContainer.new()
	var button := Button.new()
	var label := Label.new()
	var slider := HSlider.new()
	scroll.add_child(row)
	row.add_child(button)
	button.add_child(label)
	row.add_child(slider)
	FingerScroll.open(scroll)
	FingerScroll.open(scroll)
	assert_eq(row.mouse_filter, Control.MOUSE_FILTER_PASS, "a row passes the press on")
	assert_eq(button.mouse_filter, Control.MOUSE_FILTER_PASS, "a button too")
	assert_eq(label.mouse_filter, Control.MOUSE_FILTER_IGNORE, "a label stays out of the way")
	assert_eq(slider.mouse_filter, Control.MOUSE_FILTER_STOP, "a slider keeps its press")
	assert_true(slider.has_meta(FingerScroll.META_TOUCH), "and reads the finger itself")
	assert_eq(slider.gui_input.get_connections().size(), 1, "once, also after a second open()")
	assert_eq(scroll.scroll_deadzone, FingerScroll.SLOP, "the page waits for the slop")
	scroll.free()


## A touch the system takes away (the page's head script lifts it far off the
## screen, export_presets.cfg) is no tap and no swipe.
func test_a_touch_taken_away() -> void:
	assert_true(FingerScroll.taken(Vector2(-200000.0, -200000.0)), "far off the screen")
	assert_true(FingerScroll.taken(Vector2(300.0, -50000.0)), "one way is enough")
	assert_false(FingerScroll.taken(Vector2(-40.0, 900.0)), "a finger that has left the window is still a finger")


## The way of a finger is measured from where it was, whatever the event says
## (the web engine measures it from another finger while two are down).
func test_the_fingers_own_way() -> void:
	var way := FingerScroll.OwnWay.new()
	assert_eq(_told(way, _press(Vector2(100.0, 200.0))), Vector2.ZERO, "the press")
	assert_eq(_told(way, _motion(Vector2(103.0, 190.0), Vector2(3.0, -10.0))), Vector2(3.0, -10.0), "one finger: as told")
	assert_eq(_told(way, _motion(Vector2(103.0, 180.0), Vector2(90.0, -120.0))), Vector2(0.0, -10.0), "told from another finger")
	assert_eq(_told(way, _motion(Vector2(103.0, 180.0), Vector2(0.0, -10.0))), Vector2.ZERO, "the browser's copy of a step")
	assert_eq(_told(way, _motion(Vector2(-200000.0, -200000.0), Vector2(-9.0, -9.0))), Vector2.ZERO, "taken away: no way at all")
	assert_eq(_told(way, _press(Vector2(10.0, 10.0))), Vector2.ZERO, "the next finger")
	assert_eq(_told(way, _motion(Vector2(10.0, 14.0), Vector2(0.0, -400.0))), Vector2(0.0, 4.0), "... starts from its own press")
	var mouse: InputEventMouseMotion = _motion(Vector2(50.0, 50.0), Vector2(7.0, 7.0))
	mouse.device = 0
	assert_eq(_told(way, mouse), Vector2(7.0, 7.0), "a mouse is left alone")


func _told(way: FingerScroll.OwnWay, event: InputEventMouse) -> Vector2:
	way.feed(event)
	return (event as InputEventMouseMotion).relative if event is InputEventMouseMotion else Vector2.ZERO


func _press(at: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.device = InputEvent.DEVICE_ID_EMULATION
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = at
	return event


func _motion(at: Vector2, told: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.device = InputEvent.DEVICE_ID_EMULATION
	event.position = at
	event.relative = told
	return event
