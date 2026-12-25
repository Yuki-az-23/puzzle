extends RefCounted
## The optional "tutorial" of a level file (spec 15.10), parsed and VALIDATED:
## an ordered list of steps, each a short caption plus a declarative
## description of what to show while the words appear.
##
##     const TutorialData := preload("res://src/levels/tutorial_data.gd")
##     var tutorial: TutorialData = level.tutorial        # never null
##     if tutorial.has_steps(): ...
##
## Pure data: no scene tree, no simulation. LevelData calls parse() and adds
## the errors and warnings to its own (the file format is documented in the
## header of level_data.gd). A demo is turned into the dictionary of a
## MINIATURE LEVEL (Demo.level_dict); LevelData validates that with its own
## rules and stores the result in Demo.level. tutorial_demo.gd then plays it
## through the real GameSession, and src/ui/tutorial_player.gd shows it.
##
## A step shows one of three things (Step.kind()):
##   &"demo"   a miniature grid resolved by the real rules and replayed
##   &"point"  a highlight on one element of the board's HUD (POINT_TARGETS)
##   &"text"   the caption alone
##
## CAPTION MARKUP (Step.words)
##   "A [adder:Kin] turns them | [good:collected]"
##   [KIND:words]    emphasised words, drawn in the colour and with the shape
##                   of the thing they name; KIND is one of EMPHASIS_KINDS.
##                   [good:...] draws a tick and [chaos:...] a red arrow:
##                   they say how something went. The Pulse button's name is
##                   [pulse:Pulse], the gauge's [gauge:gauge]
##   {key:ACTION}    the key bound to an action right now, drawn as a key cap
##   {keys:ACTION}   all keys of that action
##   |               splits the caption in two parts; the second part appears
##                   when the step's cue happens (see CUES)
##
## TOUCH CAPTION (spec 15.23): a step whose caption names a key ("Tap a
## cell, or {key:ui_accept}") also has "caption_touch", the same sentence
## without the key ("Tap a cell"). It is shown instead while key hints are
## hidden (a touch phone with no key pressed yet; KeyHints, src/ui): the
## player asks for it with shown_words(true). Same markup as the caption,
## the same number of "|" parts, and no {key:} / {keys:} token (each is an
## error). A caption with a key token and no caption_touch is a warning.
## Screen readers keep the caption with its key (plain_caption()). The
## tutorial tests check what caption_touch names against the demo too.
##
## TIMER MODES (first world, fix round 1 of Task 6.3): a step with "timer":
## "on" shows only while the player's Auto-pulse timer setting has a
## countdown (Standard, Long, Very long), one with "off" only while it is
## Off; a step without the key always shows (Step.timer &""). `steps` keeps
## every valid step; what a player shows is steps_for(timer_off), picked
## when it opens, and step_in(wanted, count) clamps a resumed step into it.
## An unknown value is a warning (the step then always shows), and so is a
## tutorial that leaves either mode with no step (the intro panel is shown
## there instead). Step.index stays the position in `steps`; a player counts
## its own list.
##
## LANGUAGES (spec 15.22): `caption` and `words` are the English source, which
## is what validation checks (word count, markup). What the player reads and
## hears is Step.shown_words() / plain_caption(): the caption translated with
## I18n.t_data() and THEN parsed, so a translation keeps the same tokens. A
## translation whose markup is broken or has another number of "|" parts is
## not shown; the English words are.

const GameTypes := preload("res://src/systems/game_types.gd")
const KeyBindings := preload("res://src/systems/key_bindings.gd")
const Self := preload("res://src/levels/tutorial_data.gd")
const I18n := preload("res://src/systems/i18n.gd")

## More steps than this is a warning.
const MAX_STEPS: int = 8
## Captions aim for 2 to 7 words; more than this is a warning.
const MAX_CAPTION_WORDS: int = 9
## A demo grid is a miniature: at most this many columns and rows.
const DEMO_MAX_SIZE: Vector2i = Vector2i(7, 5)
## A demo has at most this many pulses.
const DEMO_MAX_TURNS: int = 3

const KIND_DEMO: StringName = &"demo"
const KIND_POINT: StringName = &"point"
const KIND_TEXT: StringName = &"text"

## Word kind of a "{key:...}" token (not an emphasis kind).
const WORD_KEY: StringName = &"key"

