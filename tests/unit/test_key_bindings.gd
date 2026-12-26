extends "res://tests/test_base.gd"
## KeyBindings (src/systems/key_bindings.gd, spec 15.9): defaults, key names,
## rebinding rules, conflicts, reserved keys, reset, plain-data round trip and
## defensive loading. Every test works on its own KeyBindings.new(); the live
## instance (KeyBindings.active()) is never changed, so the player's settings
## cannot be touched from here.

const KeyBindings := preload("res://src/systems/key_bindings.gd")

var _changes: Array[StringName] = []


func after_each() -> void:
	KeyBindings.set_layout_translator(Callable())


func _watched() -> KeyBindings:
	var bindings: KeyBindings = KeyBindings.new()
	bindings.changed.connect(func(action: StringName) -> void: _changes.append(action))
	return bindings


## Every key must trigger at most one action, fixed keys included.
func _assert_unambiguous(bindings: KeyBindings, where: String) -> void:
	var owners: Dictionary = {}
	for action: StringName in KeyBindings.action_ids():
		for key: Key in bindings.all_keys(action):
			if owners.has(key):
				fail("%s: %s triggers both %s and %s" % [where, KeyBindings.key_label(key), owners[key], action])
				return
			owners[key] = action
	assert_true(true)


# --- the action list and its defaults -----------------------------------------

func test_action_list() -> void:
	var ids: Array[StringName] = KeyBindings.action_ids()
	assert_eq(ids, [
		&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"ui_cancel",
		&"select_op_1", &"select_op_2", &"select_op_3", &"select_op_4",
		&"rotate_operator", &"remove_operator", &"start_pulse", &"show_hint", &"restart_level",
		&"rewind_wave", &"open_tutorial",
	])
	for action: StringName in ids:
		assert_true(KeyBindings.has_action(action), str(action))
		assert_false(KeyBindings.action_name(action).is_empty(), "%s has a name" % action)
	assert_eq(KeyBindings.action_name(KeyBindings.ROTATE), "Rotate piece")
	assert_eq(KeyBindings.action_name(KeyBindings.MOVE_UP), "Move up")
	assert_eq(KeyBindings.action_name(KeyBindings.TUTORIAL), "Open tutorial")
	assert_eq(KeyBindings.default_keys(KeyBindings.TUTORIAL), [KEY_T] as Array[Key], "spec 15.30: T opens the tutorial")
	assert_false(KeyBindings.has_action(&"no_such_action"))
	assert_eq(KeyBindings.action_name(&"no_such_action"), "")


func test_wasd_are_the_default_movement_keys_next_to_the_arrows() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	assert_eq(bindings.custom_keys(KeyBindings.MOVE_UP), [KEY_W])
	assert_eq(bindings.custom_keys(KeyBindings.MOVE_LEFT), [KEY_A])
	assert_eq(bindings.custom_keys(KeyBindings.MOVE_DOWN), [KEY_S])
	assert_eq(bindings.custom_keys(KeyBindings.MOVE_RIGHT), [KEY_D])
	assert_eq(bindings.all_keys(KeyBindings.MOVE_UP), [KEY_UP, KEY_W])
	assert_eq(bindings.all_keys(KeyBindings.MOVE_DOWN), [KEY_DOWN, KEY_S])
	assert_eq(bindings.all_keys(KeyBindings.MOVE_LEFT), [KEY_LEFT, KEY_A])
	assert_eq(bindings.all_keys(KeyBindings.MOVE_RIGHT), [KEY_RIGHT, KEY_D])


func test_default_game_keys_are_unchanged() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [KEY_R])
	assert_eq(bindings.custom_keys(KeyBindings.PULSE), [KEY_P])
	assert_eq(bindings.custom_keys(KeyBindings.REMOVE), [KEY_X, KEY_DELETE, KEY_BACKSPACE])
	assert_eq(bindings.custom_keys(KeyBindings.SELECT_OP_1), [KEY_1])
	assert_eq(bindings.custom_keys(KeyBindings.SELECT_OP_4), [KEY_4])
	assert_eq(bindings.custom_keys(KeyBindings.HINT), [KEY_H])
	assert_eq(bindings.custom_keys(KeyBindings.RESTART), [KEY_F5])
	assert_eq(bindings.all_keys(KeyBindings.ACCEPT), [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])
	assert_eq(bindings.all_keys(KeyBindings.BACK), [KEY_ESCAPE])
	assert_true(bindings.is_all_default())


func test_defaults_are_unambiguous_and_never_reserved() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	_assert_unambiguous(bindings, "defaults")
	for action: StringName in KeyBindings.action_ids():
		var defaults: Array[Key] = KeyBindings.default_keys(action)
		assert_true(defaults.size() <= KeyBindings.MAX_KEYS, "%s has at most MAX_KEYS defaults" % action)
		for key: Key in defaults:
			assert_eq(KeyBindings.reserved_reason(key), "", "%s default %s" % [action, KeyBindings.key_label(key)])


