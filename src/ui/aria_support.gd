extends Node
## Passes the game's screen-reader texts to the godot-aria addon (web export).
##
##     const AriaSupport := preload("res://src/ui/aria_support.gd")
##     if AriaSupport.is_wanted():          # web build with the GodotARIA autoload
##         add_child(AriaSupport.new())     # Main does this once
##
## godot-aria (addons/godot-aria, autoload "GodotARIA", read-only here) mirrors
## every Button, Range and Label of the web build as a hidden HTML element, so
## a browser screen reader can reach it.
##
## KEPT FRESH: the addon copies a control's text, state and value ONCE, as the
## control enters the tree, and later hears `toggled` and `value_changed` only.
## Our screens fill their controls after that, name them for screen readers in
## Godot's own accessibility_name / accessibility_description, change those
## with the game and turn toggles without a signal. The page then had a level
## called "Level", an empty help sentence, no tab pressed and a slider rounded
## to another value (it was never told the step). page_state() is what a
## control's element should say; this node writes the difference to what it
## wrote last:
##   - at the end of the frame a Button or Slider enters the tree in,
##   - at once when a control receives the keyboard focus, and
##   - in turn for every other control in sight, CHECKS_PER_FRAME a frame
##     (Godot has no signal for a changed name): the fullest screen, 260
##     controls, is gone round in about a second.
## What has not changed is not written again: a screen reader repeats a name
## that is set anew, and a page nobody touches must be still.
## THE ADDON'S OWN HAND: on `toggled` and `value_changed` the addon writes the
## new state itself, and the game may put a toggle back without a signal (Enter
## on the tile of the piece in hand). So a signal forgets what this node wrote
## of that state, and the element is written again at the end of the frame.
## THE FOCUS is written twice for the same reason: at once, and at the end of
## the frame, when the control or its screen has answered it (a tab selects
## itself as it takes the focus).
##
## GROUPS: the addon does not mirror containers, so a group name set on one
## (the HUD's operator tray, an HBoxContainer named "Pieces") would never
## reach the browser. described() gives the first Button or Range inside a
## group container (group_name(): the nearest parent within GROUP_DEPTH
## levels that opts in with set_meta(GROUP_META, true) and has an
## accessibility_name) its group as context: the tray's first button is
## described as "Operators: Merges particles ...". Pure, so it is tested
## without the addon (tests/ui/test_hud_layout_smoke.gd).
##
## REPARENT: the addon gives a node its element once, when the node enters
## the tree, and never looks for one it gave before. A control subtree moved
## with Node.reparent() leaves and enters the tree again, so its old addon
## node connects the control's signals a second time (six "already
## connected" errors per Label), waits for a frame outside the tree
## ("data.tree is null"), and the addon adds a second one beside it.
## move_subtree() frees the old ones first (freeing removes their HTML element);
## the addon then adds one fresh node per control as it re-enters.
##
## THE WHOLE PAGE: where a screen's Tab order ends, the addon gives the focus
## up so that the browser can go on to the rest of the page (its
## focus_manager.gd: a control that names no Tab neighbour and whose neighbour
## is the other end of the order). The game is all there is on its page, so
## that was one stop a lap at which no control had the focus: nothing was
## said and Enter did nothing (testers, 2026-12-26, on the result screen; the
## first screen, the title and the level list had it too). keep_tab_in_game()
## sets the addon's own switch for a page that is one application
## (`application_mode`, "Enforce focus trap"): Tab and Shift+Tab then walk
## Godot's order, which goes round by itself. Nothing is taken from the
## player by this: the engine cancels the keys it gets on the canvas, so Tab
## did not carry the focus out of the game before the switch either (the
## stop was silent, not a way out). Whether a browser still obeys its own
## keys while the canvas has the focus (the address bar's, the pane switch)
## was not tested, and nothing here promises it. Settings, the board, the
## lessons and the result screen name their Tab neighbours as well, each for
## its own order.
##
## Contract: never required. Without the addon, outside the web, or for a
## control the addon did not mirror, every function does nothing and returns
## false. The addon's node is found by duck typing (a child with
## update_property() and a "label" property), so nothing here names the
## addon's classes and this file compiles without it.

const Names := preload("res://src/systems/names.gd")

const ADDON_AUTOLOAD: NodePath = ^"/root/GodotARIA"

