extends Control
## One cell of the board (scene: grid_cell.tscn, a child of the board's
## GridContainer). Draws the cell itself: empty, wall, source (arrow in the
## source direction, particle shape in its type colour, how many it emits on
## the upcoming turn) or collector (accepted types, delivered / need and, for
## a waiting Observer, its waiting marks; spec 15.29).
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
##   Every cell has board.bg under it and, inset by GLASS_INSET of the cell,
##   a rounded square (radius GLASS_RADIUS of the cell): a surface.glass fill,
##   a glass.highlight gradient over its top GLASS_HIGHLIGHT and a 1 px
##   board.grid edge (glass_rect(), rounded_points()). High contrast: an
##   opaque surface.cell fill and a 2 px board.grid edge. A Barrier is the
##   same shape in solid surface.wall with its brick hatch and no highlight.
##   An Emitter keeps its arrow, particle icon and counts over a still orb in
##   the particle colour; an Observer keeps its accepted types and counts
##   inside a ring that fills clockwise from the top in light.solus up to
##   observer_light(). Debug wireframe: the flat cell, its border and the
##   text label only. The orb and the rings are the statics
##   draw_emitter_orb() and draw_observer_rings(), which the board's floor
##   reflection (src/ui/board_reflection.gd) draws too.
##
## WAITING (spec 15.29)
##   An Observer counts against its `need` (required + waiting marks), which
##   the board gives with set_need(need, marks) after each wave's replay;
##   set_collector() starts it at `required` with no marks. A rise in need
##   lowers the ring's target, and the ring eases down to it like any other
##   change (LIGHT below), never in one frame. The marks (waiting_marks(),
##   0..GameTypes.WAITING_CAP) are drawn as up to three small calm rings with
##   a quarter wedge (a "◔"), MARK_* below, in a row under the count, each
##   cut out of the rings by a board.bg rim: a stage.muted ring and a
##   light.solus wedge, shapes so they never rest on
##   colour alone, never red. They are drawn only when the cell is at least
##   MARKS_MIN_EXTENT px (marks_shown(); the HUD row always shows them), in
##   every contrast and motion mode, and not in the floor reflection (which
##   draws only the rings). The descriptions name the need and, with marks,
##   say how long it waited ("O2 has waited 2 waves; it now asks for 6.").
##
## LIGHT
##   `observer_light()` is the Observer's shown fill. It eases towards
##   StageLight.observer_fill(delivered, need) at no more than
##   1 / UiStyle.LIGHT_EASE_MIN per second (real seconds of _process, both
##   ways, so a rewind never cuts it), and jumps there under reduced motion.
##   set_collector() shows the fill of a freshly built Observer at once.
##   `collected()` (a particle arrived) only nudges that easing; there is no
##   flash. `refused()` is the soft "not here" cue: over LIGHT_EASE_MIN
##   (StageLight.RISE_SECONDS) the cell darkens under a board.bg overlay at
##   REFUSED_SHADE (40 %) with a small cross in stage.muted, then both fade
##   out over StageLight.FALL_SECONDS (real seconds, in every mode; no red,
##   no shake). `refused_level()` is that cue's strength 0..1. An Emitter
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
##   The cell's _draw() paints board.bg and the glass; then the "Glow" child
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

## The glass square's inset and corner radius as shares of the cell, and
## the highlight's height as a share of the glass square.
const GLASS_INSET: float = 0.07
const GLASS_RADIUS: float = 0.16
const GLASS_HIGHLIGHT: float = 0.2
## Points per rounded corner.
const CORNER_SEGMENTS: int = 6
## The Emitter halo's alpha: base plus the breath's swing.
const EMITTER_GLOW_BASE: float = 0.25
const EMITTER_GLOW_BREATH: float = 0.15
## A full Observer's halo alpha.
const OBSERVER_GLOW_ALPHA: float = 0.5
## refused(): the board.bg overlay's alpha at full strength, and the cross's
## half arm and stroke as shares of the cell.
const REFUSED_SHADE: float = 0.4
const REFUSED_CROSS_ARM: float = 0.12
const REFUSED_CROSS_WIDTH: float = 0.04
## The halo's side as a share of the cell (the texture fades out well
## inside its square, so the light stays on its own cell).
const GLOW_SCALE: float = 1.0
## Waiting marks (spec 15.29): drawn on cells at least this many px; a
## mark's radius (never under MARK_MIN_PX) and the distance between marks as
## shares of the cell, the row's height below the centre (over the inner
## ring and the outer one), and the board.bg rim cut round each mark so it
## reads over the rings. Judged on a render of the board_waiting state (Task 6): a
## 2.5 px mark at a 48 px cell sat on the rings as a dot, its wedge lost;
## 3 px with a 1 px rim reads as three separate marks at 48 px and as a
## clear "◔" from 64 px, in both contrast modes.
const MARKS_MIN_EXTENT: float = 48.0
const MARK_RADIUS: float = 0.04
const MARK_MIN_PX: float = 3.0
const MARK_STEP: float = 0.1
const MARK_ROW_Y: float = 0.33
const MARK_RIM_PX: float = 1.0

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
## What the Observer asks for now: required + its waiting marks (spec 15.29).
var need: int = 0
var _waiting_marks: int = 0
## Number sources / collectors when the level has more than one of them.
var show_index: bool = false
## Debug wireframe mode: border and text labels only.
var wireframe: bool = false