func test_returned_key_lists_are_copies() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	var keys: Array[Key] = bindings.custom_keys(KeyBindings.ROTATE)
	keys.append(KEY_Q)
	var fixed: Array[Key] = KeyBindings.fixed_keys(KeyBindings.MOVE_UP)
	fixed.clear()
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [KEY_R])
	assert_eq(KeyBindings.fixed_keys(KeyBindings.MOVE_UP), [KEY_UP])


# --- key names -----------------------------------------------------------------

func test_key_labels() -> void:
	assert_eq(KeyBindings.key_label(KEY_W), "W")
	assert_eq(KeyBindings.key_label(KEY_5), "5")
	assert_eq(KeyBindings.key_label(KEY_UP), "Up arrow")
	assert_eq(KeyBindings.key_label(KEY_LEFT), "Left arrow")
	assert_eq(KeyBindings.key_label(KEY_SPACE), "Space")
	assert_eq(KeyBindings.key_label(KEY_ENTER), "Enter")
	assert_eq(KeyBindings.key_label(KEY_ESCAPE), "Escape")
	assert_eq(KeyBindings.key_label(KEY_DELETE), "Delete")
	assert_eq(KeyBindings.key_label(KEY_BACKSPACE), "Backspace")
	assert_eq(KeyBindings.key_label(KEY_F5), "F5")
	assert_eq(KeyBindings.key_label(KEY_F12), "F12")
	assert_eq(KeyBindings.key_label(KEY_KP_3), "Keypad 3")
	assert_eq(KeyBindings.key_label(KEY_COMMA), "Comma")
	assert_eq(KeyBindings.key_label(KEY_PAGEUP), "Page Up")


func test_key_label_is_never_empty() -> void:
	for code: int in [0, -5, 97, 12345, KEY_SPECIAL, 999999999, KEY_UNKNOWN]:
		assert_false(KeyBindings.key_label(code as Key).is_empty(), "label of %d" % code)
	assert_eq(KeyBindings.key_label(999999999 as Key), "Key 999999999")


## Every key a player can bind or a layout can bring in has a name of the
## game (KEY_NAMES / KEY_WORDS / the patterns), never the engine's English
## one ("Exclam", "QuoteDbl", "VolumeUp", "Launch0") or a broken character.
func test_key_label_never_uses_engine_names() -> void:
	assert_eq(KeyBindings.key_label(KEY_AMPERSAND), "Ampersand")
	assert_eq(KeyBindings.key_label(KEY_QUOTEDBL), "Quotation mark")
	assert_eq(KeyBindings.key_label(KEY_SECTION), "Section sign")
	assert_eq(KeyBindings.key_label(KEY_VOLUMEUP), "Volume up")
	assert_eq(KeyBindings.key_label(KEY_LAUNCHB), "Launch key B")
	assert_eq(KeyBindings.key_label(0x439 as Key), "й", "a letter of another alphabet is itself")
	var codes: Array[int] = [KEY_YEN, KEY_SECTION]
	for code: int in range(KEY_SPACE, KEY_ASCIITILDE + 1):
		codes.append(code)
	for code: int in range(KEY_SPECIAL, KEY_SPECIAL + 512):
		codes.append(code)
	for code: int in codes:
		if not KeyBindings.is_key_code(code):
			continue
		var label: String = KeyBindings.key_label(code as Key)
		var engine: String = OS.get_keycode_string(code)
		var own: bool = KeyBindings.KEY_NAMES.has(code) or KeyBindings.KEY_WORDS.has(code)
		if engine.length() > 1 and not own and not label.begins_with("Keypad ") \
				and not label.begins_with("Launch key ") and not (label.length() <= 3 and label == engine):
			fail("%d is shown with the engine's name %s" % [code, label])
		assert_false(label.contains("\ufffd"), "label of %d" % code)


func test_key_codes() -> void:
	for code: int in [KEY_W, KEY_1, KEY_SPACE, KEY_COMMA, KEY_F5, KEY_DELETE, KEY_KP_9, KEY_UP]:
		assert_true(KeyBindings.is_key_code(code), KeyBindings.key_label(code as Key))
	for code: int in [0, -1, 97, 122, 31, 127, KEY_SPECIAL, 999999999, KEY_UNKNOWN]:
		assert_false(KeyBindings.is_key_code(code), str(code))


func test_join_labels() -> void:
	assert_eq(KeyBindings.join_labels(PackedStringArray()), "")
	assert_eq(KeyBindings.join_labels(PackedStringArray(["R"])), "R")
	assert_eq(KeyBindings.join_labels(PackedStringArray(["X", "Delete"])), "X or Delete")
	assert_eq(KeyBindings.join_labels(PackedStringArray(["X", "Delete", "Backspace"])), "X, Delete or Backspace")
	assert_eq(KeyBindings.join_labels(PackedStringArray(["W", "S"]), "and"), "W and S")
	assert_eq(KeyBindings.join_labels(PackedStringArray(["Arrow keys", ""])), "Arrow keys", "empty entries are skipped")


