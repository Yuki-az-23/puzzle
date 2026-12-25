extends RefCounted
## Stand-in parts for BoardLayout's unit tests (tests/unit/test_board_layout,
## test_layout_wings): what the HUD gives BoardLayout.plan(), with the sizes
## the real one measured on 2026-12-22 (Hud._measure_parts()) at font scale
## 1.0 and grown from there by simple rules: a text line grows with the font
## scale, the count line wraps, the controls follow their own scale and never
## go under the 44 px target. The real parts are on the screen of
## tests/ui/test_controls_in_reach.gd and test_hud_layout_smoke.gd.
##
##     const LayoutParts := preload("res://tests/layout_parts.gd")
##     var parts: Dictionary = LayoutParts.parts(view, form, 1.0, {&"tiles": 2})
##
## THE LEVEL (o): &"tiles" (1-4), &"pulse", &"rewind" (bool), &"gauge",
## &"combo" (bool), &"score" (bool), &"key_line" (bool), &"name" (the width
## of the level's name at 1.0). LATE is a level with everything on it (62),
## EARLY one of the first world (4: a tile, no Pulse, no score).

const BoardLayout := preload("res://src/ui/board_layout.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const OperatorTray := preload("res://src/ui/operator_tray.gd")
const Hud := preload("res://src/ui/hud.gd")

const LATE: Dictionary = {&"tiles": 4, &"pulse": true, &"rewind": true, &"gauge": true, &"combo": true, &"score": true, &"name": 194.0}
const EARLY: Dictionary = {&"tiles": 1, &"pulse": false, &"rewind": false, &"gauge": false, &"combo": false, &"score": false, &"name": 159.0}
## A round button without its word, the words' mean width, the buttons' gap.
const ROUND: Vector2 = Vector2(44.0, 44.0)
const WORDED_W: float = 55.0
const GAP: float = 8.0


static func _o(o: Dictionary, id: StringName, fallback: Variant) -> Variant:
	return o.get(id, fallback)


## What HUD gives the plan for a level like `o` in `view`.
static func parts(view: Vector2, form: StringName, font_scale: float, o: Dictionary = LATE) -> Dictionary:
	var inner: float = view.x - 2.0 * (10.0 if form == UiStyle.FORM_UPRIGHT else 16.0)
	var out: Dictionary = {
		&"level_line": _name_line(o, font_scale, inner), &"count_line": count_line(o, font_scale, inner), &"pane_least": 23.0 * font_scale,
		&"help": Vector2(minf(inner, 640.0 * font_scale), 38.0 * font_scale).round(), &"help_one": Vector2(minf(inner, 640.0 * font_scale), 19.0 * font_scale).round(),
		&"controls": _controls.bind(view, form, o), &"corner_text": _corner_text.bind(o, font_scale),
	}
	if form != UiStyle.FORM_UPRIGHT:
		out[&"wing_info"] = _wing_info.bind(o, font_scale)
		out[&"wing_controls"] = _wing_controls.bind(o)
	if _o(o, &"pulse", true):
		out[&"pulse"] = Vector2(118.0, 44.0)
	if _o(o, &"gauge", true):
		out[&"gauge"] = Vector2(232.0, 24.0)
	if _o(o, &"combo", true):
		out[&"combo_line"] = Vector2(minf(inner, 444.0 * font_scale), 18.0 * font_scale * ceilf(444.0 * font_scale / inner)).round()
	if _o(o, &"key_line", false):
		out[&"key_line"] = Vector2(475.0, 21.0)
	out[&"count_ends"] = count_ends(o, font_scale, inner)
	out[&"combo_ends"] = combo_ends(out.get(&"combo_line", Vector2.ZERO), font_scale)
	return out


static func _name_line(o: Dictionary, font_scale: float, inner: float) -> Vector2:
	var wide: float = float(_o(o, &"name", 194.0)) * font_scale
	return Vector2(minf(inner, wide), 24.0 * font_scale * (1.0 if wide <= inner else 2.0)).round()


## The count line at most `width` wide: wave, Observers, piece count, score.
static func count_line(o: Dictionary, font_scale: float, width: float) -> Vector2:
	return Hud.flow_size(_count_parts(o, font_scale, width), width, 16.0, 6.0)


## Where its lines end; the score's marks stand under its stars.
static func count_ends(o: Dictionary, font_scale: float, width: float) -> Array[float]:
	var inner: Dictionary = {3: roundf(27.0 * font_scale)} if _o(o, &"score", true) else {}
	return Hud.flow_ends(_count_parts(o, font_scale, width), width, 16.0, 6.0, inner)


static func combo_ends(size: Vector2, font_scale: float) -> Array[float]:
	var ends: Array[float] = []
	var rows: int = roundi(size.y / (18.0 * font_scale))
	for row: int in rows:
		ends.append(size.y * float(row + 1) / float(rows))
	return ends


static func _count_parts(o: Dictionary, font_scale: float, width: float) -> Array[Vector2]:
	var sizes: Array[Vector2] = [Vector2(66.0, 17.0)]
	if _o(o, &"score", true):
		sizes = [Vector2(176.0, 23.0), Vector2(66.0, 17.0), Vector2(105.0, 17.0), Vector2(166.0, 43.0)] as Array[Vector2]
	var fitted: Array[Vector2] = []
	for each: Vector2 in sizes:
		fitted.append(Vector2(minf(width, each.x * font_scale), each.y * font_scale).round())
	return fitted


static func _corner_text(width: float, height: float, with_combos: bool, o: Dictionary, font_scale: float) -> Dictionary:
	var combo: Vector2 = Vector2(minf(width, 444.0 * font_scale), 18.0 * font_scale * ceilf(444.0 * font_scale / maxf(1.0, width))).round() if with_combos else Vector2.ZERO
	var wide: float = float(_o(o, &"name", 194.0)) * font_scale
	# The type goes down to 12 px (half of 24) to keep the name whole.
	var shrink: float = clampf(width / wide, 0.0, 1.0)
	if 24.0 * font_scale * shrink < 12.0 or combo.y + 24.0 * font_scale * shrink > height:
		return {}
	var out: Dictionary = {&"level": Vector2(wide, 24.0 * font_scale) * shrink, &"rank": roundi(100.0 * (1.0 - shrink))}
	if with_combos:
		out[&"combo"] = combo
	return out


## The round buttons: Hint, Tutorial, Restart, then the rewind pair.
static func _buttons(o: Dictionary, scale: float, words: int) -> Array[Vector2]:
	var side: float = maxf(1.0, scale)
	var one: Vector2 = Vector2(WORDED_W if words != BoardLayout.WORDS_NONE else ROUND.x, ROUND.y) * side
	var sizes: Array[Vector2] = [one, one, one]
	if _o(o, &"rewind", true):
		sizes.append(Vector2((146.0 if words == BoardLayout.WORDS_ALL else 119.0) * side, ROUND.y * side))
	return sizes


static func _tray(o: Dictionary, scale: float, room: float, height: float = 0.0) -> Vector2:
	return OperatorTray.row_for(int(_o(o, &"tiles", 4)), scale, room, height)[&"size"]


static func _controls(scale: float, corner_words: bool, row_words: int, view: Vector2, form: StringName, o: Dictionary) -> Dictionary:
	var side: float = maxf(1.0, scale)
	var out: Dictionary = {&"levels": Vector2(53.0 if corner_words else 44.0, 44.0) * side, &"settings": Vector2(65.0 if corner_words else 44.0, 44.0) * side, &"corners": Vector2(58.0, 44.0) * side}
	var pulse: bool = _o(o, &"pulse", true)
	if form == UiStyle.FORM_UPRIGHT:
		var inner: float = view.x - 20.0
		var room: float = inner
		if pulse:
			out[&"pulse_least"] = Vector2(90.0, 45.0) * side
			var beside: float = BoardLayout.tray_room(view.x, scale, 90.0 * side)
			var tiles: float = float(_o(o, &"tiles", 4))
			if 44.0 * tiles + 3.0 * (tiles - 1.0) <= beside:
				room = beside
		out[&"row_upright"] = Hud.flow_size(_buttons(o, scale, row_words), inner, GAP, GAP)
		out[&"tray"] = _tray(o, scale, room)
		out[&"tray_low"] = _tray(o, scale, room, 56.0 * side)
		return out
	var wide: float = view.x - 32.0 - (GAP + 150.0 * side if pulse else 0.0)
	var tray: Vector2 = _tray(o, scale, wide)
	var buttons: Vector2 = Hud.flow_size(_buttons(o, scale, row_words), wide - tray.x - GAP, GAP, GAP)
	out[&"row"] = Vector2(tray.x + GAP + buttons.x, maxf(tray.y, buttons.y))
	return out


static func _wing_info(width: float, levels_width: float, name_height: float, o: Dictionary, font_scale: float) -> Dictionary:
	var beside: float = maxf(1.0, width - levels_width - GAP)
	var wide: float = float(_o(o, &"name", 194.0))
	return {
		&"level_line": Vector2(beside, minf(name_height, 24.0 if wide <= beside else 48.0)), &"rank": 0 if wide <= beside else 8,
		&"help_line": roundf(19.0 * font_scale), &"count_line": count_line(o, font_scale, width), &"pane_least": 23.0 * font_scale,
		&"combo_line": Vector2(width, roundf(54.0 * font_scale)) if _o(o, &"combo", true) else Vector2.ZERO,
		&"gauge": Vector2(width, 24.0) if _o(o, &"gauge", true) else Vector2.ZERO,
	}


static func _wing_controls(scale: float, words: int, room: float, o: Dictionary) -> Dictionary:
	var side: float = maxf(1.0, scale)
	var tiles: float = float(_o(o, &"tiles", 4))
	var sizes: Array[Vector2] = _buttons(o, scale, words)
	var line: float = sizes[0].x * 3.0 + GAP * 2.0
	var width: float = clampf(maxf(line, _tray(o, scale, INF).x), 186.0, maxf(186.0, room))
	var least: float = maxf(110.0 * side, 44.0 * tiles + 3.0 * (tiles - 1.0))
	for each: Vector2 in sizes:
		least = maxf(least, each.x)
	var out: Dictionary = {&"width": least, &"want": width, &"row": Hud.flow_size(sizes, width, GAP, GAP), &"tray": _tray(o, scale, INF), &"tray_least": 48.0 * side}
	if _o(o, &"pulse", true):
		out[&"pulse"] = Vector2(width, 56.0 * side)
		out[&"pulse_least"] = 52.0 * side
	return out
