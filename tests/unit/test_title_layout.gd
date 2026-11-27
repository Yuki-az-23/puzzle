extends "res://tests/test_base.gd"
## The pure layout rules of the title screen (src/menus/title_layout.gd,
## entry menu plan 1.2 to 1.4, T2): the arrangements tried for each stage
## kind and form (SIDE, TOP, QUIET) and the order things give way in; the
## stage band (inside the window, at least 9 cells of STAGE_CELL_MIN, the
## cell bounds, one whole-pixel baseline that is the game name's baseline
## sideways unless clamped, mirrored in right to left with the same inside,
## at least 2.6 cells and the label line high upright); the gaps, edges,
## footer and column widths; and that nothing gives a text under 12 px or a
## target under 44 px.

const TitleLayout := preload("res://src/menus/title_layout.gd")
const TitleStage := preload("res://src/systems/title_stage.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")

const SCALES: Array[float] = [0.8, 1.0, 1.5, 2.0]
const SIDEWAYS: Array[Vector2] = [Vector2(1280, 720), Vector2(1024, 600), Vector2(960, 540), Vector2(1280, 960)]
const UPRIGHT: Array[Vector2] = [Vector2(390, 664), Vector2(402, 679), Vector2(360, 560), Vector2(430, 740), Vector2(668, 890)]
const KINDS: Array[StringName] = [LookLevel.TITLE_LIVING, LookLevel.TITLE_NONE, LookLevel.TITLE_STILL]


func _arrangements(list: Array[Dictionary]) -> Array[StringName]:
	var out: Array[StringName] = []
	for candidate: Dictionary in list:
		out.append(candidate[&"arrangement"])
	return out


func _tiers(list: Array[Dictionary], arrangement: StringName) -> Array[int]:
	var out: Array[int] = []
	for candidate: Dictionary in list:
		if candidate[&"arrangement"] == arrangement:
			out.append(int(candidate[&"tier"]))
	return out


# --- Arrangements (1.2) -------------------------------------------------------

func test_light_is_quiet_only_from_its_first_tier() -> void:
	for upright: bool in [false, true]:
		var view: Vector2 = UPRIGHT[0] if upright else SIDEWAYS[0]
		var list: Array[Dictionary] = TitleLayout.candidates(view, upright, LookLevel.TITLE_NONE, false)
		for candidate: Dictionary in list:
			assert_eq(candidate[&"arrangement"], TitleLayout.QUIET, "Light: only QUIET (upright %s)" % upright)
			assert_false(candidate[&"stage"], "Light: no stage")
		assert_eq(_tiers(list, TitleLayout.QUIET), [0, 1, 2, 3, 4, 5] as Array[int], "Light: every QUIET tier from FIT_NORMAL")


func test_stage_kinds_sideways_start_with_side() -> void:
	for kind: StringName in [LookLevel.TITLE_LIVING, LookLevel.TITLE_STILL]:
		var list: Array[Dictionary] = TitleLayout.candidates(SIDEWAYS[0], false, kind, false)
		assert_eq(list[0][&"arrangement"], TitleLayout.SIDE, "%s sideways: SIDE first" % kind)
		assert_eq(_tiers(list, TitleLayout.SIDE), [0, 1, 2, 3] as Array[int], "%s: SIDE tiers 0 to 3" % kind)
		assert_eq(_tiers(list, TitleLayout.QUIET), [1, 2, 3, 4, 5] as Array[int], "%s: the stage gives way to QUIET from its tier 1" % kind)
		assert_eq(_tiers(list, TitleLayout.TOP), [] as Array[int], "%s: no TOP sideways" % kind)


