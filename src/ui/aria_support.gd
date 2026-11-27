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
## GROUPS: the addon does not mirror containers, so a group name set on one
## (the HUD's operator tray, an HBoxContainer named "Operators") would never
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
## Contract: never required. Without the addon, outside the web, or for a
## control the addon did not mirror, every function does nothing and returns
## false. The addon's node is found by duck typing (a child with
## update_property() and a "label" property), so nothing here names the
## addon's classes and this file compiles without it.

const ADDON_AUTOLOAD: NodePath = ^"/root/GodotARIA"

## How many parents up the name of a control's group is looked for.
const GROUP_DEPTH: int = 3
## Meta key a container sets to true to name its first control (GROUPS).
## Opt-in, so a dialog or panel that only names itself is not repeated.
const GROUP_META: StringName = &"aria_group"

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
	var description: String = described(control)
	if not description.is_empty():
		module.call(&"update_property", "ariaDescription", description)
	return true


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
