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
## rounded rectangle of PILL_RADIUS, so the corner keycap, inset CAP_INSET,
## stays inside the pill's edge at its heaviest, BORDER_CONTROL) with
## the board's operator glass pill on it (OperatorView.draw_operator()):
## the same pill as on the board, no operator-tinted box. The armed type's
## button is pressed (a light.solus edge of BORDER_CONTROL) and its pill is
## drawn selected (the white edge) and half lit (ARMED_LIGHT), so armed is a
## shape, not a colour alone. Focus is the pill's focus ring with its gap
## and, outside high contrast and reduced motion, the warm halo. Disabled
## (the replay) and out of stock draw the pill at 0.35 alpha.
##
## WANTED (phone audit, 2026-12-24; a new reader on level 33: "I might not
## notice the Tide tile is needed first"). While the step on screen (a hint's
## from its second press, follow me's) puts down a piece that is not in hand,
## the first tap is that tile's: the board says so (set_wanted(), GameBoard
## .wanted_tile()) and the tile wears the now frame's line inside its edge
## (wanted_box()), as the framed cell does: light.solus with a soft halo;
## focus.ring, wider and with no halo in high contrast; no halo under reduced
## motion. It rises over UiStyle.LIGHT_EASE_MIN (step_wanted(), with the
## cell's frame) and goes at once, as that frame does. It is not the look of
## the piece in hand: no light in the pill and no white line round it.
##
## SHOWN TILES (simpler start, HudReveal): a type the level does not offer
## at all (its total stock is 0, set_stock()) has no tile: the button is
## hidden, not dimmed, and its number key still refuses it on the board as
## before. Until the first set_stock() every tile is shown. first_shown() is
## the first of them (the HUD's first_focus()), and the "Operators: " group
## name goes on its description.
##
## ONE ROW (E1, E2, mobile audit design 2026-12-22): the shown tiles always
## stand in one row, in every form of the window. row_for() (pure) gives
## their size: TILE_W (56) wide at control scale 1.0 and up to TILE_W_MOST
## (78) at a larger one, narrower, down to the 44 px target, where the room
## asks for it (a wing of a phone held sideways, 186 px: four tiles of 44),
## and only then closer together than SEPARATION. The HUD picks the scale and
## the room (BoardLayout) and hands the result to set_tiles(); a tray nobody
## told has the natural size at the font scale.
##
## A TILE'S FACE (face(), pure). A tile taller than wide, the tile of a phone
## held upright, has the sign over the count and the keycap in the corner. In
## a low one (a wing, or the tiles as low as Pulse) the sign would come out
## smaller than SIGN_LEAST that way, or the count under COUNT_SHARE of what
## it is beside the sign: there the sign stands at the left and beside it the
## count with the keycap under it. The count is as large as the text (15 px
## at font scale 1.0) while the sign keeps SIGN_LEAST, never under 12 px:
## both can always be read. The white line round the chosen piece has room of
## its own beside the count: it touches neither the count nor the key nor the
## tile's edge. The tiles of one tray share one face
## (tray_style(), worked out for the widest count): the same place, the same
## type and the same sign in every tile.
## THE KEY GIVES WAY: the piece is what the player picks, the key only a hint.
## The cap has the largest letters, from the key text's size down to 12 px,
## with which the sign keeps SIGN_LEAST, the cap is no longer than CAP_SHARE of
## the pill, and both stand CAP_INSET off the tile's sides, 3 px clear of the
## outline at its heaviest, with the line round the chosen piece clear of both
## too. Where none do (a tile under 56 px wide, a key with a long name) no cap is drawn and the tile looks as with
## no key; where another tile of the tray has its cap, the piece keeps the
## place it has there. The key works, and the tooltip and the spoken
## description name it.
##
## TAKE IT ALONG: a press that slides DRAG_LEAST away from where it went down
## takes a piece of the type along (drag_moved, drag_ended); the release then
## is no press of the button, unless it comes back to the tile. A type with
## none left is pressed instead (operator_chosen, once): the board says why.
## Mouse and finger alike: a finger arrives as the emulated mouse, as for the
## buttons themselves.
##
## Each button's accessibility_name is "Kin, plus, operator, 2 remaining. Press to
## select." (spec 14.2) and is updated by set_stock(). When the tray has an
## accessibility_name (the HUD names it "Pieces"), the first shown
## button's accessibility_description starts with it: "Operators: Merges ...".
## Every text is in the active language (I18n, spec 15.22); the HUD passes
## the tray's name translated.

