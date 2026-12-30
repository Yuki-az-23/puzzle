extends Node2D
## Visual node for ONE particle during the cascade replay (the simulation's
## particle is src/particles/particle_data.gd; this only draws).
##
##     const Particle := preload("res://src/particles/particle.gd")
##
## A particle is identified by SHAPE first, colour second (spec 14.3 as
## amended by 15.33): Amplitude (red) = circle, Frequency (blue) = square,
## Resonance (green) = triangle, Decay (yellow) = diamond. Density is shown
## as size plus a number (a "1" too). There are two drawings, and
## LookLevel.bead_shown() picks:
##
## THE GLASS BEAD (Full, Light, reduced motion; spec 15.33). A few textured
## quads from the one atlas of BeadTextures, tinted by the vertex colour: no
## fill pattern, no outline, no core (the sheen is the bead's light), no
## shader. bead_quads() is the ONE description of it: a pure static function
## that appends quads to a Quads (plain packed arrays), each with a layer
## id, LAYER_LIGHT (additive light: the halo) or LAYER_BEAD. draw_bead()
## flushes one layer on any CanvasItem as one textured triangle array (one
## draw call). In draw order:
##   Drifting    BODY, SHEEN
##   Excited     droplet_count() droplets behind it (small BODY tiles on the
##               side it came from; they replace the old halo trail and are
##               not light), then BODY, SHEEN
##   Dense       RIM (a heavier line round it), BODY a little darker, SHEEN
##   Refined     BODY, SHEEN, FACETS (pale)
##   Fragmented  BODY and SHEEN each cut in four quarters that sit apart
## and in LAYER_LIGHT one halo quad when halo_alpha() says so, and the rings
## (below). How much of
## that a bead of a given size shows is bead_detail(radius):
##   DETAIL_FULL   12 px and more: the atlas's big tiles, everything
##   DETAIL_SMALL  9 to 12 px: the small tiles, everything
##   DETAIL_PLAIN  6 to 9 px: the same quads (the sheen reads as a lighter
##                 top); one ring at most
##   DETAIL_TINY   under 6 px: BODY and a thin rim only, whatever the state,
##                 no droplets and no rings
## Under reduced motion the bead is still (no pulse: static_labels) and the
## state letters are written, as before.
##
## THE RINGS (spec 15.33; the rules are the pure ParticleRings,
## src/ui/look/particle_rings.gd). A particle NODE that leads its stack
## sends out thin rings of its own shape: ring_quads() appends one RING tile
## per ring to LAYER_LIGHT (additive, drawn by the LightLayer with the
## halo). Up to 3 at Full, 1 at Light, none under reduced motion, in high
## contrast, in the wireframe or on an icon (draw_icon() never draws one).
## The node keeps the state and steps it in _process() (step_rings()): its
## ring time in turns, the seconds since it appeared (a new bead's rings
## start dark), the slots that are on, and how much it is under way (the
## rings of a moving or Excited bead fall behind it). Two values come from
## outside: `ring_lead` (the board: only the lead of a stack has rings) and
## `ring_crowd` (the spawner: particles on the board, settled once per
## cascade step). The count is ParticleRings.count_for() of those, the look
## level and the drawn radius (with the stack's scale); it takes effect only
## where a ring is dark (ParticleRings.settle()), so a ring is never cut and
## never pops in. Only a level with no rings at all (a settings change) cuts
## them at once, as it cuts the halo. rings_on(), ring_count() and
## ring_light() tell the tests what is lit.
## While the particle meets one of another type (ParticleSpawner THE
## MEETINGS) the layer sets `ring_lean`: the rings lean halfway (RING_LEAN)
## to the other's ring colour and back, with the meeting's light. No ring is
## added, and the body, the shape and the digit are never recoloured.
##
## THE HIGH CONTRAST DRAWING (the drawing every level had before 15.33):
## the flat shape with its fill pattern (circle solid, square diagonal
## hatch, triangle dots, diamond stripes), a thick outline (under
## FLAT_PLAIN_BELOW px a thinner one and no pattern, or a mark inside an
## Observer is all outline; no pattern under a number either,
## flat_pattern_shown(): the digit stands on plain colour), a Solus core
## (core_shown(): never under a label, never on an icon smaller than
## CORE_MIN_ICON px), a solid ring for Dense (dense_ring()), a solid ghost
## trail for Excited (solid_trail()), a pale outline with facets for
## Refined, shards for Fragmented (the plain mark under TINY_BELOW px,
## shards_shown()). It has no glow at all.
##
## The digit is the same in both: DIGIT_COLOR with a DIGIT_OUTLINE outline,
## which (not the body) is what guarantees it reads on every type
## (tests/unit/test_ui_style.gd). It is written at its real size, never under
## 12 px, whatever the stack's scale, and only on a bead that is big enough
## for it (carries_digit(); BeadNumbers): the numbers of smaller beads stand
## on a plate beside their line (ParticleSpawner NUMBERS). The state letters
## of reduced motion follow the same rule, and a string writes them once.
##
## DENSITY AND WEIGHT (spec 4: "density controls size, glow intensity";
## Dense: "larger, brighter glow, heavier movement"). Everything is driven by
## the particle data the replay applies (apply_snapshot()):
##   glow_alpha()   halo strength from density and state: none at density 1,
##                  growing to density 9; Dense adds to it.
##   halo_alpha()   the halo actually drawn: glow_alpha(), or none under
##                  reduced motion or in high contrast (style rule: no glow
##                  there). The halo is one quad of the atlas's HALO tile,
##                  tinted by the particle colour.
##   pulse_scale()  the body's breathing: Dense breathes slowly and deeply,
##                  heavier particles breathe slower; none under reduced
##                  motion (static_labels).
##   travel_ease()  the slide curve the board's replay uses: Dense particles
##                  start slow and catch up late (heavier), others smoothstep.
##
## THE LOOK VALUES (spec 15.33 "what operators show"; particles plan T8a).
## While an operator changes a particle, the replay's driver (ReplayLooks,
## src/particles/replay_looks.gd) sets five values through set_look(); all
## are neutral by default (clear_look()), only DRAWING reads them, and no
## rule, text or score ever does (describe(), `density`, `state` and
## `position` stay the simulation's):
##   look_scale     the bead's size x this (a merged bead grows from the size
##                  of its largest input)
##   shown_density  the digit written instead of the real one while it
##                  counts; -1 = the real one (digit_label())
##   immerse        0..1 "in the glass" of an operator: the bead is scaled
##                  to fit inside the pill (glass_scale(): never wider than
##                  GLASS_FIT_CELL x 2 of the cell), drawn at GLASS_ALPHA and
##                  leaning GLASS_TINT towards `immerse_color` (the operator
##                  colour). The digit and the pill's sign take turns: the
##                  digit fades out as the bead goes in (glass_digit_alpha():
##                  gone at GLASS_DIGIT_GONE), and only from there on the
##                  spawner draws the sign over the bead (glass_sign_alpha()),
##                  so the two are never written on each other.
##   mark           0..1 how much of the state's mark shows (the Dense rim
##                  and darker body, the facets, the droplets, how far the
##                  Fragmented quarters sit apart); 1 = all of it
##   nudge          a drawing offset in layer pixels (peel, fan)
## The high contrast drawing takes size, digit and place only: no alpha, no
## tint, no easing mark; its digit goes at once where the sign comes. The
## wireframe takes none. The halo and the rings
## follow the nudge and are otherwise left alone (a light is never cut).
##
## The Particle node builds its quads once a frame (_draw()), draws the bead
## layer itself and the light layer on a child LightLayer with the additive
## material, behind the body. `show_droplets` (true) lets a stack give the
## droplets to one of its beads only, and `show_digit` (true) lets a string
## of beads write one number (digit_label(); ParticleSpawner.line_up() sets
## both, with `ring_lead`, from StackLine). The debug wireframe is an outline
## and letters, with no bead and no light, and always writes the density.
##
## The static draw_icon() draws the same picture on any CanvasItem (the wave
## preview, the Observers, the Emitters, captions): the bead through
## bead_quads() / draw_bead(), with the halo on that canvas's own blending,
## or the high contrast drawing. Call it from that item's _draw(), and not
## under a draw_set_transform(): the bead's triangles ignore it.

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const LightTextures := preload("res://src/ui/light_textures.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const BeadTextures := preload("res://src/ui/look/bead_textures.gd")
const ParticleRings := preload("res://src/ui/look/particle_rings.gd")
const BeadNumbers := preload("res://src/particles/bead_numbers.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

## Layer ids of a bead's quads: additive light (the halo), and the bead.
const LAYER_LIGHT: int = 0
const LAYER_BEAD: int = 1

## bead_detail(): how much of the bead a radius shows (see the header).
const DETAIL_TINY: int = 0
const DETAIL_PLAIN: int = 1
const DETAIL_SMALL: int = 2
const DETAIL_FULL: int = 3
## Radii (px) where the detail changes. SMALL_TILE_BELOW is the atlas's own
## threshold (BeadTextures.SMALL_BELOW; a test compares them).
const SMALL_TILE_BELOW: float = 12.0
const PLAIN_BELOW: float = 9.0
const TINY_BELOW: float = 6.0
## The high contrast drawing under this radius (px) is the plain shape in its
## colour with a thinner outline (flat_outline_width(), flat_pattern_shown()).
const FLAT_PLAIN_BELOW: float = 8.0
## High contrast: the least share of a mark's area that shows its type's
## colour when it is drawn in shards (the core on them taken off).
const SHARD_COLOUR_LEAST: float = 0.4

## The digit and its outline (also the state letters).
const DIGIT_COLOR: Color = Color(1.0, 1.0, 1.0)
const DIGIT_OUTLINE: Color = Color(0.0, 0.0, 0.0)

## How much the bead's parts lighten or darken the particle colour.
const BODY_LIGHTEN: float = 0.12
const DENSE_DARKEN: float = 0.2
const RIM_LIGHTEN: float = 0.25
## Tint of the Refined facets.
const FACETS_TINT: Color = Color(0.88, 0.97, 1.0)
## Alpha of the thin rim of a bead under TINY_BELOW px.
const TINY_RIM_ALPHA: float = 0.55
## Droplets behind an Excited bead: [distance back, radius] in bead radii,
## and each one's alpha. The nearest first.
const DROPLETS: int = 2
const DROPLET_SHAPES: Array[Vector2] = [Vector2(1.55, 0.42), Vector2(2.25, 0.26)]
const DROPLET_ALPHAS: Array[float] = [0.8, 0.5]
## Fragmented: each quarter is pushed this far out (bead radii) and shrunk.
const QUARTER_PUSH: float = 0.2
const QUARTER_SCALE: float = 0.84

## In the glass (immerse 1): the bead's alpha, how far its body leans to the
## operator colour, and its size: at most GLASS_FIT_MAX of its own, and a
## radius of at most GLASS_FIT_CELL of the cell (the pill is
## OperatorView.PILL_WIDTH = 0.54 cell wide; a test compares them).
const GLASS_ALPHA: float = 0.55
const GLASS_TINT: float = 0.35
const GLASS_FIT_MAX: float = 0.88
const GLASS_FIT_CELL: float = 0.24
## The digit of a bead going into the glass fades between these immerse
## values (glass_digit_alpha()); the pill's sign comes from the second on
## (glass_sign_alpha()).
const GLASS_DIGIT_FROM: float = 0.05
const GLASS_DIGIT_GONE: float = 0.4

## A ring fainter than this (alpha) is not drawn.
const RING_MIN_ALPHA: float = 0.004
## Seconds over which a bead's rings start to fall behind when it sets off,
## and come back round it when it stops (a movement, not a light).
const RING_LAG_EASE: float = 0.25
## How far a ring leans to the colour of a particle this one meets, at the
## meeting's peak (`ring_lean`).
const RING_LEAN: float = 0.5

## Share of the shape radius that the light core takes (at least CORE_MIN px).
const CORE_SHARE: float = 0.22
const CORE_MIN: float = 1.5
## Icons smaller than this radius (px) draw no core (it would cover the pattern).
const CORE_MIN_ICON: float = 6.0
## Width of the core's rim in the board background.
const CORE_RIM: float = 1.0


## Quads of beads as plain packed arrays: per quad four points, four UVs
## (into BeadTextures.texture()), one colour (written on each corner) and a
## layer id. bead_quads() appends; draw_bead() flushes one layer.
class Quads extends RefCounted:
	var points: PackedVector2Array = PackedVector2Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	var layers: PackedInt32Array = PackedInt32Array()

	func clear() -> void:
		points.clear()
		uvs.clear()
		colors.clear()
		layers.clear()

	func count() -> int:
		return layers.size()

	func count_in(layer: int) -> int:
		return layers.count(layer)

	## A quad with its corners given: top left, top right, bottom right,
	## bottom left, showing the UV rect `uv`.
	func add(layer: int, a: Vector2, b: Vector2, c: Vector2, d: Vector2, uv: Rect2, color: Color) -> void:
		points.append(a)
		points.append(b)
		points.append(c)
		points.append(d)
		uvs.append(uv.position)
		uvs.append(Vector2(uv.end.x, uv.position.y))
		uvs.append(uv.end)
		uvs.append(Vector2(uv.position.x, uv.end.y))
		colors.append(color)
		colors.append(color)
		colors.append(color)
		colors.append(color)
		layers.append(layer)

	## A band from `from` to `to`, `half_width` to each side, with `uv` laid
	## across it (its top on one edge, its bottom on the other, the same all
	## along) and the colour going from `color_from` to `color_to`.
	func add_span(layer: int, from: Vector2, to: Vector2, half_width: float, uv: Rect2, color_from: Color, color_to: Color) -> void:
		var side: Vector2 = (to - from).orthogonal().normalized() * half_width
		points.append(from - side)
		points.append(to - side)
		points.append(to + side)
		points.append(from + side)
		uvs.append(uv.position)
		uvs.append(Vector2(uv.end.x, uv.position.y))
		uvs.append(uv.end)
		uvs.append(Vector2(uv.position.x, uv.end.y))
		colors.append(color_from)
		colors.append(color_to)
		colors.append(color_to)
		colors.append(color_from)
		layers.append(layer)

	## A square quad of half side `half` around `center`.
	func add_square(layer: int, center: Vector2, half: float, uv: Rect2, color: Color) -> void:
		add(layer, center + Vector2(-half, -half), center + Vector2(half, -half),
			center + Vector2(half, half), center + Vector2(-half, half), uv, color)


## The additive light layer of one particle: draws its halo and rings behind the body
## (show_behind_parent), with the shared additive material.
class LightLayer extends Node2D:
	var particle: Node2D = null

	func _draw() -> void:
		if particle != null:
			particle.call(&"_draw_light", self)


var _light: LightLayer = null
# The quads of this frame (_draw() fills them, the light layer reads them).
var _quads: Quads = Quads.new()

## Particle id inside the turn (TurnResult event "id").
var particle_id: int = 0
## GameTypes.ParticleType.
var type: int = GameTypes.ParticleType.RED
## 1-9.
var density: int = 1
## GameTypes.ParticleState.
var state: int = GameTypes.ParticleState.DRIFTING
## Travel direction (unit Vector2i).
var dir: Vector2i = GameTypes.DIR_RIGHT
## Grid cell the particle is on (or moving to).
var cell: Vector2i = Vector2i.ZERO
## Pixel size of one grid cell.
var cell_size: float = 64.0
## Debug wireframe mode: outline and a text label only.
var wireframe: bool = false
## Reduced motion: no pulsing, and the state abbreviation is written under
## the particle (spec 14.5).
var static_labels: bool = false
## Slide endpoints in layer pixels, owned by the board's replay.
var move_from: Vector2 = Vector2.ZERO
var move_to: Vector2 = Vector2.ZERO
## Offset inside the cell when several particles share it.
var stack_offset: Vector2 = Vector2.ZERO
## False: an Excited bead draws no droplets (a stack shows them on one bead).
var show_droplets: bool = true
## False: the density is not written on the bead (a string of equal beads
## shows one number, StackLine DIGITS). The wireframe writes it anyway, and
## describe() always tells it.
var show_digit: bool = true
## Which side of its line the plate with its number stands on (0 or 1;
## BeadNumbers WHICH SIDE; ParticleSpawner sets it once per landing).
var number_side: int = 0
## Rings: only the lead of a stack has them (the board sets this where it
## places a stack; a particle alone is its own lead).
var ring_lead: bool = true
## Rings: particles on the board, which lowers the count on a crowded board
## (ParticleSpawner.settle_rings(), once per cascade step).
var ring_crowd: int = 1
## A MEETING (spec 15.33; ParticleSpawner THE MEETINGS): the colour of the
## particle this one meets, its alpha the meeting's light 0..1. The rings
## lean RING_LEAN x that alpha towards it; alpha 0: no meeting. The layer
## sets it each frame; the body, shape and digit never take it.
var ring_lean: Color = Color(0.0, 0.0, 0.0, 0.0)
## The look values (THE LOOK VALUES in the header). Set them with set_look().
var look_scale: float = 1.0
var shown_density: int = -1
var immerse: float = 0.0
var immerse_color: Color = Color.WHITE
var mark: float = 1.0
var nudge: Vector2 = Vector2.ZERO

var _phase: float = 0.0
# Rings (step_rings()): the ring time in turns, seconds since the bead
# appeared, the slots that are on (empty until the first step), and 0..1 how
# much the bead is under way.
var _ring_turn: float = 0.0
var _ring_age: float = 0.0
var _ring_on: Array[bool] = []
var _ring_moving: float = 0.0


func _ready() -> void:
	_light = LightLayer.new()
	_light.name = "Light"
	_light.particle = self
	_light.show_behind_parent = true
	_light.material = LightTextures.additive_material()
	add_child(_light)
	_phase = float(particle_id) * 0.7
	set_process(not static_labels)


func _process(delta: float) -> void:
	_phase += delta
	step_rings(delta)
	queue_redraw()


## Copies type, density, state and dir from a TurnResult "spawn" event or an
## "operate" output snapshot.
func apply_snapshot(snapshot: Dictionary) -> void:
	var snapshot_type: int = snapshot.get("type", type)
	var snapshot_density: int = snapshot.get("density", density)
	var snapshot_state: int = snapshot.get("state", state)
	var snapshot_dir: Vector2i = snapshot.get("dir", dir)
	type = snapshot_type
	density = snapshot_density
	state = snapshot_state
	dir = snapshot_dir
	queue_redraw()


## Turns pulsing off / on (reduced motion) and shows the state abbreviation.
func set_static_labels(enabled: bool) -> void:
	static_labels = enabled
	set_process(not enabled)
	queue_redraw()


## Body radius in pixels.
func radius() -> float:
	return radius_for(density, cell_size)


## True when the bead is drawn big enough to carry its own number
## (BeadNumbers.fits()); a smaller one's stands on a plate beside its line.
## The debug wireframe always writes its letters.
func carries_digit() -> bool:
	return wireframe or BeadNumbers.fits(drawn_radius())


## The density as drawn on the particle: "" while a stack hides the digit;
## `shown_density` while an operator's count is under way (never in the
## wireframe, which always writes the real one).
func digit_label() -> String:
	if wireframe:
		return str(density)
	if not show_digit:
		return ""
	return str(shown_density if shown_density >= 0 else density)


## Sets the look values (THE LOOK VALUES in the header) and redraws.
func set_look(p_scale: float, p_shown_density: int, p_immerse: float, p_immerse_color: Color, p_mark: float, p_nudge: Vector2) -> void:
	look_scale = maxf(0.05, p_scale)
	shown_density = p_shown_density
	immerse = clampf(p_immerse, 0.0, 1.0)
	immerse_color = p_immerse_color
	mark = clampf(p_mark, 0.0, 1.0)
	nudge = p_nudge
	queue_redraw()


## Puts every look value back to neutral.
func clear_look() -> void:
	if look_is_neutral():
		return
	set_look(1.0, -1, 0.0, Color.WHITE, 1.0, Vector2.ZERO)


## True when no look value changes the drawing.
func look_is_neutral() -> bool:
	return is_equal_approx(look_scale, 1.0) and shown_density < 0 and immerse <= 0.0 and mark >= 1.0 and nudge == Vector2.ZERO


## The alpha of a bead's digit (and state letters) `p_immerse` 0..1 in the
## glass: the bead's own alpha, fading out between GLASS_DIGIT_FROM and
## GLASS_DIGIT_GONE, so in the glass only the pill's sign is read.
static func glass_digit_alpha(p_immerse: float) -> float:
	var inside: float = clampf(p_immerse, 0.0, 1.0)
	return lerpf(1.0, GLASS_ALPHA, inside) * (1.0 - smoothstep(GLASS_DIGIT_FROM, GLASS_DIGIT_GONE, inside))


## The alpha of the pill's sign over a bead `p_immerse` 0..1 in the glass: 0
## until the bead's digit has gone (GLASS_DIGIT_GONE), then rising to 1.
static func glass_sign_alpha(p_immerse: float) -> float:
	return smoothstep(GLASS_DIGIT_GONE, 1.0, clampf(p_immerse, 0.0, 1.0))


## The scale that brings a bead of `radius_px` (as drawn: with the stack's
## scale and its look_scale) into the glass of a pill on a cell of `cell_px`
## at `p_immerse` 0..1: 1 outside, and inside at most GLASS_FIT_MAX and never
## a radius above GLASS_FIT_CELL of the cell.
static func glass_scale(radius_px: float, cell_px: float, p_immerse: float) -> float:
	var fit: float = minf(GLASS_FIT_MAX, GLASS_FIT_CELL * cell_px / maxf(radius_px, 0.001))
	return lerpf(1.0, fit, clampf(p_immerse, 0.0, 1.0))


## "Amplitude circle particle worth 5, drifting".
func describe() -> String:
	return GameTypes.describe_particle(type, density, state)


# ----------------------------------------------------------------------------
# Rings (the state; the rules are ParticleRings)
# ----------------------------------------------------------------------------

## The radius the bead is drawn at: radius() with the stack's scale.
func drawn_radius() -> float:
	return radius() * absf(scale.x)


## Rings this particle should have now (ParticleRings.count_for()); 0 in
## the wireframe.
func rings_wanted() -> int:
	if wireframe:
		return 0
	return ParticleRings.count_for(LookLevel.of_settings(ThemePalette.settings()), ring_crowd, drawn_radius(), ring_lead)


## One frame of the rings (called by _process(); tests call it directly).
## The first call is the bead's birth: its slots start with its count.
func step_rings(delta: float) -> void:
	var seconds: float = maxf(delta, 0.0)
	var wanted: int = rings_wanted()
	if _ring_on.is_empty():
		_ring_on = ParticleRings.born(wanted)
	var before: float = _ring_turn
	_ring_turn += seconds / ParticleRings.period(state)
	_ring_age += seconds
	_ring_on = ParticleRings.settle(_ring_on, wanted, before, _ring_turn, particle_id)
	var under_way: bool = state == GameTypes.ParticleState.EXCITED or position.distance_squared_to(move_to) > 0.25
	_ring_moving = move_toward(_ring_moving, 1.0 if under_way else 0.0, seconds / RING_LAG_EASE)


## Slots that are on (lit or about to be; a slot goes on and off only where
## its ring is dark).
func rings_on() -> int:
	return _ring_on.count(true)


## Seconds since the bead appeared, as the rings count them.
func ring_age() -> float:
	return _ring_age


## Rings drawn now: the quads ring_quads() appends for this particle (none
## in the wireframe or at a level without a bead).
func ring_count() -> int:
	if wireframe or _ring_on.is_empty():
		return 0
	var most: int = LookLevel.rings_per_particle(LookLevel.of_settings(ThemePalette.settings()))
	var count: int = 0
	for slot: int in mini(most, _ring_on.size()):
		if _ring_on[slot] and ParticleRings.alpha(ParticleRings.phase(_ring_turn, slot, particle_id), _ring_age) > RING_MIN_ALPHA:
			count += 1
	return count


## The alpha of the strongest ring drawn now (0 when there is none).
func ring_light() -> float:
	if wireframe or _ring_on.is_empty():
		return 0.0
	var most: int = LookLevel.rings_per_particle(LookLevel.of_settings(ThemePalette.settings()))
	var light: float = 0.0
	for slot: int in mini(most, _ring_on.size()):
		if _ring_on[slot]:
			light = maxf(light, ParticleRings.alpha(ParticleRings.phase(_ring_turn, slot, particle_id), _ring_age))
	return light


## Called by the LightLayer: the light quads _draw() made this frame.
func _draw_light(canvas: CanvasItem) -> void:
	draw_bead(canvas, _quads, LAYER_LIGHT)


## The bead's radii now (pixels): x = as drawn (radius() with the pulse,
## look_scale and glass_scale()), y = the same without the pulse. The
## detail and the atlas tile are chosen from y, so a bead near a threshold
## does not switch drawings with every breath.
func bead_radii() -> Vector2:
	var body: float = radius()
	var steady: float = body
	if not static_labels and not wireframe:
		body *= pulse_scale(state, density, _phase)
	if not wireframe:
		var stack: float = maxf(absf(scale.x), 0.001)
		body *= look_scale
		body *= glass_scale(body * stack, cell_size, immerse)
		steady *= look_scale
		steady *= glass_scale(steady * stack, cell_size, immerse)
	return Vector2(body, steady)


## The small state letter under the digit (reduced motion, where the state's
## movement is not shown): "" for Drifting, which is the plain state and has
## no tag, the state's letter for Excited, Refined and Fragmented; "" too
## where the digit is not written either (a string's beads behind its lead, a
## bead too small for a readable letter). The wireframe and the debug
## commands keep GameTypes.state_abbreviation().
func sub_label_text() -> String:
	if not static_labels or state == GameTypes.ParticleState.DRIFTING or not show_digit or not carries_digit():
		return ""
	return GameTypes.state_abbreviation(state)


func _draw() -> void:
	var radii: Vector2 = bead_radii()
	var body: float = radii.x
	var steady: float = radii.y
	var sub_label: String = sub_label_text()
	# The look values: size and place in both drawings, never in the wireframe.
	var center: Vector2 = Vector2.ZERO
	if not wireframe:
		center = nudge / maxf(absf(scale.x), 0.001)
	_quads.clear()
	var look: StringName = LookLevel.of_settings(ThemePalette.settings())
	var digit: String = digit_label() if carries_digit() else ""
	# The labels are written at their real size: the stack's scale is undone.
	var stack: float = maxf(absf(scale.x), 0.001)
	if wireframe or not LookLevel.bead_shown(look) or body < 2.0:
		if not wireframe and glass_sign_alpha(immerse) > 0.0:
			digit = ""
		draw_icon(self, center, body, type, state, digit, 1.0, wireframe, Vector2(dir), sub_label, density, false, stack)
	else:
		var alpha: float = lerpf(1.0, GLASS_ALPHA, immerse)
		bead_quads(_quads, center, body, type, state, alpha, Vector2(dir), bead_detail(steady), look, density, show_droplets,
			mark, Color(immerse_color.r, immerse_color.g, immerse_color.b, GLASS_TINT * immerse), steady)
		# The rings keep the bead's own radius: they do not breathe with it.
		ring_quads(_quads, center, radius(), type, state, 1.0, Vector2(dir), look,
			_ring_on, _ring_turn, particle_id, _ring_age, cell_size, _ring_moving, ring_lean)
		draw_bead(self, _quads, LAYER_BEAD)
		draw_labels(self, center, body, digit, sub_label, glass_digit_alpha(immerse), stack)
	if _light != null:
		_light.queue_redraw()


# ----------------------------------------------------------------------------
# Density and weight (pure)
# ----------------------------------------------------------------------------

## Halo alpha for a particle of `p_density` in `p_state`: 0 at density 1,
## rising with density (at most DENSITY_GLOW_MAX at density 9); Dense adds
## DENSE_GLOW_BASE and glows 1.4x as strongly.
static func glow_alpha(p_density: int, p_state: int) -> float:
	var weight: float = float(clampi(p_density, 1, GameTypes.MAX_DENSITY) - 1) / float(GameTypes.MAX_DENSITY - 1)
	var alpha: float = DENSITY_GLOW_MAX * weight
	if p_state == GameTypes.ParticleState.DENSE:
		alpha = DENSE_GLOW_BASE + alpha * 1.4
	return alpha


## The halo actually drawn (draw_icon()): glow_alpha(), with `p_density` 0
## (icons) counting as density 5 for a Dense particle and as no halo
## otherwise; 0 under reduced motion and in high contrast (no glow there).
static func halo_alpha(p_density: int, p_state: int, is_reduced: bool, is_high_contrast: bool) -> float:
	if is_reduced or is_high_contrast:
		return 0.0
	if p_state == GameTypes.ParticleState.DENSE:
		return glow_alpha(p_density if p_density > 0 else 5, p_state)
	if p_density > 0:
		return glow_alpha(p_density, p_state)
	return 0.0


## True when a Dense particle shows its ring instead of the halo: whenever
## halo_alpha() is 0 for it (reduced motion, high contrast).
static func dense_ring(p_state: int, is_reduced: bool, is_high_contrast: bool) -> bool:
	return p_state == GameTypes.ParticleState.DENSE and (is_reduced or is_high_contrast)


## Body scale at animation time `phase`: Excited jitters fast, Refined holds
## still, Dense breathes slowly and deeply, the rest pulse gently, a little
## slower the denser they are.
static func pulse_scale(p_state: int, p_density: int, phase: float) -> float:
	match p_state:
		GameTypes.ParticleState.EXCITED:
			return 1.0 + 0.08 * sin(phase * 14.0)
		GameTypes.ParticleState.REFINED:
			return 1.0
		GameTypes.ParticleState.DENSE:
			return 1.0 + 0.055 * sin(phase * 1.7)
	var speed: float = 3.4 - 0.15 * float(clampi(p_density, 1, GameTypes.MAX_DENSITY))
	return 1.0 + 0.035 * sin(phase * speed)


## The slide curve of one replay step: `t` (0-1 of the slide) to the part of
## the way covered. Every state starts at 0 and ends at 1; a Dense particle
## lags behind (it starts slow and catches up late), more so the denser it
## is. Others use smoothstep.
static func travel_ease(t: float, p_state: int, p_density: int) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	if p_state == GameTypes.ParticleState.DENSE:
		var heaviness: float = 0.6 + 0.08 * float(clampi(p_density, 1, GameTypes.MAX_DENSITY))
		x = pow(x, 1.0 + heaviness)
	return x * x * (3.0 - 2.0 * x)


# ----------------------------------------------------------------------------
# Static drawing
# ----------------------------------------------------------------------------

## Halo alpha at density 9 (Drifting, Excited, Refined, Fragmented).
const DENSITY_GLOW_MAX: float = 0.26
## Extra halo alpha of the Dense state.
const DENSE_GLOW_BASE: float = 0.14


## Radius of the light core for a shape of `shape_radius`.
static func core_radius(shape_radius: float) -> float:
	return maxf(CORE_MIN, shape_radius * CORE_SHARE)


## True when the light core is drawn: never on a bead (`is_bead`; only the
## high contrast drawing has a core), and there only when the icon is big
## enough that the core leaves its pattern readable and no density label
## sits on the centre.
static func core_shown(icon_radius: float, has_label: bool, is_bead: bool = false) -> bool:
	return not is_bead and icon_radius >= CORE_MIN_ICON and not has_label


## True when an Excited particle shows the solid ghost trail: in high
## contrast (where there is no bead and so no droplets) without reduced
## motion, so the state still reads. Under reduced motion the "EX" label is
## the cue.
static func solid_trail(p_state: int, is_reduced: bool, is_high_contrast: bool) -> bool:
	return p_state == GameTypes.ParticleState.EXCITED and is_high_contrast and not is_reduced


# ----------------------------------------------------------------------------
# The glass bead (pure but for the particle colour)
# ----------------------------------------------------------------------------

## How much of the bead a drawn radius (px) shows: DETAIL_FULL from 12 px,
## DETAIL_SMALL from 9, DETAIL_PLAIN from 6, DETAIL_TINY below.
static func bead_detail(radius_px: float) -> int:
	if radius_px >= SMALL_TILE_BELOW:
		return DETAIL_FULL
	if radius_px >= PLAIN_BELOW:
		return DETAIL_SMALL
	if radius_px >= TINY_BELOW:
		return DETAIL_PLAIN
	return DETAIL_TINY


## Droplets behind a bead: DROPLETS for an Excited one that has a direction,
## is at least TINY_BELOW px and whose caller wants them (`wanted`: a stack
## shows them on one bead only); else 0.
static func droplet_count(p_state: int, trail_dir: Vector2, detail: int, wanted: bool = true) -> int:
	if p_state != GameTypes.ParticleState.EXCITED or not wanted:
		return 0
	if detail <= DETAIL_TINY or trail_dir == Vector2.ZERO:
		return 0
	return DROPLETS


## The vertex colour of the BODY tile for a particle colour: lightened (the
## tile's ramp darkens it again towards the bottom); Dense a little darker,
## by `p_mark` 0..1 of the whole (the look value `mark`).
static func body_tint(color: Color, p_state: int, p_mark: float = 1.0) -> Color:
	var tint: Color = color.lightened(BODY_LIGHTEN)
	if p_state == GameTypes.ParticleState.DENSE:
		tint = tint.darkened(DENSE_DARKEN * clampf(p_mark, 0.0, 1.0))
	return tint


## Appends the quads of one bead to `out` (see the header's table). Nothing
## at a level that draws no bead (LookLevel.bead_shown()) or under 2 px.
##   radius     the body radius in pixels (radius_for(), with any pulse)
##   alpha      overall opacity
##   trail_dir  travel direction: the droplets sit behind it
##   detail     bead_detail(radius)
##   look       the effective look level (LookLevel.of_settings())
##   p_density  > 0: a halo whose strength follows the density; 0 (icons):
##              only Dense glows, as at density 5 (halo_alpha())
##   droplets   false: no droplets (droplet_count()'s `wanted`)
##   p_mark     0..1 how much of the state's mark shows (the look value
##              `mark`): the Dense rim and darkening, the facets and the
##              droplets by alpha, the Fragmented quarters by how far they
##              sit apart (at 0 they join into the whole bead)
##   glass      the body leans to this colour by its alpha (the look value
##              `immerse`: the operator colour); the halo keeps its own
##   tile_px    the radius the atlas tiles are chosen for (> 0; else
##              radius_px): the bead's size without its pulse, so the tile
##              stays the same through a breath (Particle.bead_radii())
static func bead_quads(
		out: Quads, center: Vector2, radius_px: float, p_type: int, p_state: int, alpha: float,
		trail_dir: Vector2, detail: int, look: StringName, p_density: int = 0, droplets: bool = true,
		p_mark: float = 1.0, glass: Color = Color(0.0, 0.0, 0.0, 0.0), tile_px: float = -1.0) -> void:
	if radius_px < 2.0 or not LookLevel.bead_shown(look):
		return
	var pick: float = tile_px if tile_px > 0.0 else radius_px
	var shape: StringName = GameTypes.particle_shape(p_type)
	var color: Color = ThemePalette.particle_color(p_type)
	var shows: float = clampf(p_mark, 0.0, 1.0)

	# Light: one halo.
	var halo: float = halo_alpha(p_density, p_state, not LookLevel.halos_shown(look), false)
	if halo > 0.01:
		var reach: float = 1.5 if p_state == GameTypes.ParticleState.DENSE else 1.4
		out.add_square(LAYER_LIGHT, center, radius_px * reach, BeadTextures.halo_uv(), Color(color.r, color.g, color.b, halo * alpha))

	if glass.a > 0.0:
		color = color.lerp(Color(glass.r, glass.g, glass.b, color.a), clampf(glass.a, 0.0, 1.0))
	var body: Color = body_tint(color, p_state, shows)
	body.a = alpha
	var white: Color = Color(1.0, 1.0, 1.0, alpha)
	var body_uv: Rect2 = BeadTextures.tile(shape, BeadTextures.Part.BODY, pick)
	var half: float = radius_px * BeadTextures.half_side(BeadTextures.Part.BODY)

	if detail <= DETAIL_TINY:
		out.add_square(LAYER_BEAD, center, half, body_uv, body)
		out.add_square(LAYER_BEAD, center, half, BeadTextures.tile(shape, BeadTextures.Part.RING, pick),
			Color(1.0, 1.0, 1.0, TINY_RIM_ALPHA * alpha))
		return

	var count: int = droplet_count(p_state, trail_dir, detail, droplets)
	if count > 0 and shows > 0.0:
		var back: Vector2 = -trail_dir.normalized()
		for i: int in range(count - 1, -1, -1):
			var drop: float = radius_px * DROPLET_SHAPES[i].y
			out.add_square(LAYER_BEAD, center + back * radius_px * DROPLET_SHAPES[i].x,
				drop * BeadTextures.half_side(BeadTextures.Part.BODY),
				BeadTextures.tile(shape, BeadTextures.Part.BODY, pick * DROPLET_SHAPES[i].y), Color(body.r, body.g, body.b, DROPLET_ALPHAS[i] * alpha * shows))

	var sheen_uv: Rect2 = BeadTextures.tile(shape, BeadTextures.Part.SHEEN, pick)
	match p_state:
		GameTypes.ParticleState.FRAGMENTED:
			_add_quarters(out, center, radius_px, half, body_uv, body, shows)
			_add_quarters(out, center, radius_px, half, sheen_uv, white, shows)
			return
		GameTypes.ParticleState.DENSE:
			var rim: Color = color.lightened(RIM_LIGHTEN)
			rim.a = alpha * shows
			out.add_square(LAYER_BEAD, center, half * BeadTextures.RIM_SCALE,
				BeadTextures.tile(shape, BeadTextures.Part.RIM, pick * BeadTextures.RIM_SCALE), rim)
	out.add_square(LAYER_BEAD, center, half, body_uv, body)
	out.add_square(LAYER_BEAD, center, half, sheen_uv, white)
	if p_state == GameTypes.ParticleState.REFINED:
		out.add_square(LAYER_BEAD, center, radius_px * BeadTextures.half_side(BeadTextures.Part.FACETS),
			BeadTextures.tile(shape, BeadTextures.Part.FACETS, pick), Color(FACETS_TINT, alpha * shows))


# One tile as four quarter quads (cut at its centre lines), each shrunk to
# QUARTER_SCALE about its own middle and pushed QUARTER_PUSH radii outwards,
# both by `apart` 0..1 of the whole (at 0 the four make the whole tile).
static func _add_quarters(out: Quads, center: Vector2, radius_px: float, half: float, uv: Rect2, color: Color, apart: float = 1.0) -> void:
	var shrink: float = lerpf(1.0, QUARTER_SCALE, apart)
	var uv_half: Vector2 = uv.size * 0.5
	for index: int in 4:
		var sign_x: float = -1.0 if index % 2 == 0 else 1.0
		var sign_y: float = -1.0 if index < 2 else 1.0
		var side: Vector2 = Vector2(sign_x, sign_y)
		var corner: Vector2 = Vector2(minf(sign_x, 0.0), minf(sign_y, 0.0)) * half  # the quarter's top left
		var middle: Vector2 = side * radius_px * 0.5
		var top_left: Vector2 = middle + (corner - middle) * shrink + side.normalized() * radius_px * QUARTER_PUSH * apart
		var extent: float = half * shrink
		var quarter_uv: Rect2 = Rect2(
			uv.position + Vector2(0.0 if sign_x < 0.0 else uv_half.x, 0.0 if sign_y < 0.0 else uv_half.y), uv_half)
		var a: Vector2 = center + top_left
		out.add(LAYER_BEAD, a, a + Vector2(extent, 0.0), a + Vector2(extent, extent), a + Vector2(0.0, extent), quarter_uv, color)


## Appends the rings of one particle to `out` (LAYER_LIGHT, one RING tile
## each; see THE RINGS in the header). Nothing at a level without rings.
##   radius_px  the body radius in pixels, without the pulse
##   trail_dir  travel direction: the rings fall behind it
##   on         the slots that are on (ParticleRings.SLOTS; fewer is fine)
##   turn, id   the ring time in turns and the particle id (the phase)
##   age        seconds since the bead appeared (a new bead's rings are dark)
##   cell_px    the cell size the ring's growth is held to
##   moving     0..1 how much the bead is under way (ParticleRings.lag())
##   lean       the colour of a particle this one meets, alpha 0..1 = the
##              meeting's light: the rings lean RING_LEAN x alpha towards its
##              ring colour (no new ring, the alpha stays the ring's own)
static func ring_quads(
		out: Quads, center: Vector2, radius_px: float, p_type: int, p_state: int, alpha: float,
		trail_dir: Vector2, look: StringName, on: Array[bool], turn: float, id: int, age: float,
		cell_px: float, moving: float = 0.0, lean: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	var most: int = mini(LookLevel.rings_per_particle(look), on.size())
	if most <= 0 or radius_px < 2.0:
		return
	var shape: StringName = GameTypes.particle_shape(p_type)
	var color: Color = ParticleRings.tint(ThemePalette.particle_color(p_type), p_state)
	if lean.a > 0.0:
		var other: Color = ParticleRings.tint(Color(lean.r, lean.g, lean.b), GameTypes.ParticleState.DRIFTING)
		color = color.lerp(other, RING_LEAN * clampf(lean.a, 0.0, 1.0))
	var back: Vector2 = -trail_dir.normalized() if trail_dir != Vector2.ZERO else Vector2.ZERO
	var half_side: float = BeadTextures.half_side(BeadTextures.Part.RING)
	for slot: int in most:
		if not on[slot]:
			continue
		var p: float = ParticleRings.phase(turn, slot, id)
		var ring_alpha: float = ParticleRings.alpha(p, age)
		if ring_alpha <= RING_MIN_ALPHA:
			continue
		var ring_radius: float = radius_px * ParticleRings.scale(p, p_state, radius_px, cell_px)
		out.add_square(LAYER_LIGHT, center + back * ParticleRings.lag(p, p_state, radius_px, moving),
			ring_radius * half_side, BeadTextures.tile(shape, BeadTextures.Part.RING, ring_radius),
			Color(color.r, color.g, color.b, ring_alpha * alpha))


## Draws the quads of `layer` in `out` on `canvas` (call it from that item's
## _draw()) as one textured triangle array: one draw call.
static func draw_bead(canvas: CanvasItem, out: Quads, layer: int) -> void:
	var indices: PackedInt32Array = PackedInt32Array()
	for quad: int in out.layers.size():
		if out.layers[quad] != layer:
			continue
		var first: int = quad * 4
		indices.append(first)
		indices.append(first + 1)
		indices.append(first + 2)
		indices.append(first)
		indices.append(first + 2)
		indices.append(first + 3)
	if indices.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(
		canvas.get_canvas_item(), indices, out.points, out.colors, out.uvs,
		PackedInt32Array(), PackedFloat32Array(), BeadTextures.texture().get_rid())


## The density digit (`label`) on the particle and the small text under it
## (`sub_label`, the state abbreviation), in both drawings, never under 12 px.
## `stack`: the scale `canvas` itself is drawn with (a stack's beads are
## scaled down); the texts keep their real size, so only the bead shrinks.
static func draw_labels(canvas: CanvasItem, center: Vector2, icon_radius: float, label: String, sub_label: String, alpha: float, stack: float = 1.0) -> void:
	if alpha <= 0.0 or (label.is_empty() and sub_label.is_empty()):
		return
	var scaled: bool = not is_equal_approx(stack, 1.0)
	var drawn: float = icon_radius * stack
	var at: Vector2 = center
	if scaled:
		canvas.draw_set_transform(center, 0.0, Vector2.ONE / stack)
		at = Vector2.ZERO
	if not label.is_empty():
		var label_size: int = BeadNumbers.text_px(drawn)
		ThemePalette.draw_text_centered(
			canvas, at, label, label_size, Color(DIGIT_COLOR, alpha),
			maxi(3, label_size / 4), Color(DIGIT_OUTLINE, alpha))
	if not sub_label.is_empty():
		var sub_size: int = maxi(UiStyle.MIN_TEXT_PX, roundi(drawn * 0.7))
		ThemePalette.draw_text_centered(
			canvas, at + Vector2(0.0, drawn * 1.25 + float(sub_size) * 0.5), sub_label, sub_size,
			Color(DIGIT_COLOR, alpha), 3, Color(DIGIT_OUTLINE, alpha))
	if scaled:
		canvas.draw_set_transform(Vector2.ZERO)


## Body radius for a density on a cell of `p_cell_size` pixels: density 1 is
## about 18% of the cell, density 9 about 36%.
static func radius_for(p_density: int, p_cell_size: float) -> float:
	return p_cell_size * (0.16 + 0.022 * float(clampi(p_density, 1, GameTypes.MAX_DENSITY)))


## Outline points of a particle shape (&"circle", &"square", &"triangle",
## &"diamond") of roughly `shape_radius` around `center`.
static func shape_points(shape: StringName, shape_radius: float, center: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	match shape:
		&"square":
			var half: float = shape_radius * 0.86
			points.append(center + Vector2(-half, -half))
			points.append(center + Vector2(half, -half))
			points.append(center + Vector2(half, half))
			points.append(center + Vector2(-half, half))
		&"triangle":
			points.append(center + Vector2(0.0, -shape_radius * 1.2))
			points.append(center + Vector2(shape_radius * 1.05, shape_radius * 0.62))
			points.append(center + Vector2(-shape_radius * 1.05, shape_radius * 0.62))
		&"diamond":
			points.append(center + Vector2(0.0, -shape_radius * 1.15))
			points.append(center + Vector2(shape_radius * 1.05, 0.0))
			points.append(center + Vector2(0.0, shape_radius * 1.15))
			points.append(center + Vector2(-shape_radius * 1.05, 0.0))
		_:
			var segments: int = 24
			for i: int in segments:
				var angle: float = TAU * float(i) / float(segments)
				points.append(center + Vector2(cos(angle), sin(angle)) * shape_radius)
	return points


## Draws one particle on `canvas` (call it from that item's _draw): the
## glass bead, or the high contrast drawing where LookLevel says so.
##   label      text in the middle (usually the density), "" for none
##   alpha      overall opacity
##   trail_dir  travel direction: the Excited droplets (or ghost trail) sit behind it
##   p_light    draw the halo here (false: the caller's light layer does)
##   sub_label  small text under the particle (state abbreviation)
##   p_density  > 0: a halo whose strength follows the density (glow_alpha());
##              0 (icons): only the Dense state glows, as at density 5
##   p_stack    the scale `canvas` is drawn with (draw_labels())
static func draw_icon(
		canvas: CanvasItem, center: Vector2, icon_radius: float, p_type: int,
		p_state: int = GameTypes.ParticleState.DRIFTING, label: String = "", alpha: float = 1.0,
		p_wireframe: bool = false, trail_dir: Vector2 = Vector2.ZERO, sub_label: String = "",
		p_density: int = 0, p_light: bool = true, p_stack: float = 1.0) -> void:
	if icon_radius < 2.0:
		return
	var shape: StringName = GameTypes.particle_shape(p_type)
	var fill: Color = ThemePalette.particle_color(p_type)
	fill.a *= alpha
	var outline: Color = ThemePalette.particle_outline(p_type)
	outline.a *= alpha
	var outline_width: float = ThemePalette.particle_outline_width(icon_radius)
	var points: PackedVector2Array = shape_points(shape, icon_radius, center)
	var closed: PackedVector2Array = points.duplicate()
	closed.append(points[0])

	if p_wireframe:
		canvas.draw_polyline(closed, fill, 1.5)
		var wire_text: String = GameTypes.particle_type_letter(p_type) + label
		if p_state != GameTypes.ParticleState.DRIFTING:
			wire_text += GameTypes.state_abbreviation(p_state)
		ThemePalette.draw_text_centered(canvas, center, wire_text, maxi(8, roundi(icon_radius * 0.8)), Color(1.0, 1.0, 1.0, alpha))
		return

	var look: StringName = LookLevel.of_settings(ThemePalette.settings())
	if LookLevel.bead_shown(look):
		var quads: Quads = Quads.new()
		bead_quads(quads, center, icon_radius, p_type, p_state, alpha, trail_dir, bead_detail(icon_radius), look, p_density)
		if p_light:
			draw_bead(canvas, quads, LAYER_LIGHT)
		draw_bead(canvas, quads, LAYER_BEAD)
		draw_labels(canvas, center, icon_radius, label, sub_label, alpha, p_stack)
		return

	# The high contrast drawing: no glow, so nothing for a light layer.
	var is_reduced: bool = ThemePalette.reduced_motion()
	var is_high_contrast: bool = ThemePalette.high_contrast()
	if dense_ring(p_state, is_reduced, is_high_contrast):
		# Dense without glow: a solid ring in the particle's colour around the
		# shape (Refined's outer outline is pale and has facet lines).
		var ring: PackedVector2Array = shape_points(shape, icon_radius * 1.32, center)
		ring.append(ring[0])
		canvas.draw_polyline(ring, fill, maxf(2.0, outline_width * 1.3), true)
	if solid_trail(p_state, is_reduced, is_high_contrast) and trail_dir != Vector2.ZERO:
		var back: Vector2 = -trail_dir.normalized()
		for i: int in range(3, 0, -1):
			var ghost: PackedVector2Array = shape_points(
				shape, icon_radius * (1.0 - 0.17 * float(i)), center + back * icon_radius * 0.75 * float(i))
			canvas.draw_colored_polygon(ghost, Color(fill.r, fill.g, fill.b, 0.3 * alpha / float(i)))

	var pattern_color: Color = fill.darkened(0.5)
	pattern_color.a = alpha
	if p_state == GameTypes.ParticleState.FRAGMENTED and shards_shown(icon_radius):
		_draw_shards(canvas, points, center, icon_radius, fill, outline, outline_width)
	else:
		canvas.draw_colored_polygon(points, fill)
		if flat_pattern_shown(icon_radius, not label.is_empty()):
			_draw_pattern(canvas, shape, center, icon_radius, pattern_color)
		canvas.draw_polyline(closed, outline, flat_outline_width(shape, icon_radius), true)

	if p_state == GameTypes.ParticleState.REFINED:
		# Crystalline look: a second, pale outline and facets towards the middle.
		var crystal: Color = Color(0.82, 0.96, 1.0, alpha)
		var outer: PackedVector2Array = shape_points(shape, icon_radius * 1.24, center)
		var outer_closed: PackedVector2Array = outer.duplicate()
		outer_closed.append(outer[0])
		canvas.draw_polyline(outer_closed, crystal, maxf(1.5, outline_width * 0.8), true)
		var stride: int = maxi(1, points.size() / 4)
		for i: int in range(0, points.size(), stride):
			canvas.draw_line(outer[i], points[i].lerp(center, 0.35), crystal, 1.5, true)

	if core_shown(icon_radius, not label.is_empty()):
		var core: float = core_radius(icon_radius)
		canvas.draw_circle(center, core + CORE_RIM, Color(ThemePalette.board_background(), alpha))
		var solus: Color = ThemePalette.solus()
		solus.a *= alpha
		canvas.draw_circle(center, core, solus)

	draw_labels(canvas, center, icon_radius, label, sub_label, alpha, p_stack)


## The width of the high contrast drawing's outline round a shape of
## `shape_radius`: 2 px and more, a circle's wider (it has no pattern), but
## under FLAT_PLAIN_BELOW px in proportion, so that most of a small mark is
## its type's colour. Pure but for the settings.
static func flat_outline_width(shape: StringName, shape_radius: float) -> float:
	var width: float = minf(ThemePalette.particle_outline_width(shape_radius), shape_radius * 2.0 / FLAT_PLAIN_BELOW)
	return width * (1.6 if shape == &"circle" else 1.0)


## True when the high contrast drawing shows the fill pattern: its lines and
## dots are 1 px wide and run together on a smaller mark, and under a number
## (`has_label`) they tangle with the digit. Pure.
static func flat_pattern_shown(shape_radius: float, has_label: bool = false) -> bool:
	return shape_radius >= FLAT_PLAIN_BELOW and not has_label


## The fill pattern of a shape (14.3; the high contrast drawing). Amplitude circles are solid: nothing to add.
static func _draw_pattern(canvas: CanvasItem, shape: StringName, center: Vector2, shape_radius: float, color: Color) -> void:
	var line_width: float = maxf(1.0, shape_radius * 0.09)
	match shape:
		&"square":
			# Diagonal hatch, clipped to the square analytically.
			var half: float = shape_radius * 0.86
			var step: float = half * 0.5
			var offset: float = -2.0 * half + step
			while offset < 2.0 * half - 0.01:
				var x_start: float = maxf(-half, -half - offset)
				var x_end: float = minf(half, half - offset)
				if x_end > x_start:
					canvas.draw_line(
						center + Vector2(x_start, x_start + offset), center + Vector2(x_end, x_end + offset),
						color, line_width)
				offset += step
		&"triangle":
			var dot: float = maxf(1.0, shape_radius * 0.1)
			var spots: Array[Vector2] = [
				Vector2(0.0, -0.62), Vector2(-0.34, -0.05), Vector2(0.34, -0.05),
				Vector2(-0.62, 0.4), Vector2(0.0, 0.4), Vector2(0.62, 0.4),
			]
			for spot: Vector2 in spots:
				canvas.draw_circle(center + spot * shape_radius, dot, color)
		&"diamond":
			var half_width: float = shape_radius * 1.05
			var half_height: float = shape_radius * 1.15
			for row: int in range(-2, 3):
				var y: float = float(row) * half_height * 0.3
				var reach: float = half_width * (1.0 - absf(y) / half_height) * 0.9
				canvas.draw_line(center + Vector2(-reach, y), center + Vector2(reach, y), color, line_width)


## The high contrast drawing's Fragmented state: the shape cut in wedges that
## drift apart. Each one's colour is drawn over its dark rim, so only the
## rim's outer half shows and a small shard keeps all of its colour.
static func _draw_shards(
		canvas: CanvasItem, points: PackedVector2Array, center: Vector2, shape_radius: float,
		fill: Color, outline: Color, outline_width: float) -> void:
	for shard: PackedVector2Array in shards(points, center, shape_radius):
		var closed: PackedVector2Array = shard.duplicate()
		closed.append(shard[0])
		canvas.draw_polyline(closed, outline, maxf(1.0, outline_width * 0.7), true)
		canvas.draw_colored_polygon(shard, fill)


## The wedges of the shape `points` round `center`: its corners' wedges, or
## four of a circle, each pushed out and a little smaller, so the gaps show.
## Pure.
static func shards(points: PackedVector2Array, center: Vector2, shape_radius: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var count: int = points.size()
	var wedges: int = count if count <= 4 else 4
	var per_wedge: int = maxi(1, count / wedges)
	for wedge: int in wedges:
		var first: int = wedge * per_wedge
		var shard: PackedVector2Array = PackedVector2Array()
		shard.append(center)
		var middle: Vector2 = Vector2.ZERO
		for k: int in per_wedge + 1:
			var point: Vector2 = points[(first + k) % count]
			shard.append(point)
			middle += point
		middle /= float(per_wedge + 1)
		var push: Vector2 = (middle - center).normalized() * shape_radius * 0.2
		# Shrink each shard a little towards its own middle so the gaps show.
		var shard_middle: Vector2 = (center + middle) * 0.5
		for k: int in shard.size():
			shard[k] = shard_middle + (shard[k] - shard_middle) * 0.84 + push
		out.append(shard)
	return out


## True when a Fragmented mark is drawn in shards; on a smaller one they are
## a pixel or two wide, and it is the plain mark of its type, as the glass
## bead is under TINY_BELOW px. Pure.
static func shards_shown(shape_radius: float) -> bool:
	return shape_radius >= TINY_BELOW
