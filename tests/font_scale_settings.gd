extends RefCounted
## A font scale for a unit test, in memory only: on the SettingsManager in
## the tree, or on a scratch one with a scratch file where there is none.
##
##     var settings: Array = FontScale.start(tree, 2.0)
##     ...
##     FontScale.stop(settings)

const SettingsScript := preload("res://src/autoload/settings_manager.gd")

const SCRATCH: String = "user://test_font_scale_settings.cfg"


## Sets the font scale; returns what stop() needs.
static func start(tree: SceneTree, scale: float) -> Array:
	var node: Node = tree.root.get_node_or_null(^"SettingsManager")
	var added: bool = node == null
	if added:
		node = SettingsScript.new()
		node.set(&"settings_path", SCRATCH)
		node.call(&"load_from_disk")
		node.name = "SettingsManager"
		tree.root.add_child(node)
	var old: float = float(node.get(&"font_scale"))
	node.set(&"font_scale", scale)
	return [node, added, old]


## Another font scale between start() and stop().
static func change(started: Array, scale: float) -> void:
	(started[0] as Node).set(&"font_scale", scale)


static func stop(started: Array) -> void:
	var node: Node = started[0]
	node.set(&"font_scale", started[2])
	if started[1]:
		node.get_parent().remove_child(node)
		node.free()