func test_labels_of_actions() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	assert_eq(bindings.label_for(KeyBindings.ROTATE), "R")
	assert_eq(bindings.describe(KeyBindings.ROTATE), "R")
	assert_eq(bindings.label_for(KeyBindings.REMOVE), "X")
	assert_eq(bindings.describe(KeyBindings.REMOVE), "X, Delete or Backspace")
	assert_eq(bindings.label_for(KeyBindings.MOVE_UP), "W", "the player's key comes first")
	assert_eq(bindings.describe(KeyBindings.MOVE_UP), "Up arrow or W")
	assert_eq(bindings.label_for(KeyBindings.ACCEPT), "Enter")
	assert_eq(bindings.describe(KeyBindings.ACCEPT), "Enter or Space", "Keypad Enter is not listed")
	assert_eq(bindings.describe(KeyBindings.BACK), "Escape")
	assert_eq(bindings.labels_for(KeyBindings.REMOVE), PackedStringArray(["X", "Delete", "Backspace"]))
	assert_eq(bindings.label_for(&"no_such_action"), "")
	assert_eq(bindings.describe(&"no_such_action"), "")


func test_an_action_without_a_key_has_empty_labels() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	bindings.clear(KeyBindings.ROTATE)
	assert_eq(bindings.label_for(KeyBindings.ROTATE), "")
	assert_eq(bindings.describe(KeyBindings.ROTATE), "")
	bindings.clear(KeyBindings.MOVE_UP)
	assert_eq(bindings.label_for(KeyBindings.MOVE_UP), "Up arrow", "the fixed key is what is left")
	assert_eq(bindings.describe(KeyBindings.MOVE_UP), "Up arrow")


func test_hint_helpers() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	assert_eq(bindings.move_cluster_text(), "W A S D")
	assert_eq(bindings.move_keys_text(), "Arrow keys or W A S D")
	assert_eq(bindings.pair_text(KeyBindings.MOVE_UP, KeyBindings.MOVE_DOWN), "Up arrow and Down arrow (or W and S)")
	assert_eq(bindings.pair_text(KeyBindings.MOVE_LEFT, KeyBindings.MOVE_RIGHT), "Left arrow and Right arrow (or A and D)")
	assert_eq(bindings.select_keys_text(), "1 to 4")
	assert_eq(bindings.describe_fixed(KeyBindings.ACCEPT), "Enter or Space")
	assert_eq(bindings.describe_fixed(KeyBindings.ROTATE), "")

	bindings.rebind(KeyBindings.MOVE_UP, KEY_I)
	bindings.clear(KeyBindings.MOVE_DOWN)
	assert_eq(bindings.move_cluster_text(), "I A D")
	assert_eq(bindings.pair_text(KeyBindings.MOVE_UP, KeyBindings.MOVE_DOWN), "Up arrow and Down arrow (or I)")
	for action: StringName in KeyBindings.MOVE_CLUSTER:
		bindings.clear(action)
	assert_eq(bindings.move_cluster_text(), "")
	assert_eq(bindings.move_keys_text(), "Arrow keys")
	assert_eq(bindings.pair_text(KeyBindings.MOVE_UP, KeyBindings.MOVE_DOWN), "Up arrow and Down arrow")

	bindings.rebind(KeyBindings.SELECT_OP_1, KEY_Q)
	assert_eq(bindings.select_keys_text(), "Q, 2, 3 and 4")
	for action: StringName in KeyBindings.SELECT_OPS:
		bindings.clear(action)
	assert_eq(bindings.select_keys_text(), "")


## Only the pieces the player has: "Press 1 to 4" where the level offers two
## sent the other two keys into a refusal.
func test_the_keys_of_some_pieces() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	var all: Array[int] = [0, 1, 2, 3]
	assert_eq(bindings.select_keys_text(all), "1 to 4")
	assert_eq(bindings.select_keys_text(all, "or"), "1 to 4")
	assert_eq(bindings.select_keys_text([0, 1] as Array[int], "or"), "1 or 2")
	assert_eq(bindings.select_keys_text([1, 2, 3] as Array[int], "or"), "2, 3 or 4")
	assert_eq(bindings.select_keys_text([1, 3] as Array[int]), "2 and 4")
	assert_eq(bindings.select_keys_text([2] as Array[int], "or"), "3")
	assert_eq(bindings.select_keys_text([] as Array[int], "or"), "")
	bindings.rebind(KeyBindings.SELECT_OP_1, KEY_Q)
	assert_eq(bindings.select_keys_text([0, 3] as Array[int], "or"), "Q or 4")
	bindings.clear(KeyBindings.SELECT_OPS[3])
	assert_eq(bindings.select_keys_text([0, 1, 3] as Array[int], "or"), "Q or 2", "a piece with no key has none to name")
	assert_eq(bindings.select_keys_text([0, 3] as Array[int], "or"), "", "'Tap a piece (keys Q)' reads as if Q took either")


