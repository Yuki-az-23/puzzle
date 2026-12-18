extends Control
## The picture of a tutorial step (spec 15.10): a miniature grid on which a
## resolved demo (src/systems/tutorial_demo.gd) is REPLAYED with the board's
## own visuals - grid_cell.gd cells, operator_view.gd tiles, particle.gd
## particles and the particle_spawner.gd effects - plus an entropy_gauge.gd
## when the demo has entropy, below the grid, or to its right when the stage
## is short of height (large text). The gauge is never narrower than its labels.
## Its note (the run's gauge_note(), "Chaos 50 to 59: inside the zone") is
## reserved when the run is laid out and wraps where it is long: at the
## stage's width below the grid, or from the gauge's left edge to the stage's
## right edge beside it; the gauge and note never run past the stage
## (least_size() counts them). On a sideways phone, and as the tutorial
## panel's last step on a short window (thin_gauge), the gauge is its one-row
## thin form.
##
##     const TutorialStage := preload("res://src/ui/tutorial_stage.gd")
##     stage.show_run(run, true)      # animated
##     stage.show_run(run, false)     # the static illustration at once
##     stage.show_pointer("Operator tray")   # "point" steps: just a name tag
##     stage.tight_chip = true        # a shorter name tag (upright, large text)
##
## ANIMATED: for every pulse of the demo the shown plan actions happen one by
## one (a tap ring on the cell, then the operator appears, turns or moves),
## then the turn's event log is replayed step by step exactly like the board
## does. `cue_reached` fires when the moment the caption waits for has been
## shown. When everything has played the stage settles on the static
## illustration and emits `finished`.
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
## The floating word of each act ("merge", "max 9: -3") stays as it was.
##
## STATIC (reduced motion, or finish()): TutorialDemo.Frame drawn as one
## picture - the operators, a dotted path with arrow heads where particles
## went, one drawing of each particle on its way (those on one spot on
## their travel line, StackLine, as in the animation), a word next to every
## operator that acted ("merge", "split", "max 9: -3"), a tick where particles
## were collected and a cross with "lost" where they were lost, and the gauge
## at its final value with "inside / outside the zone" written out. A waiting
## Observer that had a mark gets its trail of marks above it (oldest first:
## no mark -> one mark -> no mark), so reduced motion and a skip show the
## mark that came and went too (spec 15.29).
##
## WAITING (spec 15.29): a waiting Observer's marks and need change after
## each wave's replay (the "marks" entry of the queue), never mid-cascade, as
## on the board; the settled picture shows them as the last beat left them,
## plus the trail of how they went (see STATIC).
##
## Nothing here decides a rule: every number and every movement comes from
## the TurnResult. The stage never takes input or focus.

## The moment the second part of the caption waits for has been shown.
signal cue_reached()
## The animation is over; the static illustration is showing.
signal finished()

