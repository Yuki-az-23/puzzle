extends Control
## Level select: five worlds of five levels.
##
## Each level is a card showing its number, name, stars earned (0-3) and best
## score. A level is
##   - open:        its file exists and SaveManager says it is unlocked;
##   - locked:      its file exists but the level before it has no star yet;
##   - coming soon: its file does not exist (LevelManager.has_level is false).
## Only open levels start the game (navigate &"game" {level_number}). Locked
## and coming-soon cards stay focusable so keyboard and screen-reader players
## can find out why they cannot be played; pressing one explains it.
##
## setup(params): optional {level_number: int} puts the initial focus on that
## level (used when coming back from a level).

const Shell := preload("res://src/main/main.gd")

enum CardState { OPEN, LOCKED, COMING_SOON }

const MAX_STARS: int = 3
## Above this font scale a card shows its lines one below the other.
const STACK_FONT_SCALE: float = 1.25

var _focus_level: int = 0
var _level_count: int = 0
## World number -> level numbers in it, in order.
var _worlds: Dictionary = {}

var _back_button: Button = null
var _scroll: ScrollContainer = null
var _detail_label: Label = null
var _total_label: Label = null
## Indexed by level number - 1.
var _cards: Array[Button] = []
var _contents: Array[MarginContainer] = []
var _name_labels: Array[Label] = []
var _status_labels: Array[Label] = []
var _best_labels: Array[Label] = []
var _star_rows: Array[Shell.StarRow] = []
## The two rows inside every card that stack vertically at large font scales,
## and the spacers that only make sense while they are horizontal.
var _flow_boxes: Array[BoxContainer] = []
var _spacers: Array[Control] = []
var _states: PackedInt32Array = PackedInt32Array()
## World number -> the "x of 15 stars" label of that world.
var _world_star_labels: Dictionary = {}


func setup(params: Dictionary) -> void:
	var value: Variant = params.get("level_number", 0)
	if value is int or value is float:
		var number: float = value
		_focus_level = int(number)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_collect_levels()
	_build()
	_refresh()
	var settings_node: Shell.SettingsScript = Shell.settings()
	if settings_node != null:
		settings_node.setting_changed.connect(_on_setting_changed)
	var save_node: Shell.SaveScript = Shell.saves()
	if save_node != null:
		save_node.progress_changed.connect(_refresh)

	var start: Button = card_for(_initial_level())
	if start == null:
		start = _back_button
	Shell.focus_silently(start)
	# The scroll position can only follow once the layout has settled.
	get_tree().create_timer(0.05).timeout.connect(_reveal_focus)
	Shell.announce("Level select. %s." % _total_label.text)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		handle_back()


## Back / Escape: return to the title screen.
func handle_back() -> bool:
	Shell.go_to(Shell.SCREEN_TITLE, {})
	return true


## The card of level `n`, or null.
func card_for(n: int) -> Button:
	if n < 1 or n > _cards.size():
		return null
	return _cards[n - 1]


## CardState of level `n`.
func state_of(n: int) -> int:
	var level_node: Shell.LevelsScript = Shell.levels()
	var save_node: Shell.SaveScript = Shell.saves()
	if level_node == null or not level_node.has_level(n):
		return CardState.COMING_SOON
	if save_node == null or not save_node.is_unlocked(n):
		return CardState.LOCKED
	return CardState.OPEN


func _collect_levels() -> void:
	var level_node: Shell.LevelsScript = Shell.levels()
	_level_count = level_node.get_level_count() if level_node != null else 0
	_worlds.clear()
	for n: int in range(1, _level_count + 1):
		var world: int = level_node.world_of(n)
		if not _worlds.has(world):
			var empty: Array[int] = []
			_worlds[world] = empty
		var members: Array[int] = _worlds[world]
		members.append(n)


func _initial_level() -> int:
	if _focus_level >= 1 and _focus_level <= _level_count:
		return _focus_level
	for n: int in range(_level_count, 0, -1):
		if state_of(n) == CardState.OPEN:
			return n
	return 1 if _level_count > 0 else 0


