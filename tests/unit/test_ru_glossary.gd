extends "res://tests/test_base.gd"
## Russian and Ukrainian wording against the glossary (simpler-start spec,
## Part 3; global constraints "Russian glossary"). One word per thing on the
## board: a round is «волна» / «хвиля», never «ход» / «хід»; the Pulse button
## and the action of pressing it are «Пуск», the timer «Автопуск»; the replay is
## «полёт» / «політ»; the tray is «Панель операторов» / «Панель операторів»;
## Echo's copies are «быстрые» / «швидкі»; Prism «расщепляет» / «розщеплює»;
## Tide 5+ «сжимает вдвое» / «стискає вдвічі»; no «каскад» in player text.
##
## It reads the catalogs' values (never the English keys), so a new or edited
## ru / uk text that brings an old word back fails here. A key that may keep a
## word is listed with the reason.

const I18n := preload("res://src/systems/i18n.gd")

const CODES: Array[StringName] = [&"ru", &"uk"]

## Plain substrings no ru or uk value may contain.
const BANNED: PackedStringArray = [
	"каскад", "Каскад", "каскаду",
	"Лоток", "лоток", "лотке", "лотка", "лотку",
	"возбужд", "Возбужд", "збудж", "Збудж",
	"пополам", "навпіл",
	"Автоимпульс", "автоимпульс", "Автоімпульс", "автоімпульс",
	"импульс", "Импульс", "імпульс", "Імпульс",
	"дробл", "Дробл", "дробит", "Дробит", "дробить", "Дробить",
	"осколк", "уламк",
	"разбива", "Разбей", "розбива", "Розбий",
	# Kin merges («сливает» / «зливає»), never adds up. The stems leave «сложена»
	# / «складено» (the splash picture "is made of" lines) alone.
	"сложил", "Сложил", "складыва", "Складыва",
	"склал", "Склал", "складає", "Складає", "складат", "Складат",
]

## Tide 5+ is «сжимает вдвое» / «стискає вдвічі»; «коллапс» / «колапс» stays
## only inside these proper names (a combo and the level 8 name).
const COLLAPSE_NAMES: PackedStringArray = [
	"Квантовый коллапс", "Коллапс волны",
	"Квантовий колапс", "Колапс хвилі",
]

## "turn" in the round sense, as a whole word (a capital "Ход " too). Russian
## and Ukrainian say "rotate" with повернуть / повернути / поворот, so no ru or
## uk value needs «ход» / «хід» for a turn of an operator.
const ROUND_WORD: Dictionary = {
	&"ru": "(?<![а-яёА-ЯЁ])[Хх]од(а|у|ов|ы|ом|е|ах|ам|ами)?(?![а-яёА-ЯЁ])",
	&"uk": "(?<![а-яіїєґА-ЯІЇЄҐ'])[Хх](ід|од(у|ів|і|и|ом|ах|ам|ами))(?![а-яіїєґА-ЯІЇЄҐ])",
}
## Keys whose value may hold «ход» / «хід» because the word there means
## "rotate" (none today; keep the list so a reason is written down).
const ROUND_WORD_ALLOWED: PackedStringArray = []

