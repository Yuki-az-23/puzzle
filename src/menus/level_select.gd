extends Control
## Level select: 64 levels in five worlds of uneven size (GameTypes.
## WORLD_SIZES, 31, 13, 6, 9 and 5; spec 15.40, first world design Part A),
## in the Synth Console look
## (visual style spec, section 4.2; spec 15.15). The screen reads every
## world's levels from LevelManager and assumes no world size and no level
## count.
##
## Each level is a card (a chamfered module, ButtonCard / ButtonCardDim from
## the UiStyle Theme) showing its channel number in mono, a status pip, its
## name, its stars as three LED star pips (LedStars) and its best score. A
## level is
##   - open:        its file exists and SaveManager says it is unlocked;
##   - locked:      its file exists but the level before it has no star yet;
##   - coming soon: its file does not exist (LevelManager.has_level is false).
## The status pip (StatusPip) is a lit signal LED on an open level with at
## least one star, a dark socket LED on an open level not cleared yet, and a
## lock pictogram on a locked level; a coming-soon level says "Soon". An open
## card shows its three star sockets, empty until earned.
## LOCKED (phone audit 2026-12-22): a locked card says in words what opens it
## ("LockCaption": "Win level 46 first"; the rule is one star on the level
## before) where an open card shows its stars. The words are never cut: every
## locked card says the whole sentence, in the caption's type or as far under
## it as the narrowest card needs, and where even UiStyle.MIN_TEXT_PX is too
## wide every one of them says "Win 46 first" (lock_form(),
## _fit_lock_captions()). The card's description, its tooltip and the readout
## say the rule in full.
## NAMES (phone audit 2026-12-22): a name is always whole. It wraps onto the
## lines its words need; one that needs more than NAME_LINES lines, or has a
## word wider than its card, takes a smaller type first, never under
## MIN_TEXT_PX (name_px(), _fit_name()). A row of cards is as high as its
## tallest card (_fit_card()), so a long name makes only its own row higher.
## PROGRESS (0.43.1): an open level's card description, its tooltip and the
## readout say how far the player is by one rule, progress_of(): the best
## score of a score level; only the stars of a won level that has none to
## tell (its stars count pieces); "Not won yet." where a try was finished and
## none was won; "Not played yet." on a level never finished. A try counts
## when the save has an attempt or a fail of it: a restart out of a try that is
## lost notes the fail alone (GameBoard._restart_by_player()).
## The words ("locked", "coming soon", the stars) are always in the card's
## accessibility_name, so nothing rests on the pictures or on colour.
##
## Only open levels start the game (navigate &"game" {level_number}); such a
## pick clears the first stretch lead (SaveManager.clear_first_stretch_lead(),
## first world design Part L). Locked
## and coming-soon cards stay focusable so keyboard and screen-reader players
## can find out why they cannot be played; pressing one explains it in the
## readout at the bottom ("DetailLabel") and through the announcer.
##
## Layout: each world is its heading over a grid of at most ROW_COLUMNS (5)
## cards a row in every form, so a world of 15 is three rows (1-5, 6-10, 11-15)
## and the list still reads world by world, in rows of five that line up from
## one world to the next. 64 cards do not fit one screen at any size (they did
## when there were 25): the world list scrolls in every form and follows the
## focus, and on entry the focused card (the level the screen was opened for,
## else the highest open level) is scrolled into view (_reveal_focus()).
## WHERE IT OPENS: with that card whole in view, ring included, the list's top
## edge is the top of a heading or of a row of cards, never a cut line: the
## first such place, from the list's start, that shows the card (opening_stop()).
## It stays right while the page still settles, until the player moves the
## list. Near the list's end, where the list does not scroll that far, it gets
## the missing room under its last row (_tail, less than one row). At
## larger font scales the cards stack their lines and grow. The arrow keys walk
## the visual rows in every form (_link_rows(), Main.link_lines()): Up/Down to
## the nearest card of the row above / below, also across a world's end; Up from
## the first row reaches Back; Left/Right along a row and no further, mirrored
## right to left. A card's bottom row (stars, best score) stacks above
## STACK_FONT_SCALE, and also at any font scale where that row would not fit
## across the narrowest card (_needs_stack(), checked again whenever a card
## changes width); all cards stack together. A stacked best score wraps ("Best"
## over the number) when even it is wider than the card, so a card's content
## never sticks out of its card. Lit LEDs breathe with UiStyle.glow_level()
## (never a flash); under reduced motion and in high contrast they have no glow
## (the lit fill stays). Faint static scanlines lie on the background (none
## under reduced motion or in high contrast).
##
## COMPACT (windows below 1280x720, UiStyle.is_compact(); spec 15.16): the
## screen margins are SPACE_4 at the sides and SPACE_2 at the top and bottom,
## and the cards are SPACE_2 apart, so five cards still fit a row at 960x540
## (CARD_MIN_WIDTH each), with SPACE_2 inside a card at the sides instead of
## SPACE_3 (CARD_PAD_X / CARD_PAD_X_COMPACT).
##
## PORTRAIT (spec 15.25, UiStyle.portrait_form(), built once: a flip of the
## form reopens the screen): the screen margins are SPACE_2 at the sides and
## the list keeps only the focus ring's room on the right (the scroll bar
## has its own), so each world's grid takes as many columns as fit at
## CARD_MIN_WIDTH, never more than ROW_COLUMNS (portrait_columns(): 2 at 390
## wide, 1 at 360, 3 at 600); the header and each world's header are flow
## rows, so the star counts move under the titles when they do not fit beside
## them, and the readout's text has no minimum width. The arrow keys walk the
## visual rows as in every form (re-linked after each grid sort). With large
## type ONE FULL ROW holds here too (below; since 2026-12-24: at font 2.0 the
## list was 0 px high at 320x460 and 375x553), with the same steps, except
## that at `one_line` the title shares its line with Back alone (the chip
## goes under them), at `wide_cards` the columns stay as they are and only
## the stacking goes, and at `header_scrolls` the title takes its own type
## again in the list and the readout stays under the list, its type smaller
## only as far as the list's full row needs.
##
## SIDEWAYS (spec 15.35, amended 2026-12-03: the sideways phone form,
## UiStyle.form() == FORM_SIDEWAYS, laid out at the phone's own size, about
## 568-870 x 280-390; built once like PORTRAIT): rows of five cards per world as
## in landscape, the cards sharing the list's width, each at least as wide as
## its content needs (SIDEWAYS_CARD_MIN or more); when five of those do not fit
## across (large type) the world takes as many columns as fit
## (sideways_columns()). The upright margins, flow headers and wrapping titles;
## the world list scrolls and Back, the header and the readout stay on screen.
## The arrow keys walk the visual rows as in every form (_link_rows()).
## ONE FULL ROW (owner, 2026-12-04): a fixed header that leaves the world list
## less than one full card row (the tallest card and its focus ring's room above
## and below, list_short()) has failed. While the list is short the parts around
## it give way, one step a frame (the shared driver src/ui/give_way.gd,
## GiveWay), in the order of SIDEWAYS_STEPS, each kept: `gaps` (the page's top
## and bottom margins and the gaps between header, list and readout go down to
## SPACE_1), `one_line` (Back, the title and the star chip on one line, the
## title no taller than Back or the chip: its type shrinks as far as that needs,
## never under UiStyle.MIN_TEXT_PX, GiveWay.fit_px(), _fit_side_title()),
## `wide_cards` (the cards themselves get lower before the header moves: above
## STACK_FONT_SCALE a card stacks its stars over its best score, both under a
## name of up to two lines, and with best scores saved that card (over 250 px at
## font 2.0) leaves no room for a header in a 280 px window; the card then
## stacks only when its bottom row does not fit across it (_needs_stack()), and
## each card is as wide as the stars and the widest best score need on one line
## (_fit_sideways(), _widest_bottom_row()): fewer columns, lower cards) and last
## `header_scrolls`: the title (at the smaller type of one_line) and the star
## chip move to the top of the list ("ListHead", they scroll with it), Back
## stays fixed alone at the top left, and the readout moves up beside it on that
## fixed line, its text getting smaller only as far as the line must shrink to
## leave the list its full row (the longest readout of all levels, so the line
## does not change with the focus; never under MIN_TEXT_PX,
## _fit_side_readout()). Once the fit has settled the focused card is scrolled
## into view with its ring (_reveal_focus()). A settings change starts again
## from no step (GiveWay.restart()); a resize within the form keeps the steps
## taken and only adds more while short, so a browser toolbar that shows or
## hides moves nothing, unless the view grew by more than GiveWay.REGROW_SHARE
## (GiveWay.resized()). side_steps() says which were taken. Sideways a card is
## never narrower than the longest word of any level name (_longest_name_word())
## or the short words of a locked card (_widest_lock_text()), so both keep their
## type.
##
## FILL (a window taller than the list; with 64 levels the list scrolls in
## every window the game supports, 1280x960 included, so FILL shares
## nothing today: it stays for a list that fits, e.g. while files are
## missing in a test, and fill_spare() keeps its unit test). The spare
## height of the list (the Scroll's height less what the worlds need at
## their own size) is shared among the card rows and the gaps between the
## worlds, so the list fills the window evenly: fill_spare() (pure) gives
## each card row and each gap its extra pixels, half of the spare to the
## rows first, a card growing by at most FILL_CARD_GROW of its own height
## and a gap by at most FILL_GAP_MAX; what is left stays under the last
## world. A taller card keeps its number row at its top and its stars at its
## bottom, with the name between them. It never shares more than the spare,
## so a list that fits never starts to scroll; a list that scrolls is
## unchanged. _apply_fill() runs deferred after a resize of
## the Scroll, after the cards' own height changed and after a settings
## change; fill_extra() returns what is applied now. In every form.
##
## setup(params): optional {level_number: int} puts the initial focus on that
## level (used when coming back from a level). focus_default() puts it there
## again (Main, after a layout flip).