## What "[KIND:words]" may name: the four operators, the four particle types,
## the cell kinds, the two sides of the gauge, good / bad outcomes, combos,
## and two controls: the Pulse button and the chaos gauge itself.
const EMPHASIS_KINDS: Array[StringName] = [
	&"adder", &"subtractor", &"multiplier", &"divider",
	&"red", &"blue", &"green", &"yellow",
	&"wall", &"source", &"collector",
	&"chaos", &"order", &"good", &"bad", &"combo",
	&"pulse", &"gauge",
]

## HUD elements a step can point at.
const POINT_TARGETS: Array[StringName] = [
	&"tray", &"wave", &"pulse", &"gauge", &"score", &"collectors", &"hint", &"rewind",
	&"pieces",
]

## When the second part of a caption ("a | b") appears:
##   auto     the first combo, else the first operator that acts, else the
##            first lost particle, else the first particle an operator turns,
##            else the first collected one, else the first placement, else
##            the end of the demo
##   start    at once          place    after the first shown plan action
##   spawn    when particles leave the source
##   turn     when particles first reach an operator (even if it only turns them)
##   operate  when an operator first acts (merge, split, ...; not a pass)
##   collect / lost / combo    at the first such event
##   end      when the demo has finished (after the last shown plan action
##            when it does not pulse)
const CUE_AUTO: StringName = &"auto"
const CUE_START: StringName = &"start"
const CUE_PLACE: StringName = &"place"
const CUE_SPAWN: StringName = &"spawn"
const CUE_TURN: StringName = &"turn"
const CUE_OPERATE: StringName = &"operate"
const CUE_COLLECT: StringName = &"collect"
const CUE_LOST: StringName = &"lost"
const CUE_COMBO: StringName = &"combo"
const CUE_END: StringName = &"end"
const CUES: Array[StringName] = [
	&"auto", &"start", &"place", &"spawn", &"turn", &"operate", &"collect", &"lost", &"combo", &"end",
]

const STEP_KEYS: Array[String] = ["caption", "caption_touch", "demo", "point", "cue", "alt", "timer"]

## TIMER MODES: the values of a step's "timer".
const TIMER_ON: StringName = &"on"
const TIMER_OFF: StringName = &"off"
const TIMER_MODES: Array[StringName] = [&"on", &"off"]
const DEMO_KEYS: Array[String] = [
	"grid_size", "sources", "collection_zones", "obstacles", "entropy", "operators", "turns", "pulse",
]
const ACTION_OPS: Array[String] = ["place", "remove", "rotate", "move"]


## One unbreakable piece of a caption: a plain word, an emphasised run
## ("[adder:Kin]", which may hold several words) or a key cap.
class Word:
	extends RefCounted
	## Plain text directly before / after the marked part ("(" and "),").
	var pre: String = ""
	var post: String = ""
	## The word itself. For a key cap it is filled in by shown_text().
	var text: String = ""
	## &"" for a plain word, WORD_KEY, or one of EMPHASIS_KINDS.
	var kind: StringName = &""
	## Key caps: the action id, and whether every key of it is listed.
	var action: StringName = &""
	var all_keys: bool = false
	## 0 for the part before "|", 1 for the part after it.
	var segment: int = 0

	## What is drawn for the marked part: `text`, or the key name as it is
	## bound right now (KeyBindings.NO_KEY_TEXT, translated, when the action
	## has no key).
	func shown_text() -> String:
		if kind != WORD_KEY:
			return text
		var bindings: KeyBindings = KeyBindings.active()
		var label: String = bindings.describe(action) if all_keys else bindings.label_for(action)
		return I18n.t(KeyBindings.NO_KEY_TEXT) if label.is_empty() else label

	## The whole piece as plain text.
	func plain() -> String:
		return pre + shown_text() + post


## A miniature level plus what the player is shown doing on it.
class Demo:
	extends RefCounted
	## The miniature level in level-file format (see level_data.gd). Its
	## "solution" holds the operators that are already there and the shown plan
	## actions of every turn, so LevelData validates them like any solution.
	var level_dict: Dictionary = {}
	## The validated miniature level (a LevelData; set by LevelData, typed
	## loosely because level_data.gd preloads this script).
	var level: RefCounted = null
	## How many of the first turn's actions are operators that are already on
	## the grid when the step opens (they are not shown being placed).
	var preplaced: int = 0
	## Number of pulses (turns of the miniature level), at least 1.
	var turns: int = 1
	## False: the step only shows the plan actions, nothing is fired.
	var pulse: bool = true


