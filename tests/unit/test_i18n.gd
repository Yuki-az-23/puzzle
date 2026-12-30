extends "res://tests/test_base.gd"
## Languages (spec 15.22): I18n's rules, the flags, and the catalogs in
## res://locale against the texts the game translates (tests/i18n_catalog.gd).

const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")
const I18nCatalog := preload("res://tests/i18n_catalog.gd")
const LanguageFlags := preload("res://src/ui/language_flags.gd")


func after_each() -> void:
	super()
	I18n.clear_cache()
	I18n.apply(I18n.ENGLISH)


func test_seven_languages_in_picker_order() -> void:
	assert_eq(I18n.LANGUAGES, [&"rm", &"nl", &"pl", &"uk", &"en", &"he", &"ru"] as Array[StringName])
	for code: StringName in I18n.LANGUAGES:
		assert_true(I18n.NATIVE_NAMES.has(code), "native name of %s" % code)
		assert_true(I18n.ENGLISH_NAMES.has(code), "English name of %s" % code)
		assert_false(LanguageFlags.colors(code).is_empty(), "a flag for %s" % code)
	assert_eq(I18n.native_name(&"he"), "עברית")
	assert_eq(I18n.native_name(&"rm"), "Rumantsch")
	assert_eq(I18n.native_name(&"uk"), "Українська")
	assert_eq(LanguageFlags.colors(&"uk"), [LanguageFlags.UA_BLUE, LanguageFlags.UA_YELLOW] as Array[Color], "blue over yellow")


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


## fill_over() (final review: one shared copy): the count joins the values
## only when the chosen form has one slot more than them; "%%" is no slot.
func test_fill_over_adds_the_count_only_where_the_form_has_its_slot() -> void:
	assert_eq(I18n.fill_over("%d of %d: one too many.", [5, 4], 1), "5 of 4: one too many.")
	assert_eq(I18n.fill_over("%d of %d: %d too many.", [5, 3], 2), "5 of 3: 2 too many.")
	assert_eq(I18n.fill_over("Send %d less.", [], 2), "Send 2 less.")
	assert_eq(I18n.fill_over("%s: %d of %d after the pulse: %d too many.", ["O1", 5, 3], 2), "O1: 5 of 3 after the pulse: 2 too many.")
	assert_eq(I18n.fill_over("%d%% of %d: one short.", [50, 4], 1), "50% of 4: one short.")
	assert_eq(I18n.fill_over("%d%% of %d: %d short.", [50, 4], 3), "50% of 4: 3 short.")


func test_unknown_language_is_refused() -> void:
	assert_false(I18n.apply(&"de"))
	assert_eq(I18n.language(), I18n.ENGLISH)


func test_russian_polish_and_ukrainian_plural_forms() -> void:
	var ru: Dictionary = {1: 0, 2: 1, 4: 1, 5: 2, 11: 2, 12: 2, 14: 2, 21: 0, 22: 1, 25: 2, 0: 2, 101: 0, 111: 2}
	for n: int in ru:
		assert_eq(I18n.plural_index(&"ru", n), ru[n], "ru %d" % n)
	var pl: Dictionary = {1: 0, 2: 1, 4: 1, 5: 2, 12: 2, 21: 2, 22: 1, 0: 2}
	for n: int in pl:
		assert_eq(I18n.plural_index(&"pl", n), pl[n], "pl %d" % n)
	# Ukrainian follows the Russian rule: 1 зірка, 2 зірки, 5 зірок, 21 зірка.
	for n: int in ru:
		assert_eq(I18n.plural_index(&"uk", n), ru[n], "uk %d" % n)
	for code: StringName in [&"en", &"nl", &"he", &"rm"]:
		assert_eq(I18n.plural_index(code, 1), 0)
		assert_eq(I18n.plural_index(code, 0), 1)
		assert_eq(I18n.plural_index(code, 3), 1)
	assert_eq(I18n.plural_count(&"ru"), 3)
	assert_eq(I18n.plural_count(&"uk"), 3)
	assert_eq(I18n.plural_count(&"nl"), 2)


