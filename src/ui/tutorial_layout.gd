extends RefCounted
## Where everything on the tutorial's card stands (spec 15.10; audit design
## 2026-12-22, section C). Pure and static: it is asked with measured sizes
## and answers with rectangles, so every rule is unit-tested without a
## window (tests/unit/test_tutorial_layout.gd). src/ui/tutorial_player.gd
## measures, asks and places.
##
##     const TutorialLayout := preload("res://src/ui/tutorial_layout.gd")
##     var plan: Dictionary = TutorialLayout.plan(ask)
##     panel.position = (plan["panel"] as Rect2).position ...
##
## THE CARD
##   Upright    as wide as the window less EDGE on each side, as tall as it
##              needs, at the bottom of the window, so the buttons stay under
##              the thumb. From the top: the level's name, the caption, the
##              picture, the pips, the buttons.
##   Sideways   the window less EDGE all round, in two columns: the picture on
##              the leading side, as tall as the card, and beside it the
##              name, the caption, the pips and the buttons; these go on two
##              lines where one would take the picture's width.
##   Landscape  the upright order on a card of WIDE_CARD, in the middle of
##              the window, its buttons centred.
## The buttons stand at the bottom edge of the card, and that edge stays
## where it is from step to step, unless a control is in the way (below).
## Right to left (Hebrew) the card is the mirror image.
##
## WHAT GIVES WAY (C1), in this order, the first that is enough:
##   1. the caption goes from its full size ("top") down to its comfortable
##      one ("comfort"), when that makes the picture clearly larger (NEAR);
##   2. the caption goes down to its least ("floor");
##   3. the level's name goes;
##   4. the buttons' text goes back to its size at font scale 1.0, when that
##      saves their second line;
##   5. the picture's cell gets smaller than GOAL (points);
##   6. below KEEP the caption goes down to "last" (a font scale above 1.0,
##      whose floor is larger than that).
## A cell the window's width cannot give is never paid for with words: a
## seven column picture on a narrow phone keeps the caption's size.
## Between its full and its comfortable size the caption takes the largest
## one that needs the fewest lines, so no word stands alone on a last line.
##
## BESIDE A CONTROL (C3): a step that only names a control of the board has
## no picture of its own. The card then stands where the control is not
## (upright above or under it, sideways left or right of it, landscape
## wherever it fits best), and "frame" is the frame round the control: whole,
## inside the window and off the card. With no room for that ("alone", also
## when the control is off the screen) there is no frame, and the control's
## small picture stands on the card in the picture's place (whole, or not
## at all: then the words stand alone). In landscape the
## card stays at its usual place when that leaves the control free. A step
## that has a picture and names a control keeps its picture and its place;
## the control has a frame only where the card leaves it free.
## A step with words only is the caption on a card as tall as it needs.
##
## THE QUESTION, `ask`:
##   view      Vector2, the window
##   form      UiStyle.FORM_UPRIGHT, FORM_SIDEWAYS or FORM_LANDSCAPE
##   scale     the font scale
##   pad       from the card's edge to its content
##   reach     how far a button's focus ring stands out of the button
##   title     the height of the line with the level's name (0: none)
##   top, step, comfort, floor, last   caption sizes in px (see above)
##   caption   func(width: float, px: int) -> {height, lines, fits, ...}
##   picture   func(box: Vector2) -> {cell, height, width, fits} (the last two
##             may be missing); an invalid Callable: the step has none
##   control   func(width: float) -> Vector2, the size of the small picture
##             of the control the step names in `width` px (wider than that
##             when it cannot get so narrow); an invalid Callable: words only
##   pips      func(width: float) -> Vector2, the size of the row of pips
##             with "Step 2 of 5" where it may take `width`
##   buttons   func(share: float) -> Array[Vector2], the least sizes of Skip,
##             Back, Replay and Next with their text at `share` of its size
##   next      the least width of Next where there is room (landscape)
##   target    Rect2, the control the step names, in the window; empty: none
##   rtl       true in a right to left language
## THE ANSWER: panel (Rect2 in the window); title, caption, picture, pips
## (Rect2 on the card, empty when not shown); buttons (four Rect2 on the
## card); button_lines (1 or 2) and share (their text's); font (the
## caption's px); cell; fits; stands (&"above", &"below", &"left", &"right"
## of the control, &"alone", or &"" for a step with its own picture); frame
## (Rect2 in the window, or empty).
##
## THE POINTER LINES of a wide window (C4): pointer_lines(), one line of them
## pointer_line().

const UiStyle := preload("res://src/ui/ui_style.gd")