const Shell := preload("res://src/main/main.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const ChamferStyleBox := preload("res://src/ui/chamfer_stylebox.gd")
const I18n := preload("res://src/systems/i18n.gd")
const AriaSupport := preload("res://src/ui/aria_support.gd")
const GiveWay := preload("res://src/ui/give_way.gd")
const FingerScroll := preload("res://src/ui/finger_scroll.gd")
const HeldText := preload("res://src/ui/held_text.gd")
const KeyHints := preload("res://src/ui/key_hints.gd")

enum CardState { OPEN, LOCKED, COMING_SOON }
## What the save knows of an open level (PROGRESS in the header).
enum Progress { NEW, TRIED, WON, SCORED }

const MAX_STARS: int = 3
## Lines a name takes before its type gets smaller (NAMES in the header).
const NAME_LINES: int = 2
## Above this font scale a card shows its lines one below the other.
const STACK_FONT_SCALE: float = 1.25
## Narrowest a card gets (five fit in 1280 with the margins).
const CARD_MIN_WIDTH: float = 170.0
## Most cards in one row of a world, in every form (see Layout in the
## header): a world of 15 is three rows of five.
const ROW_COLUMNS: int = 5
## Frames over which the focused card is scrolled into view on entry
## (_reveal_on_entry()).
const ENTRY_REVEAL_FRAMES: int = 3
## WHERE IT OPENS: the least free px over the first row of cards shown.
const ROW_AIR: float = 2.0
## Sideways (see the header): narrowest a card gets when five share a row.
const SIDEWAYS_CARD_MIN: float = 96.0
## Space inside a card at its left and right, normal and compact layout.
const CARD_PAD_X: int = UiStyle.SPACE_3
const CARD_PAD_X_COMPACT: int = UiStyle.SPACE_2
## Gap between the stars and the best score on a card's bottom row.
const BOTTOM_GAP: int = UiStyle.SPACE_2
## FILL (see the header): the share of the spare height the card rows get
## first, the most a card grows (of its own height) and the most a gap
## between two worlds grows (px).
const FILL_CARD_SHARE: float = 0.5
const FILL_CARD_GROW: float = 0.5
const FILL_GAP_MAX: int = 40
## SIDEWAYS, ONE FULL ROW (see the header): what gives way, in order.
const SIDE_GAPS: StringName = &"gaps"
const SIDE_ONE_LINE: StringName = &"one_line"
## _fit_side_readout(): the most lines of the readout upright in larger text.
const READOUT_LINES: int = 3
const SIDE_HEADER_SCROLLS: StringName = &"header_scrolls"
const SIDE_WIDE_CARDS: StringName = &"wide_cards"
const SIDEWAYS_STEPS: Array[StringName] = [SIDE_GAPS, SIDE_ONE_LINE, SIDE_WIDE_CARDS, SIDE_HEADER_SCROLLS]

var _focus_level: int = 0
var _level_count: int = 0
## World number -> level numbers in it, in order.
var _worlds: Dictionary = {}

var _back_button: Button = null
var _margin: MarginContainer = null
var _grids: Array[GridContainer] = []
var _scroll: ScrollContainer = null
var _detail_label: Label = null
var _detail_led: StatusPip = null
var _total_label: Label = null
var _total_icon: Shell.StarRow = null
## Indexed by level number - 1.
var _cards: Array[Button] = []
var _contents: Array[MarginContainer] = []
var _number_labels: Array[Label] = []
var _name_labels: Array[Label] = []
var _status_labels: Array[Label] = []
var _best_labels: Array[Label] = []
var _lock_labels: Array[Label] = []
var _star_rows: Array[LedStars] = []
var _pips: Array[StatusPip] = []
## The bottom row of every card, which stacks vertically at large font
## scales or when it does not fit across the card.
var _flow_boxes: Array[BoxContainer] = []
## Whether the bottom rows are stacked now (all cards alike).
var _stacked: bool = false
## The width inside the narrowest card that the names were fitted to.
var _name_room: float = INF
## Side padding inside a card now (CARD_PAD_X or CARD_PAD_X_COMPACT).
var _pad_x: int = CARD_PAD_X
var _restack_queued: bool = false
var _relink_queued: bool = false
## FILL: the list of worlds, the lowest card's height at its own size, and the
## extra height of a card row (x) and of a gap between worlds (y) now.
var _worlds_box: VBoxContainer = null
var _card_base: float = UiStyle.SIZE_TARGET
var _fill: Vector2i = Vector2i.ZERO
var _fill_queued: bool = false
## Entry reveals still to come (_reveal_on_entry()).
var _entry_reveals: int = 0
## WHERE IT OPENS: the screen is just opening, and the scroll offset
## _reveal_focus() last gave the list (-1: none).
var _entering: bool = false
var _opened_at: int = -1
## WHERE IT OPENS: the free px added under the last row.
var _tail: int = 0
var _list_margin: MarginContainer = null
## Built in the portrait form (UiStyle.portrait_form() at _ready()).
var _portrait: bool = false
## Built in the sideways phone form (UiStyle.form() at _ready()).
var _sideways: bool = false
## Upright or sideways: the narrow page rules (margins, flow headers,
## wrapping titles; see the header).
var _narrow: bool = false
## The width every card keeps at least: CARD_MIN_WIDTH, sideways the
## width its content needs (_fit_sideways()).
var _card_min: float = CARD_MIN_WIDTH
## Upright: the width of the page inside its margins and of the world list
## inside its scroll (_fit_portrait()); 0 until the first fit.
var _page_room: float = 0.0
var _list_room: float = 0.0
var _title: Label = null
var _states: PackedInt32Array = PackedInt32Array()
## World number -> the "x of 45 stars" label of that world.
var _world_star_labels: Dictionary = {}
var _world_titles: Array[Label] = []
## ONE FULL ROW (upright and sideways): the give-way driver (steps taken), the view it
## was fitted to, the page's parts that move and the place the title and
## the chip take at the top of the list.
var _give: GiveWay = null
var _side_view: Vector2 = Vector2.ZERO
var _layout: VBoxContainer = null
var _header: Container = null
var _total_chip: Control = null
var _readout: PanelContainer = null
var _list_head: HFlowContainer = null


func setup(params: Dictionary) -> void:
	var value: Variant = params.get("level_number", 0)
	if value is int or value is float:
		var number: float = value
		_focus_level = int(number)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# SRAnnouncer.PLACE_GROUP: caption_place().
	add_to_group(&"caption_place")
	_portrait = UiStyle.portrait_form()
	_sideways = UiStyle.form() == UiStyle.FORM_SIDEWAYS
	_narrow = _portrait or _sideways
	if _narrow:
		_give = GiveWay.new(self, SIDEWAYS_STEPS, list_short, _apply_side_step, _reveal_focus)
	_collect_levels()
	_build()
	# A finger scrolls the list from a card too (self: the head of the list
	# moves into it sideways).
	FingerScroll.open(_scroll, self)
	resized.connect(_fit_compact)
	_fit_compact()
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
	_show_detail(_initial_level())
	# The scroll position can only follow once the layout has settled.
	_reveal_on_entry()
	Shell.announce(I18n.t("Level select. %s.") % _total_label.text)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		handle_back()


## Lit LEDs breathe (only while neither reduced motion nor high contrast).
func _process(_delta: float) -> void:
	for pip: StatusPip in _pips:
		if pip.lit():
			pip.queue_redraw()
	_detail_led.queue_redraw()


func _draw() -> void:
	UiStyle.draw_scanlines(self, Rect2(Vector2.ZERO, size))


## Where a caption lies on this screen, in the window's coordinates
## (SRAnnouncer, A PLACE OF ITS OWN): on the readout, which writes what the
## caption says of the focused level; a box at the window's end lay half over
## it.
func caption_place() -> Rect2:
	if _readout == null or not _readout.is_visible_in_tree():
		return Rect2()
	return _readout.get_global_rect()


## The default focus (Main, after a layout flip): the card the screen opened
## on (setup's level, else the furthest open level), else Back.
func focus_default() -> void:
	var start: Button = card_for(_initial_level())
	Shell.focus_silently(start if start != null else _back_button)
	_reveal_on_entry()


## Columns of cards that fit across `room` px with `gap` px between them, at
## CARD_MIN_WIDTH each: at least 1, at most `most` (a world's levels). Pure.
static func portrait_columns(room: float, gap: float, most: int) -> int:
	var fits: int = int(floorf((room + gap) / (CARD_MIN_WIDTH + gap)))
	return clampi(fits, 1, maxi(1, most))


## Sideways: the columns of cards at least `need` px wide (never under
## SIDEWAYS_CARD_MIN) that fit across `room` px with `gap` px between
## them: at least 1, at most `most` (a world's levels). Pure.
static func sideways_columns(room: float, gap: float, need: float, most: int) -> int:
	var each: float = maxf(need, SIDEWAYS_CARD_MIN)
	var fits: int = int(floorf((room + gap) / (each + gap)))
	return clampi(fits, 1, maxi(1, most))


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


## The status pip of level `n` (tests), or null.
func pip_for(n: int) -> StatusPip:
	if n < 1 or n > _pips.size():
		return null
	return _pips[n - 1]


## The LED stars of level `n` (tests), or null.
func stars_for(n: int) -> LedStars:
	if n < 1 or n > _star_rows.size():
		return null
	return _star_rows[n - 1]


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


## The compact margins and gaps (see the header) below 1280x720.
func _fit_compact() -> void:
	var view: Vector2 = get_viewport_rect().size if size.x < 1.0 else size
	var compact: bool = UiStyle.is_compact(view)
	_margin.add_theme_constant_override(&"margin_left", UiStyle.SPACE_4 if compact else UiStyle.SPACE_8)
	_margin.add_theme_constant_override(&"margin_right", UiStyle.SPACE_4 if compact else UiStyle.SPACE_8)
	_margin.add_theme_constant_override(&"margin_top", UiStyle.SPACE_2 if compact else UiStyle.SPACE_4)
	_margin.add_theme_constant_override(&"margin_bottom", UiStyle.SPACE_2 if compact else UiStyle.SPACE_3)
	for grid: GridContainer in _grids:
		grid.add_theme_constant_override(&"h_separation", UiStyle.SPACE_2 if compact else UiStyle.SPACE_3)
		grid.add_theme_constant_override(&"v_separation", UiStyle.SPACE_2 if compact else UiStyle.SPACE_3)
	_pad_x = CARD_PAD_X_COMPACT if compact else CARD_PAD_X
	if _narrow:
		_fit_portrait(view)
	for content: MarginContainer in _contents:
		if content != null:
			content.add_theme_constant_override(&"margin_left", _pad_x)
			content.add_theme_constant_override(&"margin_right", _pad_x)
	_queue_restack()
	_queue_fill()
	if _narrow and is_inside_tree():
		# A resize within the form keeps the steps (GiveWay.resized()).
		_give.resized(_side_view, view)
		_side_view = view


## Upright: narrower side margins and as many columns as fit (see the
## header); sideways the same margins and one row of narrower cards. The room is the view less the margins, the focus ring's room on
## both sides of the list and the scroll bar's width.
func _fit_portrait(view: Vector2) -> void:
	_margin.add_theme_constant_override(&"margin_left", UiStyle.SPACE_2)
	_margin.add_theme_constant_override(&"margin_right", UiStyle.SPACE_2)
	var bar: float = _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	_page_room = view.x - 2.0 * UiStyle.SPACE_2
	_list_room = _page_room - 2.0 * _ring_px() - bar
	for grid: GridContainer in _grids:
		var gap: float = float(grid.get_theme_constant(&"h_separation"))
		if _sideways:
			continue
		var wanted: int = portrait_columns(_list_room, gap, mini(grid.get_child_count(), ROW_COLUMNS))
		if grid.columns != wanted:
			grid.columns = wanted
	if _sideways:
		_fit_sideways()
	_fit_titles()


## Sideways: every card keeps the width its content needs (its least width
## is _card_min, never under SIDEWAYS_CARD_MIN) and each world takes as
## many columns as fit, five while they do (SIDEWAYS in the header).
func _fit_sideways() -> void:
	if not _sideways or _list_room <= 0.0:
		return
	var need: float = SIDEWAYS_CARD_MIN
	for content: MarginContainer in _contents:
		if content != null:
			need = maxf(need, ceilf(content.get_combined_minimum_size().x))
	if _wide_cards():
		need = maxf(need, ceilf(_widest_bottom_row() + 2.0 * _pad_x))
	# A name wraps at word breaks: never narrower than its longest word,
	# which would break inside it ("Togethe" / "r"), or a locked card's words.
	need = maxf(need, ceilf(maxf(_longest_name_word(), _widest_lock_text()) + 2.0 * _pad_x))
	need = minf(need, _list_room)
	if not is_equal_approx(need, _card_min):
		_card_min = need
		for card: Button in _cards:
			if card != null:
				card.custom_minimum_size = Vector2(_card_min, card.custom_minimum_size.y)
	for grid: GridContainer in _grids:
		var gap: float = float(grid.get_theme_constant(&"h_separation"))
		var wanted: int = sideways_columns(_list_room, gap, _card_min, mini(grid.get_child_count(), ROW_COLUMNS))
		if grid.columns != wanted:
			grid.columns = wanted


## Upright: the screen title and the world titles wrap at word breaks when
## their text is wider than the page or the list (large font scales, long
## translations), and keep their natural width otherwise, so the flow rows
## move the star counts under them instead of squeezing them.
func _fit_titles() -> void:
	if not _narrow or _page_room <= 0.0:
		return
	_fit_side_title()
	for title: Label in _world_titles:
		_fit_wrap(title, _list_room)
	# The star counts too ("14 van 75 sterren" at font scale 2.0 is wider
	# than a 360 px page): the world counts in the list, the total in its
	# chip beside the star icon.
	for world: int in _world_star_labels:
		_fit_wrap(_world_star_labels[world] as Label, _list_room)
	if _total_label != null and _total_icon != null:
		var chip: Control = _total_label.get_parent().get_parent() as Control
		var chip_box: StyleBox = chip.get_theme_stylebox(&"panel") if chip != null else null
		var row: Container = _total_label.get_parent() as Container
		var used: float = _total_icon.get_combined_minimum_size().x
		if chip_box != null:
			used += chip_box.get_minimum_size().x
		if row != null:
			used += float(row.get_theme_constant(&"separation"))
		_fit_wrap(_total_label, (_list_room if _list_head != null and _total_chip.get_parent() == _list_head else _page_room) - used)


static func _fit_wrap(label: Label, room: float) -> void:
	if label == null:
		return
	var face: Font = label.get_theme_font(&"font")
	var px: int = label.get_theme_font_size(&"font_size")
	var natural: float = 0.0
	if face != null:
		natural = ceilf(face.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x)
	var normal: StyleBox = label.get_theme_stylebox(&"normal")
	if normal != null:
		natural += normal.get_minimum_size().x
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(minf(natural, maxf(1.0, room)), 0.0)


## Room for a card's focus ring, drawn outside the card (border 3-4 px plus
## the 2 px gap).
static func _ring_px() -> int:
	return UiStyle.BORDER_FOCUS_HIGH_CONTRAST + UiStyle.FOCUS_GAP + 1


static func _label(text: String, variation: StringName) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _build() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.name = "Margin"
	margin.add_theme_constant_override(&"margin_left", UiStyle.SPACE_8)
	margin.add_theme_constant_override(&"margin_right", UiStyle.SPACE_8)
	margin.add_theme_constant_override(&"margin_top", UiStyle.SPACE_4)
	margin.add_theme_constant_override(&"margin_bottom", UiStyle.SPACE_3)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin = margin

	var layout: VBoxContainer = VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
	margin.add_child(layout)
	_layout = layout

	# Upright the header is a flow row: the total chip moves under the
	# title when it does not fit beside it.
	var header: Container = HFlowContainer.new() if _narrow else HBoxContainer.new()
	header.name = "Header"
	_header = header
	if _narrow:
		header.add_theme_constant_override(&"h_separation", UiStyle.SPACE_4)
		header.add_theme_constant_override(&"v_separation", UiStyle.SPACE_1)
	else:
		header.add_theme_constant_override(&"separation", UiStyle.SPACE_4)
	layout.add_child(header)

	_back_button = Shell.make_button(I18n.t("Back"), &"button", I18n.t("Returns to the title screen."))
	_back_button.remove_meta(Shell.META_FONT)
	_back_button.remove_meta(Shell.META_KIND)
	_back_button.custom_minimum_size = Vector2(UiStyle.SIZE_TARGET, UiStyle.SIZE_BUTTON)
	_back_button.name = "BackButton"
	_back_button.pressed.connect(handle_back)
	header.add_child(_back_button)
	if _narrow:
		# Its own height on a line the title or the readout makes taller.
		_back_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var title: Label = _label(I18n.t("Level select"), UiStyle.HEADER_TITLE)
	title.name = "Title"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_title = title

	var total_chip: PanelContainer = PanelContainer.new()
	total_chip.name = "TotalChip"
	total_chip.theme_type_variation = UiStyle.CHIP
	total_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(total_chip)
	_total_chip = total_chip
	var total_row: HBoxContainer = HBoxContainer.new()
	total_row.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
	total_chip.add_child(total_row)
	_total_icon = Shell.StarRow.new()
	_total_icon.total = 1
	_total_icon.earned = 1
	_total_icon.base_size = float(UiStyle.TYPE_SCALE[&"label"][0])
	_total_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	total_row.add_child(_total_icon)
	_total_label = _label("", UiStyle.LABEL_NUMERIC)
	_total_label.name = "TotalStars"
	total_row.add_child(_total_label)

	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	layout.add_child(_scroll)

	var scroll_margin: MarginContainer = MarginContainer.new()
	scroll_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Room for the focus ring, which is drawn outside the card (border 3-4 px
	# plus the 2 px gap), and for the scroll bar on the right (upright only
	# the ring: the bar keeps its own width, see _fit_portrait()).
	var ring: int = _ring_px()
	scroll_margin.add_theme_constant_override(&"margin_left", ring)
	scroll_margin.add_theme_constant_override(&"margin_right", ring if _narrow else ring + UiStyle.SPACE_2)
	scroll_margin.add_theme_constant_override(&"margin_top", ring)
	scroll_margin.add_theme_constant_override(&"margin_bottom", ring)
	_scroll.add_child(scroll_margin)
	_list_margin = scroll_margin
	_tail = 0

	var worlds_box: VBoxContainer = VBoxContainer.new()
	worlds_box.name = "Worlds"
	worlds_box.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
	if _narrow:
		# ONE FULL ROW (see the header): the title and the star chip
		# move here, over the worlds, at the step header_scrolls.
		var list_box: VBoxContainer = VBoxContainer.new()
		list_box.name = "ListBox"
		list_box.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
		scroll_margin.add_child(list_box)
		_list_head = HFlowContainer.new()
		_list_head.name = "ListHead"
		_list_head.add_theme_constant_override(&"h_separation", UiStyle.SPACE_4)
		_list_head.add_theme_constant_override(&"v_separation", UiStyle.SPACE_1)
		_list_head.visible = false
		list_box.add_child(_list_head)
		list_box.add_child(worlds_box)
	else:
		scroll_margin.add_child(worlds_box)
	_worlds_box = worlds_box
	_scroll.resized.connect(_queue_fill)

	_cards.resize(_level_count)
	_contents.resize(_level_count)
	_number_labels.resize(_level_count)
	_name_labels.resize(_level_count)
	_status_labels.resize(_level_count)
	_best_labels.resize(_level_count)
	_lock_labels.resize(_level_count)
	_star_rows.resize(_level_count)
	_pips.resize(_level_count)
	_states.resize(_level_count)

	var level_node: Shell.LevelsScript = Shell.levels()
	var world_numbers: Array = _worlds.keys()
	world_numbers.sort()
	# Every world has the same columns (at most ROW_COLUMNS), so the rows
	# line up from one world to the next.
	var columns: int = 1
	for world: int in world_numbers:
		var members: Array[int] = _worlds[world]
		columns = maxi(columns, mini(members.size(), ROW_COLUMNS))
	for world: int in world_numbers:
		var members: Array[int] = _worlds[world]
		var section: VBoxContainer = VBoxContainer.new()
		section.name = "World_%d" % world
		section.add_theme_constant_override(&"separation", UiStyle.SPACE_1)
		worlds_box.add_child(section)

		# "World 1: Hum ------------------------------- 14 of 15 stars": the
		# rule between them is a patch trace from the title to the count.
		# Upright a flow row: the count moves under the title when the two
		# do not fit across.
		var world_header: Container = HFlowContainer.new() if _narrow else HBoxContainer.new()
		world_header.name = "WorldHeader"
		if _narrow:
			world_header.add_theme_constant_override(&"h_separation", UiStyle.SPACE_3)
			world_header.add_theme_constant_override(&"v_separation", 0)
		else:
			world_header.add_theme_constant_override(&"separation", UiStyle.SPACE_3)
		section.add_child(world_header)
		var world_title: Label = _label(I18n.t("World %d: %s") % [world, level_node.world_name(world)], UiStyle.HEADER_SMALL)
		world_title.name = "WorldTitle"
		world_header.add_child(world_title)
		_world_titles.append(world_title)
		var trace: HSeparator = HSeparator.new()
		trace.name = "Trace"
		trace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		trace.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		world_header.add_child(trace)
		var world_stars: Label = _label("", UiStyle.LABEL_NUMERIC)
		world_stars.name = "WorldStars"
		world_header.add_child(world_stars)
		_world_star_labels[world] = world_stars

		var grid: GridContainer = GridContainer.new()
		grid.name = "Levels"
		grid.columns = columns
		grid.add_theme_constant_override(&"h_separation", UiStyle.SPACE_3)
		grid.add_theme_constant_override(&"v_separation", UiStyle.SPACE_3)
		section.add_child(grid)
		_grids.append(grid)
		# The rows are linked by where the cards are drawn: again after
		# every sort (a change of columns or widths).
		grid.sort_children.connect(_queue_relink)
		for n: int in members:
			grid.add_child(_make_card(n))

	# The readout: one line saying what the focused card is.
	var readout: PanelContainer = PanelContainer.new()
	readout.name = "Readout"
	readout.theme_type_variation = UiStyle.PANEL_INSET
	layout.add_child(readout)
	_readout = readout
	var readout_row: HBoxContainer = HBoxContainer.new()
	readout_row.add_theme_constant_override(&"separation", UiStyle.SPACE_2)
	readout.add_child(readout_row)
	_detail_led = StatusPip.new()
	_detail_led.name = "ReadoutLed"
	_detail_led.mode = StatusPip.Mode.LED_ON
	_detail_led.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	readout_row.add_child(_detail_led)
	_detail_label = _label("", UiStyle.LABEL_MUTED)
	_detail_label.name = "DetailLabel"
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_label.custom_minimum_size = Vector2(0.0 if _narrow else 320.0, 0.0)
	HeldText.watch(_detail_label)
	readout_row.add_child(_detail_label)

	_link_focus()


func _make_card(n: int) -> Button:
	var card: Button = Shell.make_button("", &"card")
	card.remove_meta(Shell.META_FONT)
	card.remove_meta(Shell.META_KIND)
	card.theme_type_variation = UiStyle.BUTTON_CARD
	card.name = "Level_%02d" % n
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# No clip_contents: it would clip the focus ring drawn outside the card.
	card.pressed.connect(_on_card_pressed.bind(n))
	card.focus_entered.connect(_on_card_focused.bind(card, n))
	card.mouse_entered.connect(_on_card_hovered.bind(n))

	var content: MarginContainer = MarginContainer.new()
	content.name = "Content"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override(&"margin_left", _pad_x)
	content.add_theme_constant_override(&"margin_right", _pad_x)
	content.add_theme_constant_override(&"margin_top", UiStyle.SPACE_2)
	content.add_theme_constant_override(&"margin_bottom", UiStyle.SPACE_2)
	card.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A Button does not size itself to child controls: follow the content.
	content.minimum_size_changed.connect(_fit_card.bind(n))
	# Whether the bottom row fits across depends on the card's width.
	card.resized.connect(_queue_restack)

	var box: VBoxContainer = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override(&"separation", 0)
	content.add_child(box)

	# Top: channel number and status pip (always one row: both are short).
	var top: HBoxContainer = HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	var number_label: Label = _label("%02d" % n, UiStyle.LABEL_NUMERIC)
	number_label.name = "Number"
	number_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(number_label)
	var status_label: Label = _label("", UiStyle.LABEL_CAPTION)
	status_label.name = "Status"
	top.add_child(status_label)
	var pip: StatusPip = StatusPip.new()
	pip.name = "StatusPip"
	pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pip)

	var name_label: Label = _label("", UiStyle.LABEL_BODY)
	name_label.name = "LevelName"
	# NAMES in the header: _fit_name() gives it its type and its lines.
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# A taller card (FILL, a longer name beside it) keeps the stars at its
	# bottom, the name between.
	name_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(name_label)

	# Bottom: stars and best score. A plain BoxContainer: it turns vertical
	# when the text is large or the card narrow (see _apply_settings), so the
	# score is not squeezed next to the stars. The score fills the rest of
	# the row and sits at its right end (one gap, no spacer).
	var bottom: BoxContainer = BoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_constant_override(&"separation", BOTTOM_GAP)
	box.add_child(bottom)
	var stars: LedStars = LedStars.new()
	stars.name = "Stars"
	stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(stars)
	# LOCKED in the header: what opens the level, in the stars' place.
	var lock_label: Label = _label("", UiStyle.LABEL_CAPTION)
	lock_label.name = "LockCaption"
	lock_label.visible = false
	lock_label.clip_text = true
	lock_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lock_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lock_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bottom.add_child(lock_label)
	var best_label: Label = _label("", UiStyle.LABEL_NUMERIC)
	best_label.name = "Best"
	best_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	best_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	HeldText.watch(best_label)
	bottom.add_child(best_label)

	_cards[n - 1] = card
	# The top row (number + pip) stays a row: it is short at any scale.
	_flow_boxes.append(bottom)
	_contents[n - 1] = content
	_number_labels[n - 1] = number_label
	_name_labels[n - 1] = name_label
	_status_labels[n - 1] = status_label
	_best_labels[n - 1] = best_label
	_lock_labels[n - 1] = lock_label
	_star_rows[n - 1] = stars
	_pips[n - 1] = pip
	return card


## Arrow keys: Back's own links; the cards are linked by visual rows in
## every form (_link_rows(), see Layout in the header).
func _link_focus() -> void:
	_back_button.focus_neighbor_left = _back_button.get_path_to(_back_button)
	_back_button.focus_neighbor_top = _back_button.get_path_to(_back_button)
	_back_button.focus_neighbor_right = _back_button.get_path_to(_back_button)
	var first: Button = card_for(1)
	if first != null:
		_back_button.focus_neighbor_bottom = _back_button.get_path_to(first)
	_queue_relink()


## Re-links the visual rows once the layout has settled (deferred, at most
## once per frame).
func _queue_relink() -> void:
	if _relink_queued:
		return
	_relink_queued = true
	_link_rows.call_deferred()


## Every world's grid rows, top to bottom, through
## Main.link_lines() (see the header); Up from the first row reaches Back.
func _link_rows() -> void:
	_relink_queued = false
	if not is_inside_tree():
		return
	var lines: Array = []
	var world_numbers: Array = _worlds.keys()
	world_numbers.sort()
	for w: int in world_numbers.size():
		var members: Array[int] = _worlds[world_numbers[w]]
		var columns: int = maxi(1, _grids[w].columns) if w < _grids.size() else members.size()
		var line: Array[Control] = []
		for n: int in members:
			line.append(card_for(n))
			if line.size() == columns:
				lines.append(line)
				line = []
		if not line.is_empty():
			lines.append(line)
	Shell.link_lines(lines)
	if not lines.is_empty():
		for control: Control in lines[0]:
			control.focus_neighbor_top = control.get_path_to(_back_button)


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
		var by_pieces: bool = _by_pieces(n)
		var world: int = level_node.world_of(n)
		total += stars
		world_totals[world] = int(world_totals.get(world, 0)) + stars

		var card: Button = _cards[n - 1]
		_name_labels[n - 1].text = level_name
		_star_rows[n - 1].earned = stars
		_best_labels[n - 1].text = (I18n.t("Best %s") % Shell.format_score(best)) if (state == CardState.OPEN and best > 0 and not by_pieces) else ""
		var pip: StatusPip = _pips[n - 1]
		_lock_labels[n - 1].visible = state == CardState.LOCKED
		_star_rows[n - 1].visible = state != CardState.LOCKED
		match state:
			CardState.OPEN:
				_status_labels[n - 1].text = ""
				pip.mode = StatusPip.Mode.LED_ON if stars > 0 else StatusPip.Mode.LED_OFF
				card.theme_type_variation = UiStyle.BUTTON_CARD
				card.accessibility_name = I18n.t("Level %d, %s, %s") % [n, level_name, _stars_text(stars)]
				card.accessibility_description = _press_text(n)
			CardState.LOCKED:
				# The lock pictogram replaces the word on the card; the
				# accessible name still says "locked".
				_status_labels[n - 1].text = ""
				_lock_labels[n - 1].text = lock_text(n, false)
				pip.mode = StatusPip.Mode.LOCK
				card.theme_type_variation = UiStyle.BUTTON_CARD_DIM
				card.accessibility_name = I18n.t("Level %d, %s, locked") % [n, level_name]
				card.accessibility_description = I18n.t("Earn at least one star on level %d to unlock it.") % (n - 1)
			_:
				_status_labels[n - 1].text = I18n.t("Soon")
				pip.mode = StatusPip.Mode.NONE
				card.theme_type_variation = UiStyle.BUTTON_CARD_DIM
				card.accessibility_name = I18n.t("Level %d, coming soon") % n
				card.accessibility_description = I18n.t("This level is not available yet.")
		card.tooltip_text = I18n.t_noted("%s. %s (level card tooltip: name, description)") % [card.accessibility_name, card.accessibility_description]
		# An empty label would still take up a line once the card is stacked.
		_status_labels[n - 1].visible = not _status_labels[n - 1].text.is_empty()
		pip.visible = pip.mode != StatusPip.Mode.NONE

	for world: int in _world_star_labels:
		var label: Label = _world_star_labels[world]
		var members: Array[int] = _worlds[world]
		label.text = I18n.tn("%d of %d star", "%d of %d stars", members.size() * MAX_STARS) % [int(world_totals.get(world, 0)), members.size() * MAX_STARS]
	_total_label.text = I18n.tn("%d of %d star", "%d of %d stars", _level_count * MAX_STARS) % [total, _level_count * MAX_STARS]
	_apply_settings()
	# LOCKED: the captions changed; fitted once the cards are laid out.
	_queue_restack()


## Applies what the Theme does not carry: per-label colours and faces, the
## dimming of levels that cannot be played, the stacking at large font
## scales, the card sizes, and whether the LEDs breathe.
func _apply_settings() -> void:
	var hc: bool = Shell.is_high_contrast()
	# StarRow icons follow the font scale and contrast through the Shell kit.
	# Styled first: _needs_stack() measures the styled text.
	Shell.style_tree(self)
	_fit_titles()
	_queue_fill()
	for row: LedStars in _star_rows:
		row.update_minimum_size()
	var stacked: bool = _needs_stack()
	_stacked = stacked
	# In a row the bottom line is equally high on every card, whatever it
	# shows, so two rows of cards differ only by their names.
	var line: float = 0.0 if stacked else _bottom_line()
	for flow: BoxContainer in _flow_boxes:
		flow.vertical = stacked
		flow.custom_minimum_size = Vector2(0.0, line)
	# Stacked, the score is under the stars at the left and may wrap; in a
	# row it sits at the right.
	for best: Label in _best_labels:
		best.visible = not best.text.is_empty()
		best.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if stacked else HORIZONTAL_ALIGNMENT_RIGHT
		best.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if stacked else TextServer.AUTOWRAP_OFF
		HeldText.hold(best)
	var accent: Color = UiStyle.color(&"accent")
	var muted: Color = UiStyle.color(&"text.secondary")
	for title: Label in _world_titles:
		title.add_theme_color_override(&"font_color", accent)
	for world: int in _world_star_labels:
		(_world_star_labels[world] as Label).add_theme_color_override(&"font_color", muted)
	_total_label.add_theme_color_override(&"font_color", UiStyle.color(&"text.primary"))
	var number_face: Font = UiStyle.mono_font(UiStyle.WEIGHT_BOLD)
	var name_face: Font = UiStyle.font(UiStyle.WEIGHT_SEMIBOLD)
	# Levels that cannot be played show their number and name in
	# text.secondary (>= 4.5:1) with the lock or "Soon", never faded below
	# readable contrast.
	for i: int in _cards.size():
		var open: bool = _states[i] == CardState.OPEN
		_number_labels[i].add_theme_font_override(&"font", number_face)
		_number_labels[i].add_theme_color_override(&"font_color", accent if open else muted)
		_name_labels[i].add_theme_font_override(&"font", name_face)
		_name_labels[i].add_theme_color_override(&"font_color", UiStyle.color(&"text.primary") if open else muted)
		_best_labels[i].add_theme_color_override(&"font_color", muted)
		_contents[i].modulate = Color.WHITE
		_star_rows[i].update_minimum_size()
		_star_rows[i].queue_redraw()
		_pips[i].update_minimum_size()
		_pips[i].queue_redraw()
	_fit_names()
	_fit_card(0)
	_detail_led.update_minimum_size()
	_detail_led.queue_redraw()
	set_process(not Shell.is_reduced_motion() and not hc)
	if _narrow:
		_fit_sideways()
		_fit_side_readout()
		_queue_restack()
	queue_redraw()


## The height of a card's bottom row on one line: the tallest of what it can
## show (stars, a best score, what opens the level).
func _bottom_line() -> float:
	if _cards.is_empty() or _cards[0] == null:
		return 0.0
	return maxf(_star_rows[0].get_minimum_size().y,
			maxf(_best_labels[0].get_minimum_size().y, _lock_labels[0].get_minimum_size().y))


## NAMES (see the header): fits every name to the narrowest card.
func _fit_names() -> void:
	_name_room = _inner_width()
	for label: Label in _name_labels:
		_fit_name(label, _name_room)


## One name in a card with `room` px inside: its type (name_px()) and the
## height of the lines it takes there.
static func _fit_name(label: Label, room: float) -> void:
	label.remove_theme_font_size_override(&"font_size")
	var face: Font = label.get_theme_font(&"font")
	if face == null:
		return
	var own: int = label.get_theme_font_size(&"font_size")
	var px: int = name_px(face, own, label.text, room)
	if px != own:
		label.add_theme_font_size_override(&"font_size", px)
	var lines: int = lines_at(face, px, label.text, room)
	var spacing: float = float(label.get_theme_constant(&"line_spacing"))
	label.custom_minimum_size = Vector2(0.0, ceilf(face.get_height(px) * lines + spacing * (lines - 1)))


## The largest type from `px` down to MIN_TEXT_PX at which `text` takes at
## most NAME_LINES lines of `room` px and no word is wider than one. Pure.
static func name_px(face: Font, px: int, text: String, room: float) -> int:
	var fitted: int = px
	while fitted > UiStyle.MIN_TEXT_PX and (lines_at(face, fitted, text, room) > NAME_LINES or _widest_word(face, fitted, text) > room):
		fitted -= 1
	return fitted


## The lines `text` takes in `face` at `px`, broken as a Label breaks it at
## `room` px. Pure.
static func lines_at(face: Font, px: int, text: String, room: float) -> int:
	if text.is_empty() or not is_finite(room):
		return 1
	var breaks: int = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var tall: float = face.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, maxf(room, 1.0), px, -1, breaks).y
	return maxi(1, roundi(tall / face.get_height(px)))


