extends "res://tests/test_base.gd"
## AriaSupport.move_subtree() (src/ui/aria_support.gd, REPARENT): a control
## subtree moved in the tree loses the addon's nodes first, so none of them
## enters the tree a second time and connects its control's signals again.
## The addon is not loaded here: a stand-in has the addon's duck type
## (update_property() and a "label" property) and connects its parent's
## signal in _enter_tree() as the addon does. The runner's root is not in
## the tree yet, so the re-entry itself is checked on a web export.

const AriaSupport := preload("res://src/ui/aria_support.gd")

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