## Free points between the card and the window's edges.
const EDGE: float = 8.0
## The cell a picture reaches before anything but the caption's own size
## gives way, and the one it keeps before the caption goes to its last size.
const GOAL: float = 44.0
const KEEP: float = 34.0
## A larger caption may cost the picture this much of its largest cell.
const NEAR: float = 0.9
## Between the card's parts, top to bottom.
const TITLE_GAP: float = 2.0
const CAPTION_GAP: float = 8.0
const PICTURE_GAP: float = 6.0
## Under the pips: their touch squares have free room of their own.
const PIPS_GAP: float = 2.0
## Between two buttons, and between two lines of them (C9: on top of the
## focus ring's reach).
const BUTTON_GAP: float = 10.0
const LINE_GAP: float = 10.0
## One line of buttons may take this much of its text's size.
const LINE_SHARE: float = 0.85
## The least share of the text on two lines of buttons, at font scale 1.0.
const TWO_LINES_SHARE: float = 0.75
## Next takes what is left of its line up to this width.
const NEXT_MOST: float = 240.0
## Sideways: between the picture and the words, the least part of the card
## the words get, and the most that is kept for their buttons.
const SIDE_GAP: float = 16.0
const SIDE_WORDS: float = 0.36
const SIDE_WORDS_MOST: float = 0.6
## Sideways: the picture's column gives way in steps of this many points.
const SIDE_STEP: float = 6.0
const SIDE_PICTURE_LEAST: float = 60.0
## Landscape: the widest and the tallest card (at font scale 1.0), its
## distance from the window's edges, and the widest card beside a control.
const WIDE_CARD: Vector2 = Vector2(880.0, 680.0)
const WIDE_EDGE: Vector2 = Vector2(16.0, 12.0)
const WIDE_WORDS: float = 640.0
## BESIDE A CONTROL: the frame stands this far out of the control, and the
## card this far off the frame.
const FRAME_ROOM: float = 4.0
const FRAME_GAP: float = 10.0
## The frame keeps this far off the window's edges. Not more: a readout stands
## 8 px from the edge, and a wide line in high contrast would run into it.
const FRAME_EDGE: float = 2.0
## The small picture of a control: free points above and below it, and the
## least and greatest width of its column sideways.
const CONTROL_ROOM: float = 8.0
const CONTROL_COLUMN: Vector2 = Vector2(150.0, 300.0)
## A pointer line ends this far above its frame, is at least this long, and
## keeps this far off a word.
const LINE_END: float = 2.0
const LINE_LEAST: float = 8.0
const LINE_CLEAR: float = 1.0
## More lines than this at once are a web, not a help.
const LINES_MOST: int = 3

const FAR: float = 100000.0


# ----------------------------------------------------------------------------
# The plan
# ----------------------------------------------------------------------------

## Where everything stands (see the header).
static func plan(ask: Dictionary) -> Dictionary:
	var view: Vector2 = ask["view"]
	var frame: Rect2 = frame_of(ask["target"], view)
	var has_picture: bool = (ask["picture"] as Callable).is_valid()
	var out: Dictionary = {}
	if has_picture:
		out = _whole(ask)
		if frame.has_area() and not frame.intersects(out["panel"]):
			out["frame"] = frame
	elif not (ask["control"] as Callable).is_valid():
		out = _words_only(ask)
	else:
		if frame.has_area():
			out = _beside(ask, frame)
		if out.is_empty():
			var alone: Dictionary = ask.duplicate()
			alone["picture"] = _small_picture.bind(ask["control"], ask["form"])
			out = _whole(alone)
			if not bool(out["fits"]):
				out = _words_only(ask)
			out["stands"] = &"alone"
	if ask["rtl"]:
		_mirror(out)
	return out


## The frame round the control at `target` in a window of `view` px: whole
## and inside the window, FRAME_EDGE off its edges (a phone's round corners cut
## what lies there): where the control stands close to one, the frame hugs it
## tighter on that side. It never cuts into the control. Empty when the
## control is not, or not whole, on the screen.
static func frame_of(target: Rect2, view: Vector2) -> Rect2:
	var window: Rect2 = Rect2(Vector2.ZERO, view)
	if not target.has_area() or not window.grow(0.5).encloses(target):
		return Rect2()
	return target.grow(FRAME_ROOM).intersection(window.grow(-FRAME_EDGE)).merge(target.intersection(window))


