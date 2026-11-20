extends Control
## One cell of the board (scene: grid_cell.tscn, a child of the board's
## GridContainer). Draws the cell itself: empty, wall, source (arrow in the
## source direction, particle shape in its type colour, how many it emits on
## the upcoming turn) or collector (accepted types and delivered / required).
## Operators and particles are drawn by other layers on top.
##
## The cell is the keyboard cursor: it takes focus, the movement keys (ui_up
## / ui_down / ui_left / ui_right: the arrows plus W A S D or whatever the
## player bound) move between cells through focus neighbours (set by the
## board) and Confirm (ui_accept: Enter / Space) emits `activated`. Pointer
## input is handled by the board, so the cell ignores the mouse. The board
## keeps accessibility_name / accessibility_description up to date through
## set_accessibility(); describe_kind() names the cell and describe_role()
## says what a wall, source or collector does (spec 14.1).
##
##     const GridCell := preload("res://src/grid/grid_cell.gd")

## Enter / Space was pressed while this cell had keyboard focus.
signal activated(pos: Vector2i)

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const Particle := preload("res://src/particles/particle.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")

const FLASH_SECONDS: float = 0.35

## Grid coordinates: x = column from the left, y = row from the top.
var grid_pos: Vector2i = Vector2i.ZERO
## GameTypes.CellKind.
var kind: int = GameTypes.CellKind.EMPTY
## Source cells: particle type, direction, density, number in the level's
## source list (0-based) and how many particles the upcoming turn emits.
var source_type: int = GameTypes.ParticleType.RED
var source_dir: Vector2i = GameTypes.DIR_RIGHT
var source_density: int = 1
var source_index: int = -1
var source_next_count: int = 0
## Collector cells: accepted particle types and progress in density units.
var collector_accepts: Array[int] = []
var collector_index: int = -1
var delivered: int = 0
var required: int = 0
## Number sources / collectors when the level has more than one of them.
var show_index: bool = false
## Debug wireframe mode: border and text labels only.
var wireframe: bool = false

var _flash_left: float = 0.0
var _flash_color: Color = Color.WHITE


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


## Sets the grid position and resets the cell to an empty cell.
func configure(pos: Vector2i) -> void:
	grid_pos = pos
	kind = GameTypes.CellKind.EMPTY
	name = "GridCell_%d_%d" % [pos.x, pos.y]
	queue_redraw()


## Makes this a wall cell.
func set_wall() -> void:
	kind = GameTypes.CellKind.WALL
	queue_redraw()


## Makes this a source cell.
func set_source(index: int, type: int, direction: Vector2i, density: int) -> void:
	kind = GameTypes.CellKind.SOURCE
	source_index = index
	source_type = type
	source_dir = direction
	source_density = density
	queue_redraw()


## Makes this a collector cell.
func set_collector(index: int, accepts: Array[int], required_density: int) -> void:
	kind = GameTypes.CellKind.COLLECTOR
	collector_index = index
	collector_accepts = accepts.duplicate()
	required = required_density
	queue_redraw()


## Updates a collector's delivered density.
func set_delivered(value: int) -> void:
	if delivered != value:
		delivered = value
		queue_redraw()


## Updates how many particles a source emits on the upcoming turn.
func set_next_count(value: int) -> void:
	if source_next_count != value:
		source_next_count = value
		queue_redraw()


## Screen-reader texts (spec 14.2).
func set_accessibility(a11y_name: String, a11y_description: String) -> void:
	if accessibility_name != a11y_name:
		accessibility_name = a11y_name
	if accessibility_description != a11y_description:
		accessibility_description = a11y_description


## "row 3, column 4" (1-based).
func where() -> String:
	return I18n.t("row %d, column %d") % [grid_pos.y + 1, grid_pos.x + 1]