## A tray button was pressed. `op_type` is GameTypes.OpType.
signal operator_chosen(op_type: int)
## TAKE IT ALONG: a press on a tile slid away with a piece of `op_type`; the
## pointer is at `at` (global). The board draws the piece and drops it.
signal drag_moved(op_type: int, at: Vector2)
## The pointer was let go at `at`.
signal drag_ended(op_type: int, at: Vector2)

const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const Keycap := preload("res://src/ui/keycap.gd")
const I18n := preload("res://src/systems/i18n.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const GlassPillBox := preload("res://src/ui/glass_pill_box.gd")
const FingerScroll := preload("res://src/ui/finger_scroll.gd")

## What each operator does (English, the catalog key; shown through I18n.t()).
const OPERATOR_HELP: Array[String] = [
	"Merges particles of the same type that arrive together.",
	"Shatters 1s and 2s, refines 3s and 4s, halves 5 and up.",
	"Splits a particle into fast parts; a 1 becomes two 1s.",
	"Breaks a particle into 2s; every second part changes type.",
]

## How far a press slides before it takes a piece along: as far as on the
## board (GameBoard.DRAG_THRESHOLD), so a finger that only trembles presses.
const DRAG_LEAST: float = 20.0
## The corner point that PILL_RADIUS keeps inside the edge, and the inset of
## the sign (with the chosen piece's line) from the tile's trailing side.
const KEY_INSET: float = 4.0
## THE KEY GIVES WAY: the cap's (and beside it the pill's) least distance from
## the tile's sides, and its most of the pill's length.
const CAP_INSET: float = UiStyle.BORDER_CONTROL + 3.0
const CAP_SHARE: float = 0.75
## The tray pill's padding (content margins; the button's size is its own
## custom_minimum_size).
const PILL_PAD: float = 3.0
## The tray pill's corner radius: the largest that keeps the point
## (KEY_INSET, KEY_INSET), and so the keycap's corner, inside the inner outline of the heaviest edge
## (BORDER_CONTROL, a pressed button or high contrast), so the cap never
## covers the edge.
const PILL_RADIUS: float = (KEY_INSET - UiStyle.BORDER_CONTROL) * 2.0 + 1.41421356 * (KEY_INSET - UiStyle.BORDER_CONTROL) + UiStyle.BORDER_CONTROL
## How far the armed type's pill is lit (below OperatorView's dark-ink
## threshold, so its symbol stays white).
const ARMED_LIGHT: float = 0.45
## The gap between tiles, and the least it gives way to in a narrow room.
const SEPARATION: int = 8
const SEPARATION_LEAST: int = 3
## A tile's width at control scale 1.0 (the 44 px target and the corner
## keycap), at the most, and how much higher than wide it is.
const TILE_W: float = 56.0
const TILE_W_MOST: float = 78.0
const TILE_TALLER: float = 10.0
## The least side of the square the sign is drawn in (its pill is
## OperatorView.PILL_LENGTH of it long): 28 px of pill, read at a glance.
const SIGN_LEAST: float = 33.0
## The count's text size before the font scale.
const COUNT_PX: int = 15
## A TILE'S FACE: the count stays under the sign while it has at least this
## share of the size it would have beside it.
const COUNT_SHARE: float = 0.75
## A TILE'S FACE: the sign and the count beside it keep off the tile's sides
## (PILL_PAD in the narrowest tile, where the sign needs the room).
const SIDE_PAD: float = 5.0
## WANTED: the width of the line, plain and in high contrast, and its halo.
const WANTED_LINE: float = 3.0
const WANTED_LINE_STRONG: float = 4.0
const WANTED_HALO: float = 7.0
const WANTED_HALO_ALPHA: float = 0.3
## A TILE'S FACE: the line round the chosen piece keeps this far off the
## count beside it, and at least this far inside the tile.
const LINE_CLEAR: float = 1.5
const LINE_INSIDE: float = 1.0

## op_type -> the key the last _draw_button() of that button drew ("" for
## none), for tests (last_drawn_key()).
var _drawn: Dictionary = {}
var _buttons: Array[Button] = []
var _remaining: Array[int] = [0, 0, 0, 0]
var _totals: Array[int] = [0, 0, 0, 0]
var _armed: int = -1
## WANTED: the tile the next tap goes to, and how far its line has risen.
var _wanted: int = -1
var _wanted_level: float = 0.0
var _locked: bool = false
## TAKE IT ALONG: the tile whose press is held (-1: none), where it went down
## (global) and whether it slid away.
var _held: int = -1
var _held_at: Vector2 = Vector2.ZERO
var _sliding: bool = false
## False until the first set_stock(): every tile is shown (SHOWN TILES).
var _stock_known: bool = false
## The size of a tile (set_tiles()); zero: the natural one at the font scale.
var _tile: Vector2 = Vector2.ZERO


func _init() -> void:
	columns = GameTypes.OP_TYPE_COUNT
	add_theme_constant_override(&"h_separation", SEPARATION)
	add_theme_constant_override(&"v_separation", SEPARATION)


func _ready() -> void:
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		var button: Button = Keycap.KeyButton.new()
		button.name = "%sButton" % GameTypes.op_id_name(op_type)
		button.focus_mode = Control.FOCUS_ALL
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_FILL
		# `toggled`, not `pressed`: a click on the page's element turns the
		# toggle and sends nothing else (AriaSupport), and must take the piece.
		button.toggled.connect(_on_button_toggled.bind(op_type))
		button.gui_input.connect(_on_tile_input.bind(op_type))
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


## The shown tiles' types, in the tray's order.
func shown_types() -> Array[int]:
	var types: Array[int] = []
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if tile_shown(op_type):
			types.append(op_type)
	return types


## The shown tiles' count.
func shown_count() -> int:
	return shown_types().size()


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
	for op_type: int in _buttons.size():
		var button: Button = _buttons[op_type]
		var shown: bool = tile_shown(op_type)
		if button.visible != shown:
			button.visible = shown
			for other: Button in _buttons:
				other.focus_previous = NodePath()


## Highlights the armed operator type (-1 for none).
func set_armed(op_type: int) -> void:
	_armed = op_type
	_refresh()


## WANTED: the tile the next tap goes to (GameTypes.OpType), -1 for none.
func set_wanted(op_type: int) -> void:
	if op_type == _wanted:
		return
	var before: int = _wanted
	_wanted = op_type
	_wanted_level = 0.0
	for type: int in [before, op_type]:
		if type >= 0 and type < _buttons.size():
			_buttons[type].queue_redraw()


## The tile set_wanted() last asked for, -1 for none.
func wanted() -> int:
	return _wanted


## How far the wanted tile's line has risen, 0 to 1.
func wanted_level() -> float:
	return _wanted_level


## WANTED: moves the line on by `delta` seconds.
func step_wanted(delta: float) -> void:
	if _wanted < 0 or _wanted_level >= 1.0:
		return
	_wanted_level = minf(1.0, _wanted_level + maxf(delta, 0.0) / UiStyle.LIGHT_EASE_MIN)
	if _wanted < _buttons.size():
		_buttons[_wanted].queue_redraw()


## WANTED: the line inside a tile's edge at `level` (0 to 1): the tile's own
## outline, nothing in it. `strong`: high contrast; `still`: reduced motion.
static func wanted_box(level: float, strong: bool, still: bool) -> GlassPillBox:
	var ink: Color = UiStyle.color(&"focus.ring" if strong else &"light.solus")
	var out: GlassPillBox = UiStyle.pill_button_box(&"glass", &"normal", PILL_PAD, PILL_PAD, PILL_RADIUS)
	out.fill = Color(0.0, 0.0, 0.0, 0.0)
	out.highlight = Color(0.0, 0.0, 0.0, 0.0)
	out.edge = Color(ink, level)
	out.edge_width = WANTED_LINE_STRONG if strong else WANTED_LINE
	out.ring_width = 0.0
	out.ring_gap = 0.0
	if not strong and not still:
		out.halo = Color(ink, WANTED_HALO_ALPHA * level)
		out.halo_width = WANTED_HALO
	return out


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


## The key the button of `op_type` shows: shortcut_key(), or "" while key
## hints are hidden (a touch phone, KeyHints, spec 15.23). The tooltip names
## it; the tile draws it where it has room (THE KEY GIVES WAY,
## last_drawn_key()).
static func drawn_key(op_type: int) -> String:
	return shortcut_key(op_type) if Keycap.hints_shown() else ""


## The key the last draw of `op_type`'s button put on it ("" for none;
## null-safe: "" before the first draw). Tests read it after a frame.
func last_drawn_key(op_type: int) -> String:
	return str(_drawn.get(op_type, ""))


## Whether the button of `op_type` has been drawn at least once.
func was_drawn(op_type: int) -> bool:
	return _drawn.has(op_type)


## A row of `count` tiles at `control_scale`, at most `room` px wide (pure,
## ONE ROW in the header): &"tile" (one tile's size), &"gap" (between two)
## and &"size" (the whole row). `height` over 0 sets the tiles' height (a
## wing, or upright tiles as low as Pulse); else they are TILE_TALLER higher
## than wide.
static func row_for(count: int, control_scale: float, room: float = INF, height: float = 0.0) -> Dictionary:
	var tiles: int = maxi(1, count)
	var target: float = ThemePalette.MIN_TOUCH_TARGET
	var gap: float = float(SEPARATION)
	var wide: float = clampf(roundf(target * control_scale + TILE_W - target), TILE_W, TILE_W_MOST)
	if is_finite(room):
		var fit: float = floorf((room - gap * float(tiles - 1)) / float(tiles))
		if fit < target and tiles > 1:
			gap = clampf(floorf((room - target * float(tiles)) / float(tiles - 1)), float(SEPARATION_LEAST), gap)
		wide = maxf(target, minf(wide, fit))
	var tall: float = maxf(target, height) if height > 0.0 else wide + TILE_TALLER
	return {&"tile": Vector2(wide, tall), &"gap": gap, &"size": Vector2(wide * float(tiles) + gap * float(tiles - 1), tall)}


## Gives every tile this size and this gap (the HUD, with row_for()).
func set_tiles(tile: Vector2, gap: float) -> void:
	if _tile.is_equal_approx(tile) and get_theme_constant(&"h_separation") == roundi(gap):
		return
	_tile = tile
	add_theme_constant_override(&"h_separation", roundi(gap))
	if is_inside_tree():
		apply_theme()


## One tile's size now.
func tile_size() -> Vector2:
	return _tile if _tile != Vector2.ZERO else row_for(maxi(1, shown_count()), ThemePalette.font_scale())[&"tile"]


## Re-reads font scale and colours.
func apply_theme() -> void:
	var button_size: Vector2 = tile_size()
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
		button.accessibility_name = I18n.t("%s, piece, %d remaining. Press to select.") % [Names.spoken(op_type), _remaining[op_type]]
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


## TAKE IT ALONG (header).
func _on_tile_input(event: InputEvent, op_type: int) -> void:
	var press: InputEventMouseButton = event as InputEventMouseButton
	if press != null and press.button_index == MOUSE_BUTTON_LEFT:
		var at: Vector2 = _buttons[op_type].get_global_transform() * press.position
		if press.pressed:
			_held = -1 if _buttons[op_type].disabled else op_type
			_held_at = at
			_sliding = false
		else:
			var slid: bool = _sliding and _held == op_type
			_held = -1
			_sliding = false
			if slid:
				drag_ended.emit(op_type, at)
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion == null or _held != op_type or not (motion.button_mask & MOUSE_BUTTON_MASK_LEFT):
		return
	var now: Vector2 = _buttons[op_type].get_global_transform() * motion.position
	if FingerScroll.taken(now):
		return
	if not _sliding:
		if now.distance_to(_held_at) < DRAG_LEAST:
			return
		if _remaining[op_type] <= 0:
			_held = -1
			operator_chosen.emit(op_type)
			return
		_sliding = true
	drag_moved.emit(op_type, now)


func _on_button_toggled(_on: bool, op_type: int) -> void:
	# The board decides whether the type really gets armed.
	_buttons[op_type].set_pressed_no_signal(op_type == _armed)
	operator_chosen.emit(op_type)


## The light on the pill of `op_type`: ARMED_LIGHT while it is armed.
func _light_of(op_type: int) -> float:
	return ARMED_LIGHT if op_type == _armed and not _locked else 0.0


## The face the tiles of one tray share (pure, A TILE'S FACE in the header),
## for tiles `area` large that write `texts`, with these `keys` ("" for none):
## &"beside" (the count beside the sign), &"count_px" (its type), &"text"
## (the widest of the texts, whose room every tile keeps), and THE KEY GIVES
## WAY: &"cap" (the room every tile keeps for its cap, zero for none) and
## &"key_px" (its letters).
static func tray_style(area: Vector2, texts: Array[String], count_px: int, keys: Array[String], key_px: int) -> Dictionary:
	var font: Font = ThemePalette.font()
	var widest: String = ""
	for text: String in texts:
		if widest.is_empty() or font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, count_px).x > font.get_string_size(widest, HORIZONTAL_ALIGNMENT_LEFT, -1.0, count_px).x:
			widest = text
	var bare: Dictionary = _style_for(area, widest, count_px, Vector2.ZERO)
	# A key that has no room by itself takes no other tile's cap away.
	var fitting: Array[String] = []
	for key: String in keys:
		if not key.is_empty() and _cap_fits(area, _style_for(area, widest, count_px, Keycap.cap_size(key, UiStyle.MIN_TEXT_PX))):
			fitting.append(key)
	if fitting.is_empty():
		return bare
	for px: int in range(maxi(key_px, UiStyle.MIN_TEXT_PX), UiStyle.MIN_TEXT_PX - 1, -1):
		var cap: Vector2 = Vector2.ZERO
		for key: String in fitting:
			cap = cap.max(Keycap.cap_size(key, px))
		var style: Dictionary = _style_for(area, widest, count_px, cap)
		style[&"key_px"] = px
		# The count gives way only to the smallest cap.
		if _cap_fits(area, style) and (px == UiStyle.MIN_TEXT_PX or int(style[&"count_px"]) >= int(bare[&"count_px"])):
			return style
	return bare