## The small picture of a control as the picture of a card: it has no cells
## that could get smaller, it fits whole or not at all.
static func _small_picture(box: Vector2, control: Callable, form: StringName) -> Dictionary:
	var sideways: bool = form == UiStyle.FORM_SIDEWAYS
	var needs: Vector2 = control.call(minf(box.x, CONTROL_COLUMN.y) if sideways else box.x)
	return {
		"cell": GOAL, "height": needs.y + 2.0 * CONTROL_ROOM,
		"fits": needs.y + 2.0 * CONTROL_ROOM <= box.y + 0.5 and needs.x <= box.x + 0.5,
		"width": minf(box.x, clampf(needs.x + 2.0 * CONTROL_ROOM, CONTROL_COLUMN.x, CONTROL_COLUMN.y)) if sideways else box.x,
	}


# ----------------------------------------------------------------------------
# What gives way
# ----------------------------------------------------------------------------

## A card with a picture, on the whole window.
static func _whole(ask: Dictionary) -> Dictionary:
	var room: Vector2 = _room(ask)
	var inner: Vector2 = room - Vector2(ask["pad"], ask["pad"]) * 2.0
	if ask["form"] == UiStyle.FORM_SIDEWAYS:
		var widest: Vector2 = Vector2(_picture_most(inner, _words_least(ask, true, 3)), inner.y)
		return _place_sides(ask, room, _best(ask, _fill_sides.bind(ask, inner), _cell_in(ask, widest)))
	return _place_stack(ask, room, _best(ask, _fill_stack.bind(ask, room), _cell_in(ask, Vector2(inner.x, FAR))))


## The cell the picture has in `box`.
static func _cell_in(ask: Dictionary, box: Vector2) -> float:
	return ((ask["picture"] as Callable).call(box) as Dictionary)["cell"]


## The card's width and its greatest height.
static func _room(ask: Dictionary) -> Vector2:
	var view: Vector2 = ask["view"]
	if ask["form"] != UiStyle.FORM_LANDSCAPE:
		return view - Vector2(EDGE, EDGE) * 2.0
	var tall: float = WIDE_CARD.y * clampf(ask["scale"], 1.0, 1.5)
	return Vector2(minf(WIDE_CARD.x, view.x - 2.0 * WIDE_EDGE.x), minf(tall, view.y - 2.0 * WIDE_EDGE.y))


## The best way to fill the card: `fill` is asked with (caption px, with the
## level's name, with small buttons) and gives {fits, cell, ...}; `most` is
## the largest cell the window's width can give. The order of WHAT GIVES WAY.
static func _best(ask: Dictionary, fill: Callable, most: float) -> Dictionary:
	var step: int = ask["step"]
	var least: int = ask["floor"]
	var last: int = ask["last"]
	var goal: float = minf(GOAL, most)
	# 1. The caption between its full and its comfortable size.
	var comfort: Dictionary = fill.call(ask["comfort"], true, false)
	if comfort["fits"]:
		var found: Dictionary = _largest(_sizes(ask["top"], ask["comfort"], step), fill, true, false, maxf(goal, float(comfort["cell"]) * NEAR))
		if not found.is_empty():
			return _tidied(ask, found, fill, true, false)
	# 2. to 4.: smaller words, no name, small buttons.
	for way: Array in [[int(ask["comfort"]) - step, true, false], [ask["top"], false, false], [ask["top"], false, true]]:
		var found: Dictionary = _largest(_sizes(way[0], least, step), fill, way[1], way[2], goal)
		if not found.is_empty():
			return _tidied(ask, found, fill, way[1], way[2])
	# 5. and 6.: a smaller cell, then the last size of the caption.
	var small: Array[int] = _sizes(least, last, step)
	var kept: Dictionary = _largest(small, fill, false, true, KEEP)
	if not kept.is_empty():
		return kept
	var end: Dictionary = fill.call(last, false, true)
	return _largest(small, fill, false, true, float(end["cell"]) - 0.5) if end["fits"] else end


## The card with the largest caption of `sizes` (from large to small) whose
## picture has a cell of at least `goal`; {} when not even the last one has.
## A smaller caption never makes the picture smaller, so each try rules out
## half of the sizes.
static func _largest(sizes: Array[int], fill: Callable, titled: bool, small: bool, goal: float) -> Dictionary:
	if sizes.is_empty():
		return {}
	var enough: int = sizes.size() - 1
	var found: Dictionary = fill.call(sizes[enough], titled, small)
	if not bool(found["fits"]) or float(found["cell"]) < goal:
		return {}
	var short: int = -1
	while enough - short > 1:
		var middle: int = (short + enough) >> 1
		var tried: Dictionary = fill.call(sizes[middle], titled, small)
		if bool(tried["fits"]) and float(tried["cell"]) >= goal:
			enough = middle
			found = tried
		else:
			short = middle
	return found


