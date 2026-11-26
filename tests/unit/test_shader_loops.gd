extends "res://tests/test_base.gd"
## The game's per-pixel loops (game look spec section 7, "Light budget",
## amended 2026-11-24; CLAUDE.md, Dark Stage Phase 1). Every shader under
## src/ may loop only where LOOPS below says, with a fixed integer bound no
## larger than the one listed. The owner approved the aura shaders' own loops
## and the stage's 8 pill slots (port design section 6); the loops in PENDING
## ship but wait for the owner's confirmation, and the spec's Light budget,
## its section 4 amendment and CLAUDE.md must all say so, so no reader takes
## them for part of the approved rule.

const SPEC := "res://docs/superpowers/specs/2026-11-20-game-look-design.md"
const CLAUDE_MD := "res://CLAUDE.md"

## File -> the bounds of its loops, in source order.
const LOOPS := {
	"res://src/ui/look/aura_kin.gdshaderinc": [2],
	"res://src/ui/look/aura_tide.gdshaderinc": [2],
	"res://src/ui/look/aura_echo.gdshaderinc": [3, 2],
	"res://src/ui/look/aura_quad.gdshaderinc": [2],
	"res://src/ui/look/stage_main.gdshaderinc": [2, 8],
	"res://src/ui/look/wave.gdshader": [8],
}

## Loops not in the owner's approved wording: file -> the words that name
## them in CLAUDE.md's loop sentence.
const PENDING := {
	"res://src/ui/look/wave.gdshader": "wave shader's 8 front slots",
	"res://src/ui/look/aura_quad.gdshaderinc": "2-step calm loop",
	"res://src/ui/look/stage_main.gdshaderinc": "2-step calm loop",
}

const OWNER := "owner's confirmation"


func test_every_shader_loop_is_listed_with_its_bound() -> void:
	var seen: Dictionary = {}
	for path: String in _shader_files("res://src"):
		var bounds: Array = _loop_bounds(_code(path))
		if bounds.is_empty():
			continue
		seen[path] = bounds
		assert_true(LOOPS.has(path), "%s has a per-pixel loop the Light budget does not list" % path)
	for path: String in LOOPS:
		assert_true(seen.has(path), "%s is listed but has no loop any more" % path)
		if seen.has(path):
			assert_eq(seen[path], LOOPS[path], "%s loop bounds" % path)


func test_loops_have_a_literal_bound() -> void:
	var loose: PackedStringArray = []
	var re := RegEx.create_from_string("\\b(for|while)\\s*\\(")
	var fixed := RegEx.create_from_string("for\\s*\\(\\s*int\\s+\\w+\\s*=\\s*0\\s*;\\s*\\w+\\s*<\\s*\\d+\\s*;")
	for path: String in _shader_files("res://src"):
		var code: String = _code(path)
		for m: RegExMatch in re.search_all(code):
			if fixed.search(code, m.get_start()) == null or fixed.search(code, m.get_start()).get_start() != m.get_start():
				loose.append("%s at %d" % [path, m.get_start()])
	assert_eq(loose, PackedStringArray(), "loops without a fixed literal bound")


func test_spec_light_budget_names_each_loop_and_flags_the_pending_ones() -> void:
	var spec: String = _text(SPEC)
	var start: int = spec.find("**Light budget**")
	var end: int = spec.find("**Board colours**", start)
	assert_true(start >= 0 and end > start, "Light budget section found")
	var section: String = spec.substr(start, end - start)
	for path: String in LOOPS:
		assert_true(section.contains(path.get_file()), "Light budget names %s" % path.get_file())
	var bullets: PackedStringArray = section.split("\n- ")
	for path: String in PENDING:
		var flagged: bool = false
		for bullet: String in bullets:
			if bullet.contains(path.get_file()) and bullet.contains("owner's") and bullet.contains("confirmation"):
				flagged = true
		assert_true(flagged, "the Light budget bullet that names %s says it waits for the owner" % path.get_file())


func test_spec_section_4_amendment_names_the_pending_loops() -> void:
	var spec: String = _text(SPEC)
	var start: int = spec.find("**Amended 2026-11-24** (port design section 6")
	var end: int = spec.find("The rest of this rule holds.", start)
	assert_true(start >= 0 and end > start, "section 4 amendment found")
	var amendment: String = spec.substr(start, end - start).replace("\n  ", " ")
	assert_true(amendment.contains("wave shader"), "names the wave loop")
	assert_true(amendment.contains("calm"), "names the calm loop")
	assert_true(amendment.contains(OWNER), "says they wait for the owner")


func test_claude_md_flags_the_pending_loops() -> void:
	var line: String = ""
	for l: String in _text(CLAUDE_MD).split("\n"):
		if l.contains("no per-pixel loop except"):
			line = l
	assert_ne(line, "", "CLAUDE.md states the loop rule")
	var cut: int = line.find("waiting for the owner's confirmation")
	assert_true(cut >= 0, "CLAUDE.md says some loops wait for the owner")
	var approved: String = line.substr(0, cut)
	var pending: String = line.substr(cut, line.find("A new loop", cut) - cut)
	for path: String in PENDING:
		var words: String = PENDING[path]
		assert_true(pending.contains(words), "CLAUDE.md lists \"%s\" as waiting" % words)
		assert_false(approved.substr(approved.find("no per-pixel loop except")).contains(words),
				"CLAUDE.md does not list \"%s\" as approved" % words)
	assert_false(line.contains("8 pill slots and the wave"), "the stage's loop is not called Full only")


static func _shader_files(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for sub: String in DirAccess.get_directories_at(dir):
		out.append_array(_shader_files(dir.path_join(sub)))
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".gdshader") or file.ends_with(".gdshaderinc"):
			out.append(dir.path_join(file))
	return out


static func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path)


## The source without // and /* */ comments.
static func _code(path: String) -> String:
	var code: String = _text(path)
	code = RegEx.create_from_string("(?s)/\\*.*?\\*/").sub(code, "", true)
	return RegEx.create_from_string("//[^\\n]*").sub(code, "", true)


static func _loop_bounds(code: String) -> Array:
	var out: Array = []
	var re := RegEx.create_from_string("\\b(?:for|while)\\s*\\((?:[^;]*;\\s*\\w+\\s*<\\s*(\\d+))?")
	for m: RegExMatch in re.search_all(code):
		out.append(int(m.get_string(1)) if m.get_string(1) != "" else -1)
	return out