## KEPT FRESH: the controls compared in one frame, and the most looked at to
## find that many in sight (a Settings page has five hidden ones beside it).
const CHECKS_PER_FRAME: int = 4
const LOOKS_PER_FRAME: int = 40
## How many parents up the name of a control's group is looked for.
const GROUP_DEPTH: int = 3
## Meta key a container sets to true to name its first control (GROUPS).
## Opt-in, so a dialog or panel that only names itself is not repeated.
const GROUP_META: StringName = &"aria_group"

## Controls written to since this node started (for tests).
var synced_count: int = 0

## KEPT FRESH: the controls that have an element (instance ids, for a screen is
## freed without a word), what was last written to each, and whose turn it is.
var _mirrored: Array[int] = []
var _written: Dictionary[int, Dictionary] = {}
var _turn: int = 0


## True when this node is useful: a web build with the addon's autoload.
static func is_wanted() -> bool:
	if not OS.has_feature("web"):
		return false
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		var tree: SceneTree = loop
		return tree.root != null and tree.root.get_node_or_null(ADDON_AUTOLOAD) != null
	return false


func _ready() -> void:
	name = "AriaSupport"
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	keep_tab_in_game(get_node_or_null(ADDON_AUTOLOAD))


## THE WHOLE PAGE: asks `addon` (the addon's autoload) to keep Tab in the
## game. False, and nothing happens, without it or where it has no such
## switch.
static func keep_tab_in_game(addon: Node) -> bool:
	if addon == null or not (&"application_mode" in addon):
		return false
	addon.set(&"application_mode", true)
	return true


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if get_viewport().gui_focus_changed.is_connected(_on_focus_changed):
		get_viewport().gui_focus_changed.disconnect(_on_focus_changed)


## Moves `node` under `new_parent` like Node.reparent(), and first frees
## every addon node in its subtree (REPARENT). Use it for every reparent of
## a control subtree in the game. Without the addon it is Node.reparent().
## Freeing is safe outside the tree too: the addon adds a fresh node to each
## control whenever it enters the tree.
static func move_subtree(node: Node, new_parent: Node, keep_global_transform: bool = true) -> void:
	for module: Node in modules_in(node):
		module.get_parent().remove_child(module)
		module.free()
	node.reparent(new_parent, keep_global_transform)


## Every addon node in the subtree of `root` (`root`'s own included), found
## by duck typing like find_module().
static func modules_in(root: Node) -> Array[Node]:
	var found: Array[Node] = []
	for child: Node in root.get_children(true):
		if is_module(child):
			found.append(child)
		else:
			found.append_array(modules_in(child))
	return found


## True when `node` looks like the addon's node: update_property() and a
## "label" property.
static func is_module(node: Node) -> bool:
	return node.has_method(&"update_property") and &"label" in node


## The addon's node attached to `control`, or null.
static func find_module(control: Control) -> Node:
	if control == null or not is_instance_valid(control):
		return null
	for child: Node in control.get_children(true):
		if is_module(child):
			return child
	return null


## KEPT FRESH: writes to the element of `control` what differs from what was
## last written there.
func sync(control: Control) -> void:
	var state: Dictionary = page_state(control)
	if state.is_empty():
		return
	var id: int = control.get_instance_id()
	var had: Dictionary = _written.get(id, {})
	if state == had:
		return
	var module: Node = find_module(control)
	if module == null:
		return
	if state.has("ariaLabel"):
		module.set(&"label", state["ariaLabel"])
	# A slider's numbers hang together: the page rounds and clamps the value
	# to the others as they are when it is set.
	var whole: bool = control is Slider
	for key: String in state:
		if whole or not had.has(key) or had[key] != state[key]:
			module.call(&"update_property", key, state[key])
	_written[id] = state
	synced_count += 1


## What the element of `control` should say (KEPT FRESH): page property ->
## value, in the order to write them in. {} for a control the addon gives no
## element. Pure.
static func page_state(control: Control) -> Dictionary:
	if control is Label or control is RichTextLabel:
		var words: String = _spoken(control.accessibility_name)
		if words.is_empty():
			words = _spoken((control as RichTextLabel).get_parsed_text() if control is RichTextLabel else control.atr((control as Label).text))
		# The addon gives a text both, so that one that takes the focus is read.
		return {"textContent": words, "ariaDescription": words}
	if not (control is BaseButton or control is Slider):
		return {}
	var label_text: String = _spoken(control.accessibility_name)
	if label_text.is_empty() and control is Button:
		label_text = _spoken(control.atr((control as Button).text))
	var state: Dictionary = {"ariaLabel": label_text, "ariaDescription": _spoken(described(control))}
	if control is CheckBox or control is CheckButton:
		state["ariaChecked"] = str((control as BaseButton).button_pressed)
	elif control is BaseButton and (control as BaseButton).toggle_mode:
		state["ariaPressed"] = str((control as BaseButton).button_pressed)
	elif control is Slider:
		var slider: Slider = control
		state["min"] = _decimal(slider.min_value)
		state["max"] = _decimal(slider.max_value)
		# Before the value: the page rounds a value to the step it knows.
		state["step"] = _decimal(slider.step) if slider.step > 0.0 else "any"
		state["value"] = _decimal(slider.value)
		state["ariaValueNow"] = _decimal(slider.value)
	return state