static func _widest_word(face: Font, px: int, text: String) -> float:
	var widest: float = 0.0
	for word: String in text.split(" ", false):
		widest = maxf(widest, ceilf(face.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x) + 1.0)
	return widest


## The width inside the narrowest laid-out card; INF before the first layout.
func _inner_width() -> float:
	var inner: float = INF
	for card: Button in _cards:
		if card != null and card.size.x >= 1.0:
			inner = minf(inner, card.size.x - 2.0 * _pad_x)
	return inner


## True when the cards' bottom rows must stack: above STACK_FONT_SCALE, or
## when the widest row (stars, gap, widest best score) does not fit inside
## the narrowest laid-out card. Before layout (no card width yet) only the
## font scale counts; the card's resized signal asks again.
func _needs_stack() -> bool:
	if Shell.font_scale() > STACK_FONT_SCALE and not _wide_cards():
		return true
	return _widest_bottom_row() > _inner_width()


## What opens the locked level `n`: one star on the level before it, which a
## win gives. `brief` is the short form (LOCKED in the header).
static func lock_text(n: int, brief: bool) -> String:
	if brief:
		return I18n.t("Win %d first") % (n - 1)
	return I18n.t("Win level %d first") % (n - 1)


## The one form that fits the captions of all of `levels` in `room` px:
## {"brief": bool, "px": int}. The whole sentence in `px` or a smaller type
## (never under MIN_TEXT_PX), else the short one in `px` or a smaller type.
static func lock_form(face: Font, px: int, levels: Array[int], room: float) -> Dictionary:
	for brief: bool in [false, true]:
		var fitted: int = px
		for n: int in levels:
			fitted = mini(fitted, GiveWay.fit_px(face, lock_text(n, brief), px, room))
		if brief or _widest_lock(face, fitted, levels, brief) <= room:
			return {"brief": brief, "px": fitted}
	return {}