## The key line draws them as keycaps: "1-3" only for digits in a row.
func test_the_keys_of_some_pieces_as_keycaps() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	assert_eq(bindings.select_key_tokens([0] as Array[int]), "{key:select_op_1}")
	assert_eq(bindings.select_key_tokens([0, 1] as Array[int]), "{key:select_op_1}-{key:select_op_2}")
	assert_eq(bindings.select_key_tokens([1, 2, 3] as Array[int]), "{key:select_op_2}-{key:select_op_4}")
	assert_eq(bindings.select_key_tokens([0, 3] as Array[int]), "{key:select_op_1} {key:select_op_4}")
	assert_eq(bindings.select_key_tokens([0, 1, 3] as Array[int]), "{key:select_op_1} {key:select_op_2} {key:select_op_4}")
	assert_eq(bindings.select_key_tokens([] as Array[int]), "")
	bindings.rebind(KeyBindings.SELECT_OP_1, KEY_Q)
	assert_eq(bindings.select_key_tokens([0, 1, 2] as Array[int]), "{key:select_op_1} {key:select_op_2} {key:select_op_3}", "Q-3 is no row of keys")
	bindings.clear(KeyBindings.SELECT_OPS[3])
	assert_eq(bindings.select_key_tokens([0, 1, 3] as Array[int]), "{key:select_op_1} {key:select_op_2}", "a piece with no key has none to draw")
	assert_eq(bindings.select_key_tokens([0, 3] as Array[int]), "", "nor is one key drawn for two pieces")


func test_expand_fills_in_key_tokens() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	assert_eq(bindings.expand("Press {key:rotate_operator} to turn it."), "Press R to turn it.")
	assert_eq(bindings.expand("Remove with {keys:remove_operator}."), "Remove with X, Delete or Backspace.")
	assert_eq(bindings.expand("No tokens here."), "No tokens here.")
	assert_eq(bindings.expand("{key:no_such_action} stays"), "{key:no_such_action} stays")
	bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	assert_eq(bindings.expand("Press {key:rotate_operator}."), "Press Q.")
	bindings.clear(KeyBindings.ROTATE)
	assert_eq(bindings.expand("Press {key:rotate_operator}."), "Press %s." % KeyBindings.NO_KEY_TEXT)


func test_unknown_tokens_lists_what_expand_cannot_fill_in() -> void:
	assert_eq(KeyBindings.unknown_tokens("No tokens here."), PackedStringArray())
	assert_eq(KeyBindings.unknown_tokens("Press {key:rotate_operator}, or {keys:remove_operator}."), PackedStringArray())
	assert_eq(KeyBindings.unknown_tokens("Press {key:rotate} or {keys:delete}."), PackedStringArray(["{key:rotate}", "{keys:delete}"]))
	assert_eq(KeyBindings.unknown_tokens("{key:rotate} and again {key:rotate}"), PackedStringArray(["{key:rotate}"]), "each token once")
	assert_eq(KeyBindings.unknown_tokens("{key:} is empty"), PackedStringArray(["{key:}"]))
	assert_eq(KeyBindings.unknown_tokens("Press {key:rotate_operator to turn"), PackedStringArray(["{key:rotate_operator to "]), "no closing brace: its first 24 characters")
	assert_eq(KeyBindings.unknown_tokens("a {keyboard} and {key} are not tokens"), PackedStringArray())
	# Every action id is a valid token, and expand() agrees with the check.
	var bindings: KeyBindings = KeyBindings.new()
	for action: StringName in KeyBindings.action_ids():
		var text: String = "{key:%s} {keys:%s}" % [action, action]
		assert_eq(KeyBindings.unknown_tokens(text), PackedStringArray(), String(action))
		assert_false(bindings.expand(text).contains("{"), String(action))


func test_layout_translator_changes_printable_labels_only() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	# An AZERTY-like layout: the key at the W position is printed "Z".
	KeyBindings.set_layout_translator(func(physical: Key) -> Key:
		return KEY_Z if physical == KEY_W else physical)
	assert_eq(KeyBindings.display_label(KEY_W), "Z")
	assert_eq(bindings.label_for(KeyBindings.MOVE_UP), "Z")
	assert_eq(bindings.describe(KeyBindings.MOVE_UP), "Up arrow or Z")
	assert_eq(KeyBindings.display_label(KEY_UP), "Up arrow", "special keys are not translated")
	assert_eq(KeyBindings.key_label(KEY_W), "W", "key_label itself stays pure")
	assert_eq(bindings.custom_keys(KeyBindings.MOVE_UP), [KEY_W], "the binding is still the physical key")
	KeyBindings.set_layout_translator(Callable())
	assert_eq(bindings.label_for(KeyBindings.MOVE_UP), "W")


# --- rebinding ------------------------------------------------------------------

func test_rebind_replaces_the_keys() -> void:
	var bindings: KeyBindings = _watched()
	var result: KeyBindings.Result = bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	assert_true(result.ok)
	assert_eq(result.code, KeyBindings.CODE_OK)
	assert_eq(result.message, "Rotate piece is now Q.")
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [KEY_Q])
	assert_eq(bindings.action_of(KEY_Q), KeyBindings.ROTATE)
	assert_eq(bindings.action_of(KEY_R), &"", "R is free again")
	assert_eq(_changes, [KeyBindings.ROTATE])
	assert_false(bindings.is_default(KeyBindings.ROTATE))

	result = bindings.rebind(KeyBindings.REMOVE, KEY_DELETE)
	assert_true(result.ok, "one of its own keys may become the only key")
	assert_eq(bindings.custom_keys(KeyBindings.REMOVE), [KEY_DELETE])
	assert_eq(bindings.action_of(KEY_X), &"")


