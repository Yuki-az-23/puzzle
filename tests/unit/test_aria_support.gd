extends "res://tests/test_base.gd"
## AriaSupport.page_state() (src/ui/aria_support.gd, KEPT FRESH): what a
## control's element on the page should say. That it does say it on every
## screen is checked in tests/ui/test_page_names_smoke.gd.
##
## AriaSupport.move_subtree() (REPARENT): a control
## subtree moved in the tree loses the addon's nodes first, so none of them
## enters the tree a second time and connects its control's signals again.
## The addon is not loaded here: a stand-in has the addon's duck type
## (update_property() and a "label" property) and connects its parent's
## signal in _enter_tree() as the addon does. The runner's root is not in
## the tree yet, so the re-entry itself is checked on a web export.

const AriaSupport := preload("res://src/ui/aria_support.gd")
const I18n := preload("res://src/systems/i18n.gd")

const STAND_IN_SOURCE := """extends Node
var label: String = ""
func update_property(_name: String, _value: Variant) -> void:
	pass
func _enter_tree() -> void:
	get_parent().visibility_changed.connect(_on_visibility)
func _on_visibility() -> void:
	pass
"""

var _stand_in: GDScript = null
var _root: Control = null


func before_each() -> void:
	super.before_each()
	_stand_in = GDScript.new()
	_stand_in.source_code = STAND_IN_SOURCE
	_stand_in.reload()
	_root = Control.new()
	tree.root.add_child(_root)


func after_each() -> void:
	if is_instance_valid(_root):
		_root.free()
	super.after_each()


func _module() -> Node:
	var module: Node = Node.new()
	module.set_script(_stand_in)
	return module


## THE WHOLE PAGE: the game is all there is on its page, so Tab stays in it.
## The addon has a switch for that, and the node sets it.
func test_it_asks_the_addon_to_keep_tab_in_the_game() -> void:
	var with_switch: GDScript = GDScript.new()
	with_switch.source_code = "extends Node\nvar application_mode: bool = false\n"
	with_switch.reload()
	var addon: Node = Node.new()
	addon.set_script(with_switch)
	assert_true(AriaSupport.keep_tab_in_game(addon), "an addon with the switch")
	assert_eq(addon.get("application_mode"), true, "it is set")
	var older: Node = Node.new()
	assert_false(AriaSupport.keep_tab_in_game(older), "an addon without it: nothing happens")
	assert_false(AriaSupport.keep_tab_in_game(null), "no addon: nothing happens")
	addon.free()
	older.free()


func test_the_stand_in_looks_like_the_addon_node() -> void:
	var module: Node = _module()
	assert_true(AriaSupport.is_module(module))
	assert_false(AriaSupport.is_module(Label.new()), "a Label is not one")
	module.free()


func test_move_subtree_frees_the_addon_nodes_of_the_whole_subtree() -> void:
	var from: VBoxContainer = VBoxContainer.new()
	var to: HBoxContainer = HBoxContainer.new()
	_root.add_child(from)
	_root.add_child(to)
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	var button: Button = Button.new()
	from.add_child(row)
	row.add_child(label)
	row.add_child(button)
	var on_label: Node = _module()
	var on_button: Node = _module()
	label.add_child(on_label)
	button.add_child(on_button)
	var kept: Node = Node.new()
	label.add_child(kept)
	assert_eq(AriaSupport.modules_in(row).size(), 2, "both addon nodes are found")
	AriaSupport.move_subtree(row, to, false)
	assert_eq(row.get_parent(), to, "the row moved")
	assert_false(is_instance_valid(on_label), "the Label's addon node is freed")
	assert_false(is_instance_valid(on_button), "the Button's addon node is freed")
	assert_eq(kept.get_parent(), label, "other children stay")
	assert_eq(AriaSupport.modules_in(row).size(), 0, "no addon node is left")


func test_move_subtree_of_a_control_that_has_one_itself() -> void:
	var to: HBoxContainer = HBoxContainer.new()
	_root.add_child(to)
	var label: Label = Label.new()
	_root.add_child(label)
	var module: Node = _module()
	label.add_child(module)
	AriaSupport.move_subtree(label, to)
	assert_eq(label.get_parent(), to)
	assert_false(is_instance_valid(module), "the moved control's own addon node is freed")


func test_without_addon_nodes_it_is_a_plain_reparent() -> void:
	var to: Control = Control.new()
	_root.add_child(to)
	var label: Label = Label.new()
	_root.add_child(label)
	var other: Node = Node.new()
	label.add_child(other)
	AriaSupport.move_subtree(label, to)
	assert_eq(label.get_parent(), to)
	assert_eq(other.get_parent(), label, "a child that is not the addon's stays")


# --- what the page should say (page_state) ------------------------------

func test_a_button_says_its_accessible_name_and_description() -> void:
	var button: Button = Button.new()
	_root.add_child(button)
	button.text = "3"
	button.accessibility_name = " Kin, plus, piece, 3 remaining. Press to select. "
	button.accessibility_description = "Tap Kin [+], then an empty cell."
	assert_eq(AriaSupport.page_state(button), {
		"ariaLabel": "Kin, plus, piece, 3 remaining. Press to select.",
		"ariaDescription": "Tap Kin, plus, then an empty cell."},
		"trimmed, and no bracket is read out")


func test_a_button_with_no_accessible_name_says_its_text_in_the_players_language() -> void:
	var button: Button = Button.new()
	_root.add_child(button)
	button.text = "Back"
	assert_eq(AriaSupport.page_state(button)["ariaLabel"], "Back")
	I18n.apply(&"nl")
	var dutch: String = AriaSupport.page_state(button)["ariaLabel"]
	var expected: String = I18n.t("Back")
	I18n.apply(I18n.ENGLISH)
	assert_ne(expected, "Back", "the catalog has the word")
	assert_eq(dutch, expected)