## What the cell itself is, without operators or particles:
## "Empty cell", "Barrier", "Amplitude Emitter facing right, emits 2 next
## wave", "Observer for Amplitude, 3 of 7 delivered".
func describe_kind() -> String:
	match kind:
		GameTypes.CellKind.WALL:
			return Names.BARRIER
		GameTypes.CellKind.SOURCE:
			var type_name: String = GameTypes.particle_type_name(source_type)
			var facing: String = GameTypes.dir_word(source_dir)
			if source_density > 1:
				if source_next_count > 0:
					return I18n.tn("%s %s facing %s, density %d, emits %d next wave", "%s %s facing %s, density %d, emits %d next wave", source_next_count) % [
						type_name, Names.EMITTER, facing, source_density, source_next_count]
				return I18n.t("%s %s facing %s, density %d, emits nothing next wave") % [type_name, Names.EMITTER, facing, source_density]
			if source_next_count > 0:
				return I18n.tn("%s %s facing %s, emits %d next wave", "%s %s facing %s, emits %d next wave", source_next_count) % [
					type_name, Names.EMITTER, facing, source_next_count]
			return I18n.t("%s %s facing %s, emits nothing next wave") % [type_name, Names.EMITTER, facing]
		GameTypes.CellKind.COLLECTOR:
			return I18n.t("%s for %s, %d of %d delivered") % [Names.OBSERVER, accepts_text(), delivered, required]
	return I18n.t("Empty cell")


## What the cell does, for its accessibility_description (spec 14.1): a
## Barrier stops particles, an Emitter says what it emits and on the next
## wave, an Observer what it needs and what is left. "" for an empty cell (the
## board writes the placement instructions there). Every cell that is not
## empty also says that no operator can be placed on it.
func describe_role() -> String:
	match kind:
		GameTypes.CellKind.WALL:
			return I18n.t("A %s: a particle that runs into it is lost. No operator can be placed here.") % Names.BARRIER
		GameTypes.CellKind.SOURCE:
			var sentences: PackedStringArray = PackedStringArray()
			sentences.append(I18n.t("Emits %s particles of density %d, travelling %s, when you pulse.") % [
				GameTypes.particle_phrase(source_type), source_density, GameTypes.dir_word(source_dir)])
			if source_next_count > 0:
				sentences.append(I18n.tn("Next wave: %d particle.", "Next wave: %d particles.", source_next_count) % source_next_count)
			else:
				sentences.append(I18n.t("Emits nothing on the next wave."))
			sentences.append(I18n.t("Particles pass over it. No operator can be placed here."))
			return " ".join(sentences)
		GameTypes.CellKind.COLLECTOR:
			var sentences: PackedStringArray = PackedStringArray()
			if _accepts_any():
				sentences.append(I18n.t("Collects particles of any type."))
			else:
				sentences.append(I18n.t("Collects %s particles.") % accepts_text())
			if required <= 0:
				sentences.append(I18n.t("No density required: %d delivered.") % delivered)
			elif delivered >= required:
				sentences.append(I18n.t("Done: %d of %d density delivered.") % [delivered, required])
			else:
				sentences.append(I18n.t("Needs %d density in total: %d delivered, %d to go.") % [required, delivered, maxi(0, required - delivered)])
			if not _accepts_any():
				sentences.append(I18n.t("A particle of another type is lost here."))
			sentences.append(I18n.t("No operator can be placed here."))
			return " ".join(sentences)
	return ""


## "Amplitude", "Amplitude and Frequency", "Amplitude, Frequency and
## Resonance" or "any type".
func accepts_text() -> String:
	if _accepts_any():
		return I18n.t("any type")
	var names: PackedStringArray = PackedStringArray()
	for type: int in collector_accepts:
		names.append(GameTypes.particle_type_name(type))
	return I18n.join_list(names)


## True when the collector takes every particle type.
func _accepts_any() -> bool:
	return collector_accepts.is_empty() or collector_accepts.size() >= GameTypes.PARTICLE_TYPE_COUNT


## Brief coloured highlight (rejected placement, collection, reduced-motion
## step highlight).
func flash(color: Color) -> void:
	_flash_color = color
	_flash_left = FLASH_SECONDS
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_flash_left = maxf(0.0, _flash_left - delta)
	queue_redraw()
	if _flash_left <= 0.0:
		set_process(false)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		accept_event()
		activated.emit(grid_pos)


