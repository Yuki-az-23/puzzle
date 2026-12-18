extends Node
## Global signal bus (autoload "GameEvents").
##
## Screens, the board, the HUD, audio and accessibility talk to each other
## through these signals instead of holding references to one another.
## The simulation (GameSession and everything below it) never emits these;
## the board/UI does, as it replays a turn.
##
## KEYBOARD (spec 15.9)
## This node also owns the keyboard part of the InputMap, so project.godot
## does not list the game actions. The keys come from the player's bindings,
## `key_bindings` (SettingsManager.key_bindings; rules in
## src/systems/key_bindings.gd). register_input_actions() copies them into
## the InputMap at startup and again after every change of the bindings:
##   - the game actions (rotate_operator, start_pulse, ...) are created here;
##   - the built-in ui_up / ui_down / ui_left / ui_right / ui_accept /
##     ui_cancel keep their fixed keys (arrows, Enter, Space, Escape) and get
##     the player's keys added, so W A S D move wherever the arrows move;
##   - every key added here is a physical keycode (layout independent).
## While a text field (LineEdit, TextEdit) has the keyboard focus only the
## fixed keys stay in the InputMap, so no binding can swallow what is typed.
##
## For hints: key_label(&"rotate_operator") -> "R" and
## key_text(&"remove_operator") -> "X, Delete or Backspace" name the current
## keys; key_bindings_changed tells when to rebuild a hint.

## Ask Main to switch screens. `screen` is one of &"title", &"level_select",
## &"game", &"level_complete", &"settings". `params` is passed to the new
## screen's setup(params):
##   &"game"            {level_number: int}
##   &"level_complete"  {level_number, outcome: StringName, score, stars,
##                       best_score, summary: Dictionary, and optionally
##                       analysis, timing, rewinds_used: see level_complete.gd}
##   &"settings"        {return_to: StringName, return_params: Dictionary}
signal navigate(screen: StringName, params: Dictionary)

## A level has been loaded and its GameSession created (`session` is a
## GameSession; current_session is already set). Also when the board plans
## again on a new GameSession after a miss on a pieces level (GameBoard
## RETRY): a new try of the same level.
signal level_started(session: RefCounted)

## The player placed an operator. `op_type` is GameTypes.OpType.
signal operator_placed(op_type: int, pos: Vector2i)
## The player removed the operator on `pos`.
signal operator_removed(pos: Vector2i)
## The player rotated the operator on `pos`.
signal operator_rotated(pos: Vector2i)
## A placement (or move) on `pos` was refused.
signal placement_rejected(pos: Vector2i)

## The player triggered the pulse for turn `turn` (0-based).
signal pulse_started(turn: int)
## The player rewound to the planning of wave `turn` (0-based; spec 15.19).
## `to_first` is true for "back to wave 1". current_session is already the
## rebuilt GameSession: the board replaces the session on a rewind, so
## listeners that keep a session must read current_session again.
signal wave_rewound(turn: int, to_first: bool)
## Emitted by the board for each simulation event as it is replayed. `event`
## is one event Dictionary from TurnResult.steps (see turn_result.gd); the
## events a skip catches up in one frame are copies with "skipped": true
## (AudioManager and Haptics stay quiet for them).
signal cascade_event(event: Dictionary)
## The replay of a turn has finished. `result` is the TurnResult.
signal turn_finished(result: RefCounted)
## The level is over and the replay has finished. `summary` is
## GameSession.get_summary() plus "timing" (WaveClock.summary()),
## "rewinds_used", "attempt_no" (SaveManager's count of finished attempts at
## the level, this one included), "first_win" (true when this attempt is the
## level's first win) and "attempt_record" (GameSession.get_attempt_record()),
## for the play report (spec 15.21), and the path of the attempt (spec 15.28):
## "actions" (ActionLog.events(): every board action as a timed event),
## "actions_overflow" (ActionLog.overflow(): events not kept, per kind) and
## "context" ({lang, form, compact, font_scale, touch_only, reduced_motion,
## timer, tutorial}: the interface when the attempt ended, in fixed words).
signal level_finished(summary: Dictionary)
## The player left an unfinished level for the menu (or another level was
## loaded on the board) after doing something on it (spec 15.28: the action
## log holds a player action; a level that was only looked at emits nothing).
## `summary` is GameSession.get_summary() with the same extras as
## level_finished, "outcome" &"incomplete", "first_win" false and "attempt_no"
## the number the try would have had (SaveManager.get_attempts() + 1): nothing
## is saved or counted, and it is not an attempt in the save. Emitted once
## per visit, never after level_finished.
signal level_left(summary: Dictionary)

## A UI control was activated (button click sound).
signal ui_pressed()
## Keyboard/gamepad focus moved to another control (focus tick sound).
signal ui_focus_moved()

