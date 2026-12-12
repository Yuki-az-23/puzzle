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
## SMALL CELLS (owner, 2026-12-03)
##   No text in a cell is drawn under UiStyle.MIN_TEXT_PX (12 px), and no
##   two of a cell's texts overlap. The pure rules are emitter_labels() and
##   observer_layout(); drawn_labels() lists what a cell draws now (tests).
##   A roomy cell is drawn as it always was. On a cell too small for that
##   (a phone's 24-44 px cells on levels 36-55):
##   - An Emitter keeps its count ("x3") at the floor on its plate, held on
##     the cell; the particle icon moves away from the plate, and a density
##     digit is drawn at the floor on the icon (not at all on a cell under
##     about 22 px, which has no room for both). Its tag ("E2") is drawn only
##     where the tag and the plate fit the cell together.
##     A cell under about 20 px (the sideways 568x270 phone on the largest
##     grids) is narrower than a two-character text at the floor: the text
##     stays centred and passes the cell's sides by at most 2 px each.
##   - An Observer whose count does not fit inside its rings at the floor
##     shows it on a dark plate over them: on one line ("0/9"), or, where
##     the glass is narrower than that, delivered over need with the
##     fraction's line between them. Its types are icons above or beside
##     the plate; "any type" is the word where it fits, else all four type
##     shapes. Its tag ("O2") is drawn only on a cell of 60 px or more.
##   The tag is never lost: tagged_kind() puts it in front of the cell's
##   accessible name and of the status line a tap, a hold or Confirm on the
##   cell writes ("E2: Frequency Emitter facing down, ...").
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
## An Emitter's tag that would touch the bead tries this many even steps
## towards its corner of the glass (emitter_labels()).
const TAG_PUSH_STEPS: int = 8
## How far an Emitter's tag keeps from the bead's centre: the bead's radius
## (0.17 of the cell) times this share, plus this many px (a visible gap).
const BEAD_CLEAR_SHARE: float = 1.15
const BEAD_CLEAR_PX: float = 2.0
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
## An Observer's forms (observer_layout(), SMALL CELLS in the header).
const FORM_RING: StringName = &"ring"
const FORM_PLATE: StringName = &"plate"
const FORM_STACKED: StringName = &"stacked"
## The type icons' least radius on a small Observer (they are shapes in the
## type's colour; under 2 px Particle.draw_icon() draws nothing).
const SMALL_ICON_RADIUS: float = 2.5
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


## describe_kind() with the cell's tag in front where the level has several
## Emitters or Observers (`show_index`): "E2: Frequency Emitter facing down,
## emits 3 next wave". The cell's accessible name and the status line of a
## tap, a hold or Confirm on the cell use it, so the tag is there also where
## the cell is too small to draw it (SMALL CELLS in the header).
func tagged_kind() -> String:
	var tag: String = index_tag() if show_index else ""
	if tag.is_empty():
		return describe_kind()
	return I18n.t_noted("%s: %s (the tag of a cell, what the cell is)") % [tag, describe_kind()]