## One step of the tutorial.
class Step:
	extends RefCounted
	## Position in the tutorial, from 0.
	var index: int = 0
	## Position in the file's "tutorial" array (differs from `index` only when
	## an earlier step was dropped for an error).
	var source_index: int = 0
	## The caption as written in the file.
	var caption: String = ""
	## The caption split into pieces, in reading order.
	var words: Array[Word] = []
	## 1, or 2 when the caption has a "|".
	var segments: int = 1
	## The HUD element to highlight (one of POINT_TARGETS), &"" for none.
	var point: StringName = &""
	## The miniature grid to play, or null.
	var demo: Demo = null
	## When the second caption part appears (one of CUES).
	var cue: StringName = &"auto"
	## Optional full sentence for screen readers describing the picture.
	var alt: String = ""
	## TIMER MODES: TIMER_ON, TIMER_OFF, or &"" (shown in both modes).
	var timer: StringName = &""
	## The key-free caption for touch phones ("" = none) and its words, the
	## English source (TOUCH CAPTION in the header).
	var caption_touch: String = ""
	var touch_words: Array[Word] = []
	## shown_words() of the last translated caption, and the text it was
	## parsed from; the same for the touch caption.
	var _shown_source: String = ""
	var _shown_words: Array[Word] = []
	var _touch_source: String = ""
	var _touch_shown: Array[Word] = []

	## TIMER MODES: true when the step shows while the player's Auto-pulse
	## timer setting is Off (`timer_off`) or has a countdown (false).
	func shows_at(timer_off: bool) -> bool:
		if timer == &"":
			return true
		return timer == (TIMER_OFF if timer_off else TIMER_ON)

	## KIND_DEMO, KIND_POINT or KIND_TEXT.
	func kind() -> StringName:
		if demo != null:
			return KIND_DEMO
		if point != &"":
			return KIND_POINT
		return KIND_TEXT

	## The words the player is shown: the caption in the active language
	## (I18n.t_data(caption)), parsed like `words`. `words` itself in English,
	## and whenever the translation's markup is broken or its number of parts
	## ("|") differs from the English one. `touch`: the touch caption instead,
	## when the step has one (key hints hidden, TOUCH CAPTION); a translation
	## of it that names a key is not shown either.
	func shown_words(touch: bool = false) -> Array[Word]:
		if touch and has_touch_caption():
			var touch_text: String = I18n.t_data(caption_touch)
			if touch_text == caption_touch:
				return touch_words
			if touch_text != _touch_source:
				_touch_source = touch_text
				_touch_shown = _translated_words(touch_text, touch_words, true)
			return _touch_shown
		var text: String = I18n.t_data(caption)
		if text == caption:
			return words
		if text != _shown_source:
			_shown_source = text
			_shown_words = _translated_words(text, words, false)
		return _shown_words

	## True when the step has a caption for touch phones.
	func has_touch_caption() -> bool:
		return not caption_touch.is_empty()

	## True when the caption names a key ({key:} or {keys:}).
	func names_a_key() -> bool:
		for word: Word in words:
			if word.kind == WORD_KEY:
				return true
		return false

	func _translated_words(text: String, fallback: Array[Word], key_free: bool) -> Array[Word]:
		var scratch: Self = Self.new()
		var probe: Step = Step.new()
		probe.caption = text
		scratch._parse_caption(probe, "")
		if not scratch.errors.is_empty() or probe.segments != segments or probe.words.is_empty():
			return fallback
		if key_free and probe.names_a_key():
			return fallback
		return probe.words

	## The caption as one plain sentence (markup removed, key names filled
	## in), ending with a full stop: what a screen reader is given. In the
	## active language (shown_words()).
	func plain_caption() -> String:
		var parts: PackedStringArray = PackedStringArray()
		for word: Word in shown_words():
			parts.append(word.plain())
		var sentence: String = " ".join(parts).strip_edges()
		if sentence.is_empty():
			return ""
		var last: String = sentence.right(1)
		if last != "." and last != "!" and last != "?":
			if last == ":" or last == "," or last == ";":
				sentence = sentence.left(sentence.length() - 1)
			sentence += "."
		return sentence

	## Number of words a reader has to read (an emphasised run counts each of
	## its words, a key cap counts as one). `touch`: of the touch caption.
	func word_count(touch: bool = false) -> int:
		var count: int = 0
		for word: Word in (touch_words if touch else words):
			if word.kind == WORD_KEY:
				count += 1
			else:
				count += word.text.split(" ", false).size()
		return count

	## The emphasis kinds used in the caption, each once, in reading order.
	## `touch`: of the touch caption.
	func emphasis_kinds(touch: bool = false) -> Array[StringName]:
		var kinds: Array[StringName] = []
		for word: Word in (touch_words if touch else words):
			if word.kind != &"" and word.kind != WORD_KEY and not kinds.has(word.kind):
				kinds.append(word.kind)
		return kinds