## `found` with a caption a little smaller where that needs fewer lines (a
## word or two alone on the last line read badly), if the picture keeps its
## size.
static func _tidied(ask: Dictionary, found: Dictionary, fill: Callable, titled: bool, small: bool) -> Dictionary:
	var rows: Dictionary = found["rows"]
	var px: int = _tidy_px(ask, rows)
	if px == int(rows["font"]):
		return found
	var tidy: Dictionary = fill.call(px, titled, small)
	var better: bool = bool(tidy["fits"]) and float(tidy["cell"]) >= float(found["cell"]) - 0.5
	return tidy if better and int((tidy["rows"] as Dictionary)["lines"]) < int(rows["lines"]) else found


## The caption's size in the column of `rows` with the fewest lines, from the
## size it has there down to the comfortable one; the largest of those.
static func _tidy_px(ask: Dictionary, rows: Dictionary) -> int:
	var px: int = rows["font"]
	var lines: int = rows["lines"]
	for size: int in _sizes(px, ask["comfort"], ask["step"]):
		var words: Dictionary = (ask["caption"] as Callable).call(rows["width"], size)
		if bool(words["fits"]) and int(words["lines"]) < lines:
			lines = words["lines"]
			px = size
	return px


## The sizes from `from` down to `to` (included) in steps of `step`.
static func _sizes(from: int, to: int, step: int) -> Array[int]:
	var out: Array[int] = []
	var px: int = from
	while px > to:
		out.append(px)
		px -= maxi(1, step)
	if from >= to:
		out.append(to)
	return out


# ----------------------------------------------------------------------------
# The rows
# ----------------------------------------------------------------------------

## The caption, the pips and the buttons in a column `width` px wide:
## {fits, width, titled, font, lines, caption (its height), pips (Vector2),
## buttons (_buttons()), height (of all of it without a picture)}.
static func _rows(ask: Dictionary, width: float, px: int, titled: bool, small: bool) -> Dictionary:
	var words: Dictionary = (ask["caption"] as Callable).call(width, px)
	var pips: Vector2 = (ask["pips"] as Callable).call(width)
	var buttons: Dictionary = _buttons(ask, width, small)
	var title: float = ask["title"] if titled else 0.0
	var tall: float = ceilf(float(words["height"]))
	return {
		"fits": bool(words["fits"]) and bool(buttons["fits"]) and pips.x <= width + 0.01, "width": width, "titled": title > 0.0, "font": px,
		"lines": words["lines"], "caption": tall, "pips": Vector2(minf(pips.x, width), pips.y), "buttons": buttons,
		"height": title + (TITLE_GAP if title > 0.0 else 0.0) + tall + CAPTION_GAP + pips.y + PIPS_GAP + float(buttons["height"]),
	}


## The buttons in a row `width` px wide: {fits, lines, share, height, rects
## (four Rect2 in the row)}. One line when it fits with its text at
## LINE_SHARE or more; `small`: also with its text as small as at font scale
## 1.0. Else Skip, Back and Replay on the first line and Next on the second.
static func _buttons(ask: Dictionary, width: float, small: bool) -> Dictionary:
	var measure: Callable = ask["buttons"]
	var scale: float = maxf(1.0, ask["scale"])
	var centred: bool = ask["form"] == UiStyle.FORM_LANDSCAPE
	var least: float = LINE_SHARE / scale if small else LINE_SHARE
	var share: float = 1.0
	while share >= least - 0.001:
		var sizes: Array[Vector2] = measure.call(share)
		var next: float = maxf(sizes[3].x, ask["next"]) if centred else sizes[3].x
		var needs: float = sizes[0].x + sizes[1].x + sizes[2].x + next + 3.0 * BUTTON_GAP
		if needs <= width + 0.01:
			var x: float = floorf((width - needs) * 0.5) if centred else 0.0
			var tall: float = maxf(maxf(sizes[0].y, sizes[1].y), maxf(sizes[2].y, sizes[3].y))
			var rects: Array[Rect2] = []
			for index: int in 3:
				rects.append(Rect2(x, 0.0, sizes[index].x, tall))
				x += sizes[index].x + BUTTON_GAP
			if not centred:
				# Next ends at the trailing edge, as wide as there is room.
				next = clampf(width - x, next, maxf(next, NEXT_MOST))
				x = width - next
			rects.append(Rect2(x, 0.0, next, tall))
			return {"fits": true, "lines": 1, "share": share, "height": tall, "rects": rects}
		share -= 0.05
	share = 1.0
	while true:
		var sizes: Array[Vector2] = measure.call(share)
		var needs: float = sizes[0].x + sizes[1].x + sizes[2].x + 2.0 * BUTTON_GAP
		var fits: bool = needs <= width + 0.01 and sizes[3].x <= width + 0.01
		if fits or share <= TWO_LINES_SHARE / scale:
			var tall: float = maxf(sizes[0].y, maxf(sizes[1].y, sizes[2].y))
			var extra: float = 0.0 if centred else floorf(maxf(0.0, width - needs) / 3.0)
			var squeeze: float = minf(1.0, (width - 2.0 * BUTTON_GAP) / maxf(1.0, needs - 2.0 * BUTTON_GAP))
			var x: float = floorf(maxf(0.0, width - needs) * 0.5) if centred else 0.0
			var rects: Array[Rect2] = []
			for index: int in 3:
				var wide: float = floorf(sizes[index].x * squeeze) + extra
				if index == 2 and not centred:
					wide = width - x
				rects.append(Rect2(x, 0.0, wide, tall))
				x += wide + BUTTON_GAP
			var next: float = minf(width, maxf(sizes[3].x, ask["next"])) if centred else width
			var second: float = tall + LINE_GAP + float(ask["reach"])
			rects.append(Rect2(floorf((width - next) * 0.5), second, next, sizes[3].y))
			return {"fits": fits, "lines": 2, "share": share, "height": second + sizes[3].y, "rects": rects}
		share -= 0.05
	return {}