func test_rebind_to_the_same_key_changes_nothing() -> void:
	var bindings: KeyBindings = _watched()
	var result: KeyBindings.Result = bindings.rebind(KeyBindings.ROTATE, KEY_R)
	assert_true(result.ok)
	assert_eq(result.code, KeyBindings.CODE_UNCHANGED)
	assert_eq(result.message, "Rotate piece already uses R.")
	assert_eq(_changes, [])


func test_a_key_of_another_action_is_refused() -> void:
	var bindings: KeyBindings = _watched()
	var before: Dictionary = bindings.to_data()
	var result: KeyBindings.Result = bindings.rebind(KeyBindings.ROTATE, KEY_P)
	assert_false(result.ok)
	assert_eq(result.code, KeyBindings.CODE_CONFLICT)
	assert_eq(result.other_action, KeyBindings.PULSE)
	assert_eq(result.message, "P is already used by Start pulse. Rotate piece is unchanged.")
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [KEY_R], "nothing changed")
	assert_eq(bindings.custom_keys(KeyBindings.PULSE), [KEY_P], "the other action kept its key")
	assert_eq(bindings.to_data(), before)
	assert_eq(_changes, [])

	result = bindings.add_key(KeyBindings.ROTATE, KEY_W)
	assert_false(result.ok)
	assert_eq(result.code, KeyBindings.CODE_CONFLICT)
	assert_eq(result.other_action, KeyBindings.MOVE_UP, "W belongs to Move up by default")
	_assert_unambiguous(bindings, "after refused conflicts")


func test_a_freed_key_can_be_used_elsewhere() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	assert_true(bindings.rebind(KeyBindings.PULSE, KEY_G).ok)
	assert_true(bindings.rebind(KeyBindings.ROTATE, KEY_P).ok, "P is free once Start pulse moved")
	assert_eq(bindings.action_of(KEY_P), KeyBindings.ROTATE)
	_assert_unambiguous(bindings, "after moving P")


func test_reserved_keys_are_refused() -> void:
	var bindings: KeyBindings = _watched()
	var reserved: Array[Key] = [
		KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE,
		KEY_TAB, KEY_BACKTAB, KEY_F1, KEY_F2,
		KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_SCROLLLOCK,
	]
	for key: Key in reserved:
		assert_true(KeyBindings.is_reserved(key), KeyBindings.key_label(key))
		for adding: bool in [false, true]:
			var result: KeyBindings.Result = bindings.add_key(KeyBindings.ROTATE, key) if adding else bindings.rebind(KeyBindings.ROTATE, key)
			assert_false(result.ok, "%s must be refused" % KeyBindings.key_label(key))
			assert_eq(result.code, KeyBindings.CODE_RESERVED)
			assert_false(result.message.is_empty())
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [KEY_R])
	assert_eq(_changes, [])
	assert_eq(KeyBindings.reserved_reason(KEY_UP), "Up arrow always works as Move up and cannot be changed.")
	assert_eq(KeyBindings.reserved_reason(KEY_ESCAPE), "Escape always works as Back and cannot be changed.")
	assert_eq(KeyBindings.reserved_reason(KEY_TAB), "Tab is reserved for moving between groups of controls.")
	assert_eq(KeyBindings.reserved_reason(KEY_F1), "F1 is reserved for the developer tools.")
	assert_eq(KeyBindings.reserved_reason(KEY_SHIFT), "Shift cannot be used on its own.")
	assert_eq(KeyBindings.reserved_reason(KEY_Q), "")
	assert_eq(KeyBindings.reserved_reason(KEY_F5), "", "only F1 and F2 are reserved")


func test_a_fixed_key_cannot_be_given_to_its_own_action_either() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	var result: KeyBindings.Result = bindings.rebind(KeyBindings.MOVE_UP, KEY_UP)
	assert_false(result.ok)
	assert_eq(result.code, KeyBindings.CODE_RESERVED)
	assert_eq(result.other_action, KeyBindings.MOVE_UP)
	assert_eq(bindings.custom_keys(KeyBindings.MOVE_UP), [KEY_W])


func test_invalid_keys_and_unknown_actions_are_refused() -> void:
	var bindings: KeyBindings = _watched()
	for code: int in [0, -3, 97, 999999999, KEY_UNKNOWN]:
		var result: KeyBindings.Result = bindings.rebind(KeyBindings.ROTATE, code as Key)
		assert_false(result.ok, str(code))
		assert_eq(result.code, KeyBindings.CODE_INVALID_KEY)
		assert_eq(result.message, "That key cannot be used.")
	for result: KeyBindings.Result in [
		bindings.rebind(&"no_such_action", KEY_Q), bindings.add_key(&"no_such_action", KEY_Q),
		bindings.clear(&"no_such_action"), bindings.reset_action(&"no_such_action"),
	]:
		assert_false(result.ok)
		assert_eq(result.code, KeyBindings.CODE_UNKNOWN_ACTION)
	assert_eq(_changes, [])
	assert_true(bindings.is_all_default())