## The steps, in order. Steps that failed validation are left out.
var steps: Array[Step] = []
## Problems that make the tutorial (and so the level file) unusable.
var errors: PackedStringArray = PackedStringArray()
## Things that look wrong but still work.
var warnings: PackedStringArray = PackedStringArray()


## True when there is something to show.
func has_steps() -> bool:
	return not steps.is_empty()


## TIMER MODES: the steps a player shows while the Auto-pulse timer setting
## is Off (`timer_off`) or has a countdown, in order (may be empty).
func steps_for(timer_off: bool) -> Array[Step]:
	var shown: Array[Step] = []
	for step: Step in steps:
		if step.shows_at(timer_off):
			shown.append(step)
	return shown


## TIMER MODES: the step to open at when `wanted` is asked for (a resumed
## or requested step) and the shown list has `count` steps: clamped into
## 0 .. count - 1, -1 when there is none.
static func step_in(wanted: int, count: int) -> int:
	if count <= 0:
		return -1
	return clampi(wanted, 0, count - 1)


## Parses the value of a level's "tutorial" key. Always returns an object;
## `errors` and `warnings` say what is wrong, each starting with the place
## ("tutorial[2].caption: ..."). `level_number` is given to the miniature
## levels; `entropy_enabled` is whether the level itself has a gauge (pointing
## at a hidden gauge is a warning).
static func parse(value: Variant, level_number: int = 1, entropy_enabled: bool = true) -> Self:
	var tutorial: Self = Self.new()
	if value == null:
		return tutorial
	if typeof(value) != TYPE_ARRAY:
		tutorial.errors.append("tutorial: must be an array of steps")
		return tutorial
	var list: Array = value
	if list.is_empty():
		tutorial.warnings.append("tutorial: has no steps, the intro text is shown instead")
		return tutorial
	if list.size() > MAX_STEPS:
		tutorial.warnings.append("tutorial: %d steps; keep it to %d or fewer" % [list.size(), MAX_STEPS])
	for i: int in list.size():
		var label: String = "tutorial[%d]" % i
		if typeof(list[i]) != TYPE_DICTIONARY:
			tutorial.errors.append("%s: must be an object with a \"caption\"" % label)
			continue
		var entry: Dictionary = list[i]
		var before: int = tutorial.errors.size()
		var step: Step = tutorial._parse_step(entry, label, level_number, entropy_enabled)
		step.source_index = i
		if tutorial.errors.size() == before:
			step.index = tutorial.steps.size()
			tutorial.steps.append(step)
	if tutorial.has_steps():
		for timer_off: bool in [false, true]:
			if tutorial.steps_for(timer_off).is_empty():
				tutorial.warnings.append("tutorial: no step shows while the Auto-pulse timer is %s; the intro text is shown instead" % ("off" if timer_off else "on"))
	return tutorial


# ----------------------------------------------------------------------------
# Steps
# ----------------------------------------------------------------------------

