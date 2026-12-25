extends Control
## The picture of a tutorial step (spec 15.10; audit design 2026-12-22,
## section C): a miniature grid on which a resolved demo
## (src/systems/tutorial_demo.gd) is REPLAYED with the board's own visuals -
## grid_cell.gd cells, operator_view.gd tiles, particle.gd particles and the
## particle_spawner.gd effects - plus an entropy_gauge.gd when the demo has
## entropy.
##
##     const TutorialStage := preload("res://src/ui/tutorial_stage.gd")
##     stage.phone = true                     # held upright or sideways
##     stage.measure(run, Vector2(362, 300))  # {cell, height, width} of it
##     stage.show_run(run, true, 0.8, kinds, before)   # animated
##     stage.show_run(run, false)             # the still picture at once
##     stage.show_control(&"pulse", "Pulse")  # a small picture of a control
##
## SIZE. The player asks measure() how large a cell a box gives, gives the
## stage that box, and _arrange() puts the picture into it: the largest cell
## whose grid and everything that stands outside it (TutorialPicture.fit())
## fits, at most MAX_CELL, on a phone (`phone`) PHONE_CELL. The gauge stands
## under the grid; on a window that is not a phone it goes to the grid's
## right when that gives clearly bigger cells. Its note (the run's
## gauge_note(), "Chaos 50 to 59: inside the zone") is written when the demo
## is over; its room is kept from the start, and while the demo plays the
## gauge's change ("+20") stands there, so it covers nothing.
## THE GAUGE is the board's own thermometer (entropy_gauge.gd) with its three
## names, in the size it asks for (strip_size()): a lesson never shows a
## second picture of the same thing.
##
## WHERE THINGS STAND is TutorialPicture's work (src/ui/tutorial_picture.gd,
## pure): this file draws its plan. THE FRAME (C5): a line in the operator's
## colour in the gap round the cell of the piece the step is about
## (TutorialPicture.subjects()), as strong as its word in the caption
## (`frame_level`); while the demo plays it shows only where such a piece
## stands. ONE VERDICT (C6): the tick, the cross or the board's own arc for
## too many. Nothing else is framed.
##
## ANIMATED: for every pulse of the demo the shown plan actions happen one by
## one (a tap ring on the cell, then the operator appears, turns or moves),
## then the turn's event log is replayed step by step exactly like the board
## does. `cue_reached` fires when the moment the caption waits for has been
## shown. When everything has played the stage settles on the static
## illustration and emits `finished`. What was just done keeps its mark until
## the next thing happens, and stays in the still picture: a turned piece has
## a small turning arrow on its corner, a moved or removed one a dashed
## outline where it stood, a placed one its frame.
##
## THE REPLAY LOOP is src/particles/log_replay.gd (LogReplay), shared with
## the title's stage (entry-menu plan T4a): it moves, lines up, lands and
## restacks the particles of each cascade step and drives the board's
## ReplayLooks (src/particles/replay_looks.gd). This stage owns the time (its
## queue) and drives the replay: the first "step" entry of a beat begin()s it
## with that beat's TurnResult, each "step" entry start_step()s its step and
## advance_step()s it every frame, the "marks" entry after a beat's last step
## is the replay's tail (begin_tail() / advance_tail(): the looks run on from
## the end of the last step, so a window still open eases to its end and is
## never cut), and feed() writes the looks every frame after the queue moved
## on, so a window crosses from one step entry into the next. finish() comes
## at the next beat's "plan" entry, in _show_final() and in _stop().
##
## WHAT OPERATORS SHOW (spec 15.33, particles plan T9): as on the board, the
## beads themselves show what an operator does (into the glass under its
## sign, the digit that counts, the peel, the fan), its own light plays (at
## the landing, lead 0: the stage has no ReplayLightPlan, so the light
## starts AT the landing, as its pill's does, and peaks half a second later)
## and a Tide leaves its ghost or skin. Nothing of it is copied here. What
## the stage adds lives in the replay's callbacks: the spawn sparkle, the
## collector's count and flash, the "lost" mark and the refused edge, the
## operator's pill light and floating word, the combo ring, the gauge, and
## the cue.
## The settled picture and reduced motion show none of it (the words do);
## a light or remains still lit when the picture settles falls on its own
## (_show_final() clears the particles without `effects_too`).
## The word of each act ("merge", "9 at most: 3 lost"), "lost" and a combo's name
## come up in the place the still picture of that wave gives them, and stay
## where they are (_say()): they cover no piece and no bead that rests.
##
## STATIC (reduced motion, or finish()): TutorialDemo.Frame drawn as one
## picture - the operators, a dotted path with arrow heads where particles
## went, one drawing of each particle on its way (those on one spot on
## their travel line, StackLine, as in the animation), a word next to every
## operator that acted, the Observers' verdicts, a cross with "lost" where
## particles were lost, a combo's name on a line of its own, and the gauge
## at its final value with "inside / outside the zone" written out. A waiting
## Observer whose number went up has the numbers it asked for beside it
## (oldest first: 2 > 3 > 2), so reduced motion and a skip show what came and
## went too (spec 15.29).
##
## WAITING (spec 15.29): a waiting Observer's marks and need change after
## each wave's replay (the "marks" entry of the queue), never mid-cascade, as
## on the board; the settled picture shows them as the last beat left them,
## plus the numbers asked for on the way (see STATIC).
##
## Nothing here decides a rule: every number and every movement comes from
## the TurnResult. The stage never takes input or focus.

## The moment the second part of the caption waits for has been shown.
signal cue_reached()
## The animation is over; the static illustration is showing.
signal finished()