func test_stage_kinds_upright_start_with_top() -> void:
	for kind: StringName in [LookLevel.TITLE_LIVING, LookLevel.TITLE_STILL]:
		var list: Array[Dictionary] = TitleLayout.candidates(UPRIGHT[0], true, kind, false)
		assert_eq(list[0][&"arrangement"], TitleLayout.TOP, "%s upright: TOP first" % kind)
		assert_eq(_tiers(list, TitleLayout.TOP), [0, 1, 2, 3, 4] as Array[int], "%s: TOP tiers 0 to 4" % kind)
		assert_eq(_tiers(list, TitleLayout.QUIET), [1, 2, 3, 4, 5] as Array[int], "%s: then QUIET from tier 1" % kind)
		assert_eq(_tiers(list, TitleLayout.SIDE), [] as Array[int], "%s: no SIDE upright" % kind)


func test_stage_flag_follows_the_arrangement() -> void:
	for kind: StringName in KINDS:
		for upright: bool in [false, true]:
			for candidate: Dictionary in TitleLayout.candidates(SIDEWAYS[0], upright, kind, false):
				assert_eq(candidate[&"stage"], candidate[&"arrangement"] != TitleLayout.QUIET, "stage only in SIDE and TOP")
				assert_eq(candidate[&"pills"] and candidate[&"legend"], false, "never both the pill row and the label legend")
				if candidate[&"arrangement"] != TitleLayout.QUIET:
					assert_false(candidate[&"pills"], "SIDE / TOP: no pill row in the column")


func test_quiet_tiers_keep_the_fit_constants() -> void:
	assert_eq([TitleLayout.FIT_NORMAL, TitleLayout.FIT_TIGHT, TitleLayout.FIT_TITLE_STEP,
		TitleLayout.FIT_NO_DECOR, TitleLayout.FIT_HEADING, TitleLayout.FIT_MENU_ROW], [0, 1, 2, 3, 4, 5])
	var list: Array[Dictionary] = TitleLayout.candidates(SIDEWAYS[0], false, LookLevel.TITLE_NONE, false)
	var by_tier: Dictionary = {}
	for candidate: Dictionary in list:
		by_tier[int(candidate[&"tier"])] = candidate
	assert_true(by_tier[TitleLayout.FIT_NORMAL][&"pills"] and by_tier[TitleLayout.FIT_NORMAL][&"symbol"], "roomy: pill row and symbol")
	assert_false(by_tier[TitleLayout.FIT_NORMAL][&"tight"])
	assert_true(by_tier[TitleLayout.FIT_TIGHT][&"tight"], "FIT_TIGHT: tight gaps")
	assert_eq(by_tier[TitleLayout.FIT_TIGHT][&"title_step"], &"display")
	assert_eq(by_tier[TitleLayout.FIT_TITLE_STEP][&"title_step"], &"title")
	assert_true(by_tier[TitleLayout.FIT_TITLE_STEP][&"pills"])
	var no_decor: Dictionary = by_tier[TitleLayout.FIT_NO_DECOR]
	assert_false(no_decor[&"pills"] or no_decor[&"symbol"] or no_decor[&"subtitle"], "FIT_NO_DECOR: pills, symbol, subtitle hidden")
	assert_eq(by_tier[TitleLayout.FIT_HEADING][&"title_step"], &"heading")
	assert_false(by_tier[TitleLayout.FIT_HEADING][&"menu_row"])
	assert_true(by_tier[TitleLayout.FIT_MENU_ROW][&"menu_row"], "FIT_MENU_ROW: the row of three")


func test_side_tiers_give_way_in_order() -> void:
	var list: Array[Dictionary] = TitleLayout.candidates(SIDEWAYS[0], false, LookLevel.TITLE_LIVING, false)
	var side: Array[Dictionary] = []
	for candidate: Dictionary in list:
		if candidate[&"arrangement"] == TitleLayout.SIDE:
			side.append(candidate)
	assert_false(side[0][&"tight"], "tier 0 roomy")
	assert_true(side[0][&"symbol"] and side[0][&"legend"] and side[0][&"subtitle"], "tier 0: symbol, legend, subtitle")
	assert_true(side[1][&"tight"], "tier 1 tight")
	assert_true(side[1][&"symbol"] and side[1][&"legend"])
	assert_false(side[2][&"symbol"] or side[2][&"legend"], "tier 2: symbol and legend hidden")
	assert_true(side[2][&"subtitle"], "tier 2 keeps the subtitle")
	assert_eq(side[2][&"title_step"], &"display")
	assert_eq(side[3][&"title_step"], &"title", "tier 3: the game name at the title step")
	for candidate: Dictionary in side:
		assert_false(candidate[&"menu_row"], "SIDE never puts the menu in a row")
		assert_false(candidate[&"small_band"], "SIDE: the band's cell comes from its width")


