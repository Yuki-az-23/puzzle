extends Texture2D
## Keycap: a key name drawn as a small key cap, the one look every on-screen
## key hint uses (spec 14: a hint is never colour alone).
##
##     const Keycap := preload("res://src/ui/keycap.gd")
##
## THE LOOK
##   A chamfered box (ChamferStyleBox, small 45-degree cuts) with an outline
##   and a raised bottom edge, holding the key name in the keycap face:
##   font(), JetBrains Mono Bold (UiStyle.mono_font(700), bundled, so it is
##   the same on every platform, the web included) with a little extra letter
##   spacing, so the key reads differently from the Space Grotesk label next
##   to it. The size follows the font scale (ThemePalette.font_size), the
##   colours follow high contrast (UiStyle tokens surface.hover / text.primary;
##   a black cap with a 2 px outline in high contrast).
##
## AS A TEXTURE (this script)
##   A Keycap is a Texture2D that draws itself, so it works as a Button icon
##   and as an inline image of a RichTextLabel. It draws the key of `action`
##   as it is bound right now (KeyBindings.label), or `fixed_text` for a key
##   that is not an action of its own (the Space that skips a replay). It
##   re-reads the binding and the settings by itself when SettingsManager
##   emits key_bindings_changed or setting_changed, and emits `changed`, so a
##   Button that shows it relayouts on its own.
##       Keycap.for_action(KeyBindings.ROTATE)         # follows the binding
##       Keycap.for_key(KeyBindings.display_label(KEY_SPACE))
##
## BUTTONS: "Rotate [ R ]"
##   set_button_key(button, key_text) puts a keycap after the button's text
##   (icon on the right; "" removes it). The button's text stays the plain
##   label ("Rotate"), and its accessibility_name / accessibility_description
##   stay plain text, so a screen reader still reads "Rotate, key R" style
##   text and never the picture. key_of(button) reads the key back (tests).
##   make_button() is ThemePalette.make_button() for a KeyButton: a Button
##   whose tooltip draws key caps too (set_tooltip()).
##
## TEXT WITH KEYS
##   fill_rich_text(label, text) writes `text` into a RichTextLabel with every
##   "{key:ACTION}" / "{keys:ACTION}" token (the level-text tokens, see
##   KeyBindings.expand) and every "{cap:Key name}" drawn as key caps.
##   plain_text(text) is the same text for screen readers and plain labels.
##   `text` is already in the player's language (the caller translates the
##   template with its tokens, I18n.t, before handing it over); the words
##   this script adds ("or", "key", NO_KEY_TEXT) are translated here.
##   It sets the label's text_direction to the language's (I18n.is_rtl()),
##   so a Hebrew line that starts with a cap still runs right to left.
##   make_rich_label() makes a RichTextLabel set up for it.
##
## FOR CUSTOM DRAWING
##   cap_size(text, font_px) and draw_cap(canvas_item_rid, rect, text,
##   font_px, modulate) draw the same cap into any CanvasItem (the operator
##   tray corners, the tutorial caption).
##
## TOUCH PHONES (spec 15.23)
##   While KeyHints (src/ui/key_hints.gd) says the hints are hidden (a touch
##   phone, no key pressed yet; hints_shown() is false):
##   - set_button_key() shows no cap: the button gets no icon, so it measures
##     as its plain text, and key_of() gives "". The cap stays on the button
##     (META_KEYCAP), and it puts itself back as the icon when the hints
##     come back (KeyHints.changed), and takes itself off again on reset.
##   - fill_rich_text() leaves the caps (and their "or" joints) out and keeps
##     the words; a screen hides whole hint sentences itself.
##   - draw_cap() draws nothing (and returns false); a caller that makes
##     room for a cap asks hints_shown() and makes none.
##   - make_tooltip() draws no caps: the plain tooltip shows, exactly as the
##     caller passed it. Keycap does not edit it, so a caller whose plain
##     tooltip has a "Shortcut: ..." sentence leaves that sentence out while
##     hints_shown() is false (see the HUD, the tray, the rewind control).
##   plain_text() and spoken() never change: screen readers keep the keys.

const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const Self := preload("res://src/ui/keycap.gd")
const I18n := preload("res://src/systems/i18n.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")

## Key size before the font scale, when nothing else is asked for.
const DEFAULT_BASE_SIZE: int = 14
## Metadata on a Button: the Keycap it shows (set_button_key()).
const META_KEYCAP: StringName = &"keycap"
## Metadata on a Control: its tooltip with key tokens (set_tooltip()).
const META_TOOLTIP: StringName = &"keycap_tooltip"
## "{cap:Space}": a literal key name drawn as a cap (not an action).
const CAP_TOKEN: String = "{cap:"