func _parse_step(entry: Dictionary, label: String, level_number: int, entropy_enabled: bool) -> Step:
	var step: Step = Step.new()
	for key: Variant in entry:
		var key_text: String = str(key)
		if not key_text.begins_with("_") and not STEP_KEYS.has(key_text):
			warnings.append("%s: unknown key '%s'" % [label, key_text])

	var caption_value: Variant = entry.get("caption")
	if typeof(caption_value) != TYPE_STRING or String(caption_value).strip_edges().is_empty():
		errors.append("%s.caption: required non-empty string" % label)
	else:
		step.caption = caption_value
		_parse_caption(step, "%s.caption" % label)
	_parse_touch_caption(step, entry, label)

	if entry.has("alt"):
		if typeof(entry["alt"]) == TYPE_STRING:
			step.alt = entry["alt"]
			for token: String in KeyBindings.unknown_tokens(step.alt):
				warnings.append("%s.alt: '%s' names no action, it will be read as written" % [label, token])
		else:
			errors.append("%s.alt: must be a string" % label)

	var has_demo: bool = entry.has("demo") and entry["demo"] != null
	var has_point: bool = entry.has("point") and entry["point"] != null
	if has_demo and has_point:
		errors.append("%s: has both \"demo\" and \"point\"; a step shows one thing" % label)
	elif has_point:
		var target: String = str(entry["point"]).strip_edges().to_lower()
		if typeof(entry["point"]) != TYPE_STRING or not POINT_TARGETS.has(StringName(target)):
			errors.append("%s.point: unknown target '%s' (use %s)" % [label, str(entry["point"]), _list(POINT_TARGETS)])
		else:
			step.point = StringName(target)
			if step.point == &"gauge" and not entropy_enabled:
				warnings.append("%s.point: the level has no entropy gauge, nothing will be highlighted" % label)
	elif has_demo:
		if typeof(entry["demo"]) != TYPE_DICTIONARY:
			errors.append("%s.demo: must be an object" % label)
		else:
			var demo_entry: Dictionary = entry["demo"]
			step.demo = _parse_demo(demo_entry, "%s.demo" % label, level_number)

	if entry.has("timer"):
		var mode: String = str(entry["timer"]).strip_edges().to_lower()
		if typeof(entry["timer"]) != TYPE_STRING or not TIMER_MODES.has(StringName(mode)):
			warnings.append("%s.timer: unknown mode '%s' (use %s); the step always shows" % [label, str(entry["timer"]), _list(TIMER_MODES)])
		else:
			step.timer = StringName(mode)

	if entry.has("cue"):
		var cue_text: String = str(entry["cue"]).strip_edges().to_lower()
		if typeof(entry["cue"]) != TYPE_STRING or not CUES.has(StringName(cue_text)):
			errors.append("%s.cue: unknown cue '%s' (use %s)" % [label, str(entry["cue"]), _list(CUES)])
		else:
			step.cue = StringName(cue_text)
			if step.segments < 2:
				warnings.append("%s.cue: has no effect, the caption has no \"|\"" % label)
			elif not has_demo and step.cue != CUE_START and step.cue != CUE_AUTO:
				warnings.append("%s.cue: has no effect without a \"demo\"" % label)
	return step


## "caption_touch" (TOUCH CAPTION in the header): parsed like the caption,
## with no key token and the caption's number of parts.
func _parse_touch_caption(step: Step, entry: Dictionary, label: String) -> void:
	if not entry.has("caption_touch"):
		if step.names_a_key():
			warnings.append("%s.caption: names a key but has no \"caption_touch\" for touch phones" % label)
		return
	var value: Variant = entry["caption_touch"]
	var where: String = "%s.caption_touch" % label
	if typeof(value) != TYPE_STRING or String(value).strip_edges().is_empty():
		errors.append("%s: must be a non-empty string" % where)
		return
	var probe: Step = Step.new()
	probe.caption = value
	var before: int = errors.size()
	_parse_caption(probe, where)
	if errors.size() != before:
		return
	if probe.names_a_key():
		errors.append("%s: names a key; it is shown where there are no keys" % where)
		return
	if probe.segments != step.segments:
		errors.append("%s: has %d part(s), the caption %d; give it the same \"|\"" % [where, probe.segments, step.segments])
		return
	step.caption_touch = value
	step.touch_words = probe.words


## Splits the caption into Words and checks the markup.
func _parse_caption(step: Step, label: String) -> void:
	var text: String = step.caption
	for token: String in KeyBindings.unknown_tokens(text):
		errors.append("%s: '%s' names no action (see KeyBindings.ACTIONS)" % [label, token])
	var parts: PackedStringArray = text.split("|")
	if parts.size() > 2:
		errors.append("%s: more than one \"|\"; a caption has at most two parts" % label)
		return
	step.segments = parts.size()
	for segment: int in parts.size():
		var chunks: PackedStringArray = _chunks(parts[segment])
		if chunks.is_empty():
			errors.append("%s: the part %s \"|\" is empty" % [label, "before" if segment == 0 else "after"])
			continue
		for chunk: String in chunks:
			var word: Word = _parse_word(chunk, label)
			if word != null:
				word.segment = segment
				step.words.append(word)
	var count: int = step.word_count()
	if count > MAX_CAPTION_WORDS:
		warnings.append("%s: %d words; aim for 2 to 7 (more than %d is too long to read in step with the picture)" % [
			label, count, MAX_CAPTION_WORDS])