const GameTypes := preload("res://src/systems/game_types.gd")
const LevelData := preload("res://src/levels/level_data.gd")
const TurnResult := preload("res://src/systems/turn_result.gd")
const TutorialDemo := preload("res://src/systems/tutorial_demo.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const GridCell := preload("res://src/grid/grid_cell.gd")
const OperatorView := preload("res://src/operators/operator_view.gd")
const Particle := preload("res://src/particles/particle.gd")
const ParticleSpawner := preload("res://src/particles/particle_spawner.gd")
const StackLine := preload("res://src/particles/stack_line.gd")
const LogReplay := preload("res://src/particles/log_replay.gd")
const PillColors := preload("res://src/ui/look/pill_colors.gd")
const EntropyGauge := preload("res://src/ui/entropy_gauge.gd")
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
const NO_CELL: Vector2i = Vector2i(-1, -1)

var _run: TutorialDemo = null
var _pointer_title: String = ""
var _grid_size: Vector2i = Vector2i.ZERO
var _cell: float = 48.0
var _origin: Vector2 = Vector2.ZERO

var _board: Control = null
var _cells_root: Control = null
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
var _pointer_y: float = -1.0
## Name tag height in font-20 text heights: CHIP_LINES, or CHIP_LINES_TIGHT
## while `tight_chip` is set (a phone held upright at a large font scale,
## tutorial_player.gd density 3, spec 15.25).
const CHIP_LINES: float = 2.1
const CHIP_LINES_TIGHT: float = 1.5
var tight_chip: bool = false:
	set(value):
		tight_chip = value
		queue_redraw()

## SIDEWAYS PHONES, and a panel still too tall at density 3
## (tutorial_player.gd): the gauge in its thin form (entropy_gauge.gd THIN:
## one row, no labels), so a short stage keeps its grid, the gauge and its
## note. least_size() then counts them too.
var thin_gauge: bool = false:
	set(value):
		if thin_gauge != value:
			thin_gauge = value
			if _gauge != null:
				_gauge.thin = value
				_layout()

# The static illustration (null while the animation runs).
var _frame: TutorialDemo.Frame = null
var _frame_alpha: float = 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(0.0, 110.0)
	set_process(false)


func _ready() -> void:
	_board = _plain("Board")
	add_child(_board)
	_cells_root = _plain("Cells")
	_board.add_child(_cells_root)
	_ops_root = _plain("Operators")
	_board.add_child(_ops_root)
	_particles = ParticleSpawner.new()
	_particles.name = "Particles"
	_particles.sign_lit = _sign_lit
	_board.add_child(_particles)
	_replay = LogReplay.new(_particles, STEP_SECONDS, MOVE_FRACTION)
	_replay.on_spawn = _on_spawn
	_replay.on_collect = _on_collect
	_replay.on_lost = _on_lost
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
	_gauge.thin = thin_gauge
	add_child(_gauge)
	_note = ThemePalette.make_label("", 15)
	_note.name = "GaugeNote"
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
## illustration is shown at once and no signal is emitted.
func show_run(run: TutorialDemo, animate: bool, lead: float = 0.5) -> void:
	_stop()
	_pointer_title = ""
	_run = run
	_build()
	_layout()
	if run == null or run.beats.is_empty():
		return
	if not animate:
		_show_final()
		return
	_begin_playback(lead)


## "point" steps have no grid: the stage shows a name tag for the thing that
## is being pointed at (the player draws the arrow from chip_rect()).
## `global_y` is the height on screen of that thing: the tag sits level with
## it, at the right edge of the stage, so the arrow is short. Negative: the
## tag is centred.
func show_pointer(title: String, global_y: float = -1.0) -> void:
	_stop()
	_run = null
	_build()
	_pointer_title = title
	_pointer_y = global_y
	queue_redraw()


## Empties the stage.
func clear() -> void:
	show_pointer("")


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


## Screen rectangle of the first thing on the stage that an emphasis kind
## names: an operator of that type, a source of that colour, a wall, a
## source, a collector, or the gauge for chaos / order. Empty when there is
## none (yet).
func target_rect(kind: StringName) -> Rect2:
	if _run == null or _board == null:
		return Rect2()
	var op_type: int = GameTypes.OP_TYPE_KEYS.find(String(kind))
	if op_type >= 0:
		for pos: Vector2i in _sorted(_views.keys()):
			var view: OperatorView = _views[pos]
			if view.op_type == op_type:
				return view.get_global_rect()
		return Rect2()
	var particle_type: int = GameTypes.PARTICLE_TYPE_KEYS.find(String(kind))
	var wanted_kind: int = -1
	match kind:
		&"wall":
			wanted_kind = GameTypes.CellKind.WALL
		&"source":
			wanted_kind = GameTypes.CellKind.SOURCE
		&"collector":
			wanted_kind = GameTypes.CellKind.COLLECTOR
		&"chaos", &"order":
			return _gauge.get_global_rect() if _gauge.visible else Rect2()
	for pos: Vector2i in _sorted(_cells.keys()):
		var cell: GridCell = _cells[pos]
		if particle_type >= 0 and cell.kind == GameTypes.CellKind.SOURCE and cell.source_type == particle_type:
			return cell.get_global_rect()
		if wanted_kind >= 0 and cell.kind == wanted_kind:
			return cell.get_global_rect()
	return Rect2()


## Screen rectangle of the name tag of a "point" step (empty otherwise).
func chip_rect() -> Rect2:
	if _pointer_title.is_empty():
		return Rect2()
	var local: Rect2 = _chip_local()
	return Rect2(get_global_transform() * local.position, local.size)


## Re-reads font scale, contrast and colours.
func refresh_theme() -> void:
	if _board == null:
		return
	ThemePalette.restyle_tree(_note)
	_gauge.apply_theme()
	_particles.refresh_style()
	for pos: Vector2i in _cells:
		_cells[pos].queue_redraw()
	for pos: Vector2i in _views:
		_views[pos].queue_redraw()
	_layout()
	queue_redraw()


# ----------------------------------------------------------------------------
# Building and layout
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
	_board.visible = _run != null and _run.level != null
	_top.queue_redraw()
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
	if _run.entropy_enabled and _run.entropy != null:
		_gauge.configure(_run.entropy)
		_gauge.visible = true
		_note.visible = true
	_delivered = PackedInt32Array()
	_delivered.resize(level.collectors.size())
	_delivered.fill(0)
	if not _run.beats.is_empty():
		_show_plan(_run.beats[0])


func _layout() -> void:
	if _board == null or _grid_size.x <= 0 or _grid_size.y <= 0:
		return
	var below: float = 0.0
	var gauge_height: float = 0.0
	var note_height: float = 0.0
	var gauge_width: float = 0.0
	# The note the run will show (it is written at the end of the demo, after
	# this layout), so its lines are reserved now.
	var note_text: String = _run.gauge_note() if _run != null else _note.text
	if _gauge.visible:
		gauge_height = _gauge.custom_minimum_size.y
		# Below the grid the note wraps at the stage's width (large text);
		# the thin row's note keeps one line (_fit_note()).
		note_height = _note_height() * float(1 if _gauge.thin else _note_lines(note_text, size.x))
		below = gauge_height + note_height + 14.0
		gauge_width = minf(_gauge_min_width(), size.x)
	var columns: float = float(_grid_size.x) + 0.9
	var rows: float = float(_grid_size.y) + 0.95
	# Half a cell of room around the grid for the marks of particles that leave it.
	var fit: float = floorf(minf(size.x / columns, (size.y - below) / rows))
	# Short of height (large text), the gauge goes to the right of the grid
	# when that gives clearly bigger cells, or when the grid does not fit
	# above it at all, and the gauge with its note (wrapped in the room from
	# the gauge's left edge to the stage's right edge, _side_room()) fits the
	# stage's height. The thin row stays below.
	var beside: bool = false
	var side_room: float = 0.0
	if _gauge.visible and not _gauge.thin:
		var side_fit: float = floorf(minf((size.x - gauge_width - 16.0) / columns, size.y / rows))
		# Bigger cells leave the note less room; at MIN_CELL it has the most.
		for cell_try: float in [clampf(side_fit, MIN_CELL, MAX_CELL), MIN_CELL]:
			side_room = _side_room(cell_try, gauge_width, _grid_size.x, size.x)
			var side_note: float = _note_height() * float(_note_lines(note_text, side_room))
			if gauge_height + 2.0 + side_note <= size.y:
				side_fit = minf(side_fit, cell_try) if cell_try == MIN_CELL else side_fit
				beside = side_fit > fit * 1.25 or (fit < MIN_CELL and side_fit > fit)
				if beside:
					fit = side_fit
					note_height = side_note
				break
	_cell = clampf(fit, MIN_CELL, MAX_CELL)
	var pixels: Vector2 = Vector2(_grid_size) * _cell
	# The words above the top row ("merge") need a line of room.
	if beside:
		# Centred as a group: the lost marks' room on both sides of the grid,
		# the gap and the gauge.
		var total: float = pixels.x + _cell * 0.9 + 16.0 + gauge_width
		_origin = Vector2((size.x - total) * 0.5 + _cell * 0.45, maxf(_cell * 0.5, (size.y - pixels.y) * 0.5)).floor()
	else:
		_origin = Vector2((size.x - pixels.x) * 0.5, maxf(_cell * 0.5, (size.y - below - pixels.y) * 0.5)).floor()
	_board.position = _origin
	_board.size = pixels
	for layer: Control in [_cells_root, _ops_root, _top]:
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
	if _gauge.visible and beside:
		var left: float = _origin.x + pixels.x + _cell * 0.45 + 16.0
		# Centred on the grid, but never past the stage's bottom edge.
		var top: float = maxf(0.0, minf(_origin.y + (pixels.y - gauge_height - note_height) * 0.5, size.y - gauge_height - 2.0 - note_height))
		_gauge.position = Vector2(left, top).floor()
		_gauge.size = Vector2(gauge_width, gauge_height)
		_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# The note starts at the gauge's left edge and may run on to the
		# stage's right edge (a long note at a large font scale).
		_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		# Label does not invalidate its minimum size for this; the size below
		# would be clamped to the old one-line width.
		_note.update_minimum_size()
		_note.position = Vector2(_gauge.position.x, _gauge.position.y + gauge_height + 2.0)
		_set_note_size(Vector2(maxf(gauge_width, floorf(size.x - _gauge.position.x)), note_height))
	elif _gauge.visible:
		_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var width: float = clampf(maxf(pixels.x, gauge_width), 120.0, size.x)
		_gauge.position = Vector2((size.x - width) * 0.5, _origin.y + pixels.y + _cell * 0.3 + 8.0).floor()
		_gauge.size = Vector2(width, gauge_height)
		# One line, or (large text) wrapped at the stage's width; the thin
		# row's note shrinks to one line instead (_fit_note()).
		_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if note_height > _note_height() else TextServer.AUTOWRAP_OFF
		_note.update_minimum_size()
		_note.position = Vector2(0.0, _gauge.position.y + gauge_height + 2.0)
		_fit_note()
		_set_note_size(Vector2(size.x, note_height))
	_top.queue_redraw()


## Gives the note its box. A wrapping Label measures its least height at
## the width it had, so the width is set first and the height after it
## (else a note that wrapped in a narrower box keeps that box's height).
func _set_note_size(box: Vector2) -> void:
	_note.size = Vector2(box.x, 0.0)
	_note.update_minimum_size()
	_note.size = box


## The least size that shows `run`'s demo (by default the one on the stage)
## at MIN_CELL with the room _layout() keeps around the grid, and its gauge
## and note below it at the gauge's least width (Vector2.ZERO with no
## demo). The full gauge's note is counted wrapped at `width` (at least the
## least width), as _layout() wraps it. The sideways and the upright
## tutorial panels keep their picture at least this tall; they ask with the
## step's run before show_run(), as they lay out first.
func least_size(run: TutorialDemo = null, width: float = 0.0) -> Vector2:
	var grid: Vector2i = _grid_size
	var gauge: bool = _gauge.visible
	if run != null:
		grid = run.level.grid_size if run.level != null else Vector2i.ZERO
		gauge = run.entropy_enabled and run.entropy != null
	if grid.x <= 0 or grid.y <= 0:
		return Vector2.ZERO
	var least: Vector2 = Vector2((float(grid.x) + 0.9) * MIN_CELL, (float(grid.y) + 0.95) * MIN_CELL + MIN_CELL * 0.5)
	if gauge:
		least.x = maxf(least.x, _gauge_min_width())
		if thin_gauge:
			# The note fits one line at the text floor (_fit_note()).
			var note: String = run.gauge_note() if run != null else _note.text
			if not note.is_empty():
				least.x = maxf(least.x, _note.get_theme_font(&"font").get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.MIN_TEXT_PX).x + 1.0)
			# Exactly what _layout() takes at MIN_CELL below: half a cell
			# above the grid, the grid, 0.3 cell + 8 px, the thin row, 2 px
			# and the note.
			least.y = (float(grid.y) + 0.8) * MIN_CELL + 10.0 + _gauge.custom_minimum_size.y + _note_height()
		else:
			# The same below the grid with the full gauge, its note wrapped.
			var text: String = run.gauge_note() if run != null else _note.text
			var lines: int = _note_lines(text, maxf(least.x, width))
			var gauge_h: float = _gauge.custom_minimum_size.y
			least.y = (float(grid.y) + 0.8) * MIN_CELL + 10.0 + gauge_h + _note_height() * float(lines)
			# Or beside the grid, when `width` has room for it (_layout()
			# takes that form when the grid does not fit above the gauge).
			var gauge_w: float = _gauge_min_width()
			if width > 0.0 and width >= (float(grid.x) + 0.9) * MIN_CELL + 16.0 + gauge_w:
				var side_lines: int = _note_lines(text, _side_room(MIN_CELL, gauge_w, grid.x, width))
				var side_y: float = maxf((float(grid.y) + 0.95) * MIN_CELL, gauge_h + 2.0 + _note_height() * float(side_lines))
				least.y = minf(least.y, side_y)
	return least.ceil()