static var _font: Font = null

## The action whose key is shown (&"" = show `fixed_text`).
var action: StringName = &""
## The key name shown when `action` is empty.
var fixed_text: String = ""
## Font size of the key name before the font scale.
var base_size: int = DEFAULT_BASE_SIZE
## The title's look (draw_cap()'s `stage`): a near-black face and a neutral
## grey edge instead of the console's.
var stage_look: bool = false
## The key name drawn right now ("" = nothing; the texture is 0 x 0).
var key_text: String = ""

var _font_px: int = DEFAULT_BASE_SIZE
var _extent: Vector2 = Vector2.ZERO
## The button this cap is the key of (set_button_key()), held weakly.
var _button: WeakRef = null


# ----------------------------------------------------------------------------
# Making keycaps
# ----------------------------------------------------------------------------

## A keycap that shows the key bound to `action` right now and follows it.
static func for_action(p_action: StringName, p_base_size: int = DEFAULT_BASE_SIZE) -> Self:
	var cap: Self = Self.new()
	cap.action = p_action
	cap.base_size = p_base_size
	cap._track()
	cap.refresh()
	return cap


## A keycap that shows the key name `text` ("Space").
static func for_key(text: String, p_base_size: int = DEFAULT_BASE_SIZE, stage: bool = false) -> Self:
	var cap: Self = Self.new()
	cap.fixed_text = text
	cap.base_size = p_base_size
	cap.stage_look = stage
	cap._track()
	cap.refresh()
	return cap


## Re-reads the key, the font scale and the contrast mode; emits `changed`
## when anything that is drawn changed.
func refresh() -> void:
	var text: String = fixed_text
	if action != &"":
		text = KeyBindings.label(action)
	var px: int = ThemePalette.font_size(base_size)
	var extent: Vector2 = cap_size(text, px) if not text.is_empty() else Vector2.ZERO
	key_text = text
	_font_px = px
	_extent = extent.ceil()
	emit_changed()


## Font size in pixels the key name is drawn with right now.
func font_pixels() -> int:
	return _font_px


func _track() -> void:
	(KeyHints.shared() as KeyHints).changed.connect(_on_hints_changed)
	var settings: Node = ThemePalette.settings()
	if settings == null:
		return
	if settings.has_signal(&"setting_changed"):
		settings.connect(&"setting_changed", _on_setting_changed)
	if settings.has_signal(&"key_bindings_changed"):
		settings.connect(&"key_bindings_changed", _on_bindings_changed)


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	refresh()


func _on_bindings_changed(_action: StringName) -> void:
	refresh()


func _on_hints_changed() -> void:
	refresh()
	_show_on_button()


## Puts this cap on its button as the icon while key hints show, and takes
## it off while they are hidden (TOUCH PHONES in the header).
func _show_on_button() -> void:
	var button: Button = _button.get_ref() as Button if _button != null else null
	if button == null or button.get_meta(META_KEYCAP, null) != self:
		return
	var icon: Texture2D = self if hints_shown() else null
	if button.icon != icon:
		button.icon = icon


## Whether key hints show right now (KeyHints.shown(); TOUCH PHONES).
static func hints_shown() -> bool:
	return KeyHints.shown()


# ----------------------------------------------------------------------------
# Texture2D
# ----------------------------------------------------------------------------

func _get_width() -> int:
	return int(_extent.x)


func _get_height() -> int:
	return int(_extent.y)


func _has_alpha() -> bool:
	return true


func _is_pixel_opaque(_x: int, _y: int) -> bool:
	return true


func _draw(to_canvas_item: RID, pos: Vector2, modulate: Color, _transpose: bool) -> void:
	draw_cap(to_canvas_item, Rect2(pos, _extent), key_text, _font_px, modulate, stage_look)


func _draw_rect(to_canvas_item: RID, rect: Rect2, _tile: bool, modulate: Color, _transpose: bool) -> void:
	draw_cap(to_canvas_item, rect, key_text, _font_px, modulate, stage_look)


func _draw_rect_region(to_canvas_item: RID, rect: Rect2, _src_rect: Rect2, modulate: Color, _transpose: bool, _clip_uv: bool) -> void:
	draw_cap(to_canvas_item, rect, key_text, _font_px, modulate, stage_look)


# ----------------------------------------------------------------------------
# The look (static)
# ----------------------------------------------------------------------------