func _draw() -> void:
	var extent: float = minf(size.x, size.y)
	if extent < 4.0:
		return
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	var center: Vector2 = size * 0.5
	var line_width: float = ThemePalette.grid_line_width()
	draw_rect(rect, ThemePalette.cell_fill(), true)
	draw_rect(rect.grow(-line_width * 0.5), ThemePalette.grid_line(), false, line_width)

	if wireframe:
		_draw_wireframe(center, extent)
	else:
		match kind:
			GameTypes.CellKind.WALL:
				_draw_wall(rect, extent)
			GameTypes.CellKind.SOURCE:
				_draw_source(center, extent)
			GameTypes.CellKind.COLLECTOR:
				_draw_collector(center, extent)

	if _flash_left > 0.0:
		var strength: float = _flash_left / FLASH_SECONDS
		draw_rect(rect, Color(_flash_color.r, _flash_color.g, _flash_color.b, 0.4 * strength), true)
		draw_rect(rect.grow(-2.0), Color(_flash_color.r, _flash_color.g, _flash_color.b, strength), false, 3.0)


## The drawn number of an Emitter ("E1") or Observer ("O2") cell, from
## Names; "" for any other cell. Drawn only when the level has several.
func index_tag() -> String:
	match kind:
		GameTypes.CellKind.SOURCE:
			return Names.emitter_tag(source_index)
		GameTypes.CellKind.COLLECTOR:
			return Names.observer_tag(collector_index)
	return ""


## The debug wireframe's label: "#" for a Barrier, "ER>" for an Emitter of
## Resonance facing right (E, the particle letter, the arrow), "O 1/4" for an
## Observer with 1 of 4 delivered, "" for an empty cell. The initials come
## from Names, like the index tags.
func wireframe_text() -> String:
	match kind:
		GameTypes.CellKind.WALL:
			return "#"
		GameTypes.CellKind.SOURCE:
			return "%s%s%s" % [Names.emitter_initial(), GameTypes.particle_type_letter(source_type), GameTypes.dir_arrow(source_dir)]
		GameTypes.CellKind.COLLECTOR:
			return "%s %d/%d" % [Names.observer_initial(), delivered, required]
	return ""


func _draw_wireframe(center: Vector2, extent: float) -> void:
	var text: String = wireframe_text()
	if not text.is_empty():
		ThemePalette.draw_text_centered(self, center, text, maxi(8, roundi(extent * 0.24)), ThemePalette.text())


func _draw_wall(rect: Rect2, extent: float) -> void:
	var inner: Rect2 = rect.grow(-extent * 0.06)
	var color: Color = ThemePalette.wall()
	draw_rect(inner, color, true)
	# Brick-like hatch so walls do not rely on colour alone.
	var dark: Color = color.darkened(0.45)
	var step: float = inner.size.y / 3.0
	for row: int in range(1, 3):
		var y: float = inner.position.y + step * float(row)
		draw_line(Vector2(inner.position.x, y), Vector2(inner.end.x, y), dark, 2.0)
	for row: int in 3:
		var shift: float = 0.33 if row % 2 == 0 else 0.66
		var x: float = inner.position.x + inner.size.x * shift
		var top: float = inner.position.y + step * float(row)
		draw_line(Vector2(x, top), Vector2(x, top + step), dark, 2.0)
	draw_rect(inner, color.lightened(0.25), false, 2.0)


func _draw_source(center: Vector2, extent: float) -> void:
	var color: Color = ThemePalette.particle_color(source_type)
	var facing: Vector2 = Vector2(source_dir)
	var frame: Rect2 = Rect2(center - Vector2(extent, extent) * 0.42, Vector2(extent, extent) * 0.84)
	draw_rect(frame, Color(color.r, color.g, color.b, 0.16), true)
	draw_rect(frame, color, false, maxf(2.0, extent * 0.04))
	# The particle shape it emits, behind an arrow pointing where they go.
	Particle.draw_icon(
		self, center - facing * extent * 0.14, extent * 0.17, source_type,
		GameTypes.ParticleState.DRIFTING, str(source_density) if source_density > 1 else "")
	var tip: Vector2 = center + facing * extent * 0.4
	ThemePalette.draw_arrow_head(self, tip + facing * 2.0, facing, extent * 0.2 + 3.0, extent * 0.36 + 5.0, Color(0.0, 0.0, 0.0, 0.8))
	ThemePalette.draw_arrow_head(self, tip, facing, extent * 0.18, extent * 0.3, Color.WHITE)
	# How many particles the upcoming turn emits, in the corner behind the arrow.
	var corner_size: int = ThemePalette.fitted_font_size(extent, 0.2, 0.26)
	var side: Vector2 = Vector2(absf(facing.y), absf(facing.x))
	var count_pos: Vector2 = center - facing * extent * 0.27 + side * extent * 0.27
	var inside: Rect2 = frame.grow(-maxf(2.0, extent * 0.04))
	if source_next_count > 0:
		var count_text: String = "x%d" % source_next_count
		ThemePalette.draw_text_centered(self, corner_center(count_pos, count_text, corner_size, inside), count_text, corner_size, ThemePalette.text(), 3)
	if show_index:
		var index_pos: Vector2 = center - facing * extent * 0.27 - side * extent * 0.27
		var index_text: String = index_tag()
		ThemePalette.draw_text_centered(self, corner_center(index_pos, index_text, corner_size, inside), index_text, corner_size, ThemePalette.text_dim(), 3)