## A slider's number as the page needs it, "0.8": as a number it arrives as a
## 32-bit one, and from a least of 0.800000011920929 the steps miss the most.
static func _decimal(number: float) -> String:
	return String.num(number, 4).trim_suffix(".0")


static func _spoken(text: String) -> String:
	return Names.spoken_text(text.strip_edges())


## The accessible description of `control` as the addon's element gets it:
## accessibility_description, led by "<group>: " when `control` opens a named
## group (group_name()). Pure.
static func described(control: Control) -> String:
	var description: String = control.accessibility_description.strip_edges()
	var group: String = group_name(control).trim_suffix(".").trim_suffix(":")
	if group.is_empty() or description.begins_with(group + ":"):
		return description
	return "%s." % group if description.is_empty() else "%s: %s" % [group, description]


## The name of the group `control` opens: the accessibility_name of its
## nearest group parent (within GROUP_DEPTH levels, with GROUP_META set, and
## one the addon does not mirror itself: not a Button, Range or Label) when `control` is the
## first visible Button or Range inside that parent; "" otherwise. Pure.
static func group_name(control: Control) -> String:
	if control == null:
		return ""
	var node: Node = control.get_parent()
	for depth: int in GROUP_DEPTH:
		var parent: Control = node as Control
		if parent == null or parent is BaseButton or parent is Range or parent is Label:
			return ""
		var group: String = parent.accessibility_name.strip_edges()
		if not group.is_empty() and bool(parent.get_meta(GROUP_META, false)):
			return group if _first_mirrored(parent) == control else ""
		node = parent.get_parent()
	return ""


## The first visible Button or Range under `root` (depth first, in child
## order), or null.
static func _first_mirrored(root: Node) -> Control:
	for child: Node in root.get_children():
		var control: Control = child as Control
		if control == null or not control.visible:
			continue
		if control is BaseButton or control is Range:
			return control
		var found: Control = _first_mirrored(control)
		if found != null:
			return found
	return null


func _process(_delta: float) -> void:
	var checked: int = 0
	for look: int in mini(LOOKS_PER_FRAME, _mirrored.size()):
		if checked >= CHECKS_PER_FRAME or _mirrored.is_empty():
			return
		_turn %= _mirrored.size()
		var id: int = _mirrored[_turn]
		if not is_instance_id_valid(id):
			_mirrored.remove_at(_turn)
			_written.erase(id)
			continue
		_turn += 1
		var control: Control = instance_from_id(id) as Control
		if control.is_visible_in_tree():
			checked += 1
			sync(control)


func _on_node_added(node: Node) -> void:
	if not (node is BaseButton or node is Slider or node is Label or node is RichTextLabel):
		return
	# One that comes back into the tree has a new element (REPARENT).
	var id: int = node.get_instance_id()
	if _written.has(id):
		_written.erase(id)
	if not _mirrored.has(id):
		_mirrored.append(id)
		if node is BaseButton:
			(node as BaseButton).toggled.connect(_on_state_signal.bind(id))
		elif node is Slider:
			(node as Slider).value_changed.connect(_on_state_signal.bind(id))
	if node is BaseButton or node is Slider:
		_sync_later.call_deferred(id)


## THE ADDON'S OWN HAND.
func _on_state_signal(_state: Variant, id: int) -> void:
	var had: Dictionary = _written.get(id, {})
	for key: String in ["ariaPressed", "ariaChecked", "value", "ariaValueNow"]:
		had.erase(key)
	_sync_later.call_deferred(id)


func _sync_later(id: int) -> void:
	if is_instance_id_valid(id):
		sync(instance_from_id(id) as Control)


func _on_focus_changed(control: Control) -> void:
	sync(control)
	_sync_later.call_deferred(control.get_instance_id())