## The height of one line of the gauge's note.
static func _note_height() -> float:
	return float(ThemePalette.font_size(15)) * 1.5


## With the gauge beside the grid (cells `cell` px, `columns` grid columns,
## a stage `width` px wide), the room from the gauge's left edge to the
## stage's right edge: the gauge's width and half of what the centred group
## leaves free. The note wraps in it.
static func _side_room(cell: float, gauge_width: float, columns: int, width: float) -> float:
	var total: float = (float(columns) + 0.9) * cell + 16.0 + gauge_width
	return gauge_width + maxf(0.0, floorf((width - total) * 0.5))


## How many lines the gauge note `text` takes wrapped at `width` (as the
## Label wraps it, AUTOWRAP_WORD_SMART at its font size); 1 with no text,
## no width, or when it fits one line.
func _note_lines(text: String, width: float) -> int:
	if text.is_empty() or width <= 0.0:
		return 1
	var face: Font = _note.get_theme_font(&"font")
	var font_size: int = ThemePalette.font_size(15)
	if face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= width:
		return 1
	var wrapped: Vector2 = face.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, -1,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
	return maxi(1, roundi(wrapped.y / face.get_height(font_size)))


## The gauge is never narrower than its two labels side by side, so they
## cannot overlap at a large font scale. The thin form draws no labels: its
## own least width.
func _gauge_min_width() -> float:
	if _gauge.thin:
		return _gauge.custom_minimum_size.x
	var face: Font = ThemePalette.font()
	var label_size: int = ThemePalette.font_size(14)
	var labels: float = 0.0
	# The gauge's own label templates (entropy_gauge.gd), at their widest.
	for text: String in [(I18n.t("Chaos %d%%") % 100).to_upper(), (I18n.t("Order %d%%") % 100).to_upper()]:
		labels += face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label_size).x
	return maxf(260.0, ceilf(labels + 24.0))


