extends GridContainer
## Operator tray: one button per operator type showing its tile, its keyboard
## shortcut as a keycap in the corner (1-4 by default; the key currently
## bound to select_op_N, from KeyBindings; src/ui/keycap.gd) and how many are
## left in stock. The tooltips draw the key as a keycap too. Pressing a button emits
## operator_chosen; the board arms that type and tells the tray with
## set_armed(). Call refresh_key_hints() after the bindings change.
## While key hints are hidden (a touch phone, KeyHints, spec 15.23) the
## buttons draw no keycap (drawn_key() is "", and last_drawn_key() reports
## what the last draw of a button really put on it) and the tooltips name no key;
## the accessible descriptions keep "Shortcut: key 1.". The HUD calls
## refresh_key_hints() when the hints come back.
##
##     const OperatorTray := preload("res://src/ui/operator_tray.gd")
##
## LOOK (Dark Stage Phase 2, game look spec section 8): each button is a
## black-glass pill (UiStyle.pill_button_box() with PILL_PAD padding, a
## rounded rectangle of PILL_RADIUS, so the corner keycap, inset KEY_INSET,
## stays inside the pill's edge at its heaviest, BORDER_CONTROL) with
## the board's operator glass pill on it (OperatorView.draw_operator()):
## the same pill as on the board, no operator-tinted box. The armed type's
## button is pressed (a light.solus edge of BORDER_CONTROL) and its pill is
## drawn selected (the white edge) and half lit (ARMED_LIGHT), so armed is a
## shape, not a colour alone. Focus is the pill's focus ring with its gap
## and, outside high contrast and reduced motion, the warm halo. Disabled
## (the replay) and out of stock draw the pill at 0.35 alpha.
##
## SHOWN TILES (simpler start, HudReveal): a type the level does not offer
## at all (its total stock is 0, set_stock()) has no tile: the button is
## hidden, not dimmed, and its number key still refuses it on the board as
## before. Until the first set_stock() every tile is shown. The tiles keep
## their own width (they stretch across the tray only while all four are
## shown), compact_width() counts the shown tiles, first_shown() is the
## first of them (the HUD's first_focus()), and the "Operators: " group name
## goes on its description.
##
## COMPACT (`compact`, set by the HUD's compact layout when compact_width()
## fits the rail): each button is a short wide key, the tile at the left and
## the count beside it with the keycap under the count (never over the tile),
## SIZE_TARGET (44 px) tall at font scale 1.0, instead of a tall tile with
## the keycap in its corner (the pill moves right to clear it, and shrinks
## to no less than two thirds where the tile is too narrow) and the count under it.
##
## LINES (`columns`, a GridContainer's): GameTypes.OP_TYPE_COUNT (one line)
## by default; the HUD's wings set 2 (two tiles a line, spec 15.34,
## design B.2). Hidden tiles take no place. grid_size() gives the size of
## the shown tiles in a number of columns, tall or compact, without changing
## the tray.
##
## WIDTH LIMIT (`width_limit`, set by the HUD upright; 0 = none): the tall
## tiles get narrower so four of them and their gaps fit that many px, never
## under MIN_TOUCH_TARGET + 12 (the 44 px target and the corner keycap);
## `tile_floor` (> 0, the HUD's upright rescue step tray_beside_pulse) is a
## lower floor for that one form (BoardLayout.TRAY_TILE_BESIDE, a 9 px
## corner for the keycap), and the tiles then keep the height of the
## MIN_TOUCH_TARGET + 12 tile.
##
## Each button's accessibility_name is "Kin, plus, operator, 2 remaining. Press to
## select." (spec 14.2) and is updated by set_stock(). When the tray has an
## accessibility_name (the HUD names it "Operators"), the first shown
## button's accessibility_description starts with it: "Operators: Merges ...".
## Every text is in the active language (I18n, spec 15.22); the HUD passes
## the tray's name translated.