func _build() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.name = "Margin"
	margin.add_theme_constant_override(&"margin_left", 40)
	margin.add_theme_constant_override(&"margin_right", 40)
	margin.add_theme_constant_override(&"margin_top", 24)
	margin.add_theme_constant_override(&"margin_bottom", 16)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var layout: VBoxContainer = VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override(&"separation", 12)
	margin.add_child(layout)

	var header: HBoxContainer = HBoxContainer.new()
	header.name = "Header"
	header.add_theme_constant_override(&"separation", 16)
	layout.add_child(header)

	_back_button = Shell.make_button("Back", &"button", "Returns to the title screen.")
	_back_button.name = "BackButton"
	_back_button.pressed.connect(handle_back)
	header.add_child(_back_button)

	var title: Label = Shell.make_label("Level Select", 32, &"text")
	title.name = "Title"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var total_icon: Shell.StarRow = Shell.StarRow.new()
	total_icon.total = 1
	total_icon.earned = 1
	total_icon.base_size = 22.0
	total_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(total_icon)
	_total_label = Shell.make_label("", 20, &"text")
	_total_label.name = "TotalStars"
	header.add_child(_total_label)

	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	layout.add_child(_scroll)

	var scroll_margin: MarginContainer = MarginContainer.new()
	scroll_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Room for the focus outline, which is drawn outside the card.
	scroll_margin.add_theme_constant_override(&"margin_left", 6)
	scroll_margin.add_theme_constant_override(&"margin_right", 14)
	scroll_margin.add_theme_constant_override(&"margin_top", 6)
	scroll_margin.add_theme_constant_override(&"margin_bottom", 6)
	_scroll.add_child(scroll_margin)

	var worlds_box: VBoxContainer = VBoxContainer.new()
	worlds_box.name = "Worlds"
	worlds_box.add_theme_constant_override(&"separation", 18)
	scroll_margin.add_child(worlds_box)

	_cards.resize(_level_count)
	_contents.resize(_level_count)
	_name_labels.resize(_level_count)
	_status_labels.resize(_level_count)
	_best_labels.resize(_level_count)
	_star_rows.resize(_level_count)
	_states.resize(_level_count)

	var level_node: Shell.LevelsScript = Shell.levels()
	var world_numbers: Array = _worlds.keys()
	world_numbers.sort()
	var columns: int = 1
	for world: int in world_numbers:
		var members: Array[int] = _worlds[world]
		columns = maxi(columns, members.size())
	for world: int in world_numbers:
		var members: Array[int] = _worlds[world]
		var section: VBoxContainer = VBoxContainer.new()
		section.name = "World_%d" % world
		section.add_theme_constant_override(&"separation", 8)
		worlds_box.add_child(section)

		var world_header: HBoxContainer = HBoxContainer.new()
		world_header.add_theme_constant_override(&"separation", 12)
		section.add_child(world_header)
		var world_title: Label = Shell.make_label("World %d: %s" % [world, level_node.world_name(world)], 22, &"accent")
		world_title.name = "WorldTitle"
		world_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		world_header.add_child(world_title)
		var world_stars: Label = Shell.make_label("", 16, &"muted")
		world_stars.name = "WorldStars"
		world_header.add_child(world_stars)
		_world_star_labels[world] = world_stars

		var grid: GridContainer = GridContainer.new()
		grid.name = "Levels"
		grid.columns = columns
		grid.add_theme_constant_override(&"h_separation", 12)
		grid.add_theme_constant_override(&"v_separation", 12)
		section.add_child(grid)
		for n: int in members:
			grid.add_child(_make_card(n))

	_detail_label = Shell.make_label("", 16, &"muted")
	_detail_label.name = "DetailLabel"
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_label.custom_minimum_size = Vector2(320.0, 0.0)
	layout.add_child(_detail_label)

	_link_focus(world_numbers)


