extends Control
## TitleStageView: the title's stage band (entry menu plan T4b, owner's
## answers of 2026-11-27). It shows the pure TitleStage model: four upright
## pills on one baseline (ORDER: Tide, Kin, Prism, Echo, on PILL_COLUMNS),
## each with its name drawn as text under it, a faint stream along the
## baseline that fades out at both ends, and the two pulses of each cycle
## travelling at once, one from each side, that pass between Kin and Prism.
## There is no Emitter, no Observer and no count plate.
##
##     const TitleStageView := preload("res://src/menus/title_stage_view.gd")
##     var view: TitleStageView = TitleStageView.new()
##     view.start(visit, LookLevel.TITLE_LIVING)   # before or after it enters the tree
##     view.set_band(band)          # TitleLayout.stage_band(), screen coordinates
##     view.set_kind(kind)          # LookLevel.title_stage(): living / still
##     view.hold_check = func() -> bool: return dialog_open
##     view.freeze_at(seconds)      # a fixed picture for a screenshot
##     view.step(delta)             # _process calls it; tests call it by hand
##
## The title screen (src/menus/title_screen.gd) owns it as its child
## "Stage", positioned on the band's rect; it is pinned left to right (the
## level reads left to right in every language; in Hebrew only the band's
## place mirrors, TitleLayout.stage_band()).
##
## THE TREE: the view draws the stream itself (_draw); its children, back
## to front: Pill_0..Pill_3 (OperatorViews, configured with no facing, so
## they stand upright with no chevron), Particles (a ParticleSpawner, the
## board's particle layer), Still (a Node2D that draws the still picture)
## and Labels (a Node2D that draws the labels on their plates). Labels is
## last, so the pills' additive auras and the beads' halos are drawn under
## the plates and never over the text.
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
## TitleStage.still_cycle() half way into the step where the pulses cross
## (TitleStage.beads_after() of the merged log at still_step() and
## STILL_PART: at most MAX_BEADS, none in a pill's glass), beads on one spot laid out on their travel line by StackLine (head on,
## each take on its own side), drawn with Particle.draw_icon(). The pills
## stay unlit (an operate of a replay that still runs under a fade lights
## nothing). Nothing moves, and the view stops processing once settled.
##
## NONE (Light graphics while the band is on screen: GraphicsGuard switched
## while the title was open; the title keeps its arrangement until the next
## fit that is not a setting change). The band goes dark: as for still, but
## no still picture fades in; the stream and the labels stay.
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
## tests/ui/test_title_stage_smoke.gd).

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

## The slide's share of a step (the tutorial stage's).
const MOVE_FRACTION: float = 0.6
## THE LOOK CELL: the pills, the beads, their signs and lights are drawn
## for a cell of look_cell() px (LOOK_SHARE of the band's cell, at most
## LOOK_MAX), centred on their columns, which keep the band's cell: the
## mock's pills stand three of their own cells apart (title.html: cell 52 on
## a desktop, 34 on a phone), the band's columns two.
const LOOK_SHARE: float = 0.87
const LOOK_MAX: float = 52.0
## The pills' signs (OperatorView.sign_scale): the mock's sign is a 12 px
## glyph on a 24 px wide pill, smaller and lighter than the board's.
const SIGN_SCALE: float = 0.62
## The stream (the mock's): light.solus dots STREAM_WIDTH x look cell wide
## (at least STREAM_WIDTH_MIN px), dashes and gaps of STREAM_DASH and
## STREAM_GAP look cells, over a dark line STREAM_UNDER x look cell wide (at
## least STREAM_UNDER_MIN px), from column 0's centre to the last column's.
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
## Cells over which the stream fades out at each end.
const STREAM_FADE_CELLS: float = 1.0
## Px the labels sit lower than LABEL_GAP under the look cell (the mock's
## label line is 16 px under the pill's cell; it stays inside the band, which
## reserves the whole band cell).
const LABEL_DROP: int = UiStyle.SPACE_1
## The label plate's alpha (board.bg): opaque, so no light under it lowers
## the label's contrast.
const PLATE_ALPHA: float = 1.0

## Called each step; true holds the model (no new cycle starts).
var hold_check: Callable = Callable()
## False: the view never changes its own processing (a test steps it).
var self_clocked: bool = true

var _kind: StringName = LookLevel.TITLE_LIVING
var _visit: int = 0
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


func _init() -> void:
	name = "Stage"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	for i: int in TitleStage.ORDER.size():
		var pill: OperatorView = OperatorView.new()
		pill.name = "Pill_%d" % i
		pill.configure(TitleStage.ORDER[i], Vector2i.ZERO, Vector2i(TitleStage.PILL_COLUMNS[i], TitleStage.ROW))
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
	_cell = float(int(band[&"cell"]))
	_look = look_cell_for(_cell)
	_origin_x = float(band[&"origin_x"]) - rect.position.x
	_baseline = float(int(band[&"baseline_y"])) - rect.position.y
	var layer_at: Vector2 = Vector2(_origin_x, _baseline - (float(TitleStage.ROW) + 0.5) * _cell)
	for i: int in _pills.size():
		var pill: OperatorView = _pills[i]
		pill.size = Vector2(_look, _look)
		pill.position = Vector2(column_x(TitleStage.PILL_COLUMNS[i]), _baseline) - Vector2(_look, _look) * 0.5
	_spawner.position = layer_at
	_still.position = layer_at
	if not is_equal_approx(_spawner.cell_size, _cell):
		_spawner.set_cell_size(_cell)
	_spawner.set_look_scale(_look / _cell)
	_short_labels = not _signed_labels_fit(_cell, UiStyle.font_scale())
	_build_still()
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
		stage.hold = _held()
		stage.step(seconds)
		if _model.running() and _played_index != _model.cycle_index():
			_play_cycle(_model.cycle(), _model.cycle_time())
		elif _replay.is_running():
			_replay.step(seconds)
	elif _replay.is_running():
		_replay.step(seconds)
	if _replay.has_plan():
		_hand_meetings()
	for i: int in _pills.size():
		var pill: OperatorView = _pills[i]
		if pill.light_level() > 0.0 or _hit[i]:
			# The view clocks its pills itself (never their own _process).
			pill._process(seconds)
			pill.set_process(false)
			if seconds > 0.0:
				_hit[i] = false
	_step_fades(seconds)
	_update_processing()


