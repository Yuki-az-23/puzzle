extends RefCounted
## Shared colours, sizes and widget styling for every screen.
##
##     const ThemePalette := preload("res://src/ui/theme_palette.gd")
##     var label: Label = ThemePalette.make_label("Score", 18)
##     var button: Button = ThemePalette.make_button("Pulse", "Start pulse", "Runs the turn.")
##     ThemePalette.connect_changed(_on_setting_changed)     # in _ready()
##     func _on_setting_changed(_key: StringName, _value: Variant) -> void:
##         ThemePalette.restyle_tree(self)                   # re-applies fonts and styleboxes
##         queue_redraw()
##
## Everything is a static function that reads the SettingsManager autoload at
## call time (high_contrast_mode, color_blind_mode, font_scale,
## reduced_motion), so the values are always current. Nothing is cached: after
## SettingsManager.setting_changed call the functions again (restyle_tree()
## does that for widgets made with make_* / style_*). Without a SettingsManager
## in the tree (bare unit tests) the defaults are used.
##
## Colours follow spec 8.1, 14.3 and 14.6. Custom-drawn controls should take
## every colour from here instead of hard-coding it.

const GameTypes := preload("res://src/systems/game_types.gd")

## Smallest size of anything the player taps (spec: 44 px touch targets).
const MIN_TOUCH_TARGET: float = 44.0
## Pass this as a colour argument to mean "use the default".
const DEFAULT_COLOR: Color = Color(0.0, 0.0, 0.0, 0.0)

const _META_FONT: StringName = &"tp_font_size"
const _META_TINT: StringName = &"tp_tint"
const _META_KIND: StringName = &"tp_kind"


# ----------------------------------------------------------------------------
# Settings (safe to call without the autoload)
# ----------------------------------------------------------------------------

## The SettingsManager autoload, or null when it is not in the tree.
static func settings() -> Node:
	var loop: MainLoop = Engine.get_main_loop()
	if loop is SceneTree:
		var tree: SceneTree = loop
		if tree.root != null:
			return tree.root.get_node_or_null(^"SettingsManager")
	return null


## SettingsManager.high_contrast_mode (false without the autoload).
static func high_contrast() -> bool:
	var node: Node = settings()
	if node == null:
		return false
	var value: Variant = node.get(&"high_contrast_mode")
	return value is bool and value


## SettingsManager.reduced_motion (false without the autoload).
static func reduced_motion() -> bool:
	var node: Node = settings()
	if node == null:
		return false
	var value: Variant = node.get(&"reduced_motion")
	return value is bool and value


## SettingsManager.color_blind_mode (&"off" without the autoload).
static func color_blind_mode() -> StringName:
	var node: Node = settings()
	if node == null:
		return &"off"
	var value: Variant = node.get(&"color_blind_mode")
	if value is StringName or value is String:
		return StringName(value)
	return &"off"


## SettingsManager.font_scale, 0.8-2.0 (1.0 without the autoload).
static func font_scale() -> float:
	var node: Node = settings()
	if node == null:
		return 1.0
	var value: Variant = node.get(&"font_scale")
	if value is float or value is int:
		return clampf(float(value), 0.8, 2.0)
	return 1.0


## Connects `callback(key: StringName, value: Variant)` to
## SettingsManager.setting_changed. Does nothing without the autoload or when
## it is already connected.
static func connect_changed(callback: Callable) -> void:
	var node: Node = settings()
	if node == null or not node.has_signal(&"setting_changed"):
		return
	if not node.is_connected(&"setting_changed", callback):
		node.connect(&"setting_changed", callback)


## Undoes connect_changed().
static func disconnect_changed(callback: Callable) -> void:
	var node: Node = settings()
	if node != null and node.has_signal(&"setting_changed") and node.is_connected(&"setting_changed", callback):
		node.disconnect(&"setting_changed", callback)


# ----------------------------------------------------------------------------
# Colours
# ----------------------------------------------------------------------------

## Screen background (#0a0a1a; #1a1a1a in high contrast).
static func background() -> Color:
	return GameTypes.COLOR_BACKGROUND_HIGH_CONTRAST if high_contrast() else GameTypes.COLOR_BACKGROUND


## Fill of an empty grid cell.
static func cell_fill() -> Color:
	return Color("#0b0b0b") if high_contrast() else Color("#0e0e24")


