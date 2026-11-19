extends PanelContainer
## The debug console window (spec 10.2): a scrollback and one input line with
## history. It knows nothing about the game: the owner sets `executor`, a
## Callable that takes the typed line and returns the text to print.
##
##     const DebugConsole := preload("res://src/debug/debug_console.gd")
##     var console: DebugConsole = DebugConsole.new()
##     console.executor = func(line: String) -> String: return "you typed " + line
##     add_child(console)
##     console.open()
##
## KEYS (while the input line has focus)
##   Enter        run the line          Up / Down     older / newer history
##   Tab          complete the command  PgUp / PgDn   scroll the scrollback
##   Escape       close the console
## The debug overlay passes key presses to handle_key() from its _input(), so
## these keys never reach the game; used on its own the console handles them
## when they arrive at the input line.
##
## Everything is built in _init(), so the console also works outside the
## scene tree (unit tests call submit() and read get_output_text()).
##
## LOOK: a UiStyle chamfered panel (bg.base at 93%, signal outline), all text in
## JetBrains Mono at the fixed debug size FONT_SIZE; output lines in
## text.primary, echoed commands in signal, notes in text.secondary.

## A line was run. `result` is what the executor returned.
signal line_submitted(line: String, result: String)
## Escape was pressed in the input line (close() has already run).
signal closed()

## Scrollback lines kept.
const MAX_LINES: int = 400
## Lines dropped at once when the scrollback is full.
const TRIM_LINES: int = 100
## Commands remembered for Up / Down.
const MAX_HISTORY: int = 100
const PROMPT: String = "] "
const FONT_SIZE: int = 13

const KIND_OUT: StringName = &"out"
const KIND_ECHO: StringName = &"echo"
const KIND_INFO: StringName = &"info"

const UiStyle := preload("res://src/ui/ui_style.gd")

## func(line: String) -> String. Runs a command and returns its output.
var executor: Callable = Callable()
## Words Tab completes the first word of the line to (command names).
var completions: PackedStringArray = PackedStringArray()

var _output: RichTextLabel = null
var _line: LineEdit = null
var _lines: PackedStringArray = PackedStringArray()
var _kinds: Array[StringName] = []
var _history: PackedStringArray = PackedStringArray()
## Position in _history; _history.size() means "the line being typed".
var _history_index: int = 0
var _draft: String = ""
var _previous_focus: Control = null


func _init() -> void:
	name = "Console"
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override(&"panel", UiStyle.box(Color(UiStyle.color(&"bg.base"), 0.93), UiStyle.color(&"signal"), 1, UiStyle.CUT_M, 8.0, 8.0))
	# The whole console is in the mono face (Synth Console look); children
	# inherit it through the theme.
	theme = Theme.new()
	theme.default_font = UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override(&"separation", 4)
	add_child(column)

	var title: Label = Label.new()
	title.name = "Title"
	title.text = "DEBUG CONSOLE   F2 closes   'help' lists the commands"
	title.add_theme_font_size_override(&"font_size", FONT_SIZE - 1)
	title.add_theme_color_override(&"font_color", UiStyle.color(&"text.secondary"))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(title)

	_output = RichTextLabel.new()
	_output.name = "Scrollback"
	_output.bbcode_enabled = false
	_output.scroll_following = true
	_output.selection_enabled = true
	_output.focus_mode = Control.FOCUS_NONE
	_output.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_output.custom_minimum_size = Vector2(0.0, 60.0)
	_output.add_theme_font_size_override(&"normal_font_size", FONT_SIZE)
	_output.accessibility_name = "Console output"
	column.add_child(_output)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "InputRow"
	row.add_theme_constant_override(&"separation", 4)
	column.add_child(row)

	var prompt: Label = Label.new()
	prompt.name = "Prompt"
	prompt.text = "]"
	prompt.add_theme_font_size_override(&"font_size", FONT_SIZE)
	prompt.add_theme_color_override(&"font_color", UiStyle.color(&"signal"))
	row.add_child(prompt)

	_line = LineEdit.new()
	_line.name = "Input"
	_line.placeholder_text = "command"
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line.keep_editing_on_text_submit = true
	_line.context_menu_enabled = false
	_line.caret_blink = true
	_line.max_length = 400
	_line.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_line.accessibility_name = "Console command"
	# Keys that arrive here were not taken by the overlay's _input().
	_line.gui_input.connect(_on_line_gui_input)
	row.add_child(_line)


# ----------------------------------------------------------------------------
# Open / close / focus
# ----------------------------------------------------------------------------

## Shows the console and puts the keyboard in its input line.
func open() -> void:
	if is_inside_tree() and not visible:
		var owner_now: Control = get_viewport().gui_get_focus_owner()
		_previous_focus = owner_now if owner_now != _line else null
	show()
	focus_input()


## Hides the console and gives the keyboard back to whatever had it before.
func close() -> void:
	var had_focus: bool = _line.has_focus()
	hide()
	if had_focus:
		_line.release_focus()
	var previous: Control = _previous_focus
	_previous_focus = null
	if previous != null and is_instance_valid(previous) and previous.is_inside_tree() and previous.is_visible_in_tree():
		if previous.focus_mode != Control.FOCUS_NONE:
			previous.grab_focus()


func is_open() -> bool:
	return visible


## Puts the keyboard in the input line (no effect outside the tree).
func focus_input() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	_line.grab_focus()
	if not _line.is_editing():
		_line.edit()