# ----------------------------------------------------------------------------
# One column: upright and landscape
# ----------------------------------------------------------------------------

static func _fill_stack(px: int, titled: bool, small: bool, ask: Dictionary, room: Vector2) -> Dictionary:
	var pad: float = ask["pad"]
	var picture: Callable = ask["picture"]
	var width: float = room.x - 2.0 * pad
	var rows: Dictionary = _rows(ask, width, px, titled, small)
	var left: float = room.y - 2.0 * pad - float(rows["height"]) - PICTURE_GAP
	var shown: Dictionary = picture.call(Vector2(width, maxf(0.0, left)))
	return {
		"rows": rows, "cell": shown["cell"], "tall": shown["height"],
		"fits": bool(rows["fits"]) and bool(shown.get("fits", true)) and float(shown["height"]) <= left + 0.5,
	}


static func _place_stack(ask: Dictionary, room: Vector2, found: Dictionary) -> Dictionary:
	var view: Vector2 = ask["view"]
	var pad: float = ask["pad"]
	var rows: Dictionary = found["rows"]
	var tall: float = minf(ceilf(float(rows["height"]) + PICTURE_GAP + float(found["tall"]) + 2.0 * pad), room.y)
	var at: Vector2 = Vector2(EDGE, view.y - EDGE - tall)
	if ask["form"] == UiStyle.FORM_LANDSCAPE:
		tall = room.y
		at = ((view - room) * 0.5).floor()
	var picture: float = tall - 2.0 * pad - float(rows["height"]) - PICTURE_GAP
	var out: Dictionary = _column(ask, rows, Rect2(pad, pad, room.x - 2.0 * pad, tall - 2.0 * pad), picture)
	out["panel"] = Rect2(at, Vector2(room.x, tall))
	out["cell"] = found["cell"]
	out["fits"] = found["fits"]
	return out


## The rows in `box` on the card, from the top: name, caption, a picture
## `picture` px high (none: 0), and at the bottom of the box the pips and
## the buttons.
static func _column(ask: Dictionary, rows: Dictionary, box: Rect2, picture: float = 0.0) -> Dictionary:
	var buttons: Dictionary = rows["buttons"]
	var y: float = box.position.y
	var out: Dictionary = {"title": Rect2(), "picture": Rect2(), "font": rows["font"],
		"button_lines": buttons["lines"], "share": buttons["share"], "stands": &"", "frame": Rect2()}
	if rows["titled"]:
		out["title"] = Rect2(box.position.x, y, box.size.x, ask["title"])
		y += float(ask["title"]) + TITLE_GAP
	out["caption"] = Rect2(box.position.x, y, box.size.x, rows["caption"])
	y += float(rows["caption"]) + CAPTION_GAP
	if picture > 0.0:
		out["picture"] = Rect2(box.position.x, y, box.size.x, picture)
	var foot: float = box.end.y - float(buttons["height"])
	var pips: Vector2 = rows["pips"]
	out["pips"] = Rect2(Vector2(box.position.x, foot - PIPS_GAP - pips.y), pips)
	var placed: Array[Rect2] = []
	for rect: Rect2 in buttons["rects"]:
		placed.append(Rect2(rect.position + Vector2(box.position.x, foot), rect.size))
	out["buttons"] = placed
	return out