## The shared face of tiles that write `widest`, with room for `cap`.
static func _style_for(area: Vector2, widest: String, count_px: int, cap: Vector2) -> Dictionary:
	var over: Dictionary = _face_over(area, widest, count_px, cap)
	var beside: Dictionary = _face_beside(area, widest, widest, count_px, cap)
	var sign: float = (over[&"tile"] as Rect2).size.x
	var side_by_side: bool = not over[&"clear"] or sign <= (beside[&"tile"] as Rect2).size.x
	if over[&"clear"] and sign >= SIGN_LEAST:
		side_by_side = area.y < area.x + TILE_TALLER - 1.0 and float(over[&"count_px"]) < float(beside[&"count_px"]) * COUNT_SHARE
	return {&"beside": side_by_side, &"count_px": int((beside if side_by_side else over)[&"count_px"]), &"text": widest, &"cap": cap, &"key_px": UiStyle.MIN_TEXT_PX}


## THE KEY GIVES WAY: whether a tile of this `style` has room for its cap.
static func _cap_fits(area: Vector2, style: Dictionary) -> bool:
	var parts: Dictionary = _face_of(area, style[&"text"], style)
	var pill: Rect2 = OperatorView.pill_box(parts[&"tile"], Vector2i.ZERO)
	var cap: Rect2 = parts[&"cap"]
	var clear: Rect2 = Rect2(Vector2.ZERO, area).grow(0.01 - CAP_INSET)
	# The line round the chosen piece is clear of the cap and of the outline.
	var line: Rect2 = pill.grow(OperatorView.edge_width((parts[&"tile"] as Rect2).size.x, true) * 0.5)
	return (parts[&"tile"] as Rect2).size.x >= SIGN_LEAST - 0.1 and cap.size.y <= pill.size.y * CAP_SHARE \
		and clear.encloses(cap) and clear.encloses(pill) \
		and not line.grow(LINE_CLEAR - 0.05).intersects(cap) \
		and Rect2(Vector2.ZERO, area).grow(-(UiStyle.BORDER_CONTROL + LINE_INSIDE)).encloses(line)