func test_an_empty_description_is_said_as_empty() -> void:
	# An element whose control has lost its description must lose it too.
	var button: Button = Button.new()
	_root.add_child(button)
	button.accessibility_name = "Hint"
	assert_eq(AriaSupport.page_state(button), {"ariaLabel": "Hint", "ariaDescription": ""})


func test_a_toggle_button_says_whether_it_is_pressed() -> void:
	var tab: Button = Button.new()
	_root.add_child(tab)
	tab.accessibility_name = "Display, tab 1 of 6, selected"
	tab.toggle_mode = true
	tab.set_pressed_no_signal(true)
	assert_eq(AriaSupport.page_state(tab)["ariaPressed"], "true", "also when no signal told the addon")
	tab.set_pressed_no_signal(false)
	assert_eq(AriaSupport.page_state(tab)["ariaPressed"], "false")


func test_a_switch_says_whether_it_is_on() -> void:
	var toggle: CheckButton = CheckButton.new()
	_root.add_child(toggle)
	toggle.accessibility_name = "High contrast"
	toggle.set_pressed_no_signal(true)
	var state: Dictionary = AriaSupport.page_state(toggle)
	assert_eq(state["ariaChecked"], "true")
	assert_false(state.has("ariaPressed"), "checked, not pressed: the addon makes it a switch")


func test_a_slider_says_its_step_before_its_value() -> void:
	# The page rounds a value to the step it knows, and to 1 when it knows
	# none: 1.0 between 0.8 and 2.0 became 0.8.
	var slider: HSlider = HSlider.new()
	_root.add_child(slider)
	slider.min_value = 0.8
	slider.max_value = 2.0
	slider.step = 0.1
	slider.value = 1.0
	slider.accessibility_name = "Font scale"
	slider.accessibility_description = "Text size, currently 100 percent."
	var state: Dictionary = AriaSupport.page_state(slider)
	assert_eq(state.keys(), ["ariaLabel", "ariaDescription", "min", "max", "step", "value", "ariaValueNow"])
	# As short decimals: a number reaches the page as a 32-bit one, and with a
	# least of 0.800000011920929 the step to 2 was out of reach.
	assert_eq([state["min"], state["max"], state["step"], state["value"], state["ariaValueNow"]], ["0.8", "2", "0.1", "1", "1"])
	for tenths: int in range(8, 21):
		slider.value = 0.8 + 0.1 * (tenths - 8)
		assert_eq(AriaSupport.page_state(slider)["value"], String.num(tenths / 10.0, 1).trim_suffix(".0"), "%d tenths" % tenths)
	slider.step = 0.0
	assert_eq(AriaSupport.page_state(slider)["step"], "any", "0 is no step on a page")


## The addon writes a toggle's state on the page itself when it hears
## `toggled`, and the game may put the state back without a signal (Enter on
## the tile of the piece in hand). What was last written here is then no
## longer what the page says.
func test_a_toggle_the_game_puts_back_is_written_again() -> void:
	var heard: GDScript = GDScript.new()
	heard.source_code = """extends Node
var label: String = ""
var props: Dictionary = {}
func update_property(prop_name: String, value: Variant) -> void:
	props[prop_name] = value
"""
	heard.reload()
	var support: Node = AriaSupport.new()
	var tile: Button = Button.new()
	tile.toggle_mode = true
	tile.set_pressed_no_signal(true)
	_root.add_child(tile)
	var module: Node = Node.new()
	module.set_script(heard)
	tile.add_child(module)
	support.call("_on_node_added", tile)
	support.call("sync", tile)
	var props: Dictionary = module.get("props")
	assert_eq(props["ariaPressed"], "true")
	tile.toggled.connect(func(on: bool) -> void: props["ariaPressed"] = str(on))
	tile.pressed.connect(func() -> void: tile.set_pressed_no_signal(true))
	tile.button_pressed = false
	tile.pressed.emit()
	assert_eq([props["ariaPressed"], tile.button_pressed], ["false", true], "the page has the press, the game took it back")
	support.call("sync", tile)
	assert_eq(props["ariaPressed"], "true", "and the page is told")
	support.free()


func test_a_text_says_itself_or_its_spoken_form() -> void:
	var label: Label = Label.new()
	_root.add_child(label)
	label.text = "Tap Kin [+], then an empty cell."
	assert_eq(AriaSupport.page_state(label), {
		"textContent": "Tap Kin, plus, then an empty cell.", "ariaDescription": "Tap Kin, plus, then an empty cell."})
	label.accessibility_name = "Press 1 to arm the Kin, then choose a cell."
	assert_eq(AriaSupport.page_state(label)["textContent"], "Press 1 to arm the Kin, then choose a cell.")
	label.accessibility_name = ""
	label.text = ""
	assert_eq(AriaSupport.page_state(label), {"textContent": "", "ariaDescription": ""}, "an emptied text is empty there too")


func test_a_rich_text_says_its_words_without_the_marks() -> void:
	var label: RichTextLabel = RichTextLabel.new()
	_root.add_child(label)
	label.bbcode_enabled = true
	label.text = "[b]Watch[/b] the moves."
	assert_eq(AriaSupport.page_state(label)["textContent"], "Watch the moves.")


func test_what_has_no_element_has_nothing_to_say() -> void:
	for control: Control in [Control.new(), VBoxContainer.new(), HScrollBar.new()]:
		_root.add_child(control)
		control.accessibility_name = "Something"
		assert_eq(AriaSupport.page_state(control), {}, control.get_class())