func test_locale_codes() -> void:
	assert_eq(I18n.language_for_locale("nl_BE"), &"nl")
	assert_eq(I18n.language_for_locale("he-IL"), &"he")
	assert_eq(I18n.language_for_locale("iw"), &"he", "the old code for Hebrew")
	assert_eq(I18n.language_for_locale("ru_RU"), &"ru")
	assert_eq(I18n.language_for_locale("pl"), &"pl")
	assert_eq(I18n.language_for_locale("uk"), &"uk")
	assert_eq(I18n.language_for_locale("uk-UA"), &"uk")
	assert_eq(I18n.language_for_locale("uk_UA"), &"uk")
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
		# The engine translates a control's text once more after code put a
		# translation there (I18n header): harmless only while no translation
		# is itself another key with a different translation.
		var twice: Array[String] = []
		for key: String in catalog:
			var value: Variant = catalog[key]
			if value is String and value != key and catalog.has(value):
				var again: Variant = catalog[value]
				if again is String and again != value:
					twice.append("%s -> %s -> %s" % [key, value, again])
		assert_eq(twice.size(), 0, "%s: translated twice %s" % [code, ", ".join(PackedStringArray(twice.slice(0, 5)))])


## A key with no words ("%s %s", "%s, %s") would serve every use of that
## text with one translation; two uses get noted keys (I18n.t_noted()).
func test_no_key_is_only_placeholders_and_punctuation() -> void:
	var texts: Dictionary = (I18nCatalog.collect()["texts"] as Dictionary)
	var bare: Array[String] = []
	var letters: RegEx = RegEx.create_from_string("\\p{L}")
	for key: String in texts:
		var rest: String = key
		for token: String in I18nCatalog.tokens(key):
			rest = rest.replace(token, "")
		if letters.search(rest) == null:
			bare.append("%s (%s)" % [key, texts[key]])
	assert_eq(bare, [] as Array[String], "keys made only of placeholders and punctuation")


func test_noted_keys_fall_back_to_their_english_text() -> void:
	assert_eq(I18n.t_noted("%s, %s (list of reasons)"), "%s, %s")
	assert_eq(I18n.t_noted("No note"), "No note")
	I18n.override_catalog(&"nl", {"%s, %s (list of reasons)": "%s; %s"})
	I18n.apply(&"nl")
	assert_eq(I18n.t_noted("%s, %s (list of reasons)"), "%s; %s")
	assert_eq(I18n.t_noted("%s, %s (operator name, sign word)"), "%s, %s", "a separate key: untouched")


func test_join_list() -> void:
	assert_eq(I18n.join_list(PackedStringArray()), "")
	assert_eq(I18n.join_list(PackedStringArray(["Red"])), "Red")
	assert_eq(I18n.join_list(PackedStringArray(["Red", "Blue"])), "Red and Blue")
	assert_eq(I18n.join_list(PackedStringArray(["Red", "", "Blue", "Green"])), "Red, Blue and Green")
	assert_eq(I18n.join_list(PackedStringArray(["X", "Delete", "Backspace"]), "or"), "X, Delete or Backspace")
	assert_eq(I18n.list_joints(1, "or"), PackedStringArray())
	assert_eq(I18n.list_joints(3, "or"), PackedStringArray([", ", " or "]), "the joints of the same list, for key caps")
	I18n.override_catalog(&"he", {"%s and %s": "%s וגם %s"})
	I18n.apply(&"he")
	assert_eq(I18n.join_list(PackedStringArray(["a", "b", "c"])), "a, b וגם c", "one joint word, not one per pair")
	assert_eq(I18n.list_joints(3), PackedStringArray([", ", " וגם "]), "the joints follow the translated template")


## Each particle type is one whole key, so a language picks its own order:
## the name stays, the shape word is translated.
func test_particle_phrase_is_one_key_per_type() -> void:
	const GameTypes := preload("res://src/systems/game_types.gd")
	assert_eq(GameTypes.particle_phrase(0), "Amplitude circle")
	assert_eq(GameTypes.particle_phrase(3), "Decay diamond")
	assert_eq(GameTypes.particle_phrase(-1), "? circle")
	I18n.apply(&"he")
	assert_eq(GameTypes.particle_phrase(0), "עיגול Amplitude", "Hebrew puts the noun first")
	I18n.apply(&"rm")
	assert_eq(GameTypes.particle_phrase(0), "Circul Amplitude", "Romansh puts the noun first")