## Where a tile `area` large draws its parts (pure, A TILE'S FACE in the
## header): &"tile" (the square the sign's pill is drawn in), &"count" (the
## count's box) with &"count_px", &"cap" (the keycap, Rect2() for an empty
## `key` and for one without room) with &"key_px", and &"beside", whether the
## count stands beside the sign. `style` (tray_style()) is the tray's; without
## one the tile stands alone.
static func face(area: Vector2, count_text: String, count_px: int, key: String, key_px: int, style: Dictionary = {}) -> Dictionary:
	var shared: Dictionary = style if not style.is_empty() else tray_style(area, [count_text], count_px, [key], key_px)
	var parts: Dictionary = _face_of(area, count_text, shared)
	parts[&"key_px"] = int(shared[&"key_px"])
	var room: Rect2 = parts[&"cap"]
	if room.has_area():
		var cap: Vector2 = Keycap.cap_size(key, int(shared[&"key_px"])) if not key.is_empty() else Vector2.ZERO
		if cap.x <= 0.0 or cap.x > room.size.x:
			parts[&"cap"] = Rect2()
		elif shared[&"beside"]:
			parts[&"cap"] = Rect2((room.position + Vector2((room.size.x - cap.x) * 0.5, 0.0)).floor(), cap)
		else:
			parts[&"cap"] = Rect2(room.position, cap)
	return parts