# ----------------------------------------------------------------------------
# Two columns: sideways
# ----------------------------------------------------------------------------

## The picture beside the words. The words have at least what the pips and
## one line of buttons need; where that costs the picture its GOAL, only what
## the buttons need on two lines, if the picture then gets larger.
static func _fill_sides(px: int, titled: bool, small: bool, ask: Dictionary, inner: Vector2) -> Dictionary:
	var one: Dictionary = _fill_beside(_words_least(ask, small, 4), px, titled, small, ask, inner)
	if bool(one["fits"]) and float(one["cell"]) >= GOAL:
		return one
	var two: Dictionary = _fill_beside(_words_least(ask, small, 3), px, titled, small, ask, inner)
	return two if bool(two["fits"]) and (not bool(one["fits"]) or float(two["cell"]) > float(one["cell"]) + 0.5) else one


## The widest the picture may be beside words of at least `words` px.
static func _picture_most(inner: Vector2, words: float) -> float:
	return floorf(inner.x - SIDE_GAP - clampf(words, inner.x * SIDE_WORDS, inner.x * SIDE_WORDS_MOST))


## The picture as wide as words of at least `words` px leave it, and less
## wide until the caption fits the height.
static func _fill_beside(words: float, px: int, titled: bool, small: bool, ask: Dictionary, inner: Vector2) -> Dictionary:
	var widest: float = _picture_most(inner, words)
	var found: Dictionary = _sides_at(widest, px, titled, small, ask, inner)
	if bool(found["rows_fit"]):
		return found
	# The least that the picture has to give up: the words get no taller in a
	# wider column, so half of what is left is ruled out each time.
	var short: int = 0
	var enough: int = maxi(1, floori((widest - SIDE_PICTURE_LEAST) / SIDE_STEP))
	found = _sides_at(widest - SIDE_STEP * float(enough), px, titled, small, ask, inner)
	if bool(found["rows_fit"]):
		while enough - short > 1:
			var middle: int = (short + enough) >> 1
			var tried: Dictionary = _sides_at(widest - SIDE_STEP * float(middle), px, titled, small, ask, inner)
			if bool(tried["rows_fit"]):
				enough = middle
				found = tried
			else:
				short = middle
	return found


## The two columns with a picture at most `wide` px wide.
static func _sides_at(wide: float, px: int, titled: bool, small: bool, ask: Dictionary, inner: Vector2) -> Dictionary:
	var shown: Dictionary = (ask["picture"] as Callable).call(Vector2(wide, inner.y))
	var used: float = minf(wide, shown.get("width", wide))
	var rows: Dictionary = _rows(ask, inner.x - SIDE_GAP - used, px, titled, small)
	var rows_fit: bool = bool(rows["fits"]) and float(rows["height"]) <= inner.y + 0.5
	return {
		"rows": rows, "cell": shown["cell"], "wide": used, "rows_fit": rows_fit,
		"fits": rows_fit and bool(shown.get("fits", true)) and float(shown["height"]) <= inner.y + 0.5,
	}


static func _place_sides(ask: Dictionary, room: Vector2, found: Dictionary) -> Dictionary:
	var pad: float = ask["pad"]
	var wide: float = found["wide"]
	var inner: Vector2 = room - Vector2(pad, pad) * 2.0
	var from: float = pad + wide + SIDE_GAP
	var out: Dictionary = _column(ask, found["rows"], Rect2(from, pad, room.x - pad - from, inner.y))
	out["picture"] = Rect2(pad, pad, wide, inner.y)
	out["panel"] = Rect2(Vector2(EDGE, EDGE), room)
	out["cell"] = found["cell"]
	out["fits"] = found["fits"]
	return out


## The least width of the words: what the pips need without their text (they
## are touch targets), or the first `count` buttons on one line, their text
## as small as it may be there (four: all on one line; three: the first of
## two).
static func _words_least(ask: Dictionary, small: bool, count: int) -> float:
	var share: float = LINE_SHARE / (maxf(1.0, ask["scale"]) if small else 1.0)
	var sizes: Array[Vector2] = (ask["buttons"] as Callable).call(share)
	var wide: float = float(count - 1) * BUTTON_GAP
	for index: int in count:
		wide += sizes[index].x
	return ceilf(maxf(wide, ((ask["pips"] as Callable).call(0.0) as Vector2).x))


# ----------------------------------------------------------------------------
# Words only, and beside a control
# ----------------------------------------------------------------------------

