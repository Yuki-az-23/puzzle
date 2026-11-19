extends RefCounted
## Languages and translated text (spec 15.22).
##
## The game is written in English, and the English text IS the key: a
## catalog maps an English text to its translation, and a text that has no
## translation stays English. So code and tests keep English literals, and a
## language with gaps still shows every screen.
##
## Languages: LANGUAGES, in the order the picker shows them: English, Dutch,
## Hebrew, Russian, Polish, Romansh (Rumantsch Grischun). Hebrew is written
## right to left (is_rtl()).
##
## Catalogs: res://locale/<code>.json, one object of English text ->
## translation ("_"-prefixed keys are comments, as in level files). English
## has no catalog. apply(code) loads the catalog into a Godot Translation,
## gives it to TranslationServer and sets the locale, so:
##   - every Label, Button, tooltip and RichTextLabel text that equals a key
##     is shown translated by the engine itself (auto translate); its `text`
##     property keeps the English source, which is what tests compare;
##   - code that composes a text translates the template FIRST, then fills
##     it: I18n.t("Wave %d of %d") % [n, total]. Never translate the filled
##     text: "Wave 3 of 5" is no key;
##   - the root's layout direction follows the locale (Hebrew mirrors
##     containers), see the project setting
##     internationalization/rendering/root_node_layout_direction.
## Numbers: group_digits() groups thousands the active language's way.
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
const LANGUAGES: Array[StringName] = [&"en", &"nl", &"he", &"ru", &"pl", &"rm"]
## Each language's name in that language: what the picker's flags are called
## for screen readers and in tooltips, whatever language is active.
const NATIVE_NAMES: Dictionary[StringName, String] = {
	&"en": "English",
	&"nl": "Nederlands",
	&"he": "עברית",
	&"ru": "Русский",
	&"pl": "Polski",
	&"rm": "Rumantsch",
}
## The language's name in English (for logs, tests and the spec).
const ENGLISH_NAMES: Dictionary[StringName, String] = {
	&"en": "English",
	&"nl": "Dutch",
	&"he": "Hebrew",
	&"ru": "Russian",
	&"pl": "Polish",
	&"rm": "Romansh",
}
const RTL_LANGUAGES: Array[StringName] = [&"he"]
## What separates groups of three digits in a large number (group_digits()):
## "1,240" in English and Hebrew, "1.240" in Dutch, "1 240" in Russian and
## Polish (a no-break space, so a number never wraps), "1'240" in Romansh
## (Swiss usage). A fixed rule per language, not a catalog text.
const DIGIT_GROUP_SEPARATORS: Dictionary[StringName, String] = {
	&"en": ",", &"nl": ".", &"he": ",", &"ru": "\u00a0", &"pl": "\u00a0", &"rm": "'",
}
const CATALOG_DIR: String = "res://locale"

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
## plural forms in the order of plural_index() (Russian and Polish have
## three, Hebrew uses two here). A plain String value is used for every count.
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


## Which plural form `count` takes in `code` (CLDR cardinal rules, integers):
##   en, nl, rm, he   0 = one (1), 1 = other
##   ru               0 = one (1, 21, 31 ... not 11), 1 = few (2-4, 22-24 ...
##                    not 12-14), 2 = many (everything else)
##   pl               0 = one (1 only), 1 = few (2-4, 22-24 ... not 12-14),
##                    2 = many (everything else)
static func plural_index(code: StringName, count: int) -> int:
	var n: int = absi(count)
	var tens: int = n % 100
	var ones: int = n % 10
	match code:
		&"ru":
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
	return 3 if code == &"ru" or code == &"pl" else 2


## Makes `code` the active language: loads its catalog, hands it to
## TranslationServer and sets the locale. Returns false (and changes
## nothing) for a code that is not in LANGUAGES.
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
	return true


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
	# TODO(author): locales that are not one of our six languages. Today they
	# all fall back to English. Decide whether some of them should map to a
	# neighbour instead (see the note in the conversation): for example
	# Flemish is already "nl", but what about "uk" / "be" (Ukrainian,
	# Belarusian), "de" in Switzerland ("de_CH"), or "yi" (Yiddish, Hebrew
	# script)? Return a code from LANGUAGES here, or leave the fallback.
	return ENGLISH