func _make_card(n: int) -> Button:
	var card: Button = Shell.make_button("", &"card")
	card.name = "Level_%02d" % n
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.clip_contents = true
	card.pressed.connect(_on_card_pressed.bind(n))
	card.focus_entered.connect(_show_detail.bind(n))
	card.mouse_entered.connect(_show_detail.bind(n))

	var content: MarginContainer = MarginContainer.new()
	content.name = "Content"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override(&"margin_left", 12)
	content.add_theme_constant_override(&"margin_right", 12)
	content.add_theme_constant_override(&"margin_top", 8)
	content.add_theme_constant_override(&"margin_bottom", 8)
	card.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box: VBoxContainer = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override(&"separation", 2)
	content.add_child(box)

	# A plain BoxContainer: it turns vertical when the text is large (see
	# _apply_settings), so nothing has to be squeezed next to the number.
	var top: BoxContainer = BoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	var number_label: Label = Shell.make_label(str(n), 26, &"accent")
	number_label.name = "Number"
	number_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(number_label)
	var status_label: Label = Shell.make_label("", 14, &"muted")
	status_label.name = "Status"
	top.add_child(status_label)

	var name_label: Label = Shell.make_label("", 16, &"text")
	name_label.name = "LevelName"
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(name_label)

	var bottom: BoxContainer = BoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bottom)
	var stars: Shell.StarRow = Shell.StarRow.new()
	stars.name = "Stars"
	stars.total = MAX_STARS
	stars.base_size = 18.0
	stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(stars)
	var spacer: Control = Control.new()
	spacer.name = "Spacer"
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	var best_label: Label = Shell.make_label("", 14, &"muted")
	best_label.name = "Best"
	bottom.add_child(best_label)

	_cards[n - 1] = card
	_flow_boxes.append(top)
	_flow_boxes.append(bottom)
	_spacers.append(spacer)
	_contents[n - 1] = content
	_name_labels[n - 1] = name_label
	_status_labels[n - 1] = status_label
	_best_labels[n - 1] = best_label
	_star_rows[n - 1] = stars
	return card


## Arrow keys: left/right inside a world, up/down to the same column of the
## neighbouring world; up from the first world reaches the Back button.
func _link_focus(world_numbers: Array) -> void:
	for w: int in world_numbers.size():
		var members: Array[int] = _worlds[world_numbers[w]]
		for c: int in members.size():
			var card: Button = card_for(members[c])
			var left: Control = card_for(members[c - 1]) if c > 0 else card
			var right: Control = card_for(members[c + 1]) if c < members.size() - 1 else card
			var above: Control = _back_button
			if w > 0:
				var previous: Array[int] = _worlds[world_numbers[w - 1]]
				above = card_for(previous[mini(c, previous.size() - 1)])
			var below: Control = card
			if w < world_numbers.size() - 1:
				var next: Array[int] = _worlds[world_numbers[w + 1]]
				below = card_for(next[mini(c, next.size() - 1)])
			card.focus_neighbor_left = card.get_path_to(left)
			card.focus_neighbor_right = card.get_path_to(right)
			card.focus_neighbor_top = card.get_path_to(above)
			card.focus_neighbor_bottom = card.get_path_to(below)
	_back_button.focus_neighbor_left = _back_button.get_path_to(_back_button)
	_back_button.focus_neighbor_top = _back_button.get_path_to(_back_button)
	_back_button.focus_neighbor_right = _back_button.get_path_to(_back_button)
	var first: Button = card_for(1)
	if first != null:
		_back_button.focus_neighbor_bottom = _back_button.get_path_to(first)


