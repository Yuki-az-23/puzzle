extends Control
## One cell of the board (scene: grid_cell.tscn, a child of the board's
## GridContainer). Draws the cell itself: empty, wall, source (arrow in the
## source direction, particle shape in its type colour, how many it emits on
## the upcoming turn) or collector (accepted types, delivered / need and, for
## a waiting Observer, its waiting marks; spec 15.29).
## On the board the cells' ground and glass (and a Barrier's whole picture)
## are not the cell's: the board sets `glass_by_grid`, and the GridContainer
## draws them for every cell at once (src/grid/grid_glass.gd, GridGlass), so
## an empty cell or a Barrier draws nothing in _draw() and an Emitter or
## Observer only its Glow, Content and Refused children. The tutorial's
## cells (and wireframe) still draw all of it here; GridGlass follows the
## shapes and tokens of LOOK below, so a change to them goes in both.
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
##
## LOOK (Dark Stage, docs/superpowers/specs/2026-11-20-game-look-design.md)
##   The landing page's sample board (look port T4). The ground, glass and
##   Barrier below are drawn by GridGlass on the board and by this cell
##   only where `glass_by_grid` is false. Every cell has board.bg
##   under it and, inset by GLASS_INSET of the cell, a rounded square
##   (radius GLASS_RADIUS of the cell; glass_rect(), rounded_points()): a
##   cell.glass fill (white 5 %), a 1 px cell.edge (7 %) and a 1 px cell.top
##   light along its top corners (12 %). High contrast: an opaque #26262b
##   fill and a 2 px white edge. A Barrier is the same shape in wall.fill
##   (ink 10 %; #7a7a80 in high contrast, 3:1 against the cell) with a 2 px brick hatch in wall.hatch (30 %) and
##   a 2 px wall.edge (40 %; both white in high contrast). An Emitter
##   keeps its arrow, particle icon and counts over a still orb (0.3 of the
##   cell) in the particle colour, its halo breathing; an Observer keeps its
##   accepted types and counts inside a track (OBSERVER_TRACK) that fills
##   clockwise from the top in collector.fill (light.solus; #ffe14d in high
##   contrast) up to observer_light(), and an inner ring (OBSERVER_RING) in
##   collector.ring (light.solus at 45 %; white and wider in high contrast).
##   Debug wireframe: the flat cell, its border and the text label only. The
##   orb and the rings are the statics draw_emitter_orb() and
##   draw_observer_rings().
##
## WAITING (spec 15.29)
##   An Observer counts against its `need` (required + waiting marks), which
##   the board gives with set_need(need, marks) after each wave's replay;
##   set_collector() starts it at `required` with no marks. A rise in need
##   lowers the ring's target, and the ring eases down to it like any other
##   change (LIGHT below), never in one frame. The marks (waiting_marks(),
##   0..GameTypes.WAITING_CAP) are drawn as up to three small calm rings with
##   a quarter wedge (a "◔"), MARK_* below, set into the bottom of the
##   rings, which leave a window for them: a stage.muted ring and a
##   light.solus wedge, shapes so they never rest on
##   colour alone, never red. They are drawn only when the cell is at least
##   MARKS_MIN_EXTENT px (marks_shown(); the HUD row always shows them), in
##   every contrast and motion mode. The descriptions name the need and, with marks,
##   say how long it waited ("O2 has waited 2 waves; it now asks for 6.").
##
## LIGHT
##   `observer_light()` is the Observer's shown fill. It eases towards
##   StageLight.observer_fill(delivered, need) at no more than
##   1 / UiStyle.LIGHT_EASE_MIN per second (real seconds of _process, both
##   ways, so a rewind never cuts it), and jumps there under reduced motion.
##   set_collector() shows the fill of a freshly built Observer at once.
##   `collected()` (a particle arrived) only nudges that easing; there is no
##   flash. `refused()` is the "not here" cue (look port design section 7,
##   owner answer 3): a rose-red edge (board.refused, #ff4d6a) on the cell's
##   own rounded glass square, never a dot or a fill (the Amplitude particle
##   is red too), and never a shake. Its level is a StageLight: it rises
##   over StageLight.RISE_SECONDS (0.5 s) and falls over FALL_SECONDS (0.8 s),
##   real seconds. A soft glow of fainter lines just inside and outside the
##   edge (at most REFUSED_GLOW_MAX, 40 % of an additive halo) goes with it,
##   not in high contrast or under reduced motion. Reduced motion: a still
##   edge, shown at once, for REFUSED_STILL_SECONDS (1.3 s), no glow (a 3 px
##   line on one cell, not a light). High contrast: a wider edge with a
##   white line inside it, no glow. `refused_level()` is that cue's strength
##   0..1. (The grey cross of a lost particle is the ParticleSpawner's and
##   stays grey.) An Emitter
##   breathes: a child Node2D "Glow" (additive
##   LightTextures.halo(), GLOW_SCALE of the cell) in the
##   particle colour at alpha emitter_glow_alpha(t) = 0.25 + 0.15 *
##   StageLight.breath(t); its cell processes for as long as it exists. A
##   full Observer gets the same halo in light.solus at OBSERVER_GLOW_ALPHA,
##   eased in and out over LIGHT_EASE_MIN. `glow_shown()`: never in high
##   contrast, under reduced motion or in wireframe (the breath then stops);
##   the Observer's fill stays in every mode.
##
## DRAW ORDER (Emitter and Observer cells)
##   The cell's _draw() paints board.bg and the glass (on the board the
##   GridContainer paints them for all cells at once, under the cells:
##   `glass_by_grid`, GridGlass); then the "Glow" child
##   adds the halo; then the last child, "Content" (CellContent), draws the
##   orb, the rings, the arrow, the icons and the counts through
##   _draw_content(), so the light sits behind them. Content redraws whenever
##   the cell does (the cell's `draw` signal). Both children are Node2Ds:
##   they take no input and change no layout. Wireframe draws everything in
##   the cell itself and Content draws nothing. A cell that was refused()
##   gets one more Node2D, "Refused", kept as its very last child, so the
##   darkening and the cross read above the content.