# ----------------------------------------------------------------------------
# Queries (tests, the title screen)
# ----------------------------------------------------------------------------

## The model (TitleStage) that plays; built on first use.
func model() -> TitleStage:
	if _model == null:
		_model = TitleStage.new(TitleStage.SEED, _visit)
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
## state, dir}].
func still_beads() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bead: Dictionary in _still_beads:
		var copy: Dictionary = bead.duplicate()
		copy["at"] = (bead["at"] as Vector2) + _still.position
		out.append(copy)
	return out


## The stream's two ends (this view's px), on the baseline.
func stream_ends() -> PackedVector2Array:
	return PackedVector2Array([Vector2(column_x(0), _baseline), Vector2(column_x(TitleStage.COLUMNS - 1), _baseline)])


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
		var plate: Rect2 = Rect2(column_x(TitleStage.PILL_COLUMNS[i]) - 0.5 * width, top, width, float(px) + 2.0 * pad)
		out.append({"text": text, "rect": plate, "px": px})
	return out


## True when nothing of the stage is moving or easing (no processing): a
## still or dark stage once its fades ended, or a living one held by
## hold_check with no cycle playing.
func settled() -> bool:
	var living: bool = _kind == LookLevel.TITLE_LIVING
	if living and (not _held() or (_model != null and _model.running())):
		return false
	for i: int in _pills.size():
		if _pills[i].light_level() > 0.0 or _hit[i]:
			return false
	if _replay.is_running():
		return false
	var living_target: float = 1.0 if living else 0.0
	var still_target: float = 1.0 if _kind == LookLevel.TITLE_STILL else 0.0
	return _living_alpha == living_target and _still_alpha == still_target


func _held() -> bool:
	return hold_check.is_valid() and bool(hold_check.call())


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
	var index: int = TitleStage.PILL_COLUMNS.find(column)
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
	var index: int = TitleStage.PILL_COLUMNS.find(at.x)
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
	var made: TitleStage.Cycle = TitleStage.still_cycle()
	var spots: Array[Vector2] = []
	var sharing: Dictionary[Vector2, Array] = {}
	for bead: Dictionary in TitleStage.beads_after(TitleStage.merged(made), TitleStage.still_step(made), TitleStage.STILL_PART):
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
			_still_beads.append({
				"at": spot * _cell + (slot["offset"] as Vector2),
				"radius": Particle.radius_for(density, _look) * fit,
				"type": int(ghost["type"]), "density": density, "state": int(ghost["state"]),
				"dir": ghost["dir"] as Vector2i, "digit": bool(slot["digit"]),
			})


func _draw_still() -> void:
	for bead: Dictionary in _still_beads:
		var density: int = bead["density"]
		Particle.draw_icon(
			_still, bead["at"], bead["radius"], bead["type"], bead["state"],
			str(density) if bool(bead["digit"]) else "", 1.0, false, Vector2(bead["dir"] as Vector2i))


# ----------------------------------------------------------------------------
# The stream and the labels
# ----------------------------------------------------------------------------

func _draw() -> void:
	if _band.is_empty():
		return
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
## scale `scale`; the title screen does not take a band whose labels would
## overlap (entry menu plan T6).
static func labels_fit(cell: float, scale: float) -> bool:
	var px: int = TitleLayout.label_px(scale)
	var face: Font = label_font()
	var widths: Array[float] = []
	for op: int in TitleStage.ORDER:
		widths.append(face.get_string_size(_label_text(op, true), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + 2.0 * float(UiStyle.SPACE_1))
	for i: int in range(1, widths.size()):
		var apart: float = float(TitleStage.PILL_COLUMNS[i] - TitleStage.PILL_COLUMNS[i - 1]) * cell
		if 0.5 * (widths[i - 1] + widths[i]) > apart - float(UiStyle.SPACE_1):
			return false
	return true


# Signed labels fit when each, with its plate, is narrower than the room
# between two pills (two cells, less a gap).
static func _signed_labels_fit(cell: float, scale: float) -> bool:
	var px: int = TitleLayout.label_px(scale)
	var face: Font = label_font()
	var room: float = 2.0 * cell - float(UiStyle.SPACE_2)
	for op: int in TitleStage.ORDER:
		var width: float = face.get_string_size(_label_text(op, false), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + 2.0 * float(UiStyle.SPACE_1)
		if width > room:
			return false
	return true