## Whitespace-separated pieces; spaces inside "[...]" or "{...}" do not split.
static func _chunks(text: String) -> PackedStringArray:
	var chunks: PackedStringArray = PackedStringArray()
	var current: String = ""
	var depth: int = 0
	for i: int in text.length():
		var character: String = text[i]
		if character == "[" or character == "{":
			depth += 1
		elif character == "]" or character == "}":
			depth = maxi(0, depth - 1)
		if depth == 0 and (character == " " or character == "\t" or character == "\n"):
			if not current.is_empty():
				chunks.append(current)
			current = ""
		else:
			current += character
	if not current.is_empty():
		chunks.append(current)
	return chunks


## One chunk -> Word; null (after adding an error) when the markup is wrong.
func _parse_word(chunk: String, label: String) -> Word:
	var word: Word = Word.new()
	var square: int = chunk.find("[")
	var curly: int = chunk.find("{")
	if square < 0 and curly < 0:
		if chunk.contains("]") or chunk.contains("}"):
			errors.append("%s: '%s' closes a bracket that was never opened" % [label, chunk])
			return null
		word.text = chunk
		return word
	var open: int = square if curly < 0 or (square >= 0 and square < curly) else curly
	var closer: String = "]" if chunk[open] == "[" else "}"
	var close: int = chunk.find(closer, open)
	if close < 0:
		errors.append("%s: '%s' is missing its '%s'" % [label, chunk, closer])
		return null
	word.pre = chunk.left(open)
	word.post = chunk.substr(close + 1)
	for extra: String in ["[", "]", "{", "}"]:
		if word.post.contains(extra) or word.pre.contains(extra):
			errors.append("%s: '%s' holds two marked words; put a space between them" % [label, chunk])
			return null
	var inner: String = chunk.substr(open + 1, close - open - 1)
	var colon: int = inner.find(":")
	if colon < 0:
		errors.append("%s: '%s' needs a kind and a colon, e.g. [adder:%s]" % [label, chunk.substr(open, close - open + 1), GameTypes.op_name(GameTypes.OpType.ADDER)])
		return null
	var kind_text: String = inner.left(colon).strip_edges().to_lower()
	var body: String = inner.substr(colon + 1).strip_edges()
	if closer == "}":
		# "{key:ACTION}" / "{keys:ACTION}"; unknown actions were reported above.
		if kind_text != "key" and kind_text != "keys":
			errors.append("%s: '{%s}' is not a key token; use {key:ACTION}, or [KIND:words] for emphasis" % [label, inner])
			return null
		if not KeyBindings.has_action(StringName(body)):
			return null
		word.kind = WORD_KEY
		word.action = StringName(body)
		word.all_keys = kind_text == "keys"
		return word
	if not EMPHASIS_KINDS.has(StringName(kind_text)):
		errors.append("%s: unknown emphasis '%s' in '[%s]' (use %s)" % [label, kind_text, inner, _list(EMPHASIS_KINDS)])
		return null
	if body.is_empty():
		errors.append("%s: '[%s]' has no words after the colon" % [label, inner])
		return null
	word.kind = StringName(kind_text)
	word.text = " ".join(body.split(" ", false))
	return word


# ----------------------------------------------------------------------------
# Demos
# ----------------------------------------------------------------------------

