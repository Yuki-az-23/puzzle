extends "res://tests/test_base.gd"
## WebValue (src/systems/web_value.gd): a JavaScript boolean from
## JavaScriptBridge.eval() arrives on the web as the int 1 or 0. truthy()
## reads both forms; and no script under src/ may check an eval() answer
## with `is bool`, the check that was always false on the web.

const WebValue := preload("res://src/systems/web_value.gd")


func test_true_forms() -> void:
	assert_true(WebValue.truthy(true), "bool true")
	assert_true(WebValue.truthy(1), "int 1, as the web export returns true")
	assert_true(WebValue.truthy(-1), "any non-zero int")


func test_false_forms() -> void:
	assert_false(WebValue.truthy(false), "bool false")
	assert_false(WebValue.truthy(0), "int 0, as the web export returns false")
	assert_false(WebValue.truthy(null), "null: no page, or the code threw")
	assert_false(WebValue.truthy("true"), "a string is not a boolean answer")
	assert_false(WebValue.truthy(1.0), "a float is not a boolean answer")


func test_no_script_checks_an_eval_answer_with_is_bool() -> void:
	var offenders: PackedStringArray = []
	for path: String in _scripts("res://src"):
		var text: String = FileAccess.get_file_as_string(path)
		# Every variable that holds an eval() answer ...
		var assigned: RegEx = RegEx.create_from_string("var (\\w+)\\s*(?::\\s*\\w+)?\\s*=\\s*(?:JavaScriptBridge\\.eval|web_eval)\\(")
		for answer: RegExMatch in assigned.search_all(text):
			# ... must never be checked with `is bool`.
			var name: String = answer.get_string(1)
			var checked: RegEx = RegEx.create_from_string("\\b%s is bool\\b" % name)
			if checked.search(text) != null:
				offenders.append("%s: %s is bool" % [path, name])
	assert_eq(offenders, PackedStringArray(), "use WebValue.truthy() for eval() answers")


func _scripts(dir_path: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return out
	for sub: String in dir.get_directories():
		out.append_array(_scripts(dir_path.path_join(sub)))
	for file: String in dir.get_files():
		if file.ends_with(".gd"):
			out.append(dir_path.path_join(file))
	return out