static func _widest_lock(face: Font, px: int, levels: Array[int], brief: bool) -> float:
	var widest: float = 0.0
	for n: int in levels:
		widest = maxf(widest, ceilf(face.get_string_size(lock_text(n, brief), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x) + 1.0)
	return widest


func _locked_levels() -> Array[int]:
	var levels: Array[int] = []
	for i: int in _states.size():
		if _states[i] == CardState.LOCKED:
			levels.append(i + 1)
	return levels


## The type every caption label has from the Theme: the "Soon" label is one
## too, and never changes its own.
func _caption_px() -> int:
	return _status_labels[0].get_theme_font_size(&"font_size")


## LOCKED (see the header): every locked card says what opens it in the same
## words and the same type, the longest that fit the narrowest card.
func _fit_lock_captions() -> void:
	var levels: Array[int] = _locked_levels()
	if levels.is_empty():
		return
	var form: Dictionary = lock_form(_status_labels[0].get_theme_font(&"font"), _caption_px(), levels, _inner_width())
	for n: int in levels:
		var caption: Label = _lock_labels[n - 1]
		caption.text = lock_text(n, form["brief"])
		if caption.get_theme_font_size(&"font_size") != int(form["px"]):
			caption.add_theme_font_size_override(&"font_size", form["px"])


## SIDEWAYS: the widest of the locked cards' short words in their own type.
func _widest_lock_text() -> float:
	return _widest_lock(_status_labels[0].get_theme_font(&"font"), _caption_px(), _locked_levels(), true)


## The widest single word of any card's name, in the names' own type (a name
## that had to get smaller has its own override).
func _longest_name_word() -> float:
	var px: int = UiStyle.MIN_TEXT_PX
	for label: Label in _name_labels:
		px = maxi(px, label.get_theme_font_size(&"font_size"))
	var widest: float = 0.0
	for label: Label in _name_labels:
		widest = maxf(widest, _widest_word(label.get_theme_font(&"font"), px, label.text))
	return widest


## From the step wide_cards (ONE FULL ROW in the header): sideways the cards
## are as wide as their bottom row needs on one line; in both forms they
## stack only where it does not fit.
func _wide_cards() -> bool:
	return _give != null and _give.has(SIDE_WIDE_CARDS)


## The widest bottom row of any card on one line: its stars, BOTTOM_GAP and
## its best score at the label's own type.
func _widest_bottom_row() -> float:
	var widest: float = 0.0
	for i: int in _cards.size():
		if _cards[i] == null:
			continue
		var row: float = _star_rows[i].get_combined_minimum_size().x
		var best: Label = _best_labels[i]
		if not best.text.is_empty():
			var font: Font = best.get_theme_font(&"font")
			var font_size: int = best.get_theme_font_size(&"font_size")
			var text_w: float = font.get_string_size(HeldText.whole(best), HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
			text_w += best.get_theme_stylebox(&"normal").get_minimum_size().x
			row += BOTTOM_GAP + ceilf(text_w)
		widest = maxf(widest, row)
	return widest


## Re-checks the stacking once the layout has settled (deferred, at most
## once per frame), after a card width or the compact layout changed.
func _queue_restack() -> void:
	if _restack_queued:
		return
	_restack_queued = true
	_restack.call_deferred()


func _restack() -> void:
	_restack_queued = false
	if not is_inside_tree() or _cards.is_empty() or _states.is_empty():
		return
	if _needs_stack() != _stacked:
		_apply_settings()
		if _narrow:
			_give.measure()
	elif not is_equal_approx(_inner_width(), _name_room):
		_fit_names()
		if _narrow:
			_give.measure()
	_fit_lock_captions()


## Sizes the cards to their content (a Button does not do that by itself).
## The grid gives every card of a row the height of its tallest one. `n` is
## the card whose content changed (unused: a changed width moves them all).
func _fit_card(_n: int) -> void:
	var lowest: float = INF
	for i: int in _cards.size():
		if _cards[i] == null:
			continue
		var height: float = maxf(UiStyle.SIZE_TARGET, _contents[i].get_combined_minimum_size().y)
		lowest = minf(lowest, height)
		var wanted: Vector2 = Vector2(_card_min, height + float(_fill.x))
		if not wanted.is_equal_approx(_cards[i].custom_minimum_size):
			_cards[i].custom_minimum_size = wanted
	if is_finite(lowest) and not is_equal_approx(lowest, _card_base):
		_card_base = lowest
		_queue_fill()
	_fit_sideways()


## FILL (see the header): the extra height of each card row (x) and of each
## gap between two worlds (y), in whole px, for a list with `spare` px of
## height left over, `rows` card rows of `card_height` px and `gaps` gaps.
## rows * x + gaps * y is never more than `spare`.
static func fill_spare(spare: float, rows: int, gaps: int, card_height: float) -> Vector2i:
	if spare <= 0.0 or rows <= 0:
		return Vector2i.ZERO
	var card_cap: int = maxi(0, int(floorf(card_height * FILL_CARD_GROW)))
	var card: int = mini(card_cap, int(floorf(spare * FILL_CARD_SHARE / float(rows))))
	var gap: int = 0
	if gaps > 0:
		gap = mini(FILL_GAP_MAX, int(floorf((spare - float(card * rows)) / float(gaps))))
	card = mini(card_cap, int(floorf((spare - float(gap * gaps)) / float(rows))))
	return Vector2i(maxi(0, card), maxi(0, gap))


## FILL: what is applied now (x: per card row, y: per gap between worlds).
func fill_extra() -> Vector2i:
	return _fill


func _queue_fill() -> void:
	if _fill_queued:
		return
	_fill_queued = true
	_apply_fill.call_deferred()


# FILL: measures the spare height from the list's own size (what it needs
# now less what the fill already added) and applies fill_spare().
func _apply_fill() -> void:
	_fill_queued = false
	if not is_inside_tree() or _worlds_box == null or _grids.is_empty():
		return
	var rows: int = 0
	for grid: GridContainer in _grids:
		var count: int = grid.get_child_count()
		rows += int(ceilf(float(count) / float(maxi(1, grid.columns))))
	var gaps: int = _grids.size() - 1
	var list: Control = _worlds_box.get_parent() as Control
	var needed: float = list.get_combined_minimum_size().y - float(_fill.x * rows + _fill.y * gaps) - float(_tail if list == _list_margin else 0)
	var extra: Vector2i = fill_spare(_scroll.size.y - needed, rows, gaps, _card_base)
	if extra == _fill:
		return
	_fill = extra
	_worlds_box.add_theme_constant_override(&"separation", UiStyle.SPACE_2 + _fill.y)
	_fit_card(0)


func _level_name(n: int) -> String:
	var level_node: Shell.LevelsScript = Shell.levels()
	var meta: Dictionary = level_node.get_level_meta(n) if level_node != null else {}
	var level_name: String = str(meta.get("name", "Level %d" % n))
	# The fallback name of a level without a file is a template of its own;
	# a name from a level file is translated as level data.
	if level_name == "Level %d" % n:
		return I18n.t("Level %d") % n
	return I18n.t_data(level_name)


## True when level `n`'s stars count pieces: the card shows no best score.
func _by_pieces(n: int) -> bool:
	var level_node: Shell.LevelsScript = Shell.levels()
	return level_node != null and bool(level_node.get_level_meta(n).get("by_pieces", false))


## PROGRESS (header). `tries`: the finished tries the save knows of.
static func progress_of(stars: int, best: int, tries: int, by_pieces: bool) -> Progress:
	if best > 0 and not by_pieces:
		return Progress.SCORED
	if stars > 0:
		return Progress.WON
	return Progress.TRIED if tries > 0 else Progress.NEW


func _progress(n: int) -> Progress:
	var save_node: Shell.SaveScript = Shell.saves()
	if save_node == null:
		return Progress.NEW
	var tries: int = maxi(save_node.get_attempts(n), save_node.get_fails(n))
	return progress_of(save_node.get_stars(n), save_node.get_best_score(n), tries, _by_pieces(n))


## An open card's description: PROGRESS, then what a press does.
func _press_text(n: int) -> String:
	match _progress(n):
		Progress.SCORED:
			return I18n.t("Best score %s. Press to play.") % Shell.format_score(Shell.saves().get_best_score(n))
		Progress.WON:
			return I18n.t("Press to play.")
		Progress.TRIED:
			return I18n.t("Not won yet. Press to play.")
	return I18n.t("Not played yet. Press to play.")


static func _stars_text(stars: int) -> String:
	return I18n.tn("%d star", "%d stars", stars) % stars


func _detail_text(n: int) -> String:
	var save_node: Shell.SaveScript = Shell.saves()
	match state_of(n):
		CardState.OPEN:
			var text: String = I18n.t("Level %d: %s. %d of %d stars.") % [n, _level_name(n), save_node.get_stars(n), MAX_STARS]
			match _progress(n):
				Progress.SCORED:
					text += " " + I18n.t("Best score %s.") % Shell.format_score(save_node.get_best_score(n))
				Progress.TRIED:
					text += " " + I18n.t("Not won yet.")
				Progress.NEW:
					text += " " + I18n.t("Not played yet.")
			return text
		CardState.LOCKED:
			return I18n.t("Level %d: %s is locked. Earn at least one star on level %d to unlock it.") % [n, _level_name(n), n - 1]
	return I18n.t("Level %d is coming soon.") % n


## The line names the card the keyboard is on. A finger or a mouse button
## that lands on a card focuses it too (the engine marks that focus as
## hidden), but it may be the start of a swipe: a tap names a locked card
## when it is done (_on_card_pressed()), and opens an open one.
func _on_card_focused(card: Button, n: int) -> void:
	if card.has_focus(true):
		_show_detail(n)


## A mouse over a card names it; a finger has no hover (the engine makes one
## from every touch).
func _on_card_hovered(n: int) -> void:
	if not (KeyHints.shared() as KeyHints).is_touch_only():
		_show_detail(n)


func _show_detail(n: int) -> void:
	if n < 1 or n > _level_count:
		return
	_detail_label.text = _detail_text(n)
	HeldText.hold(_detail_label)
	_detail_led.mode = StatusPip.Mode.LED_ON if state_of(n) == CardState.OPEN else StatusPip.Mode.LED_OFF


## On entry (and focus_default()): the focused card is scrolled into view
## over the first frames, while the grids, the card sizes and the fill
## settle, and once more a moment later (the list scrolls in every form, so
## the highest open level is often far down; Layout in the header).
func _reveal_on_entry() -> void:
	_entry_reveals = ENTRY_REVEAL_FRAMES
	_entering = true
	var tree: SceneTree = get_tree()
	if tree != null and not tree.process_frame.is_connected(_on_entry_frame):
		# Bound to this screen: freed with it, never called on a freed screen.
		tree.process_frame.connect(_on_entry_frame)


func _on_entry_frame() -> void:
	_entry_reveals -= 1
	if is_inside_tree():
		_reveal_focus()
	if _entry_reveals <= 0 or not is_inside_tree():
		get_tree().process_frame.disconnect(_on_entry_frame)
		if is_inside_tree():
			get_tree().create_timer(0.05).timeout.connect(_end_entry)


func _end_entry() -> void:
	_reveal_focus()
	_entering = false


func _reveal_focus() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused == null or not _scroll.is_ancestor_of(focused):
		return
	# Measured in the list's own coordinates: the new scroll reaches the
	# children's positions only at the next sort.
	var content: Control = _scroll.get_child(0) as Control
	var from: float = content.get_global_rect().position.y
	var ring: float = float(_ring_px())
	var top: float = focused.get_global_rect().position.y - from
	var bottom: float = top + focused.size.y
	# WHERE IT OPENS (see the header): on entry, and as long as the list still
	# stands where this put it.
	if focused is Button and (_entering or _scroll.scroll_vertical == _opened_at):
		var stop: int = opening_stop(_stops(from, focused), top - ring, bottom + ring - _scroll.size.y)
		if stop >= 0:
			# As far as the list scrolls without the tail it has now.
			_set_tail(stop - int(floorf(content.size.y - float(_tail) - _scroll.size.y)))
			_scroll.scroll_vertical = stop
			_opened_at = _scroll.scroll_vertical
			return
	_scroll.ensure_control_visible(focused)
	# The focus ring too (ONE FULL ROW; in every form, since the list
	# always scrolls): a card shown whole with its ring, not cut at
	# the list's edge.
	var view_top: float = float(_scroll.scroll_vertical)
	if bottom + ring > view_top + _scroll.size.y:
		_scroll.scroll_vertical = int(ceilf(bottom + ring - _scroll.size.y))
	elif top - ring < view_top:
		_scroll.scroll_vertical = maxi(0, int(floorf(top - ring)))


func _set_tail(px: int) -> void:
	var tail: int = maxi(0, px)
	if tail == _tail:
		return
	_tail = tail
	_list_margin.add_theme_constant_override(&"margin_bottom", _ring_px() + tail)
	# The engine measures the bar's range only with the list's own least size,
	# which a longer page does not change: asked for here.
	_scroll.update_minimum_size()
	_scroll.queue_sort()


## The places where the list's top edge cuts nothing, in the list's own
## coordinates, downwards: its start, each world's heading, each row of cards
## (x: with its focus ring's room over it, y: with ROW_AIR). `from`: the list's
## top on the screen now. The ring's room is more than the gap between a
## heading and its world's first row, so that row is a place only for a card of
## its own (`focused`) that does not fit together with the heading: the last few
## px of the heading's line then show, mostly empty.
func _stops(from: float, focused: Control) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
	for grid: GridContainer in _grids:
		var head: float = (grid.get_parent() as Control).get_global_rect().position.y - from
		out.append(Vector2(head, head))
		var columns: int = maxi(1, grid.columns)
		var own: bool = focused.get_parent() == grid and focused.get_index() < columns
		for index: int in range(0 if own else columns, grid.get_child_count(), columns):
			var row: float = (grid.get_child(index) as Control).get_global_rect().position.y - from
			out.append(Vector2(row - float(_ring_px()), row - ROW_AIR))
	return out


## WHERE IT OPENS: the first of `stops` from which the focused card shows
## whole: not under `least` (its bottom would be cut), nor over `most` (its
## top). A stop is a stretch, from x (the better one) to y. -1: none does. Pure.
static func opening_stop(stops: PackedVector2Array, most: float, least: float) -> int:
	for stop: Vector2 in stops:
		var at: float = ceilf(maxf(stop.x, least) - 0.5)
		if at <= maxf(stop.x, stop.y) + 0.5 and at <= most + 0.5:
			return maxi(0, int(at))
	return -1


func _on_card_pressed(n: int) -> void:
	if state_of(n) == CardState.OPEN:
		# A pick ends the first stretch lead (first world design Part L).
		var save_node: Shell.SaveScript = Shell.saves()
		if save_node != null:
			save_node.clear_first_stretch_lead()
		Shell.go_to(Shell.SCREEN_GAME, {"level_number": n})
		return
	var text: String = _detail_text(n)
	_show_detail(n)
	Shell.announce(text)


func _on_setting_changed(key: StringName, _value: Variant) -> void:
	_apply_settings()
	if _narrow and key in [&"font_scale", &"high_contrast"]:
		_give.restart()


# ----------------------------------------------------------------------------
# ONE FULL ROW, upright and sideways (see the header)
# ----------------------------------------------------------------------------

## The SIDEWAYS_STEPS taken now (tests).
func side_steps() -> Array[StringName]:
	return _give.taken_steps() if _give != null else ([] as Array[StringName])


## Whether the world list shows less than one full card row: the tallest
## card and its focus ring's room above and below.
func list_short() -> bool:
	if _scroll == null or _cards.is_empty() or _cards[0] == null:
		return false
	var tallest: float = 0.0
	for card: Button in _cards:
		tallest = maxf(tallest, card.size.y)
	return _scroll.size.y + 0.5 < tallest + 2.0 * float(_ring_px())


## Places the parts for the steps taken (_side_step); the same steps always
## give the same page.
func _apply_side_step() -> void:
	var gaps: bool = _give.has(SIDE_GAPS)
	var scrolls: bool = _give.has(SIDE_HEADER_SCROLLS)
	var gap: int = UiStyle.SPACE_1 if gaps else UiStyle.SPACE_2
	_margin.add_theme_constant_override(&"margin_top", gap)
	_margin.add_theme_constant_override(&"margin_bottom", gap)
	_layout.add_theme_constant_override(&"separation", gap)
	# The title and the chip: in the header after Back, or over the worlds.
	var title_home: Container = _list_head if scrolls else _header
	for part: Control in [_title, _total_chip]:
		if part.get_parent() != title_home:
			AriaSupport.move_subtree(part, title_home, false)
	if not scrolls:
		_header.move_child(_title, _back_button.get_index() + 1)
		_header.move_child(_total_chip, _title.get_index() + 1)
	_list_head.visible = scrolls
	# The readout: under the list, or (sideways) on Back's fixed line.
	var beside: bool = scrolls and _sideways
	var readout_home: Container = _header if beside else _layout
	if _readout.get_parent() != readout_home:
		AriaSupport.move_subtree(_readout, readout_home, false)
	if beside:
		_header.move_child(_readout, _back_button.get_index() + 1)
		_readout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		_layout.move_child(_readout, _layout.get_child_count() - 1)
		_readout.size_flags_horizontal = Control.SIZE_FILL
	_fit_titles()
	_fit_side_readout()
	_fit_sideways()
	_queue_restack()


## The title in the header wraps at the page's width; from the step one_line it
## is one line beside Back (sideways the star chip stands on it too), its type
## shrinking as far as that needs (never under MIN_TEXT_PX,
## GiveWay.fit_px()). Over the worlds (header_scrolls) it wraps at the list's
## width: sideways in that smaller type, upright in its own.
func _fit_side_title() -> void:
	_title.remove_theme_font_size_override(&"font_size")
	if not _narrow or not _give.has(SIDE_ONE_LINE):
		_fit_wrap(_title, _page_room)
		return
	if _portrait and _give.has(SIDE_HEADER_SCROLLS):
		_fit_wrap(_title, _list_room)
		return
	var gap: float = float(_header.get_theme_constant(&"h_separation"))
	var room: float = _page_room - _back_button.get_combined_minimum_size().x - gap
	if _sideways:
		room -= _total_chip.get_combined_minimum_size().x + gap
	# No taller than Back or the chip: the line is as low as they allow.
	var line: float = maxf(_back_button.get_combined_minimum_size().y, _total_chip.get_combined_minimum_size().y)
	var normal: StyleBox = _title.get_theme_stylebox(&"normal")
	var pad: Vector2 = normal.get_minimum_size() if normal != null else Vector2.ZERO
	var face: Font = _title.get_theme_font(&"font")
	var px: int = GiveWay.fit_px(face, _title.text, _title.get_theme_font_size(&"font_size"), room, line, pad.x, pad.y)
	_title.add_theme_font_size_override(&"font_size", px)
	_fit_wrap(_title, maxf(_list_room if _title.get_parent() == _list_head else room, 1.0))


## The readout's type. Upright in larger text: the largest at which the longest
## readout takes READOUT_LINES lines, never under its size at font scale 1.0 (at
## 2.0 it took five lines on a phone and left the list less room than itself).
## At header_scrolls: the largest (from there down,
## never under MIN_TEXT_PX) at which the longest readout of all levels leaves
## the list one full card row: sideways beside Back on the fixed line, upright
## under the list. Elsewhere its own type.
func _fit_side_readout() -> void:
	_detail_label.remove_theme_font_size_override(&"font_size")
	var scrolls: bool = _give.has(SIDE_HEADER_SCROLLS)
	var large: bool = not _sideways and Shell.font_scale() > 1.0
	if not _narrow or not (scrolls or large) or not is_inside_tree():
		return
	var face: Font = _detail_label.get_theme_font(&"font")
	if face == null or _cards.is_empty():
		return
	var box: StyleBox = _readout.get_theme_stylebox(&"panel")
	var pad: Vector2 = box.get_minimum_size() if box != null else Vector2.ZERO
	var row: BoxContainer = _detail_label.get_parent() as BoxContainer
	var gap: float = float(_header.get_theme_constant(&"h_separation"))
	var back: Vector2 = _back_button.get_combined_minimum_size()
	var width: float = _page_room - pad.x \
			- _detail_led.get_combined_minimum_size().x - float(row.get_theme_constant(&"separation") if row != null else 0)
	if _sideways:
		width -= back.x + gap
	var view: float = (size.y if size.y >= 1.0 else get_viewport_rect().size.y) \
			- float(_margin.get_theme_constant(&"margin_top") + _margin.get_theme_constant(&"margin_bottom"))
	var card: float = 0.0
	for each: Button in _cards:
		card = maxf(card, each.get_combined_minimum_size().y)
	card += 2.0 * float(_ring_px())
	var between: float = float(_layout.get_theme_constant(&"separation"))
	var room: float = view - between - card
	if _sideways:
		# Never lower than Back beside it: that height costs the list nothing.
		room = maxf(room, back.y)
	else:
		room -= back.y + between
	room -= pad.y
	var texts: PackedStringArray = PackedStringArray()
	for n: int in range(1, _level_count + 1):
		texts.append(_detail_text(n))
	var spacing: float = float(_detail_label.get_theme_constant(&"line_spacing"))
	var px: int = _detail_label.get_theme_font_size(&"font_size")
	if large:
		var least: int = maxi(UiStyle.MIN_TEXT_PX, roundi(float(px) / Shell.font_scale()))
		# Half a letter of slack: the label breaks a line that only just fits.
		while px > least and _texts_height(face, texts, maxf(width - float(px) * 0.5, 1.0), px, spacing) > float(READOUT_LINES) * (face.get_height(px) + spacing):
			px -= 1
	while scrolls and px > UiStyle.MIN_TEXT_PX and _texts_height(face, texts, maxf(width, 1.0), px, spacing) > room:
		px -= 1
	_detail_label.add_theme_font_size_override(&"font_size", px)


## The height of the tallest of `texts` wrapped at `width` px in `face` at
## `px`, with `spacing` between its lines.
static func _texts_height(face: Font, texts: PackedStringArray, width: float, px: int, spacing: float) -> float:
	var line: float = face.get_height(px)
	var tallest: float = 0.0
	for text: String in texts:
		var tall: float = face.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, px).y
		var lines: int = maxi(1, roundi(tall / line))
		tallest = maxf(tallest, float(lines) * line + float(lines - 1) * spacing)
	return tallest


## Three star LEDs: each a small chamfered socket (surface.cell, a subtle
## edge) holding a star. An earned star is lit (star.fill, with a faint
## static halo outside high contrast); an unearned one is a smaller thin
## outline (star.empty, >= 3:1), so lit and unlit differ in shape and size,
## not colour alone.
## Sizes follow the font scale (UiStyle.px).
class LedStars:
	extends Control

	const SOCKET_BASE: int = 18
	const GAP_BASE: int = 3

	var total: int = MAX_STARS:
		set(value):
			total = maxi(1, value)
			update_minimum_size()
			queue_redraw()
	var earned: int = 0:
		set(value):
			earned = clampi(value, 0, total)
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func socket_px() -> float:
		return float(UiStyle.px(SOCKET_BASE))

	func _get_minimum_size() -> Vector2:
		var side: float = socket_px()
		var gap: float = float(UiStyle.px(GAP_BASE))
		return Vector2(side * total + gap * (total - 1), side)

	func _draw() -> void:
		var hc: bool = UiStyle.high_contrast()
		var side: float = socket_px()
		var gap: float = float(UiStyle.px(GAP_BASE))
		var top: float = floorf((size.y - side) * 0.5)
		var edge: Color = UiStyle.color(&"line.control") if hc else UiStyle.color(&"line.subtle")
		var thin: float = maxf(1.0, side / 18.0)
		var fill: Color = UiStyle.color(&"star.fill")
		var empty: Color = UiStyle.color(&"star.empty")
		for i: int in total:
			var rect: Rect2 = Rect2(Vector2(Shell.StarRow.place(i, side, gap, size.x, is_layout_rtl()), top), Vector2(side, side))
			var socket: PackedVector2Array = ChamferStyleBox.outline_points(rect, UiStyle.CUT_S)
			draw_colored_polygon(socket, UiStyle.color(&"surface.cell"))
			var ring: PackedVector2Array = socket.duplicate()
			ring.append(socket[0])
			draw_polyline(ring, edge, 1.0)
			var center: Vector2 = rect.get_center()
			if i < earned:
				if not hc:
					draw_circle(center, side * 0.42, Color(fill, UiStyle.GLOW_ALPHA_MIN))
				draw_colored_polygon(star_points(center, side * 0.38), fill)
			else:
				# Unlit: a smaller, thin, open outline (a fatter inner radius
				# keeps its points from filling in), well inside the socket,
				# so it never reads as a solid star.
				var outline: PackedVector2Array = star_points(center, side * 0.28, 0.55)
				outline.append(outline[0])
				draw_polyline(outline, empty, thin, true)

	static func star_points(center: Vector2, radius: float, inner: float = 0.45) -> PackedVector2Array:
		var points: PackedVector2Array = PackedVector2Array()
		for i: int in 10:
			var r: float = radius if i % 2 == 0 else radius * inner
			var angle: float = -PI * 0.5 + PI * 0.2 * float(i)
			points.append(center + Vector2(cos(angle), sin(angle)) * r)
		return points


## A card's status pip: LED_ON (a lit signal LED: the level has a star),
## LED_OFF (a dark socket LED: open, not cleared yet), LOCK (a padlock
## pictogram in text.secondary; text.primary in high contrast) or NONE.
## The lit LED breathes with UiStyle.glow_level() when its owner redraws it
## (no glow in high contrast).
class StatusPip:
	extends Control

	enum Mode { NONE, LED_ON, LED_OFF, LOCK }

	const SIZE_BASE: int = 16

	var mode: int = Mode.NONE:
		set(value):
			mode = value
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func lit() -> bool:
		return mode == Mode.LED_ON

	func _get_minimum_size() -> Vector2:
		var side: float = float(UiStyle.px(SIZE_BASE))
		return Vector2(side, side)

	func _draw() -> void:
		var side: float = minf(size.x, size.y)
		var center: Vector2 = size * 0.5
		match mode:
			Mode.LED_ON, Mode.LED_OFF:
				var t: float = float(Time.get_ticks_msec()) / 1000.0
				UiStyle.draw_led(self, center, side * 0.3, mode == Mode.LED_ON, t)
			Mode.LOCK:
				_draw_lock(center, side)

	func _draw_lock(center: Vector2, side: float) -> void:
		var hc: bool = UiStyle.high_contrast()
		var ink: Color = UiStyle.color(&"text.primary") if hc else UiStyle.color(&"text.secondary")
		var width: float = maxf(1.5, side * 0.11)
		var body: Rect2 = Rect2(center + Vector2(-side * 0.34, -side * 0.04), Vector2(side * 0.68, side * 0.46))
		draw_colored_polygon(ChamferStyleBox.outline_points(body, side * 0.08), ink)
		var shackle_center: Vector2 = Vector2(center.x, body.position.y)
		var r: float = side * 0.22
		draw_arc(shackle_center, r, PI, TAU, 12, ink, width, true)
		draw_line(shackle_center + Vector2(-r, 0.0), shackle_center + Vector2(-r, width * 0.5), ink, width)
		draw_line(shackle_center + Vector2(r, 0.0), shackle_center + Vector2(r, width * 0.5), ink, width)
		# The keyhole: a dot cut into the body.
		draw_circle(body.get_center(), maxf(1.0, side * 0.07), UiStyle.color(&"surface.panel"))