## The keycap face: JetBrains Mono Bold with 1 px extra letter spacing
## (the engine default font when the bundled font cannot be loaded).
static func font() -> Font:
	if _font != null:
		return _font
	var base: Font = UiStyle.mono_font(UiStyle.WEIGHT_BOLD)
	var variation: FontVariation = FontVariation.new()
	variation.base_font = base
	variation.spacing_glyph = 1
	_font = variation
	return _font


## Size of a cap holding `text` at `font_px`: at least square, padded.
static func cap_size(text: String, font_px: int) -> Vector2:
	var face: Font = font()
	var height: float = roundf(float(font_px) * 1.6) + 2.0
	var width: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px).x + roundf(float(font_px) * 0.9)
	return Vector2(maxf(width, height), height)


## Draws a cap with `text` into `rect` of the canvas item `canvas` (a RID,
## e.g. control.get_canvas_item()). `modulate` tints and fades it. Returns
## whether it drew: false for an empty text, a rect too small, and while key
## hints are hidden (TOUCH PHONES). `stage`: the title's look (the entry
## menu mock), a cap.stage face with a line.stage edge and text.primary
## letters; in high contrast it is the same as the console's.
static func draw_cap(canvas: RID, rect: Rect2, text: String, font_px: int, modulate: Color = Color.WHITE, stage: bool = false) -> bool:
	if text.is_empty() or rect.size.x < 4.0 or rect.size.y < 4.0 or not hints_shown():
		return false
	var hc: bool = ThemePalette.high_contrast()
	var ink: Color = ThemePalette.text() * modulate
	var fill: Color = UiStyle.color(&"surface.panel" if hc else &"surface.hover") * modulate
	var line: Color = ink
	if stage and not hc:
		ink = UiStyle.color(&"text.primary") * modulate
		fill = UiStyle.color(&"cap.stage") * modulate
		line = UiStyle.color(&"line.stage") * modulate
	var edge: int = 2 if hc else 1
	var raise: int = maxi(2, roundi(float(font_px) * 0.16))
	var box: ChamferStyleBox = UiStyle.box(fill, line, edge, clampf(roundf(float(font_px) * 0.28), 3.0, UiStyle.CUT_M), 0.0, 0.0)
	box.bottom_edge = raise
	# The raised edge is drawn below the box, so the box leaves room for it.
	box.draw(canvas, Rect2(rect.position, rect.size - Vector2(0.0, float(raise))))
	var face: Font = font()
	var width: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px).x
	var inner_height: float = rect.size.y - float(raise)
	var baseline: float = rect.position.y + inner_height * 0.5 + (face.get_ascent(font_px) - face.get_descent(font_px)) * 0.5
	var origin: Vector2 = Vector2(rect.position.x + (rect.size.x - width) * 0.5, baseline).round()
	face.draw_string(canvas, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_px, ink)
	return true


# ----------------------------------------------------------------------------
# Buttons
# ----------------------------------------------------------------------------

## A button whose tooltip can draw key caps (set_tooltip()).
class KeyButton:
	extends Button

	func _make_custom_tooltip(for_text: String) -> Object:
		return Self.make_tooltip(self, for_text)


## ThemePalette.make_button() for a KeyButton (same arguments).
static func make_button(text_value: String, a11y_name: String = "", a11y_description: String = "", base_font_size: int = 18, tint: Color = ThemePalette.DEFAULT_COLOR) -> Button:
	var button: Button = KeyButton.new()
	button.text = text_value
	button.focus_mode = Control.FOCUS_ALL
	button.accessibility_name = text_value if a11y_name.is_empty() else a11y_name
	button.accessibility_description = a11y_description
	button.tooltip_text = a11y_description
	ThemePalette.style_button(button, base_font_size, tint)
	return button


## Shows `key_text` as a keycap after the text of `button` ("" removes it).
## The keycap is kept on the button and reused, so it is cheap to call on
## every refresh. Returns the keycap (null when removed). While key hints
## are hidden the button shows no icon, but keeps the cap (TOUCH PHONES).
static func set_button_key(button: Button, key_text: String, p_base_size: int = -1) -> Self:
	if p_base_size <= 0:
		p_base_size = button_cap_size(button)
	if key_text.is_empty():
		button.icon = null
		button.remove_meta(META_KEYCAP)
		return null
	var cap: Self = button.get_meta(META_KEYCAP) as Self if button.has_meta(META_KEYCAP) else null
	if cap == null:
		cap = for_key(key_text, p_base_size)
		button.set_meta(META_KEYCAP, cap)
	elif cap.fixed_text != key_text or cap.base_size != p_base_size:
		cap.fixed_text = key_text
		cap.base_size = p_base_size
		cap.refresh()
	cap._button = weakref(button)
	button.icon = cap if hints_shown() else null
	button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	button.expand_icon = false
	button.add_theme_constant_override(&"h_separation", maxi(6, UiStyle.px(10)))
	# The icon colours tint the cap: full strength, faded when disabled.
	for state: StringName in [&"icon_normal_color", &"icon_hover_color", &"icon_pressed_color", &"icon_hover_pressed_color", &"icon_focus_color"]:
		button.add_theme_color_override(state, Color.WHITE)
	button.add_theme_color_override(&"icon_disabled_color", Color(1.0, 1.0, 1.0, 0.45))
	return cap