## The replay as a noun («показ хода», «Показ %s»): «полёт» / «політ» now.
## «показ» still means "showing" in the play data texts (each time you show
## or hide your mistakes), so those keys keep it.
const REPLAY_NOUN: Dictionary = {
	&"ru": "(?<![а-яёА-ЯЁ])[Пп]оказ(а|у|ом|е)?(?![а-яёА-ЯЁ])",
	&"uk": "(?<![а-яіїєґА-ЯІЇЄҐ'])[Пп]оказ(у|ом|і)?(?![а-яіїєґА-ЯІЇЄҐ])",
}
const REPLAY_NOUN_ALLOWED: PackedStringArray = [
	# "each time you show or hide your mistakes": showing, not the replay.
	"What the web version sends to the test server. Level counts only: one added to a shared tally for each finished level (level, win or which loss, stars, first win, game version, day), with no number and nothing to trace back to you. Results only: the level counts, plus each level's result (win or which loss, stars, score, chaos, particles lost), waves played, tries, hints, rewinds, times, when you finished, the game version and your browser type, under a random tester number, never linked to a sign-up. Detailed: the same as results only, plus what you placed on each wave and what each wave collected and lost, and everything you do on the board in each try: every operator you pick, let go of, place, move, turn or remove, every press on the board that does nothing, every press the game does not accept, every pulse, hint, rewind, restart and tutorial step, each hint you close, each replay you skip, each time you show or hide your mistakes, each time you open Settings and each change of language or of upright or landscape, in order, with the time of each and whether you used touch, a mouse or keys. Also the game's language, upright or landscape, the small layout, text size, whether the device is touch only, reduced motion and the timer setting. A try you leave for the menu is sent too. Linked to your sign-up if you signed up on our site in this browser. Kept under your number for 3 months, then deleted; before that it is added to totals with no number in them, which we publish for anyone to use.",
	# The same list in the Settings row.
	"Sends the level counts and the same as results only, plus what you placed on each wave and what each wave collected and lost, and everything you do on the board in each try: every operator you pick, let go of, place, move, turn or remove, every press on the board that does nothing, every press the game does not accept, every pulse, hint, rewind, restart and tutorial step, each hint you close, each replay you skip, each time you show or hide your mistakes, each time you open Settings and each change of language or of upright or landscape, in order, with the time of each and whether you used touch, a mouse or keys. Also the game's language, upright or landscape, the small layout, text size, whether the device is touch only, reduced motion and the timer setting. A try you leave for the menu is sent too. Linked to your sign-up if you signed up on our site in this browser. Kept under your number for 3 months, then deleted; before that it is added to totals with no number in them, which we publish for anyone to use.",
]

## Keys with "Pulse" that do not name the button or pressing it.
const PULSE_NOT_BUTTON: PackedStringArray = [
	# A beat of a tutorial demo ("Pulse 2: ..."): one wave, «Волна 2» / «Хвиля 2».
	"Pulse %d: %s",
	# The end of what flies, as in "Watch the pulse." («полёт» / «політ»).
	"Pulse finished. %d collected, %d lost.",
]

## The state abbreviations drawn on a bead under reduced motion.
const STATE_LETTERS: Dictionary = {
	&"ru": {"Fa": "Бс", "Fr": "Рщ", "Fast": "Быстрая", "Fragmented": "Расщеплённая"},
	&"uk": {"Fa": "Шв", "Fr": "Рщ", "Fast": "Швидка", "Fragmented": "Розщеплена"},
}


func after_each() -> void:
	super()
	I18n.clear_cache()


func _values(entry: Variant) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if entry is Array:
		for form: Variant in entry:
			out.append(str(form))
	else:
		out.append(str(entry))
	return out


func _offenders(code: StringName, test: Callable, allowed: PackedStringArray) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var entries: Dictionary = I18n.catalog(code)
	for key: Variant in entries:
		if allowed.has(str(key)):
			continue
		for value: String in _values(entries[key]):
			var why: String = test.call(value)
			if not why.is_empty():
				found.append("%s: %s  <-  %s" % [code, why, key])
				break
	return found


func test_catalogs_are_there() -> void:
	for code: StringName in CODES:
		assert_true(I18n.catalog(code).size() > 1000, "%s catalog loaded" % code)


func _banned_word(value: String) -> String:
	for word: String in BANNED:
		if value.contains(word):
			return "«%s» in «%s»" % [word, value]
	return ""


func _pattern_hit(value: String, pattern: RegEx) -> String:
	var hit: RegExMatch = pattern.search(value)
	return "" if hit == null else "«%s» in «%s»" % [hit.get_string(), value]


func test_no_banned_word() -> void:
	for code: StringName in CODES:
		var found: PackedStringArray = _offenders(code, _banned_word, PackedStringArray())
		assert_true(found.is_empty(), "old words:\n" + "\n".join(found))


func _stray_collapse(value: String) -> String:
	var rest: String = value
	for name: String in COLLAPSE_NAMES:
		rest = rest.replace(name, "")
	for word: String in ["оллапс", "олапс"]:
		if rest.to_lower().contains(word):
			return "«%s» outside a name in «%s»" % [word, value]
	return ""


func test_collapse_only_in_names() -> void:
	for code: StringName in CODES:
		var found: PackedStringArray = _offenders(code, _stray_collapse, PackedStringArray())
		assert_true(found.is_empty(), "«коллапс» for Tide:\n" + "\n".join(found))