## A tray button was pressed. `op_type` is GameTypes.OpType.
signal operator_chosen(op_type: int)

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const I18n := preload("res://src/systems/i18n.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## What each operator does (English, the catalog key; shown through I18n.t()).
const OPERATOR_HELP: Array[String] = [
	"Merges particles of the same type that arrive together.",
	"Shatters density 1 to 2, refines 3 to 4, collapses 5 and above into a refined particle.",
	"Duplicates a particle into fast copies.",
	"Splits a particle into fragments of density 1 to 2, alternating types.",
]

## Inset of the corner keycap from the button's corner.
const KEY_INSET: float = 4.0
## The tray pill's padding (content margins; the button's size is its own
## custom_minimum_size).
const PILL_PAD: float = 3.0
## The tray pill's corner radius: the largest that keeps the keycap's corner
## (KEY_INSET, KEY_INSET) inside the inner outline of the heaviest edge
## (BORDER_CONTROL, a pressed button or high contrast), so the cap never
## covers the edge.
const PILL_RADIUS: float = (KEY_INSET - UiStyle.BORDER_CONTROL) * 2.0 + 1.41421356 * (KEY_INSET - UiStyle.BORDER_CONTROL) + UiStyle.BORDER_CONTROL
## How far the armed type's pill is lit (below OperatorView's dark-ink
## threshold, so its symbol stays white).
const ARMED_LIGHT: float = 0.45
## The gap between tiles, along a line and between lines.
const SEPARATION: int = 8

## op_type -> the key the last _draw_button() of that button drew ("" for
## none), for tests (last_drawn_key()).
var _drawn: Dictionary = {}
var _buttons: Array[Button] = []
var _remaining: Array[int] = [0, 0, 0, 0]
var _totals: Array[int] = [0, 0, 0, 0]
var _armed: int = -1
var _locked: bool = false
## False until the first set_stock(): every tile is shown (SHOWN TILES).
var _stock_known: bool = false
## The compact form (see the header).
var compact: bool = false:
	set(value):
		if compact != value:
			compact = value
			if is_inside_tree():
				apply_theme()
## The width four tall tiles must fit (see WIDTH LIMIT; 0 = none).
var width_limit: float = 0.0:
	set(value):
		if not is_equal_approx(width_limit, value):
			width_limit = value
			if is_inside_tree():
				apply_theme()


## The tall tile's least width under a width limit (see WIDTH LIMIT; 0 =
## MIN_TOUCH_TARGET + 12).
var tile_floor: float = 0.0:
	set(value):
		if not is_equal_approx(tile_floor, value):
			tile_floor = value
			if is_inside_tree():
				apply_theme()


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns = GameTypes.OP_TYPE_COUNT
	add_theme_constant_override(&"h_separation", SEPARATION)
	add_theme_constant_override(&"v_separation", SEPARATION)


func _ready() -> void:
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		var button: Button = Keycap.KeyButton.new()
		button.name = "%sButton" % GameTypes.op_id_name(op_type)
		button.focus_mode = Control.FOCUS_ALL
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_button_pressed.bind(op_type))
		button.draw.connect(_draw_button.bind(button, op_type))
		add_child(button)
		_buttons.append(button)
	apply_theme()
	_refresh()


## Sets the stock numbers: `remaining[op_type]` left of `totals[op_type]`.
func set_stock(remaining: Array[int], totals: Array[int]) -> void:
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		_remaining[op_type] = remaining[op_type] if op_type < remaining.size() else 0
		_totals[op_type] = totals[op_type] if op_type < totals.size() else 0
	_stock_known = true
	_show_tiles()
	_refresh()


## Whether the tile of `op_type` is shown (SHOWN TILES): the level offers
## that type, or no stock was set yet.
func tile_shown(op_type: int) -> bool:
	if op_type < 0 or op_type >= GameTypes.OP_TYPE_COUNT:
		return false
	return not _stock_known or _totals[op_type] > 0


## The shown tiles' count.
func shown_count() -> int:
	var count: int = 0
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if tile_shown(op_type):
			count += 1
	return count