## A card with the words alone, at its usual place.
static func _words_only(ask: Dictionary) -> Dictionary:
	var room: Rect2 = _usual_room(ask)
	return _place_words(ask, _words(ask, room.size), room)


## Where a card stands when nothing is in its way.
static func _usual_room(ask: Dictionary) -> Rect2:
	var size: Vector2 = _room(ask)
	return Rect2((((ask["view"] as Vector2) - size) * 0.5).floor(), size)


## The card where the control in `frame` is not, or {} with no room for it.
static func _beside(ask: Dictionary, frame: Rect2) -> Dictionary:
	var view: Vector2 = ask["view"]
	var form: StringName = ask["form"]
	if form == UiStyle.FORM_LANDSCAPE:
		var usual: Rect2 = _usual_room(ask)
		var stays: Dictionary = _place_words(ask, _words(ask, usual.size), usual)
		if bool(stays["fits"]) and not (stays["panel"] as Rect2).grow(FRAME_GAP).intersects(frame):
			return _with_frame(stays, frame)
	var above: Rect2 = Rect2(EDGE, EDGE, view.x - 2.0 * EDGE, frame.position.y - FRAME_GAP - EDGE)
	var below: Rect2 = Rect2(EDGE, frame.end.y + FRAME_GAP, view.x - 2.0 * EDGE, view.y - EDGE - frame.end.y - FRAME_GAP)
	var left: Rect2 = Rect2(EDGE, EDGE, frame.position.x - FRAME_GAP - EDGE, view.y - 2.0 * EDGE)
	var right: Rect2 = Rect2(frame.end.x + FRAME_GAP, EDGE, view.x - EDGE - frame.end.x - FRAME_GAP, view.y - 2.0 * EDGE)
	var places: Dictionary = {}
	if form != UiStyle.FORM_SIDEWAYS:
		places[&"above"] = above
		places[&"below"] = below
	if form != UiStyle.FORM_UPRIGHT:
		places[&"left"] = left
		places[&"right"] = right
	var best: Dictionary = {}
	for side: StringName in places:
		var room: Rect2 = places[side]
		if form == UiStyle.FORM_LANDSCAPE:
			room.size.x = minf(room.size.x, WIDE_WORDS)
		var found: Dictionary = _words(ask, room.size)
		if not bool(found["fits"]):
			continue
		found["side"] = side
		found["room"] = room
		# Where both cost the words the same: the larger side; in landscape
		# above or under the control rather than beside it.
		var turned: bool = not best.is_empty() and (side == &"left" or side == &"right") and (best["side"] == &"above" or best["side"] == &"below")
		if best.is_empty() or int(found["given"]) < int(best["given"]) or (found["given"] == best["given"] and not turned and _spare(found) > _spare(best)):
			best = found
	if best.is_empty():
		return {}
	var out: Dictionary = _place_words(ask, best, best["room"])
	if form == UiStyle.FORM_LANDSCAPE:
		# Next to the control, not at the far end of its side.
		var card: Rect2 = out["panel"]
		match best["side"]:
			&"above", &"below":
				card.position.x = floorf(clampf(frame.get_center().x - card.size.x * 0.5, EDGE, view.x - EDGE - card.size.x))
				if best["side"] == &"below":
					card.position.y = below.position.y
			_:
				if best["side"] == &"left":
					card.position.x = left.end.x - card.size.x
				card.position.y = clampf(floorf(frame.get_center().y - card.size.y * 0.5), EDGE, view.y - EDGE - card.size.y)
		out["panel"] = card
	return _with_frame(out, frame)


## `out` with the control's frame, and on which side of it the card stands.
static func _with_frame(out: Dictionary, frame: Rect2) -> Dictionary:
	var card: Rect2 = out["panel"]
	var side: StringName = &"right"
	if card.end.y <= frame.position.y:
		side = &"above"
	elif card.position.y >= frame.end.y:
		side = &"below"
	elif card.end.x <= frame.position.x:
		side = &"left"
	out["stands"] = side
	out["frame"] = frame
	return out


## The words alone in `room`: the least that has to give way for them to
## fit, {rows, given (how much gave way), fits}.
static func _words(ask: Dictionary, room: Vector2) -> Dictionary:
	var pad: float = ask["pad"]
	var step: int = ask["step"]
	var given: int = 0
	var last: Dictionary = {}
	for way: Array in [[ask["top"], ask["floor"], true, false], [ask["top"], ask["floor"], false, false], [ask["top"], ask["last"], false, true]]:
		for px: int in _sizes(way[0], way[1], step):
			var rows: Dictionary = _rows(ask, room.x - 2.0 * pad, px, way[2], way[3])
			last = {"rows": rows, "given": given, "fits": rows["fits"] and float(rows["height"]) + 2.0 * pad <= room.y}
			if last["fits"]:
				var tidy: int = _tidy_px(ask, rows)
				if tidy != px:
					last["rows"] = _rows(ask, room.x - 2.0 * pad, tidy, way[2], way[3])
				return last
			given += 1
	return last


