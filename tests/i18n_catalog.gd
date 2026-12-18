extends RefCounted
## Finds every text the game translates (spec 15.22), for the catalog tool
## (tests/i18n_extract.gd) and the catalog test (tests/unit/test_i18n.gd).
## Not exported (tests/ is left out of the web build).
##
## A text is translatable when the code hands it to I18n:
##   I18n.t("literal")                     the literal (I18n.t_noted() too)
##   I18n.tn("singular", "plural", n)      a plural entry, key "plural"
##   I18n.t(NAME) / I18n.t(NAME[...]) / I18n.t(str(NAME[...]))
##                                         every string literal in the
##                                         declaration of const NAME (a
##                                         String, Array or Dictionary const)
##                                         of the same script
##   I18n.t(Alias.NAME[...])               the same, in the script that
##                                         `const Alias := preload("...")`
##                                         names
## Dictionary KEYS of such a const are skipped (they are ids); only values
## count. A call whose argument is anything else (a variable, a call) is
## reported as "unresolved" with its file and line: the text it carries
## must reach the catalog another way (a const, or a level file).
## src/debug/ is skipped: the debug tools stay English. I18n.t_data(x) is
## not a call this tool reads: its texts come from the level files below.
##
## Level files (src/levels/data/world_*/level_*.json): "name", "intro",
## "hint", "cue", "cue_timer_off", "intro_timer_off" (LEVEL_TEXT_KEYS) and
## every tutorial step's "caption", "caption_touch" and "alt", whatever its
## "timer" mode (TUTORIAL_TEXT_KEYS; tutorial_player.gd shows them through
## I18n.t_data()).

const SOURCE_ROOT: String = "res://src"
const SKIPPED_DIRS: Array[String] = ["res://src/debug"]
const LEVEL_ROOT: String = "res://src/levels/data"
const LEVEL_TEXT_KEYS: Array[String] = ["name", "intro", "hint", "cue", "cue_timer_off", "intro_timer_off"]
const TUTORIAL_TEXT_KEYS: Array[String] = ["caption", "caption_touch", "alt"]

static var _call_re: RegEx = null
static var _literal_re: RegEx = null


## Everything that needs a translation:
##   {"texts": {key: "where"}, "plurals": {plural_key: singular},
##    "unresolved": ["file:line: code"]}
## "where" is the first place a key was found ("src/ui/hud.gd:120" or
## "level 7 intro").
static func collect() -> Dictionary:
	var texts: Dictionary = {}
	var plurals: Dictionary = {}
	var unresolved: Array[String] = []
	for path: String in _scripts(SOURCE_ROOT):
		_scan_script(path, texts, plurals, unresolved)
	_scan_levels(texts)
	return {"texts": texts, "plurals": plurals, "unresolved": unresolved}


static func _scan_script(path: String, texts: Dictionary, plurals: Dictionary, unresolved: Array[String]) -> void:
	var source: String = FileAccess.get_file_as_string(path)
	if source.is_empty():
		return
	var lines: PackedStringArray = source.split("\n")
	var aliases: Dictionary = _aliases(source)
	for i: int in lines.size():
		var line: String = lines[i]
		if line.strip_edges().begins_with("#"):
			continue
		var where: String = "%s:%d" % [path.trim_prefix("res://"), i + 1]
		var at: int = 0
		while true:
			var found: int = _find_call(line, at)
			if found < 0:
				break
			var is_plural: bool = line.substr(found, 8) == "I18n.tn("
			var open: int = line.find("(", found)
			var args: String = _balanced(line, open)
			at = open + 1
			if is_plural:
				var literals: Array[String] = _literals(args)
				if literals.size() >= 2:
					plurals[literals[1]] = literals[0]
					if not texts.has(literals[1]):
						texts[literals[1]] = where
				else:
					unresolved.append("%s: %s" % [where, line.strip_edges()])
				continue
			var arg: String = args.strip_edges()
			if arg.begins_with("\""):
				var literals: Array[String] = _literals(arg)
				if literals.size() == 1 and arg.ends_with("\""):
					_add(texts, literals[0], where)
					continue
			var resolved: Array[String] = _resolve(arg, source, aliases)
			if resolved.is_empty():
				unresolved.append("%s: %s" % [where, line.strip_edges()])
			for text: String in resolved:
				_add(texts, text, where)


## The literals behind a const reference such as NAME, NAME[x],
## str(NAME[x]), Alias.NAME[x]; [] when `arg` is not one.
static func _resolve(arg: String, source: String, aliases: Dictionary) -> Array[String]:
	var inner: String = arg
	if inner.begins_with("str(") and inner.ends_with(")"):
		inner = inner.substr(4, inner.length() - 5)
	var re: RegEx = RegEx.create_from_string("^(?:([A-Za-z_][A-Za-z0-9_]*)\\.)?([A-Z][A-Z0-9_]*)(\\[.*\\])?$")
	var m: RegExMatch = re.search(inner)
	if m == null:
		return []
	var alias: String = m.get_string(1)
	var name: String = m.get_string(2)
	var text: String = source
	if not alias.is_empty():
		if not aliases.has(alias):
			return []
		text = FileAccess.get_file_as_string(aliases[alias])
	return _const_literals(text, name)