## The first shown tile's button (the Tab order's first HUD stop), or null
## when the level offers no operator at all.
func first_shown() -> Button:
	for op_type: int in _buttons.size():
		if tile_shown(op_type):
			return _buttons[op_type]
	return null


## Hides the tiles of the types the level does not offer (SHOWN TILES). When
## that changes which tiles show, every tile forgets its Tab link back
## (the board links the new first tile again).
func _show_tiles() -> void:
	var all_shown: bool = shown_count() == GameTypes.OP_TYPE_COUNT
	for op_type: int in _buttons.size():
		var button: Button = _buttons[op_type]
		var shown: bool = tile_shown(op_type)
		if button.visible != shown:
			button.visible = shown
			for other: Button in _buttons:
				other.focus_previous = NodePath()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if all_shown else Control.SIZE_FILL


## Highlights the armed operator type (-1 for none).
func set_armed(op_type: int) -> void:
	_armed = op_type
	_refresh()


## Disables the buttons while the cascade replays.
func set_locked(locked: bool) -> void:
	_locked = locked
	_refresh()


## The button of an operator type (for focus links), or null.
func button_for(op_type: int) -> Button:
	if op_type < 0 or op_type >= _buttons.size():
		return null
	return _buttons[op_type]


## Operators of `op_type` left in stock, as shown.
func stock_shown(op_type: int) -> int:
	if op_type < 0 or op_type >= _remaining.size():
		return 0
	return _remaining[op_type]


## Re-reads the shortcut keys shown on the buttons and in their descriptions.
func refresh_key_hints() -> void:
	_refresh()


## The key that arms `op_type` right now ("1"), "" when it has none.
static func shortcut_key(op_type: int) -> String:
	if op_type < 0 or op_type >= KeyBindings.SELECT_OPS.size():
		return ""
	return KeyBindings.label(KeyBindings.SELECT_OPS[op_type])


## The key drawn on the button of `op_type`: shortcut_key(), or "" while key
## hints are hidden (a touch phone, KeyHints, spec 15.23).
static func drawn_key(op_type: int) -> String:
	return shortcut_key(op_type) if Keycap.hints_shown() else ""


## The key the last draw of `op_type`'s button put on it ("" for none;
## null-safe: "" before the first draw). Tests read it after a frame.
func last_drawn_key(op_type: int) -> String:
	return str(_drawn.get(op_type, ""))


## Whether the button of `op_type` has been drawn at least once.
func was_drawn(op_type: int) -> bool:
	return _drawn.has(op_type)


## The size of one compact button at the current font scale.
func compact_button_size() -> Vector2:
	var tall: float = maxf(ThemePalette.MIN_TOUCH_TARGET, 30.0 * ThemePalette.font_scale() + 14.0)
	var count_w: float = ThemePalette.font().get_string_size("x99", HORIZONTAL_ALIGNMENT_LEFT, -1.0, ThemePalette.font_size(15)).x
	return Vector2(ceilf(tall - 8.0 + count_w + 16.0), tall)


## The width the compact tray needs (the shown buttons and the gaps between
## them).
func compact_width() -> float:
	var count: int = maxi(1, shown_count())
	return compact_button_size().x * float(count) + float(SEPARATION) * float(count - 1)


## The size of the shown tiles laid out `lines_of` to a line (at least 1),
## tall (`compact_form` false) or compact, at the current font scale and
## width limit (LINES; pure in the tray's state: the tray is not changed).
func grid_size(lines_of: int, compact_form: bool) -> Vector2:
	var count: int = maxi(1, shown_count())
	var per_line: int = clampi(lines_of, 1, count)
	var lines: int = ceili(float(count) / float(per_line))
	var tile: Vector2 = tile_size(compact_form)
	var gap: float = float(SEPARATION)
	return Vector2(tile.x * float(per_line) + gap * float(per_line - 1), tile.y * float(lines) + gap * float(lines - 1))