## Where to centre a corner label (`text` at `px`, drawn with
## ThemePalette.draw_text_centered) wanted at `wanted`, so its whole line box
## stays inside `room`: the box spans the font's full ascent and descent, so
## an accent above a capital ("Ź2" in Polish, spec 15.22) or a descender is
## never cut by the frame or the cell's edge. A label wider or taller than
## `room` is centred in it. Pure.
static func corner_center(wanted: Vector2, text: String, px: int, room: Rect2) -> Vector2:
	var face: Font = ThemePalette.font()
	var half: Vector2 = Vector2(
		face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x,
		face.get_ascent(px) + face.get_descent(px)) * 0.5
	var at: Vector2 = wanted
	for axis: int in 2:
		var low: float = room.position[axis] + half[axis]
		var high: float = room.end[axis] - half[axis]
		at[axis] = room.get_center()[axis] if low > high else clampf(wanted[axis], low, high)
	return at


func _draw_collector(center: Vector2, extent: float) -> void:
	var met: bool = required > 0 and delivered >= required
	var any_type: bool = collector_accepts.is_empty() or collector_accepts.size() >= GameTypes.PARTICLE_TYPE_COUNT
	var color: Color = Color.WHITE if any_type else ThemePalette.particle_color(collector_accepts[0])
	var ring: Color = ThemePalette.good() if met else color
	# Target rings.
	draw_circle(center, extent * 0.42, Color(ring.r, ring.g, ring.b, 0.14))
	draw_arc(center, extent * 0.42, 0.0, TAU, 40, ring, maxf(2.0, extent * 0.05), true)
	draw_arc(center, extent * 0.3, 0.0, TAU, 32, Color(ring.r, ring.g, ring.b, 0.55), maxf(1.5, extent * 0.025), true)
	# Progress arc on the outer ring.
	if required > 0 and delivered > 0:
		var fraction: float = clampf(float(delivered) / float(required), 0.0, 1.0)
		draw_arc(center, extent * 0.42, -PI * 0.5, -PI * 0.5 + TAU * fraction, 40, ThemePalette.good(), maxf(3.0, extent * 0.08), true)
	# Accepted types as small shapes along the top ("*" = any type).
	var icon_radius: float = extent * 0.085
	if any_type:
		ThemePalette.draw_text_centered(self, center - Vector2(0.0, extent * 0.2), I18n.t("any").to_upper(), ThemePalette.fitted_font_size(extent, 0.16, 0.2), ThemePalette.text(), 3)
	else:
		var total: int = collector_accepts.size()
		for i: int in total:
			var offset: float = (float(i) - float(total - 1) * 0.5) * icon_radius * 2.6
			Particle.draw_icon(self, center + Vector2(offset, -extent * 0.17), icon_radius, collector_accepts[i])
	# Delivered / required.
	var progress_size: int = ThemePalette.fitted_font_size(extent, 0.22, 0.28)
	var progress_color: Color = ThemePalette.good() if met else ThemePalette.text()
	ThemePalette.draw_text_centered(self, center + Vector2(0.0, extent * 0.14), "%d/%d" % [delivered, required], progress_size, progress_color, 3)
	if show_index:
		ThemePalette.draw_text_centered(
			self, Vector2(extent * 0.15, extent * 0.13), index_tag(),
			ThemePalette.fitted_font_size(extent, 0.16, 0.2), ThemePalette.text_dim(), 3)
