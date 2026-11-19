extends "res://tests/test_base.gd"
## Languages (spec 15.22): I18n's rules, the flags, and the catalogs in
## res://locale against the texts the game translates (tests/i18n_catalog.gd).

const I18n := preload("res://src/systems/i18n.gd")
const I18nCatalog := preload("res://tests/i18n_catalog.gd")
const LanguageFlags := preload("res://src/ui/language_flags.gd")


func after_each() -> void:
	super()
	I18n.clear_cache()
	I18n.apply(I18n.ENGLISH)


func test_six_languages_in_picker_order() -> void:
	assert_eq(I18n.LANGUAGES, [&"en", &"nl", &"he", &"ru", &"pl", &"rm"] as Array[StringName])
	for code: StringName in I18n.LANGUAGES:
		assert_true(I18n.NATIVE_NAMES.has(code), "native name of %s" % code)
		assert_true(I18n.ENGLISH_NAMES.has(code), "English name of %s" % code)
		assert_false(LanguageFlags.colors(code).is_empty(), "a flag for %s" % code)
	assert_eq(I18n.native_name(&"he"), "עברית")
	assert_eq(I18n.native_name(&"rm"), "Rumantsch")


func test_only_hebrew_is_right_to_left() -> void:
	for code: StringName in I18n.LANGUAGES:
		assert_eq(I18n.is_rtl(code), code == &"he", "rtl of %s" % code)


func test_english_returns_the_text_itself() -> void:
	I18n.apply(I18n.ENGLISH)
	assert_eq(I18n.t("Pulse"), "Pulse")
	assert_eq(I18n.tn("%d star", "%d stars", 1), "%d star")
	assert_eq(I18n.tn("%d star", "%d stars", 2), "%d stars")


func test_translation_and_fallback() -> void:
	I18n.override_catalog(&"nl", {"Pulse": "Puls", "%d star": "unused", "%d stars": ["%d ster", "%d sterren"]})
	assert_true(I18n.apply(&"nl"))
	assert_eq(I18n.language(), &"nl")
	assert_eq(I18n.t("Pulse"), "Puls")
	assert_eq(I18n.t("Not in the catalog"), "Not in the catalog", "falls back to English")
	assert_eq(I18n.tn("%d star", "%d stars", 1) % 1, "1 ster")
	assert_eq(I18n.tn("%d star", "%d stars", 7) % 7, "7 sterren")
	# The engine's own translation (what a Label shows) uses the same table.
	assert_eq(TranslationServer.translate("Pulse"), "Puls")
	assert_eq(TranslationServer.get_locale().left(2), "nl")
	I18n.apply(I18n.ENGLISH)
	assert_eq(TranslationServer.translate("Pulse"), "Pulse", "English again after switching back")


func test_unknown_language_is_refused() -> void:
	assert_false(I18n.apply(&"de"))
	assert_eq(I18n.language(), I18n.ENGLISH)


func test_russian_and_polish_plural_forms() -> void:
	var ru: Dictionary = {1: 0, 2: 1, 4: 1, 5: 2, 11: 2, 12: 2, 14: 2, 21: 0, 22: 1, 25: 2, 0: 2, 101: 0, 111: 2}
	for n: int in ru:
		assert_eq(I18n.plural_index(&"ru", n), ru[n], "ru %d" % n)
	var pl: Dictionary = {1: 0, 2: 1, 4: 1, 5: 2, 12: 2, 21: 2, 22: 1, 0: 2}
	for n: int in pl:
		assert_eq(I18n.plural_index(&"pl", n), pl[n], "pl %d" % n)
	for code: StringName in [&"en", &"nl", &"he", &"rm"]:
		assert_eq(I18n.plural_index(code, 1), 0)
		assert_eq(I18n.plural_index(code, 0), 1)
		assert_eq(I18n.plural_index(code, 3), 1)
	assert_eq(I18n.plural_count(&"ru"), 3)
	assert_eq(I18n.plural_count(&"nl"), 2)


func test_locale_codes() -> void:
	assert_eq(I18n.language_for_locale("nl_BE"), &"nl")
	assert_eq(I18n.language_for_locale("he-IL"), &"he")
	assert_eq(I18n.language_for_locale("iw"), &"he", "the old code for Hebrew")
	assert_eq(I18n.language_for_locale("ru_RU"), &"ru")
	assert_eq(I18n.language_for_locale("pl"), &"pl")
	assert_eq(I18n.language_for_locale("rm_CH"), &"rm")
	assert_eq(I18n.language_for_locale("en_GB"), &"en")
	assert_eq(I18n.language_for_locale(""), &"en")
	assert_eq(I18n.language_for_locale("ja_JP"), &"en")


func test_tokens_are_found() -> void:
	assert_eq(I18nCatalog.tokens("Wave %d of %d"), ["%d", "%d"] as Array[String])
	assert_eq(I18nCatalog.tokens("Press {key:rotate_operator} now"), ["{key:rotate_operator}"] as Array[String])
	assert_eq(I18nCatalog.tokens("a [adder:Kin] holds 9 | then"), ["[adder:", "|"] as Array[String])
	assert_eq(I18nCatalog.tokens("[b]%.1f s[/b]"), ["%.1f", "[/b]", "[b]"] as Array[String])


func test_every_translate_call_is_resolved() -> void:
	var found: Dictionary = I18nCatalog.collect()
	assert_eq(found["unresolved"], [], "each I18n.t() argument is a literal or a const the catalog tool can read")
	assert_true((found["texts"] as Dictionary).size() > 100, "the game has texts to translate")


func test_catalogs_are_complete_and_keep_their_tokens() -> void:
	var found: Dictionary = I18nCatalog.collect()
	var texts: Dictionary = found["texts"]
	var plurals: Dictionary = found["plurals"]
	for code: StringName in I18n.LANGUAGES:
		if code == I18n.ENGLISH:
			continue
		var path: String = I18n.catalog_path(code)
		assert_true(FileAccess.file_exists(path), "%s exists" % path)
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert_true(raw is Dictionary, "%s is a JSON object" % path)
		if not raw is Dictionary:
			continue
		var catalog: Dictionary = I18n.catalog(code)
		var missing: Array[String] = []
		var broken: Array[String] = []
		var stale: Array[String] = []
		for key: String in texts:
			if not catalog.has(key):
				missing.append(key)
				continue
			var value: Variant = catalog[key]
			if plurals.has(key):
				if not value is Array or (value as Array).size() != I18n.plural_count(code):
					broken.append("%s (needs %d plural forms)" % [key, I18n.plural_count(code)])
					continue
			var forms: Array = value if value is Array else [value]
			for form: Variant in forms:
				if not form is String or (form as String).strip_edges().is_empty() or I18nCatalog.tokens(form) != I18nCatalog.tokens(key):
					broken.append(key)
					break
		for key: String in catalog:
			if not texts.has(key):
				stale.append(key)
		assert_eq(missing.size(), 0, "%s: missing %s" % [code, ", ".join(PackedStringArray(missing.slice(0, 5)))])
		assert_eq(broken.size(), 0, "%s: broken %s" % [code, ", ".join(PackedStringArray(broken.slice(0, 5)))])
		assert_eq(stale.size(), 0, "%s: stale %s" % [code, ", ".join(PackedStringArray(stale.slice(0, 5)))])