func test_top_tiers_give_way_in_order() -> void:
	var list: Array[Dictionary] = TitleLayout.candidates(UPRIGHT[0], true, LookLevel.TITLE_LIVING, false)
	var top: Array[Dictionary] = []
	for candidate: Dictionary in list:
		if candidate[&"arrangement"] == TitleLayout.TOP:
			top.append(candidate)
	assert_false(top[0][&"tight"] or top[0][&"small_band"], "tier 0: roomy band and gaps")
	assert_true(top[1][&"tight"] and not top[1][&"small_band"], "tier 1: tight gaps")
	assert_true(top[2][&"small_band"], "tier 2: the band at STAGE_CELL_MIN")
	assert_eq(top[2][&"title_step"], &"display")
	assert_eq(top[3][&"title_step"], &"title", "tier 3: the title step")
	assert_true(top[3][&"symbol"] and top[3][&"subtitle"])
	assert_false(top[4][&"symbol"] or top[4][&"subtitle"], "tier 4: subtitle and symbol hidden")
	for candidate: Dictionary in top:
		assert_true(candidate[&"legend"], "TOP keeps the legend line")


## Once a part is hidden or a step taken, no later candidate of the same
## arrangement brings it back: each step only gives way.
func test_nothing_comes_back_within_an_arrangement() -> void:
	var steps: Dictionary = {&"display": 0, &"title": 1, &"heading": 2}
	for kind: StringName in KINDS:
		for upright: bool in [false, true]:
			var view: Vector2 = UPRIGHT[0] if upright else SIDEWAYS[0]
			var list: Array[Dictionary] = TitleLayout.candidates(view, upright, kind, false)
			for i: int in range(1, list.size()):
				var before: Dictionary = list[i - 1]
				var now: Dictionary = list[i]
				if before[&"arrangement"] != now[&"arrangement"]:
					continue
				var where: String = "%s %s tier %d" % [kind, now[&"arrangement"], now[&"tier"]]
				assert_eq(int(now[&"tier"]), int(before[&"tier"]) + 1, where + ": tiers one by one")
				assert_true(int(steps[now[&"title_step"]]) >= int(steps[before[&"title_step"]]), where + ": the name never grows")
				for part: StringName in [&"symbol", &"subtitle", &"legend", &"pills"]:
					assert_false(now[part] and not before[part], where + ": %s does not come back" % part)
				for flag: StringName in [&"tight", &"small_band", &"menu_row"]:
					assert_false(before[flag] and not now[flag], where + ": %s stays" % flag)


func test_key_hint_and_stars_places() -> void:
	for kind: StringName in KINDS:
		for upright: bool in [false, true]:
			var view: Vector2 = UPRIGHT[0] if upright else SIDEWAYS[0]
			for candidate: Dictionary in TitleLayout.candidates(view, upright, kind, true):
				assert_eq(candidate[&"key_hint"], TitleLayout.PLACE_NONE, "touch: no key hint")
				assert_eq(candidate[&"stars"], TitleLayout.PLACE_FOOTER, "touch: the stars take the footer's start")
			for candidate: Dictionary in TitleLayout.candidates(view, upright, kind, false):
				var arrangement: StringName = candidate[&"arrangement"]
				var hint: StringName = candidate[&"key_hint"]
				var stars: StringName = candidate[&"stars"]
				if arrangement == TitleLayout.SIDE:
					assert_eq(hint, TitleLayout.PLACE_FOOTER, "SIDE: key hint in the footer")
					assert_eq(stars, TitleLayout.PLACE_COLUMN, "SIDE: stars under the menu")
				elif arrangement == TitleLayout.TOP:
					assert_eq(hint, TitleLayout.PLACE_COLUMN, "TOP: key hint in the column")
					assert_eq(stars, TitleLayout.PLACE_FOOTER)
				else:
					assert_eq(hint, TitleLayout.PLACE_COLUMN if upright else TitleLayout.PLACE_FOOTER, "QUIET key hint")
					assert_eq(stars, TitleLayout.PLACE_FOOTER)