func test_document_language_script() -> void:
	assert_eq(I18n.document_language_js(&"he"), "document.documentElement.lang = \"he\";")
	const SrAnnouncer := preload("res://src/ui/sr_announcer.gd")
	I18n.apply(&"nl")
	var js: String = SrAnnouncer.live_region_js("Hallo")
	assert_true(js.ends_with("(\"Hallo\", \"nl\");"), "the live region gets the language: %s" % js.right(40))
	assert_true(js.contains("region.lang = lang"))


## The particle names and letters are proper names: the same in every language.
func test_particle_names_and_letters_are_the_same_in_every_language() -> void:
	const GameTypes := preload("res://src/systems/game_types.gd")
	for code: StringName in I18n.LANGUAGES:
		assert_true(I18n.apply(code), "apply %s" % code)
		for type: int in GameTypes.PARTICLE_TYPE_COUNT:
			assert_eq(GameTypes.particle_type_letter(type), Names.PARTICLE_LETTERS[type], "%s: letter of %s" % [code, Names.PARTICLES[type]])
			assert_eq(GameTypes.particle_type_name(type), Names.PARTICLES[type], "%s: name of type %d" % [code, type])
	I18n.apply(I18n.ENGLISH)


## A proper name (Amplitude, Emitter, ...) stays as it is in every catalog
## value whose key holds it.
func test_story_names_survive_translation() -> void:
	var proper: Array[String] = []
	proper.append_array(Names.PARTICLES)
	proper.append_array([Names.EMITTER, Names.EMITTERS, Names.OBSERVER, Names.OBSERVERS, Names.BARRIER, Names.BARRIERS])
	for code: StringName in I18n.LANGUAGES:
		if code == I18n.ENGLISH:
			continue
		var file: FileAccess = FileAccess.open("res://locale/%s.json" % code, FileAccess.READ)
		assert_true(file != null, "catalog %s opens" % code)
		if file == null:
			continue
		var catalog: Dictionary = JSON.parse_string(file.get_as_text())
		for key: String in catalog:
			if key.begins_with("_"):
				continue
			for word: String in proper:
				if not _has_word(key, word):
					continue
				var value: Variant = catalog[key]
				var forms: Array = value if value is Array else [value]
				for form: Variant in forms:
					assert_true(_has_word(str(form), word), "%s: '%s' lost the name %s in '%s'" % [code, key, word, str(form)])


func _has_word(text: String, word: String) -> bool:
	var rx: RegEx = RegEx.new()
	rx.compile("(?<![A-Za-z])%s(?![A-Za-z])" % word)
	return rx.search(text) != null


## The play data texts say in every language what the English says (audit of
## 0.43.3): a status line that sends the player to a button quotes the words
## on it, and "Results only" names the durations and the moment a level ended
## as two things, and never a sign-up.
func test_the_play_data_texts_say_what_the_english_says() -> void:
	var button: String = "Delete my play data"
	var results_only: String = "tries, hints, rewinds, times, when you finished, the game version"
	var says: Dictionary[StringName, String] = {
		&"ru": "длительность и время окончания,", &"uk": "тривалість і час завершення,", &"pl": "czasy, datę i godzinę ukończenia,",
	}
	var never: Dictionary[StringName, String] = {
		&"ru": "никогда не связанным с регистрацией", &"uk": "ніколи не пов'язаним з реєстрацією",
	}
	for code: StringName in I18n.LANGUAGES:
		if code == I18n.ENGLISH:
			continue
		var catalog: Dictionary = I18n.catalog(code)
		var found: int = 0
		for key: String in catalog:
			if key.contains("; %s removes it." % button):
				assert_true(str(catalog[key]).contains(str(catalog[button])), "%s: the line quotes the button's own words: %s" % [code, catalog[key]])
				assert_false(str(catalog[key]).contains("Stizzar mias datas da gieu"), "%s: and no word more: %s" % [code, catalog[key]])
			if not key.contains(results_only):
				continue
			found += 1
			if says.has(code):
				assert_true(str(catalog[key]).contains(says[code]), "%s: durations and the moment of the end: %s" % [code, str(catalog[key]).left(420)])
			if never.has(code) and key.contains("never linked to a sign-up"):
				assert_true(str(catalog[key]).contains(never[code]), "%s: never linked to a sign-up" % code)
		assert_eq(found, 2, "%s: the card's description and the Settings help" % code)