## Every text the cell draws now: [{text, size, rect}], `rect` the text's
## glyph box (a count on a plate: the plate) in the cell's own coordinates.
## From the same rules as the drawing (emitter_labels(), observer_layout());
## for tests of SMALL CELLS. Empty for an empty cell, a Barrier and the
## debug wireframe.
func drawn_labels() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var extent: float = minf(size.x, size.y)
	if wireframe or extent <= 0.0:
		return out
	var center: Vector2 = size * 0.5
	var face: Font = ThemePalette.font()
	if kind == GameTypes.CellKind.SOURCE:
		var origin: Vector2 = center - Vector2(extent, extent) * 0.5
		var count_text: String = "x%d" % source_next_count if source_next_count >= 0 else ""
		var labels: Dictionary = emitter_labels(extent, Vector2(source_dir), count_text, index_tag() if show_index else "", source_density)
		var plate: Rect2 = labels[&"count_plate"] as Rect2
		if plate.has_area():
			out.append({&"text": count_text, &"size": labels[&"size"], &"rect": Rect2(plate.position + origin, plate.size)})
		if labels[&"tag_shown"] as bool:
			var tag_rect: Rect2 = labels[&"tag_rect"] as Rect2
			out.append({&"text": index_tag(), &"size": labels[&"size"], &"rect": Rect2(tag_rect.position + origin, tag_rect.size)})
		if labels[&"digit_shown"] as bool:
			var digit_rect: Rect2 = labels[&"digit_rect"] as Rect2
			var digit_size: int = labels[&"digit_size"] as int
			if digit_size == 0:
				digit_size = maxi(8, roundi(extent * 0.17 * 1.15))
				var half: Vector2 = Vector2(face.get_string_size(str(source_density), HORIZONTAL_ALIGNMENT_LEFT, -1.0, digit_size).x, float(digit_size) * GLYPH_HALF_EM * 2.0) * 0.5
				digit_rect = Rect2((labels[&"icon_at"] as Vector2) - half, half * 2.0)
			out.append({&"text": str(source_density), &"size": digit_size, &"rect": Rect2(digit_rect.position + origin, digit_rect.size)})
	elif kind == GameTypes.CellKind.COLLECTOR:
		var any_type: bool = _accepts_any()
		var any_text: String = I18n.t("any").to_upper() if any_type else ""
		var layout: Dictionary = observer_layout(
			extent, 0 if any_type else collector_accepts.size(), _waiting_marks if marks_shown() else 0,
			"%d/%d" % [delivered, need], any_text, ThemePalette.high_contrast())
		var count_size: int = layout[&"count_size"] as int
		var plate: Rect2 = layout[&"plate"] as Rect2
		if plate.has_area():
			out.append({&"text": "%d/%d" % [delivered, need], &"size": count_size, &"rect": Rect2(plate.position + center, plate.size)})
		else:
			for line: Dictionary in layout[&"lines"] as Array[Dictionary]:
				out.append({&"text": line[&"text"], &"size": count_size, &"rect": _glyph_box(face, line[&"text"] as String, count_size, center + (line[&"at"] as Vector2))})
		if layout[&"any_word"] as bool:
			var any_size: int = layout[&"any_size"] as int
			out.append({&"text": any_text, &"size": any_size, &"rect": _glyph_box(face, any_text, any_size, center + Vector2(0.0, layout[&"any_y"] as float))})
		if show_index and layout[&"tag_shown"] as bool:
			var tag_size: int = layout[&"tag_size"] as int
			out.append({&"text": index_tag(), &"size": tag_size, &"rect": _glyph_box(face, index_tag(), tag_size, Vector2(extent * 0.15, extent * 0.13))})
	return out


## The glyph box (GLYPH_HALF_EM) of `text` at `px`, centred on `at`.
static func _glyph_box(face: Font, text: String, px: int, at: Vector2) -> Rect2:
	var half: Vector2 = Vector2(face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x, float(px) * GLYPH_HALF_EM * 2.0) * 0.5
	return Rect2(at - half, half * 2.0)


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
	# The orb stands still; only its halo (the Glow child) breathes.
	draw_emitter_orb(canvas, center, extent, source_type)
	# The particle shape it emits, behind an arrow pointing where they go.
	var labels: Dictionary = emitter_labels(
		extent, facing, "x%d" % source_next_count if source_next_count >= 0 else "",
		index_tag() if show_index else "", source_density)
	var digit_size: int = labels[&"digit_size"] as int
	var corner_size: int = labels[&"size"] as int
	var origin: Vector2 = center - Vector2(extent, extent) * 0.5
	# A density digit that would be under the text floor is drawn here at
	# the floor (SMALL CELLS in the header), not by the icon.
	Particle.draw_icon(
		canvas, origin + (labels[&"icon_at"] as Vector2), extent * 0.17, source_type,
		GameTypes.ParticleState.DRIFTING, str(source_density) if (labels[&"digit_shown"] as bool) and digit_size == 0 else "")
	var tip: Vector2 = center + facing * extent * 0.4
	ThemePalette.draw_arrow_head(canvas, tip + facing * 2.0, facing, extent * 0.2 + 3.0, extent * 0.36 + 5.0, Color(0.0, 0.0, 0.0, 0.8))
	ThemePalette.draw_arrow_head(canvas, tip, facing, extent * 0.18, extent * 0.3, Color.WHITE)
	if digit_size > 0:
		ThemePalette.draw_text_centered(
			canvas, origin + (labels[&"icon_at"] as Vector2), str(source_density), digit_size,
			Particle.DIGIT_COLOR, maxi(3, digit_size / 4), Particle.DIGIT_OUTLINE)
	# How many particles the upcoming turn emits, in the corner behind the
	# arrow, on a dark plate, so it reads on the orb; "x0" (dim) when it is
	# silent this wave, so a waiting Emitter is told apart from a firing one.
	if source_next_count >= 0:
		var count_text: String = "x%d" % source_next_count
		var plate: Rect2 = labels[&"count_plate"] as Rect2
		plate.position += origin
		canvas.draw_colored_polygon(
			rounded_points(plate, plate.size.y * 0.3),
			Color(0.0, 0.0, 0.0, 1.0 if ThemePalette.high_contrast() else 0.8))
		var count_color: Color = ThemePalette.text() if source_next_count > 0 else ThemePalette.text_dim()
		ThemePalette.draw_text_centered(canvas, plate.get_center(), count_text, corner_size, count_color)
	if labels[&"tag_shown"] as bool:
		ThemePalette.draw_text_centered(canvas, origin + (labels[&"tag_at"] as Vector2), index_tag(), corner_size, ThemePalette.text_dim(), 3)


