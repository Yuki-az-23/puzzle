extends Node
## Gets the next screens ready in small steps while the first one stands
## still ("ScreenWarmer", a child of Main; mobile audit 2026-12-22, section I).
##
## WHY. The web version has one thread, so load() stops the picture. The board
## alone brings about 60 scripts (26,000 lines): the first tap on Continue or
## Play held a phone's screen still for seconds, and the same board opened a
## second time takes a fortieth of that. The first pulse stopped once more,
## while the phone's graphics chip prepared each new light.
##
## WHAT. A list of jobs, done in order:
##   1. the scripts of the screen that comes next, then of the others
##      (scripts_for(): SHARED, then BOARD or TITLE first). Leaves first, so
##      each load() brings little more than its own file: at most STEP_LINES
##      lines, or one longer script alone. tests/unit/test_screen_warmer.gd
##      reads the sources and fails when a list no longer keeps this;
##      screens/make_warm_lists.gd makes the lists again;
##   2. each light is drawn once, a few px, under Main's opaque ground
##      (draw_once()), which is what makes the browser build its program. The
##      engine keeps one program per material and per way of drawing (FORM_*),
##      so a light is drawn the way the game draws it, and with the game's own
##      shared material: a material made only for this would be freed again,
##      and its program with it. phone check: no program is built while the
##      first board opens or during its first pulse.
##
## WHEN. Only while the current screen says `calm_now() -> bool` (the creator
## splash once it has arrived; the title in the dark before its stage starts,
## which waits for it, see busy()). A screen without that method is never
## calm: nothing is loaded behind a board that is being played. Short jobs
## share a frame up to STEP_USEC; after each such frame REST_FRAMES frames are
## free, so a tap is answered between two steps; nothing is loaded while a
## finger scrolls a text or the text still glides after it (_calm(), found by
## the review of 2026-12-22: the splash's note jumped). What is not ready when the
## player goes on is loaded then, as before.
##
## Main makes one only when the game was launched (it starts on the splash),
## so tests and tools that build their own Main never meet it. It frees
## itself when the list is done.

const LookLevel := preload("res://src/ui/look/look_level.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")

const GROUP: StringName = &"screen_warmer"
const QUAD_NAME: StringName = &"WarmQuad"
const SCREEN_TITLE: StringName = &"title"

## Lines of code one job may bring (a longer script comes alone).
const STEP_LINES: int = 1500
## Short jobs share a frame until this much time is used.
const STEP_USEC: int = 8000
## Frames left free after a frame of work.
const REST_FRAMES: int = 2
## Milliseconds a scrolled text has to stand still before anything is loaded
## (_calm()).
const STILL_MSEC: int = 300