var _observer_light: float = 0.0
var _glow_level: float = 0.0
var _breath_time: float = 0.0
var _glow: CellGlow = null
var _content: CellContent = null
var _refused_light: StageLight = StageLight.new()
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


## The refused() cue (see LIGHT in the header): a board.bg overlay and a
## stage.muted cross at the strength of the cell's refused light; the
## cell's last child, so it reads above the content.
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
		var shade: Color = ThemePalette.board_background()
		draw_rect(Rect2(Vector2.ZERO, host.size), Color(shade.r, shade.g, shade.b, REFUSED_SHADE * strength), true)
		var muted: Color = ThemePalette.stage_muted()
		var cross: Color = Color(muted.r, muted.g, muted.b, strength)
		var center: Vector2 = host.size * 0.5
		var arm: float = extent * REFUSED_CROSS_ARM
		var width: float = maxf(2.0, extent * REFUSED_CROSS_WIDTH)
		draw_line(center + Vector2(-arm, -arm), center + Vector2(arm, arm), cross, width, true)
		draw_line(center + Vector2(-arm, arm), center + Vector2(arm, -arm), cross, width, true)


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


## A placement or a particle was refused here: the cell darkens softly and
## a grey cross shows, then both fade (see LIGHT in the header). Never red,
## never a shake. Again while it shows: rises again from where it is.
func refused() -> void:
	if _refused_node == null:
		_refused_node = CellRefused.new()
		_refused_node.name = "Refused"
		add_child(_refused_node)
	_keep_refused_last()
	_refused_light.hit()
	set_process(true)


## The refused() cue's strength 0..1 (0 when it is not showing).
func refused_level() -> float:
	return _refused_light.level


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
		var refused_before: float = _refused_light.level
		_refused_light.step(seconds)
		var strength: float = _refused_light.level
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
	if ThemePalette.high_contrast():
		draw_colored_polygon(points, ThemePalette.cell_fill())
		draw_polyline(outline, ThemePalette.grid_line(), 2.0)
		return
	draw_colored_polygon(points, UiStyle.color(&"surface.glass"))
	var highlight: Color = UiStyle.color(&"glass.highlight")
	if highlight.a > 0.0:
		# The top GLASS_HIGHLIGHT of the square: its two top corners and their
		# sides down to the cut, fading from the top edge to the cut.
		var cut: float = glass.position.y + glass.size.y * GLASS_HIGHLIGHT
		var top: PackedVector2Array = PackedVector2Array()
		top.append(Vector2(glass.position.x, cut))
		for i: int in (CORNER_SEGMENTS + 1) * 2:
			if points[i].y <= cut:
				top.append(points[i])
		top.append(Vector2(glass.end.x, cut))
		var height: float = maxf(cut - glass.position.y, 0.001)
		var colors: PackedColorArray = PackedColorArray()
		for point: Vector2 in top:
			var fade: float = clampf(1.0 - (point.y - glass.position.y) / height, 0.0, 1.0)
			colors.append(Color(highlight.r, highlight.g, highlight.b, highlight.a * fade))
		if top.size() >= 3:
			draw_polygon(top, colors)
	draw_polyline(outline, ThemePalette.grid_line(), 1.0)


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


