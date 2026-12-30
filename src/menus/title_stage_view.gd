extends Control
## TitleStageView: the title's stage band (entry menu plan T4b, owner's
## answers of 2026-11-27; the mock row, 2026-11-26/title.html). It shows the
## pure TitleStage model on its lane (TitleStage.LANE_*, the band's): a row
## of glass cells (the board's own, GridGlass) with a faint glass grid that
## fades out above and below it, an Emitter at each end beside an Observer
## (GridCells), four upright pills on the baseline (ORDER: Tide, Kin, Prism,
## Echo, on the lane's pill columns), each with its name drawn as text under
## it, a faint stream along the baseline between the two Observers, and the
## two pulses of each cycle travelling at once, one from each side, that
## pass between Kin and Prism. Everything is drawn at board scale: a pill
## and a bead are the board's in a cell of the band's cell (THE LOOK CELL),
## and the beads stand where the simulation puts them, a cell apart.
##
##     const TitleStageView := preload("res://src/menus/title_stage_view.gd")
##     var view: TitleStageView = TitleStageView.new()
##     view.start(visit, LookLevel.TITLE_LIVING)   # before or after it enters the tree
##     view.set_band(band)          # TitleLayout.stage_band(), screen coordinates
##     view.set_kind(kind)          # LookLevel.title_stage(): living / still
##     view.hold_check = func() -> bool: return dialog_open
##     view.after_step = feed_ground  # called at the end of every step()
##     view.freeze_at(seconds)      # a fixed picture for a screenshot
##     view.step(delta)             # _process calls it; tests call it by hand
##
## The title screen (src/menus/title_screen.gd) owns it as its child
## "Stage", positioned on the band's rect; it is pinned left to right (the
## level reads left to right in every language; in Hebrew only the band's
## place mirrors, TitleLayout.stage_band()).
##
## THE TREE: the view draws the glass (THE GLASS, one triangle list) and
## the stream itself (_draw); its children, back to front: Emitter_0,
## Emitter_1, Observer_0, Observer_1 (GridCells with glass_by_grid, no
## focus; THE ENDS), Pill_0..Pill_3 (OperatorViews, configured with no
## facing, so they stand upright with no chevron), Particles (a
## ParticleSpawner, the board's particle layer), Still (a Node2D that draws
## the still picture) and Labels (a Node2D that draws the labels on their
## plates). Labels is last, so the pills' additive auras and the beads'
## halos are drawn under the plates and never over the text.
##
## THE ENDS: Emitter_0 (the pulse from the left, TitleStage.emitter_column
## RIGHT) and Emitter_1 (from the right) show the cycle's type, facing and
## density with the board's "x" count plate (GridCell.set_next_count(), spec
## 15.32: a stream badge would never show, a pill stands in each stream's
## first two cells); Observer_0 (right end, fed by the pulse from the left)
## and Observer_1 (column 0) accept the take's type and show "delivered /
## need", need the density the take delivers. Living: a new cycle shows its
## takes with nothing delivered (the fills ease down), each collect adds its
## density (the fill eases up). Still: the still cycle as it stands at the
## still picture, at once. The view clocks the cells (their own _process
## never runs): an Emitter breathes only on the living stage; an Observer's
## fill eases in every kind.
##
## LIVING (Full graphics). One LogReplay plays TitleStage.merged() of each
## cycle on Particles, from the moment the model's cycle_time() reaches 0
## (the overshoot of that frame is stepped at once, so the replay keeps the
## model's time). Its looks find no meetings of their own
## (ReplayLooks.find_meetings = false): the view hands
## TitleStage.merged_meetings() to the spawner (add_meeting()) when each
## one's step starts, and tries again during that step while the layer has
## no room; each pair at most once. The meeting is the particle layer's own
## look (thread, ring lean, faint tint): no number, type or sound changes.
## A pill lights (OperatorView.light_up()) whenever an "operate" of either
## take with a real action (not only &"pass") lands on its column; the view
## steps the pills' lights itself, so step() alone drives every light the
## stage owns. The signs drawn over a bead (or a Tide's ghost) in the glass
## get no facing (ParticleSpawner.signs_facing false), like the pills. The model's `hold` follows
## hold_check (the title: a play data card is open): the cycle that plays
## finishes, no new one starts (also not in the lead or a gap). Once the
## held stage has nothing left to move it stops processing; the title calls
## refresh_processing() when the card closes. The model is built the first
## time the living stage steps (model() builds it too), never for a stage
## that is still, dark or hidden.
##
## STILL (reduced motion, high contrast). One still picture: the beads of
## TitleStage.still_cycle() where the two pulses cross
## (TitleStage.beads_after() of the merged log at still_step() and
## still_part_of(lane): at most MAX_BEADS, a whole cell or more from every
## pill, so none in a pill's glass), each at its
## simulation spot (cells apart), beads on one spot laid out on their
## travel line by StackLine (head on, each take on its own side), drawn
## with Particle.draw_icon() at the board's radius for the look cell.
## THE NUMBERS are the board's (BeadNumbers, THE RULE: a number is readable
## or it is not drawn): a bead carries its number only from
## BeadNumbers.FITS_FROM px, and the beads of a line that are too small
## share one small plate beside it (still_numbers(); never on a pill, a
## label or a bead's own number, whole in the band). The
## pills that acted stand lit, as in the mock (THE STILL LIGHTS;
## OperatorView.set_still_light(); set at once on a fresh start(), a new
## lane or a new cell, else eased: up over UiStyle.LIGHT_EASE_MIN, down over
## StageLight.FALL_SECONDS, so a live settings change never cuts or snaps a
## light); in high contrast they stay unlit. An operate of a replay
## that still runs under a fade lights nothing. Nothing moves, and the view
## stops processing once settled.
##
## NONE (Light graphics while the band is on screen: GraphicsGuard switched
## while the title was open; the title keeps its arrangement until the next
## fit that is not a setting change). The band goes dark: as for still, but
## no still picture fades in; the glass, the ends, the stream and the
## labels stay (the Emitters do not breathe).
##
## stop() (the title hides the band: a resize to an arrangement with no
## stage) drops the replay, clears the particle layer and forgets the
## model; the next start() begins again with its lead of dark.
##
## A LIVE CHANGE of kind never cuts a light. Living -> still or none: no new cycle,
## the particle layer fades out over StageLight.FALL_SECONDS while the
## replay runs on under it, the pills' lights fall on their own, and the
## still picture fades in over UiStyle.LIGHT_EASE_MIN; then the replay is
## dropped and the layer cleared. Still -> living: the still picture fades
## out and a new model starts with its lead of dark. Neither moves the
## band, the title's column or the focus.
##
## LABELS: Names.signed() ("Kin [+]") under each pill, or Names.operator()
## ("Kin") when a signed label would not fit between two pills (the title
## takes no band where even those would not, labels_fit()); size
## TitleLayout.label_px(), JetBrains Mono (label_font()) in stage.muted on a
## dark rounded plate whose top is TitleLayout.LABEL_GAP under the pill's
## look cell (THE LOOK CELL at the constants), the plate opaque and drawn
## over every light of the stage. They are drawn, not Label nodes, so they
## never take focus or move with the theme.
##
## It never touches anything outside itself: no GameEvents signal, no save,
## no play data, no sound, no vibration (a source scan in
## tests/ui/test_title_stage_smoke.gd). What its owner does with the stage's
## lights is the owner's: after_step (a Callable, called with no argument at
## the end of every step(), also a hand-driven or frozen one) lets the title
## hand the pills' boxes and lights (pills()) to its ground.