## Keycap size for a button: a little smaller than the button's own font
## (ThemePalette or Shell styling), DEFAULT_BASE_SIZE when it has none.
static func button_cap_size(button: Control) -> int:
	for key: StringName in [&"tp_font_size", &"om_font_size"]:
		if button.has_meta(key):
			var value: Variant = button.get_meta(key)
			if value is int:
				return clampi(int(value) - 1, 10, 22)
	return DEFAULT_BASE_SIZE


## The key shown as a keycap on `button`, "" when it shows none.
static func key_of(button: Control) -> String:
	if button is Button and (button as Button).icon is Self:
		var cap: Self = (button as Button).icon as Self
		return cap.key_text
	return ""


## "Rotate, key R" (just `text` when `key_text` is empty): the spoken form of
## a label with a keycap.
static func spoken(text: String, key_text: String) -> String:
	return text if key_text.is_empty() else I18n.t("%s, key %s") % [text, key_text]


# ----------------------------------------------------------------------------
# Tooltips
# ----------------------------------------------------------------------------

## Sets the plain tooltip of `control` (also what screen readers and tests
## read) and, for a KeyButton, the version with key tokens it draws instead.
## `with_tokens` uses "{key:ACTION}", "{keys:ACTION}" and "{cap:Name}".
static func set_tooltip(control: Control, plain: String, with_tokens: String) -> void:
	control.tooltip_text = plain
	if with_tokens.is_empty():
		control.remove_meta(META_TOOLTIP)
	else:
		control.set_meta(META_TOOLTIP, with_tokens)


## The tooltip control of a KeyButton: its token text with key caps, or null
## (the default tooltip) when it has none.
static func make_tooltip(control: Control, for_text: String) -> Control:
	var tokens: String = str(control.get_meta(META_TOOLTIP, ""))
	if tokens.is_empty() or for_text.is_empty() or not hints_shown():
		return null
	var label: RichTextLabel = make_rich_label(14, 320.0)
	label.name = "KeycapTooltip"
	fill_rich_text(label, tokens, 14)
	return label


# ----------------------------------------------------------------------------
# Text with key caps
# ----------------------------------------------------------------------------

## A RichTextLabel ready for fill_rich_text(): wraps at `width` (0 = the
## width it is given), grows to fit its text, takes no input.
static func make_rich_label(p_base_size: int = 16, width: float = 0.0) -> RichTextLabel:
	var label: RichTextLabel = RichTextLabel.new()
	label.bbcode_enabled = false
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.focus_mode = Control.FOCUS_NONE
	label.selection_enabled = false
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if width > 0.0:
		label.custom_minimum_size = Vector2(width * ThemePalette.font_scale(), 0.0)
	label.set_meta(&"keycap_base_size", p_base_size)
	return label