# --- The stage band (1.3) -----------------------------------------------------

func _side_column(view: Vector2, rtl: bool, width: float = 360.0) -> Rect2:
	var edge: float = float(TitleLayout.edge_px(view, false, false))
	var x: float = view.x - edge - width if rtl else edge
	return Rect2(x, 80.0, width, view.y - 200.0)


func test_side_band_is_beside_the_column_and_inside_the_view() -> void:
	for view: Vector2 in SIDEWAYS:
		for scale: float in SCALES:
			var column: Rect2 = _side_column(view, false)
			var band: Dictionary = TitleLayout.stage_band(view, column, 200.0, false, false, scale)
			var where: String = "%s at %.1f" % [view, scale]
			assert_true(band[&"fits"], where + ": the band fits beside a 360 px column")
			var rect: Rect2 = band[&"rect"]
			assert_true(Rect2(Vector2.ZERO, view).encloses(rect), where + ": inside the view")
			assert_true(rect.position.x >= column.end.x + float(TitleLayout.BAND_GAP) - 0.01, where + ": clear of the column")
			assert_true(rect.size.x >= float(TitleLayout.STAGE_MIN_WIDTH), where + ": at least 11 cells of 32")
			assert_true(rect.end.y <= view.y - TitleLayout.footer_height() + 0.01, where + ": above the footer")
			var cell: int = band[&"cell"]
			assert_true(cell >= TitleLayout.STAGE_CELL_MIN and cell <= TitleLayout.STAGE_CELL_MAX, where + ": cell %d in bounds" % cell)
			var lane: StringName = band[&"lane"]
			var columns: int = band[&"columns"]
			assert_eq(lane, TitleStage.lane_for_width(rect.size.x), where + ": the lane from the width")
			assert_eq(columns, TitleStage.columns_of(lane), where + ": the lane's columns")
			assert_eq(cell, clampi(floori(rect.size.x / float(columns)), TitleLayout.STAGE_CELL_MIN, TitleLayout.STAGE_CELL_MAX), where + ": cell from the width")
			_assert_whole_columns(band, where)
			assert_near(TitleLayout.cell_x(band, columns - 1) - TitleLayout.cell_x(band, 0), float((columns - 1) * cell), where + ": the lane end to end")
			assert_near((TitleLayout.cell_x(band, 0) + TitleLayout.cell_x(band, columns - 1)) * 0.5, rect.get_center().x, where + ": centred", 0.01)


func test_side_band_matches_the_desktop_mock() -> void:
	# The mock's desktop row: 16 cells of 52 from x 420, ending 28 px before
	# the far edge (cell = 52, x0 = 1280 - 28 - 16 * 52).
	var view: Vector2 = Vector2(1280, 720)
	var column: Rect2 = Rect2(72.0, 80.0, float(TitleLayout.COLUMN_WIDTH), 500.0)
	var band: Dictionary = TitleLayout.stage_band(view, column, 214.0, false, false, 1.0)
	var rect: Rect2 = band[&"rect"]
	assert_eq(band[&"lane"], TitleStage.LANE_WIDE, "the wide lane")
	assert_eq(band[&"cell"], 52, "the mock's 52 px cell")
	assert_near(float(band[&"origin_x"]), 420.0, "the row starts at x 420", 0.01)
	assert_near(rect.end.x, view.x - float(TitleLayout.BAND_FAR_EDGE), "28 px clear of the far edge", 0.01)
	var rtl: Dictionary = TitleLayout.stage_band(view, Rect2(view.x - 72.0 - column.size.x, 80.0, column.size.x, 500.0), 214.0, false, true, 1.0)
	assert_near((rtl[&"rect"] as Rect2).position.x, float(TitleLayout.BAND_FAR_EDGE), "mirrored: 28 px clear of the start edge", 0.01)


