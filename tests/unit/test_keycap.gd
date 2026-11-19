extends "res://tests/test_base.gd"
## Keycap (src/ui/keycap.gd): the token parser, the plain text screen readers
## get, the cap size, the keycap face (bundled JetBrains Mono Bold) and keycaps on
## buttons and in rich text. Uses the default bindings (KeyBindings.active()
## without the SettingsManager autoload); nothing is stored.

const Keycap := preload("res://src/ui/keycap.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")


func after_each() -> void:
	KeyHints.touch_override = -1
	(KeyHints.shared() as KeyHints).reset()


## Hides the key hints as on a touch phone (KeyHints, spec 15.23).
func _hide_hints() -> void:
	(KeyHints.shared() as KeyHints).reset()
	KeyHints.touch_override = 1


func test_split_reads_key_tokens() -> void:
	var parts: Array[Dictionary] = Keycap.split("Press {key:rotate_operator} now")
	assert_eq(parts.size(), 3)
	assert_eq(parts[0]["kind"], &"text")
	assert_eq(parts[0]["text"], "Press ")
	assert_eq(parts[1]["kind"], &"keys")
	assert_eq(parts[1]["keys"], PackedStringArray([KeyBindings.label(KeyBindings.ROTATE)]))
	assert_eq(parts[2]["text"], " now")


func test_split_lists_every_key_of_keys_token() -> void:
	var parts: Array[Dictionary] = Keycap.split("{keys:remove_operator}")
	assert_eq(parts.size(), 1)
	assert_eq(parts[0]["keys"], KeyBindings.active().labels_for(KeyBindings.REMOVE))
	assert_true((parts[0]["keys"] as PackedStringArray).size() > 1, "Remove has several default keys")


func test_split_cap_token_is_a_literal_key() -> void:
	var parts: Array[Dictionary] = Keycap.split("{cap:Escape} cancels")
	assert_eq(parts[0]["keys"], PackedStringArray(["Escape"]))
	assert_eq(parts[1]["text"], " cancels")


func test_split_leaves_unknown_tokens_and_stray_braces_as_text() -> void:
	var parts: Array[Dictionary] = Keycap.split("a {key:no_such_action} b {oops")
	assert_eq(parts.size(), 1)
	assert_eq(parts[0]["kind"], &"text")
	assert_eq(parts[0]["text"], "a {key:no_such_action} b {oops")


func test_plain_text_writes_keys_out() -> void:
	var text: String = "Press {key:rotate_operator}, or {keys:remove_operator}."
	var expected: String = "Press %s, or %s." % [KeyBindings.label(KeyBindings.ROTATE), KeyBindings.keys_text(KeyBindings.REMOVE)]
	assert_eq(Keycap.plain_text(text), expected)
	assert_eq(Keycap.plain_text(text), KeyBindings.active().expand(text), "the same as the level-text expansion")


func test_cap_token_round_trips_and_refuses_braces() -> void:
	assert_eq(Keycap.cap_token("W"), "{cap:W}")
	assert_eq(Keycap.plain_text(Keycap.cap_token("Up arrow") + " (always)"), "Up arrow (always)")
	assert_eq(Keycap.cap_token("}"), "}", "a brace cannot be inside a token")
	assert_eq(Keycap.cap_token(""), "")


func test_spoken_form_is_plain_text() -> void:
	assert_eq(Keycap.spoken("Rotate", "R"), "Rotate, key R")
	assert_eq(Keycap.spoken("Pulse", ""), "Pulse")


func test_cap_size_is_padded_and_never_narrower_than_tall() -> void:
	var one: Vector2 = Keycap.cap_size("R", 14)
	var long: Vector2 = Keycap.cap_size("Backspace", 14)
	assert_eq(one.y, roundf(14.0 * 1.6) + 2.0)
	assert_true(one.x >= one.y, "a one-letter cap is at least square")
	assert_true(long.x > one.x, "a longer name makes a wider cap")
	assert_true(Keycap.cap_size("R", 28).y > one.y, "the cap grows with the font")


func test_keycap_face_is_bundled_bold_mono_and_differs_from_the_label_font() -> void:
	var face: FontVariation = Keycap.font() as FontVariation
	assert_not_null(face)
	assert_true(face.spacing_glyph > 0, "a little wider than plain text")
	assert_eq(face.base_font, UiStyle.mono_font(UiStyle.WEIGHT_BOLD), "JetBrains Mono Bold, the same on the web")
	var base: FontVariation = face.base_font as FontVariation
	assert_not_null(base, "a weight variation of the bundled font")
	assert_eq(base.variation_opentype.get(UiStyle.weight_tag(), 0), 700, "weight keyed by the integer wght tag")
	assert_true(base.base_font != (UiStyle.font() as FontVariation).base_font, "not the label face")
	var mono_width: float = face.get_string_size("ii", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16).x
	var mono_wide: float = face.get_string_size("MM", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16).x
	assert_near(mono_width, mono_wide, "monospace: i and M take the same width", 0.5)


