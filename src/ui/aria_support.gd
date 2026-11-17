extends Node
## Passes the game's screen-reader texts to the godot-aria addon (web export).
##
##     const AriaSupport := preload("res://src/ui/aria_support.gd")
##     if AriaSupport.is_wanted():          # web build with the GodotARIA autoload
##         add_child(AriaSupport.new())     # Main does this once
##
## godot-aria (addons/godot-aria, autoload "GodotARIA", read-only here) mirrors
## every Button, Range and Label of the web build as a hidden HTML element, so
## a browser screen reader can reach it. For a button it takes the visible
## text as the element's name. Many of our buttons show a symbol, a key cap or
## a number, and keep their real name in Godot's own accessibility_name /
## accessibility_description (which also change with the game state). This
## node copies those two texts onto the addon's element:
##   - one frame after a Button or Range enters the tree (the code that built
##     it has set its texts by then), and
##   - every time a control receives keyboard focus (texts are current then).
## Labels are left to the addon (it reads their text as a paragraph).
##
## Contract: never required. Without the addon, outside the web, or for a
## control the addon did not mirror, every function does nothing and returns
## false. The addon's node is found by duck typing (a child with
## update_property() and a "label" property), so nothing here names the
## addon's classes and this file compiles without it.

const ADDON_AUTOLOAD: NodePath = ^"/root/GodotARIA"

## Controls synced since this node started (for tests and the debug overlay).
var synced_count: int = 0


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
	get_tree().node_added.connect(_on_node_added)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if get_viewport().gui_focus_changed.is_connected(_on_focus_changed):
		get_viewport().gui_focus_changed.disconnect(_on_focus_changed)


## The addon's node attached to `control`, or null.
static func find_module(control: Control) -> Node:
	if control == null or not is_instance_valid(control):
		return null
	for child: Node in control.get_children(true):
		if child.has_method(&"update_property") and &"label" in child:
			return child
	return null


## Copies accessibility_name / accessibility_description of a Button or
## Range onto the addon's element. Returns true when there was an element.
static func sync_control(control: Control) -> bool:
	if not (control is BaseButton or control is Range):
		return false
	var module: Node = find_module(control)
	if module == null:
		return false
	var label_text: String = control.accessibility_name.strip_edges()
	if not label_text.is_empty():
		module.set(&"label", label_text)
		module.call(&"update_property", "ariaLabel", label_text)
	var description: String = control.accessibility_description.strip_edges()
	if not description.is_empty():
		module.call(&"update_property", "ariaDescription", description)
	return true


func _on_node_added(node: Node) -> void:
	if node is BaseButton or node is Range:
		_sync_later.call_deferred(node)


func _sync_later(node: Variant) -> void:
	# is_instance_valid() first: `is` on a freed object is an error.
	if is_instance_valid(node) and node is Control:
		var control: Control = node
		if sync_control(control):
			synced_count += 1


func _on_focus_changed(control: Control) -> void:
	if sync_control(control):
		synced_count += 1