func test_side_baseline_is_the_title_baseline_unless_clamped() -> void:
	var view: Vector2 = Vector2(1280, 720)
	var column: Rect2 = _side_column(view, false)
	var band: Dictionary = TitleLayout.stage_band(view, column, 214.4, false, false, 1.0)
	assert_eq(band[&"baseline_y"], 214, "the game name's baseline, rounded to a whole pixel")
	assert_eq(typeof(band[&"baseline_y"]), TYPE_INT, "one whole pixel row")
	var cell: int = band[&"cell"]
	var above: int = TitleLayout.band_above(cell)
	var rect: Rect2 = band[&"rect"]
	assert_near(rect.position.y, 214.0 - float(above), "the band starts its reach above the baseline")
	assert_near(rect.end.y, 214.0 + float(TitleLayout.band_below(cell, 1.0)), "and ends below it with the label line")
	assert_true(above >= ceili(1.3 * float(cell)), "1.3 cells above for the aura")
	# Clamped: a baseline too high goes down, one too low goes up.
	var high: Dictionary = TitleLayout.stage_band(view, column, 10.0, false, false, 1.0)
	assert_eq(high[&"baseline_y"], above, "clamped below the top edge")
	var low: Dictionary = TitleLayout.stage_band(view, column, 715.0, false, false, 1.0)
	var low_rect: Rect2 = low[&"rect"]
	assert_near(low_rect.end.y, view.y - TitleLayout.footer_height(), "clamped above the footer", 1.0)
	assert_true(low_rect.end.y <= view.y - TitleLayout.footer_height() + 0.01)


func test_side_band_mirrors_in_right_to_left() -> void:
	for view: Vector2 in SIDEWAYS:
		var ltr: Dictionary = TitleLayout.stage_band(view, _side_column(view, false), 240.0, false, false, 1.0)
		var rtl: Dictionary = TitleLayout.stage_band(view, _side_column(view, true), 240.0, false, true, 1.0)
		var a: Rect2 = ltr[&"rect"]
		var b: Rect2 = rtl[&"rect"]
		assert_near(b.position.x, view.x - a.end.x, "%s: the band on the other side" % view, 0.01)
		assert_near(b.size.x, a.size.x, "%s: as wide" % view, 0.01)
		assert_eq(rtl[&"cell"], ltr[&"cell"], "%s: the same cell" % view)
		assert_eq(rtl[&"baseline_y"], ltr[&"baseline_y"], "%s: the same baseline" % view)
		# The inside is not mirrored: column 0 is still the leftmost.
		assert_true(TitleLayout.cell_x(rtl, 0) < TitleLayout.cell_x(rtl, 9), "%s: the inside stays left to right" % view)
		assert_near(TitleLayout.cell_x(rtl, 0) - b.position.x, TitleLayout.cell_x(ltr, 0) - a.position.x, "%s: the same inside" % view, 0.01)


func test_side_band_does_not_fit_without_room() -> void:
	var view: Vector2 = Vector2(960, 540)
	var wide: Rect2 = _side_column(view, false, 600.0)
	var band: Dictionary = TitleLayout.stage_band(view, wide, 200.0, false, false, 1.0)
	assert_false(band[&"fits"], "a 600 px column leaves under STAGE_MIN_WIDTH for the band")
	var short: Dictionary = TitleLayout.stage_band(Vector2(1280, 200), _side_column(Vector2(1280, 200), false), 100.0, false, false, 1.0)
	assert_false(short[&"fits"], "a window too short for the band's height")