func test_check_changes_nothing() -> void:
	var bindings: KeyBindings = _watched()
	assert_true(bindings.check(KeyBindings.ROTATE, KEY_Q).ok)
	assert_false(bindings.check(KeyBindings.ROTATE, KEY_P).ok)
	assert_false(bindings.check(KeyBindings.ROTATE, KEY_R, true).ok, "adding a key it already has")
	assert_true(bindings.check(KeyBindings.ROTATE, KEY_R, false).ok, "replacing with a key it already has")
	assert_true(bindings.is_all_default())
	assert_eq(_changes, [])


func test_add_key() -> void:
	var bindings: KeyBindings = _watched()
	var result: KeyBindings.Result = bindings.add_key(KeyBindings.ROTATE, KEY_Q)
	assert_true(result.ok)
	assert_eq(result.message, "Rotate piece is now R or Q.")
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [KEY_R, KEY_Q])
	assert_eq(_changes, [KeyBindings.ROTATE])

	result = bindings.add_key(KeyBindings.ROTATE, KEY_Q)
	assert_false(result.ok)
	assert_eq(result.code, KeyBindings.CODE_DUPLICATE)
	assert_eq(result.message, "Q is already a key for Rotate piece.")

	assert_true(bindings.add_key(KeyBindings.ROTATE, KEY_E).ok)
	result = bindings.add_key(KeyBindings.ROTATE, KEY_O)
	assert_false(result.ok)
	assert_eq(result.code, KeyBindings.CODE_FULL)
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [KEY_R, KEY_Q, KEY_E])

	result = bindings.add_key(KeyBindings.MOVE_UP, KEY_I)
	assert_eq(result.message, "Move up is now Up arrow, W or I.")
	_assert_unambiguous(bindings, "after adding keys")


func test_clear() -> void:
	var bindings: KeyBindings = _watched()
	var result: KeyBindings.Result = bindings.clear(KeyBindings.ROTATE)
	assert_true(result.ok)
	assert_eq(result.message, "Rotate piece has no key now.")
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [])
	assert_eq(bindings.all_keys(KeyBindings.ROTATE), [])
	result = bindings.clear(KeyBindings.ROTATE)
	assert_eq(result.code, KeyBindings.CODE_UNCHANGED)
	assert_eq(result.message, "Rotate piece has no key to clear.")

	result = bindings.clear(KeyBindings.MOVE_UP)
	assert_eq(result.message, "Move up now only uses Up arrow.")
	assert_eq(bindings.all_keys(KeyBindings.MOVE_UP), [KEY_UP])
	result = bindings.clear(KeyBindings.ACCEPT)
	assert_eq(result.code, KeyBindings.CODE_UNCHANGED)
	assert_eq(result.message, "Confirm has no extra key to clear. Enter or Space always works.")
	assert_eq(_changes, [KeyBindings.ROTATE, KeyBindings.MOVE_UP])


func test_reset_action() -> void:
	var bindings: KeyBindings = _watched()
	bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	var result: KeyBindings.Result = bindings.reset_action(KeyBindings.ROTATE)
	assert_true(result.ok)
	assert_eq(result.message, "Rotate piece is back to R.")
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [KEY_R])
	assert_true(bindings.is_all_default())
	assert_eq(_changes, [KeyBindings.ROTATE, KeyBindings.ROTATE])

	result = bindings.reset_action(KeyBindings.ROTATE)
	assert_eq(result.code, KeyBindings.CODE_UNCHANGED)
	assert_eq(result.message, "Rotate piece already uses its default, R.")

	bindings.add_key(KeyBindings.ACCEPT, KEY_E)
	result = bindings.reset_action(KeyBindings.ACCEPT)
	assert_eq(result.message, "Confirm is back to Enter or Space.")
	assert_eq(bindings.custom_keys(KeyBindings.ACCEPT), [])


func test_reset_action_is_refused_while_its_default_is_used_elsewhere() -> void:
	var bindings: KeyBindings = _watched()
	bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	bindings.rebind(KeyBindings.HINT, KEY_R)
	_changes.clear()
	var result: KeyBindings.Result = bindings.reset_action(KeyBindings.ROTATE)
	assert_false(result.ok)
	assert_eq(result.code, KeyBindings.CODE_CONFLICT)
	assert_eq(result.other_action, KeyBindings.HINT)
	assert_eq(result.message, "Cannot reset Rotate piece: R is now used by Show hint. Change Show hint first, or reset all controls.")
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [KEY_Q])
	assert_eq(bindings.custom_keys(KeyBindings.HINT), [KEY_R])
	assert_eq(_changes, [])
	_assert_unambiguous(bindings, "after a refused reset")


func test_reset_all() -> void:
	var bindings: KeyBindings = _watched()
	assert_false(bindings.reset_all(), "nothing to reset")
	assert_eq(_changes, [])
	bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	bindings.rebind(KeyBindings.HINT, KEY_R)
	bindings.clear(KeyBindings.MOVE_UP)
	_changes.clear()
	assert_true(bindings.reset_all())
	assert_true(bindings.is_all_default())
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [KEY_R])
	assert_eq(bindings.custom_keys(KeyBindings.HINT), [KEY_H])
	assert_eq(bindings.custom_keys(KeyBindings.MOVE_UP), [KEY_W])
	assert_eq(_changes, [&""], "one signal for the whole reset")