## What the board and the title both need, leaves first.
const SHARED: Array[String] = [
	"res://src/operators/operator_base.gd",
	"res://src/operators/adder.gd",
	"res://src/operators/subtractor.gd",
	"res://src/operators/multiplier.gd",
	"res://src/grid/grid_manager.gd",
	"res://src/systems/score_manager.gd",
	"res://src/systems/par_count.gd",
	"res://src/systems/game_session.gd",
	"res://src/ui/light_textures.gd",
	"res://src/ui/look/bead_textures.gd",
	"res://src/ui/look/particle_rings.gd",
	"res://src/particles/particle.gd",
	"res://src/grid/observer_ring.gd",
	"res://src/ui/hud_icons.gd",
	"res://src/grid/grid_cell.gd",
	"res://src/grid/grid_glass.gd",
	"res://src/operators/operator_view.gd",
	"res://src/particles/stack_line.gd",
	"res://src/particles/particle_spawner.gd",
	"res://src/ui/language_picker.gd",
	"res://src/particles/log_replay.gd",
]
## What the board needs besides, leaves first.
const BOARD: Array[String] = [
	"res://src/ui/entropy_gauge.gd",
	"res://src/ui/operator_tray.gd",
	"res://src/ui/score_display.gd",
	"res://src/ui/row_baseline.gd",
	"res://src/ui/wave_indicator.gd",
	"res://src/ui/pulse_face.gd",
	"res://src/ui/combo_goals.gd",
	"res://src/ui/observers_readout.gd",
	"res://src/ui/par_chip.gd",
	"res://src/ui/board_layout.gd",
	"res://src/ui/rewind_control.gd",
	"res://src/systems/hud_reveal.gd",
	"res://src/ui/hint_pips.gd",
	"res://src/ui/lit_mark.gd",
	"res://src/ui/hud.gd",
	"res://src/systems/hint_planner.gd",
	"res://src/systems/tutorial_demo.gd",
	"res://src/ui/tutorial_layout.gd",
	"res://src/ui/tutorial_picture.gd",
	"res://src/ui/tutorial_caption.gd",
	"res://src/main/stream_paths.gd",
	"res://src/ui/tutorial_stage.gd",
	"res://src/ui/tutorial_player.gd",
	"res://src/systems/missed_pattern.gd",
	"res://src/systems/attempt_analysis.gd",
	"res://src/ui/mistake_pictogram.gd",
	"res://src/ui/note_marks.gd",
	"res://src/ui/look/wave_layer.gd",
	"res://src/main/wave_pacer.gd",
	"res://src/systems/pulse_words.gd",
	"res://src/ui/banner_place.gd",
	"res://src/ui/joined_words.gd",
	"res://src/ui/follow_marks.gd",
	"res://src/ui/hint_overlay.gd",
	"res://src/ui/crystal_field.gd",
	"res://src/ui/rewind_effect.gd",
	"res://src/systems/tutorial_policy.gd",
	"res://src/main/game_board.gd",
]
## What the title needs besides, leaves first.
const TITLE: Array[String] = [
	"res://src/ui/play_data_consent.gd",
	"res://src/menus/title_layout.gd",
	"res://src/ui/brand_symbol.gd",
	"res://src/menus/title_stage_view.gd",
	"res://src/menus/title_screen.gd",
]
## The other screens.
const LATER: Array[String] = [
	"res://src/systems/score_parts.gd",
	"res://src/ui/held_text.gd",
	"res://src/menus/level_complete.gd",
	"res://src/menus/level_select.gd",
	"res://src/ui/accessibility_settings.gd",
]
## Who owns the shared materials and pictures (loaded with the scripts above).
const LIGHT_TEXTURES_PATH: String = "res://src/ui/light_textures.gd"
const PILL_COLORS_PATH: String = "res://src/ui/look/pill_colors.gd"
const OPERATOR_VIEW_PATH: String = "res://src/operators/operator_view.gd"
const WAVE_SHADER_PATH: String = "res://src/ui/look/wave.gdshader"
## The operator types that have a light.
const OP_COUNT: int = 4

## The ways of drawing the engine keeps apart: a rectangle (also a picture),
## a triangle list, a single primitive of 3 or 4 points.
const FORM_RECT: StringName = &"rect"
const FORM_TRIANGLES: StringName = &"triangles"
const FORM_PRIMITIVE: StringName = &"primitive"

var _jobs: Array[Callable] = []
var _free_frames: int = 0
## When a text of the screen was last seen gliding (Time.get_ticks_msec()).
var _glided_msec: int = -STILL_MSEC
## This frame draws a new light (draw_once()).
var _drew: bool = false
## Keeps what was loaded until the screens hold it themselves.
var _kept: Array[Resource] = []
var _quad: WarmQuad = null


## What draws a light once (draw_once()).
class WarmQuad:
	extends Node2D

	var form: StringName = FORM_RECT

	func _draw() -> void:
		var clear: Color = Color(0.0, 0.0, 0.0, 0.0)
		match form:
			FORM_TRIANGLES:
				RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), PackedInt32Array([0, 1, 2]), PackedVector2Array([Vector2.ZERO, Vector2(2.0, 0.0), Vector2(0.0, 2.0)]), PackedColorArray([clear, clear, clear]))
			FORM_PRIMITIVE:
				draw_primitive(PackedVector2Array([Vector2.ZERO, Vector2(2.0, 0.0), Vector2(0.0, 2.0)]), PackedColorArray([clear, clear, clear]), PackedVector2Array())
			_:
				draw_rect(Rect2(0.0, 0.0, 2.0, 2.0), clear)


func _init() -> void:
	name = "ScreenWarmer"
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP)


func _process(_delta: float) -> void:
	step()


## The scripts to load, in order, when `target` is the screen that comes next.
static func scripts_for(target: StringName) -> Array[String]:
	var paths: Array[String] = []
	paths.append_array(SHARED)
	paths.append_array(TITLE if target == SCREEN_TITLE else BOARD)
	paths.append_array(BOARD if target == SCREEN_TITLE else TITLE)
	paths.append_array(LATER)
	return paths


## True while a warmer in `tree` still has work, so a screen can wait with a
## moving picture (the title's stage).
static func busy(tree: SceneTree) -> bool:
	if tree == null:
		return false
	var warmer: Node = tree.get_first_node_in_group(GROUP)
	return warmer != null and not warmer.is_queued_for_deletion() and not bool(warmer.call(&"is_done"))