## Ask the accessibility layer to announce `text` to screen readers.
signal announce(text: String)

## The player's key bindings changed and the InputMap already follows them.
## `action` is the action that changed, &"" for several.
signal key_bindings_changed(action: StringName)

const KeyBindings := preload("res://src/systems/key_bindings.gd")

## The GameSession being played, or null outside the game screen.
var current_session: RefCounted = null
## The game board node, or null outside the game screen.
var current_board: Node = null
## The bindings the InputMap follows: SettingsManager's once this node is in
## the tree next to it, a private set of defaults before that and in tests.
var key_bindings: KeyBindings = KeyBindings.new()

## True while a text field has the keyboard focus (custom keys are out of
## the InputMap then).
var _typing: bool = false
## True when this node installed the layout translator (desktop builds).
var _owns_translator: bool = false


func _init() -> void:
	key_bindings.changed.connect(_on_bindings_changed)


func _ready() -> void:
	var settings: Node = get_node_or_null(^"/root/SettingsManager")
	if settings != null:
		var theirs: KeyBindings = settings.get(&"key_bindings") as KeyBindings
		if theirs != null and theirs != key_bindings:
			key_bindings.changed.disconnect(_on_bindings_changed)
			key_bindings = theirs
			key_bindings.changed.connect(_on_bindings_changed)
	_setup_layout_labels()
	register_input_actions()
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


func _exit_tree() -> void:
	if _owns_translator:
		_owns_translator = false
		KeyBindings.set_layout_translator(Callable())


func _input(event: InputEvent) -> void:
	# gui_focus_changed does not fire when focus is released to nothing, so
	# the typing state is checked again before each key is acted on.
	if event is InputEventKey:
		_set_typing(_is_text_field(get_viewport().gui_get_focus_owner()))


## Makes the keyboard part of the InputMap match `key_bindings`: creates the
## actions that are missing, removes every key that is neither a fixed key
## nor a current custom key, and adds the keys that are missing (as physical
## keycodes). Events that are not keys (gamepad, mouse) are left alone. Safe
## to call any number of times.
func register_input_actions() -> void:
	for action: StringName in KeyBindings.action_ids():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var fixed: Array[Key] = KeyBindings.fixed_keys(action)
		var wanted: Array[Key] = fixed.duplicate()
		if not _typing:
			wanted = key_bindings.all_keys(action)
		var present: Array[Key] = []
		for event: InputEvent in InputMap.action_get_events(action):
			var key_event: InputEventKey = event as InputEventKey
			if key_event == null:
				continue
			var keycode: Key = _event_key(key_event)
			if wanted.has(keycode) and not present.has(keycode):
				present.append(keycode)
			else:
				InputMap.action_erase_event(action, key_event)
		# Fixed keys first, then the custom ones in the player's order.
		for keycode: Key in wanted:
			if present.has(keycode):
				continue
			var added: InputEventKey = InputEventKey.new()
			added.physical_keycode = keycode
			InputMap.action_add_event(action, added)


## The key to show for `action` right now ("R"); "" when it has no key.
func key_label(action: StringName) -> String:
	return key_bindings.label_for(action)


## Every key of `action` right now as text ("X, Delete or Backspace"); ""
## when it has no key.
func key_text(action: StringName) -> String:
	return key_bindings.describe(action)


## True while a text field has the keyboard focus and only the fixed keys
## are active.
func is_typing() -> bool:
	return _typing


func _on_bindings_changed(action: StringName) -> void:
	register_input_actions()
	key_bindings_changed.emit(action)


func _on_focus_changed(control: Control) -> void:
	_set_typing(_is_text_field(control))


func _set_typing(typing: bool) -> void:
	if typing == _typing:
		return
	_typing = typing
	register_input_actions()


static func _is_text_field(control: Control) -> bool:
	return control is LineEdit or control is TextEdit


## The key an InputMap event stands for (the built-in ui_* events carry a
## keycode, the ones added here a physical keycode).
static func _event_key(event: InputEventKey) -> Key:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode


## On desktop the hints name the key that is printed at a physical position
## on the player's layout (the key at the W position reads "Z" on AZERTY).
## Browsers and the headless display cannot tell, so there the US name is
## shown.
func _setup_layout_labels() -> void:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	if not (OS.has_feature("windows") or OS.has_feature("macos") or OS.has_feature("linuxbsd")):
		return
	# A plain method reference, and cleared again in _exit_tree(): a script
	# lambda kept in KeyBindings' static storage outlives the script language
	# at shutdown and aborts the process on exit (seen on macOS).
	KeyBindings.set_layout_translator(Callable(DisplayServer, &"keyboard_get_keycode_from_physical"))
	_owns_translator = true


## Convenience: emits navigate(screen, params).
func go_to(screen: StringName, params: Dictionary = {}) -> void:
	navigate.emit(screen, params)
