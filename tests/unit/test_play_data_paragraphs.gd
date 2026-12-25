extends "res://tests/test_base.gd"
## The long texts on what play data sends, shown as one short paragraph per
## sentence (PlayDataConsent.paragraphs(); audit design G9): in every
## language the words stay exactly as they were agreed, and on the title's
## question each answer has a paragraph of its own.

const PlayDataConsent := preload("res://src/ui/play_data_consent.gd")
const AccessibilitySettings := preload("res://src/ui/accessibility_settings.gd")
const I18n := preload("res://src/systems/i18n.gd")


func after_each() -> void:
	I18n.apply(&"en")
	I18n.clear_cache()


## Joined again, the paragraphs are the text: no word, stop or order changed.
func test_the_words_stay_as_they_are() -> void:
	for code: StringName in I18n.LANGUAGES:
		I18n.apply(code)
		for text: String in [PlayDataConsent.BODY, PlayDataConsent.TERMS_BODY, PlayDataConsent.CHOICE_DESCRIPTIONS[2],
				AccessibilitySettings.SHARE_HELP, AccessibilitySettings.DELETE_HELP]:
			var whole: String = I18n.t_data(text)
			assert_eq(" ".join(PlayDataConsent.paragraphs(whole)), whole, "%s: the paragraphs of '%s...' are the same words" % [code, text.left(24)])


## The question: a paragraph per answer, in the order of the buttons, each
## naming its answer, then the one on turning it off.
func test_each_answer_has_its_own_paragraph() -> void:
	for code: StringName in I18n.LANGUAGES:
		I18n.apply(code)
		var parts: PackedStringArray = PlayDataConsent.paragraphs(I18n.t_data(PlayDataConsent.BODY))
		assert_eq(parts.size(), 4, "%s: three answers and how to turn it off (%s)" % [code, str(parts)])
		for i: int in 3:
			var answer: String = I18n.t_data(AccessibilitySettings.SHARE_LABELS[i + 1])
			assert_true(i < parts.size() and parts[i].contains(answer), "%s: paragraph %d is about '%s'" % [code, i + 1, answer])


## The Settings row: a paragraph for each of the three levels too.
func test_the_settings_row_too() -> void:
	for code: StringName in I18n.LANGUAGES:
		I18n.apply(code)
		var parts: PackedStringArray = PlayDataConsent.paragraphs(I18n.t_data(AccessibilitySettings.SHARE_HELP))
		assert_eq(parts.size(), 8, "%s: one paragraph per sentence" % code)
		for i: int in 3:
			var answer: String = I18n.t_data(AccessibilitySettings.SHARE_LABELS[i + 1])
			assert_true(i + 1 < parts.size() and parts[i + 1].left(answer.length() + 2).contains(answer), "%s: paragraph %d starts with '%s'" % [code, i + 2, answer])


func test_short_and_odd_texts() -> void:
	assert_eq(PlayDataConsent.paragraphs(""), PackedStringArray(), "nothing")
	assert_eq(PlayDataConsent.paragraphs("One sentence."), PackedStringArray(["One sentence."]), "one sentence")
	assert_eq(PlayDataConsent.paragraphs("No stop at the end"), PackedStringArray(["No stop at the end"]), "no stop")
	assert_eq(PlayDataConsent.paragraphs("Off.: here. Two"), PackedStringArray(["Off.: here.", "Two"]), "a stop inside a word group is no end")