func test_a_round_is_a_wave() -> void:
	for code: StringName in CODES:
		var pattern: RegEx = RegEx.create_from_string(str(ROUND_WORD[code]))
		assert_true(pattern.is_valid(), "pattern of %s" % code)
		var found: PackedStringArray = _offenders(code, _pattern_hit.bind(pattern), ROUND_WORD_ALLOWED)
		assert_true(found.is_empty(), "«ход» / «хід» for a round:\n" + "\n".join(found))


func test_the_replay_is_a_flight() -> void:
	for code: StringName in CODES:
		var pattern: RegEx = RegEx.create_from_string(str(REPLAY_NOUN[code]))
		assert_true(pattern.is_valid(), "pattern of %s" % code)
		var found: PackedStringArray = _offenders(code, _pattern_hit.bind(pattern), REPLAY_NOUN_ALLOWED)
		assert_true(found.is_empty(), "«показ» for the replay:\n" + "\n".join(found))
		# "Replay %s" (the old timer's replay line) went with PulseTimer (spec
		# 15.34 / 15.36, Part D); the replay's own spoken line carries the
		# flight now.
		var entries: Dictionary = I18n.catalog(code)
		var flight: RegEx = RegEx.create_from_string("пол[её]т|політ")
		assert_true(flight.search(str(entries.get("Replay running.", "")).to_lower()) != null, "%s Replay running. is a flight" % code)


## Only keys with a capital "Pulse" (the button) are checked here; a lowercase
## "pulse" in a sentence ("when you pulse") is covered by the «импульс» ban.
func test_pulse_is_pusk() -> void:
	for code: StringName in CODES:
		var entries: Dictionary = I18n.catalog(code)
		var found: PackedStringArray = PackedStringArray()
		var checked: int = 0
		for key: Variant in entries:
			var text: String = str(key)
			if not text.contains("Pulse") or PULSE_NOT_BUTTON.has(text):
				continue
			checked += 1
			for value: String in _values(entries[key]):
				if not value.to_lower().contains("пуск"):
					found.append("%s: «%s»  <-  %s" % [code, value, text])
		assert_true(checked >= 8, "%s: %d Pulse keys checked" % [code, checked])
		assert_true(found.is_empty(), "Pulse without «Пуск»:\n" + "\n".join(found))
		assert_eq(entries.get("Auto-pulse timer"), "Автопуск", "%s timer" % code)


## "Send the pulse" is said on every level, also on 1 to 13, which have no
## Pulse button: it sends the wave and names no button (fourth review,
## 2026-12-24).
func test_send_the_pulse_names_no_button() -> void:
	for code: StringName in CODES:
		var entries: Dictionary = I18n.catalog(code)
		var checked: int = 0
		for key: Variant in entries:
			if not str(key).contains("Send the pulse"):
				continue
			checked += 1
			for value: String in _values(entries[key]):
				assert_false(value.contains("Пуск"), "%s: «%s»  <-  %s" % [code, value, key])
		assert_true(checked >= 4, "%s: %d sentences checked" % [code, checked])


func test_state_names_follow_the_verbs() -> void:
	for code: StringName in CODES:
		var entries: Dictionary = I18n.catalog(code)
		var expected: Dictionary = STATE_LETTERS[code]
		for key: String in expected:
			assert_eq(entries.get(key), expected[key], "%s %s" % [code, key])


func test_tray_and_step() -> void:
	assert_eq(I18n.catalog(&"ru").get("Piece tray"), "Панель операторов")
	assert_eq(I18n.catalog(&"uk").get("Piece tray"), "Панель операторів")
	assert_eq(I18n.catalog(&"ru").get("Step %d of %d of the pulse."), "Шаг %d из %d.")
	assert_eq(I18n.catalog(&"uk").get("Step %d of %d of the pulse."), "Крок %d з %d.")
	assert_eq(I18n.catalog(&"ru").get("Skip the pulse animation"), "Пропустить полёт частиц")
	assert_eq(I18n.catalog(&"ru").get("Replay running."), "Идёт полёт волны.")
	assert_eq(I18n.catalog(&"ru").get("Watch the pulse."), "Смотрите на волну.")
