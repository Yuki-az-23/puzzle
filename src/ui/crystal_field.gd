extends Node2D
## The board's "CrystalLayer": the light a perfect wave leaves on the grid
## (spec 8.2 "Equilibrium Wave": the grid floods with light and
## crystallizes) and the last level's, 64 ("Grid crystallizes", spec
## section 7).
##
##     const CrystalField := preload("res://src/ui/crystal_field.gd")
##     field.play(CrystalField.MODE_PERFECT, grid_size, cell_size, tint, held)
##
## UNDER EVERYTHING (phone audit 2026-12-22, F7). It is a picture on the
## board's glass, never on what stands there: the board makes it the grid's
## first (internal) child, so it is drawn over the cells' glass and under
## the Emitters, the Observers, the paths, the pieces and the particles. A
## cell that holds something (`held`: an Emitter, a piece, an Observer, a
## Barrier) only fills with light; the crystal's lines grow in free cells, so
## none crosses a number or a sign.
##
## The colour is the board's: ThemePalette.good() (UiStyle token
## status.good, so high contrast and the colour-blind modes change it with
## the rest of the screen). When a setting changes the board calls restyle()
## with the new colour: the reduced-motion and high-contrast flags are read
## again and an effect that is showing switches to the new look at once.
##
## MODES
##   MODE_PERFECT  a perfect wave: from the middle of the grid outwards every
##                 cell fills with light and gets crystal facets, then it all
##                 fades. PERFECT_SECONDS, or less where the caller has less
##                 time (seconds_for(): the light then travels faster; under
##                 LEAST_SECONDS, one rise and one fall, there is none). The
##                 board plays it over the END of the replay, so nothing of it
##                 is left when the next wave opens for planning.
##   MODE_FINALE   the last level won: the same light, slower on its way out
##                 (FINALE_SECONDS), and the crystal stays until the board
##                 leaves for the result.
##
## NO FLASH. A cell's light rises over UiStyle.LIGHT_EASE_MIN and falls over
## the same (cell_light(), linear like every other light: StageLight).
##
## ACCESSIBILITY (style spec: glow and light never flash; no glow in high
## contrast or under reduced motion)
##   Reduced motion  no wave and no fill: the facets appear at once, at rest,
##                   on every free cell (perfect: until the time is over;
##                   finale: until the board leaves). The board plays the
##                   perfect wave's only where nothing opens after it.
##   High contrast   no fill: crisp, wider facet lines (2.5 px).
##
## FADING OUT. stop() removes the effect in one frame; fade_out() lets what
## is showing fade to nothing over FADE_SECONDS first (the board uses it when
## a skip, a rewind or the next pulse interrupts the light, so a grid-wide
## fill is never cut in one frame; stop() only where the grid is rebuilt: a
## load, a restart, leaving the level). While it fades the wave stands
## still, so the light only gets weaker. Under reduced motion and in high
## contrast there is no fill to cut, and fade_out() stops at once.
##
## THE PRICE. The cells are grouped in at most RINGS rings by their way from
## the middle. A ring is one child node that draws its cells once, as one
## triangle list, and only its alpha moves: at most RINGS draw commands and
## no redraw while it plays (before: some nine hundred on a 12 x 12 board).
##
## The pure statics (cell_delay(), ring_of(), cell_light(), seconds_for(),
## fill_peak(), facet_peak(), cell_shape()) hold the rules, so they are
## unit-tested without a scene (tests/unit/test_crystal_field.gd).