const GameTypes := preload("res://src/systems/game_types.gd")
const ParCount := preload("res://src/systems/par_count.gd")
const Names := preload("res://src/systems/names.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")
const TutorialDemo := preload("res://src/systems/tutorial_demo.gd")
const TutorialPicture := preload("res://src/ui/tutorial_picture.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const BoardMarks := preload("res://src/ui/board_marks.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const Particle := preload("res://src/particles/particle.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const StreamPaths := preload("res://src/main/stream_paths.gd")
const ObserverRing := preload("res://src/grid/observer_ring.gd")
const LogReplay := preload("res://src/particles/log_replay.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const PillColors := preload("res://src/ui/look/pill_colors.gd")
const EntropyGauge := preload("res://src/ui/entropy_gauge.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")
const StepProgress := preload("res://src/ui/step_progress.gd")
const I18n := preload("res://src/systems/i18n.gd")
const GRID_CELL_SCENE: PackedScene = preload("res://src/grid/grid_cell.tscn")

## Seconds per cascade step (slower than the board: this is for reading).
const STEP_SECONDS: float = 0.55
## Part of a step spent sliding; the rest shows what happened on arrival.
const MOVE_FRACTION: float = LogReplay.MOVE_FRACTION
const TAP_SECONDS: float = 0.45
const ACTION_SECONDS: float = 0.6
const BEAT_PAUSE: float = 0.55
const SETTLE_SECONDS: float = 0.35
const MIN_CELL: float = 18.0
const MAX_CELL: float = 116.0
## The largest cell on a phone: more would only push the words away.
const PHONE_CELL: float = 72.0
const NO_CELL: Vector2i = Vector2i(-1, -1)
## Free pixels between the picture and the gauge under or beside it.
const GAUGE_GAP: float = 8.0
## The sentence under the gauge at font scale 1.0. On a phone it gets
## smaller before the cells are smaller than NOTE_CELL.
const NOTE_PX: int = 15
const NOTE_CELL: float = 44.0
const SIDE_GAP: float = 16.0
## The gauge beside the grid must make the cells this much larger, and takes
## at most this share of the width.
const SIDE_GAIN: float = 1.25
const SIDE_SHARE: float = 0.4
## The least width of the gauge where the window is no phone's.
const GAUGE_LEAST: float = 260.0
## THE FRAME: its line as a share of the gap between two glasses, in pixels
## at least and at most (high contrast: one more).
const FRAME_SHARE: float = 0.86
const FRAME_LEAST: float = 2.0
const FRAME_MOST: float = 3.5
## The least side of an icon in the small picture of a control, and the wave
## readout's shape in such sides.
const ICON_LEAST: float = 28.0
const WAVE_ICON: Vector2 = Vector2(2.4, 0.6)
## The names of the controls in show_control()'s small pictures: the words
## the controls themselves carry. The gauge needs none (its three names).
const CONTROL_NAMES: Dictionary[StringName, String] = {
	&"tray": "Piece tray",
	&"wave": "Next wave",
	&"pulse": "Pulse",
	&"score": "Score",
	&"hint": "Hint",
	&"rewind": "Rewind",
	&"pieces": "Pieces",
}
## The counts in the small picture of the piece count (ParChip).
const PIECES_USED: int = 1
const PIECES_BEST: int = 1

var _run: TutorialDemo = null
var _grid_size: Vector2i = Vector2i.ZERO
var _cell: float = 48.0
var _origin: Vector2 = Vector2.ZERO
## Where the last _layout() put things (_arrange()), and the arrangements
## kept by run and box, and the rooms by run (TutorialPicture.fit()), until
## the theme changes.
var _at: Dictionary = {}
var _arranged: Dictionary = {}
var _rooms: Dictionary[int, Dictionary] = {}
## _note_form() by its text and width, until the look changes.
var _notes: Dictionary[String, Dictionary] = {}
## TutorialPicture.plan() of a beat at _cell, by beat.
var _plans: Dictionary[int, Dictionary] = {}
## THE FRAME: TutorialPicture.subjects() of the run.
var _subjects: Array[Dictionary] = []
## The control of show_control() and the operator types its tray shows.
var _control: StringName = &""
var _control_types: Array[int] = []

var _board: Control = null
var _cells_root: Control = null
var _ways: Control = null
var _ops_root: Control = null
var _particles: ParticleSpawner = null
var _top: Control = null
var _gauge: EntropyGauge = null
var _note: Label = null
var _cells: Dictionary[Vector2i, GridCell] = {}
var _views: Dictionary[Vector2i, OperatorView] = {}

# Playback.
var _playing: bool = false
var _queue: Array[Dictionary] = []
var _entry: Dictionary = {}
var _entry_t: float = 0.0
var _cue_done: bool = true
# THE REPLAY LOOP: plays the beat's TurnResult on _particles (made in _ready()).
var _replay: LogReplay = null
var _delivered: PackedInt32Array = PackedInt32Array()
var _chaos_shown: float = 0.0
var _taps: Array[Dictionary] = []
## The plan action that was just shown ({op, cell, from}); its mark stays
## until the next thing happens.
var _action_mark: Dictionary = {}
## The animation's words on screen: [{text, rect (board pixels), px, color,
## age, life}].
var _said: Array[Dictionary] = []

## Held upright or sideways: cells of at most PHONE_CELL and a gauge as wide
## as the picture's box.
var phone: bool = false:
	set(value):
		if phone != value:
			phone = value
			_forget_sizes()
			_layout()

## How visible the frame of the caption's word `kind` is (0 to 1; `nth`
## counts the words of one kind), so the frame comes with its word:
## func(kind: StringName, nth: int) -> float. Without it: whole.
var frame_level: Callable = Callable()

# The static illustration (null while the animation runs).
var _frame: TutorialDemo.Frame = null
var _frame_alpha: float = 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_process(false)


func _ready() -> void:
	_board = _plain("Board")
	add_child(_board)
	_cells_root = _plain("Cells")
	_board.add_child(_cells_root)
	# Under the operators: the frame, the ways, what was moved or removed.
	_ways = _plain("Ways")
	_ways.draw.connect(_draw_ways)
	_board.add_child(_ways)
	_ops_root = _plain("Pieces")
	_board.add_child(_ops_root)
	_particles = ParticleSpawner.new()
	_particles.name = "Particles"
	_particles.sign_lit = _sign_lit
	_board.add_child(_particles)
	_replay = LogReplay.new(_particles, STEP_SECONDS, MOVE_FRACTION)
	_replay.on_spawn = _on_spawn
	_replay.on_collect = _on_collect
	_replay.on_lost = _on_lost
	_replay.lost_spot = _lost_spot
	_replay.on_operate = _on_operate
	_replay.on_combo = _on_combo
	_replay.on_entropy = _on_entropy
	_replay.on_landed = _on_landed
	_top = _plain("Top")
	_top.draw.connect(_draw_top)
	_board.add_child(_top)
	_gauge = EntropyGauge.new()
	_gauge.name = "Gauge"
	_gauge.focus_mode = Control.FOCUS_NONE
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge.visible = false
	add_child(_gauge)
	_note = ThemePalette.make_label("", 15)
	_note.name = "GaugeNote"
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_note.visible = false
	add_child(_note)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _board != null:
		_layout()


# ----------------------------------------------------------------------------
# Public API
# ----------------------------------------------------------------------------

## Shows a resolved demo. With `animate` it is replayed after `lead` seconds
## (time for the first words of the caption); without, the static
## illustration is shown at once and no signal is emitted. `kinds`: the marks
## of the shown caption, one per word (TutorialPicture.caption_kinds());
## `before`: the demo of the step before, or null. They say which pieces get
## a frame.
func show_run(run: TutorialDemo, animate: bool, lead: float = 0.5, kinds: Array[StringName] = [], before: TutorialDemo = null) -> void:
	_stop()
	_control = &""
	_run = run
	_subjects.clear()
	_build()
	if run != null and run.level != null and not run.beats.is_empty():
		_subjects = TutorialPicture.subjects(run, -1, kinds, before)
	_layout()
	if run == null or run.beats.is_empty():
		return
	if not animate:
		_show_final()
		return
	_begin_playback(lead)


## A step without a demo whose control has no room beside the card: a small
## picture of it, its icon with its name (`point`: one of
## TutorialData.POINT_TARGETS). `types`: the operators the tray offers;
## `entropy`: the level's gauge.
func show_control(point: StringName, types: Array[int] = [], entropy: EntropyManager = null) -> void:
	_stop()
	_run = null
	_subjects.clear()
	_build()
	_control = point
	_control_types = types.duplicate()
	if _control_types.is_empty():
		_control_types.assign(range(GameTypes.OP_TYPE_KEYS.size()))
	if point == &"gauge":
		_gauge.configure(entropy if entropy != null else EntropyManager.new())
		_gauge.visible = true
	_layout()
	queue_redraw()


## Empties the stage.
func clear() -> void:
	show_control(&"")


## The control whose small picture is shown (&"": none).
func shown_control() -> StringName:
	return _control


## True while the animation is running.
func is_playing() -> bool:
	return _playing


## Jumps to the static illustration. Emits cue_reached (when the cue has not
## been shown yet) and finished. Does nothing when nothing is playing.
func finish() -> void:
	if not _playing:
		return
	_playing = false
	_queue.clear()
	_entry = {}
	_said.clear()
	set_process(false)
	_show_final()
	if not _cue_done:
		_cue_done = true
		cue_reached.emit()
	finished.emit()


## True when the static illustration is showing.
func is_static() -> bool:
	return _frame != null and not _playing


## The demo being shown, or null.
func current_run() -> TutorialDemo:
	return _run


## Number of particles on the stage right now (only during the animation).
func particle_count() -> int:
	return _particles.count() if _particles != null else 0


## The side of a grid cell now, in pixels.
func cell_size() -> float:
	return _cell


## The grid's top left corner on the stage: the positions of picture_plan(),
## said() and frames() are measured from it.
func board_origin() -> Vector2:
	return _origin


## The plan of the still picture as it is drawn (TutorialPicture.plan() of
## the last beat; {} with no demo).
func picture_plan() -> Dictionary:
	return _plan_of(-1)


## The words of the animation on screen now: [{text, rect, px, ...}].
func said() -> Array[Dictionary]:
	return _said


## THE FRAME: the frames on screen now, [{cell, type, kind, nth, rect (the
## middle of the line), width, level}].
func frames() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _run == null:
		return out
	var gap: float = _cell * GridCell.GLASS_INSET
	var width: float = clampf(gap * FRAME_SHARE, FRAME_LEAST, FRAME_MOST) + (1.0 if UiStyle.high_contrast() else 0.0)
	for subject: Dictionary in _subjects:
		var cell: Vector2i = subject["cell"]
		var view: OperatorView = _views.get(cell)
		if view == null or view.op_type != int(subject["type"]):
			continue
		var level: float = 1.0
		if frame_level.is_valid():
			level = clampf(float(frame_level.call(subject["kind"], subject["nth"])), 0.0, 1.0)
		if level <= 0.0:
			continue
		var frame: Dictionary = subject.duplicate()
		frame["rect"] = Rect2(Vector2(cell) * _cell, Vector2(_cell, _cell)).grow(-maxf(gap * 0.5, width * 0.5 + 0.2))
		frame["width"] = width
		frame["level"] = level
		out.append(frame)
	return out


## Draws the frames again (their words are coming up).
func refresh_frames() -> void:
	if _ways != null and not _subjects.is_empty():
		_ways.queue_redraw()


## Screen rectangles of what the caption's `nth` word of an emphasis kind
## names: the framed operators of that type (one word may name two: "with two
## Kin"), a source of that colour, a wall, a source, a collector, or the
## gauge. `now`: only what shows already, not an operator the animation has
## still to place or one whose word is not up yet.
func places_of(kind: StringName, nth: int = 0, now: bool = false) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _run == null or _board == null:
		return out
	if GameTypes.OP_TYPE_KEYS.has(String(kind)):
		for subject: Dictionary in (frames() if now else _subjects):
			if subject["kind"] == kind and subject["nth"] == nth:
				out.append(_cell_rect(subject["cell"]))
		return out
	var particle_type: int = GameTypes.PARTICLE_TYPE_KEYS.find(String(kind))
	var wanted_kind: int = -1
	match kind:
		&"wall":
			wanted_kind = GameTypes.CellKind.WALL
		&"source":
			wanted_kind = GameTypes.CellKind.SOURCE
		&"collector":
			wanted_kind = GameTypes.CellKind.COLLECTOR
		&"chaos", &"order", &"gauge":
			if _gauge.visible:
				out.append(_gauge.get_global_rect())
			return out
	for pos: Vector2i in _sorted(_cells.keys()):
		var cell: GridCell = _cells[pos]
		var is_type: bool = particle_type >= 0 and cell.kind == GameTypes.CellKind.SOURCE and cell.source_type == particle_type
		if is_type or (wanted_kind >= 0 and cell.kind == wanted_kind):
			out.append(cell.get_global_rect())
			return out
	return out


func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(_board.get_global_transform() * (Vector2(cell) * _cell), Vector2(_cell, _cell))


## For the pointer lines of a wide window, which are planned once for the
## picture at rest, so that none comes and goes while it plays: the boxes of
## its words and numbers, in the stage's pixels.
func word_boxes() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _run == null or _board == null or not _board.visible:
		return out
	var plan: Dictionary = picture_plan()
	for bead: Dictionary in plan["beads"]:
		if (bead["count_rect"] as Rect2).has_area():
			out.append(_on_stage(bead["count_rect"]))
	for list: String in ["labels", "combos", "trails"]:
		for entry: Dictionary in plan[list]:
			out.append(_on_stage(entry["rect"]))
	# Not the gauge's sentence: it is the lowest line, and written at the end.
	for part: Dictionary in drawn_parts():
		if part["is"] == &"gauge_name":
			out.append(part["rect"])
	return out


## The boxes of everything that stands on the board of the picture at rest
## (TutorialPicture.piece_rects()), in the stage's pixels.
func piece_boxes() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _run == null or _board == null or not _board.visible:
		return out
	for piece: Rect2 in TutorialPicture.piece_rects(_run, -1, _cell):
		out.append(_on_stage(piece))
	return out


func _on_stage(rect: Rect2) -> Rect2:
	return Rect2(rect.position + _origin, rect.size)


## Everything on the stage with its place, in the stage's pixels: [{is, rect}]
## (`is`: &"grid", &"bead", &"count", &"label", &"cross", &"combo", &"trail",
## &"gauge", &"gauge_name", &"note", &"control", &"control_name").
func drawn_parts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _control != &"":
		out.append_array(_control_parts())
	if _run != null and _board != null and _board.visible:
		out.append({"is": &"grid", "rect": Rect2(_origin, Vector2(_grid_size) * _cell)})
		if _frame != null:
			var plan: Dictionary = picture_plan()
			for bead: Dictionary in plan["beads"]:
				var radius: float = bead["radius"]
				out.append({"is": &"bead", "rect": Rect2((bead["at"] as Vector2) - Vector2(radius, radius), Vector2(radius, radius) * 2.0)})
				if (bead["count_rect"] as Rect2).has_area():
					out.append({"is": &"count", "rect": bead["count_rect"]})
			for mark: Dictionary in plan["lost"]:
				var arm: float = mark["arm"]
				out.append({"is": &"cross", "rect": Rect2((mark["at"] as Vector2) - Vector2(arm, arm), Vector2(arm, arm) * 2.0)})
			for move: Dictionary in plan["moves"]:
				for point: Vector2 in move["points"]:
					out.append({"is": &"arrow", "rect": Rect2(point - Vector2(1.5, 1.5), Vector2(3.0, 3.0))})
			for list: Array in [["labels", &"label"], ["combos", &"combo"], ["trails", &"trail"]]:
				for entry: Dictionary in plan[list[0]]:
					out.append({"is": list[1], "rect": entry["rect"]})
			for index: int in range(1, out.size()):
				out[index]["rect"] = Rect2((out[index]["rect"] as Rect2).position + _origin, (out[index]["rect"] as Rect2).size)
		if _gauge.visible and not _note.text.is_empty():
			out.append({"is": &"note", "rect": Rect2(_note.position, _note.size)})
	if _gauge != null and _gauge.visible:
		out.append({"is": &"gauge", "rect": Rect2(_gauge.position, _gauge.size)})
		for name_rect: Rect2 in _gauge.name_rects():
			out.append({"is": &"gauge_name", "rect": Rect2(_gauge.position + name_rect.position, name_rect.size)})
	return out


## Re-reads font scale, contrast and colours.
func refresh_theme() -> void:
	if _board == null:
		return
	ThemePalette.restyle_tree(_note)
	_forget_sizes()
	_gauge.apply_theme()
	_particles.refresh_style()
	for pos: Vector2i in _cells:
		_cells[pos].queue_redraw()
	for pos: Vector2i in _views:
		_views[pos].queue_redraw()
	_layout()
	queue_redraw()


# ----------------------------------------------------------------------------
# Building
# ----------------------------------------------------------------------------

static func _plain(node_name: String) -> Control:
	var node: Control = Control.new()
	node.name = node_name
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.focus_mode = Control.FOCUS_NONE
	return node


static func _sorted(keys: Array) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for key: Vector2i in keys:
		cells.append(key)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return cells


func _stop() -> void:
	_playing = false
	_queue.clear()
	_entry = {}
	_entry_t = 0.0
	_cue_done = true
	_end_looks()
	_taps.clear()
	_said.clear()
	_action_mark = {}
	_frame = null
	_frame_alpha = 1.0
	set_process(false)


func _build() -> void:
	if _board == null:
		return
	for pos: Vector2i in _cells:
		var old_cell: GridCell = _cells[pos]
		_cells_root.remove_child(old_cell)
		old_cell.queue_free()
	_cells.clear()
	for pos: Vector2i in _views:
		var old_view: OperatorView = _views[pos]
		_ops_root.remove_child(old_view)
		old_view.queue_free()
	_views.clear()
	_particles.clear(true)
	_gauge.visible = false
	_note.visible = false
	_note.text = ""
	_grid_size = Vector2i.ZERO
	_at = {}
	_plans.clear()
	_board.visible = _run != null and _run.level != null
	_redraw_board()
	queue_redraw()
	if not _board.visible:
		return
	var level: LevelData = _run.level
	_grid_size = level.grid_size
	for y: int in _grid_size.y:
		for x: int in _grid_size.x:
			var pos: Vector2i = Vector2i(x, y)
			var cell: GridCell = GRID_CELL_SCENE.instantiate() as GridCell
			cell.configure(pos)
			# A picture, not a control: the real grid keeps the keyboard cursor.
			cell.focus_mode = Control.FOCUS_NONE
			_cells_root.add_child(cell)
			_cells[pos] = cell
	for wall: Vector2i in level.walls:
		_cells[wall].set_wall()
	for source: LevelData.SourceDef in level.sources:
		_cells[source.pos].set_source(source.index, source.type, source.dir, source.density)
	for collector: LevelData.CollectorDef in level.collectors:
		_cells[collector.pos].set_collector(collector.index, collector.accepts, collector.required)
	if _has_gauge(_run):
		_gauge.configure(_run.entropy)
		_gauge.visible = true
		_note.visible = true
	_delivered = PackedInt32Array()
	_delivered.resize(level.collectors.size())
	_delivered.fill(0)
	if not _run.beats.is_empty():
		_show_plan(_run.beats[0])


## The layers the stage draws itself.
func _redraw_board() -> void:
	_ways.queue_redraw()
	_top.queue_redraw()


static func _has_gauge(run: TutorialDemo) -> bool:
	return run != null and run.entropy_enabled and run.entropy != null


# ----------------------------------------------------------------------------
# Layout
# ----------------------------------------------------------------------------

## The picture of `run` in a box of `box` px, before anything is shown:
## {cell, height (of all of it: grid, words, gauge and note), width (what it
## needs of the box's: a box this narrow shows the same picture), fits}.
func measure(run: TutorialDemo, box: Vector2) -> Dictionary:
	var at: Dictionary = _arrange(run, box)
	var width: float = (at["room"] as Rect2).size.x
	if at["beside"]:
		width = box.x
	elif _has_gauge(run):
		var note_px: int = at["note_px"]
		var note: float = ThemePalette.font().get_string_size(run.gauge_note(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, note_px).x + 2.0
		width = maxf(width, maxf(_gauge_least(box.x), note if int(at["note_lines"]) == 1 else box.x))
	return {"cell": at["cell"], "height": at["height"], "width": minf(ceilf(width), box.x), "fits": at["fits"]}


func _forget_sizes() -> void:
	_arranged.clear()
	_rooms.clear()
	_notes.clear()


## Where everything goes in a box of `box` px: {cell, fits, room (Rect2 round
## the picture, TutorialPicture.room_of()), beside (the gauge stands right of
## the grid), gauge (its size), note (its box's size), note_px, note_lines,
## height}.
func _arrange(run: TutorialDemo, box: Vector2) -> Dictionary:
	var key: String = "%d|%.1f|%.1f" % [run.get_instance_id(), box.x, box.y]
	if _arranged.has(key):
		return _arranged[key]
	var cap: float = PHONE_CELL if phone else MAX_CELL
	if not _rooms.has(run.get_instance_id()):
		_rooms[run.get_instance_id()] = {}
	var rooms: Dictionary = _rooms[run.get_instance_id()]
	var out: Dictionary = {"beside": false, "gauge": Vector2.ZERO, "note": Vector2.ZERO, "note_px": 0, "note_lines": 0}
	if not _has_gauge(run):
		var best: Dictionary = TutorialPicture.fit(run, box, cap, MIN_CELL, rooms)
		out["cell"] = best["cell"]
		out["fits"] = best["fits"]
		out["room"] = best["room"]
		out["height"] = (best["room"] as Rect2).size.y
	else:
		var tall: float = _gauge.strip_size(box.x).y
		var text: String = run.gauge_note()
		var note: Dictionary = _note_form(text, box.x)
		var block: float = GAUGE_GAP + tall + 2.0 + float(note["height"])
		var best: Dictionary = TutorialPicture.fit(run, Vector2(box.x, box.y - block), cap, MIN_CELL, rooms)
		# A large sentence gives way before the cells do: to one line, then to
		# its size at font scale 1.0.
		for most: int in ([ThemePalette.font_size(NOTE_PX), NOTE_PX] if phone else []) as Array[int]:
			if float(best["cell"]) >= NOTE_CELL and bool(best["fits"]):
				break
			var short: Dictionary = _note_form(text, box.x, most)
			var less: float = block - float(note["height"]) + float(short["height"])
			var larger: Dictionary = TutorialPicture.fit(run, Vector2(box.x, box.y - less), cap, MIN_CELL, rooms)
			if float(larger["cell"]) > float(best["cell"]) or (bool(larger["fits"]) and not bool(best["fits"])):
				note = short
				block = less
				best = larger
		out["cell"] = best["cell"]
		out["fits"] = best["fits"]
		out["room"] = best["room"]
		out["note"] = Vector2(box.x, note["height"])
		out["note_px"] = note["px"]
		out["note_lines"] = note["lines"]
		out["gauge"] = Vector2(_gauge_width(float(best["cell"]) * float(run.level.grid_size.x), box.x), tall)
		out["height"] = (best["room"] as Rect2).size.y + block
		if not phone:
			var side: Dictionary = _beside(run, box, cap, text)
			if not side.is_empty() and (float(side["cell"]) > float(out["cell"]) * SIDE_GAIN or (not bool(best["fits"]) and float(side["cell"]) > MIN_CELL)):
				out = side
	if _arranged.size() > 64:
		_arranged.clear()
	_arranged[key] = out
	return out


## _arrange() with the gauge to the right of the grid, or {} when the gauge
## and its note do not fit the height there. The note starts at the gauge's
## left edge and may run on to the box's right edge.
func _beside(run: TutorialDemo, box: Vector2, cap: float, text: String) -> Dictionary:
	var share_width: float = minf(maxf(GAUGE_LEAST, box.x * SIDE_SHARE), box.x)
	var gauge_width: float = _gauge_least(share_width)
	var tall: float = _gauge.strip_size(gauge_width).y
	var most: Dictionary = TutorialPicture.fit(run, Vector2(box.x - gauge_width - SIDE_GAP, box.y), cap, MIN_CELL, _rooms[run.get_instance_id()])
	if not bool(most["fits"]):
		return {}
	# Smaller cells leave the note more room.
	for share: float in [1.0, 0.85, 0.7]:
		var cell: float = maxf(MIN_CELL, floorf(float(most["cell"]) * share))
		var room: Rect2 = most["room"] if share == 1.0 else TutorialPicture.room_of(run, cell, box.x - gauge_width - SIDE_GAP)
		var free: float = maxf(0.0, floorf((box.x - room.size.x - SIDE_GAP - gauge_width) * 0.5))
		var note: Dictionary = _note_form(text, gauge_width + free)
		if tall + 2.0 + float(note["height"]) <= box.y:
			return {
				"beside": true, "cell": cell, "fits": true, "room": room, "gauge": Vector2(gauge_width, tall),
				"note": Vector2(gauge_width + free, note["height"]), "note_px": note["px"], "note_lines": note["lines"],
				"height": maxf(room.size.y, tall + 2.0 + float(note["height"])),
			}
	return {}


func _layout() -> void:
	if _board == null:
		return
	if _control != &"":
		_layout_control()
		return
	if _grid_size.x <= 0 or _grid_size.y <= 0 or size.x < 1.0 or size.y < 1.0:
		return
	_at = _arrange(_run, size)
	_plans.clear()
	_cell = _at["cell"]
	var room: Rect2 = _at["room"]
	var gauge_box: Vector2 = _at["gauge"]
	var beside: bool = _at["beside"]
	var top: float = maxf(0.0, (size.y - float(_at["height"])) * 0.5)
	if beside:
		# Centred as a group: the grid with what stands round it, the gauge.
		var left: float = maxf(0.0, (size.x - room.size.x - SIDE_GAP - gauge_box.x) * 0.5)
		_origin = (Vector2(left, top + (float(_at["height"]) - room.size.y) * 0.5) - room.position).floor()
	else:
		# The grid stands in the middle; what sticks out on one side (a cross)
		# moves it only when it has to.
		var x: float = clampf((size.x - float(_grid_size.x) * _cell) * 0.5, -room.position.x, maxf(-room.position.x, size.x - room.end.x))
		_origin = Vector2(x, top - room.position.y).floor()
	var pixels: Vector2 = Vector2(_grid_size) * _cell
	_board.position = _origin
	_board.size = pixels
	for layer: Control in [_cells_root, _ways, _ops_root, _top]:
		layer.position = Vector2.ZERO
		layer.size = pixels
	for pos: Vector2i in _cells:
		var cell: GridCell = _cells[pos]
		cell.position = Vector2(pos) * _cell
		cell.size = Vector2(_cell, _cell)
		cell.queue_redraw()
	for pos: Vector2i in _views:
		_place_view(_views[pos])
	_particles.set_cell_size(_cell)
	if _gauge.visible:
		var note_box: Vector2 = _at["note"]
		if beside:
			var height: float = gauge_box.y + 2.0 + note_box.y
			_gauge.position = Vector2(_origin.x + room.end.x + SIDE_GAP, (size.y - height) * 0.5).floor()
		else:
			_gauge.position = Vector2((size.x - gauge_box.x) * 0.5, _origin.y + room.end.y + GAUGE_GAP).floor()
		_gauge.size = gauge_box
		_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if beside else HORIZONTAL_ALIGNMENT_CENTER
		_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if int(_at["note_lines"]) > 1 else TextServer.AUTOWRAP_OFF
		_note.position = Vector2(_gauge.position.x if beside else 0.0, _gauge.position.y + gauge_box.y + 2.0)
		_note.add_theme_font_size_override(&"font_size", int(_at["note_px"]))
		_note.update_minimum_size()
		_set_note_size(note_box)
	_redraw_board()
	queue_redraw()


## Gives the note its box. A wrapping Label measures its least height at
## the width it had, so the width is set first and the height after it
## (else a note that wrapped in a narrower box keeps that box's height).
func _set_note_size(box: Vector2) -> void:
	_note.size = Vector2(box.x, 0.0)
	_note.update_minimum_size()
	_note.size = box


## How the note `text` stands in `width` px: {px, lines, height}. One line at
## its own size or a little smaller, else two lines, else as small as the
## text floor allows. With `most`: one line at that size at most, however
## small, and two only where the text floor does not fit one.
func _note_form(text: String, width: float, most: int = 0) -> Dictionary:
	var key: String = "%d|%.1f|%s" % [most, width, text]
	if not _notes.has(key):
		_notes[key] = _lay_note(text, width, most)
	return _notes[key]


func _lay_note(text: String, width: float, most: int) -> Dictionary:
	var base: int = most if most > 0 else ThemePalette.font_size(NOTE_PX)
	var floors: Array[int] = [UiStyle.MIN_TEXT_PX]
	if most == 0:
		floors.push_front(maxi(UiStyle.MIN_TEXT_PX, floori(float(base) * 0.8)))
	var px: int = base
	var lines: int = 1
	if not text.is_empty() and width > 0.0:
		var found: bool = false
		for least: int in floors:
			for allowed: int in [1, 2]:
				px = base
				while px >= least and not found:
					lines = _lines_of(text, px, width)
					if lines <= allowed:
						found = true
						break
					px -= 1
				if found:
					break
			if found:
				break
		if not found:
			px = UiStyle.MIN_TEXT_PX
			lines = _lines_of(text, px, width)
	return {"px": px, "lines": lines, "height": ceilf(float(px) * 1.5 * float(lines))}


## How many lines `text` takes at `px` in `width` (as the Label wraps it,
## AUTOWRAP_WORD_SMART).
func _lines_of(text: String, px: int, width: float) -> int:
	var face: Font = _note.get_theme_font(&"font")
	if face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x <= width:
		return 1
	var wrapped: Vector2 = face.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, px, -1,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
	return maxi(1, roundi(wrapped.y / face.get_height(px)))


## The gauge's width under a grid of `grid_width` px: the box's on a phone,
## else the grid's, never narrower than its names.
func _gauge_width(grid_width: float, width: float) -> float:
	return width if phone else clampf(grid_width, _gauge_least(width), width)


## The least width of the gauge in `width` px at the type that fits there
## (its height is the same from there up to `width`).
func _gauge_least(width: float) -> float:
	var least: float = _gauge.strip_size(width).x
	return least if phone else clampf(GAUGE_LEAST, least, width)


# ----------------------------------------------------------------------------
# A control's small picture
# ----------------------------------------------------------------------------

## The room the small picture of control `point` needs in `width` px.
func control_size(point: StringName, width: float) -> Vector2:
	if point == &"":
		return Vector2.ZERO
	if point == &"gauge":
		var wide: float = maxf(width, EntropyGauge.least_width())
		return Vector2(wide, _gauge.strip_size(wide).y)
	var name_box: Vector2 = _control_name_box(point, width)
	var icon: Vector2 = _control_icon_box(point, width)
	return Vector2(maxf(name_box.x, icon.x), icon.y + 4.0 + name_box.y).ceil()


static func _control_name(point: StringName) -> String:
	if point == &"collectors":
		return Names.OBSERVERS
	return I18n.t(CONTROL_NAMES[point]) if CONTROL_NAMES.has(point) else ""


## The box of the control's name, at a size that fits `width`.
static func _control_name_box(point: StringName, width: float) -> Vector2:
	var px: int = _control_name_px(point, width)
	return Vector2(ceilf(ThemePalette.font().get_string_size(_control_name(point), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x), ceilf(float(px) * 1.3))


static func _control_name_px(point: StringName, width: float) -> int:
	var px: int = ThemePalette.font_size(16)
	while px > UiStyle.MIN_TEXT_PX and ThemePalette.font().get_string_size(_control_name(point), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x > width:
		px -= 1
	return px


## The box of the control's icon in `width` px: it follows the font scale and
## gets smaller for a narrow box, down to ICON_LEAST (then it is wider than
## `width`, and the card has no room for it).
func _control_icon_box(point: StringName, width: float) -> Vector2:
	var side: float = float(UiStyle.px(36))
	if point == &"tray":
		var count: int = maxi(1, _control_types.size())
		side = clampf((width - 6.0 * float(count - 1)) / float(count), ICON_LEAST, side * 1.2)
		return Vector2(side * float(count) + 6.0 * float(count - 1), side)
	if point == &"wave":
		return WAVE_ICON * clampf(width / WAVE_ICON.x, ICON_LEAST, side)
	if point == &"pieces":
		return _pieces_box(_pieces_px(width))
	side = clampf(width, ICON_LEAST, side)
	return Vector2(side, side)


## The piece count is words, so its picture is the words of the board's own
## count (ParCount.chip_text()), as large as `width` lets them be.
static func _pieces_px(width: float) -> int:
	var px: int = ThemePalette.font_size(22)
	while px > UiStyle.MIN_TEXT_PX and _pieces_box(px).x > width:
		px -= 1
	return px


static func _pieces_box(px: int) -> Vector2:
	var text: String = ParCount.chip_text(PIECES_USED, PIECES_BEST)
	return Vector2(ceilf(UiStyle.mono_font(700).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x), ceilf(float(px) * 1.3))


func _layout_control() -> void:
	if _control == &"gauge" and _gauge.visible:
		var tall: float = _gauge.strip_size(size.x).y
		_gauge.position = Vector2(0.0, maxf(0.0, (size.y - tall) * 0.5)).floor()
		_gauge.size = Vector2(size.x, tall)
	queue_redraw()


## The small picture's parts as drawn_parts() gives them.
func _control_parts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _control == &"" or _control == &"gauge":
		return out
	var icon: Vector2 = _control_icon_box(_control, size.x)
	var name_box: Vector2 = _control_name_box(_control, size.x)
	var top: float = maxf(0.0, (size.y - icon.y - 4.0 - name_box.y) * 0.5)
	out.append({"is": &"control", "rect": Rect2(Vector2((size.x - icon.x) * 0.5, top), icon)})
	out.append({"is": &"control_name", "rect": Rect2(Vector2((size.x - name_box.x) * 0.5, top + icon.y + 4.0), name_box)})
	return out


## The control's icon with its name under it, in the ink of the caption's
## marks for a control. No box round it: it is a picture, not a button.
func _draw_control() -> void:
	var parts: Array[Dictionary] = _control_parts()
	if parts.is_empty():
		return
	var box: Rect2 = parts[0]["rect"]
	var ink: Color = UiStyle.color(&"light.solus")
	match _control:
		&"tray":
			var side: float = box.size.y
			for index: int in _control_types.size():
				OperatorView.draw_operator(self, Rect2(box.position + Vector2((side + 6.0) * float(index), 0.0), Vector2(side, side)), _control_types[index], Vector2i.ZERO)
		&"wave":
			# The wave readout's pips, the second one lit.
			var pip: Vector2 = Vector2(box.size.x / 4.0, box.size.y)
			for index: int in 4:
				StepProgress.draw_capsule_pip(self, Rect2(box.position + Vector2(pip.x * float(index), 0.0), pip).grow(-2.0), ink, index == 1)
		&"score":
			var px: int = roundi(box.size.y * 0.7)
			var digits: String = I18n.group_digits(120)
			var face: Font = UiStyle.mono_font(700)
			var wide: float = face.get_string_size(digits, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
			draw_string(face, Vector2(box.get_center().x - wide * 0.5, box.get_center().y + float(px) * 0.35), digits, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, ink)
		&"pieces":
			var words_px: int = _pieces_px(size.x)
			draw_string(UiStyle.mono_font(700), Vector2(box.position.x, box.get_center().y + float(words_px) * 0.35), ParCount.chip_text(PIECES_USED, PIECES_BEST), HORIZONTAL_ALIGNMENT_LEFT, -1.0, words_px, ink)
		&"collectors":
			var radius: float = box.size.y * 0.42
			draw_arc(box.get_center(), radius, 0.0, TAU, 40, ink, maxf(2.0, radius * 0.16), true)
			draw_arc(box.get_center(), radius * 0.45, 0.0, TAU, 28, ink, maxf(1.5, radius * 0.12), true)
		_:
			var id: StringName = &"play" if _control == &"pulse" else _control
			if HudIcons.IDS.has(id):
				HudIcons.draw_icon(self, id, box, ink, HudIcons.stroke_width(box.size.y))
	var name_rect: Rect2 = parts[1]["rect"]
	var size_px: int = _control_name_px(_control, size.x)
	ThemePalette.draw_text_centered(self, name_rect.get_center(), _control_name(_control), size_px, UiStyle.color(&"text.primary"), 0)


func _draw() -> void:
	if _control != &"" and _control != &"gauge":
		_draw_control()


# ----------------------------------------------------------------------------
# The grid's pieces
# ----------------------------------------------------------------------------

func _place_view(view: OperatorView) -> void:
	view.position = Vector2(view.grid_pos) * _cell
	view.size = Vector2(_cell, _cell)
	view.queue_redraw()


func _center(pos: Vector2i) -> Vector2:
	return (Vector2(pos) + Vector2(0.5, 0.5)) * _cell


## Makes the operator tiles match `layout` ([{type, pos, dir}]). `changed`
## is the cell an action just touched: a new tile there fades in.
func _sync_views(layout: Array[Dictionary], changed: Vector2i = NO_CELL) -> void:
	var wanted: Dictionary[Vector2i, Dictionary] = {}
	for entry: Dictionary in layout:
		var pos: Vector2i = entry["pos"]
		wanted[pos] = entry
	for pos: Vector2i in _views.keys():
		if not wanted.has(pos):
			var gone: OperatorView = _views[pos]
			_views.erase(pos)
			_ops_root.remove_child(gone)
			gone.queue_free()
	for pos: Vector2i in wanted:
		var entry: Dictionary = wanted[pos]
		var op_type: int = entry["type"]
		var dir: Vector2i = entry["dir"]
		var view: OperatorView = _views.get(pos)
		var is_new: bool = view == null
		if is_new:
			view = OperatorView.new()
			view.name = "Operator_%d_%d" % [pos.x, pos.y]
			_ops_root.add_child(view)
			_views[pos] = view
		view.configure(op_type, dir, pos)
		_place_view(view)
		# A new tile fades in. A turn is not an act on a particle, so it does
		# not light the pill; the chevron shows the new facing.
		if pos == changed and is_new:
			view.appear()
	_ways.queue_redraw()


## The state before a pulse: operators as they were, what the sources emit.
func _show_plan(beat: TutorialDemo.Beat) -> void:
	_sync_views(beat.before)
	for entry: Dictionary in beat.wave:
		var pos: Vector2i = entry["pos"]
		var count: int = entry["count"]
		var cell: GridCell = _cells.get(pos)
		if cell != null:
			cell.set_next_count(count)


func _show_delivered(delivered: PackedInt32Array) -> void:
	if _run == null or _run.level == null:
		return
	for collector: LevelData.CollectorDef in _run.level.collectors:
		var cell: GridCell = _cells.get(collector.pos)
		if cell != null and collector.index < delivered.size():
			cell.set_delivered(delivered[collector.index])


## A waiting Observer's need and marks (spec 15.29) as they stand: the ring
## eases to the new share like the board's (at once with `at_once`).
func _show_waiting(waiting: PackedInt32Array, at_once: bool = false) -> void:
	if _run == null or _run.level == null:
		return
	for collector: LevelData.CollectorDef in _run.level.collectors:
		var cell: GridCell = _cells.get(collector.pos)
		if cell == null or not collector.waiting:
			continue
		var marks: int = waiting[collector.index] if collector.index < waiting.size() else 0
		cell.set_need(collector.required + marks, marks, at_once)


# ----------------------------------------------------------------------------
# The static illustration
# ----------------------------------------------------------------------------

func _show_final() -> void:
	if _run == null or _run.beats.is_empty():
		return
	var last: TutorialDemo.Beat = _run.beats[_run.beats.size() - 1]
	_end_looks()
	# Lit lights and remains fall on their own; waiting ones were never lit.
	_particles.clear()
	_particles.drop_waiting()
	_taps.clear()
	_action_mark = {}
	_show_plan(last)
	_sync_views(last.layout)
	_delivered = last.delivered_after.duplicate()
	_show_delivered(_delivered)
	_show_waiting(last.waiting_after)
	_frame = _run.frame(-1)
	_frame_alpha = 1.0
	if _gauge.visible:
		_gauge.set_chaos(_run.chaos_end, false)
		_chaos_shown = _run.chaos_end
		_show_note()
	_redraw_board()


func _show_note() -> void:
	if not _gauge.visible or _run == null or _run.entropy == null:
		return
	# The sentence takes the line of the last change ("+6") over.
	_drop_change_word()
	# The words say it (inside / outside / Overlord / Basis); the colour only repeats it.
	_note.text = _run.gauge_note()
	ThemePalette.style_label(_note, 15, ThemePalette.good() if _run.in_zone else ThemePalette.danger())
	if int(_at.get("note_px", 0)) > 0:
		_note.add_theme_font_size_override(&"font_size", int(_at["note_px"]))
		_note.update_minimum_size()
		_set_note_size(_at["note"])


## Takes the gauge's change word ("+6") off the note's line.
func _drop_change_word() -> void:
	for index: int in range(_said.size() - 1, -1, -1):
		if bool(_said[index].get("change", false)):
			_said.remove_at(index)


## The plan of `beat` (-1: the last) at the cells of now.
func _plan_of(beat: int) -> Dictionary:
	if _run == null or _run.beats.is_empty() or _at.is_empty():
		return {}
	var index: int = beat if beat >= 0 else _run.beats.size() - 1
	if not _plans.has(index):
		var width: float = size.x if not bool(_at["beside"]) else (_at["room"] as Rect2).size.x
		_plans[index] = TutorialPicture.plan(_run, index, _cell, width)
	return _plans[index]


## Under the operators: what was moved or taken off, the particles' ways and
## the frames.
func _draw_ways() -> void:
	if _grid_size.x <= 0 or _at.is_empty():
		return
	var canvas: Control = _ways
	if _frame != null:
		var plan: Dictionary = picture_plan()
		for way: Dictionary in plan["ways"]:
			_draw_way(canvas, way, _frame_alpha)
		for cell: Vector2i in plan["gone"]:
			_draw_dashed_cell(canvas, cell, _frame_alpha)
		for move: Dictionary in plan["moves"]:
			_draw_move(canvas, move, _frame_alpha)
	elif not _action_mark.is_empty():
		match _action_mark["op"]:
			"move":
				for move: Dictionary in _plan_of(_action_mark["beat"])["moves"]:
					if move["from"] == _action_mark["from"] and move["to"] == _action_mark["cell"]:
						_draw_move(canvas, move, 1.0)
			"remove":
				_draw_dashed_cell(canvas, _action_mark["cell"], 1.0)
	for frame: Dictionary in frames():
		var line: Color = ThemePalette.operator_color(frame["type"])
		line.a = frame["level"]
		var rect: Rect2 = frame["rect"]
		var points: PackedVector2Array = GridCell.rounded_points(rect, _cell * GridCell.GLASS_RADIUS + _cell * GridCell.GLASS_INSET * 0.5)
		points.append(points[0])
		canvas.draw_polyline(points, line, frame["width"], true)


## Over everything: the plate's rim, the tap rings, the picture.
func _draw_top() -> void:
	if _grid_size.x <= 0 or _at.is_empty():
		return
	var canvas: Control = _top
	var pixels: Vector2 = Vector2(_grid_size) * _cell
	# The board's plate rim in miniature: a chamfered outline (no fill, it
	# lies over the cells) in the board's rim colour, so the demo reads as the board.
	var hc: bool = UiStyle.high_contrast()
	var rim: ThemePalette.ChamferStyleBox = UiStyle.box(Color(0.0, 0.0, 0.0, 0.0), UiStyle.color(&"line.board"),
		UiStyle.BORDER_CONTROL if hc else 2, UiStyle.CUT_M, 0.0, 0.0, ThemePalette.ChamferStyleBox.CORNERS_DIAGONAL)
	rim.draw(canvas.get_canvas_item(), Rect2(Vector2.ZERO, pixels).grow(TutorialPicture.RIM))
	for tap: Dictionary in _taps:
		var tap_cell: Vector2i = tap["cell"]
		var age: float = tap["age"]
		var t: float = clampf(age / TAP_SECONDS, 0.0, 1.0)
		var ring: Color = ThemePalette.focus()
		canvas.draw_circle(_center(tap_cell), _cell * 0.12, Color(ring.r, ring.g, ring.b, 0.9 * (1.0 - t)))
		canvas.draw_arc(_center(tap_cell), _cell * (0.16 + 0.34 * t), 0.0, TAU, 32, Color(UiStyle.color(&"bg.base"), 0.7 * (1.0 - t)), 6.0, true)
		canvas.draw_arc(_center(tap_cell), _cell * (0.16 + 0.34 * t), 0.0, TAU, 32, Color(ring.r, ring.g, ring.b, 1.0 - t * t), 3.0, true)
	if not _action_mark.is_empty() and _action_mark["op"] == "rotate":
		_draw_turn_badge(canvas, _action_mark["cell"], 1.0)
	if _frame != null:
		_draw_picture(canvas, picture_plan(), _frame_alpha)
	for word: Dictionary in _said:
		var tint: Color = word["color"]
		tint.a *= StageLight.envelope(word["age"], word["life"])
		_write(canvas, word["rect"], word["text"], word["px"], tint)


## A dashed outline where an operator stood.
func _draw_dashed_cell(canvas: Control, cell: Vector2i, alpha: float) -> void:
	var ink: Color = ThemePalette.focus()
	ink.a = alpha
	var old: Rect2 = Rect2(Vector2(cell) * _cell, Vector2(_cell, _cell)).grow(-_cell * 0.1)
	var corners: Array[Vector2] = [old.position, Vector2(old.end.x, old.position.y), old.end, Vector2(old.position.x, old.end.y)]
	for i: int in 4:
		ThemePalette.draw_dotted_line(canvas, corners[i], corners[(i + 1) % 4], ink, 2.0, _cell * 0.09, _cell * 0.07)


## An operator was moved: a dashed outline where it stood and, beside the
## pieces, the arrow to where it stands (TutorialPicture.move_path()).
func _draw_move(canvas: Control, move: Dictionary, alpha: float) -> void:
	var ink: Color = ThemePalette.focus()
	ink.a = alpha
	_draw_dashed_cell(canvas, move["from"], alpha)
	BoardMarks.draw_move_arrow(canvas, move["points"], _cell, ink)


## One free stretch of a particle's way: a dotted line with its arrow heads.
func _draw_way(canvas: Control, way: Dictionary, alpha: float) -> void:
	var high_contrast: bool = ThemePalette.high_contrast()
	var color: Color = ThemePalette.particle_color(way["type"]).lightened(0.3)
	color.a = (0.95 if high_contrast else 0.75) * alpha
	var dash: float = maxf(3.0, _cell * 0.08)
	ThemePalette.draw_dotted_line(canvas, way["from"], way["to"], color, 3.0 if high_contrast else 2.0, dash, dash)
	var dir: Vector2 = Vector2(way["dir"])
	var head: float = maxf(5.0, _cell * 0.13)
	for tip: Vector2 in way["heads"]:
		ThemePalette.draw_arrow_head(canvas, tip, dir, head, head, color)


## The still picture's marks and words (TutorialPicture.plan()).
func _draw_picture(canvas: Control, plan: Dictionary, alpha: float) -> void:
	for bead: Dictionary in plan["beads"]:
		var density: int = bead["density"]
		Particle.draw_icon(canvas, bead["at"], bead["radius"], bead["type"], bead["state"],
			str(density) if bool(bead["digit"]) else "", alpha, false, Vector2(bead["dir"] as Vector2i))
		if (bead["count_rect"] as Rect2).has_area():
			_write(canvas, bead["count_rect"], "x%d" % bead["count"], bead["px"], Color(UiStyle.color(&"text.primary"), alpha))
	for mark: Dictionary in plan["lost"]:
		var bad: Color = ThemePalette.danger().lightened(0.15)
		bad.a = alpha
		_draw_cross(canvas, mark["at"], mark["arm"], bad, 3.0, Color(UiStyle.color(&"bg.base"), 0.85 * alpha))
	for cell: Vector2i in plan["turned"]:
		_draw_turn_badge(canvas, cell, alpha)
	for cell: Vector2i in plan["ticks"]:
		_draw_verdict_badge(canvas, cell, true, alpha)
	for cell: Vector2i in plan["refused"]:
		_draw_verdict_badge(canvas, cell, false, alpha)
	for trail: Dictionary in plan["trails"]:
		_draw_waiting_trail(canvas, trail, alpha)
	for label: Dictionary in plan["labels"]:
		_write(canvas, label["rect"], label["text"], label["px"], Color(_word_color(bool(label["bad"])), alpha))
	for combo: Dictionary in plan["combos"]:
		_write(canvas, combo["rect"], combo["text"], combo["px"], Color(UiStyle.color(&"status.warn"), alpha))


## The colour of an operator's word; `bad`: something was lost.
static func _word_color(bad: bool) -> Color:
	return ThemePalette.danger().lightened(0.25) if bad else ThemePalette.text()


## The ground a word of the picture stands on: none, but in high contrast,
## where every cell has a white edge that would run through its letters, its
## own box (nothing else ever stands in it).
static func word_plate(rect: Rect2) -> Rect2:
	return rect if ThemePalette.high_contrast() else Rect2()


## A line of text in the box TutorialPicture gave it, with a dark edge.
func _write(canvas: Control, rect: Rect2, text: String, px: int, color: Color) -> void:
	if color.a <= 0.0:
		return
	var plate: Rect2 = word_plate(rect)
	if plate.has_area():
		canvas.draw_rect(plate, Color(UiStyle.color(&"bg.base"), color.a))
	var at: Vector2 = TutorialPicture.baseline(rect, px)
	var face: Font = ThemePalette.font()
	canvas.draw_string_outline(face, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, 5, Color(UiStyle.color(&"bg.base"), color.a))
	canvas.draw_string(face, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, color)


func _draw_cross(canvas: Control, at: Vector2, arm: float, ink: Color, width: float, shadow: Color) -> void:
	for turn: float in [1.0, -1.0]:
		var reach: Vector2 = Vector2(arm, arm * turn)
		canvas.draw_line(at - reach, at + reach, shadow, width + 3.0, true)
	for turn: float in [1.0, -1.0]:
		var reach: Vector2 = Vector2(arm, arm * turn)
		canvas.draw_line(at - reach, at + reach, ink, width, true)


## ONE VERDICT: the tick (exactly its number) or the cross (it refused a
## particle) on an Observer's corner.
func _draw_verdict_badge(canvas: Control, cell: Vector2i, good: bool, alpha: float) -> void:
	var at: Vector2 = TutorialPicture.badge_at(cell, _cell)
	var radius: float = TutorialPicture.badge_radius(_cell)
	var fill: Color = ThemePalette.good() if good else ThemePalette.danger()
	var ink: Color = UiStyle.color(&"bg.base") if good else UiStyle.color(&"text.primary")
	fill.a = alpha
	ink.a = alpha
	canvas.draw_circle(at, radius + 1.0, Color(UiStyle.color(&"bg.base"), 0.85 * alpha), true, -1.0, true)
	canvas.draw_circle(at, radius, fill, true, -1.0, true)
	var stroke: float = maxf(2.0, radius * 0.28)
	if good:
		canvas.draw_polyline(PackedVector2Array([
			at + Vector2(-0.5, 0.0) * radius, at + Vector2(-0.12, 0.4) * radius, at + Vector2(0.55, -0.42) * radius,
		]), ink, stroke, true)
		return
	var reach: float = radius * 0.45
	canvas.draw_line(at + Vector2(-reach, -reach), at + Vector2(reach, reach), ink, stroke, true)
	canvas.draw_line(at + Vector2(-reach, reach), at + Vector2(reach, -reach), ink, stroke, true)


## The piece on `cell` was turned: a small arrow going round clockwise.
func _draw_turn_badge(canvas: Control, cell: Vector2i, alpha: float) -> void:
	var at: Vector2 = TutorialPicture.badge_at(cell, _cell)
	var radius: float = TutorialPicture.badge_radius(_cell)
	var ink: Color = Color(UiStyle.color(&"light.solus"), alpha)
	canvas.draw_circle(at, radius + 1.0, ink, true, -1.0, true)
	canvas.draw_circle(at, radius - 0.5, Color(UiStyle.color(&"bg.base"), alpha), true, -1.0, true)
	var round_at: float = radius * 0.52
	var stroke: float = maxf(1.5, radius * 0.2)
	canvas.draw_arc(at, round_at, -PI * 0.9, PI * 0.25, 18, ink, stroke, true)
	var tip: Vector2 = at + Vector2(cos(PI * 0.25), sin(PI * 0.25)) * round_at
	var along: Vector2 = Vector2(-sin(PI * 0.25), cos(PI * 0.25))
	ThemePalette.draw_arrow_head(canvas, tip + along * radius * 0.42, along, radius * 0.62, radius * 0.7, ink)


## The numbers a waiting Observer asked for, one after the other, in their
## place (TutorialPicture.trail_parts()): the raised one in the Observers'
## light with the board's waiting mark (GridCell), the others and the arrows
## muted. Never red.
func _draw_waiting_trail(canvas: Control, trail: Dictionary, alpha: float) -> void:
	var muted: Color = ThemePalette.stage_muted()
	muted.a *= alpha
	canvas.draw_rect(trail["rect"], Color(UiStyle.color(&"bg.base"), 0.7 * alpha))
	for part: Dictionary in trail["parts"]:
		var rect: Rect2 = part["rect"]
		match part["is"]:
			&"number":
				var ink: Color = ThemePalette.solus() if bool(part["raised"]) else UiStyle.color(&"stage.ink")
				_write(canvas, rect, part["text"], part["px"], Color(ink, ink.a * alpha))
			&"mark":
				GridCell.draw_waiting_mark(canvas, rect.get_center(), rect.size.x * 0.4, alpha)
			&"arrow":
				ThemePalette.draw_arrow_head(canvas, Vector2(rect.end.x, rect.get_center().y), Vector2.RIGHT, rect.size.x, rect.size.y, muted)


# ----------------------------------------------------------------------------
# Playback
# ----------------------------------------------------------------------------

## One tap ring per tap of the tap cycle that does a shown action (a turn of
## two steps is two rings, a removal is the taps until the cell is empty).
static func tap_count(action: Dictionary) -> int:
	return maxi(1, int(action.get("taps", 1)))


func _begin_playback(lead: float) -> void:
	_queue.clear()
	_cue_done = _run.cue_beat < 0
	_queue.append({"k": &"wait", "s": maxf(0.05, lead)})
	for beat: TutorialDemo.Beat in _run.beats:
		if beat.index > 0:
			_queue.append({"k": &"plan", "beat": beat.index, "s": BEAT_PAUSE})
		for index: int in beat.actions.size():
			var action: Dictionary = beat.actions[index]
			var op: String = action["op"]
			var tap_cell: Vector2i = action["from"] if op == "move" else action["cell"]
			for _tap: int in tap_count(action):
				_queue.append({"k": &"tap", "cell": tap_cell, "s": TAP_SECONDS})
			_queue.append({"k": &"act", "beat": beat.index, "action": index, "s": ACTION_SECONDS})
		if beat.result != null:
			for step_index: int in beat.result.steps.size():
				_queue.append({"k": &"step", "beat": beat.index, "step": step_index, "s": STEP_SECONDS})
			# The waiting marks change after the wave's replay (spec 15.29),
			# as on the board; the pause after it is the same.
			_queue.append({"k": &"marks", "beat": beat.index, "s": BEAT_PAUSE})
	_queue.append({"k": &"settle", "s": SETTLE_SECONDS})
	_playing = true
	_chaos_shown = _run.entropy.chaos if _run.entropy != null else 0.0
	_delivered.fill(0)
	_show_delivered(_delivered)
	if not _run.beats.is_empty():
		_show_waiting(_run.beats[0].waiting_before, true)
	if _gauge.visible:
		_gauge.set_chaos(_chaos_shown, false)
		_note.text = ""
	_particles.static_labels = false
	_particles.time_scale = 1.0
	set_process(true)
	_advance()


func _advance() -> void:
	while _playing:
		if _queue.is_empty():
			_playing = false
			set_process(not _said.is_empty())
			finished.emit()
			return
		_entry = _queue.pop_front()
		_entry_t = 0.0
		_enter(_entry)
		var seconds: float = _entry["s"]
		if seconds > 0.0:
			return


func _reach_cue(beat: int, action: int, step: int) -> void:
	if _cue_done or _run == null or beat != _run.cue_beat:
		return
	if (action >= 0 and action == _run.cue_action) or (step >= 0 and step == _run.cue_step):
		_cue_done = true
		cue_reached.emit()


func _enter(entry: Dictionary) -> void:
	var kind: StringName = entry["k"]
	match kind:
		&"plan":
			var beat_index: int = entry["beat"]
			_end_looks()
			_particles.clear(false)
			_show_plan(_run.beats[beat_index])
		&"tap":
			var tap_cell: Vector2i = entry["cell"]
			_action_mark = {}
			_taps.append({"cell": tap_cell, "age": 0.0})
			_redraw_board()
		&"act":
			var beat_index: int = entry["beat"]
			var action_index: int = entry["action"]
			var action: Dictionary = _run.beats[beat_index].actions[action_index]
			var layout: Array[Dictionary] = action["layout"]
			var cell: Vector2i = action["cell"]
			var op: String = action["op"]
			_sync_views(layout, cell)
			_action_mark = {"op": op, "cell": cell, "from": action["from"], "beat": beat_index}
			if op == "move":
				var moved: OperatorView = _views.get(cell)
				if moved != null:
					moved.appear()
			_redraw_board()
			_reach_cue(beat_index, action_index, -1)
		&"step":
			var beat_index: int = entry["beat"]
			var step_index: int = entry["step"]
			if not _action_mark.is_empty():
				_action_mark = {}
				_redraw_board()
			if not _replay.has_plan() or step_index == 0:
				# A new beat's replay begins.
				_replay.begin(_run.beats[beat_index].result)
			_replay.start_step(step_index)
		&"marks":
			var beat_index: int = entry["beat"]
			_replay.begin_tail()
			_show_waiting(_run.beats[beat_index].waiting_after)
		&"settle":
			_show_final()
			_frame_alpha = 0.0
			if not _cue_done:
				_cue_done = true
				cue_reached.emit()


func _process(delta: float) -> void:
	_age_words(delta)
	if not _playing:
		# The last words of the animation fade over the settled picture.
		set_process(not _said.is_empty())
		return
	_entry_t += delta
	var index: int = _taps.size() - 1
	while index >= 0:
		var tap: Dictionary = _taps[index]
		var age: float = tap["age"]
		tap["age"] = age + delta
		if age + delta >= TAP_SECONDS:
			_taps.remove_at(index)
		index -= 1
		_top.queue_redraw()
	var kind: StringName = _entry.get("k", &"wait")
	var seconds: float = _entry.get("s", 0.0)
	match kind:
		&"step":
			# The slide, then the landing (LogReplay).
			_replay.advance_step(delta)
		&"marks":
			_replay.advance_tail(delta)
		&"settle":
			_frame_alpha = clampf(_entry_t / maxf(0.01, seconds), 0.0, 1.0)
			_redraw_board()
	if _entry_t >= seconds:
		if kind == &"step" and not _replay.is_landed():
			_replay.land()
		if kind == &"settle":
			_frame_alpha = 1.0
			_redraw_board()
		_advance()
	_feed_looks()


# The replay position of this frame, from the queue clock (LogReplay.feed():
# a "step" entry is its step and the part of it that has passed; the "marks"
# entry after a beat's last step runs that step on past its end).
func _feed_looks() -> void:
	if not _playing or _replay == null:
		return
	var kind: StringName = _entry.get("k", &"wait")
	if kind == &"step" or kind == &"marks":
		_replay.feed()


# Ends the looks at once: every bead neutral, no sign (LogReplay.finish()).
func _end_looks() -> void:
	if _replay != null:
		_replay.finish()


# SIGNS (ParticleSpawner): how lit the pill of `cell` is, as its own sign is
# drawn (the board's _sign_lit()).
func _sign_lit(cell: Vector2i) -> float:
	var view: OperatorView = _views.get(cell)
	return PillColors.page_ease(view.light_level()) if view != null else 0.0


# ----------------------------------------------------------------------------
# What the stage adds to the replay (LogReplay callbacks)
# ----------------------------------------------------------------------------

## A word of the animation in the box `rect` (board pixels), for `seconds`:
## it comes up and fades like a light (StageLight.envelope()) and does not
## move. The same word in the same place starts again.
func _say(text: String, rect: Rect2, px: int, color: Color, seconds: float) -> void:
	var word: Dictionary = {"text": text, "rect": rect, "px": px, "color": color, "age": 0.0, "life": StageLight.effect_seconds(seconds)}
	for index: int in _said.size():
		var old: Dictionary = _said[index]
		if old["rect"] == rect:
			if old["text"] == text:
				word["age"] = minf(float(old["age"]), StageLight.envelope(old["age"], old["life"]) * UiStyle.LIGHT_EASE_MIN)
			_said.remove_at(index)
			break
	_said.append(word)
	set_process(true)
	_top.queue_redraw()


func _age_words(delta: float) -> void:
	if _said.is_empty():
		return
	for index: int in range(_said.size() - 1, -1, -1):
		var word: Dictionary = _said[index]
		word["age"] = float(word["age"]) + delta
		if float(word["age"]) >= float(word["life"]):
			_said.remove_at(index)
	_top.queue_redraw()


## Says what the still picture of this beat writes for `pos` (a word that
## found no free place there is not said either).
func _say_label(pos: Vector2i, text: String, seconds: float) -> void:
	var plan: Dictionary = _plan_of(_entry.get("beat", -1))
	for label: Dictionary in plan.get("labels", []):
		if label["pos"] == pos and label["text"] == text:
			_say(text, label["rect"], label["px"], _word_color(bool(label["bad"])), seconds)
			return


func _on_spawn(spawned: Particle, _event: Dictionary) -> void:
	_particles.add_effect(ParticleSpawner.EFFECT_SPAWN, spawned.position, ThemePalette.particle_color(spawned.type), "", 0.4)


func _on_collect(event: Dictionary) -> void:
	var collect_pos: Vector2i = event["pos"]
	var zone_index: int = event["zone_index"]
	var density: int = event["density"]
	if zone_index >= 0 and zone_index < _delivered.size():
		_delivered[zone_index] += density
	_show_delivered(_delivered)
	var collector_cell: GridCell = _cells.get(collect_pos)
	var light: Color = ThemePalette.solus()
	if collector_cell != null:
		collector_cell.collected()
		# Green only with the particle that makes the number exact (F1).
		if GameTypes.zone_state(collector_cell.delivered, collector_cell.need) == GameTypes.ZONE_EXACT:
			light = ThemePalette.good()
	_particles.add_effect(ParticleSpawner.EFFECT_COLLECT, _center(collect_pos), light, "", 0.5)


## The box of a lost particle's cross, where its slide stops as well
## (LogReplay.lost_spot): where the still picture has it; at an Observer that
## does not take it, where the board would have it (StreamPaths
## .refused_cross()): before its ring, or on the ring's near side where a
## piece leaves no room, never on its number.
func _lost_spot(particle: Particle) -> Rect2:
	for mark: Dictionary in _plan_of(_entry.get("beat", -1)).get("lost", []):
		if mark["pos"] == particle.cell:
			return StreamPaths.box(mark["at"], mark["arm"])
	var cell: GridCell = _cells.get(particle.cell)
	if cell == null or cell.kind != GameTypes.CellKind.COLLECTOR:
		return Rect2()
	var way: Vector2 = Vector2(particle.dir)
	var middle: Vector2 = _center(particle.cell)
	var ring: float = maxf(cell.lane_reach(-way) - GridCell.LANE_CLEAR_PX, 0.0)
	var half: float = clampf(_cell * 0.15, 6.0, 14.0)
	# The piece the particle comes from, if one stands in the cell before.
	var piece: OperatorView = _views.get(particle.cell - particle.dir)
	var before: Vector2 = middle - way * _cell - Vector2(_cell, _cell) * 0.5
	var free: Callable = func(box: Rect2) -> bool:
		return piece == null or OperatorView.clear_of(_cell, piece.dir, Rect2(box.position - before, box.size))
	var words: Array[Rect2] = _ring_words(particle.cell)
	var on_ring: Array[Callable] = []
	for under: float in StreamPaths.RING_UNDER:
		on_ring.append(func(box: Rect2) -> bool:
			return StreamPaths.off_words(box, words) and (piece == null or StreamPaths.tips(Rect2(box.position - before, box.size), 1.0).all(
				func(tip: Rect2) -> bool: return OperatorView.clear_of(_cell, piece.dir, tip, -under - OperatorView.edge_width(_cell, true) * 0.5))))
	var found: Dictionary = StreamPaths.refused_cross(ObserverRing.shape(_cell, ThemePalette.high_contrast()), middle, Vector2.ZERO, way, ring, _cell, half, false, free, on_ring)
	return found.get(&"box", StreamPaths.before_spots(middle - way * ring, way, _cell, half)[0])


## What the Observer at `pos` says (GridCell.ring_says()), on the stage.
func _ring_words(pos: Vector2i) -> Array[Rect2]:
	var words: Array[Rect2] = (_cells[pos] as GridCell).ring_says(true)
	for i: int in words.size():
		words[i].position += _center(pos) - Vector2(_cell, _cell) * 0.5
	return words


func _on_lost(event: Dictionary, where: Vector2) -> void:
	var lost_pos: Vector2i = event["pos"]
	var lost_cell: GridCell = _cells.get(lost_pos)
	if _replay.lost_box.has_area():
		var local: Rect2 = Rect2(_replay.lost_box.position - _center(lost_pos) + Vector2(_cell, _cell) * 0.5, _replay.lost_box.size)
		var on_ring: bool = lost_cell != null and lost_cell.kind == GameTypes.CellKind.COLLECTOR and not lost_cell.clear_of(local, 0.0)
		_particles.add_lost(where, _replay.lost_box.size.x * 0.5, ThemePalette.stage_muted(), 0.8, StreamPaths.disc_reach(_replay.lost_box, _ring_words(lost_pos)) if on_ring else 0.0)
	else:
		_particles.add_effect(ParticleSpawner.EFFECT_LOST, where, ThemePalette.stage_muted(), "", 0.8)
	_say_label(lost_pos, I18n.t("lost"), 1.1)
	if lost_cell != null and lost_cell.kind != GameTypes.CellKind.EMPTY:
		# An Observer shows it on the side the particle came in at.
		lost_cell.refused(-Vector2(_replay.lost_dir))


## After LogReplay has removed the inputs and applied the outputs: the pill
## lights at the landing and the word for what happened comes up beside it
## (the operator's own light and what the beads show come from ReplayLooks).
func _on_operate(event: Dictionary) -> void:
	if event["kind"] == GameTypes.KIND_PASS:
		return
	var pos: Vector2i = event["pos"]
	var view: OperatorView = _views.get(pos)
	if view != null:
		view.light_up()
	var beat: int = _entry.get("beat", -1)
	_say_label(pos, TutorialDemo.operate_word(event, _run.beats[beat].result if beat >= 0 and beat < _run.beats.size() else null), 1.3)


func _on_combo(event: Dictionary) -> void:
	_particles.add_effect(ParticleSpawner.EFFECT_RING, _center(event["pos"]), UiStyle.color(&"status.warn"), "", 0.8)
	for combo: Dictionary in _plan_of(_entry.get("beat", -1)).get("combos", []):
		_say(combo["text"], combo["rect"], combo["px"], UiStyle.color(&"status.warn"), 1.6)


func _on_entropy(event: Dictionary) -> void:
	_show_chaos(event["chaos"])


## The step has landed: the cue may be reached.
func _on_landed(step_index: int) -> void:
	var beat_index: int = _entry.get("beat", 0)
	_reach_cue(beat_index, -1, step_index)


## The gauge follows the cascade, and says by how much it just moved: under
## its marker, in the line the note takes when the demo is over.
func _show_chaos(chaos: float) -> void:
	if not _gauge.visible or _at.is_empty():
		return
	var delta: float = chaos - _chaos_shown
	_chaos_shown = chaos
	_gauge.set_chaos(chaos, true)
	if absf(delta) < 0.5:
		return
	var rising: bool = delta > 0.0
	var color: Color = (ThemePalette.chaos_color() if rising else ThemePalette.order_color()).lightened(0.3)
	var text: String = "%s%d" % ["+" if rising else "-", roundi(absf(delta))]
	var px: int = int(_at["note_px"])
	var box: Vector2 = TutorialPicture.text_box(text, px)
	var x: float = _gauge.position.x + _gauge.marker_x(chaos) - box.x * 0.5
	x = clampf(x, _note.position.x, maxf(_note.position.x, _note.position.x + _note.size.x - box.x))
	var y: float = _note.position.y + maxf(0.0, (float(px) * 1.5 - box.y) * 0.5)
	# One change at a time in that line.
	_drop_change_word()
	_say(text, Rect2(Vector2(x, y) - _origin, box), px, color, 1.2)
	_said[_said.size() - 1]["change"] = true