# --- lockout safety -------------------------------------------------------------

func test_the_fixed_keys_survive_everything() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	for action: StringName in KeyBindings.action_ids():
		bindings.clear(action)
	assert_eq(bindings.all_keys(KeyBindings.MOVE_UP), [KEY_UP])
	assert_eq(bindings.all_keys(KeyBindings.MOVE_DOWN), [KEY_DOWN])
	assert_eq(bindings.all_keys(KeyBindings.MOVE_LEFT), [KEY_LEFT])
	assert_eq(bindings.all_keys(KeyBindings.MOVE_RIGHT), [KEY_RIGHT])
	assert_eq(bindings.all_keys(KeyBindings.ACCEPT), [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])
	assert_eq(bindings.all_keys(KeyBindings.BACK), [KEY_ESCAPE])
	# And no other action can take them over.
	for action: StringName in KeyBindings.action_ids():
		for key: Key in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
			assert_false(bindings.rebind(action, key).ok)
			assert_false(bindings.add_key(action, key).ok)
	assert_eq(bindings.action_of(KEY_ESCAPE), KeyBindings.BACK)
	assert_eq(bindings.action_of(KEY_ENTER), KeyBindings.ACCEPT)


func test_random_edits_never_make_a_key_ambiguous() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20260514
	var ids: Array[StringName] = KeyBindings.action_ids()
	var pool: Array[Key] = [
		KEY_Q, KEY_W, KEY_E, KEY_R, KEY_A, KEY_S, KEY_D, KEY_P, KEY_X, KEY_H, KEY_1, KEY_2, KEY_F5, KEY_F1,
		KEY_UP, KEY_ENTER, KEY_ESCAPE, KEY_SPACE, KEY_TAB, KEY_SHIFT, KEY_DELETE, KEY_COMMA, KEY_KP_5,
	]
	var broken: String = ""
	for step: int in 600:
		var action: StringName = ids[rng.randi_range(0, ids.size() - 1)]
		var key: Key = pool[rng.randi_range(0, pool.size() - 1)]
		match rng.randi_range(0, 4):
			0: bindings.rebind(action, key)
			1: bindings.add_key(action, key)
			2: bindings.clear(action)
			3: bindings.reset_action(action)
			4: bindings.from_data(bindings.to_data())
		var owners: Dictionary = {}
		for id: StringName in ids:
			var keys: Array[Key] = bindings.all_keys(id)
			if bindings.custom_keys(id).size() > KeyBindings.MAX_KEYS and broken.is_empty():
				broken = "step %d: %s has too many keys" % [step, id]
			for owned: Key in keys:
				if owners.has(owned) and broken.is_empty():
					broken = "step %d: %s triggers %s and %s" % [step, KeyBindings.key_label(owned), owners[owned], id]
				owners[owned] = id
		for fixed: Key in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_SPACE, KEY_ESCAPE]:
			if not owners.has(fixed) and broken.is_empty():
				broken = "step %d: %s no longer does anything" % [step, KeyBindings.key_label(fixed)]
	assert_eq(broken, "")


# --- plain data -----------------------------------------------------------------

func test_to_data_holds_only_what_differs_from_the_defaults() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	assert_eq(bindings.to_data(), {})
	bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	bindings.clear(KeyBindings.HINT)
	bindings.add_key(KeyBindings.MOVE_UP, KEY_I)
	assert_eq(bindings.to_data(), {
		"ui_up": [KEY_W, KEY_I],
		"rotate_operator": [KEY_Q],
		"show_hint": [],
	})
	bindings.reset_action(KeyBindings.ROTATE)
	assert_false(bindings.to_data().has("rotate_operator"))


func test_round_trip() -> void:
	var first: KeyBindings = KeyBindings.new()
	first.rebind(KeyBindings.ROTATE, KEY_Q)
	first.rebind(KeyBindings.HINT, KEY_R)
	first.clear(KeyBindings.MOVE_LEFT)
	first.add_key(KeyBindings.ACCEPT, KEY_E)
	var second: KeyBindings = KeyBindings.new()
	var warnings: PackedStringArray = second.from_data(first.to_data())
	assert_eq(warnings, PackedStringArray())
	for action: StringName in KeyBindings.action_ids():
		assert_eq(second.custom_keys(action), first.custom_keys(action), str(action))
	assert_eq(second.to_data(), first.to_data())
	# Through JSON, where every number comes back as a float.
	var parsed: Variant = JSON.parse_string(JSON.stringify(first.to_data()))
	var third: KeyBindings = KeyBindings.new()
	assert_eq(third.from_data(parsed), PackedStringArray())
	assert_eq(third.to_data(), first.to_data())