func _place_view(view: OperatorView) -> void:
	view.position = Vector2(view.grid_pos) * _cell
	view.size = Vector2(_cell, _cell)
	view.queue_redraw()


func _center(pos: Vector2i) -> Vector2:
	return (Vector2(pos) + Vector2(0.5, 0.5)) * _cell


func _in_grid(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.y >= 0 and pos.x < _grid_size.x and pos.y < _grid_size.y


## Keeps a pixel position within `margin` cells of the grid.
func _clamp_to_board(at: Vector2, margin: float) -> Vector2:
	var pixels: Vector2 = Vector2(_grid_size) * _cell
	var slack: float = _cell * margin
	return Vector2(clampf(at.x, -slack, pixels.x + slack), clampf(at.y, -slack, pixels.y + slack))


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
	_top.queue_redraw()


func _show_note() -> void:
	if not _gauge.visible or _run == null or _run.entropy == null:
		return
	# The words say it (inside / outside / Overlord / Basis); the colour only repeats it.
	_note.text = _run.gauge_note()
	ThemePalette.style_label(_note, 15, ThemePalette.good() if _run.in_zone else ThemePalette.danger())
	_fit_note()


## With the thin gauge (a sideways phone) the one-line note shrinks until it
## fits the stage's width, never under the text floor (UiStyle.MIN_TEXT_PX).
func _fit_note() -> void:
	if not _gauge.thin or _note.text.is_empty():
		return
	var base: int = ThemePalette.font_size(15)
	var face: Font = _note.get_theme_font(&"font")
	var width: float = face.get_string_size(_note.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, base).x
	var fitted: int = base
	if width > size.x and width > 0.0:
		fitted = maxi(UiStyle.MIN_TEXT_PX, floori(float(base) * size.x / width))
	_note.add_theme_font_size_override(&"font_size", fitted)
	_note.update_minimum_size()


func _draw_top() -> void:
	if _grid_size.x <= 0:
		return
	var canvas: Control = _top
	var pixels: Vector2 = Vector2(_grid_size) * _cell
	# The board's plate rim in miniature: a chamfered outline (no fill, it
	# lies over the cells) in the board's rim colour, so the demo reads as the board.
	var hc: bool = UiStyle.high_contrast()
	var rim: ThemePalette.ChamferStyleBox = UiStyle.box(Color(0.0, 0.0, 0.0, 0.0), UiStyle.color(&"line.board"),
		UiStyle.BORDER_CONTROL if hc else 2, UiStyle.CUT_M, 0.0, 0.0, ThemePalette.ChamferStyleBox.CORNERS_DIAGONAL)
	rim.draw(canvas.get_canvas_item(), Rect2(Vector2.ZERO, pixels).grow(3.0))
	for tap: Dictionary in _taps:
		var tap_cell: Vector2i = tap["cell"]
		var age: float = tap["age"]
		var t: float = clampf(age / TAP_SECONDS, 0.0, 1.0)
		var ring: Color = ThemePalette.focus()
		canvas.draw_circle(_center(tap_cell), _cell * 0.12, Color(ring.r, ring.g, ring.b, 0.9 * (1.0 - t)))
		canvas.draw_arc(_center(tap_cell), _cell * (0.16 + 0.34 * t), 0.0, TAU, 32, Color(UiStyle.color(&"bg.base"), 0.7 * (1.0 - t)), 6.0, true)
		canvas.draw_arc(_center(tap_cell), _cell * (0.16 + 0.34 * t), 0.0, TAU, 32, Color(ring.r, ring.g, ring.b, 1.0 - t * t), 3.0, true)
	if not _action_mark.is_empty():
		_draw_action(canvas, _action_mark, 1.0)
	if _frame != null:
		_draw_frame(canvas, _frame, _frame_alpha)


## The mark a shown plan action leaves, so a still picture says what was done:
##   place   corner brackets around the cell (the cursor that put it there)
##   rotate  a round arrow around the tile
##   move    a dashed outline where it stood and an arrow to where it went
##   remove  a dashed outline where it stood
func _draw_action(canvas: Control, action: Dictionary, alpha: float) -> void:
	var op: String = action["op"]
	var cell: Vector2i = action["cell"]
	var from: Vector2i = action["from"]
	var ink: Color = ThemePalette.focus()
	ink.a = alpha
	var shadow: Color = Color(UiStyle.color(&"bg.base"), 0.75 * alpha)
	match op:
		"move":
			_draw_move(canvas, from, cell, alpha)
		"remove":
			_draw_dashed_cell(canvas, cell, ink)
		"rotate":
			var center: Vector2 = _center(cell)
			# Clockwise, like the turn itself: from the left, over the top.
			var radius: float = _cell * 0.53
			var sweep_from: float = -PI * 0.95
			var sweep_to: float = PI * 0.12
			canvas.draw_arc(center, radius, sweep_from, sweep_to, 28, shadow, 8.0, true)
			canvas.draw_arc(center, radius, sweep_from, sweep_to, 28, ink, 4.0, true)
			var tip: Vector2 = center + Vector2(cos(sweep_to), sin(sweep_to)) * radius
			var tangent: Vector2 = Vector2(-sin(sweep_to), cos(sweep_to))
			ThemePalette.draw_arrow_head(canvas, tip + tangent * (_cell * 0.24 + 3.0), tangent, _cell * 0.3 + 5.0, _cell * 0.26 + 6.0, shadow)
			ThemePalette.draw_arrow_head(canvas, tip + tangent * _cell * 0.24, tangent, _cell * 0.28, _cell * 0.22, ink)
		_:
			var ring: Rect2 = Rect2(Vector2(cell) * _cell, Vector2(_cell, _cell)).grow(-2.0)
			var corner: float = _cell * 0.22
			for point: Vector2 in [ring.position, Vector2(ring.end.x, ring.position.y), ring.end, Vector2(ring.position.x, ring.end.y)]:
				var inward: Vector2 = (ring.get_center() - point).sign()
				canvas.draw_line(point, point + Vector2(inward.x * corner, 0.0), shadow, 7.0)
				canvas.draw_line(point, point + Vector2(0.0, inward.y * corner), shadow, 7.0)
				canvas.draw_line(point, point + Vector2(inward.x * corner, 0.0), ink, 4.0)
				canvas.draw_line(point, point + Vector2(0.0, inward.y * corner), ink, 4.0)


func _draw_dashed_cell(canvas: Control, cell: Vector2i, ink: Color) -> void:
	var old: Rect2 = Rect2(Vector2(cell) * _cell, Vector2(_cell, _cell)).grow(-_cell * 0.1)
	var corners: Array[Vector2] = [old.position, Vector2(old.end.x, old.position.y), old.end, Vector2(old.position.x, old.end.y)]
	for i: int in 4:
		ThemePalette.draw_dotted_line(canvas, corners[i], corners[(i + 1) % 4], ink, 2.0, _cell * 0.09, _cell * 0.07)


## An operator was moved: a dashed outline where it stood and an arrow to
## where it went.
func _draw_move(canvas: Control, from: Vector2i, to: Vector2i, alpha: float) -> void:
	var ink: Color = ThemePalette.focus()
	ink.a = alpha
	var shadow: Color = Color(UiStyle.color(&"bg.base"), 0.75 * alpha)
	_draw_dashed_cell(canvas, from, ink)
	var start: Vector2 = _center(from)
	var end: Vector2 = _center(to)
	var direction: Vector2 = (end - start).normalized()
	end -= direction * _cell * 0.5
	canvas.draw_line(start, end, shadow, 7.0, true)
	canvas.draw_line(start, end - direction * _cell * 0.1, ink, 3.0, true)
	ThemePalette.draw_arrow_head(canvas, end + direction * 2.0, direction, _cell * 0.24 + 3.0, _cell * 0.3 + 4.0, shadow)
	ThemePalette.draw_arrow_head(canvas, end, direction, _cell * 0.22, _cell * 0.26, ink)


func _draw_frame(canvas: Control, picture: TutorialDemo.Frame, alpha: float) -> void:
	var high_contrast: bool = ThemePalette.high_contrast()
	var width: float = 3.5 if high_contrast else 2.5
	var dash: float = maxf(3.0, _cell * 0.08)
	var line_alpha: float = (0.95 if high_contrast else 0.75) * alpha
	var text_size: int = ThemePalette.fitted_font_size(_cell, 0.23, 0.32)

	for action: Dictionary in picture.actions:
		_draw_action(canvas, action, alpha)

	# Where particles went: a dotted path with an arrow head on every stretch.
	for segment: Dictionary in picture.segments:
		var from: Vector2i = segment["from"]
		var to: Vector2i = segment["to"]
		var type: int = segment["type"]
		var leaves: bool = segment["exit"]
		var color: Color = ThemePalette.particle_color(type).lightened(0.3)
		color.a = line_alpha
		var start: Vector2 = _center(from)
		var end: Vector2 = _center(to)
		if leaves:
			end = start.lerp(end, 0.62)
		ThemePalette.draw_dotted_line(canvas, start, end, color, width, dash, dash)
		ThemePalette.draw_arrow_head(canvas, start.lerp(end, 0.66), end - start, _cell * 0.13, _cell * 0.13, color)

	# One drawing of every particle on its way (shape, density). Different
	# particles on the same spot sit on their travel line, like a stack on
	# the board (StackLine), each line drawn from its back.
	var spots: Array[Vector2] = []
	var sharing: Dictionary[Vector2, Array] = {}
	for ghost: Dictionary in picture.ghosts:
		var spot: Vector2 = ghost["at"]
		if not sharing.has(spot):
			var new_group: Array[Dictionary] = []
			sharing[spot] = new_group
			spots.append(spot)
		var group: Array[Dictionary] = sharing[spot]
		group.append(ghost)
	for spot: Vector2 in spots:
		var group: Array[Dictionary] = sharing[spot]
		var together: int = group.size()
		var dirs: Array[Vector2i] = []
		var densities: Array[int] = []
		for ghost: Dictionary in group:
			var ghost_dir: Vector2i = ghost["dir"]
			var ghost_density: int = ghost["density"]
			dirs.append(ghost_dir)
			densities.append(ghost_density)
		var ghost_scale: float = StackLine.fit_scale(dirs, densities, _cell, 0.9 * ParticleSpawner.stack_scale(together).x)
		var slots: Array[Dictionary] = StackLine.slots(dirs, densities, _cell, ghost_scale)
		var by_order: Array[int] = []
		by_order.resize(together)
		for index: int in together:
			var order: int = slots[index]["order"]
			by_order[order] = index
		for index: int in by_order:
			var ghost: Dictionary = group[index]
			var slot: Dictionary = slots[index]
			var ghost_type: int = ghost["type"]
			var density: int = ghost["density"]
			var state: int = ghost["state"]
			var count: int = ghost["count"]
			var dir: Vector2i = ghost["dir"]
			var offset: Vector2 = slot["offset"]
			var digit: bool = slot["digit"]
			var radius: float = Particle.radius_for(density, _cell) * ghost_scale
			var at: Vector2 = spot * _cell + offset
			at = Vector2(clampf(at.x, radius, _pixels_x() - radius), clampf(at.y, radius, _pixels_y() - radius))
			Particle.draw_icon(canvas, at, radius, ghost_type, state, str(density) if digit else "", alpha, false, Vector2(dir))
			if count > 1:
				ThemePalette.draw_text_centered(
					canvas, at + Vector2(radius * 1.05, radius * 1.0), "x%d" % count, text_size,
					Color(UiStyle.color(&"text.primary"), alpha), 5, Color(UiStyle.color(&"bg.base"), alpha))

	# Where they ended: a tick on a collector, a cross and "lost" elsewhere.
	for end_mark: Dictionary in picture.ends:
		var pos: Vector2i = end_mark["pos"]
		var kind: StringName = end_mark["kind"]
		if kind == TutorialDemo.END_COLLECT:
			var good: Color = ThemePalette.good()
			var badge: Vector2 = (Vector2(pos) + Vector2(0.82, 0.18)) * _cell
			var badge_radius: float = _cell * 0.16
			canvas.draw_circle(badge, badge_radius + 2.0, Color(UiStyle.color(&"bg.base"), 0.85 * alpha))
			canvas.draw_circle(badge, badge_radius, Color(good.r, good.g, good.b, alpha))
			canvas.draw_polyline(PackedVector2Array([
				badge + Vector2(-0.5, 0.0) * badge_radius, badge + Vector2(-0.12, 0.4) * badge_radius,
				badge + Vector2(0.55, -0.42) * badge_radius,
			]), Color(UiStyle.color(&"bg.base"), alpha), maxf(2.0, badge_radius * 0.28), true)
		elif _cells.has(pos) and _cells[pos].kind == GameTypes.CellKind.COLLECTOR:
			# Rejected by a collector: a cross badge, opposite the tick.
			var refused: Color = ThemePalette.danger()
			var corner: Vector2 = (Vector2(pos) + Vector2(0.18, 0.18)) * _cell
			var corner_radius: float = _cell * 0.16
			canvas.draw_circle(corner, corner_radius + 2.0, Color(UiStyle.color(&"bg.base"), 0.85 * alpha))
			canvas.draw_circle(corner, corner_radius, Color(refused.r, refused.g, refused.b, alpha))
			var reach: float = corner_radius * 0.48
			var stroke: float = maxf(2.0, corner_radius * 0.3)
			canvas.draw_line(corner + Vector2(-reach, -reach), corner + Vector2(reach, reach), Color(UiStyle.color(&"text.primary"), alpha), stroke, true)
			canvas.draw_line(corner + Vector2(-reach, reach), corner + Vector2(reach, -reach), Color(UiStyle.color(&"text.primary"), alpha), stroke, true)
		else:
			var bad: Color = ThemePalette.danger().lightened(0.15)
			bad.a = alpha
			var cross: Vector2 = _clamp_to_board(_center(pos), 0.12)
			var arm: float = _cell * 0.2
			var shadow: Color = Color(UiStyle.color(&"bg.base"), 0.85 * alpha)
			canvas.draw_line(cross + Vector2(-arm, -arm), cross + Vector2(arm, arm), shadow, 8.0, true)
			canvas.draw_line(cross + Vector2(-arm, arm), cross + Vector2(arm, -arm), shadow, 8.0, true)
			canvas.draw_line(cross + Vector2(-arm, -arm), cross + Vector2(arm, arm), bad, 4.0, true)
			canvas.draw_line(cross + Vector2(-arm, arm), cross + Vector2(arm, -arm), bad, 4.0, true)
			_draw_label(canvas, cross + Vector2(0.0, arm + float(text_size) * 0.75), I18n.t("lost"), text_size, bad)

	# A waiting Observer's marks as they went (spec 15.29): one group of
	# marks per change, oldest first, with a small arrow between; "no mark"
	# is a small dot. Above the cell, where an operator's word would go.
	for trail_index: int in picture.waiting_trail:
		_draw_waiting_trail(canvas, trail_index, picture.waiting_trail[trail_index], text_size, alpha)

	# What every operator did, as a word on its top edge.
	var stacked: Dictionary[Vector2i, int] = {}
	for label: Dictionary in picture.labels:
		var label_pos: Vector2i = label["pos"]
		var text: String = label["text"]
		var label_kind: StringName = label["kind"]
		var is_bad: bool = label["bad"]
		var slot: int = stacked.get(label_pos, 0)
		stacked[label_pos] = slot + 1
		var color: Color = ThemePalette.text()
		if label_kind == &"combo":
			color = UiStyle.color(&"status.warn")
		elif is_bad:
			color = ThemePalette.danger().lightened(0.25)
		color.a = alpha
		# Above the cell, clear of the tile and of the frame around it.
		var anchor: Vector2 = Vector2(
			(float(label_pos.x) + 0.5) * _cell,
			float(label_pos.y) * _cell - float(text_size) * (0.85 + 1.25 * float(slot)) - 4.0)
		_draw_label(canvas, anchor, text, text_size, color)


## The trail of marks of waiting Observer `index` (TutorialDemo.Frame
## .waiting_trail), centred above its cell: shape only (GridCell's mark, a
## stage.muted dot for none, stage.muted arrows), never red.
func _draw_waiting_trail(canvas: Control, index: int, trail: PackedInt32Array, text_size: int, alpha: float) -> void:
	if _run == null or _run.level == null or index >= _run.level.collectors.size() or trail.size() < 2:
		return
	var pos: Vector2i = _run.level.collectors[index].pos
	var radius: float = maxf(3.0, minf(_cell * 0.07, float(text_size) * 0.38))
	var mark_step: float = radius * 2.5
	var gap: float = radius * 3.2
	var widths: PackedFloat32Array = PackedFloat32Array()
	var total: float = 0.0
	for marks: int in trail:
		var width: float = mark_step * float(maxi(1, marks))
		widths.append(width)
		total += width
	total += gap * float(trail.size() - 1)
	var muted: Color = ThemePalette.stage_muted()
	muted.a *= alpha
	var y: float = float(pos.y) * _cell - float(text_size) * 0.85 - 4.0
	var x: float = (float(pos.x) + 0.5) * _cell - total * 0.5
	x = clampf(x, -_origin.x + 4.0, maxf(-_origin.x + 4.0, size.x - _origin.x - total - 4.0))
	y = maxf(y, -_origin.y + radius + 2.0)
	var backing: Rect2 = Rect2(Vector2(x - radius, y - radius * 1.6), Vector2(total + radius * 2.0, radius * 3.2))
	canvas.draw_rect(backing, Color(UiStyle.color(&"bg.base"), 0.7 * alpha))
	for i: int in trail.size():
		var marks: int = trail[i]
		var width: float = widths[i]
		if marks <= 0:
			canvas.draw_circle(Vector2(x + width * 0.5, y), radius * 0.45, muted)
		else:
			for k: int in marks:
				GridCell.draw_waiting_mark(canvas, Vector2(x + mark_step * (float(k) + 0.5), y), radius, alpha)
		x += width
		if i < trail.size() - 1:
			ThemePalette.draw_arrow_head(canvas, Vector2(x + gap * 0.62, y), Vector2.RIGHT, radius * 1.1, radius * 1.1, muted)
			x += gap


func _pixels_x() -> float:
	return float(_grid_size.x) * _cell


func _pixels_y() -> float:
	return float(_grid_size.y) * _cell


## Outlined text centred on `at` (board pixels), kept inside the stage.
func _draw_label(canvas: Control, at: Vector2, text: String, text_size: int, color: Color) -> void:
	var half: float = ThemePalette.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size).x * 0.5 + 4.0
	var left: float = -_origin.x + half
	var right: float = size.x - _origin.x - half
	var x: float = at.x if left > right else clampf(at.x, left, right)
	var y: float = maxf(at.y, -_origin.y + float(text_size) * 0.6)
	ThemePalette.draw_text_centered(canvas, Vector2(x, y), text, text_size, color, 6, Color(UiStyle.color(&"bg.base"), color.a))