## The string literals of `const NAME ... = <value>` in `source` (values of
## a Dictionary, not its keys).
static func _const_literals(source: String, name: String) -> Array[String]:
	var re: RegEx = RegEx.create_from_string("(?m)^(?:static )?const " + name + "\\b[^=]*=")
	var m: RegExMatch = re.search(source)
	if m == null:
		return []
	var start: int = m.get_end()
	# The value runs to the end of the line, or to the bracket that closes
	# the one it opens.
	var depth: int = 0
	var i: int = start
	var in_string: bool = false
	while i < source.length():
		var c: String = source[i]
		if in_string:
			if c == "\\":
				i += 2
				continue
			if c == "\"":
				in_string = false
		elif c == "\"":
			in_string = true
		elif c == "[" or c == "{" or c == "(":
			depth += 1
		elif c == "]" or c == "}" or c == ")":
			depth -= 1
		elif c == "\n" and depth <= 0:
			break
		i += 1
	var value: String = source.substr(start, i - start)
	var out: Array[String] = []
	for item: Dictionary in _literal_spans(value):
		# Skip Dictionary keys: a literal followed by ':' (after spaces).
		var rest: String = value.substr(item["end"]).strip_edges(true, false)
		if rest.begins_with(":"):
			continue
		out.append(item["text"])
	return out


static func _aliases(source: String) -> Dictionary:
	var out: Dictionary = {}
	var re: RegEx = RegEx.create_from_string("(?m)^const ([A-Za-z_][A-Za-z0-9_]*)\\s*:?=\\s*preload\\(\"(res://[^\"]+\\.gd)\"\\)")
	for m: RegExMatch in re.search_all(source):
		out[m.get_string(1)] = m.get_string(2)
	return out


static func _find_call(line: String, from: int) -> int:
	var best: int = -1
	for call: String in ["I18n.t(", "I18n.tn(", "I18n.t_noted("]:
		var at: int = line.find(call, from)
		if at >= 0 and (best < 0 or at < best):
			best = at
	return best


## The text between the bracket at `open` and its partner (to the end of the
## line when it does not close on this line).
static func _balanced(line: String, open: int) -> String:
	var depth: int = 0
	var in_string: bool = false
	var i: int = open
	while i < line.length():
		var c: String = line[i]
		if in_string:
			if c == "\\":
				i += 2
				continue
			if c == "\"":
				in_string = false
		elif c == "\"":
			in_string = true
		elif c == "(" or c == "[":
			depth += 1
		elif c == ")" or c == "]":
			depth -= 1
			if depth == 0:
				return line.substr(open + 1, i - open - 1)
		i += 1
	return line.substr(open + 1)


static func _literals(text: String) -> Array[String]:
	var out: Array[String] = []
	for item: Dictionary in _literal_spans(text):
		out.append(item["text"])
	return out


## Every "..." literal in `text`, unescaped: [{text, end}].
static func _literal_spans(text: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var i: int = 0
	while i < text.length():
		if text[i] != "\"":
			i += 1
			continue
		var j: int = i + 1
		var raw: String = ""
		while j < text.length() and text[j] != "\"":
			if text[j] == "\\" and j + 1 < text.length():
				raw += text.substr(j, 2)
				j += 2
				continue
			raw += text[j]
			j += 1
		out.append({"text": raw.c_unescape(), "end": j + 1})
		i = j + 1
	return out


static func _add(texts: Dictionary, text: String, where: String) -> void:
	if text.strip_edges().is_empty():
		return
	if not texts.has(text):
		texts[text] = where


static func _scan_levels(texts: Dictionary) -> void:
	for world: String in DirAccess.get_directories_at(LEVEL_ROOT):
		var dir: String = "%s/%s" % [LEVEL_ROOT, world]
		for file: String in DirAccess.get_files_at(dir):
			if not file.ends_with(".json"):
				continue
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s" % [dir, file]))
			if not data is Dictionary:
				continue
			var label: String = "%s/%s" % [world, file]
			for key: String in LEVEL_TEXT_KEYS:
				var value: Variant = (data as Dictionary).get(key)
				if value is String:
					_add(texts, value, "%s %s" % [label, key])
			var steps: Variant = (data as Dictionary).get("tutorial", [])
			if steps is Array:
				for step: Variant in steps:
					if not step is Dictionary:
						continue
					for key: String in TUTORIAL_TEXT_KEYS:
						if (step as Dictionary).get(key) is String:
							_add(texts, (step as Dictionary)[key], "%s %s" % [label, key])


static func _scripts(root: String) -> Array[String]:
	var out: Array[String] = []
	if root in SKIPPED_DIRS:
		return out
	for file: String in DirAccess.get_files_at(root):
		if file.ends_with(".gd"):
			out.append("%s/%s" % [root, file])
	for dir: String in DirAccess.get_directories_at(root):
		out.append_array(_scripts("%s/%s" % [root, dir]))
	return out


## The tokens a translation must keep exactly (as a sorted list): format
## placeholders (%d, %s, %.1f, %5.2f, %%), {key:ACTION}-style tokens,
## [KIND:words] caption tokens (by their KIND part), BBCode tags ([b], [/b],
## [color=...]) and line breaks ("\n" count) and "|" separators.
static func tokens(text: String) -> Array[String]:
	var out: Array[String] = []
	var re: RegEx = RegEx.create_from_string("%[-+ 0#]*[0-9]*(?:\\.[0-9]+)?[sdfcxXov%]|\\{[a-z_]+(?::[A-Za-z_0-9]+)?\\}|\\[/?[a-z_]+(?:=[^\\]]*)?\\]|\\[[a-z_]+:|\\|")
	for m: RegExMatch in re.search_all(text):
		out.append(m.get_string())
	for _n: int in text.count("\n"):
		out.append("\\n")
	out.sort()
	return out