func _parse_demo(entry: Dictionary, label: String, level_number: int) -> Demo:
	var demo: Demo = Demo.new()
	for key: Variant in entry:
		var key_text: String = str(key)
		if not key_text.begins_with("_") and not DEMO_KEYS.has(key_text):
			warnings.append("%s: unknown key '%s'" % [label, key_text])

	var size_value: Variant = _pos(entry.get("grid_size"))
	var size: Vector2i = Vector2i(GameTypes.GRID_MIN_SIZE, GameTypes.GRID_MIN_SIZE)
	if size_value == null:
		errors.append("%s.grid_size: required [width, height]" % label)
	else:
		size = size_value
		if size.x < GameTypes.GRID_MIN_SIZE or size.y < GameTypes.GRID_MIN_SIZE \
				or size.x > DEMO_MAX_SIZE.x or size.y > DEMO_MAX_SIZE.y:
			errors.append("%s.grid_size: %dx%d; a demo grid is %dx%d to %dx%d" % [
				label, size.x, size.y, GameTypes.GRID_MIN_SIZE, GameTypes.GRID_MIN_SIZE, DEMO_MAX_SIZE.x, DEMO_MAX_SIZE.y])

	if entry.has("pulse"):
		if typeof(entry["pulse"]) == TYPE_BOOL:
			demo.pulse = entry["pulse"]
		else:
			errors.append("%s.pulse: must be true or false" % label)

	# Plan actions: operators already there, then what each turn shows.
	var stock: Dictionary[int, int] = {}
	var solution: Array = []
	var first_actions: Array = []
	if entry.has("operators") and entry["operators"] != null:
		if typeof(entry["operators"]) != TYPE_ARRAY:
			errors.append("%s.operators: must be an array" % label)
		else:
			var placed: Array = entry["operators"]
			for j: int in placed.size():
				var op_label: String = "%s.operators[%d]" % [label, j]
				if typeof(placed[j]) != TYPE_DICTIONARY:
					errors.append("%s: must be an object with \"type\", \"pos\" and \"dir\"" % op_label)
					continue
				var action: Dictionary = (placed[j] as Dictionary).duplicate()
				action["op"] = "place"
				if _check_action(action, op_label, size, stock):
					first_actions.append(action)
			demo.preplaced = first_actions.size()

	var turn_actions: Array = []
	if entry.has("turns") and entry["turns"] != null:
		if typeof(entry["turns"]) != TYPE_ARRAY or (entry["turns"] as Array).is_empty():
			errors.append("%s.turns: must be a non-empty array of {\"actions\": [...]}" % label)
		else:
			var turns_list: Array = entry["turns"]
			if turns_list.size() > DEMO_MAX_TURNS:
				errors.append("%s.turns: %d turns; a demo has at most %d" % [label, turns_list.size(), DEMO_MAX_TURNS])
			for t: int in turns_list.size():
				var turn_label: String = "%s.turns[%d]" % [label, t]
				var actions: Array = []
				if typeof(turns_list[t]) != TYPE_DICTIONARY:
					errors.append("%s: must be an object with \"actions\"" % turn_label)
				else:
					var turn_entry: Dictionary = turns_list[t]
					for key: Variant in turn_entry:
						if not str(key).begins_with("_") and str(key) != "actions":
							warnings.append("%s: unknown key '%s'" % [turn_label, str(key)])
					var listed: Variant = turn_entry.get("actions", [])
					if typeof(listed) != TYPE_ARRAY:
						errors.append("%s.actions: must be an array" % turn_label)
					else:
						var listed_actions: Array = listed
						for j: int in listed_actions.size():
							var action_label: String = "%s.actions[%d]" % [turn_label, j]
							if typeof(listed_actions[j]) != TYPE_DICTIONARY:
								errors.append("%s: must be an object" % action_label)
							elif _check_action(listed_actions[j], action_label, size, stock):
								actions.append(listed_actions[j])
				turn_actions.append(actions)
	if turn_actions.is_empty():
		turn_actions.append([])
	demo.turns = turn_actions.size()
	if not demo.pulse and demo.turns > 1:
		errors.append("%s.pulse: false shows one plan only, but \"turns\" has %d entries" % [label, demo.turns])

	for t: int in turn_actions.size():
		var actions: Array = turn_actions[t]
		if t == 0:
			actions = first_actions + actions
		if not actions.is_empty():
			solution.append({"turn": t, "actions": actions})

	# Sources: "wave" may be left out (one particle on every turn).
	var sources: Array = []
	var sources_value: Variant = entry.get("sources")
	if typeof(sources_value) == TYPE_ARRAY:
		var listed_sources: Array = sources_value
		for item: Variant in listed_sources:
			if typeof(item) != TYPE_DICTIONARY:
				sources.append(item)
				continue
			var source: Dictionary = (item as Dictionary).duplicate()
			if not source.has("wave"):
				var wave: Array = []
				wave.resize(demo.turns)
				wave.fill(1)
				source["wave"] = wave
			elif typeof(source["wave"]) == TYPE_ARRAY:
				var given: Array = (source["wave"] as Array).duplicate()
				if given.size() > demo.turns:
					errors.append("%s.sources: a wave has %d entries but the demo has %d turn%s" % [
						label, given.size(), demo.turns, "" if demo.turns == 1 else "s"])
				while given.size() < demo.turns:
					given.append(0)
				source["wave"] = given
			sources.append(source)
	else:
		sources_value = null

	# Collectors: "required" may be left out.
	var zones: Variant = entry.get("collection_zones")
	if typeof(zones) == TYPE_ARRAY:
		var listed_zones: Array = zones
		var filled: Array = []
		for item: Variant in listed_zones:
			if typeof(item) == TYPE_DICTIONARY and not (item as Dictionary).has("required"):
				var zone: Dictionary = (item as Dictionary).duplicate()
				zone["required"] = 1
				filled.append(zone)
			else:
				filled.append(item)
		zones = filled

	var available: Dictionary = {}
	for op_type: int in GameTypes.OP_TYPE_COUNT:
		available[GameTypes.op_type_key(op_type)] = stock.get(op_type, 0)

	demo.level_dict = {
		"number": clampi(level_number, 1, GameTypes.LEVEL_COUNT),
		"name": "Tutorial demo",
		"grid_size": [size.x, size.y],
		"operators_available": available,
		"sources": sources if sources_value != null else null,
		"collection_zones": zones,
		"obstacles": entry.get("obstacles"),
		"entropy": entry.get("entropy"),
		"stars": {"1_star": 0, "2_star": 0, "3_star": 0},
		"allow_trivial": true,
		"solution": solution,
	}
	return demo