# ----------------------------------------------------------------------------
# "Point" steps: a name tag
# ----------------------------------------------------------------------------

func _chip_local() -> Rect2:
	var text_size: int = ThemePalette.font_size(20)
	var extent: Vector2 = ThemePalette.font().get_string_size(_pointer_title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, text_size)
	var chip: Vector2 = Vector2(minf(extent.x + 36.0, maxf(60.0, size.x - 8.0)), float(text_size) * chip_lines())
	if _pointer_y < 0.0:
		return Rect2(((size - chip) * 0.5).floor(), chip)
	var local_y: float = (get_global_transform().affine_inverse() * Vector2(0.0, _pointer_y)).y
	var top: float = clampf(local_y - chip.y * 0.5, 0.0, maxf(0.0, size.y - chip.y))
	return Rect2(Vector2(maxf(0.0, size.x - chip.x - 28.0), top).floor(), chip)


## The name tag's height in font-20 text heights (see tight_chip).
func chip_lines() -> float:
	return CHIP_LINES_TIGHT if tight_chip else CHIP_LINES


func _draw() -> void:
	if _pointer_title.is_empty():
		return
	var chip: Rect2 = _chip_local()
	var accent: Color = ThemePalette.accent()
	var box: ThemePalette.ChamferStyleBox = ThemePalette.panel_stylebox(Color(accent.r, accent.g, accent.b, 0.14), accent, 10, 0)
	box.set_border_width_all(2)
	box.draw(get_canvas_item(), chip)
	ThemePalette.draw_text_centered(
		self, chip.get_center(), _pointer_title, ThemePalette.font_size(20), ThemePalette.text(),
		4 if ThemePalette.high_contrast() else 0)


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
			set_process(false)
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
			_taps.append({"cell": tap_cell, "age": 0.0})
			_top.queue_redraw()
		&"act":
			var beat_index: int = entry["beat"]
			var action_index: int = entry["action"]
			var action: Dictionary = _run.beats[beat_index].actions[action_index]
			var layout: Array[Dictionary] = action["layout"]
			var cell: Vector2i = action["cell"]
			var op: String = action["op"]
			_sync_views(layout, cell)
			_action_mark = {"op": op, "cell": cell, "from": action["from"]}
			if op == "move":
				var moved: OperatorView = _views.get(cell)
				if moved != null:
					moved.appear()
			_top.queue_redraw()
			_reach_cue(beat_index, action_index, -1)
		&"step":
			var beat_index: int = entry["beat"]
			var step_index: int = entry["step"]
			_action_mark = {}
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
	if not _playing:
		set_process(false)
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
			_top.queue_redraw()
	if _entry_t >= seconds:
		if kind == &"step" and not _replay.is_landed():
			_replay.land()
		if kind == &"settle":
			_frame_alpha = 1.0
			_top.queue_redraw()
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