## Re-reads progress and level files into the cards.
func _refresh() -> void:
	var level_node: Shell.LevelsScript = Shell.levels()
	var save_node: Shell.SaveScript = Shell.saves()
	var total: int = 0
	var world_totals: Dictionary = {}
	for n: int in range(1, _level_count + 1):
		var state: int = state_of(n)
		_states[n - 1] = state
		var stars: int = save_node.get_stars(n) if save_node != null else 0
		var best: int = save_node.get_best_score(n) if save_node != null else 0
		var level_name: String = _level_name(n)
		var world: int = level_node.world_of(n)
		total += stars
		world_totals[world] = int(world_totals.get(world, 0)) + stars

		var card: Button = _cards[n - 1]
		_name_labels[n - 1].text = level_name
		_star_rows[n - 1].earned = stars
		_star_rows[n - 1].visible = state == CardState.OPEN
		_best_labels[n - 1].text = ("Best %s" % Shell.format_score(best)) if (state == CardState.OPEN and best > 0) else ""
		match state:
			CardState.OPEN:
				_status_labels[n - 1].text = ""
				card.set_meta(Shell.META_KIND, &"card")
				card.accessibility_name = "Level %d, %s, %s" % [n, level_name, _stars_text(stars)]
				card.accessibility_description = ("Best score %s. Press to play." % Shell.format_score(best)) if best > 0 else "Not played yet. Press to play."
			CardState.LOCKED:
				_status_labels[n - 1].text = "Locked"
				card.set_meta(Shell.META_KIND, &"card_dim")
				card.accessibility_name = "Level %d, %s, locked" % [n, level_name]
				card.accessibility_description = "Earn at least one star on level %d to unlock it." % (n - 1)
			_:
				_status_labels[n - 1].text = "Coming soon"
				card.set_meta(Shell.META_KIND, &"card_dim")
				card.accessibility_name = "Level %d, coming soon" % n
				card.accessibility_description = "This level is not available yet."
		card.tooltip_text = "%s. %s" % [card.accessibility_name, card.accessibility_description]
		# An empty label would still take up a line once the card is stacked.
		_status_labels[n - 1].visible = not _status_labels[n - 1].text.is_empty()
		_best_labels[n - 1].visible = not _best_labels[n - 1].text.is_empty()

	for world: int in _world_star_labels:
		var label: Label = _world_star_labels[world]
		var members: Array[int] = _worlds[world]
		label.text = "%d of %d stars" % [int(world_totals.get(world, 0)), members.size() * MAX_STARS]
	_total_label.text = "%d of %d stars" % [total, _level_count * MAX_STARS]
	_apply_settings()


func _apply_settings() -> void:
	var stacked: bool = Shell.font_scale() > STACK_FONT_SCALE
	for flow: BoxContainer in _flow_boxes:
		flow.vertical = stacked
	for spacer: Control in _spacers:
		spacer.visible = not stacked
	Shell.style_tree(self)
	# Levels that cannot be played are dimmed; in high contrast the words
	# "Locked" / "Coming soon" alone carry that, at full contrast.
	var dim: float = 1.0 if Shell.is_high_contrast() else 0.6
	# A Button does not size itself to child controls, so do it by hand.
	for i: int in _cards.size():
		_contents[i].modulate = Color(1, 1, 1, 1.0 if _states[i] == CardState.OPEN else dim)
		var wanted: Vector2 = _contents[i].get_combined_minimum_size()
		_cards[i].custom_minimum_size = Vector2(170.0, maxf(96.0, wanted.y))


func _level_name(n: int) -> String:
	var level_node: Shell.LevelsScript = Shell.levels()
	var meta: Dictionary = level_node.get_level_meta(n) if level_node != null else {}
	return str(meta.get("name", "Level %d" % n))


static func _stars_text(stars: int) -> String:
	return "1 star" if stars == 1 else "%d stars" % stars


func _detail_text(n: int) -> String:
	var save_node: Shell.SaveScript = Shell.saves()
	match state_of(n):
		CardState.OPEN:
			var stars: int = save_node.get_stars(n)
			var best: int = save_node.get_best_score(n)
			var text: String = "Level %d: %s. %d of %d stars." % [n, _level_name(n), stars, MAX_STARS]
			if best > 0:
				text += " Best score %s." % Shell.format_score(best)
			else:
				text += " Not played yet."
			return text
		CardState.LOCKED:
			return "Level %d: %s is locked. Earn at least one star on level %d to unlock it." % [n, _level_name(n), n - 1]
	return "Level %d is coming soon." % n


func _show_detail(n: int) -> void:
	_detail_label.text = _detail_text(n)


func _reveal_focus() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused != null and _scroll.is_ancestor_of(focused):
		_scroll.ensure_control_visible(focused)


func _on_card_pressed(n: int) -> void:
	if state_of(n) == CardState.OPEN:
		Shell.go_to(Shell.SCREEN_GAME, {"level_number": n})
		return
	var text: String = _detail_text(n)
	_detail_label.text = text
	Shell.announce(text)


func _on_setting_changed(_key: StringName, _value: Variant) -> void:
	_apply_settings()