func test_keycap_texture_sizes_itself() -> void:
	var cap: Keycap = Keycap.for_key("Space", 14)
	assert_eq(cap.key_text, "Space")
	assert_eq(cap.font_pixels(), ThemePalette.font_size(14))
	assert_eq(Vector2(cap.get_width(), cap.get_height()), Keycap.cap_size("Space", cap.font_pixels()).ceil())
	var empty: Keycap = Keycap.for_key("", 14)
	assert_eq(empty.get_width(), 0, "no key, no cap")


func test_keycap_for_action_shows_the_bound_key() -> void:
	var cap: Keycap = Keycap.for_action(KeyBindings.ROTATE)
	assert_eq(cap.key_text, KeyBindings.label(KeyBindings.ROTATE))


func test_button_key_is_an_icon_and_text_stays_plain() -> void:
	var button: Button = Keycap.make_button("Rotate", "Rotate", "Shortcut: R.", 18)
	var cap: Keycap = Keycap.set_button_key(button, "R")
	assert_eq(button.text, "Rotate")
	assert_true(button.icon == cap)
	assert_eq(Keycap.key_of(button), "R")
	assert_eq(button.icon_alignment, HORIZONTAL_ALIGNMENT_RIGHT)
	assert_true(Keycap.set_button_key(button, "Q") == cap, "the keycap is reused")
	assert_eq(Keycap.key_of(button), "Q")
	assert_null(Keycap.set_button_key(button, ""))
	assert_null(button.icon)
	assert_eq(Keycap.key_of(button), "")
	button.free()


func test_tooltip_keeps_plain_text_and_draws_tokens() -> void:
	var button: Button = Keycap.make_button("Rotate")
	Keycap.set_tooltip(button, "Turns it. Shortcut: R.", "Turns it. Shortcut: {keys:rotate_operator}.")
	assert_eq(button.tooltip_text, "Turns it. Shortcut: R.")
	var tip: Control = Keycap.make_tooltip(button, button.tooltip_text)
	assert_true(tip is RichTextLabel, "a keycap tooltip")
	assert_eq(tip.accessibility_name, "Turns it. Shortcut: %s." % KeyBindings.keys_text(KeyBindings.ROTATE))
	tip.free()
	Keycap.set_tooltip(button, "Plain.", "")
	assert_null(Keycap.make_tooltip(button, "Plain."), "no tokens: the default tooltip")
	button.free()


func test_rich_text_reads_as_plain_text() -> void:
	var label: RichTextLabel = Keycap.make_rich_label(16)
	Keycap.fill_rich_text(label, "Press {cap:Space} or {key:rotate_operator}.")
	assert_eq(label.accessibility_name, "Press Space or %s." % KeyBindings.label(KeyBindings.ROTATE))
	assert_eq(label.get_meta(&"keycap_text"), "Press {cap:Space} or {key:rotate_operator}.")
	assert_eq(label.focus_mode, Control.FOCUS_NONE)
	label.free()


func test_touch_only_button_shows_no_cap_and_gets_it_back_on_a_key() -> void:
	_hide_hints()
	var button: Button = Keycap.make_button("Rotate", "Rotate", "Shortcut: R.", 18)
	var plain: float = button.get_combined_minimum_size().x
	var cap: Keycap = Keycap.set_button_key(button, "R")
	assert_not_null(cap, "the cap is kept for later")
	assert_null(button.icon, "no cap while the hints are hidden")
	assert_eq(Keycap.key_of(button), "")
	assert_eq(button.get_combined_minimum_size().x, plain, "measures as its plain text")
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	(KeyHints.shared() as KeyHints).feed(key)
	assert_true(button.icon == cap, "a key press puts the cap back")
	assert_eq(Keycap.key_of(button), "R")
	(KeyHints.shared() as KeyHints).reset()
	assert_null(button.icon, "hidden again after a reset")
	button.free()


func test_touch_only_rich_text_keeps_words_and_spoken_keys() -> void:
	_hide_hints()
	var label: RichTextLabel = Keycap.make_rich_label(16)
	Keycap.fill_rich_text(label, "Press {cap:Space} or {keys:remove_operator}.")
	assert_eq(label.get_parsed_text(), "Press  or .", "words only, no caps")
	assert_eq(label.accessibility_name, "Press Space or %s." % KeyBindings.keys_text(KeyBindings.REMOVE), "screen readers keep the keys")
	label.free()


func test_touch_only_tooltip_is_the_plain_one() -> void:
	_hide_hints()
	var button: Button = Keycap.make_button("Rotate")
	Keycap.set_tooltip(button, "Turns it.", "Turns it. Shortcut: {keys:rotate_operator}.")
	assert_null(Keycap.make_tooltip(button, button.tooltip_text), "no keycap tooltip")
	button.free()


func test_touch_only_draw_cap_draws_nothing_and_comes_back_on_a_key() -> void:
	var canvas: RID = RenderingServer.canvas_item_create()
	var rect: Rect2 = Rect2(Vector2.ZERO, Keycap.cap_size("R", 14))
	assert_true(Keycap.draw_cap(canvas, rect, "R", 14), "draws on a desktop")
	_hide_hints()
	assert_false(Keycap.draw_cap(canvas, rect, "R", 14), "draws nothing while the hints are hidden")
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	(KeyHints.shared() as KeyHints).feed(key)
	assert_true(Keycap.draw_cap(canvas, rect, "R", 14), "draws again after a key press")
	RenderingServer.free_rid(canvas)