## Starts with the screen that comes next.
func begin(target: StringName) -> void:
	var jobs: Array[Callable] = []
	for path: String in scripts_for(target):
		jobs.append(_load.bind(path))
	jobs.append_array(light_jobs(LookLevel.of_settings(ThemePalette.settings())))
	begin_with(jobs)


## The lights the board draws at `level` (LookLevel), each once. They need
## the scripts of scripts_for() first.
func light_jobs(level: StringName) -> Array[Callable]:
	var jobs: Array[Callable] = [draw_once.bind(null, FORM_PRIMITIVE), _draw_pill]
	if LookLevel.halos_shown(level):
		for form: StringName in [FORM_RECT, FORM_TRIANGLES, FORM_PRIMITIVE]:
			jobs.append(_draw_halo.bind(form))
	if LookLevel.wave_shader(level):
		jobs.append(_draw_wave)
	if LookLevel.aura_shown(level):
		for op: int in OP_COUNT:
			jobs.append((_draw_aura if LookLevel.aura_shader(level) else _make_aura).bind(op))
	return jobs


## Starts with a list of its own (tests).
func begin_with(jobs: Array[Callable]) -> void:
	_jobs.assign(jobs)
	_free_frames = 0


func is_done() -> bool:
	return _jobs.is_empty()


## How many jobs are left.
func jobs_left() -> int:
	return _jobs.size()


## One frame: some work when the screen is calm, else nothing.
func step() -> void:
	if _free_frames > 0:
		_free_frames -= 1
		return
	if is_done():
		finish()
		return
	if not _calm():
		return
	var began: int = Time.get_ticks_usec()
	while not is_done():
		var job: Callable = _jobs.pop_front()
		job.call()
		# A light is prepared when its frame is drawn: one light a frame.
		if _drew or Time.get_ticks_usec() - began >= STEP_USEC:
			_free_frames = REST_FRAMES
			break
	_drew = false


## The list is done: leaves the tree, the quad too.
func finish() -> void:
	set_process(false)
	if _quad != null and is_instance_valid(_quad):
		_quad.queue_free()
	_quad = null
	queue_free()


## Draws `material` (null: the plain one) once in the next frame in `form`,
## 2 px under everything else of Main (its first child; the ground above it is
## opaque).
func draw_once(material: Material, form: StringName = FORM_RECT) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	if _quad == null or not is_instance_valid(_quad):
		_quad = WarmQuad.new()
		_quad.name = QUAD_NAME
		host.add_child(_quad)
		host.move_child(_quad, 0)
	_quad.material = material
	_quad.form = form
	_quad.queue_redraw()
	_drew = true


func _calm() -> bool:
	var host: Node = get_parent()
	if host == null:
		return false
	var screen: Variant = host.get(&"current_screen")
	if not (screen is Node) or not is_instance_valid(screen) or not (screen as Node).has_method(&"calm_now"):
		return false
	# A finger or a key is down: the answer to it comes first.
	if Input.is_anything_pressed() or not bool((screen as Node).call(&"calm_now")):
		return false
	# A text glides on after the finger has left it (a ScrollContainer's
	# internal process runs exactly then): not before it has stopped.
	for scroll: Node in (screen as Node).find_children("*", "ScrollContainer", true, false):
		if scroll.is_processing_internal():
			_glided_msec = Time.get_ticks_msec()
	return Time.get_ticks_msec() - _glided_msec > STILL_MSEC


func _load(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var loaded: Resource = load(path)
	if loaded != null:
		_kept.append(loaded)


func _draw_pill() -> void:
	draw_once((load(PILL_COLORS_PATH) as GDScript).call(&"material", 0, ThemePalette.color_blind_mode(), ThemePalette.high_contrast()) as Material)


func _draw_aura(op_type: int) -> void:
	draw_once((load(OPERATOR_VIEW_PATH) as GDScript).call(&"aura_material", op_type) as Material)


# The wave's shader belongs to wave_layer.gd, which keeps it.
func _draw_wave() -> void:
	var made: ShaderMaterial = ShaderMaterial.new()
	made.shader = load(WAVE_SHADER_PATH) as Shader
	draw_once(made)


# The additive light of halos and beads, and its picture.
func _draw_halo(form: StringName) -> void:
	var lights: GDScript = load(LIGHT_TEXTURES_PATH) as GDScript
	lights.call(&"halo")
	draw_once(lights.call(&"additive_material") as Material, form)


func _make_aura(op_type: int) -> void:
	(load(LIGHT_TEXTURES_PATH) as GDScript).call(&"aura", op_type)