func test_top_band_across_the_width() -> void:
	# Upright: the narrow lane (11 columns; 668 wide is under 16 x 44).
	# The lane is fitted TOP_INSET in from each side (the phone mock: 34 at 390).
	var expected: Dictionary = {Vector2(390, 664): 34, Vector2(360, 560): 32, Vector2(668, 890): 59}
	for view: Vector2 in UPRIGHT:
		for scale: float in SCALES:
			for small: bool in [false, true]:
				var band: Dictionary = TitleLayout.stage_band(view, Rect2(), 0.0, true, false, scale, small)
				var where: String = "%s at %.1f small %s" % [view, scale, small]
				assert_true(band[&"fits"], where)
				var rect: Rect2 = band[&"rect"]
				var cell: int = band[&"cell"]
				assert_near(rect.position.x, 0.0, where + ": from the left edge")
				assert_near(rect.size.x, view.x, where + ": across the whole width")
				assert_near(rect.position.y, 0.0, where + ": at the top")
				assert_true(rect.size.y >= TitleLayout.STAGE_BAND_CELLS * float(cell) + float(TitleLayout.label_line(scale)) - 0.01, where + ": 2.6 cells and the label line")
				assert_eq(band[&"baseline_y"], TitleLayout.band_above(cell), where + ": 1.3 cells under its top")
				assert_true(rect.size.y <= view.y, where + ": inside the view")
				_assert_whole_columns(band, where)
				if small:
					assert_eq(band[&"lane"], TitleStage.LANE_NARROW, where + ": the small band keeps the narrow lane")
					var wide: int = clampi(floori((view.x - 2.0 * float(TitleLayout.TOP_INSET)) / float(TitleStage.COLUMNS)), TitleLayout.STAGE_CELL_MIN, TitleLayout.STAGE_CELL_MAX)
					assert_eq(cell, mini(wide, TitleLayout.STAGE_SMALL_CELL), where + ": the small band")
				elif expected.has(view):
					assert_eq(cell, expected[view], where + ": the cell")
				# The same answer in right to left: the band spans the width.
				var rtl: Dictionary = TitleLayout.stage_band(view, Rect2(), 0.0, true, true, scale, small)
				assert_eq(rtl[&"rect"], rect, where + ": right to left the same")
	var narrow: Dictionary = TitleLayout.stage_band(Vector2(320, 560), Rect2(), 0.0, true, false, 1.0)
	assert_false(narrow[&"fits"], "320 wide: under 11 cells of 32")


# Every column's whole cell lies inside the band: a stack of beads on an
# end column (the Emitter's group, the collected beads) reaches half a cell
# past the column's centre, and the band touches the window's edge (TOP,
# and SIDE's far side), so nothing of it is cut off (entry menu plan T6).
func _assert_whole_columns(band: Dictionary, where: String) -> void:
	var rect: Rect2 = band[&"rect"]
	var cell: float = float(int(band[&"cell"]))
	var first: float = TitleLayout.cell_x(band, 0) - 0.5 * cell
	var last: float = TitleLayout.cell_x(band, int(band[&"columns"]) - 1) + 0.5 * cell
	assert_true(first >= rect.position.x - 0.01 and last <= rect.end.x + 0.01,
		where + ": every column of the lane whole inside the band (%.1f..%.1f in %s)" % [first, last, str(rect)])


func test_the_aura_stays_inside_the_band() -> void:
	# OperatorView.AURA_HALF: an aura ends 1.29 cells from the pill's centre.
	for cell: int in [TitleLayout.STAGE_CELL_MIN, 52, 74, TitleLayout.STAGE_CELL_MAX]:
		assert_true(float(TitleLayout.band_above(cell)) >= 1.29 * float(cell), "cell %d: room above" % cell)
		assert_true(float(TitleLayout.band_below(cell, 1.0)) >= 1.29 * float(cell), "cell %d: room below" % cell)