const TitleStage := preload("res://src/systems/title_stage.gd")
const TitleLayout := preload("res://src/menus/title_layout.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const PillColors := preload("res://src/ui/look/pill_colors.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const Particle := preload("res://src/particles/particle.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const StackLine := preload("res://src/particles/stack_line.gd")
const LogReplay := preload("res://src/particles/log_replay.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const GridGlass := preload("res://src/grid/grid_glass.gd")
const BeadNumbers := preload("res://src/particles/bead_numbers.gd")
const Plate := preload("res://src/ui/look/plate.gd")
const LineMesh := preload("res://src/ui/look/line_mesh.gd")

## The slide's share of a step (the tutorial stage's).
const MOVE_FRACTION: float = 0.6
## THE LOOK CELL: the pills, the beads, their signs and lights are drawn
## for a cell of look_cell() px, centred on their columns: the band's own
## cell (LOOK_SHARE 1, at most LOOK_MAX), so a pill and a bead are the
## board's in a glass cell of the row (title.html: cell 52 on a desktop, 34
## on a phone).
const LOOK_SHARE: float = 1.0
const LOOK_MAX: float = float(TitleLayout.STAGE_CELL_MAX)
## The pills' signs (OperatorView.sign_scale): the mock's sign is a 12 px
## glyph on a 24 px wide pill, smaller and lighter than the board's.
const SIGN_SCALE: float = 0.62
## The stream (the mock's): light.solus dots STREAM_WIDTH x look cell wide
## (at least STREAM_WIDTH_MIN px), dashes and gaps of STREAM_DASH and
## STREAM_GAP look cells, over a dark line STREAM_UNDER x look cell wide (at
## least STREAM_UNDER_MIN px), between the two Observers' rings
## (STREAM_END_INSET cells in from each Observer's centre, the mock's).
const STREAM_WIDTH: float = 0.04
const STREAM_WIDTH_MIN: float = 2.0
const STREAM_UNDER: float = 0.07
const STREAM_UNDER_MIN: float = 3.0
const STREAM_DASH: float = 0.07
const STREAM_GAP: float = 0.09
## The dots' alpha (light.solus: the mock's 0.8 of a line at 0.5) and the
## dark under-line's (the mock's 0.7 at 0.5). In high contrast the dots are
## opaque (STREAM_ALPHA_HIGH_CONTRAST: the mock draws #fff at alpha 1).
const STREAM_ALPHA: float = 0.4
const STREAM_ALPHA_HIGH_CONTRAST: float = 1.0
const STREAM_UNDER_ALPHA: float = 0.35
## Cells over which the stream fades out at each end, and where it ends.
const STREAM_FADE_CELLS: float = 0.25
const STREAM_END_INSET: float = 0.42
## THE GLASS: the row's cells at full alpha and a faint grid that fades out
## above and below it: GridGlass.cell_template() cells (no ground) in one
## triangle list, alpha GRID_ALPHA x (1 - |row| / reach) on the lane's
## GRID_ROWS (first row, last row, reach, counted from the stream's row);
## the wide lane's grid also fades in from the menu column's side over
## GRID_FADE_IN columns and runs one column past the row on the window
## edge's side, that column's row cell at GRID_PAST_ALPHA (the mock's). In
## a mirrored band (Hebrew: the band left of the column) both mirror: the
## past column is column -1 and the fade comes in from the right, so the
## fade always faces the menu column and the past column the window edge. Cells under GRID_MIN_ALPHA are left out.
## High contrast: the row alone, its cells black with the 2 px cell.edge
## (white). Built when the cell, the lane, the contrast or the colours
## change (glass_key()), never per frame; no shader, no loop per pixel.
const GRID_ALPHA: float = 0.62
const GRID_ROWS: Dictionary = {&"wide": [-3, 9, 7], &"narrow": [-4, 2, 3]}
const GRID_FADE_IN: float = 4.5
const GRID_PAST_ALPHA: float = 0.5
const GRID_MIN_ALPHA: float = 0.02
## THE STILL LIGHTS: in the still picture a pill whose last real operate
## (up to still_step()) is less than STILL_LIT_STEPS steps old stands lit
## at 1, one that acted earlier at STILL_LIT_EARLIER, one that has not yet
## acted dark; all dark in high contrast (the mock's).
const STILL_LIT_STEPS: int = 2
const STILL_LIT_EARLIER: float = 0.6
## Px the labels sit lower than LABEL_GAP under the look cell (the mock's
## label line is 16 px under the pill's cell; it stays inside the band, which
## reserves the whole band cell).
const LABEL_DROP: int = UiStyle.SPACE_1
## The label plate's alpha (board.bg): opaque, so no light under it lowers
## the label's contrast.
const PLATE_ALPHA: float = 1.0

## Called each step; true holds the model (no new cycle starts).
var hold_check: Callable = Callable()
## Called each step; true keeps the dark before the next cycle a little
## longer (the title: the next screens are still being loaded). Unlike
## hold_check nobody says when it ends, so the view goes on asking.
var wait_check: Callable = Callable()
## Called at the end of every step() (see the header's last paragraph).
var after_step: Callable = Callable()
## False: the view never changes its own processing (a test steps it).
var self_clocked: bool = true

var _kind: StringName = LookLevel.TITLE_LIVING
var _visit: int = 0
var _lane: StringName = TitleStage.LANE_NARROW
var _mirrored: bool = false
var _mesh: Dictionary = {}
var _mesh_key: String = ""
# THE ENDS: 0 Emitter (from the left), 1 Emitter (from the right), 2
# Observer (right end), 3 Observer (column 0).
var _ends: Array[GridCell] = []
# The cycle the ends show: a model cycle index, -1 the still cycle, -2 none.
var _shown_cycle: int = -2
var _still_lights: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _model: TitleStage = null
var _band: Dictionary = {}
var _cell: float = float(TitleLayout.STAGE_CELL_MIN)
var _look: float = float(TitleLayout.STAGE_CELL_MIN)
var _origin_x: float = 0.0
var _baseline: float = 0.0
var _short_labels: bool = false
var _pills: Array[OperatorView] = []
# Pills hit this frame: their light has level 0 until a step, but rises.
var _hit: Array[bool] = [false, false, false, false]
var _spawner: ParticleSpawner = null
var _still: Node2D = null
var _labels: Node2D = null
var _replay: LogReplay = null
var _played_index: int = -1
var _meetings: Array[Dictionary] = []
var _meetings_added: int = 0
var _living_alpha: float = 1.0
var _still_alpha: float = 0.0
var _still_beads: Array[Dictionary] = []
# THE NUMBERS: the plates of the still picture's lines (the Still layer's px).
var _still_plates: Array[Dictionary] = []


func _init() -> void:
	name = "Stage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	for i: int in 4:
		var end: GridCell = GridCell.new()
		end.glass_by_grid = true
		end.focus_mode = Control.FOCUS_NONE
		end.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(end)
		_ends.append(end)
	_configure_ends()
	for i: int in TitleStage.ORDER.size():
		var pill: OperatorView = OperatorView.new()
		pill.name = "Pill_%d" % i
		pill.configure(TitleStage.ORDER[i], Vector2i.ZERO, Vector2i(pill_columns()[i], TitleStage.ROW))
		pill.sign_scale = SIGN_SCALE
		add_child(pill)
		_pills.append(pill)
	_spawner = ParticleSpawner.new()
	_spawner.name = "Particles"
	_spawner.sign_lit = _sign_lit
	_spawner.signs_facing = false
	_spawner.sign_scale = SIGN_SCALE
	add_child(_spawner)
	_still = Node2D.new()
	_still.name = "Still"
	_still.draw.connect(_draw_still)
	add_child(_still)
	_labels = Node2D.new()
	_labels.name = "Labels"
	_labels.draw.connect(_draw_labels)
	add_child(_labels)
	_replay = LogReplay.new(_spawner, TitleStage.STEP_SECONDS, MOVE_FRACTION)
	_replay.looks().find_meetings = false
	_replay.on_operate = _on_operate
	_replay.on_collect = _on_collect
	set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_update_processing()


## Starts the stage for the `visit`-th title of this launch in `kind`.
func start(visit: int, kind: StringName) -> void:
	_visit = visit
	_model = null
	_played_index = -1
	_drop_replay()
	_kind = _shown_kind(kind)
	_living_alpha = 1.0 if _kind == LookLevel.TITLE_LIVING else 0.0
	_still_alpha = 1.0 if _kind == LookLevel.TITLE_STILL else 0.0
	_apply_alphas()
	_shown_cycle = -2
	_refresh_ends()
	_apply_still_lights(true)
	_update_processing()


## Stops the clock and shows the stage as it is `seconds` after a fresh
## start (the lead of dark included), stepped at 60 frames a second, so a
## screenshot of the living stage is the same on every run (screens/shots.gd).
## The still picture is shown settled. The view then never processes itself.
func freeze_at(seconds: float) -> void:
	self_clocked = false
	start(_visit, _kind)
	var frame: float = 1.0 / 60.0
	var left: float = maxf(0.0, seconds)
	while left > 0.0:
		var delta: float = minf(frame, left)
		step(delta)
		left -= delta
	step(0.0)
	set_process(false)
	queue_redraw()
	_still.queue_redraw()
	_labels.queue_redraw()


## Places everything for a band from TitleLayout.stage_band() (screen
## coordinates; this view sits on its rect). An empty band changes nothing.
func set_band(band: Dictionary) -> void:
	if band.is_empty():
		return
	_band = band.duplicate()
	var rect: Rect2 = band[&"rect"]
	var lane: StringName = TitleStage.lane_of(band.get(&"lane", TitleStage.LANE_NARROW))
	var new_cell: float = float(int(band[&"cell"]))
	# Another lane or cell is a new picture: the still lights are set at
	# once (start() sets them at once too); anything else (a settings
	# change) eases them in step().
	var fresh: bool = lane != _lane or not is_equal_approx(new_cell, _cell)
	_mirrored = bool(band.get(&"mirrored", false))
	if lane != _lane:
		# Another lane is another miniature level: the model starts again
		# with its lead of dark.
		_lane = lane
		_drop_replay()
		_model = null
		_played_index = -1
		_shown_cycle = -2
		_configure_ends()
	_cell = new_cell
	_look = look_cell_for(_cell)
	_origin_x = float(band[&"origin_x"]) - rect.position.x
	_baseline = float(int(band[&"baseline_y"])) - rect.position.y
	var layer_at: Vector2 = Vector2(_origin_x, _baseline - (float(TitleStage.ROW) + 0.5) * _cell)
	var columns: Array[int] = pill_columns()
	for i: int in _pills.size():
		var pill: OperatorView = _pills[i]
		if pill.grid_pos.x != columns[i]:
			pill.configure(TitleStage.ORDER[i], Vector2i.ZERO, Vector2i(columns[i], TitleStage.ROW))
		pill.size = Vector2(_look, _look)
		pill.position = Vector2(column_x(columns[i]), _baseline) - Vector2(_look, _look) * 0.5
	for end: GridCell in _ends:
		end.size = Vector2(_cell, _cell)
		end.position = Vector2(_origin_x + float(end.grid_pos.x) * _cell, _baseline - 0.5 * _cell)
	_spawner.position = layer_at
	_still.position = layer_at
	if not is_equal_approx(_spawner.cell_size, _cell):
		_spawner.set_cell_size(_cell)
	_spawner.set_look_scale(_look / _cell)
	_short_labels = not _signed_labels_fit(_cell, UiStyle.font_scale(), _lane)
	_build_still()
	_refresh_ends()
	_apply_still_lights(fresh)
	_update_processing()
	queue_redraw()
	_still.queue_redraw()
	_labels.queue_redraw()


## The stage kind (LookLevel.title_stage()): living, still, or none (the
## band goes dark; see NONE in the header). Eased, never cut.
func set_kind(kind: StringName) -> void:
	var shown: StringName = _shown_kind(kind)
	if shown == _kind:
		return
	_kind = shown
	if _kind == LookLevel.TITLE_LIVING:
		_model = null
		_played_index = -1
	_refresh_ends()
	_apply_still_lights(false)
	_update_processing()


## The title hides the band: drops the replay and the particle layer and
## forgets the model (see stop() in the header).
func stop() -> void:
	if _replay.has_plan() or _replay.is_running():
		_replay.finish()
	_spawner.clear(true)
	_meetings = []
	_model = null
	_played_index = -1
	_shown_cycle = -2
	for pill: OperatorView in _pills:
		pill.fade_light()
	set_process(false)


## Asks again whether the view must process (the title: a card closed).
func refresh_processing() -> void:
	_update_processing()


func _process(delta: float) -> void:
	step(delta)


## One frame of the stage: the model, the replay, the meetings, the pills'
## lights and the fades.
func step(delta: float) -> void:
	var seconds: float = maxf(0.0, delta)
	var living: bool = _kind == LookLevel.TITLE_LIVING
	if living:
		var stage: TitleStage = model()
		stage.hold = _held() or _waiting()
		stage.step(seconds)
		if _shown_cycle != _model.cycle_index():
			_refresh_ends()
		if _model.running() and _played_index != _model.cycle_index():
			_play_cycle(_model.cycle(), _model.cycle_time())
		elif _replay.is_running():
			_replay.step(seconds)
	elif _replay.is_running():
		_replay.step(seconds)
	if _replay.has_plan():
		_hand_meetings()
	var still: bool = _kind == LookLevel.TITLE_STILL
	for i: int in _pills.size():
		var pill: OperatorView = _pills[i]
		if still:
			# THE STILL LIGHTS: a lit pill eases to its level and stands
			# (up over LIGHT_EASE_MIN, down over StageLight.FALL_SECONDS).
			var level: float = pill.light_level()
			if level != _still_lights[i]:
				var pace: float = UiStyle.LIGHT_EASE_MIN if _still_lights[i] > level else StageLight.FALL_SECONDS
				pill.set_still_light(move_toward(level, _still_lights[i], seconds / pace))
			continue
		if pill.light_level() > 0.0 or _hit[i]:
			# The view clocks its pills itself (never their own _process).
			pill._process(seconds)
			pill.set_process(false)
			if seconds > 0.0:
				_hit[i] = false
	_step_ends(seconds, living)
	_step_fades(seconds)
	_update_processing()
	if after_step.is_valid():
		after_step.call()


# ----------------------------------------------------------------------------
# Queries (tests, the title screen)
# ----------------------------------------------------------------------------

## The model (TitleStage) that plays; built on first use.
func model() -> TitleStage:
	if _model == null:
		_model = TitleStage.new(TitleStage.SEED, _visit, _lane)
	return _model


## True when a model has been built since the last start() / stop().
func has_model() -> bool:
	return _model != null


func kind() -> StringName:
	return _kind


func spawner() -> ParticleSpawner:
	return _spawner


func replay() -> LogReplay:
	return _replay


func pills() -> Array[OperatorView]:
	return _pills.duplicate()


## The cycle index whose replay was started (-1: none yet).
func played_index() -> int:
	return _played_index


## Meetings handed to the particle layer since start().
func meetings_added() -> int:
	return _meetings_added


## The baseline's y and the cell, in this view's coordinates.
func baseline() -> float:
	return _baseline


func cell() -> float:
	return _cell


## The look cell in px (THE LOOK CELL): what pills and beads are drawn for.
func look_cell() -> float:
	return _look


## The lane the stage plays on (TitleStage.LANE_*: the band's).
func lane() -> StringName:
	return _lane


## The lane's pill columns, from the left.
func pill_columns() -> Array[int]:
	return TitleStage.pill_columns_of(_lane)


## THE ENDS as shown: [{kind (&"source" / &"collector"), column, rect (this
## view's px), type, facing, count (an Emitter's "x" count), accepts,
## delivered, need, light (an Observer's fill), node (the GridCell)}],
## Emitter_0, Emitter_1, Observer_0, Observer_1.
func ends() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in _ends.size():
		var end: GridCell = _ends[i]
		out.append({
			"kind": &"source" if i < 2 else &"collector", "column": end.grid_pos.x,
			"rect": Rect2(end.position, end.size), "type": end.source_type, "facing": end.source_dir,
			"count": end.source_next_count, "accepts": end.collector_accepts.duplicate(),
			"delivered": end.delivered, "need": end.need, "light": end.observer_light(), "node": end,
		})
	return out


## THE GLASS as built: {points, colors (a GridGlass triangle list, this
## view's px), cells: [{column, row (from the stream's row), alpha}]}.
func glass() -> Dictionary:
	_ensure_glass()
	return _mesh


## The look cell for a band cell of `cell` px.
static func look_cell_for(cell: float) -> float:
	return minf(roundf(cell * LOOK_SHARE), LOOK_MAX)


## The x of column `column`'s centre in this view's coordinates.
func column_x(column: int) -> float:
	return _origin_x + (float(column) + 0.5) * _cell


## The particle layer's alpha (1 living, fades to 0 for the still picture).
func living_alpha() -> float:
	return _living_alpha


## The still picture's alpha.
func still_alpha() -> float:
	return _still_alpha


## The still picture's beads: [{at (this view's px), radius, type, density,
## state, dir, digit (it carries its own number)}].
func still_beads() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bead: Dictionary in _still_beads:
		var copy: Dictionary = bead.duplicate()
		copy["at"] = (bead["at"] as Vector2) + _still.position
		out.append(copy)
	return out


## The still picture's number plates: [{rect (this view's px), text, px,
## type}], one per line of beads too small to carry their own (THE NUMBERS).
func still_numbers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var px: int = _still_number_px()
	for plate: Dictionary in _still_plates:
		out.append({"rect": Rect2((plate["rect"] as Rect2).position + _still.position, (plate["rect"] as Rect2).size),
			"text": plate["text"], "px": px, "type": plate["type"]})
	return out


## The stream's two ends (this view's px), on the baseline: STREAM_END_INSET
## cells in from the two Observers' centres.
func stream_ends() -> PackedVector2Array:
	var inset: float = STREAM_END_INSET * _cell
	var last: int = TitleStage.columns_of(_lane) - 1
	return PackedVector2Array([Vector2(column_x(0) + inset, _baseline), Vector2(column_x(last) - inset, _baseline)])


## The labels as drawn: [{text, rect (the plate, this view's px), px}].
func labels() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var px: int = TitleLayout.label_px(UiStyle.font_scale())
	var face: Font = _label_font()
	var pad: float = float(TitleLayout.LABEL_PLATE_PAD)
	var top: float = _baseline + 0.5 * _look + float(TitleLayout.LABEL_GAP + LABEL_DROP)
	for i: int in TitleStage.ORDER.size():
		var text: String = _label_text(TitleStage.ORDER[i], _short_labels)
		var width: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + 2.0 * float(UiStyle.SPACE_1)
		var plate: Rect2 = Rect2(column_x(pill_columns()[i]) - 0.5 * width, top, width, float(px) + 2.0 * pad)
		out.append({"text": text, "rect": plate, "px": px})
	return out


## True when nothing of the stage is moving or easing (no processing): a
## still or dark stage once its fades ended, or a living one held by
## hold_check with no cycle playing.
func settled() -> bool:
	var living: bool = _kind == LookLevel.TITLE_LIVING
	if living and (not _held() or (_model != null and _model.running())):
		return false
	var still: bool = _kind == LookLevel.TITLE_STILL
	for i: int in _pills.size():
		if still:
			if _pills[i].light_level() != _still_lights[i]:
				return false
		elif _pills[i].light_level() > 0.0 or _hit[i]:
			return false
	for end: GridCell in _ends.slice(2):
		if not _end_settled(end):
			return false
	if _replay.is_running():
		return false
	var living_target: float = 1.0 if living else 0.0
	var still_target: float = 1.0 if _kind == LookLevel.TITLE_STILL else 0.0
	return _living_alpha == living_target and _still_alpha == still_target


func _held() -> bool:
	return hold_check.is_valid() and bool(hold_check.call())


func _waiting() -> bool:
	return wait_check.is_valid() and bool(wait_check.call())


## Nothing of the stage moves and nothing is about to: it is settled, or
## its cycle waits in the dark (wait_check). Main loads the next screens in
## such moments (src/main/screen_warmer.gd).
func calm_now() -> bool:
	if settled():
		return true
	return _kind == LookLevel.TITLE_LIVING and _waiting() and model().cycle_time() < 0.0 and not _replay.is_running()


# ----------------------------------------------------------------------------
# Living
# ----------------------------------------------------------------------------

func _play_cycle(made: TitleStage.Cycle, overshoot: float) -> void:
	_drop_replay()
	_played_index = _model.cycle_index()
	_meetings = []
	for meeting: Dictionary in TitleStage.merged_meetings(made):
		var entry: Dictionary = meeting.duplicate()
		entry["done"] = false
		_meetings.append(entry)
	var log: TurnResult = TitleStage.merged(made)
	_replay.play(log)
	_hand_meetings()
	if overshoot > 0.0:
		_replay.step(overshoot)


func _drop_replay() -> void:
	if _replay.has_plan() or _replay.is_running():
		_replay.finish()
	_spawner.clear(false)
	_meetings = []


# An operate of either take landed: its pill lights when it really acted,
# and only on the living stage (a replay running on under a fade to still
# or dark lights nothing).
func _on_operate(event: Dictionary) -> void:
	if _kind != LookLevel.TITLE_LIVING:
		return
	var acted: bool = false
	for action: Dictionary in event["actions"]:
		if action["kind"] != GameTypes.KIND_PASS:
			acted = true
	if not acted:
		return
	var column: int = (event["pos"] as Vector2i).x
	var index: int = pill_columns().find(column)
	if index >= 0:
		_pills[index].light_up()
		_pills[index].set_process(false)
		_hit[index] = true


# Each meeting goes to the layer once its step has started; a meeting whose
# step has passed without room is dropped.
func _hand_meetings() -> void:
	if _meetings.is_empty():
		return
	var now: int = _replay.current_step()
	for meeting: Dictionary in _meetings:
		if bool(meeting["done"]) or int(meeting["step"]) > now:
			continue
		if int(meeting["step"]) < now:
			meeting["done"] = true
			continue
		if _spawner.add_meeting(int(meeting["a"]), int(meeting["b"])):
			meeting["done"] = true
			_meetings_added += 1


# SIGNS: how lit the pill on `cell` is.
func _sign_lit(at: Vector2i) -> float:
	var index: int = pill_columns().find(at.x)
	return PillColors.page_ease(_pills[index].light_level()) if index >= 0 else 0.0


# ----------------------------------------------------------------------------
# Fades and processing
# ----------------------------------------------------------------------------

func _step_fades(seconds: float) -> void:
	var living: bool = _kind == LookLevel.TITLE_LIVING
	var living_target: float = 1.0 if living else 0.0
	_living_alpha = move_toward(_living_alpha, living_target, seconds / StageLight.FALL_SECONDS)
	var still_target: float = 1.0 if _kind == LookLevel.TITLE_STILL else 0.0
	_still_alpha = move_toward(_still_alpha, still_target, seconds / UiStyle.LIGHT_EASE_MIN)
	if not living and _living_alpha <= 0.0 and _replay.has_plan():
		_drop_replay()
	_apply_alphas()


func _apply_alphas() -> void:
	_spawner.modulate.a = _living_alpha
	_spawner.visible = _living_alpha > 0.0
	_still.modulate.a = _still_alpha
	_still.visible = _still_alpha > 0.0


func _update_processing() -> void:
	if not self_clocked:
		return
	set_process(is_visible_in_tree() and not settled())


static func _shown_kind(kind: StringName) -> StringName:
	if kind == LookLevel.TITLE_LIVING or kind == LookLevel.TITLE_NONE:
		return kind
	return LookLevel.TITLE_STILL


# ----------------------------------------------------------------------------
# The still picture
# ----------------------------------------------------------------------------

func _build_still() -> void:
	_still_beads = []
	var made: TitleStage.Cycle = TitleStage.still_cycle(_lane)
	var spots: Array[Vector2] = []
	var sharing: Dictionary[Vector2, Array] = {}
	for bead: Dictionary in TitleStage.beads_after(TitleStage.merged(made), TitleStage.still_step(made), TitleStage.still_part_of(_lane)):
		var spot: Vector2 = bead["at"]
		if not sharing.has(spot):
			var group_new: Array[Dictionary] = []
			sharing[spot] = group_new
			spots.append(spot)
		var group: Array[Dictionary] = sharing[spot]
		group.append(bead)
	for spot: Vector2 in spots:
		var group: Array[Dictionary] = sharing[spot]
		var dirs: Array[Vector2i] = []
		var densities: Array[int] = []
		for ghost: Dictionary in group:
			dirs.append(ghost["dir"] as Vector2i)
			densities.append(int(ghost["density"]))
		var fit: float = StackLine.fit_scale(dirs, densities, _look, 0.9 * ParticleSpawner.stack_scale(group.size()).x)
		var slots: Array[Dictionary] = StackLine.slots(dirs, densities, _look, fit)
		var by_order: Array[int] = []
		by_order.resize(group.size())
		for index: int in group.size():
			by_order[int(slots[index]["order"])] = index
		for index: int in by_order:
			var ghost: Dictionary = group[index]
			var slot: Dictionary = slots[index]
			var density: int = ghost["density"]
			var radius: float = Particle.radius_for(density, _look) * fit
			# THE NUMBERS: `text` is the number the line shows for this bead
			# (a string of beads shows the lead's alone); `digit`, whether the
			# bead itself has room to carry it.
			var text: String = str(density) if bool(slot["digit"]) else ""
			_still_beads.append({
				"at": spot * _cell + (slot["offset"] as Vector2),
				"radius": radius,
				"type": int(ghost["type"]), "density": density, "state": int(ghost["state"]),
				"dir": ghost["dir"] as Vector2i, "digit": not text.is_empty() and BeadNumbers.fits(radius),
				"text": text, "lead": bool(slot["lead"]), "cell": Vector2i(floori(spot.x), floori(spot.y)),
			})
	# The beads that carry a number are drawn last: none lies over a number.
	var plain: Array[Dictionary] = _still_beads.filter(func(bead: Dictionary) -> bool: return not bool(bead["digit"]))
	var numbered: Array[Dictionary] = _still_beads.filter(func(bead: Dictionary) -> bool: return bool(bead["digit"]))
	_still_beads.assign(plain + numbered)
	_still_plates = _still_number_plates()


# THE NUMBERS (header): the plate of each line of still beads too small to
# carry their own number, in the Still layer's px. Where no free place is
# left for one it is not drawn.
func _still_number_plates() -> Array[Dictionary]:
	var beads: Array[Dictionary] = []
	var taken: Array[Rect2] = []
	for bead: Dictionary in _still_beads:
		if bool(bead["digit"]):
			taken.append(Rect2(bead["at"] as Vector2, Vector2.ZERO).grow(float(bead["radius"]) + BeadNumbers.GAP))
		else:
			# Also the beads whose number the line does not show: the plate's
			# place and edge are the whole line's, as on the board.
			beads.append({
				"at": bead["at"], "radius": bead["radius"], "dir": bead["dir"], "cell": bead["cell"], "text": bead["text"],
				"alpha": 1.0, "type": bead["type"], "lead": bead["lead"],
			})
	if beads.is_empty():
		return []
	for pill: OperatorView in _pills:
		var box: Rect2 = OperatorView.pill_box(Rect2(pill.position, pill.size), Vector2i.ZERO)
		taken.append(Rect2(box.position - _still.position, box.size))
	for label: Dictionary in labels():
		var plate: Rect2 = label["rect"]
		taken.append(Rect2(plate.position - _still.position, plate.size))
	var face: Font = ThemePalette.mono_font(UiStyle.WEIGHT_BOLD)
	var px: int = _still_number_px()
	var width_of: Callable = func(text: String) -> float:
		return face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	var is_free: Callable = func(rect: Rect2) -> bool:
		for other: Rect2 in taken:
			if other.intersects(rect):
				return false
		return true
	var room: Rect2 = Rect2(-_still.position, size)
	var out: Array[Dictionary] = []
	for plate: Dictionary in BeadNumbers.plates(beads, px, room, width_of, is_free, taken):
		if float(plate["alpha"]) > BeadNumbers.ALPHA_LEAST:
			out.append(plate)
	return out


# The plates' text size: the particle layer's own (ParticleSpawner.number_px()).
func _still_number_px() -> int:
	return _spawner.number_px()


func _draw_still() -> void:
	for bead: Dictionary in _still_beads:
		Particle.draw_icon(
			_still, bead["at"], bead["radius"], bead["type"], bead["state"],
			String(bead["text"]) if bool(bead["digit"]) else "", 1.0, false, Vector2(bead["dir"] as Vector2i))
	if _still_plates.is_empty():
		return
	var high_contrast: bool = ThemePalette.high_contrast()
	var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(_still))
	for plate: Dictionary in _still_plates:
		Plate.add(mesh, plate["rect"], Plate.particle_edge(plate["type"], high_contrast), high_contrast, plate["alpha"])
	mesh.draw(_still)
	var face: Font = ThemePalette.mono_font(UiStyle.WEIGHT_BOLD)
	var ink: Color = ThemePalette.text()
	var px: int = _still_number_px()
	for plate: Dictionary in _still_plates:
		Plate.write(_still, face, plate["rect"], plate["text"], px, Color(ink, ink.a * float(plate["alpha"])))


# ----------------------------------------------------------------------------
# The stream and the labels
# ----------------------------------------------------------------------------

func _draw() -> void:
	if _band.is_empty():
		return
	_ensure_glass()
	GridGlass.draw(get_canvas_item(), _mesh)
	_draw_stream()


# The labels on their plates, drawn by the last child (over every light).
func _draw_labels() -> void:
	if _band.is_empty():
		return
	var ink: Color = UiStyle.color(&"stage.muted")
	var ground: Color = UiStyle.color(&"board.bg")
	var face: Font = _label_font()
	for label: Dictionary in labels():
		var plate: Rect2 = label["rect"]
		var px: int = label["px"]
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = Color(ground, PLATE_ALPHA)
		box.set_corner_radius_all(int(minf(plate.size.y * 0.5, 6.0)))
		_labels.draw_style_box(box, plate)
		var text: String = label["text"]
		var baseline_y: float = plate.get_center().y + (face.get_ascent(px) - face.get_descent(px)) * 0.5
		_labels.draw_string(face, Vector2(plate.position.x + float(UiStyle.SPACE_1), baseline_y), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ink)


func _draw_stream() -> void:
	var ends: PackedVector2Array = stream_ends()
	var from: Vector2 = ends[0]
	var to: Vector2 = ends[1]
	var total: float = from.distance_to(to)
	if total < 1.0:
		return
	var dash: float = maxf(2.0, _look * STREAM_DASH)
	var gap: float = maxf(2.0, _look * STREAM_GAP)
	var width: float = maxf(STREAM_WIDTH_MIN, _look * STREAM_WIDTH)
	var under: float = maxf(STREAM_UNDER_MIN, _look * STREAM_UNDER)
	var fade: float = maxf(1.0, STREAM_FADE_CELLS * _cell)
	var dots: Color = UiStyle.color(&"light.solus")
	var dots_alpha: float = STREAM_ALPHA_HIGH_CONTRAST if ThemePalette.high_contrast() else STREAM_ALPHA
	var ground: Color = Color.BLACK
	var along: Vector2 = (to - from) / total
	# The dark under-line, in pieces so it fades like the dots.
	var at: float = 0.0
	while at < total:
		var end: float = minf(at + dash, total)
		var edge: float = clampf(minf(0.5 * (at + end), total - 0.5 * (at + end)) / fade, 0.0, 1.0)
		draw_line(from + along * at, from + along * end, Color(ground, STREAM_UNDER_ALPHA * edge), under)
		at = end
	at = 0.0
	while at < total:
		var end: float = minf(at + dash, total)
		var edge: float = clampf(minf(0.5 * (at + end), total - 0.5 * (at + end)) / fade, 0.0, 1.0)
		draw_line(from + along * at, from + along * end, Color(dots, dots_alpha * edge), width)
		at = end + gap


func _label_font() -> Font:
	return label_font()


## The labels' face: JetBrains Mono, medium (the mock's mono labels).
static func label_font() -> Font:
	return UiStyle.mono_font(UiStyle.WEIGHT_MEDIUM)


static func _label_text(op: int, short: bool) -> String:
	return Names.operator(op) if short else Names.signed(op)


## True when the labels' plates in their short form (Names.operator()) keep
## at least UiStyle.SPACE_1 between neighbours in a band of `cell` at font
## scale `scale` on lane `lane`; the title screen does not take a band whose
## labels would overlap (entry menu plan T6).
static func labels_fit(cell: float, scale: float, lane: StringName = TitleStage.LANE_NARROW) -> bool:
	var columns: Array[int] = TitleStage.pill_columns_of(lane)
	var px: int = TitleLayout.label_px(scale)
	var face: Font = label_font()
	var widths: Array[float] = []
	for op: int in TitleStage.ORDER:
		widths.append(face.get_string_size(_label_text(op, true), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + 2.0 * float(UiStyle.SPACE_1))
	for i: int in range(1, widths.size()):
		var apart: float = float(columns[i] - columns[i - 1]) * cell
		if 0.5 * (widths[i - 1] + widths[i]) > apart - float(UiStyle.SPACE_1):
			return false
	return true


# Signed labels fit when each, with its plate, is narrower than the room
# between two pills (the lane's pill spacing in cells, less a gap).
static func _signed_labels_fit(cell: float, scale: float, lane: StringName = TitleStage.LANE_NARROW) -> bool:
	var px: int = TitleLayout.label_px(scale)
	var face: Font = label_font()
	var columns: Array[int] = TitleStage.pill_columns_of(lane)
	var room: float = float(columns[1] - columns[0]) * cell - float(UiStyle.SPACE_2)
	for op: int in TitleStage.ORDER:
		var width: float = face.get_string_size(_label_text(op, false), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + 2.0 * float(UiStyle.SPACE_1)
		if width > room:
			return false
	return true


# ----------------------------------------------------------------------------
# The ends and the glass
# ----------------------------------------------------------------------------

# Puts the four cells on the lane's columns (as empty cells until shown).
func _configure_ends() -> void:
	var columns: Array[int] = [
		TitleStage.emitter_column(_lane, TitleStage.RIGHT), TitleStage.emitter_column(_lane, TitleStage.LEFT),
		TitleStage.observer_column(_lane, TitleStage.RIGHT), TitleStage.observer_column(_lane, TitleStage.LEFT),
	]
	var names: Array[String] = ["Emitter_0", "Emitter_1", "Observer_0", "Observer_1"]
	for i: int in _ends.size():
		var end: GridCell = _ends[i]
		end.configure(Vector2i(columns[i], TitleStage.ROW))
		end.name = names[i]
		end.delivered = 0


# Shows the cycle the stage is on: the model's on the living stage (once it
# is built), else the still cycle at the still picture.
func _refresh_ends() -> void:
	if _kind == LookLevel.TITLE_LIVING and _model != null:
		var first: bool = _shown_cycle == -2
		_shown_cycle = _model.cycle_index()
		_show_ends(_model.cycle(), -1, first)
		return
	var first_still: bool = _shown_cycle == -2
	_shown_cycle = -1
	var made: TitleStage.Cycle = TitleStage.still_cycle(_lane)
	var upto: int = TitleStage.still_step(made) if _kind == LookLevel.TITLE_STILL else -1
	_show_ends(made, upto, first_still or _kind == LookLevel.TITLE_STILL)


# The ends for cycle `made`, with what was delivered up to step `upto` of
# its merged log (-1: nothing yet); `at_once` sets the fills without an ease.
func _show_ends(made: TitleStage.Cycle, upto: int, at_once: bool) -> void:
	if made == null or made.right == null or made.left == null:
		return
	var log: TurnResult = TitleStage.merged(made)
	var total: Vector2i = _deliveries(log, log.steps.size() - 1)
	var got: Vector2i = _deliveries(log, upto)
	var takes: Array = [made.right, made.left]
	for i: int in 2:
		var take: TitleStage.Take = takes[i]
		var emitter: GridCell = _ends[i]
		emitter.set_source(i, take.type, take.facing(), take.density)
		emitter.set_process(false)
		emitter.set_next_count(take.count)
		var observer: GridCell = _ends[2 + i]
		var need: int = maxi(1, total[i])
		var accepts: Array[int] = [take.type]
		var delivered: int = got[i]
		if at_once or observer.kind != GameTypes.CellKind.COLLECTOR:
			observer.delivered = delivered
			observer.set_collector(i, accepts, need)
		else:
			observer.collector_accepts = accepts
			observer.set_delivered(delivered)
			observer.set_need(need, 0)
		observer.set_process(false)
		observer.queue_redraw()


# Density collected at each end up to step `upto` of a merged log: x the
# right end's Observer (the pulse from the left), y column 0's.
func _deliveries(log: TurnResult, upto: int) -> Vector2i:
	var out: Vector2i = Vector2i.ZERO
	var half: float = 0.5 * float(TitleStage.columns_of(_lane))
	for k: int in mini(upto + 1, log.steps.size()):
		for event: Dictionary in log.steps[k]:
			if StringName(event["t"]) != &"collect":
				continue
			if float((event["pos"] as Vector2i).x) >= half:
				out.x += int(event["density"])
			else:
				out.y += int(event["density"])
	return out


# A particle of either take reached its Observer (living only): the fill
# eases up by its density.
func _on_collect(event: Dictionary) -> void:
	if _kind != LookLevel.TITLE_LIVING:
		return
	var right_end: bool = float((event["pos"] as Vector2i).x) >= 0.5 * float(TitleStage.columns_of(_lane))
	var observer: GridCell = _ends[2 if right_end else 3]
	observer.set_delivered(mini(observer.delivered + int(event["density"]), maxi(observer.need, 1)))
	observer.set_process(false)


# The view clocks the ends: the Emitters breathe on the living stage only,
# an Observer's fill eases until it stands.
func _step_ends(seconds: float, living: bool) -> void:
	for i: int in _ends.size():
		var end: GridCell = _ends[i]
		if i < 2:
			if living and seconds > 0.0:
				end._process(seconds)
				end.set_process(false)
		elif not _end_settled(end):
			end._process(seconds)
			end.set_process(false)


func _end_settled(end: GridCell) -> bool:
	if end.kind != GameTypes.CellKind.COLLECTOR:
		return true
	var target: float = StageLight.observer_fill(end.delivered, end.need)
	var glow_target: float = 1.0 if end.observer_light() >= 1.0 else 0.0
	return end.observer_light() == target and end._glow_level == glow_target


# THE STILL LIGHTS: the targets for the still cycle; `at_once` sets them on
# the pills (a fresh start, a new lane or cell), else step() eases to them. Leaving still, the lit pills fall.
func _apply_still_lights(at_once: bool) -> void:
	_still_lights = [0.0, 0.0, 0.0, 0.0]
	if _kind != LookLevel.TITLE_STILL:
		for pill: OperatorView in _pills:
			if pill.light_level() > 0.0:
				pill.fade_light()
		return
	if not ThemePalette.high_contrast():
		_still_lights = still_light_levels(TitleStage.still_cycle(_lane), _lane)
	if at_once:
		for i: int in _pills.size():
			_pills[i].set_still_light(_still_lights[i])


## THE STILL LIGHTS of cycle `made` on lane `lane`, one level per pill
## (ORDER), from the real operates of its merged log up to still_step().
static func still_light_levels(made: TitleStage.Cycle, lane: StringName) -> Array[float]:
	var out: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var columns: Array[int] = TitleStage.pill_columns_of(lane)
	var log: TurnResult = TitleStage.merged(made)
	var now: int = TitleStage.still_step(made)
	var last: Array[int] = [-1, -1, -1, -1]
	for k: int in mini(now + 1, log.steps.size()):
		for event: Dictionary in log.steps[k]:
			if StringName(event["t"]) != &"operate":
				continue
			var index: int = columns.find((event["pos"] as Vector2i).x)
			if index < 0:
				continue
			for action: Dictionary in event["actions"]:
				if action["kind"] != GameTypes.KIND_PASS:
					last[index] = k
	for i: int in out.size():
		if last[i] < 0:
			continue
		out[i] = 1.0 if now - last[i] < STILL_LIT_STEPS else STILL_LIT_EARLIER
	return out


## What THE GLASS depends on; it is built again when this changes.
func glass_key() -> String:
	var tokens: PackedStringArray = PackedStringArray()
	for token: StringName in [&"cell.glass", &"cell.edge", &"cell.top"]:
		tokens.append(UiStyle.color(token).to_html())
	return "%s|%s|%s|%s|%s|%s|%s" % [_cell, _origin_x, _baseline, _lane, _mirrored, ThemePalette.high_contrast(), ",".join(tokens)]


func _ensure_glass() -> void:
	var key: String = glass_key()
	if key == _mesh_key:
		return
	_mesh_key = key
	_mesh = build_glass(_cell, _lane, Vector2(_origin_x, _baseline - 0.5 * _cell), ThemePalette.high_contrast(), _mirrored)


## THE GLASS for a row of `lane` whose first cell's top left corner is
## `row_at` (px), cells of `cell` px; `mirrored` puts the past column at -1
## and fades the grid in from the right (a band left of the menu column).
static func build_glass(cell: float, lane: StringName, row_at: Vector2, high_contrast: bool, mirrored: bool = false) -> Dictionary:
	var points: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	var cells: Array[Dictionary] = []
	var out: Dictionary = {"points": points, "colors": colors, "cells": cells}
	if cell < GridGlass.MIN_EXTENT:
		return out
	var key: StringName = TitleStage.lane_of(lane)
	var wide: bool = key == TitleStage.LANE_WIDE
	var count: int = TitleStage.columns_of(key)
	var template: Dictionary = GridGlass.cell_template(cell, false, high_contrast, false)
	var base_points: PackedVector2Array = template["points"]
	var base_colors: PackedColorArray = template["colors"]
	if high_contrast:
		# Black glass under the white edge.
		var glass_color: Color = UiStyle.color(&"cell.glass")
		for i: int in base_colors.size():
			if base_colors[i].is_equal_approx(glass_color):
				base_colors[i] = Color.BLACK
	var rows: Array = GRID_ROWS[key]
	var reach: float = float(rows[2])
	for row: int in range(int(rows[0]), int(rows[1]) + 1):
		if high_contrast and row != 0:
			continue
		var past: int = 1 if wide and not high_contrast else 0
		var first: int = -past if mirrored else 0
		var last: int = count - 1 if mirrored else count - 1 + past
		for column: int in range(first, last + 1):
			# Columns counted from the faded side (the menu column's).
			var inward: float = float(count - 1 - column) if mirrored else float(column)
			var alpha: float = 1.0
			if row == 0:
				alpha = 1.0 if column >= 0 and column < count else GRID_PAST_ALPHA
			else:
				alpha = GRID_ALPHA * maxf(0.0, 1.0 - absf(float(row)) / reach)
				if wide:
					alpha *= smoothstep(0.0, 1.0, (inward + 0.5) / GRID_FADE_IN)
			if alpha <= GRID_MIN_ALPHA:
				continue
			cells.append({"column": column, "row": row, "alpha": alpha})
			var move: Transform2D = Transform2D(0.0, row_at + Vector2(float(column), float(row)) * cell)
			points.append_array(move * base_points)
			for color: Color in base_colors:
				colors.append(Color(color, color.a * alpha))
	out["points"] = points
	out["colors"] = colors
	return out