func _text_size() -> int:
	return ThemePalette.fitted_font_size(_cell, 0.23, 0.32)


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
	if collector_cell != null:
		collector_cell.collected()
	_particles.add_effect(ParticleSpawner.EFFECT_COLLECT, _center(collect_pos), ThemePalette.good(), "", 0.5)


func _on_lost(event: Dictionary, where: Vector2) -> void:
	var lost_pos: Vector2i = event["pos"]
	var at: Vector2 = _clamp_to_board(where, 0.12)
	_particles.add_effect(ParticleSpawner.EFFECT_LOST, at, ThemePalette.stage_muted(), "", 0.8)
	_particles.add_effect(ParticleSpawner.EFFECT_TEXT, at + Vector2(0.0, _cell * 0.3), ThemePalette.stage_muted(), I18n.t("lost"), 1.1, _text_size())
	var lost_cell: GridCell = _cells.get(lost_pos)
	if lost_cell != null and lost_cell.kind != GameTypes.CellKind.EMPTY:
		lost_cell.refused()


## After LogReplay has removed the inputs and applied the outputs: the pill
## lights at the landing and the word for what happened floats over it (the
## operator's own light and what the beads show come from ReplayLooks).
func _on_operate(event: Dictionary) -> void:
	var pos: Vector2i = event["pos"]
	var kind: StringName = event["kind"]
	if kind == GameTypes.KIND_PASS:
		return
	var view: OperatorView = _views.get(pos)
	var at: Vector2 = _center(pos)
	var word: String = TutorialDemo.operate_word(event)
	if view != null:
		view.light_up()
	# The word for what happened, in step with it.
	var word_color: Color = ThemePalette.text()
	if TutorialDemo.discarded_density(event) > 0:
		word_color = ThemePalette.stage_muted()
	_particles.add_effect(ParticleSpawner.EFFECT_TEXT, at - Vector2(0.0, _cell * 0.42), word_color, word, 1.3, _text_size())


