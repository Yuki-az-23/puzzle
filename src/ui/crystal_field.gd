extends Control
## The board's "CrystalLayer": the grid-wide crystal effects of spec 8.2
## ("Equilibrium Wave": the grid floods with light and crystallizes) and of
## the last level, 48 ("Grid crystallizes", spec section 7).
##
##     const CrystalField := preload("res://src/ui/crystal_field.gd")
##     field.play(CrystalField.MODE_PERFECT, grid_size, cell_size, ThemePalette.good())
##
## The board places it over the grid, under the particles (same position and
## size as the other layers) and feeds it the colour: ThemePalette.good()
## (UiStyle token status.good, so high contrast and the colour-blind modes
## change it with the rest of the screen). It never takes input. When a
## setting changes the board calls restyle() with the new colour: the
## reduced-motion and high-contrast flags are read again and an effect that
## is showing switches to the new look at once.
##
## MODES
##   MODE_PERFECT  a perfect turn: from the middle of the grid outwards every
##                 cell lights up (a soft fill, the "flood of light") and gets
##                 crystal facets, then everything fades. PERFECT_SECONDS.
##   MODE_FINALE   the last level won: the same wave, slower (FINALE_SECONDS), and
##                 the crystal stays until the board leaves for the result.
##
## ACCESSIBILITY (style spec: glow and light never flash; no glow in high
## contrast or under reduced motion)
##   Reduced motion  no wave and no fill: the facets appear at once, at rest,
##                   on every cell (perfect: until PERFECT_SECONDS have
##                   passed; finale: until the board leaves).
##   High contrast   no fill (flood_alpha() is 0): crisp, wider facet lines
##                   (2.5 px). Their opacity follows facet_alpha() as in the
##                   normal look (the perfect turn's facets still fade out).
##
## FADING OUT. stop() removes the effect in one frame; fade_out() lets what
## is showing fade to nothing over FADE_SECONDS first (the board uses it when
## a rewind or the next pulse interrupts a perfect turn's flood, so a
## grid-wide fill is never cut in one frame; stop() only where the grid is
## rebuilt: a load, a restart, leaving the level). While it fades the wave stands still, so the light
## only gets weaker. Under reduced motion and in high contrast there is no
## fill to cut, and fade_out() stops at once.
##
## The pure statics (cell_delay(), cell_amount(), flood_alpha(),
## facet_alpha()) hold the timing so it is unit-tested without a scene.

const ThemePalette := preload("res://src/ui/theme_palette.gd")

const MODE_NONE: StringName = &""
const MODE_PERFECT: StringName = &"perfect"
const MODE_FINALE: StringName = &"finale"

## Length of a perfect turn's flood, seconds.
const PERFECT_SECONDS: float = 1.3
## Length of the finale's crystallizing wave, seconds (it then holds).
const FINALE_SECONDS: float = 1.8
## Part of the effect over which the wave travels from the middle to the
## corners; each cell then takes the rest of WAVE_CELL_PART to light up.
const WAVE_SPREAD: float = 0.55
const WAVE_CELL_PART: float = 0.3
## Strongest fill alpha of the flood (perfect) and of the held finale.
const FLOOD_PEAK: float = 0.32
const FINALE_FILL: float = 0.16
## Length of fade_out(), seconds.
const FADE_SECONDS: float = 0.2

var mode: StringName = MODE_NONE
var grid_size: Vector2i = Vector2i.ZERO
var cell_size: float = 64.0
var color: Color = Color.WHITE
## Captured when play() is called and read again by restyle().
var reduced: bool = false
var high_contrast: bool = false

var _age: float = 0.0
## Seconds of fade_out() left and its whole length (0 = not fading).
var _fade_left: float = 0.0
var _fade_total: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_process(false)


## Starts `kind` (MODE_PERFECT / MODE_FINALE) on a grid of `cells`, each
## `cell_pixels` wide. The reduced-motion and high-contrast settings are
## read now.
func play(kind: StringName, cells: Vector2i, cell_pixels: float, tint: Color) -> void:
	mode = kind
	grid_size = cells
	cell_size = cell_pixels
	color = tint
	reduced = ThemePalette.reduced_motion()
	high_contrast = ThemePalette.high_contrast()
	_age = 0.0
	_fade_left = 0.0
	_fade_total = 0.0
	set_process(mode != MODE_NONE)
	queue_redraw()


## Applies changed settings to the effect: `tint` is the new colour
## (ThemePalette.good()), and reduced motion and high contrast are read
## again. Turning reduced motion on shows the static facets at once (a
## perfect turn still ends after PERFECT_SECONDS); turning it off lets the
## wave go on from where its time is.
func restyle(tint: Color) -> void:
	color = tint
	reduced = ThemePalette.reduced_motion()
	high_contrast = ThemePalette.high_contrast()
	if mode != MODE_NONE:
		if is_fading() and (reduced or high_contrast):
			stop()
			return
		var running: bool = mode == MODE_PERFECT or _age < duration_of(mode) or is_fading()
		set_process(running)
	queue_redraw()


## Removes the effect at once.
func stop() -> void:
	mode = MODE_NONE
	_age = 0.0
	_fade_left = 0.0
	_fade_total = 0.0
	set_process(false)
	queue_redraw()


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
	queue_redraw()


## True while fade_out() runs.
func is_fading() -> bool:
	return _fade_total > 0.0


## 1 normally; falling from 1 to 0 while fade_out() runs.
func fade_factor() -> float:
	return clampf(_fade_left / _fade_total, 0.0, 1.0) if _fade_total > 0.0 else 1.0


## True while something is drawn.
func is_active() -> bool:
	return mode != MODE_NONE


## 0-1: how far the wave has got (always 1 under reduced motion).
func progress() -> float:
	if reduced:
		return 1.0
	return clampf(_age / duration_of(mode), 0.0, 1.0)