## face() with the cap as large as the room the tray keeps for it.
static func _face_of(area: Vector2, count_text: String, style: Dictionary) -> Dictionary:
	if style[&"beside"]:
		return _face_beside(area, count_text, style[&"text"], int(style[&"count_px"]), style[&"cap"])
	return _face_over(area, count_text, int(style[&"count_px"]), style[&"cap"])


## The sign over the count, the cap in the leading top corner. The pill
## (with its heaviest, selected edge) moves right to clear the cap and
## shrinks only where the tile is too narrow; &"clear" is false where that
## would leave less than two thirds of it.
static func _face_over(area: Vector2, count_text: String, count_px: int, cap: Vector2) -> Dictionary:
	var font: Font = ThemePalette.font()
	var px: int = clampi(floori(area.y - SIGN_LEAST - 12.0), UiStyle.MIN_TEXT_PX, count_px)
	var side: float = minf(area.x - 10.0, area.y - float(px) - 12.0)
	var centre_x: float = area.x * 0.5
	var clear: bool = true
	if cap.x > 0.0:
		var edge: float = OperatorView.edge_width(side, true)
		var clear_from: float = CAP_INSET + cap.x + 2.0
		var room: float = area.x - KEY_INSET - clear_from
		var pill_w: float = side * OperatorView.PILL_WIDTH + edge
		if pill_w > room:
			# The chosen piece's line gets thinner with its pill.
			var fitted: float = side
			for pass_no: int in 5:
				fitted = maxf(1.0, (room - OperatorView.edge_width(fitted, true)) / OperatorView.PILL_WIDTH)
			fitted -= 0.02
			if fitted >= side * 0.67:
				side = fitted
				pill_w = side * OperatorView.PILL_WIDTH + OperatorView.edge_width(side, true)
		clear = pill_w <= room + 0.001
		if clear:
			centre_x = clampf(clear_from + pill_w * 0.5, area.x * 0.5, area.x - KEY_INSET - pill_w * 0.5)
	# The count stays centred on the whole tile (the cap is at the top).
	var width: float = font.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var tall: float = font.get_ascent(px) + font.get_descent(px)
	return {&"tile": Rect2(centre_x - side * 0.5, 4.0, side, side), &"count": Rect2((area.x - width) * 0.5, area.y - 5.0 - tall, width, tall), &"count_px": px,
		&"cap": Rect2(Vector2(CAP_INSET, CAP_INSET), cap) if cap.x > 0.0 else Rect2(), &"beside": false, &"clear": clear}