## Enter / Space was pressed while this cell had keyboard focus.
signal activated(pos: Vector2i)

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const Particle := preload("res://src/particles/particle.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const LightTextures := preload("res://src/ui/light_textures.gd")

## The glass square's inset and corner radius as shares of the cell.
const GLASS_INSET: float = 0.07
const GLASS_RADIUS: float = 0.16
## The Observer's track (where its fill arc runs) and its inner ring, as
## radii in shares of the cell. The sample board's 0.34 and 0.22 hold only
## an icon; the game's Observer holds its accepted types and its count, so
## both rings sit outside them (look port T4 review): everything inside is
## laid out by observer_layout() within the inner ring's clear circle.
const OBSERVER_TRACK: float = 0.395
const OBSERVER_RING: float = 0.335
## The fill arc's and the track's widths as shares of the cell.
const OBSERVER_FILL_WIDTH: float = 0.07
const OBSERVER_TRACK_WIDTH: float = 0.045
## Space Grotesk's digits and capitals reach 0.36 em above and below the
## centre draw_text_centered() gives (measured: ascent 1.0 em, descent
## 0.3 em, cap height 0.7 em), the box observer_layout() fits.
const GLYPH_HALF_EM: float = 0.36
## Points per rounded corner.
const CORNER_SEGMENTS: int = 6
## The Emitter halo's alpha: base plus the breath's swing.
const EMITTER_GLOW_BASE: float = 0.25
const EMITTER_GLOW_BREATH: float = 0.15
## A full Observer's halo alpha.
const OBSERVER_GLOW_ALPHA: float = 0.5
## refused(): the red edge's width as a share of the cell (at least
## REFUSED_MIN_WIDTH px), the strongest alpha of its soft glow lines, how
## long reduced motion shows the still edge, and the extra width and the
## white inner line of high contrast.
const REFUSED_WIDTH: float = 0.045
const REFUSED_MIN_WIDTH: float = 3.0
const REFUSED_GLOW_MAX: float = 0.4
const REFUSED_GLOW_LINES: int = 3
const REFUSED_STILL_SECONDS: float = 1.3
const REFUSED_CONTRAST_EXTRA: float = 2.0
const REFUSED_INNER_LINE: float = 2.0
## The halo's side as a share of the cell (the texture fades out well
## inside its square, so the light stays on its own cell).
const GLOW_SCALE: float = 1.0
## Waiting marks (spec 15.29): drawn on cells at least this many px; a
## mark's radius (never under MARK_MIN_PX) and the distance between marks as
## shares of the cell. The marks sit on an arc round the bottom, centred in
## the band between the inner ring's clear circle (observer_layout()'s
## `clear`, which the content never passes and which does not change with
## the count, so the marks never move while it does) and the cell's edge,
## and a mark is MARK_RADIUS of the cell unless that band is narrower (then
## it fills the band: about 0.07 at 48 px). The track, the inner ring and
## the fill arc leave a window there (observer_layout()'s `gap`), so a mark
## never lies on a ring or the fill. The marks are beads set into the glass
## square's bottom edge (they are too large to fit inside the glass): each
## lies on its own board.bg disc, MARK_RIM_PX wider, and a bezel in
## cell.edge (the glass outline's colour and width, observer_layout()'s
## `bezel_width`) runs round that disc, so the outline loops round every
## bead and is never broken. A mark is never under 3 px, so its wedge stays
## readable at the smallest drawn cell.
const MARKS_MIN_EXTENT: float = 48.0
const MARK_RADIUS: float = 0.08
const MARK_MIN_PX: float = 3.0
const MARK_STEP: float = 0.12
const MARK_RIM_PX: float = 1.0

## Grid coordinates: x = column from the left, y = row from the top.
var grid_pos: Vector2i = Vector2i.ZERO
## GameTypes.CellKind.
var kind: int = GameTypes.CellKind.EMPTY
## Source cells: particle type, direction, density, number in the level's
## source list (0-based) and how many particles the upcoming turn emits
## (drawn as "x3" on a dark plate, "x0" dim when it is silent this wave;
## -1 = nothing to say, the level is over: no count is drawn).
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
## What the Observer asks for now: required + its waiting marks (spec 15.29).
var need: int = 0
var _waiting_marks: int = 0
## Number sources / collectors when the level has more than one of them.
var show_index: bool = false
## Debug wireframe mode: border and text labels only.
var wireframe: bool = false
## The board draws this cell's ground and glass (or Barrier) for every
## cell at once (src/grid/grid_glass.gd, GridGlass); the cell then draws
## neither, only its Glow, Content and refused children. The tutorial's
## cells keep false and draw their own. Ignored in wireframe.
var glass_by_grid: bool = false

var _observer_light: float = 0.0
var _glow_level: float = 0.0
var _breath_time: float = 0.0
var _glow: CellGlow = null
var _content: CellContent = null
var _refused_light: StageLight = StageLight.new()
var _refused_still: float = 0.0
var _refused_node: CellRefused = null


## The halo of an Emitter or a full Observer, drawn over the glass with the
## additive material and under the CellContent sibling. Its tint and alpha
## are its modulate; it draws nothing in high contrast or under reduced
## motion.
class CellGlow:
	extends Node2D

	func _draw() -> void:
		if modulate.a <= 0.0 or ThemePalette.high_contrast() or ThemePalette.reduced_motion():
			return
		var host: Control = get_parent() as Control
		if host == null:
			return
		var side: float = minf(host.size.x, host.size.y) * GLOW_SCALE
		if side <= 0.0:
			return
		var square: Vector2 = Vector2(side, side)
		draw_texture_rect(LightTextures.halo(), Rect2(host.size * 0.5 - square * 0.5, square), false)


## What sits on an Emitter or Observer (orb, rings, arrow, icons, counts):
## the cell's last child, so it draws after the Glow, whose light stays
## behind it. It redraws whenever its cell does.
class CellContent:
	extends Node2D

	func _draw() -> void:
		var host: Node = get_parent()
		if host != null:
			host.call(&"_draw_content", self)


## The refused() cue (see LIGHT in the header): the board.refused edge on
## the cell's glass square at the strength of the cell's refused light; the
## cell's last child, so it reads above the content. Its lines stay inside
## the cell (the glow's outer lines in the glass inset), so a neighbour
## drawn later never cuts them.
class CellRefused:
	extends Node2D

	var strength: float = 0.0

	func _draw() -> void:
		if strength <= 0.0:
			return
		var host: Control = get_parent() as Control
		if host == null:
			return
		var extent: float = minf(host.size.x, host.size.y)
		if extent < 4.0:
			return
		var red: Color = UiStyle.color(&"board.refused")
		# The outer script's statics, through the host (an inner class
		# cannot name them).
		var lines: Array = host.call(&"refused_lines", host.size, strength, ThemePalette.high_contrast(), ThemePalette.reduced_motion())
		for line: Dictionary in lines:
			var points: PackedVector2Array = host.call(&"rounded_points", line["rect"], line["radius"])
			points.append(points[0])
			var tint: Color = Color.WHITE if line["white"] else red
			draw_polyline(points, Color(tint.r, tint.g, tint.b, float(line["alpha"])), line["width"], true)


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	resized.connect(_on_resized)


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
	_ensure_glow()
	set_process(true)  # the breath
	queue_redraw()


## Makes this a collector cell.
func set_collector(index: int, accepts: Array[int], required_density: int) -> void:
	kind = GameTypes.CellKind.COLLECTOR
	collector_index = index
	collector_accepts = accepts.duplicate()
	required = required_density
	need = required_density
	_waiting_marks = 0
	# A freshly built Observer shows its fill at once; deliveries ease.
	_observer_light = StageLight.observer_fill(delivered, need)
	_glow_level = 1.0 if _observer_light >= 1.0 else 0.0
	_ensure_glow()
	_update_glow()
	queue_redraw()


## Updates a collector's delivered density. The ring eases to it (at once
## under reduced motion).
func set_delivered(value: int) -> void:
	if delivered != value:
		delivered = value
		if ThemePalette.reduced_motion():
			_observer_light = StageLight.observer_fill(delivered, need)
		set_process(true)
		queue_redraw()


## A waiting Observer's need (required + marks) and its waiting marks
## (clamped to 0..GameTypes.WAITING_CAP; spec 15.29). The ring eases to the
## new share (at once under reduced motion, or with `at_once`, for a cell
## just built from a resumed session).
func set_need(p_need: int, waiting: int, at_once: bool = false) -> void:
	var marks: int = clampi(waiting, 0, GameTypes.WAITING_CAP)
	if need == p_need and _waiting_marks == marks:
		return
	need = p_need
	_waiting_marks = marks
	if at_once or ThemePalette.reduced_motion():
		_observer_light = StageLight.observer_fill(delivered, need)
		_glow_level = 1.0 if _observer_light >= 1.0 else 0.0
	set_process(true)
	queue_redraw()


## The waiting marks shown on this Observer (0 for any other cell).
func waiting_marks() -> int:
	return _waiting_marks if kind == GameTypes.CellKind.COLLECTOR else 0


## Whether the cell draws its waiting marks: an Observer cell at least
## MARKS_MIN_EXTENT px, outside the debug wireframe. Every contrast and
## motion mode keeps them (they are shapes, not light).
func marks_shown() -> bool:
	return kind == GameTypes.CellKind.COLLECTOR and not wireframe and minf(size.x, size.y) >= MARKS_MIN_EXTENT


## The Observer's shown fill 0..1 (see LIGHT in the header); 0 for any
## other cell.
func observer_light() -> float:
	return _observer_light if kind == GameTypes.CellKind.COLLECTOR else 0.0


## A particle reached this Observer: only nudges the eased fill (the
## delivery itself arrives through set_delivered()). No flash.
func collected() -> void:
	set_process(true)
	queue_redraw()


## A placement or a particle was refused here: a red edge rises on the
## cell's glass square and falls (see LIGHT in the header); under reduced
## motion a still edge for REFUSED_STILL_SECONDS. Never a dot, never a
## shake. Again while it shows: rises again from where it is.
func refused() -> void:
	if _refused_node == null:
		_refused_node = CellRefused.new()
		_refused_node.name = "Refused"
		add_child(_refused_node)
	_keep_refused_last()
	if ThemePalette.reduced_motion():
		_refused_still = REFUSED_STILL_SECONDS
		_refused_node.strength = refused_level()
		_refused_node.queue_redraw()
	else:
		_refused_light.hit()
	set_process(true)


## The refused() cue's strength 0..1 (0 when it is not showing).
func refused_level() -> float:
	return maxf(_refused_light.level, 1.0 if _refused_still > 0.0 else 0.0)


## The lines of the refused() edge on a cell of `cell_size` at `level`
## (pure): [{rect, radius, width, alpha, white}], drawn in order. The edge
## is the glass square itself (glass_rect(), GLASS_RADIUS); high contrast
## makes it REFUSED_CONTRAST_EXTRA wider with a white REFUSED_INNER_LINE
## inside it; elsewhere, unless `reduced`, REFUSED_GLOW_LINES fainter lines
## on each side of it (alpha at most REFUSED_GLOW_MAX x level) are its glow.
static func refused_lines(cell_size: Vector2, level: float, high_contrast: bool, reduced: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var extent: float = minf(cell_size.x, cell_size.y)
	if level <= 0.0 or extent <= 0.0:
		return out
	var rect: Rect2 = glass_rect(cell_size)
	var radius: float = extent * GLASS_RADIUS
	# The glass inset: how far a line may reach out of the glass square and
	# stay inside the cell (its outer edge, half its width included).
	var room: float = extent * GLASS_INSET
	var width: float = maxf(REFUSED_MIN_WIDTH, extent * REFUSED_WIDTH)
	if high_contrast:
		var wide: float = width + REFUSED_CONTRAST_EXTRA
		var grow: float = _refused_grow(0.0, wide, room)
		out.append(_refused_line(rect, radius, grow, wide, level, false))
		var inset: float = wide * 0.5 + REFUSED_INNER_LINE * 0.5
		out.append(_refused_line(rect, radius, grow - inset, REFUSED_INNER_LINE, level, true))
		return out
	if not reduced:
		var glow: float = width * 0.7
		for i: int in REFUSED_GLOW_LINES:
			var share: float = float(i + 1) / float(REFUSED_GLOW_LINES + 1)
			var alpha: float = REFUSED_GLOW_MAX * (1.0 - share) * level
			# inward lines keep the square at least half the glass (never a dot)
			var inward: float = minf(glow * float(i + 1), minf(rect.size.x, rect.size.y) * 0.25 * float(i + 1) / float(REFUSED_GLOW_LINES))
			out.append(_refused_line(rect, radius, _refused_grow(room * share, glow, room), glow, alpha, false))
			out.append(_refused_line(rect, radius, -inward, glow, alpha, false))
	out.append(_refused_line(rect, radius, _refused_grow(0.0, width, room), width, level, false))
	return out


## How far a refused line of `line_width` may grow out of the glass square:
## `wanted`, or less, so its outer edge stays within `room` (in the cell).
static func _refused_grow(wanted: float, line_width: float, room: float) -> float:
	return minf(wanted, room - line_width * 0.5)


static func _refused_line(rect: Rect2, radius: float, grow: float, line_width: float, alpha: float, white: bool) -> Dictionary:
	return {"rect": rect.grow(grow), "radius": maxf(radius + grow, 1.0), "width": line_width, "alpha": alpha, "white": white}


func _keep_refused_last() -> void:
	if _refused_node != null and _refused_node.get_index() != get_child_count() - 1:
		move_child(_refused_node, -1)


## Whether the halo shows: an Emitter, or an Observer whose halo has not
## faded out; never in high contrast, under reduced motion or in wireframe.
func glow_shown() -> bool:
	if wireframe or ThemePalette.high_contrast() or ThemePalette.reduced_motion():
		return false
	match kind:
		GameTypes.CellKind.SOURCE:
			return true
		GameTypes.CellKind.COLLECTOR:
			return _glow_level > 0.0
	return false


## The Emitter halo's alpha at `time_sec`: 0.25 + 0.15 * breath, 0.25..0.40.
static func emitter_glow_alpha(time_sec: float) -> float:
	return EMITTER_GLOW_BASE + EMITTER_GLOW_BREATH * StageLight.breath(time_sec)


## The glass square of a cell of `cell_size`: inset by GLASS_INSET of its
## shorter side. Pure.
static func glass_rect(cell_size: Vector2) -> Rect2:
	var inset: float = minf(cell_size.x, cell_size.y) * GLASS_INSET
	return Rect2(Vector2.ZERO, cell_size).grow(-inset)


## The outline of `rect` with corners rounded by `radius` (clamped to half
## its shorter side), clockwise from the top-left corner, not closed: the
## first 2 x (CORNER_SEGMENTS + 1) points are the two top corners. Pure.
static func rounded_points(rect: Rect2, radius: float) -> PackedVector2Array:
	var r: float = clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	var points: PackedVector2Array = PackedVector2Array()
	points.append_array(_corner(Vector2(rect.position.x + r, rect.position.y + r), r, PI))
	points.append_array(_corner(Vector2(rect.end.x - r, rect.position.y + r), r, PI * 1.5))
	points.append_array(_corner(Vector2(rect.end.x - r, rect.end.y - r), r, 0.0))
	points.append_array(_corner(Vector2(rect.position.x + r, rect.end.y - r), r, PI * 0.5))
	return points


## A quarter circle round `center` from `from_angle`, clockwise on screen.
static func _corner(center: Vector2, radius: float, from_angle: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in CORNER_SEGMENTS + 1:
		var angle: float = from_angle + PI * 0.5 * float(i) / float(CORNER_SEGMENTS)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points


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
			return I18n.t("%s for %s, %d of %d delivered") % [Names.OBSERVER, accepts_text(), delivered, need]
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
			if need <= 0:
				sentences.append(I18n.t("No density required: %d delivered.") % delivered)
			elif delivered >= need:
				sentences.append(I18n.t("Done: %d of %d density delivered.") % [delivered, need])
			else:
				sentences.append(I18n.t("Needs %d density in total: %d delivered, %d to go.") % [need, delivered, maxi(0, need - delivered)])
			if _waiting_marks > 0:
				sentences.append(waited_text(collector_index, _waiting_marks, need))
			if not _accepts_any():
				sentences.append(I18n.t("A particle of another type is lost here."))
			sentences.append(I18n.t("No operator can be placed here."))
			return " ".join(sentences)
	return ""


## The neutral waiting sentence of Observer `index` (0-based) with `marks`
## waiting marks and `p_need` (spec 15.29): "O2 has waited 2 waves; it now
## asks for 6." The HUD row says the same. Pure.
static func waited_text(index: int, marks: int, p_need: int) -> String:
	return I18n.tn("%s has waited %d wave; it now asks for %d.", "%s has waited %d waves; it now asks for %d.", marks) % [
		Names.observer_tag(index), marks, p_need]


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


func _process(delta: float) -> void:
	var seconds: float = maxf(delta, 0.0)
	var ease_step: float = seconds / UiStyle.LIGHT_EASE_MIN
	var reduced: bool = ThemePalette.reduced_motion()
	var settled: bool = true
	if _refused_node != null:
		var refused_before: float = refused_level()
		if reduced:
			# Reduced motion on mid-rise: the rise stops, the edge only falls.
			_refused_light.fade_out()
		elif _refused_still > 0.0:
			# Reduced motion off while the still edge shows: it leaves as a
			# light does, falling over FALL_SECONDS.
			_refused_light.level = 1.0
			_refused_light.fade_out()
			_refused_still = 0.0
		_refused_light.step(seconds)
		_refused_still = maxf(_refused_still - seconds, 0.0)
		var strength: float = refused_level()
		if strength != refused_before or _refused_node.strength != strength:
			_refused_node.strength = strength
			_refused_node.queue_redraw()
		if strength > 0.0:
			settled = false
	if kind == GameTypes.CellKind.COLLECTOR:
		var target: float = StageLight.observer_fill(delivered, need)
		var before: float = _observer_light
		_observer_light = target if reduced else move_toward(_observer_light, target, ease_step)
		var glow_target: float = 1.0 if _observer_light >= 1.0 else 0.0
		var glow_before: float = _glow_level
		_glow_level = glow_target if reduced else move_toward(_glow_level, glow_target, ease_step)
		if before != _observer_light or glow_before != _glow_level:
			queue_redraw()
		settled = settled and _observer_light == target and _glow_level == glow_target
	elif kind == GameTypes.CellKind.SOURCE:
		# The breath runs only while it shows; the orb itself stands still.
		settled = false
		if glow_shown():
			_breath_time = fmod(_breath_time + seconds, StageLight.BREATH_PERIOD)
	_update_glow()
	if settled and seconds > 0.0:
		set_process(false)


## Adds the Glow child and, after it, the Content child (draw order: the
## cell's glass, then the halo, then the content). Once per cell.
func _ensure_glow() -> void:
	if _glow != null:
		return
	_glow = CellGlow.new()
	_glow.name = "Glow"
	_glow.material = LightTextures.additive_material()
	_glow.visible = false
	add_child(_glow)
	_content = CellContent.new()
	_content.name = "Content"
	add_child(_content)
	# The content is part of the cell's picture: it redraws with the cell.
	draw.connect(_content.queue_redraw)
	_keep_refused_last()


## Draws the Emitter's or Observer's content onto `canvas` (the Content
## child); nothing in wireframe, which the cell draws itself.
func _draw_content(canvas: CanvasItem) -> void:
	var extent: float = minf(size.x, size.y)
	if wireframe or extent < 4.0:
		return
	var center: Vector2 = size * 0.5
	match kind:
		GameTypes.CellKind.SOURCE:
			_draw_source(canvas, center, extent)
		GameTypes.CellKind.COLLECTOR:
			_draw_collector(canvas, center, extent)


## Shows, tints and fades the halo child (see LIGHT in the header).
func _update_glow() -> void:
	if _glow == null:
		return
	var shown: bool = glow_shown()
	if _glow.visible != shown:
		_glow.visible = shown
	if not shown:
		return
	var tint: Color = ThemePalette.solus()
	var alpha: float = OBSERVER_GLOW_ALPHA * _glow_level
	if kind == GameTypes.CellKind.SOURCE:
		tint = ThemePalette.particle_color(source_type)
		alpha = emitter_glow_alpha(_breath_time)
	var wanted: Color = Color(tint.r, tint.g, tint.b, alpha)
	if not _glow.modulate.is_equal_approx(wanted):
		_glow.modulate = wanted


func _on_resized() -> void:
	if _glow != null:
		_glow.queue_redraw()
	if _refused_node != null:
		_refused_node.queue_redraw()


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
	# A setting may have flipped since the last frame (the board redraws
	# every cell then): the halo follows at once.
	_update_glow()
	if wireframe:
		var line_width: float = ThemePalette.grid_line_width()
		draw_rect(rect, ThemePalette.cell_fill(), true)
		draw_rect(rect.grow(-line_width * 0.5), ThemePalette.grid_line(), false, line_width)
		_draw_wireframe(center, extent)
		return

	if glass_by_grid:
		return
	draw_rect(rect, ThemePalette.board_background(), true)
	if kind == GameTypes.CellKind.WALL:
		_draw_wall(extent)
		return
	_draw_glass(extent)
	# An Emitter's or Observer's content is drawn by the Content child, over
	# the Glow child (see _draw_content()).


## The glass square (see LOOK in the header).
func _draw_glass(extent: float) -> void:
	var glass: Rect2 = glass_rect(size)
	var points: PackedVector2Array = rounded_points(glass, extent * GLASS_RADIUS)
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	draw_colored_polygon(points, UiStyle.color(&"cell.glass"))
	if ThemePalette.high_contrast():
		draw_polyline(outline, UiStyle.color(&"cell.edge"), 2.0, true)
		return
	draw_polyline(outline, UiStyle.color(&"cell.edge"), 1.0, true)
	# The top light: the two top corners and the edge between them.
	var top: Color = UiStyle.color(&"cell.top")
	if top.a > 0.0:
		draw_polyline(points.slice(0, (CORNER_SEGMENTS + 1) * 2), top, 1.0, true)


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
## Observer with 1 of 4 delivered (of its need), "" for an empty cell. The initials come
## from Names, like the index tags.
func wireframe_text() -> String:
	match kind:
		GameTypes.CellKind.WALL:
			return "#"
		GameTypes.CellKind.SOURCE:
			return "%s%s%s" % [Names.emitter_initial(), GameTypes.particle_type_letter(source_type), GameTypes.dir_arrow(source_dir)]
		GameTypes.CellKind.COLLECTOR:
			return "%s %d/%d" % [Names.observer_initial(), delivered, need]
	return ""


func _draw_wireframe(center: Vector2, extent: float) -> void:
	var text: String = wireframe_text()
	if not text.is_empty():
		ThemePalette.draw_text_centered(self, center, text, maxi(8, roundi(extent * 0.24)), ThemePalette.text())


## A Barrier: the glass square's shape in wall.fill, a brick hatch in
## wall.hatch (so it does not rely on colour alone) and a wall.edge.
func _draw_wall(extent: float) -> void:
	var inner: Rect2 = glass_rect(size)
	var points: PackedVector2Array = rounded_points(inner, extent * GLASS_RADIUS)
	draw_colored_polygon(points, UiStyle.color(&"wall.fill"))
	var hatch: Color = UiStyle.color(&"wall.hatch")
	var step: float = inner.size.y / 3.0
	for row: int in range(1, 3):
		var y: float = inner.position.y + step * float(row)
		draw_line(Vector2(inner.position.x, y), Vector2(inner.end.x, y), hatch, 2.0)
	for row: int in 3:
		var shift: float = 0.33 if row % 2 == 0 else 0.66
		var x: float = inner.position.x + inner.size.x * shift
		var top: float = inner.position.y + step * float(row)
		draw_line(Vector2(x, top), Vector2(x, top + step), hatch, 2.0)
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, UiStyle.color(&"wall.edge"), 2.0, true)


func _draw_source(canvas: CanvasItem, center: Vector2, extent: float) -> void:
	var facing: Vector2 = Vector2(source_dir)
	# The labels keep the room they always had.
	var frame: Rect2 = Rect2(center - Vector2(extent, extent) * 0.42, Vector2(extent, extent) * 0.84)
	# The orb stands still; only its halo (the Glow child) breathes.
	draw_emitter_orb(canvas, center, extent, source_type)
	# The particle shape it emits, behind an arrow pointing where they go.
	Particle.draw_icon(
		canvas, center - facing * extent * 0.14, extent * 0.17, source_type,
		GameTypes.ParticleState.DRIFTING, str(source_density) if source_density > 1 else "")
	var tip: Vector2 = center + facing * extent * 0.4
	ThemePalette.draw_arrow_head(canvas, tip + facing * 2.0, facing, extent * 0.2 + 3.0, extent * 0.36 + 5.0, Color(0.0, 0.0, 0.0, 0.8))
	ThemePalette.draw_arrow_head(canvas, tip, facing, extent * 0.18, extent * 0.3, Color.WHITE)
	# How many particles the upcoming turn emits, in the corner behind the arrow.
	var corner_size: int = ThemePalette.fitted_font_size(extent, 0.2, 0.26)
	var side: Vector2 = Vector2(absf(facing.y), absf(facing.x))
	var count_pos: Vector2 = center - facing * extent * 0.27 + side * extent * 0.27
	var inside: Rect2 = frame.grow(-maxf(2.0, extent * 0.04))
	# On a dark plate, so it reads on the orb; "x0" (dim) when it is silent
	# this wave, so a waiting Emitter is told apart from a firing one.
	if source_next_count >= 0:
		var count_text: String = "x%d" % source_next_count
		# The size the count always had and a plate as tight as its digits,
		# so the plate hides no more of the particle's shape than the
		# count's outline did.
		var count_size: int = corner_size
		var count_at: Vector2 = corner_center(count_pos, count_text, count_size, inside)
		var face: Font = ThemePalette.font()
		var plate: Vector2 = Vector2(
			face.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, count_size).x + count_size * 0.25,
			float(count_size) * 0.95)
		canvas.draw_colored_polygon(
			rounded_points(Rect2(count_at - plate * 0.5, plate), plate.y * 0.3),
			Color(0.0, 0.0, 0.0, 1.0 if ThemePalette.high_contrast() else 0.8))
		var count_color: Color = ThemePalette.text() if source_next_count > 0 else ThemePalette.text_dim()
		ThemePalette.draw_text_centered(canvas, count_at, count_text, count_size, count_color)
	if show_index:
		var index_pos: Vector2 = center - facing * extent * 0.27 - side * extent * 0.27
		var index_text: String = index_tag()
		ThemePalette.draw_text_centered(canvas, corner_center(index_pos, index_text, corner_size, inside), index_text, corner_size, ThemePalette.text_dim(), 3)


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


func _draw_collector(canvas: CanvasItem, center: Vector2, extent: float) -> void:
	var met: bool = need > 0 and delivered >= need
	var any_type: bool = collector_accepts.is_empty() or collector_accepts.size() >= GameTypes.PARTICLE_TYPE_COUNT
	var count_text: String = "%d/%d" % [delivered, need]
	var any_text: String = I18n.t("any").to_upper() if any_type else ""
	var marks: int = _waiting_marks if marks_shown() else 0
	var layout: Dictionary = observer_layout(extent, 0 if any_type else collector_accepts.size(), marks, count_text, any_text, ThemePalette.high_contrast())
	draw_observer_rings(canvas, center, extent, observer_light(), collector_accepts, layout[&"gap"] as float)
	# Accepted types as small shapes along the top ("ANY" = any type).
	if any_type:
		ThemePalette.draw_text_centered(canvas, center + Vector2(0.0, layout[&"any_y"] as float), any_text, layout[&"any_size"] as int, ThemePalette.text(), 3)
	else:
		var icon_radius: float = layout[&"icon_radius"] as float
		var step: float = layout[&"icon_step"] as float
		var total: int = collector_accepts.size()
		for i: int in total:
			var offset: float = (float(i) - float(total - 1) * 0.5) * step
			Particle.draw_icon(canvas, center + Vector2(offset, layout[&"icon_y"] as float), icon_radius, collector_accepts[i])
	# Delivered / need.
	var progress_color: Color = ThemePalette.good() if met else ThemePalette.text()
	ThemePalette.draw_text_centered(canvas, center + Vector2(0.0, layout[&"count_y"] as float), count_text, layout[&"count_size"] as int, progress_color, 3)
	var mark_radius: float = layout[&"mark_radius"] as float
	var bezel: Color = UiStyle.color(&"cell.edge")
	for at: Vector2 in layout[&"marks"] as Array[Vector2]:
		draw_waiting_mark(canvas, center + at, mark_radius, 1.0, MARK_RIM_PX)
		# The bead's bezel: the glass outline loops round its disc.
		canvas.draw_arc(center + at, mark_radius + MARK_RIM_PX, 0.0, TAU, 24, bezel, layout[&"bezel_width"] as float, true)
	if show_index:
		ThemePalette.draw_text_centered(
			canvas, Vector2(extent * 0.15, extent * 0.13), index_tag(),
			ThemePalette.fitted_font_size(extent, 0.16, 0.2), ThemePalette.text_dim(), 3)


## Where an Observer's parts go in a cell of `extent` px (look port T4
## review), relative to the cell's centre. Static; it reads only the font.
## `accepts`: the number of type icons (0: the `any_text` line instead);
## `marks`: the waiting marks to draw (0 when the cell is too small);
## `count_text`: the "delivered/need" text. Keys:
##   clear        the inner ring's clear radius: its radius less half its
##                width (wider in high contrast) and 1 px
##   icon_y, icon_radius, icon_step, any_y, any_size, count_y, count_size
##   reach        the farthest point of the icons and of the texts' glyph
##                boxes (GLYPH_HALF_EM) from the centre; a text shrinks
##                (never under 8 px) and the icons' row draws in until
##                they fit inside `clear`, so no ring crosses them
##   marks        Array[Vector2]: the marks' centres on an arc round the
##                bottom, in the middle of the band between `clear` and
##                the cell's edge; mark_radius; bezel_width (the glass
##                outline's width, the beads' bezels)
##   gap          the half angle of the window round the bottom (PI / 2)
##                that the rings and the fill arc leave for the marks; 0
##                without marks
static func observer_layout(extent: float, accepts: int, marks: int, count_text: String, any_text: String = "", hc: bool = false) -> Dictionary:
	var ring_width: float = maxf(2.0, extent * 0.035) if hc else maxf(1.5, extent * 0.025)
	var clear: float = extent * OBSERVER_RING - ring_width * 0.5 - 1.0
	var face: Font = ThemePalette.font()
	var out: Dictionary = {&"clear": clear}
	var reach: float = 0.0
	var icon_y: float = -extent * 0.16
	var icon_radius: float = extent * 0.07
	var icon_step: float = icon_radius * 2.5
	if accepts > 0:
		var side: float = float(accepts - 1) * 0.5 * icon_step
		reach = Vector2(side, icon_y).length() + icon_radius
		if reach > clear:
			# A small cell: the icons and their row draw in, together.
			var k: float = clear / reach
			icon_y *= k
			icon_radius *= k
			icon_step *= k
			reach = clear
	out[&"icon_y"] = icon_y
	out[&"icon_radius"] = icon_radius
	out[&"icon_step"] = icon_step
	var any_y: float = -extent * 0.14
	var any_size: int = ThemePalette.fitted_font_size(extent, 0.16, 0.2)
	if accepts == 0 and not any_text.is_empty():
		any_size = _fit_text(face, any_text, any_size, any_y, clear)
		reach = maxf(reach, _text_reach(face, any_text, any_size, any_y))
	out[&"any_y"] = any_y
	out[&"any_size"] = any_size
	var count_y: float = extent * 0.08
	var count_size: int = _fit_text(face, count_text, ThemePalette.fitted_font_size(extent, 0.22, 0.28), count_y, clear)
	reach = maxf(reach, _text_reach(face, count_text, count_size, count_y))
	out[&"count_y"] = count_y
	out[&"count_size"] = count_size
	out[&"reach"] = reach
	# The band between the clear circle and the cell's edge: the marks sit in
	# its middle, as large as MARK_RADIUS allows and the band holds with the
	# rim and half the bezel round it (less a hair, so rounding never puts
	# the bezel past the cell's edge).
	var bezel_width: float = 2.0 if hc else 1.0
	var edge: float = extent * 0.5
	var band_half: float = (edge - clear) * 0.5
	var mark_radius: float = maxf(MARK_MIN_PX, minf(extent * MARK_RADIUS, band_half - MARK_RIM_PX - bezel_width * 0.5 - 0.05))
	# Where the 3 px floor beats the band (48 px in high contrast) the bead
	# moves in by the difference, so its bezel never leaves the cell.
	var arc: float = minf(clear + band_half, edge - mark_radius - MARK_RIM_PX - bezel_width * 0.5 - 0.05)
	# Neighbouring beads stay apart: the straight line between two centres
	# holds both discs with their rims, the bezel's stroke and 1 px of dark,
	# so each bezel reads as its own loop of the outline.
	var apart: float = 2.0 * (mark_radius + MARK_RIM_PX) + bezel_width + 1.0
	var step_angle: float = maxf(extent * MARK_STEP / arc, 2.0 * asin(minf(1.0, apart * 0.5 / arc)))
	var at: Array[Vector2] = []
	for i: int in marks:
		var angle: float = PI * 0.5 - (float(i) - float(marks - 1) * 0.5) * step_angle
		at.append(Vector2(cos(angle), sin(angle)) * arc)
	out[&"marks"] = at
	out[&"mark_radius"] = mark_radius
	out[&"bezel_width"] = bezel_width
	var gap: float = 0.0
	if marks > 0:
		gap = float(marks - 1) * 0.5 * step_angle + (mark_radius + MARK_RIM_PX + 1.0) / arc
	out[&"gap"] = gap
	return out


## The largest size from `size` down to 8 px at which `text`, centred at
## height `y`, stays inside the circle of radius `clear`.
static func _fit_text(face: Font, text: String, size: int, y: float, clear: float) -> int:
	var fitted: int = size
	while fitted > 8 and _text_reach(face, text, fitted, y) > clear:
		fitted -= 1
	return fitted


## The distance from the centre of the farthest corner of the glyph box of
## `text` at `size`, centred at height `y`.
static func _text_reach(face: Font, text: String, size: int, y: float) -> float:
	var half_width: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x * 0.5
	return Vector2(half_width, absf(y) + float(size) * GLYPH_HALF_EM).length()


## One waiting mark (spec 15.29) centred on `at`, `radius` px: a calm
## stage.muted ring with a quarter wedge in light.solus from the top (a
## "◔"), the same in every mode; never red. The HUD's Observer rows draw it
## too, and the tutorial's still picture (its trail of marks, at `alpha`).
## `rim` > 0 first cuts a board.bg disc `rim` px wider than the mark, so a
## mark drawn over the Observer's rings keeps its shape (the board's cells).
static func draw_waiting_mark(canvas: CanvasItem, at: Vector2, radius: float, alpha: float = 1.0, rim: float = 0.0) -> void:
	var muted: Color = ThemePalette.stage_muted()
	var solus: Color = ThemePalette.solus()
	muted.a *= alpha
	solus.a *= alpha
	if rim > 0.0:
		var ground: Color = UiStyle.color(&"board.bg")
		ground.a *= alpha
		canvas.draw_circle(at, radius + rim, ground, true, -1.0, true)
	var width: float = maxf(1.0, radius * 0.35)
	canvas.draw_arc(at, radius, 0.0, TAU, 20, muted, width, true)
	var wedge: PackedVector2Array = PackedVector2Array([at])
	var segments: int = 6
	for k: int in segments + 1:
		var angle: float = -PI * 0.5 + PI * 0.5 * float(k) / float(segments)
		wedge.append(at + Vector2(cos(angle), sin(angle)) * radius)
	canvas.draw_colored_polygon(wedge, solus)


## The Emitter's still orb in the colour of `type` (particle type), centred
## on `center` in a cell of `extent` px. The cell's Content draws it.
static func draw_emitter_orb(canvas: CanvasItem, center: Vector2, extent: float, type: int) -> void:
	var color: Color = ThemePalette.particle_color(type)
	var orb: float = extent * 0.3
	var hc: bool = ThemePalette.high_contrast()
	canvas.draw_circle(center, orb, Color(color.r, color.g, color.b, 0.3 if hc else 0.22))
	canvas.draw_arc(center, orb, 0.0, TAU, 32, Color(color.r, color.g, color.b, 1.0 if hc else 0.7),
		maxf(2.0 if hc else 1.5, extent * 0.03), true)


## The Observer's rings in a cell of `extent` px: the light it keeps (a soft
## wash inside, the track at OBSERVER_TRACK, and the fill arc running
## clockwise from the top up to `light`, its observer_light(), in
## collector.fill) and the inner ring at OBSERVER_RING in collector.ring (the
## accepted types are the icons inside; `accepts` is kept for callers).
## `gap` > 0 leaves a window of that half angle round the bottom for the
## waiting marks (observer_layout()): the track, the inner ring and the
## fill arc all skip it. The cell's Content draws them.
static func draw_observer_rings(canvas: CanvasItem, center: Vector2, extent: float, light: float, _accepts: Array[int], gap: float = 0.0) -> void:
	var hc: bool = ThemePalette.high_contrast()
	var solus: Color = ThemePalette.solus()
	var radius: float = extent * OBSERVER_TRACK
	if light > 0.0 and not hc:
		canvas.draw_circle(center, radius, Color(solus.r, solus.g, solus.b, 0.1 * light))
	var track: Color = Color.WHITE if hc else Color(solus.r, solus.g, solus.b, 0.22)
	var bottom: float = PI * 0.5
	var ring_width: float = maxf(2.0, extent * 0.035) if hc else maxf(1.5, extent * 0.025)
	for piece: Vector2 in arc_pieces(bottom - TAU, bottom, bottom, gap):
		var points: int = maxi(4, int(48.0 * (piece.y - piece.x) / TAU))
		canvas.draw_arc(center, radius, piece.x, piece.y, points, track, maxf(2.0, extent * OBSERVER_TRACK_WIDTH), true)
		canvas.draw_arc(center, extent * OBSERVER_RING, piece.x, piece.y, points, UiStyle.color(&"collector.ring"), ring_width, true)
	if light > 0.0:
		var start: float = -PI * 0.5
		for piece: Vector2 in arc_pieces(start, start + TAU * light, bottom, gap):
			var share: float = (piece.y - piece.x) / TAU
			canvas.draw_arc(center, radius, piece.x, piece.y, maxi(4, int(48.0 * share)), UiStyle.color(&"collector.fill"), maxf(3.0, extent * OBSERVER_FILL_WIDTH), true)


## The pieces (x: from, y: to, in radians, from < to) of the arc from
## `from` to `to` that lie outside the window of half angle `gap` round the
## angle `around` (in any turn). Pure.
static func arc_pieces(from: float, to: float, around: float, gap: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if to <= from:
		return out
	if gap <= 0.0:
		out.append(Vector2(from, to))
		return out
	# The first window that ends after `from`.
	var c: float = around + TAU * ceilf((from - gap - around) / TAU)
	var cursor: float = from
	while cursor < to:
		var lo: float = c - gap
		if lo > cursor:
			var stop: float = minf(lo, to)
			if stop - cursor > 0.0001:
				out.append(Vector2(cursor, stop))
		cursor = maxf(cursor, c + gap)
		c += TAU
	return out