## A card with the words `found` at the bottom of `room`.
static func _place_words(ask: Dictionary, found: Dictionary, room: Rect2) -> Dictionary:
	var pad: float = ask["pad"]
	var rows: Dictionary = found["rows"]
	var tall: float = minf(ceilf(float(rows["height"]) + 2.0 * pad), room.size.y)
	var out: Dictionary = _column(ask, rows, Rect2(pad, pad, room.size.x - 2.0 * pad, tall - 2.0 * pad))
	out["panel"] = Rect2(room.position.x, room.end.y - tall, room.size.x, tall)
	out["cell"] = 0.0
	out["fits"] = found["fits"]
	return out


static func _spare(found: Dictionary) -> float:
	var room: Rect2 = found["room"]
	return room.size.y - float((found["rows"] as Dictionary)["height"])


# ----------------------------------------------------------------------------
# Right to left
# ----------------------------------------------------------------------------

static func _mirror(out: Dictionary) -> void:
	var width: float = (out["panel"] as Rect2).size.x
	for part: String in ["title", "caption", "picture", "pips"]:
		var rect: Rect2 = out[part]
		if rect.has_area():
			out[part] = Rect2(width - rect.end.x, rect.position.y, rect.size.x, rect.size.y)
	var buttons: Array[Rect2] = out["buttons"]
	for index: int in buttons.size():
		buttons[index].position.x = width - buttons[index].end.x


# ----------------------------------------------------------------------------
# Pointer lines
# ----------------------------------------------------------------------------

## The lines of a caption: one from each of `starts` (under the last line, at
## the word) to the piece it names, the frame of the same number in `named`.
## All of them or none ([]): one word with a line and the next without reads
## like a mistake. None when one would cross one of `words` or one of
## `pieces` (the boxes of everything that stands in the picture), when two
## would cross, or with more than LINES_MOST. One word may name two pieces:
## its lines start at one point.
static func pointer_lines(starts: Array[Vector2], named: Array[Rect2], words: Array[Rect2], pieces: Array[Rect2]) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if starts.size() > LINES_MOST:
		return out
	for index: int in starts.size():
		var line: PackedVector2Array = pointer_line(starts[index], named[index], words)
		var free: bool = line.size() == 2
		for piece: Rect2 in pieces:
			free = free and not crosses(line[0], line[1], piece)
		for other: PackedVector2Array in out:
			free = free and (line[0] == other[0] or not lines_cross(line[0], line[1], other[0], other[1]))
		if not free:
			return [] as Array[PackedVector2Array]
		out.append(line)
	return out


## The line from a caption's word to the piece it names: from `from` (under
## the caption's last line, at the word) to the top of the piece's `frame`.
## Empty when it would cross one of `words` or has no room.
static func pointer_line(from: Vector2, frame: Rect2, words: Array[Rect2]) -> PackedVector2Array:
	var inset: float = minf(6.0, frame.size.x * 0.5)
	var to: Vector2 = Vector2(clampf(from.x, frame.position.x + inset, frame.end.x - inset), frame.position.y - LINE_END)
	if to.y < from.y + LINE_LEAST:
		return PackedVector2Array()
	for word: Rect2 in words:
		if crosses(from, to, word.grow(LINE_CLEAR)):
			return PackedVector2Array()
	return PackedVector2Array([from, to])


## Whether the line from `from` to `to` touches `rect`.
static func crosses(from: Vector2, to: Vector2, rect: Rect2) -> bool:
	# The part of the line (0 to 1) inside the rectangle's two bands.
	var enter: float = 0.0
	var leave: float = 1.0
	for axis: int in 2:
		var start: float = from[axis]
		var run: float = to[axis] - start
		if absf(run) < 0.0001:
			if start < rect.position[axis] or start > rect.end[axis]:
				return false
			continue
		var a: float = (rect.position[axis] - start) / run
		var b: float = (rect.end[axis] - start) / run
		enter = maxf(enter, minf(a, b))
		leave = minf(leave, maxf(a, b))
	return enter <= leave


## Whether the line from `a` to `b` meets the line from `c` to `d`.
static func lines_cross(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	return Geometry2D.segment_intersects_segment(a, b, c, d) != null
