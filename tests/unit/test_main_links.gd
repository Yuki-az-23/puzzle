extends "res://tests/test_base.gd"
## Main's focus links for rows that wrap into visual lines (Main.link_lines(),
## spec 15.25): Left/Right along a line (mirrored in right to left, as
## link_row()), Up/Down to the control in the line above / below that is
## nearest in x.

const Shell := preload("res://src/main/main.gd")

const SIZE: Vector2 = Vector2(60, 44)
const GAP: float = 8.0

var _root: Control = null


func after_each() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null


## A 3 + 2 grid of button-sized controls, placed as a container would draw it: left
## aligned, or right aligned (the first control on the right) when `rtl`.
func _grid(rtl: bool) -> Array:
	_root = Control.new()
	_root.layout_direction = Control.LAYOUT_DIRECTION_RTL if rtl else Control.LAYOUT_DIRECTION_LTR
	tree.root.add_child(_root)
	_root.size = Vector2(400, 200)
	var lines: Array = []
	for row: int in 2:
		var line: Array[Control] = []
		for col: int in (3 if row == 0 else 2):
			# Plain focusable Controls stand in for buttons: the runner's
			# root is not inside the tree yet, and there a Button reports
			# left to right whatever its direction (Godot 4.6), while a
			# plain Control follows its parent as in a running game.
			var button: Control = Control.new()
			button.focus_mode = Control.FOCUS_ALL
			button.name = "B%d%d" % [row + 1, col + 1]
			# Parented first: a control caches its direction the first time
			# it is placed.
			_root.add_child(button)
			button.size = SIZE
			var x: float = float(col) * (SIZE.x + GAP)
			if rtl:
				x = _root.size.x - x - SIZE.x
			button.position = Vector2(x, float(row) * (SIZE.y + GAP))
			line.append(button)
		lines.append(line)
	return lines


func _neighbor(control: Control, side: Side) -> Node:
	return control.get_node_or_null(control.get_focus_neighbor(side))


func test_link_lines_left_to_right() -> void:
	var lines: Array = _grid(false)
	Shell.link_lines(lines)
	var b13: Control = lines[0][2]
	var b12: Control = lines[0][1]
	var b11: Control = lines[0][0]
	var b21: Control = lines[1][0]
	var b22: Control = lines[1][1]
	assert_eq(_neighbor(b13, SIDE_BOTTOM), b22, "Down from line 1 column 3 goes to the nearest of line 2")
	assert_eq(_neighbor(b22, SIDE_TOP), b12, "Up from line 2 column 2 goes to the control above it")
	assert_eq(_neighbor(b21, SIDE_TOP), b11, "Up from line 2 column 1")
	assert_eq(_neighbor(b11, SIDE_BOTTOM), b21, "Down from line 1 column 1")
	assert_eq(_neighbor(b11, SIDE_TOP), b11, "Up from the first line stays")
	assert_eq(_neighbor(b22, SIDE_BOTTOM), b22, "Down from the last line stays")
	assert_eq(_neighbor(b11, SIDE_RIGHT), b12, "Right along line 1")
	assert_eq(_neighbor(b12, SIDE_LEFT), b11, "Left along line 1")
	assert_eq(_neighbor(b13, SIDE_RIGHT), b13, "the end of line 1 does not wrap")
	assert_eq(_neighbor(b21, SIDE_RIGHT), b22, "Right along line 2")
	assert_eq(_neighbor(b22, SIDE_RIGHT), b22, "the end of line 2 does not wrap")


func test_link_lines_right_to_left() -> void:
	var lines: Array = _grid(true)
	Shell.link_lines(lines)
	var b13: Control = lines[0][2]
	var b12: Control = lines[0][1]
	var b11: Control = lines[0][0]
	var b21: Control = lines[1][0]
	var b22: Control = lines[1][1]
	assert_true(b11.is_layout_rtl(), "mirrored")
	assert_eq(_neighbor(b13, SIDE_BOTTOM), b22, "Down from line 1 column 3 goes to the nearest of line 2")
	assert_eq(_neighbor(b22, SIDE_TOP), b12, "Up from line 2 column 2 goes to the control above it")
	assert_eq(_neighbor(b11, SIDE_LEFT), b12, "Left moves to the control drawn on the left")
	assert_eq(_neighbor(b12, SIDE_RIGHT), b11, "Right moves to the control drawn on the right")
	assert_eq(_neighbor(b21, SIDE_LEFT), b22, "Left along line 2")
	assert_eq(_neighbor(b13, SIDE_LEFT), b13, "the end of line 1 does not wrap")