## One tile's size, tall or compact (see apply_theme()).
func tile_size(compact_form: bool) -> Vector2:
	if compact_form:
		return compact_button_size()
	# Grows with the font scale, but four buttons must still fit the HUD
	# panel (also where fewer are shown: a level's tiles keep one size).
	var side: float = clampf(44.0 * ThemePalette.font_scale() + 12.0, ThemePalette.MIN_TOUCH_TARGET + 12.0, 78.0)
	var tall: float = side + 10.0
	if width_limit > 0.0:
		var fit: float = floorf((width_limit - 3.0 * float(SEPARATION)) / 4.0)
		var least: float = ThemePalette.MIN_TOUCH_TARGET + 12.0
		if tile_floor > 0.0:
			least = maxf(ThemePalette.MIN_TOUCH_TARGET, minf(least, tile_floor))
		side = maxf(least, minf(side, fit))
		tall = maxf(side, ThemePalette.MIN_TOUCH_TARGET + 12.0) + 10.0 if tile_floor > 0.0 else side + 10.0
	return Vector2(side, tall)


## Re-reads font scale and colours.
func apply_theme() -> void:
	var button_size: Vector2 = tile_size(compact)
	for op_type: int in _buttons.size():
		var button: Button = _buttons[op_type]
		button.custom_minimum_size = button_size
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
			button.add_theme_stylebox_override(state, UiStyle.pill_button_box(&"glass", state, PILL_PAD, PILL_PAD, PILL_RADIUS))
		button.queue_redraw()


func _refresh() -> void:
	for op_type: int in _buttons.size():
		var button: Button = _buttons[op_type]
		button.set_pressed_no_signal(op_type == _armed)
		button.disabled = _locked
		# The tooltip keeps the sign: "Kin [+]: Merges ...".
		var name_text: String = Names.signed(op_type)
		button.accessibility_name = I18n.t("%s, operator, %d remaining. Press to select.") % [Names.spoken(op_type), _remaining[op_type]]
		var key: String = shortcut_key(op_type)
		var help: String = I18n.t(OPERATOR_HELP[op_type])
		var description: String = help
		if not key.is_empty():
			description = I18n.t("%s Shortcut: key %s.") % [description, key]
		if op_type == _armed:
			description = I18n.t("Selected. %s") % description
		if _totals[op_type] <= 0:
			description = I18n.t("Not available on this level. %s") % description
		# The tray has no visible title; its first button carries the group
		# name ("Operators: ...") on every platform, so a desktop screen
		# reader that does not announce the container still hears it.
		# AriaSupport.described() leaves an existing prefix alone on the web.
		if _buttons[op_type] == first_shown() and not accessibility_name.strip_edges().is_empty():
			description = "%s: %s" % [accessibility_name.strip_edges(), description]
		button.accessibility_description = description
		# The tooltip names the key only while key hints show (spec 15.23).
		if drawn_key(op_type).is_empty():
			Keycap.set_tooltip(button, I18n.t_noted("%s: %s (operator name, what it does)") % [name_text, help], "")
		else:
			# The layouts are templates, so a language can place the key.
			Keycap.set_tooltip(button, I18n.t_noted("%s (%s): %s (operator name, key, what it does)") % [name_text, key, help],
				I18n.t("%s {key:%s}: %s") % [name_text, KeyBindings.SELECT_OPS[op_type], help])
		button.queue_redraw()


func _on_button_pressed(op_type: int) -> void:
	# The board decides whether the type really gets armed.
	_buttons[op_type].set_pressed_no_signal(op_type == _armed)
	operator_chosen.emit(op_type)


## The light on the pill of `op_type`: ARMED_LIGHT while it is armed.
func _light_of(op_type: int) -> float:
	return ARMED_LIGHT if op_type == _armed and not _locked else 0.0