## {mode, progress, reduced, high_contrast, color, flood_alpha, facet_alpha,
## fading} (the two alphas already include fade_out())
## for tests and the debug overlay.
func get_state() -> Dictionary:
	var at: float = progress()
	var fade: float = fade_factor()
	return {
		"mode": mode, "progress": at, "reduced": reduced, "high_contrast": high_contrast, "color": color,
		"flood_alpha": flood_alpha(mode, at, reduced, high_contrast) * fade,
		"facet_alpha": facet_alpha(mode, at, reduced) * fade,
		"fading": is_fading(),
	}


## Advances the effect by `delta` seconds (also used by tests).
func step(delta: float) -> void:
	if mode == MODE_NONE:
		return
	if is_fading():
		_fade_left -= maxf(0.0, delta)
		if _fade_left <= 0.0:
			stop()
		else:
			queue_redraw()
		return
	_age += maxf(0.0, delta)
	if _age >= duration_of(mode):
		if mode == MODE_PERFECT:
			stop()
			return
		if reduced or mode == MODE_FINALE:
			# The finale holds its last picture; nothing moves any more.
			set_process(false)
	if not reduced:
		queue_redraw()


func _process(delta: float) -> void:
	step(delta)


func _draw() -> void:
	if mode == MODE_NONE or grid_size.x <= 0 or grid_size.y <= 0:
		return
	var at: float = progress()
	var fade: float = fade_factor()
	var fill: float = flood_alpha(mode, at, reduced, high_contrast) * fade
	var facets: float = facet_alpha(mode, at, reduced) * fade
	var width: float = 2.5 if high_contrast else maxf(1.0, cell_size * 0.025)
	for y: int in grid_size.y:
		for x: int in grid_size.x:
			var cell: Vector2i = Vector2i(x, y)
			var amount: float = cell_amount(cell, grid_size, at, reduced)
			if amount <= 0.0:
				continue
			var rect: Rect2 = Rect2(Vector2(cell) * cell_size, Vector2(cell_size, cell_size))
			if fill > 0.0:
				draw_rect(rect.grow(-1.0), Color(color.r, color.g, color.b, fill * amount), true)
			if facets > 0.0:
				_draw_cell_facets(rect, Color(color.r, color.g, color.b, facets * amount), width)


## Crystal facets in one cell: a diamond through the edge midpoints and a
## line from each corner to it.
func _draw_cell_facets(rect: Rect2, tint: Color, width: float) -> void:
	var inset: Rect2 = rect.grow(-cell_size * 0.12)
	var middle: Vector2 = inset.get_center()
	var diamond: PackedVector2Array = PackedVector2Array([
		Vector2(middle.x, inset.position.y), Vector2(inset.end.x, middle.y),
		Vector2(middle.x, inset.end.y), Vector2(inset.position.x, middle.y),
		Vector2(middle.x, inset.position.y),
	])
	draw_polyline(diamond, tint, width, true)
	var corners: Array[Vector2] = [inset.position, Vector2(inset.end.x, inset.position.y), inset.end, Vector2(inset.position.x, inset.end.y)]
	for corner: Vector2 in corners:
		draw_line(corner, corner.lerp(middle, 0.45), tint, width, true)


# ----------------------------------------------------------------------------
# Timing (pure)
# ----------------------------------------------------------------------------

## Seconds the wave of `kind` takes.
static func duration_of(kind: StringName) -> float:
	return FINALE_SECONDS if kind == MODE_FINALE else PERFECT_SECONDS


## 0-1: when the wave reaches `cell`, as a part of WAVE_SPREAD: 0 for the
## middle of the grid, 1 for the farthest corner.
static func cell_delay(cell: Vector2i, cells: Vector2i) -> float:
	var middle: Vector2 = (Vector2(cells) - Vector2.ONE) * 0.5
	var farthest: float = middle.length()
	if farthest <= 0.0:
		return 0.0
	return clampf((Vector2(cell) - middle).length() / farthest, 0.0, 1.0)


## 0-1: how lit `cell` is at wave progress `at`. 1 everywhere under reduced
## motion (no wave).
static func cell_amount(cell: Vector2i, cells: Vector2i, at: float, is_reduced: bool) -> float:
	if is_reduced:
		return 1.0
	var start: float = cell_delay(cell, cells) * WAVE_SPREAD
	return clampf((at - start) / WAVE_CELL_PART, 0.0, 1.0)


## Fill alpha (the flood of light) at progress `at`: none in high contrast or
## under reduced motion. Perfect: rises to FLOOD_PEAK by a quarter and fades
## out smoothly by the end (one swell, no flashing). Finale: rises to
## FINALE_FILL and holds.
static func flood_alpha(kind: StringName, at: float, is_reduced: bool, is_high_contrast: bool) -> float:
	if kind == MODE_NONE or is_reduced or is_high_contrast:
		return 0.0
	var x: float = clampf(at, 0.0, 1.0)
	if kind == MODE_FINALE:
		return FINALE_FILL * minf(1.0, x / 0.4)
	if x < 0.25:
		return FLOOD_PEAK * x / 0.25
	return FLOOD_PEAK * (1.0 - smoothstep(0.25, 1.0, x))


## Facet alpha at progress `at`. Reduced motion: a constant 0.85 (no
## change while shown). Perfect: full, fading over the last 40%. Finale:
## full and held.
static func facet_alpha(kind: StringName, at: float, is_reduced: bool) -> float:
	if kind == MODE_NONE:
		return 0.0
	if is_reduced:
		return 0.85
	if kind == MODE_FINALE:
		return 1.0
	return 1.0 - smoothstep(0.6, 1.0, clampf(at, 0.0, 1.0))