## A Barrier: the glass square's shape in solid surface.wall with no
## highlight, and a brick hatch so it does not rely on colour alone.
func _draw_wall(extent: float) -> void:
	var inner: Rect2 = glass_rect(size)
	var points: PackedVector2Array = rounded_points(inner, extent * GLASS_RADIUS)
	var color: Color = ThemePalette.wall()
	draw_colored_polygon(points, color)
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
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, color.lightened(0.25), 2.0)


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
	if source_next_count > 0:
		var count_text: String = "x%d" % source_next_count
		ThemePalette.draw_text_centered(canvas, corner_center(count_pos, count_text, corner_size, inside), count_text, corner_size, ThemePalette.text(), 3)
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
	draw_observer_rings(canvas, center, extent, observer_light(), collector_accepts)
	# Accepted types as small shapes along the top ("*" = any type).
	var icon_radius: float = extent * 0.085
	if any_type:
		ThemePalette.draw_text_centered(canvas, center - Vector2(0.0, extent * 0.2), I18n.t("any").to_upper(), ThemePalette.fitted_font_size(extent, 0.16, 0.2), ThemePalette.text(), 3)
	else:
		var total: int = collector_accepts.size()
		for i: int in total:
			var offset: float = (float(i) - float(total - 1) * 0.5) * icon_radius * 2.6
			Particle.draw_icon(canvas, center + Vector2(offset, -extent * 0.17), icon_radius, collector_accepts[i])
	# Delivered / need.
	var progress_size: int = ThemePalette.fitted_font_size(extent, 0.22, 0.28)
	var progress_color: Color = ThemePalette.good() if met else ThemePalette.text()
	ThemePalette.draw_text_centered(canvas, center + Vector2(0.0, extent * 0.14), "%d/%d" % [delivered, need], progress_size, progress_color, 3)
	if _waiting_marks > 0 and marks_shown():
		var radius: float = maxf(MARK_MIN_PX, extent * MARK_RADIUS)
		var step: float = maxf(radius * 2.4, extent * MARK_STEP)
		for i: int in _waiting_marks:
			var offset: float = (float(i) - float(_waiting_marks - 1) * 0.5) * step
			draw_waiting_mark(canvas, center + Vector2(offset, extent * MARK_ROW_Y), radius, 1.0, MARK_RIM_PX)
	if show_index:
		ThemePalette.draw_text_centered(
			canvas, Vector2(extent * 0.15, extent * 0.13), index_tag(),
			ThemePalette.fitted_font_size(extent, 0.16, 0.2), ThemePalette.text_dim(), 3)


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
## on `center` in a cell of `extent` px. The cell's Content draws it, and so
## does the board's floor reflection (src/ui/board_reflection.gd).
static func draw_emitter_orb(canvas: CanvasItem, center: Vector2, extent: float, type: int) -> void:
	var color: Color = ThemePalette.particle_color(type)
	var orb: float = extent * 0.3
	var hc: bool = ThemePalette.high_contrast()
	canvas.draw_circle(center, orb, Color(color.r, color.g, color.b, 0.3 if hc else 0.22))
	canvas.draw_arc(center, orb, 0.0, TAU, 32, Color(color.r, color.g, color.b, 1.0 if hc else 0.7),
		maxf(2.0 if hc else 1.5, extent * 0.03), true)


## The Observer's rings in a cell of `extent` px: the light it keeps (a soft
## wash inside, the ring's track, and the ring filling clockwise from the
## top up to `light`, its observer_light()) and the accepted type's colour
## on a thin inner ring (white for `accepts` of any type). The cell's
## Content draws them, and so does the board's floor reflection.
static func draw_observer_rings(canvas: CanvasItem, center: Vector2, extent: float, light: float, accepts: Array[int]) -> void:
	var any_type: bool = accepts.is_empty() or accepts.size() >= GameTypes.PARTICLE_TYPE_COUNT
	var color: Color = Color.WHITE if any_type else ThemePalette.particle_color(accepts[0])
	var hc: bool = ThemePalette.high_contrast()
	var solus: Color = ThemePalette.solus()
	var radius: float = extent * 0.42
	if light > 0.0 and not hc:
		canvas.draw_circle(center, radius, Color(solus.r, solus.g, solus.b, 0.1 * light))
	var track: Color = UiStyle.color(&"line.control") if hc else Color(solus.r, solus.g, solus.b, 0.22)
	canvas.draw_arc(center, radius, 0.0, TAU, 40, track, maxf(2.0, extent * 0.05), true)
	canvas.draw_arc(center, extent * 0.3, 0.0, TAU, 32, Color(color.r, color.g, color.b, 0.55), maxf(1.5, extent * 0.025), true)
	if light > 0.0:
		var start: float = -PI * 0.5
		canvas.draw_arc(center, radius, start, start + TAU * light, maxi(4, int(48.0 * light)), solus, maxf(3.0, extent * 0.08), true)