## Grid lines (#1a1a3a; #3a3a6a in high contrast).
static func grid_line() -> Color:
	return GameTypes.COLOR_GRID_LINES_HIGH_CONTRAST if high_contrast() else GameTypes.COLOR_GRID_LINES


## Grid line width in pixels (1; 2 in high contrast).
static func grid_line_width() -> float:
	return 2.0 if high_contrast() else 1.0


## Border around the whole board and around cells that need emphasis.
static func cell_border() -> Color:
	return Color.WHITE if high_contrast() else Color("#2c2c5a")


## Wall cells.
static func wall() -> Color:
	return Color("#6a6a6a") if high_contrast() else Color("#2a2a4e")


## Panel fill (HUD, dialogs).
static func panel() -> Color:
	return Color("#000000") if high_contrast() else Color("#11112b")


## Panel border.
static func panel_border() -> Color:
	return Color.WHITE if high_contrast() else Color("#2c2c5a")


## Main text.
static func text() -> Color:
	return Color.WHITE if high_contrast() else Color("#e8eaff")


## Secondary text.
static func text_dim() -> Color:
	return Color("#dcdcdc") if high_contrast() else Color("#9aa0c8")


## Highlight colour for primary buttons and selections.
static func accent() -> Color:
	return Color("#ffe14d") if high_contrast() else Color("#8aa2ff")


## Keyboard-focus ring.
static func focus() -> Color:
	return Color("#ffe14d") if high_contrast() else Color.WHITE


## Success / equilibrium (#34d399).
static func good() -> Color:
	return GameTypes.COLOR_EQUILIBRIUM


## Failure / overload / rejected action (#dc2626; brighter in high contrast).
static func danger() -> Color:
	return Color("#ff5a5a") if high_contrast() else GameTypes.COLOR_OVERLOAD


## Stasis / disabled (#6b7280).
static func muted() -> Color:
	return GameTypes.COLOR_STASIS


## Chaos side of the entropy gauge.
static func chaos_color() -> Color:
	return Color("#ff5a5a") if high_contrast() else Color("#ef4444")


## Order side of the entropy gauge.
static func order_color() -> Color:
	return Color("#5aa0ff") if high_contrast() else Color("#3b82f6")


## Tile colour of an operator type (GameTypes.OpType).
static func operator_color(op_type: int) -> Color:
	return GameTypes.op_color(op_type)


## Fill colour of a particle type (GameTypes.ParticleType) for the current
## colour-blind mode. Shape and pattern, not colour, identify the type.
static func particle_color(type: int) -> Color:
	return GameTypes.particle_color(type, color_blind_mode())


## Outline colour of a particle (black in high contrast, spec 14.6).
static func particle_outline(type: int) -> Color:
	if high_contrast():
		return Color.BLACK
	return particle_color(type).lightened(0.45)


## Outline width of a particle in pixels for a particle of `radius`.
static func particle_outline_width(radius: float) -> float:
	var width: float = maxf(1.5, radius * 0.12)
	return maxf(2.0, width) if high_contrast() else width


## Black or white, whichever reads better on `fill`.
static func contrast_on(fill: Color) -> Color:
	return Color.BLACK if fill.get_luminance() > 0.55 else Color.WHITE


# ----------------------------------------------------------------------------
# Fonts
# ----------------------------------------------------------------------------

## The default font (no font assets are shipped).
static func font() -> Font:
	return ThemeDB.fallback_font


## `base` pixels scaled by SettingsManager.font_scale (never below 8).
static func font_size(base: int) -> int:
	return maxi(8, roundi(float(base) * font_scale()))


## Font size for text drawn inside something of a fixed pixel size (a grid
## cell): `fraction` of `extent`, nudged by font_scale but never larger than
## `max_fraction` of the extent.
static func fitted_font_size(extent: float, fraction: float, max_fraction: float = 0.5) -> int:
	var wanted: float = extent * fraction * font_scale()
	return maxi(8, roundi(minf(wanted, extent * max_fraction)))


# ----------------------------------------------------------------------------
# StyleBoxes
# ----------------------------------------------------------------------------