func test_from_data_replaces_what_was_there() -> void:
	var bindings: KeyBindings = _watched()
	bindings.rebind(KeyBindings.ROTATE, KEY_Q)
	_changes.clear()
	bindings.from_data({"show_hint": [KEY_G]})
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [KEY_R], "not mentioned: back to the default")
	assert_eq(bindings.custom_keys(KeyBindings.HINT), [KEY_G])
	assert_eq(_changes, [&""])
	_changes.clear()
	bindings.from_data({"show_hint": [KEY_G]})
	assert_eq(_changes, [], "no signal when nothing changed")
	bindings.from_data({})
	assert_true(bindings.is_all_default())
	assert_eq(_changes, [&""])


func test_from_data_survives_garbage() -> void:
	for junk: Variant in [null, 5, "controls", [1, 2, 3], 3.5, true, Vector2(1, 2), PackedInt32Array([81])]:
		var bindings: KeyBindings = KeyBindings.new()
		bindings.rebind(KeyBindings.ROTATE, KEY_Q)
		var warnings: PackedStringArray = bindings.from_data(junk)
		assert_true(bindings.is_all_default(), "defaults after %s" % str(junk))
		assert_eq(warnings.size(), 0 if junk == null else 1, "warnings for %s" % str(junk))


func test_from_data_drops_bad_entries_and_says_so() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	var warnings: PackedStringArray = bindings.from_data({
		"no_such_action": [KEY_Q],
		12: [KEY_Q],
		"rotate_operator": "Q",
		"show_hint": [KEY_G, "banana", null, 97, 999999999, -4, 2.5, KEY_G],
		"start_pulse": [KEY_UP, KEY_TAB, KEY_F1, KEY_SHIFT, KEY_ENTER, KEY_ESCAPE],
		"restart_level": [KEY_F6, KEY_F7, KEY_F8, KEY_F9],
	})
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [KEY_R], "not a list: the default")
	assert_eq(bindings.custom_keys(KeyBindings.HINT), [KEY_G], "only the real key is kept")
	assert_eq(bindings.custom_keys(KeyBindings.PULSE), [], "every entry was reserved")
	assert_eq(bindings.custom_keys(KeyBindings.RESTART), [KEY_F6, KEY_F7, KEY_F8], "at most MAX_KEYS")
	assert_eq(bindings.custom_keys(KeyBindings.MOVE_UP), [KEY_W], "untouched actions keep their defaults")
	assert_any_contains(warnings, "unknown action 'no_such_action'")
	assert_any_contains(warnings, "unknown action '12'")
	assert_any_contains(warnings, "rotate_operator: expected a list")
	assert_any_contains(warnings, "show_hint: 'banana' is not a key")
	assert_any_contains(warnings, "show_hint: 97 is not a key")
	assert_any_contains(warnings, "show_hint: 999999999 is not a key")
	assert_any_contains(warnings, "start_pulse: Up arrow is reserved")
	assert_any_contains(warnings, "start_pulse: Tab is reserved")
	assert_any_contains(warnings, "start_pulse: Escape is reserved")
	assert_any_contains(warnings, "restart_level: more than 3 keys")
	_assert_unambiguous(bindings, "after loading bad entries")


func test_from_data_never_loads_a_key_twice() -> void:
	var bindings: KeyBindings = KeyBindings.new()
	# Both want Q: the action that comes first in the action list keeps it,
	# whatever the order of the file.
	var warnings: PackedStringArray = bindings.from_data({"show_hint": [KEY_Q], "rotate_operator": [KEY_Q]})
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [KEY_Q])
	assert_eq(bindings.custom_keys(KeyBindings.HINT), [])
	assert_any_contains(warnings, "show_hint: Q is already used by rotate_operator")
	_assert_unambiguous(bindings, "duplicate in the file")

	# A stored key that is the default of an action the file does not mention:
	# the stored one wins and the default is left out.
	warnings = bindings.from_data({"show_hint": [KEY_R]})
	assert_eq(bindings.custom_keys(KeyBindings.HINT), [KEY_R])
	assert_eq(bindings.custom_keys(KeyBindings.ROTATE), [])
	assert_any_contains(warnings, "rotate_operator: its default R is used by show_hint")
	_assert_unambiguous(bindings, "stored key equal to another default")


# --- the live instance ----------------------------------------------------------

func test_static_shortcuts_read_the_active_instance() -> void:
	var previous: KeyBindings = KeyBindings.active()
	var mine: KeyBindings = KeyBindings.new()
	mine.rebind(KeyBindings.ROTATE, KEY_Q)
	KeyBindings.set_active(mine)
	assert_eq(KeyBindings.active(), mine)
	assert_eq(KeyBindings.label(KeyBindings.ROTATE), "Q")
	assert_eq(KeyBindings.keys_text(KeyBindings.REMOVE), "X, Delete or Backspace")
	mine.clear(KeyBindings.ROTATE)
	assert_eq(KeyBindings.label(KeyBindings.ROTATE), "")
	assert_eq(KeyBindings.keys_text(KeyBindings.ROTATE), "")
	KeyBindings.set_active(null)
	assert_not_null(KeyBindings.active(), "there is always an instance")
	assert_eq(KeyBindings.label(KeyBindings.ROTATE), "R")
	KeyBindings.set_active(previous)