## Checks the shape of one plan action (same format as a level's "solution")
## and counts the stock it needs. Cell overlaps are checked by LevelData.
func _check_action(action: Dictionary, label: String, size: Vector2i, stock: Dictionary[int, int]) -> bool:
	var op: String = str(action.get("op", ""))
	var ok: bool = true
	match op:
		"place":
			var type_value: Variant = action.get("type")
			var op_type: int = GameTypes.OP_TYPE_KEYS.find(String(type_value).to_lower()) if typeof(type_value) == TYPE_STRING else -1
			if op_type < 0:
				errors.append("%s.type: unknown operator '%s' (use adder, subtractor, multiplier or divider)" % [label, str(type_value)])
				ok = false
			else:
				stock[op_type] = stock.get(op_type, 0) + 1
			ok = _check_cell(action, "pos", label, size) and ok
			if typeof(action.get("dir")) != TYPE_STRING or GameTypes.dir_from_name(action["dir"]) == Vector2i.ZERO:
				errors.append("%s.dir: unknown direction '%s' (use up, down, left or right)" % [label, str(action.get("dir"))])
				ok = false
		"remove":
			ok = _check_cell(action, "pos", label, size)
		"rotate":
			ok = _check_cell(action, "pos", label, size)
			if action.has("dir") and (typeof(action["dir"]) != TYPE_STRING or GameTypes.dir_from_name(action["dir"]) == Vector2i.ZERO):
				errors.append("%s.dir: unknown direction '%s' (use up, down, left or right)" % [label, str(action["dir"])])
				ok = false
		"move":
			ok = _check_cell(action, "from", label, size)
			ok = _check_cell(action, "to", label, size) and ok
		_:
			errors.append("%s.op: unknown action '%s' (use place, remove, rotate or move)" % [label, op])
			ok = false
	return ok


func _check_cell(action: Dictionary, key: String, label: String, size: Vector2i) -> bool:
	var value: Variant = _pos(action.get(key))
	if value == null:
		errors.append("%s.%s: required [x, y]" % [label, key])
		return false
	var pos: Vector2i = value
	if pos.x < 0 or pos.y < 0 or pos.x >= size.x or pos.y >= size.y:
		errors.append("%s.%s: [%d, %d] is outside the %dx%d demo grid" % [label, key, pos.x, pos.y, size.x, size.y])
		return false
	return true


## "[x, y]" with whole numbers -> Vector2i, anything else -> null.
static func _pos(value: Variant) -> Variant:
	if typeof(value) != TYPE_ARRAY:
		return null
	var pair: Array = value
	if pair.size() != 2:
		return null
	var numbers: Array[int] = []
	for item: Variant in pair:
		if typeof(item) == TYPE_INT:
			numbers.append(item)
		elif typeof(item) == TYPE_FLOAT and is_finite(item) and float(item) == floorf(item):
			numbers.append(int(item))
		else:
			return null
	return Vector2i(numbers[0], numbers[1])


static func _list(names: Array[StringName]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for item: StringName in names:
		parts.append(String(item))
	return ", ".join(parts)