## The sign at the left, the count beside it with the cap under it, so the
## key never covers the sign, SIDE_PAD off the tile's sides; between them the
## line round the chosen piece (LINE_CLEAR, LINE_INSIDE). The count has the
## room of `widest`. It gives way, down to 12 px, while the sign is under
## SIGN_LEAST or the two do not fit the height; after it the gaps do.
static func _face_beside(area: Vector2, count_text: String, widest: String, count_px: int, cap: Vector2) -> Dictionary:
	var font: Font = ThemePalette.font()
	var px: int = maxi(count_px, UiStyle.MIN_TEXT_PX)
	var column: float = 0.0
	var tall: float = 0.0
	var side: float = 0.0
	var pad: float = clampf(PILL_PAD + (area.x - ThemePalette.MIN_TOUCH_TARGET) * 0.5, PILL_PAD, SIDE_PAD)
	var under: float = cap.y + 2.0 if cap.y > 0.0 else 0.0
	# Count and cap: the cap CAP_INSET off the lower edge, the count's box,
	# which has air over its digits, 1 px off the upper one.
	var high: float = area.y - (CAP_INSET + 1.0 if cap.y > 0.0 else 4.0)
	while true:
		tall = font.get_ascent(px) + font.get_descent(px)
		column = maxf(font.get_string_size(widest, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x, cap.x)
		side = minf(area.y - 8.0, _sign_beside(area.x - column, pad, 1.0))
		if px <= UiStyle.MIN_TEXT_PX or (side >= SIGN_LEAST and tall + under <= high):
			break
		px -= 1
	var gaps: float = 1.0
	while side < SIGN_LEAST and gaps > 0.4 and side < area.y - 8.0:
		gaps -= 0.1
		side = minf(minf(SIGN_LEAST, area.y - 8.0), _sign_beside(area.x - column, pad, gaps))
	# With a cap the line round the chosen piece keeps clear of the outline.
	var inside: float = UiStyle.BORDER_CONTROL + LINE_INSIDE + 0.05
	if cap.x > 0.0:
		var most: float = side
		for pass_no: int in 5:
			most = (area.x - inside - OperatorView.edge_width(most, true) - LINE_CLEAR - column - CAP_INSET) / OperatorView.PILL_WIDTH
		side = maxf(minf(side, SIGN_LEAST), minf(side, most))
	var width: float = font.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var pill_w: float = side * OperatorView.PILL_WIDTH
	var line: float = OperatorView.edge_width(side, true) * 0.5
	# Sign, gap and column as one block in the tile's middle.
	var between: float = line + LINE_CLEAR * gaps
	var left: float = maxf(line + maxf(LINE_INSIDE, pad - line) * gaps, (area.x - pill_w - between - column) * 0.5)
	if cap.x > 0.0:
		left = maxf(left, line + inside)
	var column_x: float = left + pill_w + between
	var top: float = (area.y - tall - under) * 0.5
	if cap.y > 0.0:
		top = minf(top, area.y - CAP_INSET - under - tall)
	top = maxf(1.0, top)
	return {&"tile": Rect2(left + (pill_w - side) * 0.5, (area.y - side) * 0.5, side, side), &"count": Rect2(column_x + (column - width) * 0.5, top, width, tall), &"count_px": px,
		&"cap": Rect2(Vector2(column_x + (column - cap.x) * 0.5, top + tall + 2.0).ceil(), cap) if cap.x > 0.0 else Rect2(), &"beside": true, &"clear": true}


## The largest sign whose pill, with the line round the chosen one, fits
## `room` px beside the count: `pad` off the tile's sides, LINE_CLEAR off the
## count, all three times `gaps`.
static func _sign_beside(room: float, pad: float, gaps: float) -> float:
	var side: float = SIGN_LEAST
	for pass_no: int in 5:
		var line: float = OperatorView.edge_width(side, true) * 0.5
		var free: float = room - 2.0 * line - (maxf(LINE_INSIDE, pad - line) + LINE_CLEAR + pad) * gaps
		side = maxf(1.0, free / OperatorView.PILL_WIDTH)
	return side - 0.02


## The face the shown tiles share (tray_style()): of the level's whole stock,
## so it stays as the stock goes down.
func _style(area: Vector2, key_px: int) -> Dictionary:
	var texts: Array[String] = []
	var keys: Array[String] = []
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		if tile_shown(op_type):
			texts.append("x%d" % maxi(_totals[op_type], _remaining[op_type]))
			keys.append(drawn_key(op_type))
	return tray_style(area, texts, ThemePalette.font_size(COUNT_PX), keys, key_px)


func _draw_button(button: Button, op_type: int) -> void:
	var left: int = _remaining[op_type]
	var available: bool = left > 0 and not _locked
	var key_size: int = ThemePalette.font_size(10)
	var key: String = drawn_key(op_type)
	var text: String = "x%d" % left
	var parts: Dictionary = face(button.size, text, ThemePalette.font_size(COUNT_PX), key, key_size, _style(button.size, key_size))
	if op_type == _wanted and _wanted_level > 0.0:
		button.draw_style_box(wanted_box(_wanted_level, UiStyle.high_contrast(), UiStyle.reduced_motion()), Rect2(Vector2.ZERO, button.size))
	OperatorView.draw_operator(button, parts[&"tile"], op_type, Vector2i.ZERO, 1.0 if available else 0.35, op_type == _armed, false, _light_of(op_type))
	var count: Rect2 = parts[&"count"]
	var count_px: int = parts[&"count_px"]
	var font: Font = ThemePalette.font()
	button.draw_string(font, Vector2(count.position.x, count.position.y + font.get_ascent(count_px)).round(), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, count_px, ThemePalette.text() if left > 0 else ThemePalette.danger())
	# Keyboard shortcut, as a keycap, where the tile has room for it.
	var cap: Rect2 = parts[&"cap"]
	_drawn[op_type] = key if cap.has_area() else ""
	if cap.has_area():
		Keycap.draw_cap(button.get_canvas_item(), cap, key, int(parts[&"key_px"]), Color(1.0, 1.0, 1.0, 1.0 if not _locked else 0.5))
