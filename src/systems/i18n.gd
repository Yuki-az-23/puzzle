extends RefCounted
## Languages and translated text (spec 15.22).
##
## The game is written in English, and the English text IS the key: a
## catalog maps an English text to its translation, and a text that has no
## translation stays English. So code and tests keep English literals, and a
## language with gaps still shows every screen.
##
## Languages: LANGUAGES, in the order the pickers show them: Romansh
## (Rumantsch Grischun), Dutch, Polish, Ukrainian, English, Hebrew, Russian. The order
## decides nothing else: a new player still gets English, or the browser's
## language. Hebrew is written right to left (is_rtl()).
##
## Catalogs: res://locale/<code>.json, one object of English text ->
## translation ("_"-prefixed keys are comments, as in level files). English
## has no catalog. apply(code) loads the catalog into a Godot Translation,
## gives it to TranslationServer and sets the locale.
##
## TWO WAYS A TEXT GETS TRANSLATED, and both are allowed:
##   - the engine (auto translate, on for every control): a Label, Button,
##     tooltip or RichTextLabel text that equals a key is DRAWN translated
##     while its `text` keeps the English source (atr(text) is what is
##     drawn). A static text set once may rely on this;
##   - I18n.t() in code: every text the code composes, and most texts a
##     screen sets, are translated before they are assigned, so `text`
##     already holds the translation. Code that composes a text translates
##     the template FIRST, then fills it: I18n.t("Wave %d of %d") % [n,
##     total]. Never translate the filled text: "Wave 3 of 5" is no key.
## The engine still runs over an already translated text. That is harmless
## only while no translation is itself another key with a different
## translation; tests/unit/test_i18n.gd fails a catalog that breaks this.
##
## Two uses that share an English text but may need different words in
## another language get keys of their own, told apart by a note in brackets
## at the end ("%s, %s (list of reasons)"); t_noted() returns such a key's
## translation, or its English text without the note. A key made only of
## placeholders and punctuation ("%s %s") is not allowed: the catalog test
## fails one, because it would silently serve every use of that text.
##
## Direction: the root's layout direction follows the locale (Hebrew
## mirrors containers), see the project setting
## internationalization/rendering/root_node_layout_direction.
## Numbers: group_digits() groups thousands the active language's way.
## Lists: join_list() ("Kin, Tide and Echo", "X, Delete or Backspace"),
## the one place that joins a list, with "%s and %s" / "%s or %s" templates;
## list_joints() gives its joints for a list drawn piece by piece (key caps).
## t() works in pure code (no scene tree) and in the --script test runs; with
## English, or before apply(), it returns its argument unchanged.
##
## Draft status: every non-English catalog was drafted by machine and is
## marked "_status": "draft" until a native speaker has checked it.
##
## Keys that name a key, an operator or a token ({key:ACTION}, [KIND:words],
## "Kin", "Tide", ...) stay inside the translated text unchanged; the
## catalog test (tests/unit/test_i18n.gd) fails a translation that loses or
## adds a token, a format placeholder (%d, %s, %.1f, %%) or a BBCode tag.

const ENGLISH: StringName = &"en"
const LANGUAGES: Array[StringName] = [&"rm", &"nl", &"pl", &"uk", &"en", &"he", &"ru"]
## Each language's name in that language: what the picker's flags are called
## for screen readers and in tooltips, whatever language is active.
const NATIVE_NAMES: Dictionary[StringName, String] = {
	&"en": "English",
	&"nl": "Nederlands",
	&"he": "עברית",
	&"ru": "Русский",
	&"pl": "Polski",
	&"uk": "Українська",
	&"rm": "Rumantsch",
}
## The language's name in English (for logs, tests and the spec).
const ENGLISH_NAMES: Dictionary[StringName, String] = {
	&"en": "English",
	&"nl": "Dutch",
	&"he": "Hebrew",
	&"ru": "Russian",
	&"pl": "Polish",
	&"uk": "Ukrainian",
	&"rm": "Romansh",
}
const RTL_LANGUAGES: Array[StringName] = [&"he"]
## What separates groups of three digits in a large number (group_digits()):
## "1,240" in English and Hebrew, "1.240" in Dutch, "1 240" in Russian,
## Polish and Ukrainian (a no-break space, so a number never wraps), "1'240" in Romansh
## (Swiss usage). A fixed rule per language, not a catalog text.
const DIGIT_GROUP_SEPARATORS: Dictionary[StringName, String] = {
	&"en": ",", &"nl": ".", &"he": ",", &"ru": "\u00a0", &"pl": "\u00a0", &"uk": "\u00a0", &"rm": "'",
}
const CATALOG_DIR: String = "res://locale"

# The script itself, so its own calls read as I18n.t("...") to the catalog
# tool (tests/i18n_catalog.gd).
const I18n := preload("res://src/systems/i18n.gd")

static var _language: StringName = ENGLISH
static var _translation: Translation = null
## Loaded catalogs, by language (English text -> translation).
static var _catalogs: Dictionary = {}