## Writes `text` into `label` with its key tokens drawn as caps, at
## `p_base_size` (before the font scale) in `color` (DEFAULT_COLOR = text()).
## Sets the label's accessibility_name to plain_text(text). Call it again
## after a settings or bindings change. `cap_modulate` tints the caps only
## (the words keep `color`): a screen that fades its key hints out passes a
## lower alpha, and the text keeps its size and place. While key hints are
## hidden the caps and their joints are left out (TOUCH PHONES). `stage`
## draws the caps in the title's look (draw_cap()).
static func fill_rich_text(label: RichTextLabel, text: String, p_base_size: int = 16, color: Color = ThemePalette.DEFAULT_COLOR, cap_modulate: Color = Color.WHITE, stage: bool = false) -> void:
	var px: int = ThemePalette.font_size(p_base_size)
	var ink: Color = ThemePalette.text() if color == ThemePalette.DEFAULT_COLOR else color
	label.clear()
	label.add_theme_font_size_override(&"normal_font_size", px)
	label.add_theme_color_override(&"default_color", ink)
	if ThemePalette.high_contrast():
		label.add_theme_constant_override(&"outline_size", 4)
		label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	else:
		label.remove_theme_constant_override(&"outline_size")
		label.remove_theme_color_override(&"font_outline_color")
	# The paragraph takes the direction of the language (right to left in
	# Hebrew), also inside a container that is forced left to right (the
	# board). On AUTO it would take the direction of its first strong
	# letter, and a cap is an image (a neutral): a Hebrew line that opens
	# with a key, or with a Latin key name, came out left to right, its caps
	# and brackets on the wrong side and the lines aligned left.
	label.text_direction = Control.TEXT_DIRECTION_RTL if I18n.is_rtl() else Control.TEXT_DIRECTION_LTR
	var cap_base: int = maxi(8, p_base_size - 1)
	var caps: bool = hints_shown()
	for part: Dictionary in split(text):
		var kind: StringName = part["kind"]
		if kind == &"text":
			label.add_text(str(part["text"]))
			continue
		if not caps:
			continue
		var keys: PackedStringArray = part["keys"]
		if keys.is_empty():
			label.add_text(I18n.t(KeyBindings.NO_KEY_TEXT))
			continue
		# The same joints as the text form (KeyBindings.keys_text()).
		var joints: PackedStringArray = I18n.list_joints(keys.size(), "or")
		for i: int in keys.size():
			if i > 0:
				label.add_text(joints[i - 1])
			var cap: Self = for_key(keys[i], cap_base, stage)
			label.add_image(cap, 0, 0, cap_modulate, INLINE_ALIGNMENT_CENTER, Rect2(), null, false, "", false, false, keys[i])
	label.accessibility_name = plain_text(text)
	label.set_meta(&"keycap_text", text)


## The "{cap:Name}" token for a key name, to build text for
## fill_rich_text(). A name holding a brace cannot be a token and is
## returned as it is (it then shows as plain text).
static func cap_token(key_name: String) -> String:
	if key_name.is_empty() or key_name.contains("{") or key_name.contains("}"):
		return key_name
	return "%s%s}" % [CAP_TOKEN, key_name]


## `text` with its key tokens written out as key names, for screen readers
## and plain labels: "Press {key:rotate_operator}" -> "Press R".
static func plain_text(text: String) -> String:
	var out: String = ""
	for part: Dictionary in split(text):
		if part["kind"] == &"text":
			out += str(part["text"])
		else:
			var keys: PackedStringArray = part["keys"]
			out += KeyBindings.join_labels(keys) if not keys.is_empty() else I18n.t(KeyBindings.NO_KEY_TEXT)
	return out


## Splits `text` into [{kind: &"text", text}, {kind: &"keys", keys:
## PackedStringArray}] parts. "{key:A}" gives the one key shown for A,
## "{keys:A}" every key of A, "{cap:Name}" the key name as written. A token
## that names no action stays text, as KeyBindings.expand() leaves it.
static func split(text: String) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	var rest: String = text
	while not rest.is_empty():
		var start: int = rest.find("{")
		var end: int = rest.find("}", start) if start >= 0 else -1
		if start < 0 or end < 0:
			_add_text(parts, rest)
			break
		var token: String = rest.substr(start + 1, end - start - 1)
		var keys: Variant = _token_keys(token)
		if keys is PackedStringArray:
			_add_text(parts, rest.substr(0, start))
			parts.append({"kind": &"keys", "keys": keys})
		else:
			_add_text(parts, rest.substr(0, end + 1))
		rest = rest.substr(end + 1)
	return parts


static func _add_text(parts: Array[Dictionary], text: String) -> void:
	if text.is_empty():
		return
	if not parts.is_empty() and parts[parts.size() - 1]["kind"] == &"text":
		parts[parts.size() - 1]["text"] = str(parts[parts.size() - 1]["text"]) + text
	else:
		parts.append({"kind": &"text", "text": text})


## The keys of a token's inside ("key:show_hint"), null when it is no token.
static func _token_keys(token: String) -> Variant:
	var colon: int = token.find(":")
	if colon < 0:
		return null
	var kind: String = token.substr(0, colon)
	var value: String = token.substr(colon + 1)
	match kind:
		"cap":
			return PackedStringArray([value]) if not value.is_empty() else null
		"key":
			if not KeyBindings.has_action(StringName(value)):
				return null
			var one: String = KeyBindings.label(StringName(value))
			return PackedStringArray([one]) if not one.is_empty() else PackedStringArray()
		"keys":
			if not KeyBindings.has_action(StringName(value)):
				return null
			return KeyBindings.active().labels_for(StringName(value))
	return null