const ThemePalette := preload("res://src/ui/theme_palette.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const LineMesh := preload("res://src/ui/look/line_mesh.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const MODE_NONE: StringName = &""
const MODE_PERFECT: StringName = &"perfect"
const MODE_FINALE: StringName = &"finale"

## The shortest a perfect wave's light can be: one rise and one fall.
const LEAST_SECONDS: float = 2.0 * UiStyle.LIGHT_EASE_MIN
## A perfect wave's light: the same, and the way from the middle outwards.
const PERFECT_SECONDS: float = LEAST_SECONDS + 0.3
## Length of the finale's crystallizing wave, seconds (it then holds).
const FINALE_SECONDS: float = 1.8
## Rings of cells the light travels through.
const RINGS: int = 8
## The strongest fill of a cell: a perfect wave's and the held finale's.
const FLOOD_PEAK: float = 0.24
const FINALE_FILL: float = 0.16
## The strongest facets: quiet under a replay, brighter for the finale and
## in high contrast, where the lines are all there is.
const FACET_PEAK: float = 0.5
const FINALE_FACETS: float = 0.8
const CONTRAST_FACETS: float = 0.8
## Length of fade_out(), seconds.
const FADE_SECONDS: float = 0.2

var mode: StringName = MODE_NONE
var grid_size: Vector2i = Vector2i.ZERO
## Setting it while the effect shows draws the cells again at the new size.
var cell_size: float = 64.0:
	set(value):
		if is_equal_approx(cell_size, value):
			return
		cell_size = value
		if mode != MODE_NONE:
			_build()
var color: Color = Color.WHITE
## The cells that hold something: {Vector2i: any value}.
var held: Dictionary = {}
## Captured when play() is called and read again by restyle().
var reduced: bool = false
var high_contrast: bool = false

## Seconds the effect takes (seconds_for() of what it was given).
var _length: float = PERFECT_SECONDS
var _age: float = 0.0
## Seconds of fade_out() left and its whole length (0 = not fading).
var _fade_left: float = 0.0
var _fade_total: float = 0.0
## One node per ring that has cells, by ring.
var _ring_nodes: Dictionary[int, Node2D] = {}


func _init() -> void:
	set_process(false)


## Starts `kind` (MODE_PERFECT / MODE_FINALE) on a grid of `cells`, each
## `cell_pixels` wide, in `tint`; `held_cells` holds the cells with something
## on them. `seconds`: the time a perfect wave's light has (0 = all it
## needs); too little for one rise and one fall starts nothing. The
## reduced-motion and high-contrast settings are read now.
func play(kind: StringName, cells: Vector2i, cell_pixels: float, tint: Color, held_cells: Dictionary = {}, seconds: float = 0.0) -> void:
	stop()
	var length: float = duration_of(kind)
	if kind == MODE_PERFECT and seconds > 0.0:
		length = seconds_for(seconds)
	if kind == MODE_NONE or length <= 0.0:
		return
	grid_size = cells
	cell_size = cell_pixels
	color = tint
	held = held_cells
	reduced = ThemePalette.reduced_motion()
	high_contrast = ThemePalette.high_contrast()
	mode = kind
	_length = length
	set_process(true)
	_build()


## Applies changed settings to the effect: `tint` is the new colour
## (ThemePalette.good()), and reduced motion and high contrast are read
## again. Turning reduced motion on shows the static facets at once (a
## perfect wave's still end with its time); turning it off lets the wave go
## on from where its time is.
func restyle(tint: Color) -> void:
	color = tint
	reduced = ThemePalette.reduced_motion()
	high_contrast = ThemePalette.high_contrast()
	if mode == MODE_NONE:
		return
	if is_fading() and (reduced or high_contrast):
		stop()
		return
	set_process(mode == MODE_PERFECT or _age < _length or is_fading())
	_build()


## Removes the effect at once.
func stop() -> void:
	mode = MODE_NONE
	_age = 0.0
	_fade_left = 0.0
	_fade_total = 0.0
	set_process(false)
	for ring: int in _ring_nodes:
		_ring_nodes[ring].visible = false


## Lets the effect fade to nothing over `seconds` and then removes it; the
## wave stops where it is, so nothing gets brighter on the way. At once
## (stop()) under reduced motion and in high contrast (the settings are read
## now), where there is no fill, and when nothing is showing.
func fade_out(seconds: float = FADE_SECONDS) -> void:
	if mode == MODE_NONE:
		return
	if seconds <= 0.0 or reduced or high_contrast or ThemePalette.reduced_motion() or ThemePalette.high_contrast():
		stop()
		return
	if is_fading():
		return
	_fade_total = seconds
	_fade_left = seconds
	set_process(true)


## True while fade_out() runs.
func is_fading() -> bool:
	return _fade_total > 0.0


## 1 normally; falling from 1 to 0 while fade_out() runs.
func fade_factor() -> float:
	return clampf(_fade_left / _fade_total, 0.0, 1.0) if _fade_total > 0.0 else 1.0


## True while something is drawn (or is about to be: the light starts dark).
func is_active() -> bool:
	return mode != MODE_NONE


## 0-1: how far the effect has got (always 1 under reduced motion).
func progress() -> float:
	if reduced:
		return 1.0
	return clampf(_age / _length, 0.0, 1.0)


## {mode, progress, reduced, high_contrast, color, flood_alpha, facet_alpha
## (the strongest fill and lines of any cell now, fade_out() included),
## fading}, for tests and the debug overlay.
func get_state() -> Dictionary:
	var light: float = 0.0
	if mode != MODE_NONE:
		for ring: int in RINGS:
			light = maxf(light, _ring_light(ring))
	return {
		"mode": mode, "progress": progress() if mode != MODE_NONE else 0.0,
		"reduced": reduced, "high_contrast": high_contrast, "color": color,
		"flood_alpha": fill_peak(mode, reduced, high_contrast) * light,
		"facet_alpha": facet_peak(mode, high_contrast) * light,
		"fading": is_fading(),
	}


## The cells of ring `ring` (0 = the middle), in reading order; for tests.
func cells_in_ring(ring: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in grid_size.y:
		for x: int in grid_size.x:
			if ring_of(cell_delay(Vector2i(x, y), grid_size)) == ring:
				out.append(Vector2i(x, y))
	return out


## Advances the effect by `delta` seconds (also used by tests).
func step(delta: float) -> void:
	if mode == MODE_NONE:
		return
	if is_fading():
		_fade_left -= maxf(0.0, delta)
		if _fade_left <= 0.0:
			stop()
		else:
			_light_rings()
		return
	_age += maxf(0.0, delta)
	if _age >= _length:
		if mode == MODE_PERFECT:
			stop()
			return
		# The finale holds its last picture; nothing moves any more.
		set_process(false)
	_light_rings()


func _process(delta: float) -> void:
	step(delta)


# ----------------------------------------------------------------------------
# Drawing: one node a ring, drawn once; only its alpha moves
# ----------------------------------------------------------------------------

func _build() -> void:
	var cells: Dictionary[int, Array] = {}
	for ring: int in RINGS:
		var here: Array[Vector2i] = cells_in_ring(ring)
		if not here.is_empty():
			cells[ring] = here
	for ring: int in _ring_nodes.keys():
		if not cells.has(ring):
			_ring_nodes[ring].free()
			_ring_nodes.erase(ring)
	for ring: int in cells:
		if not _ring_nodes.has(ring):
			var node: Node2D = Node2D.new()
			node.name = "Ring%d" % ring
			node.draw.connect(_draw_ring.bind(ring))
			add_child(node)
			_ring_nodes[ring] = node
		_ring_nodes[ring].queue_redraw()
	_light_rings()


func _draw_ring(ring: int) -> void:
	if mode == MODE_NONE or not _ring_nodes.has(ring):
		return
	var canvas: Node2D = _ring_nodes[ring]
	var fill: float = fill_peak(mode, reduced, high_contrast)
	var facets: float = facet_peak(mode, high_contrast)
	var feather: float = LineMesh.feather_for(canvas)
	var free_cell: Dictionary = cell_shape(cell_size, true, fill, facets, high_contrast, feather)
	var held_cell: Dictionary = cell_shape(cell_size, false, fill, facets, high_contrast, feather)
	var mesh: LineMesh = LineMesh.new(feather)
	for cell: Vector2i in cells_in_ring(ring):
		var shape: Dictionary = held_cell if held.has(cell) else free_cell
		var place: Transform2D = Transform2D(0.0, Vector2(cell) * cell_size)
		mesh.points.append_array(place * (shape["points"] as PackedVector2Array))
		mesh.colors.append_array(shape["colors"] as PackedColorArray)
	var tint: PackedColorArray = PackedColorArray()
	for vertex: Color in mesh.colors:
		tint.append(Color(color.r, color.g, color.b, vertex.a))
	mesh.colors = tint
	mesh.draw(canvas)


func _light_rings() -> void:
	for ring: int in _ring_nodes:
		var light: float = _ring_light(ring) if mode != MODE_NONE else 0.0
		_ring_nodes[ring].visible = light > 0.0
		_ring_nodes[ring].modulate.a = light


## 0-1: the light of ring `ring` now, fade_out() included.
func _ring_light(ring: int) -> float:
	return cell_light(mode, float(ring) / float(RINGS - 1), _age, _length, reduced) * fade_factor()


# ----------------------------------------------------------------------------
# The rules (pure)
# ----------------------------------------------------------------------------

## Seconds the wave of `kind` takes when nothing hurries it.
static func duration_of(kind: StringName) -> float:
	return FINALE_SECONDS if kind == MODE_FINALE else PERFECT_SECONDS


## The time a perfect wave's light takes when it has `left` seconds: at most
## PERFECT_SECONDS; 0 (none) when that is not one rise and one fall.
static func seconds_for(left: float) -> float:
	if left < LEAST_SECONDS - 0.0001:
		return 0.0
	return minf(left, PERFECT_SECONDS)


## 0-1: when the light reaches `cell`: 0 for the middle of the grid, 1 for
## the farthest corner.
static func cell_delay(cell: Vector2i, cells: Vector2i) -> float:
	var middle: Vector2 = (Vector2(cells) - Vector2.ONE) * 0.5
	var farthest: float = middle.length()
	if farthest <= 0.0:
		return 0.0
	return clampf((Vector2(cell) - middle).length() / farthest, 0.0, 1.0)


## The ring (0 .. RINGS - 1) of a cell with that cell_delay().
static func ring_of(delay: float) -> int:
	return clampi(roundi(delay * float(RINGS - 1)), 0, RINGS - 1)


## 0-1: the light of a cell with that `delay` (0-1), `age` seconds into an
## effect of `length` seconds. It rises over LIGHT_EASE_MIN once the light
## has reached it; a perfect wave's falls again over the same and is dark at
## `length`, the finale's stays. Reduced motion: 1, a still picture.
static func cell_light(kind: StringName, delay: float, age: float, length: float, is_reduced: bool) -> float:
	if kind == MODE_NONE:
		return 0.0
	if is_reduced:
		return 1.0
	if kind == MODE_FINALE:
		var way: float = maxf(0.0, FINALE_SECONDS - UiStyle.LIGHT_EASE_MIN)
		return clampf((age - clampf(delay, 0.0, 1.0) * way) / UiStyle.LIGHT_EASE_MIN, 0.0, 1.0)
	var spread: float = maxf(0.0, length - LEAST_SECONDS)
	return StageLight.envelope(age - clampf(delay, 0.0, 1.0) * spread, LEAST_SECONDS)


## The alpha of a cell's fill at full light: none under reduced motion and in
## high contrast (no glow).
static func fill_peak(kind: StringName, is_reduced: bool, is_high_contrast: bool) -> float:
	if kind == MODE_NONE or is_reduced or is_high_contrast:
		return 0.0
	return FINALE_FILL if kind == MODE_FINALE else FLOOD_PEAK


## The alpha of the crystal's lines at full light.
static func facet_peak(kind: StringName, is_high_contrast: bool) -> float:
	if kind == MODE_NONE:
		return 0.0
	if is_high_contrast:
		return CONTRAST_FACETS
	return FINALE_FACETS if kind == MODE_FINALE else FACET_PEAK


## One cell of `cell_px` at the origin, all inside its glass: the light
## (alpha `fill`) and, in a free cell, the crystal (alpha `facets`): a diamond
## through the middles of the edges and a line from each corner to it.
## {"points", "colors"}: a triangle list in white; only the alphas count.
static func cell_shape(cell_px: float, is_free: bool, fill: float, facets: float, is_high_contrast: bool, feather: float) -> Dictionary:
	var mesh: LineMesh = LineMesh.new(feather)
	var glass: Rect2 = GridCell.glass_rect(Vector2(cell_px, cell_px))
	if fill > 0.0:
		mesh.shape(GridCell.rounded_points(glass, cell_px * GridCell.GLASS_RADIUS), Color(1.0, 1.0, 1.0, fill))
	if is_free and facets > 0.0:
		var tint: Color = Color(1.0, 1.0, 1.0, facets)
		var width: float = minf(2.5, cell_px * 0.06) if is_high_contrast else clampf(cell_px * 0.022, 0.8, 2.0)
		# The mitred corners and the feather stay inside the glass.
		var inner: Rect2 = glass.grow(-(width + feather) * 1.5)
		var middle: Vector2 = inner.get_center()
		mesh.line(PackedVector2Array([
			Vector2(middle.x, inner.position.y), Vector2(inner.end.x, middle.y),
			Vector2(middle.x, inner.end.y), Vector2(inner.position.x, middle.y),
			Vector2(middle.x, inner.position.y),
		]), tint, width)
		for corner: Vector2 in [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]:
			mesh.line(PackedVector2Array([corner.lerp(middle, 0.12), corner.lerp(middle, 0.5)]), tint, width)
	return {"points": mesh.points, "colors": mesh.colors}