## The active language.
static func language() -> StringName:
	return _language


static func is_language(code: Variant) -> bool:
	return (code is String or code is StringName) and StringName(code) in LANGUAGES


static func is_rtl(code: StringName = _language) -> bool:
	return code in RTL_LANGUAGES


static func native_name(code: StringName) -> String:
	return NATIVE_NAMES.get(code, String(code))


static func catalog_path(code: StringName) -> String:
	return "%s/%s.json" % [CATALOG_DIR, code]


## `text` in the active language, or `text` itself when it has no
## translation. Translate templates, not filled texts (see the header).
static func t(text: String) -> String:
	if _language == ENGLISH or text.is_empty():
		return text
	var catalog: Dictionary = catalog(_language)
	var found: Variant = catalog.get(text)
	return found if found is String and not (found as String).is_empty() else text


## `value` with its digits grouped in threes the active language's way
## ("1,240" in English, see DIGIT_GROUP_SEPARATORS). Every score, point
## count and threshold the player reads goes through it.
static func group_digits(value: int) -> String:
	var separator: String = DIGIT_GROUP_SEPARATORS.get(_language, ",")
	var digits: String = str(absi(value))
	var out: String = ""
	while digits.length() > 3:
		out = separator + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if value < 0 else "") + digits + out


## t() for a key with a note for translators in brackets at its end
## ("%s, %s (list of reasons)", see the header): its translation, or else
## the English text without the note ("%s, %s").
static func t_noted(key: String) -> String:
	var found: String = t(key)
	return found if found != key else without_note(key)


## `key` without its note for translators: the bracketed end of a noted key
## when that bracket holds no placeholder ("%s, %s (list of reasons)" ->
## "%s, %s"); any other text unchanged.
static func without_note(key: String) -> String:
	var cut: int = key.rfind(" (")
	if cut <= 0 or not key.ends_with(")") or key.substr(cut).contains("%"):
		return key
	return key.left(cut)


## `parts` as one list in the active language: "A", "A and B", "A, B and
## C" (last_word "and"), or with "or" ("X, Delete or Backspace"). "and" and
## "or" are whole templates, so a language can join them its own way; any
## other last_word is placed as given. Empty parts are left out. Every list
## the player reads or hears is joined here.
static func join_list(parts: PackedStringArray, last_word: String = "and") -> String:
	var kept: PackedStringArray = PackedStringArray()
	for text: String in parts:
		if not text.is_empty():
			kept.append(text)
	if kept.is_empty():
		return ""
	if kept.size() == 1:
		return kept[0]
	var head: String = ", ".join(kept.slice(0, kept.size() - 1))
	var last: String = kept[kept.size() - 1]
	match last_word:
		"and":
			return I18n.t("%s and %s") % [head, last]
		"or":
			return I18n.t("%s or %s") % [head, last]
	return "%s %s %s" % [head, last_word, last]


## What join_list() puts between the parts of a list of `count` parts
## (count - 1 texts: ", ", ..., " or "), for a list drawn piece by piece
## (Keycap draws key caps between them). Taken from join_list() itself, so
## both always agree.
static func list_joints(count: int, last_word: String = "and") -> PackedStringArray:
	var joints: PackedStringArray = PackedStringArray()
	if count < 2:
		return joints
	# Private-use characters stand in for the parts: no template holds them.
	var marks: PackedStringArray = PackedStringArray()
	for i: int in count:
		marks.append(char(0xE000 + i))
	var joined: String = join_list(marks, last_word)
	for i: int in range(1, count):
		var start: int = joined.find(marks[i - 1]) + 1
		var end: int = joined.find(marks[i])
		joints.append(joined.substr(start, end - start) if start > 0 and end >= start else ", ")
	return joints


## t() for a text that comes from a data file (a level's name, intro, hint,
## a tutorial caption). The same lookup; it is a separate name only so the
## catalog tool (tests/i18n_catalog.gd) does not try to resolve its argument:
## it reads those texts from the level files directly.
static func t_data(text: String) -> String:
	return t(text)


## A text with a count: `singular` for one, `plural` otherwise in English
## ("%d star" / "%d stars"); fill it afterwards:
##     I18n.tn("%d star", "%d stars", n) % n
## The catalog key is `plural`, and its value is an Array of the language's
## plural forms in the order of plural_index() (Russian, Polish and Ukrainian
## have three, Hebrew uses two here). A plain String value is used for every count.
static func tn(singular: String, plural: String, count: int) -> String:
	var english: String = singular if count == 1 else plural
	if _language == ENGLISH:
		return english
	var found: Variant = catalog(_language).get(plural)
	if found is Array and not (found as Array).is_empty():
		var forms: Array = found
		var form: Variant = forms[mini(plural_index(_language, count), forms.size() - 1)]
		return form if form is String and not (form as String).is_empty() else english
	if found is String and not (found as String).is_empty():
		return found
	return english