## Where an Emitter's texts go in a cell of `extent` px (SMALL CELLS in the
## header), relative to the cell's top left corner. Static; it reads only
## the font and the font scale. `facing`: the Emitter's direction;
## `count_text`: "x3" ("" draws none); `tag_text`: "E2" ("" when the level
## has one Emitter); `density`: the emitted particle's density. Keys:
##   size         the count's and the tag's size, never under
##                UiStyle.MIN_TEXT_PX
##   small        true when the cell's own size (a fifth of the cell) would
##                be under that floor
##   count_plate  Rect2 of the count's dark plate (empty with no count); the
##                count is centred in it. On a small cell it is kept on the
##                cell (less 1 px), in the corner behind the arrow
##   tag_shown, tag_at, tag_rect
##                the tag's centre and glyph box. A small cell shows it only
##                when it and the count's plate fit the cell along both
##                axes with 2 px to spare (so the answer is the same for
##                every facing); and on any cell it gives way to a
##                density digit or a count plate it would lie on (a wide
##                "x12" at a large font scale); then the tag is not drawn and
##                the cell's name and the tap readout carry it
##                (tagged_kind()). Where it would touch the particle's bead
##                (a disc of 0.17 of the cell x BEAD_CLEAR_SHARE + BEAD_CLEAR_PX
##                round icon_at; not
##                on a small cell, whose rule is above) it moves towards its
##                corner of the glass square (GLASS_INSET) by the least of
##                TAG_PUSH_STEPS steps that clears it, and is not drawn
##                where no step does without touching the count's plate or
##                the digit
##   icon_at      the particle icon's centre: behind the arrow; on a small
##                cell, and where its digit would lie on the count's plate
##                (large font scales), it moves away from the plate
##   digit_size, digit_rect, digit_shown
##                0 and empty when the icon draws its own density digit (or
##                has none: density 1); else the digit's size (the floor)
##                and glyph box, centred on icon_at. digit_shown is false
##                for density 1 and on a cell too small for the count's
##                plate and a digit at the floor (under about 22 px): the
##                count stays, the digit is not drawn
static func emitter_labels(extent: float, facing: Vector2, count_text: String, tag_text: String, density: int = 1) -> Dictionary:
	var floor_px: int = UiStyle.MIN_TEXT_PX
	var center: Vector2 = Vector2(extent, extent) * 0.5
	# The labels keep the room they always had.
	var frame: Rect2 = Rect2(center - Vector2(extent, extent) * 0.42, Vector2(extent, extent) * 0.84)
	var inside: Rect2 = frame.grow(-maxf(2.0, extent * 0.04))
	# A small cell's texts may use the whole cell but its last pixel.
	var glass: Rect2 = Rect2(0.0, 0.0, extent, extent).grow(-1.0)
	var fitted: int = ThemePalette.fitted_font_size(extent, 0.2, 0.26)
	var small: bool = fitted < floor_px
	var size: int = maxi(floor_px, fitted)
	var face: Font = ThemePalette.font()
	var side: Vector2 = Vector2(absf(facing.y), absf(facing.x))
	var out: Dictionary = {&"size": size, &"small": small}
	var plate_rect: Rect2 = Rect2()
	if not count_text.is_empty():
		var count_pos: Vector2 = center - facing * extent * 0.27 + side * extent * 0.27
		# A plate as tight as the count's digits, so it hides no more of the
		# particle's shape than it must.
		var plate: Vector2 = Vector2(
			face.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x + size * 0.25,
			float(size) * 0.95)
		var count_at: Vector2 = corner_center(count_pos, count_text, size, inside)
		if small:
			count_at = _keep_in(count_pos, plate, glass)
		plate_rect = Rect2(count_at - plate * 0.5, plate)
	out[&"count_plate"] = plate_rect
	var tag_half: Vector2 = Vector2.ZERO
	var tag_at: Vector2 = center
	var tag_shown: bool = not tag_text.is_empty()
	if tag_shown:
		var index_pos: Vector2 = center - facing * extent * 0.27 - side * extent * 0.27
		tag_half = Vector2(
			face.get_string_size(tag_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x,
			float(size) * GLYPH_HALF_EM * 2.0) * 0.5
		tag_at = corner_center(index_pos, tag_text, size, inside)
		if small:
			tag_at = _keep_in(index_pos, tag_half * 2.0, glass)
			tag_shown = (plate_rect.size.x + tag_half.x * 2.0 + 2.0 <= glass.size.x
				and plate_rect.size.y + tag_half.y * 2.0 + 2.0 <= glass.size.y)
	var icon_at: Vector2 = center - facing * extent * 0.14
	var digit_size: int = 0
	var digit_shown: bool = density > 1
	var digit_half: Vector2 = Vector2.ZERO
	if density > 1:
		# The icon's own digit (Particle.draw_labels()), or the floor.
		var own_px: int = maxi(8, roundi(extent * 0.17 * 1.15))
		if own_px < floor_px:
			digit_size = floor_px
		var digit_px: int = maxi(own_px, floor_px)
		digit_half = Vector2(
			face.get_string_size(str(density), HORIZONTAL_ALIGNMENT_LEFT, -1.0, digit_px).x,
			float(digit_px) * GLYPH_HALF_EM * 2.0) * 0.5
	var crowded: bool = density > 1 and plate_rect.intersects(Rect2(icon_at - digit_half, digit_half * 2.0))
	if (small or crowded) and plate_rect.has_area():
		# Away from the plate, along the axis the plate left the middle on,
		# and no further than its shape (or its digit) needs to clear it.
		var behind: Vector2 = icon_at
		var icon_radius: float = extent * 0.17
		for axis: int in 2:
			if side[axis] <= 0.0:
				continue
			var half: float = digit_half[axis] if density > 1 else icon_radius
			var free: float = maxf(plate_rect.position[axis] - maxf(half, icon_radius), glass.position[axis] + half)
			icon_at[axis] = minf(icon_at[axis], free)
		if density > 1 and plate_rect.intersects(Rect2(icon_at - digit_half, digit_half * 2.0)):
			# No room beside the plate (an Emitter facing up or down on a
			# narrow cell): the icon goes forward of it instead, onto the
			# arrow's side of the cell.
			var beside: Vector2 = icon_at
			icon_at = behind
			for axis: int in 2:
				if facing[axis] > 0.0:
					icon_at[axis] = maxf(icon_at[axis], plate_rect.end[axis] + digit_half[axis])
				elif facing[axis] < 0.0:
					icon_at[axis] = minf(icon_at[axis], plate_rect.position[axis] - digit_half[axis])
			if not glass.grow(0.01).encloses(Rect2(icon_at - digit_half, digit_half * 2.0)):
				# No room there either (a cell under about 22 px): the count
				# stays and the digit is not drawn; the cell's name says the
				# density, and the particles carry it once they are out.
				icon_at = beside
				digit_size = 0
				digit_shown = false
	var digit_box: Rect2 = Rect2(icon_at - digit_half, digit_half * 2.0)
	var digit_rect: Rect2 = digit_box if digit_size > 0 else Rect2()
	# The digit comes before the tag: it is on no other part of the screen.
	if tag_shown and digit_shown and digit_box.intersects(Rect2(tag_at - tag_half, tag_half * 2.0)):
		tag_shown = false
	# So does the count: a wide count ("x12") at a large font scale reaches
	# the tag's corner even on a roomy cell (level 9 at 1280x720, font 1.5).
	if tag_shown and plate_rect.has_area() and plate_rect.intersects(Rect2(tag_at - tag_half, tag_half * 2.0)):
		tag_shown = false
	# And the bead: on a phone's cell (about 60 px) the tag lay half under
	# the emitted particle's bead (2026-12-12). It goes into its corner of
	# the glass square as far as it needs; where even that touches the bead,
	# it is not drawn (the cell's name carries it, tagged_kind()).
	var bead_reach: float = extent * 0.17 * BEAD_CLEAR_SHARE + BEAD_CLEAR_PX
	if tag_shown and not small and _box_touches_disc(Rect2(tag_at - tag_half, tag_half * 2.0), icon_at, bead_reach):
		var corner_room: Rect2 = Rect2(0.0, 0.0, extent, extent).grow(-extent * GLASS_INSET)
		var index_corner: Vector2 = center + (tag_at - center).sign() * extent
		var pushed: Vector2 = _keep_in(index_corner, tag_half * 2.0, corner_room)
		var moved: bool = false
		# The least step towards the corner that clears it.
		for step: int in range(1, TAG_PUSH_STEPS + 1):
			var at: Vector2 = tag_at.lerp(pushed, float(step) / float(TAG_PUSH_STEPS))
			var box: Rect2 = Rect2(at - tag_half, tag_half * 2.0)
			if _box_touches_disc(box, icon_at, bead_reach):
				continue
			if (plate_rect.has_area() and plate_rect.intersects(box)) or (digit_shown and digit_box.intersects(box)):
				break
			tag_at = at
			moved = true
			break
		if not moved:
			tag_shown = false
	out[&"tag_shown"] = tag_shown
	out[&"tag_at"] = tag_at
	out[&"tag_rect"] = Rect2(tag_at - tag_half, tag_half * 2.0) if tag_shown else Rect2()
	out[&"icon_at"] = icon_at
	out[&"digit_size"] = digit_size
	out[&"digit_shown"] = digit_shown
	out[&"digit_rect"] = digit_rect
	return out


## Whether the box `box` reaches into the disc of `radius` round `at`. Pure.
static func _box_touches_disc(box: Rect2, at: Vector2, radius: float) -> bool:
	var nearest: Vector2 = Vector2(clampf(at.x, box.position.x, box.end.x), clampf(at.y, box.position.y, box.end.y))
	return nearest.distance_to(at) < radius


## The centre nearest to `wanted` at which a box of `box` px lies inside
## `room` (centred along an axis it does not fit). Pure.
static func _keep_in(wanted: Vector2, box: Vector2, room: Rect2) -> Vector2:
	var at: Vector2 = wanted
	for axis: int in 2:
		var low: float = room.position[axis] + box[axis] * 0.5
		var high: float = room.end[axis] - box[axis] * 0.5
		at[axis] = room.get_center()[axis] if low > high else clampf(wanted[axis], low, high)
	return at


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
	# Accepted types as small shapes ("ANY" = any type; on a small cell all
	# four shapes), then delivered / need, on a dark plate where the rings
	# cannot hold it (SMALL CELLS in the header).
	if layout[&"any_word"] as bool:
		ThemePalette.draw_text_centered(canvas, center + Vector2(0.0, layout[&"any_y"] as float), any_text, layout[&"any_size"] as int, ThemePalette.text(), 3)
	var icon_radius: float = layout[&"icon_radius"] as float
	var icons: Array[Vector2] = layout[&"icons"] as Array[Vector2]
	for i: int in icons.size():
		var icon_type: int = i if any_type else collector_accepts[i]
		Particle.draw_icon(canvas, center + icons[i], icon_radius, icon_type)
	var plate: Rect2 = layout[&"plate"] as Rect2
	if plate.has_area():
		plate.position += center
		canvas.draw_colored_polygon(
			rounded_points(plate, minf(plate.size.x, plate.size.y) * 0.2),
			Color(0.0, 0.0, 0.0, 1.0 if ThemePalette.high_contrast() else 0.8))
	var progress_color: Color = ThemePalette.good() if met else ThemePalette.text()
	var lines: Array[Dictionary] = layout[&"lines"] as Array[Dictionary]
	for line: Dictionary in lines:
		ThemePalette.draw_text_centered(canvas, center + (line[&"at"] as Vector2), line[&"text"] as String, layout[&"count_size"] as int, progress_color, 0 if plate.has_area() else 3)
	if lines.size() > 1:
		# Delivered over need: the fraction's line.
		var half: float = plate.size.x * 0.5 - 2.0
		canvas.draw_line(plate.get_center() - Vector2(half, 0.0), plate.get_center() + Vector2(half, 0.0), ThemePalette.text_dim(), 1.0)
	var mark_radius: float = layout[&"mark_radius"] as float
	var bezel: Color = UiStyle.color(&"cell.edge")
	for at: Vector2 in layout[&"marks"] as Array[Vector2]:
		draw_waiting_mark(canvas, center + at, mark_radius, 1.0, MARK_RIM_PX)
		# The bead's bezel: the glass outline loops round its disc.
		canvas.draw_arc(center + at, mark_radius + MARK_RIM_PX, 0.0, TAU, 24, bezel, layout[&"bezel_width"] as float, true)
	if show_index and layout[&"tag_shown"] as bool:
		ThemePalette.draw_text_centered(
			canvas, Vector2(extent * 0.15, extent * 0.13), index_tag(),
			layout[&"tag_size"] as int, ThemePalette.text_dim(), 3)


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
##                (never under UiStyle.MIN_TEXT_PX) and the icons' row
##                draws in until they fit inside `clear`, so no ring
##                crosses them (FORM_RING). In the other forms: the
##                plate's farthest corner
##   form         FORM_RING (all of it inside the rings), or, where a text
##                at the floor does not fit them, FORM_PLATE (the count on
##                one line on a dark `plate`, the types above it) or
##                FORM_STACKED (the glass is too narrow for that: delivered
##                over need on the plate, the types in a column beside it,
##                or left out where the cell has no 2 px of radius for them)
##   plate        Rect2 of the count's plate (empty in FORM_RING)
##   lines        [{text, at}]: the count's line or lines, centred on `at`,
##                at count_size
##   icons        Array[Vector2]: the type icons' centres (icon_radius);
##                with "any type" none in FORM_RING and all four types in
##                the other forms unless the word fits (`any_word`)
##   any_word     whether `any_text` is drawn (at any_y, any_size)
##   tag_size, tag_shown
##                the index tag ("O2"): drawn only in FORM_RING on a cell a
##                fifth of which holds the floor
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
	var floor_px: int = UiStyle.MIN_TEXT_PX
	var any_y: float = -extent * 0.14
	var any_size: int = maxi(floor_px, ThemePalette.fitted_font_size(extent, 0.16, 0.2))
	var any_word: bool = accepts == 0 and not any_text.is_empty()
	var fits: bool = true
	if any_word:
		any_size = _fit_text(face, any_text, any_size, any_y, clear)
		var any_reach: float = _text_reach(face, any_text, any_size, any_y)
		fits = any_reach <= clear
		reach = maxf(reach, any_reach)
	var count_y: float = extent * 0.08
	var count_size: int = _fit_text(face, count_text, maxi(floor_px, ThemePalette.fitted_font_size(extent, 0.22, 0.28)), count_y, clear)
	var count_reach: float = _text_reach(face, count_text, count_size, count_y)
	fits = fits and count_reach <= clear
	reach = maxf(reach, count_reach)
	var form: StringName = FORM_RING
	var plate: Rect2 = Rect2()
	var lines: Array[Dictionary] = [{&"text": count_text, &"at": Vector2(0.0, count_y)}]
	var icons: Array[Vector2] = []
	var icon_count: int = accepts
	if not fits:
		# SMALL CELLS (header): the count at the floor on a dark plate, one
		# line where the glass is wide enough, else delivered over need.
		var glass_half: float = extent * (0.5 - GLASS_INSET)
		var glyph: float = float(floor_px) * GLYPH_HALF_EM * 2.0
		count_size = floor_px
		any_size = floor_px
		var pad: float = float(floor_px) * 0.25
		var one: Vector2 = Vector2(face.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, floor_px).x + pad, float(floor_px) * 0.95)
		var any_width: float = face.get_string_size(any_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, floor_px).x
		if one.x <= glass_half * 2.0:
			form = FORM_PLATE
			# Above the plate: the word where it fits, else the type icons
			# (all four for "any type").
			any_word = any_word and any_width <= glass_half * 2.0 and one.y + glyph + 2.0 <= glass_half * 2.0
			icon_count = 0 if any_word else (accepts if accepts > 0 else GameTypes.PARTICLE_TYPE_COUNT)
			icon_radius = maxf(extent * 0.07, SMALL_ICON_RADIUS)
			var above: float = glyph + 2.0 if any_word else icon_radius * 2.0 + 2.0
			var low: float = -glass_half + above + one.y * 0.5
			var high: float = glass_half - one.y * 0.5
			count_y = high if low > high else clampf(count_y, low, high)
			plate = Rect2(Vector2(-one.x * 0.5, count_y - one.y * 0.5), one)
			lines = [{&"text": count_text, &"at": Vector2(0.0, count_y)}]
			if any_word:
				any_y = minf(any_y, plate.position.y - glyph * 0.5 - 1.0)
			else:
				icon_radius = minf(icon_radius, (plate.position.y + glass_half - 1.0) * 0.5)
				icon_y = maxf(minf(icon_y, plate.position.y - icon_radius - 1.0), -glass_half + icon_radius)
				icon_step = icon_radius * 2.5
				if icon_count > 1:
					icon_step = minf(icon_step, (glass_half * 2.0 - icon_radius * 2.0) / float(icon_count - 1))
				for i: int in icon_count:
					icons.append(Vector2((float(i) - float(icon_count - 1) * 0.5) * icon_step, icon_y))
		else:
			form = FORM_STACKED
			any_word = false
			var parts: PackedStringArray = count_text.split("/")
			var top_text: String = parts[0]
			var bottom_text: String = parts[1] if parts.size() > 1 else ""
			var wide: float = maxf(
				face.get_string_size(top_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, floor_px).x,
				face.get_string_size(bottom_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, floor_px).x)
			var stack: Vector2 = Vector2(wide + pad, minf(glyph * 2.0 + 3.0, extent))
			# The type icons in a column beside the plate, where the cell
			# leaves 2 px of radius for them; else the plate alone.
			icon_count = accepts if accepts > 0 else GameTypes.PARTICLE_TYPE_COUNT
			icon_radius = minf(maxf(extent * 0.07, SMALL_ICON_RADIUS), (extent - stack.x - 1.0) * 0.5)
			if icon_radius < 2.0:
				icon_count = 0
				icon_radius = 0.0
			var total: float = stack.x + (icon_radius * 2.0 + 1.0 if icon_count > 0 else 0.0)
			plate = Rect2(Vector2(total * 0.5 - stack.x, -stack.y * 0.5), stack)
			var row: float = (stack.y - 1.0) * 0.25
			lines = [
				{&"text": top_text, &"at": Vector2(plate.get_center().x, -row - 0.5)},
				{&"text": bottom_text, &"at": Vector2(plate.get_center().x, row + 0.5)},
			]
			icon_y = 0.0
			icon_step = icon_radius * 2.5
			if icon_count > 1:
				icon_step = minf(icon_step, (stack.y - icon_radius * 2.0) / float(icon_count - 1))
			for i: int in icon_count:
				icons.append(Vector2(-total * 0.5 + icon_radius, (float(i) - float(icon_count - 1) * 0.5) * icon_step))
		reach = maxf(plate.position.length(), plate.end.length())
	else:
		for i: int in accepts:
			icons.append(Vector2((float(i) - float(accepts - 1) * 0.5) * icon_step, icon_y))
	out[&"form"] = form
	out[&"plate"] = plate
	out[&"lines"] = lines
	out[&"icons"] = icons
	out[&"any_word"] = any_word
	out[&"icon_radius"] = icon_radius
	out[&"icon_y"] = icon_y
	out[&"icon_step"] = icon_step
	out[&"any_y"] = any_y
	out[&"any_size"] = any_size
	out[&"count_y"] = count_y
	out[&"count_size"] = count_size
	out[&"reach"] = reach
	# The tag ("O2") in the top left corner, where a fifth of the cell holds
	# the floor; a smaller cell draws none (tagged_kind() carries it).
	var tag_size: int = maxi(floor_px, ThemePalette.fitted_font_size(extent, 0.16, 0.2))
	out[&"tag_size"] = tag_size
	out[&"tag_shown"] = form == FORM_RING and float(tag_size) <= extent * 0.2 + 0.5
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


## The largest size from `size` down to UiStyle.MIN_TEXT_PX at which
## `text`, centred at height `y`, stays inside the circle of radius `clear`
## (the floor itself where it does not: the caller then takes another form).
static func _fit_text(face: Font, text: String, size: int, y: float, clear: float) -> int:
	var fitted: int = size
	while fitted > UiStyle.MIN_TEXT_PX and _text_reach(face, text, fitted, y) > clear:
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