## True while typing goes into the console: game shortcuts must not fire.
func has_input_focus() -> bool:
	return is_inside_tree() and is_visible_in_tree() and _line.has_focus()


## The input line (for tests and for the overlay).
func get_line_edit() -> LineEdit:
	return _line


# ----------------------------------------------------------------------------
# Output
# ----------------------------------------------------------------------------

## Appends text to the scrollback (one entry per line of `text`).
func print_line(text: String, kind: StringName = KIND_OUT) -> void:
	for part: String in text.split("\n"):
		_lines.append(part)
		_kinds.append(kind)
		_write(part, kind)
	if _lines.size() > MAX_LINES:
		_lines = _lines.slice(TRIM_LINES)
		_kinds = _kinds.slice(TRIM_LINES)
		_output.clear()
		for i: int in _lines.size():
			_write(_lines[i], _kinds[i])


## Empties the scrollback.
func clear_output() -> void:
	_lines.clear()
	_kinds.clear()
	_output.clear()


## The scrollback as plain text, one entry per line.
func get_output_text() -> String:
	return "\n".join(_lines)


func get_output_lines() -> PackedStringArray:
	return _lines.duplicate()


func _write(text: String, kind: StringName) -> void:
	var color: Color = UiStyle.color(&"text.primary")
	if kind == KIND_ECHO:
		color = UiStyle.color(&"signal")
	elif kind == KIND_INFO:
		color = UiStyle.color(&"text.secondary")
	_output.push_color(color)
	_output.add_text(text)
	_output.pop()
	_output.newline()


# ----------------------------------------------------------------------------
# Running commands
# ----------------------------------------------------------------------------

## Runs `line` as if it had been typed: echoes it, calls the executor and
## prints what comes back. Returns the executor's text. `remember` adds the
## line to the history. An empty line does nothing.
func submit(line: String, remember: bool = true) -> String:
	var text: String = line.strip_edges()
	if text.is_empty():
		return ""
	if remember:
		_remember(text)
	print_line(PROMPT + text, KIND_ECHO)
	var result: String = "no command executor is connected"
	if executor.is_valid():
		var answer: Variant = executor.call(text)
		result = "" if answer == null else str(answer)
	if not result.is_empty():
		print_line(result)
	line_submitted.emit(text, result)
	return result


## Runs what is in the input line and empties it.
func submit_input() -> void:
	var text: String = _line.text
	_line.clear()
	_history_index = _history.size()
	_draft = ""
	submit(text)


## The remembered commands, oldest first.
func get_history() -> PackedStringArray:
	return _history.duplicate()


## Moves through the history: -1 is the older command, +1 the newer one.
## Past the newest entry the line that was being typed comes back.
func history_step(direction: int) -> void:
	if _history.is_empty():
		return
	if _history_index >= _history.size():
		_history_index = _history.size()
		_draft = _line.text
	_history_index = clampi(_history_index + direction, 0, _history.size())
	_set_line(_draft if _history_index == _history.size() else _history[_history_index])


## Completes the first word of the input line to a command name. With several
## candidates it extends the word as far as they agree and lists them.
func complete() -> void:
	var text: String = _line.text
	var word: String = text.strip_edges().to_lower()
	if word.is_empty() or word.contains(" "):
		return
	var matches: PackedStringArray = PackedStringArray()
	for candidate: String in completions:
		if candidate.begins_with(word):
			matches.append(candidate)
	if matches.is_empty():
		return
	if matches.size() == 1:
		_set_line(matches[0] + " ")
		return
	var common: String = matches[0]
	for candidate: String in matches:
		while not candidate.begins_with(common):
			common = common.substr(0, common.length() - 1)
	_set_line(common)
	print_line("  ".join(matches), KIND_INFO)


func _remember(text: String) -> void:
	if _history.is_empty() or _history[_history.size() - 1] != text:
		_history.append(text)
		if _history.size() > MAX_HISTORY:
			_history = _history.slice(_history.size() - MAX_HISTORY)
	_history_index = _history.size()
	_draft = ""


func _set_line(text: String) -> void:
	_line.text = text
	_line.caret_column = text.length()


# ----------------------------------------------------------------------------
# Keys
# ----------------------------------------------------------------------------

## Handles a key event meant for the input line. Returns true when the
## console used it (the caller then marks it as handled); false for keys the
## LineEdit should get as usual (text, caret movement, clipboard).
func handle_key(event: InputEventKey) -> bool:
	var code: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
	var special: bool = (
		code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_UP or code == KEY_DOWN
		or code == KEY_ESCAPE or code == KEY_TAB or code == KEY_PAGEUP or code == KEY_PAGEDOWN
		or (code >= KEY_F1 and code <= KEY_F35))
	if not special:
		return false
	if not event.pressed:
		return true
	match code:
		KEY_ENTER, KEY_KP_ENTER:
			if not event.echo:
				submit_input()
		KEY_UP:
			history_step(-1)
		KEY_DOWN:
			history_step(1)
		KEY_ESCAPE:
			if not event.echo:
				close()
				closed.emit()
		KEY_TAB:
			if not event.echo:
				complete()
		KEY_PAGEUP:
			_scroll(-1.0)
		KEY_PAGEDOWN:
			_scroll(1.0)
	return true


func _scroll(pages: float) -> void:
	var bar: VScrollBar = _output.get_v_scroll_bar()
	if bar != null:
		bar.value += pages * maxf(20.0, _output.size.y * 0.8)


func _on_line_gui_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key: InputEventKey = event
		if handle_key(key):
			_line.accept_event()