## Fills `text`, a form chosen by tn() whose singular form may leave the
## count out ("one more"): when the form has one slot more than `args`, the
## count is added as its last value ("%d of %d: %d more", "Send %d less.").
## "%%" is not a slot. Pure; used wherever a "one ..." singular meets a
## counted plural (GridCell, AttemptAnalysis, the result screen, the board).
static func fill_over(text: String, args: Array, count: int) -> String:
	var bare: String = text.replace("%%", "")
	var slots: int = bare.count("%d") + bare.count("%s")
	var values: Array = args.duplicate()
	if slots > args.size():
		values.append(count)
	return text % values


## Which plural form `count` takes in `code` (CLDR cardinal rules, integers):
##   en, nl, rm, he   0 = one (1), 1 = other
##   ru, uk           0 = one (1, 21, 31 ... not 11), 1 = few (2-4, 22-24 ...
##                    not 12-14), 2 = many (everything else)
##   pl               0 = one (1 only), 1 = few (2-4, 22-24 ... not 12-14),
##                    2 = many (everything else)
static func plural_index(code: StringName, count: int) -> int:
	var n: int = absi(count)
	var tens: int = n % 100
	var ones: int = n % 10
	match code:
		&"ru", &"uk":
			if ones == 1 and tens != 11:
				return 0
			if ones >= 2 and ones <= 4 and (tens < 12 or tens > 14):
				return 1
			return 2
		&"pl":
			if n == 1:
				return 0
			if ones >= 2 and ones <= 4 and (tens < 12 or tens > 14):
				return 1
			return 2
	return 0 if n == 1 else 1


## How many plural forms a catalog of `code` gives (see plural_index()).
static func plural_count(code: StringName) -> int:
	return 3 if code in [&"ru", &"pl", &"uk"] else 2


## Makes `code` the active language: loads its catalog, hands it to
## TranslationServer and sets the locale. On the web it also sets the page's
## language (document_language_js()), so screen readers read the mirrored
## ARIA elements (godot-aria) and the live regions, which inherit it, with
## the right voice. Returns false (and changes nothing) for a code that is
## not in LANGUAGES.
static func apply(code: StringName) -> bool:
	if not is_language(code):
		push_warning("I18n: unknown language '%s'" % code)
		return false
	if _translation != null:
		TranslationServer.remove_translation(_translation)
		_translation = null
	_language = code
	if code != ENGLISH:
		var translation: Translation = Translation.new()
		translation.locale = String(code)
		var entries: Dictionary = catalog(code)
		for source: String in entries:
			# Plural entries (Arrays) are for tn() only; the engine's auto
			# translation gets the plain texts.
			if entries[source] is String:
				translation.add_message(source, entries[source])
		TranslationServer.add_translation(translation)
		_translation = translation
	TranslationServer.set_locale(String(code))
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		JavaScriptBridge.eval(document_language_js(code), true)
	return true


## The JavaScript that makes `code` the page's language: <html lang="..">,
## which the godot-aria shell writes as "en".
static func document_language_js(code: StringName) -> String:
	return "document.documentElement.lang = %s;" % JSON.stringify(String(code))


## The catalog of `code` (English has none: {}). Read once and cached; a
## missing or broken file logs a warning and counts as empty, so the game
## stays in English rather than failing.
static func catalog(code: StringName) -> Dictionary:
	if code == ENGLISH:
		return {}
	if _catalogs.has(code):
		return _catalogs[code]
	var entries: Dictionary = {}
	var path: String = catalog_path(code)
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			for key: Variant in parsed:
				var value: Variant = parsed[key]
				if key is String and not (key as String).begins_with("_") and (value is String or value is Array):
					entries[key] = value
		else:
			push_warning("I18n: %s is not a JSON object; that language stays English" % path)
	else:
		push_warning("I18n: no catalog at %s; that language stays English" % path)
	_catalogs[code] = entries
	return entries


## Forgets the cached catalogs (tests that write a catalog, the debug console).
static func clear_cache() -> void:
	_catalogs.clear()


## Uses `entries` as the catalog of `code` instead of its file (tests); the
## next apply(code) loads it. clear_cache() forgets it.
static func override_catalog(code: StringName, entries: Dictionary) -> void:
	_catalogs[code] = entries


## The game's language for an OS / browser locale such as "nl_BE", "he-IL"
## or "iw" (the old code for Hebrew). Used on the first launch only, before
## the player has picked a language; English when nothing fits.
static func language_for_locale(locale: String) -> StringName:
	var code: String = locale.strip_edges().to_lower().replace("-", "_").get_slice("_", 0)
	if code == "iw":
		code = "he"
	if is_language(code):
		return StringName(code)
	# TODO(author): locales that are not one of our seven languages. Today
	# they all fall back to English. Decide whether some of them should map
	# to a neighbour instead: for example Flemish is already "nl" and
	# Ukrainian ("uk", "uk_UA") is its own language now, but what about "be"
	# (Belarusian), "de" in Switzerland ("de_CH"), or "yi" (Yiddish, Hebrew
	# script)? Return a code from LANGUAGES here, or leave the fallback.
	return ENGLISH