## Panel StyleBox: rounded, bordered. DEFAULT_COLOR arguments use panel() /
## panel_border().
static func panel_stylebox(bg: Color = DEFAULT_COLOR, border: Color = DEFAULT_COLOR, radius: int = 10, padding: int = 12) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = panel() if bg == DEFAULT_COLOR else bg
	box.border_color = panel_border() if border == DEFAULT_COLOR else border
	box.set_border_width_all(2 if high_contrast() else 1)
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(float(padding))
	return box


## Button StyleBox for `state`: &"normal", &"hover", &"pressed", &"disabled"
## or &"focus" (an outline only). `tint` colours the border and the pressed
## fill (DEFAULT_COLOR = accent()).
static func button_stylebox(state: StringName = &"normal", tint: Color = DEFAULT_COLOR) -> StyleBoxFlat:
	var hc: bool = high_contrast()
	var color: Color = accent() if tint == DEFAULT_COLOR else tint
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.set_corner_radius_all(8)
	box.set_border_width_all(2)
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 6.0
	var base: Color = Color("#000000") if hc else Color("#191938")
	match state:
		&"hover":
			box.bg_color = base.lerp(color, 0.22)
			box.border_color = color.lightened(0.2)
		&"pressed":
			box.bg_color = base.lerp(color, 0.5)
			box.border_color = Color.WHITE
		&"disabled":
			box.bg_color = base.darkened(0.2)
			box.border_color = Color("#8a8a8a") if hc else Color("#33334f")
		&"focus":
			box.draw_center = false
			box.border_color = focus()
			box.set_border_width_all(3)
			box.set_expand_margin_all(3.0)
		_:
			box.bg_color = base.lerp(color, 0.08)
			box.border_color = color
	return box


# ----------------------------------------------------------------------------
# Widgets
# ----------------------------------------------------------------------------

## (Re)applies fonts, colours and StyleBoxes to a Button. Remembers the
## arguments on the node so restyle_tree() can repeat it after a settings
## change. Also enforces the 44 px minimum touch target.
static func style_button(button: Button, base_font_size: int = 18, tint: Color = DEFAULT_COLOR) -> void:
	button.set_meta(_META_KIND, &"button")
	button.set_meta(_META_FONT, base_font_size)
	button.set_meta(_META_TINT, tint)
	button.add_theme_font_size_override(&"font_size", font_size(base_font_size))
	button.add_theme_stylebox_override(&"normal", button_stylebox(&"normal", tint))
	button.add_theme_stylebox_override(&"hover", button_stylebox(&"hover", tint))
	button.add_theme_stylebox_override(&"pressed", button_stylebox(&"pressed", tint))
	button.add_theme_stylebox_override(&"hover_pressed", button_stylebox(&"pressed", tint))
	button.add_theme_stylebox_override(&"disabled", button_stylebox(&"disabled", tint))
	button.add_theme_stylebox_override(&"focus", button_stylebox(&"focus", tint))
	button.add_theme_color_override(&"font_color", text())
	button.add_theme_color_override(&"font_hover_color", text())
	button.add_theme_color_override(&"font_focus_color", text())
	button.add_theme_color_override(&"font_pressed_color", Color.WHITE)
	button.add_theme_color_override(&"font_hover_pressed_color", Color.WHITE)
	button.add_theme_color_override(&"font_disabled_color", text_dim().darkened(0.25))
	var minimum: Vector2 = button.custom_minimum_size
	button.custom_minimum_size = Vector2(maxf(minimum.x, MIN_TOUCH_TARGET), maxf(minimum.y, MIN_TOUCH_TARGET))


## A styled Button with its screen-reader texts set. An empty `a11y_name`
## uses `text`.
static func make_button(text_value: String, a11y_name: String = "", a11y_description: String = "", base_font_size: int = 18, tint: Color = DEFAULT_COLOR) -> Button:
	var button: Button = Button.new()
	button.text = text_value
	button.focus_mode = Control.FOCUS_ALL
	button.accessibility_name = text_value if a11y_name.is_empty() else a11y_name
	button.accessibility_description = a11y_description
	button.tooltip_text = a11y_description
	style_button(button, base_font_size, tint)
	return button


## (Re)applies font size and colour to a Label (DEFAULT_COLOR = text()).
static func style_label(label: Label, base_font_size: int = 16, color: Color = DEFAULT_COLOR) -> void:
	label.set_meta(_META_KIND, &"label")
	label.set_meta(_META_FONT, base_font_size)
	label.set_meta(_META_TINT, color)
	label.add_theme_font_size_override(&"font_size", font_size(base_font_size))
	label.add_theme_color_override(&"font_color", text() if color == DEFAULT_COLOR else color)
	if high_contrast():
		label.add_theme_constant_override(&"outline_size", 4)
		label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	else:
		label.remove_theme_constant_override(&"outline_size")
		label.remove_theme_color_override(&"font_outline_color")