func _draw_button(button: Button, op_type: int) -> void:
	var area: Vector2 = button.size
	var left: int = _remaining[op_type]
	var available: bool = left > 0 and not _locked
	var alpha: float = 1.0 if available else 0.35
	var count_size: int = ThemePalette.font_size(15)
	var face: Font = ThemePalette.font()
	var count_color: Color = ThemePalette.text() if left > 0 else ThemePalette.danger()
	var key_size: int = ThemePalette.font_size(10)
	var key: String = drawn_key(op_type)
	_drawn[op_type] = key
	var key_color: Color = Color(1.0, 1.0, 1.0, 1.0 if not _locked else 0.5)
	if compact:
		# The tile at the left; the count and, under it, the keycap beside
		# it, so the key never covers the operator's symbol.
		var small_side: float = area.y - 8.0
		var small_tile: Rect2 = Rect2(Vector2(4.0, 4.0), Vector2(small_side, small_side))
		OperatorView.draw_operator(button, small_tile, op_type, Vector2i.ZERO, alpha, op_type == _armed, false, _light_of(op_type))
		var column_left: float = small_tile.end.x + 2.0
		var column_width: float = maxf(1.0, area.x - column_left - 2.0)
		var count_height: float = face.get_ascent(count_size) + face.get_descent(count_size)
		var key_cap: Vector2 = Vector2.ZERO
		if not key.is_empty():
			key_cap = Keycap.cap_size(key, key_size)
			key_cap.x = minf(key_cap.x, column_width)
		var gap: float = 2.0 if key_cap.y > 0.0 else 0.0
		var top: float = floorf((area.y - count_height - gap - key_cap.y) * 0.5)
		button.draw_string(face, Vector2(column_left, top + face.get_ascent(count_size)), "x%d" % left, HORIZONTAL_ALIGNMENT_CENTER, column_width, count_size, count_color)
		if key_cap.y > 0.0:
			var key_at: Vector2 = Vector2(floorf(column_left + (column_width - key_cap.x) * 0.5), top + count_height + gap)
			Keycap.draw_cap(button.get_canvas_item(), Rect2(key_at, key_cap), key, key_size, key_color)
		return
	var tile_side: float = minf(area.x - 10.0, area.y - float(count_size) - 12.0)
	var cap: Vector2 = Vector2.ZERO
	if not key.is_empty():
		cap = Keycap.cap_size(key, key_size)
		cap.x = minf(cap.x, area.x - 2.0 * KEY_INSET)
	var centre_x: float = area.x * 0.5
	if cap.x > 0.0:
		# Keep the standing pill (with its heaviest, selected edge) clear of
		# the corner keycap: move it right; shrink it only where the tile is
		# too narrow, and never below two thirds (a tiny sign reads worse
		# than a covered corner).
		var edge: float = OperatorView.edge_width(tile_side, true)
		var clear_from: float = KEY_INSET + cap.x + 2.0
		var room: float = area.x - KEY_INSET - clear_from
		var pill_w: float = tile_side * OperatorView.PILL_WIDTH + edge
		if pill_w > room:
			var fitted: float = (room - edge) / OperatorView.PILL_WIDTH
			if fitted >= tile_side * 0.67:
				tile_side = fitted
				pill_w = tile_side * OperatorView.PILL_WIDTH + edge
		if pill_w <= room:
			centre_x = clampf(clear_from + pill_w * 0.5, area.x * 0.5, area.x - KEY_INSET - pill_w * 0.5)
	var tile: Rect2 = Rect2(Vector2(centre_x - tile_side * 0.5, 4.0), Vector2(tile_side, tile_side))
	OperatorView.draw_operator(button, tile, op_type, Vector2i.ZERO, alpha, op_type == _armed, false, _light_of(op_type))
	var baseline: float = area.y - 5.0 - face.get_descent(count_size)
	# The count stays centred on the whole tile (the cap is at the top).
	button.draw_string(face, Vector2(0.0, baseline), "x%d" % left, HORIZONTAL_ALIGNMENT_CENTER, area.x, count_size, count_color)
	# Keyboard shortcut in the corner, as a keycap.
	if cap.x > 0.0:
		Keycap.draw_cap(button.get_canvas_item(), Rect2(Vector2(KEY_INSET, KEY_INSET), cap), key, key_size, key_color)
