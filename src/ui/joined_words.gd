extends Node
## JoinedWords: where a wrapping Label breaks its lines on the web.
##
##     const JoinedWords := preload("res://src/ui/joined_words.gd")
##     JoinedWords.attach(label)
##
## Words that belong together stay on one line: a no-break space (U+00A0)
## joins them ("Kin [+]", "All set?", PlanLines.in_one_piece()). Godot
## respects it only with its line breaking data. The editor has that data; an
## export does not (project setting
## internationalization/locale/include_text_server_data: 4 MB more for every
## phone to load), and without it a line may end at a no-break space as at any
## other space: "All / set?".
##
## So the breaks are put in by hand there, and while at it well (shared_out()):
## no line more than the words need, a break after a sentence before one
## inside it, and lines of about one length, so that none is left with one
## lone word ("... then tap the / Observer."). In the editor the label breaks
## its lines itself, and its text reads as it was written.
##
## attach() asks the text engine once (engine_parts_them()); where it parts
## joined words, a child of the label looks at the label's text every frame,
## after everything else has written (process_priority), and keep() writes it
## with its breaks. A text whose breaks would take a line more than the label
## shows stays as it is (whole words matter more). The label's accessible name
## and tooltip are not touched.
##
## The rule is shared_out(), pure. Tests: tests/unit/test_joined_words.gd, and
## the fit pass of tests/ui/test_board_words_smoke.gd with `parts_override`.

const NBSP: String = "\u00a0"
## What a break inside a sentence costs. The room a line leaves free costs its
## share of the width, squared: a half empty line as much as such a break.
const INSIDE_SENTENCE: float = 0.25
## The words are measured one by one: free of the label's own rounding.
const SPARE: float = 1.0

## Tests: 1 = the engine parts joined words, 0 = it does not, -1 = ask it.
static var parts_override: int = -1

static var _engine_parts: int = -1

## What the label had when keep() last looked at it.
var _seen_text: String = ""
var _seen_width: float = -1.0
var _seen_px: int = 0


## Looks after `label` from now on, where the engine needs it. Returns the
## child that does it, else null.
static func attach(label: Label) -> Node:
	if label == null or not engine_parts_them(label.get_theme_font(&"font")):
		return null
	var keeper: Node = new()
	keeper.name = "JoinedWords"
	keeper.process_priority = 1000
	label.add_child(keeper)
	return keeper


## True where the text engine breaks a line at a no-break space.
static func engine_parts_them(font: Font) -> bool:
	if parts_override >= 0:
		return parts_override == 1
	if _engine_parts < 0 and font != null:
		var probe: TextParagraph = TextParagraph.new()
		probe.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
		probe.add_string("a" + NBSP + "b", font, 16)
		probe.width = 1.0
		_engine_parts = 1 if probe.get_line_count() > 1 else 0
	return _engine_parts == 1


func _process(_delta: float) -> void:
	var label: Label = get_parent() as Label
	if label == null:
		return
	var px: int = label.get_theme_font_size(&"font_size")
	if label.text == _seen_text and is_equal_approx(label.size.x, _seen_width) and px == _seen_px:
		return
	keep(label)
	_seen_text = label.text
	_seen_width = label.size.x
	_seen_px = px


## Puts the breaks into `label`'s text, if it still shows the whole of it then.
static func keep(label: Label) -> void:
	var style: StyleBox = label.get_theme_stylebox(&"normal")
	var width: float = label.size.x - (style.get_minimum_size().x if style != null else 0.0) - SPARE
	if width <= 1.0 or label.get_line_count() <= 1:
		return
	var font: Font = label.get_theme_font(&"font")
	var px: int = label.get_theme_font_size(&"font_size")
	var before: String = label.text
	var after: String = shared_out(before, width, func(part: String) -> float:
		return font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	if after == before:
		return
	label.text = after
	if label.max_lines_visible >= 0 and label.get_line_count() > label.max_lines_visible:
		label.text = before


## `text` with a line break at the end of every line of `width`: as few lines
## as it needs, and of those the ones that cost least (INSIDE_SENTENCE, the
## room a line leaves free). Words joined by a no-break space are one word.
## `width_of` (text -> float) measures. A word wider than a line may break
## after its hyphens ("Fragment-Gather-Resolve"); a text with a part that is
## wider still comes back as it is: the label has to part that one.
static func shared_out(text: String, width: float, width_of: Callable) -> String:
	var space: float = width_of.call(" ")
	var out: PackedStringArray = PackedStringArray()
	for paragraph: String in text.split("\n"):
		var words: PackedStringArray = PackedStringArray()
		# The words that follow the one before them with no space between.
		var tied: Dictionary[int, bool] = {}
		for word: String in paragraph.split(" "):
			var parts: PackedStringArray = PackedStringArray([word])
			if word.contains("-") and float(width_of.call(word)) > width:
				parts = word.replace("-", "-\n").split("\n", false)
			for index: int in parts.size():
				if index > 0:
					tied[words.size()] = true
				words.append(parts[index])
		out.append(_share_out(words, tied, width, space, width_of))
	return "\n".join(out)


## The words from `first` up to `end` (not included) on one line.
static func _line_of(words: PackedStringArray, tied: Dictionary[int, bool], first: int, end: int) -> String:
	var line: String = words[first]
	for index: int in range(first + 1, end):
		line += words[index] if tied.has(index) else " " + words[index]
	return line


## One paragraph. Worked out from its last word back: for the words from each
## one on, how many lines they need, what these cost, and where the second of
## them begins.
static func _share_out(words: PackedStringArray, tied: Dictionary[int, bool], width: float, space: float, width_of: Callable) -> String:
	var count: int = words.size()
	var lines: PackedInt32Array = PackedInt32Array()
	var costs: PackedFloat64Array = PackedFloat64Array()
	var next: PackedInt32Array = PackedInt32Array()
	var widths: PackedFloat64Array = PackedFloat64Array()
	lines.resize(count + 1)
	costs.resize(count + 1)
	next.resize(count + 1)
	for word: String in words:
		widths.append(float(width_of.call(word)))
	for first: int in range(count - 1, -1, -1):
		var used: float = 0.0
		for last: int in range(first, count):
			used += widths[last] + (space if last > first and not tied.has(last) else 0.0)
			if used > width:
				break
			var rest: int = last + 1
			var cost: float = costs[rest] + pow(1.0 - used / width, 2.0)
			if rest < count and not _ends_sentence(words[last]):
				cost += INSIDE_SENTENCE
			if lines[first] == 0 or lines[rest] + 1 < lines[first] or (lines[rest] + 1 == lines[first] and cost < costs[first]):
				lines[first] = lines[rest] + 1
				costs[first] = cost
				next[first] = rest
		if lines[first] == 0:
			return _line_of(words, tied, 0, count)
	if lines[0] == 1:
		return _line_of(words, tied, 0, count)
	var out: PackedStringArray = PackedStringArray()
	var at: int = 0
	while at < count:
		out.append(_line_of(words, tied, at, next[at]).strip_edges())
		at = next[at]
	return "\n".join(out)


static func _ends_sentence(word: String) -> bool:
	return word.ends_with(".") or word.ends_with("?") or word.ends_with("!")