func _on_combo(event: Dictionary) -> void:
	var combo_name: String = GameTypes.combo_title(event)
	var multiplier: int = event["multiplier"]
	var combo_pos: Vector2i = event["pos"]
	_particles.add_effect(ParticleSpawner.EFFECT_RING, _center(combo_pos), UiStyle.color(&"status.warn"), "", 0.8)
	_particles.add_effect(
		ParticleSpawner.EFFECT_TEXT, _center(combo_pos) - Vector2(0.0, _cell * 0.75),
		UiStyle.color(&"status.warn"), "%s x%d" % [combo_name, multiplier], 1.6, _text_size())


func _on_entropy(event: Dictionary) -> void:
	var chaos: float = event["chaos"]
	_show_chaos(chaos, _text_size())


## The step has landed: the cue may be reached.
func _on_landed(step_index: int) -> void:
	var beat_index: int = _entry.get("beat", 0)
	_reach_cue(beat_index, -1, step_index)


## The gauge follows the cascade, and says by how much it just moved.
func _show_chaos(chaos: float, text_size: int) -> void:
	if not _gauge.visible:
		return
	var delta: float = chaos - _chaos_shown
	_chaos_shown = chaos
	_gauge.set_chaos(chaos, true)
	if absf(delta) < 0.5:
		return
	var rising: bool = delta > 0.0
	var color: Color = (ThemePalette.chaos_color() if rising else ThemePalette.order_color()).lightened(0.3)
	var x: float = _gauge.position.x + _gauge.size.x * chaos / GameTypes.CHAOS_MAX - _origin.x
	var y: float = _gauge.position.y - _origin.y + 4.0
	_particles.add_effect(
		ParticleSpawner.EFFECT_TEXT, Vector2(x, y), color,
		"%s%d" % ["+" if rising else "-", roundi(absf(delta))], 1.2, maxi(text_size, ThemePalette.font_size(15)))
