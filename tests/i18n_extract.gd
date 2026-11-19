extends SceneTree
## The translation catalog tool (spec 15.22).
##
##   $GODOT --headless --path . --script res://tests/i18n_extract.gd
##       prints how many texts the game translates, every call it cannot
##       resolve, and for each language how many are missing, stale (in the
##       catalog but no longer in the game) or broken (a token lost or added,
##       see I18nCatalog.tokens()). Exit code = unresolved + broken.
##   ... -- --write
##       also writes res://locale/_template.json: every key with the place it
##       was found ({"texts": {key: where}, "plurals": {key: singular}}).
##   ... -- --todo nl
##       writes res://locale/_todo_nl.json: the missing keys of that language
##       with their English text, ready to be translated and merged.
##   ... -- --prune
##       drops stale keys from every catalog (keeps "_" comment keys).

const I18n := preload("res://src/systems/i18n.gd")
const I18nCatalog := preload("res://tests/i18n_catalog.gd")


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var found: Dictionary = I18nCatalog.collect()
	var texts: Dictionary = found["texts"]
	var plurals: Dictionary = found["plurals"]
	var unresolved: Array = found["unresolved"]
	print("translatable texts: %d (plural entries: %d)" % [texts.size(), plurals.size()])
	for line: String in unresolved:
		print("  unresolved: ", line)
	var problems: int = unresolved.size()
	if "--write" in args:
		var file: FileAccess = FileAccess.open("res://locale/_template.json", FileAccess.WRITE)
		file.store_string(JSON.stringify({"texts": texts, "plurals": plurals}, "\t", true) + "\n")
		file.close()
		print("wrote res://locale/_template.json")
	var todo_at: int = args.find("--todo")
	var todo_code: String = args[todo_at + 1] if todo_at >= 0 and todo_at + 1 < args.size() else ""
	var prune: bool = "--prune" in args
	for code: StringName in I18n.LANGUAGES:
		if code == I18n.ENGLISH:
			continue
		I18n.clear_cache()
		var catalog: Dictionary = I18n.catalog(code)
		var missing: Array[String] = []
		var broken: Array[String] = []
		for key: String in texts:
			if not catalog.has(key):
				missing.append(key)
				continue
			var value: Variant = catalog[key]
			var forms: Array = value if value is Array else [value]
			for form: Variant in forms:
				if not form is String or I18nCatalog.tokens(form) != I18nCatalog.tokens(key):
					broken.append(key)
					break
		var stale: Array[String] = []
		for key: String in catalog:
			if not texts.has(key):
				stale.append(key)
		print("%s (%s): %d translated, %d missing, %d stale, %d broken" % [
			code, I18n.ENGLISH_NAMES[code], catalog.size() - stale.size(), missing.size(), stale.size(), broken.size()])
		for key: String in broken:
			print("  broken %s: %s" % [code, key.left(100)])
		problems += broken.size()
		if String(code) == todo_code:
			var todo: Dictionary = {}
			for key: String in missing:
				todo[key] = [plurals[key], key] if plurals.has(key) else key
			var out: FileAccess = FileAccess.open("res://locale/_todo_%s.json" % code, FileAccess.WRITE)
			out.store_string(JSON.stringify(todo, "\t", false) + "\n")
			out.close()
			print("wrote res://locale/_todo_%s.json (%d keys)" % [code, todo.size()])
		if prune and not stale.is_empty():
			var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(I18n.catalog_path(code)))
			if raw is Dictionary:
				for key: String in stale:
					(raw as Dictionary).erase(key)
				var w: FileAccess = FileAccess.open(I18n.catalog_path(code), FileAccess.WRITE)
				w.store_string(JSON.stringify(raw, "\t", false) + "\n")
				w.close()
				print("  pruned %d stale keys" % stale.size())
	quit(problems)