# --- Sizes, gaps, edges -------------------------------------------------------

func test_no_text_under_12_and_no_target_under_44() -> void:
	for scale: float in SCALES:
		for kind: StringName in KINDS:
			for upright: bool in [false, true]:
				for candidate: Dictionary in TitleLayout.candidates(SIDEWAYS[2], upright, kind, false):
					assert_true(TitleLayout.title_px(candidate[&"title_step"], scale) >= UiStyle.MIN_TEXT_PX, "the game name at %.1f" % scale)
		assert_true(TitleLayout.label_px(scale) >= UiStyle.MIN_TEXT_PX, "stage labels at %.1f" % scale)
		assert_true(TitleLayout.label_line(scale) >= TitleLayout.label_px(scale), "the label line holds its text")
	for view: Vector2 in SIDEWAYS + UPRIGHT:
		assert_true(TitleLayout.play_height(view) >= UiStyle.SIZE_TARGET, "%s: Play at least 44 px" % view)
		assert_true(TitleLayout.menu_width(view.x) >= UiStyle.SIZE_TARGET, "%s: menu at least 44 px wide" % view)
	assert_eq(TitleLayout.play_height(Vector2(1280, 720)), TitleLayout.PLAY_HEIGHT, "56 px at 1280x720")
	assert_eq(TitleLayout.play_height(Vector2(960, 540)), TitleLayout.PLAY_HEIGHT_COMPACT, "44 px compact")
	assert_eq(TitleLayout.PLAY_HEIGHT_COMPACT, UiStyle.SIZE_TARGET)
	assert_true(TitleLayout.footer_height() >= UiStyle.SIZE_TARGET + 2.0 * float(UiStyle.SPACE_2), "footer: the 44 px language pill and margins")
	assert_eq(TitleLayout.menu_width(1000.0), TitleLayout.MENU_WIDTH, "the menu is at most 320 wide")
	assert_eq(TitleLayout.menu_width(300.0), 300.0, "or the room")


## The game name's size per form (the entry menu mock): 60 px in a roomy
## sideways window, the display step compact, 42 px upright (b-phone),
## never under the title step and following the font scale.
func test_title_size_per_form() -> void:
	assert_eq(TitleLayout.title_px_at(&"display", 1.0, Vector2(1280, 720), false), 60, "roomy sideways: 60")
	assert_eq(TitleLayout.title_px_at(&"display", 1.0, Vector2(960, 540), false), TitleLayout.title_px(&"display", 1.0), "compact: the display step")
	for view: Vector2 in UPRIGHT:
		if view.x > UiStyle.PORTRAIT_MAX_WIDTH:
			continue
		assert_eq(TitleLayout.title_px_at(&"display", 1.0, view, true), 42, "%s upright: the mock's 42" % view)
		assert_eq(TitleLayout.title_px_at(&"title", 1.0, view, true), TitleLayout.title_px(&"title", 1.0), "%s: the title step as it is" % view)
	for scale: float in SCALES:
		var px: int = TitleLayout.title_px_at(&"display", scale, UPRIGHT[0], true)
		assert_true(px >= TitleLayout.title_px(&"title", scale), "upright at %.1f: never under the title step" % scale)
		assert_true(px <= TitleLayout.title_px(&"display", scale), "upright at %.1f: never over the display step" % scale)
	assert_eq(TitleLayout.title_px_at(&"display", 1.0, Vector2(668, 890), true), TitleLayout.title_px(&"display", 1.0), "upright tablet: the display step")