## A styled Label.
static func make_label(text_value: String, base_font_size: int = 16, color: Color = DEFAULT_COLOR) -> Label:
	var label: Label = Label.new()
	label.text = text_value
	style_label(label, base_font_size, color)
	return label


## (Re)applies the panel StyleBox to a PanelContainer or Panel.
static func style_panel(panel_node: Control, bg: Color = DEFAULT_COLOR, border: Color = DEFAULT_COLOR) -> void:
	panel_node.set_meta(_META_KIND, &"panel")
	panel_node.set_meta(_META_TINT, bg)
	panel_node.set_meta(_META_FONT, border)
	panel_node.add_theme_stylebox_override(&"panel", panel_stylebox(bg, border))


## Repeats style_button / style_label / style_panel on every widget below
## `root` (inclusive) that was styled through this class. Call it from a
## SettingsManager.setting_changed handler.
static func restyle_tree(root: Node) -> void:
	if root == null:
		return
	if root.has_meta(_META_KIND):
		var kind: StringName = root.get_meta(_META_KIND)
		match kind:
			&"button":
				if root is Button:
					var button_size: int = root.get_meta(_META_FONT, 18)
					var button_tint: Color = root.get_meta(_META_TINT, DEFAULT_COLOR)
					style_button(root as Button, button_size, button_tint)
			&"label":
				if root is Label:
					var label_size: int = root.get_meta(_META_FONT, 16)
					var label_color: Color = root.get_meta(_META_TINT, DEFAULT_COLOR)
					style_label(root as Label, label_size, label_color)
			&"panel":
				if root is Control:
					var panel_bg: Color = root.get_meta(_META_TINT, DEFAULT_COLOR)
					var panel_border_color: Color = root.get_meta(_META_FONT, DEFAULT_COLOR)
					style_panel(root as Control, panel_bg, panel_border_color)
	for child: Node in root.get_children():
		restyle_tree(child)


# ----------------------------------------------------------------------------
# Drawing helpers for custom controls
# ----------------------------------------------------------------------------

## Draws `text_value` centred on `center` (both axes) with an optional outline.
static func draw_text_centered(canvas: CanvasItem, center: Vector2, text_value: String, size: int, color: Color, outline: int = 0, outline_color: Color = Color.BLACK) -> void:
	if text_value.is_empty():
		return
	var face: Font = font()
	var extent: Vector2 = face.get_string_size(text_value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size)
	var origin: Vector2 = Vector2(center.x - extent.x * 0.5, center.y + (face.get_ascent(size) - face.get_descent(size)) * 0.5)
	if outline > 0:
		canvas.draw_string_outline(face, origin, text_value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, outline, outline_color)
	canvas.draw_string(face, origin, text_value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, color)


## Draws a solid arrow head (triangle) whose tip is at `tip`, pointing along
## `direction`, `length` long and `width` wide at the base.
static func draw_arrow_head(canvas: CanvasItem, tip: Vector2, direction: Vector2, length: float, width: float, color: Color) -> void:
	if length < 1.0 or width < 1.0 or direction == Vector2.ZERO:
		return
	var forward: Vector2 = direction.normalized()
	var side: Vector2 = Vector2(-forward.y, forward.x)
	var base: Vector2 = tip - forward * length
	var points: PackedVector2Array = PackedVector2Array([tip, base + side * width * 0.5, base - side * width * 0.5])
	canvas.draw_colored_polygon(points, color)


## Draws a dotted line from `from` to `to`.
static func draw_dotted_line(canvas: CanvasItem, from: Vector2, to: Vector2, color: Color, width: float = 2.0, dash: float = 5.0, gap: float = 5.0) -> void:
	var total: float = from.distance_to(to)
	if total < 0.5:
		return
	var direction: Vector2 = (to - from) / total
	var travelled: float = 0.0
	while travelled < total:
		var end: float = minf(travelled + dash, total)
		canvas.draw_line(from + direction * travelled, from + direction * end, color, width)
		travelled = end + gap
