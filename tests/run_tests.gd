extends SceneTree
## Headless unit-test runner.
##
## Usage (from the project folder):
##   godot --headless --path . --script res://tests/run_tests.gd
##   godot --headless --path . --script res://tests/run_tests.gd -- combos
##   godot --headless --path . --script res://tests/run_tests.gd -- test_operators::test_adder
##
## Discovers tests/unit/test_*.gd. Each file is a RefCounted script extending
## res://tests/test_base.gd; every method starting with "test_" runs on a
## fresh instance. Prints PASS / FAIL per test and a summary.
## Exit code = number of failed tests (capped at 100).
##
## Optional filter arguments (after "--"): a test runs when "file::method"
## contains ANY of the given texts.
##
## A test also fails when it makes no assertion, or when the engine logs an
## error while it runs (a script error would otherwise abort the test
## silently and let it pass).

const UNIT_DIR: String = "res://tests/unit"
const MAX_EXIT_CODE: int = 100


## Counts engine errors (not warnings) logged while a test runs.
class ErrorCatcher:
	extends Logger
	var count: int = 0
	var messages: PackedStringArray = PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		count += 1
		var text: String = rationale if not rationale.is_empty() else code
		messages.append("%s (%s:%d in %s)" % [text, file, line, function])

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func reset() -> void:
		count = 0
		messages.clear()


func _initialize() -> void:
	var filters: PackedStringArray = OS.get_cmdline_user_args()
	var files: PackedStringArray = _discover()
	var catcher: ErrorCatcher = ErrorCatcher.new()
	OS.add_logger(catcher)

	var passed: int = 0
	var failed: int = 0
	var failed_names: PackedStringArray = PackedStringArray()
	var started: int = Time.get_ticks_msec()

	print("")
	print("=== Operator Matrix unit tests ===")
	for file: String in files:
		var path: String = "%s/%s" % [UNIT_DIR, file]
		var suite: String = file.get_basename()
		catcher.reset()
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			failed += 1
			failed_names.append(suite)
			print("FAIL %s: script failed to load" % suite)
			continue

		var methods: PackedStringArray = _test_methods(script)
		var printed_header: bool = false
		for method: String in methods:
			var full_name: String = "%s::%s" % [suite, method]
			if not _matches(full_name, filters):
				continue
			if not printed_header:
				print("")
				print("%s" % suite)
				printed_header = true

			catcher.reset()
			var instance: RefCounted = script.new()
			instance.set("tree", self)
			instance.call("before_each")
			instance.call(method)
			instance.call("after_each")

			var problems: PackedStringArray = instance.call("get_failures")
			var assert_count: int = instance.call("get_assert_count")
			var allowed_errors: int = instance.get("expected_errors")
			if catcher.count > allowed_errors:
				for message: String in catcher.messages:
					problems.append("engine error: %s" % message)
			elif catcher.count < allowed_errors:
				problems.append("expected %d engine error(s) but saw %d" % [allowed_errors, catcher.count])
			if assert_count == 0 and problems.is_empty():
				problems.append("test made no assertions")

			if problems.is_empty():
				passed += 1
				print("  PASS %s" % method)
			else:
				failed += 1
				failed_names.append(full_name)
				print("  FAIL %s" % method)
				for problem: String in problems:
					print("       - %s" % problem)

	OS.remove_logger(catcher)

	var elapsed: float = float(Time.get_ticks_msec() - started) / 1000.0
	print("")
	print("=== %d passed, %d failed, %d total (%.2fs) ===" % [passed, failed, passed + failed, elapsed])
	if failed > 0:
		print("Failed:")
		for failed_name: String in failed_names:
			print("  %s" % failed_name)
	if passed + failed == 0:
		print("No tests matched.")
	quit(mini(failed, MAX_EXIT_CODE))


func _discover() -> PackedStringArray:
	var files: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open(UNIT_DIR)
	if dir == null:
		print("Cannot open %s" % UNIT_DIR)
		return files
	for file: String in dir.get_files():
		if file.begins_with("test_") and file.ends_with(".gd"):
			files.append(file)
	files.sort()
	return files


func _test_methods(script: GDScript) -> PackedStringArray:
	var methods: PackedStringArray = PackedStringArray()
	for info: Dictionary in script.get_script_method_list():
		var method_name: String = info["name"]
		if method_name.begins_with("test_") and not methods.has(method_name):
			methods.append(method_name)
	return methods


func _matches(full_name: String, filters: PackedStringArray) -> bool:
	if filters.is_empty():
		return true
	for filter: String in filters:
		if full_name.contains(filter):
			return true
	return false