func test_gaps_keep_their_hierarchy() -> void:
	var roomy: Dictionary = TitleLayout.gaps(false, false)
	var compact: Dictionary = TitleLayout.gaps(false, true)
	var tight: Dictionary = TitleLayout.gaps(true, false)
	for key: StringName in roomy:
		assert_true(int(compact[key]) <= int(roomy[key]), "%s: compact not larger" % key)
		assert_true(int(tight[key]) <= int(compact[key]), "%s: tight not larger" % key)
		assert_true(int(tight[key]) >= 0)
	for gap: Dictionary in [roomy, compact, tight]:
		assert_true(int(gap[&"menu"]) > int(gap[&"pitch"]), "the menu is set apart more than the pitch")
		assert_true(int(gap[&"pitch"]) >= int(gap[&"subtitle"]), "the subtitle stays with the name")
	assert_eq(TitleLayout.gaps(true, true), tight, "tight is tight in a compact window too")


func test_edges() -> void:
	for view: Vector2 in UPRIGHT:
		var edge: int = TitleLayout.edge_px(view, true, false)
		assert_true(edge >= 16 and edge <= 32, "upright %s: %d" % [view, edge])
	assert_eq(TitleLayout.edge_px(Vector2(960, 540), false, false), 16, "compact sideways")
	assert_eq(TitleLayout.edge_px(Vector2(1280, 720), false, false), 72, "1280x720: the mock's 72 px")
	assert_eq(TitleLayout.edge_px(Vector2(1280, 720), false, true), 24, "tight")
	for view: Vector2 in SIDEWAYS + UPRIGHT:
		for tight: bool in [false, true]:
			assert_true(TitleLayout.edge_px(view, view.y > view.x, tight) >= 16, "%s: never under 16" % view)


func test_column_widths() -> void:
	for view: Vector2 in SIDEWAYS:
		var edge: int = TitleLayout.edge_px(view, false, false)
		var roomy: float = TitleLayout.column_width(view, TitleLayout.SIDE, false, false, 300.0, 1.0)
		assert_near(roomy, float(TitleLayout.COLUMN_WIDTH), "%s: 360 wide" % view)
		assert_near(TitleLayout.column_width(view, TitleLayout.SIDE, false, false, 420.0, 1.0), 420.0, "%s: as wide as the name needs" % view)
		for scale: float in SCALES:
			var tight: float = TitleLayout.column_width(view, TitleLayout.SIDE, false, true, 300.0, scale)
			var tight_edge: int = TitleLayout.edge_px(view, false, true)
			assert_true(tight >= roomy, "%s at %.1f: tight never narrower" % [view, scale])
			assert_true(view.x - float(tight_edge) - tight - float(TitleLayout.BAND_GAP) >= float(TitleLayout.STAGE_MIN_WIDTH) - 0.01,
				"%s at %.1f: widening keeps 360 px for the band" % [view, scale])
		assert_true(roomy <= view.x - 2.0 * float(edge))
		var quiet: float = TitleLayout.column_width(view, TitleLayout.QUIET, false, false, 300.0, 1.0)
		assert_true(quiet <= view.x - 2.0 * float(edge) and quiet <= float(TitleLayout.PITCH_WIDTH), "%s: QUIET column" % view)
	for view: Vector2 in UPRIGHT:
		var edge: int = TitleLayout.edge_px(view, true, false)
		for arrangement: StringName in [TitleLayout.TOP, TitleLayout.QUIET]:
			var width: float = TitleLayout.column_width(view, arrangement, true, false, 200.0, 1.0)
			assert_true(width <= view.x - 2.0 * float(edge) + 0.01, "%s %s: inside the edges" % [view, arrangement])
			assert_true(width >= UiStyle.SIZE_TARGET)


## The layout rules are pure: no scene tree, no autoloads, no settings.
func test_layout_is_pure() -> void:
	var source: String = FileAccess.get_file_as_string("res://src/menus/title_layout.gd")
	for word: String in ["get_tree", "Engine.", "SettingsManager", "GameEvents", "SaveManager", "get_node", "font_scale()", "portrait_form()"]:
		assert_false(source.contains(word), "title_layout.gd does not use %s" % word)
