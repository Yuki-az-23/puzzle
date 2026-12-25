extends "res://tests/test_base.gd"
## No blame words in any player text (spec 15.39 "Words of relief"; the
## first run, clean board design, Part F: "Words to avoid on player text:
## failed, wrong, mistake, lost (for the player)").
##
## It reads every English key the game shows, as the catalog tool finds them
## (tests/i18n_catalog.gd: every I18n.t() / tn() text of src/ outside
## src/debug/, plus each level file's name, intro, hint, cue, cue_timer_off,
## intro_timer_off and every tutorial caption, caption_touch and alt),
## plural singulars too, and fails:
##   - a BLAME word anywhere (wrong, mistake(s), fail / fails / failed /
##     failing / failure(s), blame, bad), once the tutorial tag kinds are
##     taken off: "[bad:miss]" is the "bad" colour of a caption, the player
##     reads "miss";
##   - a PLAYER_LOSS phrase anywhere ("level is lost", "you lose", ...);
##   - a LOSE word (lost, lose, loses, losing, loss, losses) unless the text is
##     about particles: it names a particle or density, or tags a particle type
##     ("[blue:...]"), or it is one of PARTICLE_SENSE (each with its reason).
##     "Lost" stays a particle term (spec 15.39).
## The only other exceptions are ALLOWED_KEYS below, each with its reason.
## A new text that needs one of these words for the player is reworded in
## English and in all six catalogs, never added here without a reason.

const I18nCatalog := preload("res://tests/i18n_catalog.gd")
const PlayDataConsent := preload("res://src/ui/play_data_consent.gd")
const AccessibilitySettings := preload("res://src/ui/accessibility_settings.gd")

const BLAME_PATTERN: String = "(?i)\\b(wrong\\w*|mistakes?|fail|fails|failed|failing|failures?|blame\\w*|bad)\\b"
const LOSE_PATTERN: String = "(?i)\\b(lost|lose|loses|losing|loss|losses)\\b"
## Tutorial tag kinds ("[bad:", "[adder:", "[red:"): a colour or a shape, not
## a word the player reads.
const TAG_KIND_PATTERN: String = "\\[[a-z_]+:"
## Particle type tags: a text that tags a type speaks about particles.
const PARTICLE_TAGS: Array[String] = ["[red:", "[blue:", "[green:", "[yellow:"]
## Words that make a "lost" a particle term.
const PARTICLE_WORDS: Array[String] = ["particle", "density"]

## The player's own loss: never, whatever else the text says.
const PLAYER_LOSS: Array[String] = [
	"level is lost", "level was lost", "level lost", "lost the level",
	"try is lost", "try was lost", "you lost", "you lose", "game over",
]

## A "lost" about particles, in a text that does not name them.
const PARTICLE_SENSE: Dictionary = {
	# game_board.gd: the word floated over a particle that leaves the board
	# (reduced motion, in place of the lost-particle effect).
	"lost": "floated over the particle itself",
	# game_board.gd: the spoken wave summary counts particles collected and lost.
	"Pulse finished. %d collected, %d lost.": "a count of particles",
	"NOTHING LOST": "what a won pulse says of its particles",
	"Wave %d of %d finished. %d collected, %d lost.": "a count of particles",
	"Wave %d of %d finished. %d collected, %d lost. Minus %d points.": "a count of particles",
	"Wave %d of %d finished. %d collected, %d lost. Minus %d point.": "a count of particles",
	"Wave %d of %d finished. %d collected, %d lost. Plus %d points, combo multiplier %d.": "a count of particles",
	"Wave %d of %d finished. %d collected, %d lost. Plus %d point, combo multiplier %d.": "a count of particles",
	"Wave %d of %d finished. %d collected, %d lost. Plus %d points.": "a count of particles",
	"Wave %d of %d finished. %d collected, %d lost. Plus %d point.": "a count of particles",
	"Wave finished. %d collected, %d lost. Minus %d points.": "a count of particles",
	"Wave finished. %d collected, %d lost. Minus %d point.": "a count of particles",
	"Wave finished. %d collected, %d lost. Plus %d points, combo multiplier %d.": "a count of particles",
	"Wave finished. %d collected, %d lost. Plus %d point, combo multiplier %d.": "a count of particles",
	"Wave finished. %d collected, %d lost. Plus %d points.": "a count of particles",
	"Wave finished. %d collected, %d lost. Plus %d point.": "a count of particles",
	# game_board.gd: what a cell that gets more than 9 says (CAP LOSS).
	"%d at most: %d lost": "the number over 9",
	"%d lost": "the number over 9",
	# attempt_analysis.gd: the note of a Kin that was given more than 9.
	"%s: a %s was given %d. It keeps %d; %d was lost.": "the number over 9",
	"%s: a %s was given %d. It keeps %d; %d were lost.": "the number over 9",
	"%s: a %s was given more than %d. It keeps %d; %d was lost.": "the number over 9",
	"%s: a %s was given more than %d. It keeps %d; %d were lost.": "the number over 9",
	# Level 29: the density over 9 is lost (the level's new limit).
	"New: at most 9; the rest is lost.": "the density over 9",
	"Over 9, the rest is lost: give one stream its own road.": "what is over 9",
	"A [adder:Kin] holds 9: | more is [bad:lost]": "what is over 9",
	# Level 35: the particles that miss heat the gauge most.
	"Wave 1 needs three Kin in a loop. When the 3s and 4s come, swap one Kin of the loop for a Tide: it cools the gauge. Catch each new stream before it is lost.": "a stream that misses",
}

## Debug-only texts (not reached in play).
const DEBUG_KEYS: Dictionary = {
	# game_board.gd play_solution_step(): only the debug console's
	# "solution step" and the test harnesses play a stored solution.
	"Solution step failed: %s": "debug console only",
}


## The play data texts tied to PlayReport.TERMS_VERSION (parked P-2): they
## say exactly what is sent ("win or which loss", "each time you show or hide
## your mistakes"), the player agreed to these words, and a change to them is
## a change of terms for the owner to decide. Read from the consts, so a new
## text there is allowed only while it stays one of them.
func _play_data_keys() -> Dictionary:
	var keys: Dictionary = {}
	keys[PlayDataConsent.BODY] = true
	for text: String in PlayDataConsent.CHOICE_DESCRIPTIONS:
		keys[text] = true
	keys[AccessibilitySettings.SHARE_HELP] = true
	return keys


## Every player text: key -> where it was found.
func _player_texts() -> Dictionary:
	var found: Dictionary = I18nCatalog.collect()
	var texts: Dictionary = (found["texts"] as Dictionary).duplicate()
	var plurals: Dictionary = found["plurals"]
	for plural: String in plurals:
		texts[str(plurals[plural])] = texts.get(plural, "plural of %s" % plural)
	return texts


## What is wrong with `text` for a player, or "" when nothing is.
static func blame_in(text: String) -> String:
	var lower: String = text.to_lower()
	for phrase: String in PLAYER_LOSS:
		if lower.contains(phrase):
			return phrase
	var tags := RegEx.new()
	tags.compile(TAG_KIND_PATTERN)
	var shown: String = tags.sub(text, "[", true)
	var blame := RegEx.new()
	blame.compile(BLAME_PATTERN)
	var hit: RegExMatch = blame.search(shown)
	if hit != null:
		return hit.get_string()
	var lose := RegEx.new()
	lose.compile(LOSE_PATTERN)
	hit = lose.search(shown)
	if hit == null or PARTICLE_SENSE.has(text):
		return ""
	for word: String in PARTICLE_WORDS:
		if lower.contains(word):
			return ""
	for tag: String in PARTICLE_TAGS:
		if text.contains(tag):
			return ""
	return hit.get_string()


func test_the_rule_itself() -> void:
	assert_eq(blame_in("Wrong %s"), "Wrong")
	assert_eq(blame_in("Retry and show my mistakes"), "mistakes")
	assert_eq(blame_in("Too much [chaos:chaos] | [bad:fails]"), "fails")
	assert_eq(blame_in("Level failed."), "failed")
	assert_eq(blame_in("That was a bad move."), "bad")
	assert_eq(blame_in("New: too much chaos loses."), "loses")
	assert_eq(blame_in("the level is lost as soon as chaos is that high"), "level is lost")
	assert_eq(blame_in("the level is lost, and 3 particles too"), "level is lost", "a particle word never excuses the player's loss")
	assert_eq(blame_in("[red:Particles] fly straight | and [bad:miss]"), "", "a [bad:] tag is a colour")
	assert_eq(blame_in("%d particles were lost on the way."), "")
	assert_eq(blame_in("[blue:Any other type] | is [bad:lost]"), "", "a particle tag makes it a particle term")
	assert_eq(blame_in("Density over 9 lost"), "")
	assert_eq(blame_in("lost"), "", "PARTICLE_SENSE")
	assert_eq(blame_in("Badge"), "", "whole words only")


func test_no_player_text_blames() -> void:
	var texts: Dictionary = _player_texts()
	assert_true(texts.size() > 1000, "the catalog tool found the game's texts (%d)" % texts.size())
	var levels: int = 0
	for key: String in texts:
		if str(texts[key]).begins_with("world_"):
			levels += 1
	assert_true(levels > 100, "the level files' texts are read too (%d)" % levels)
	var play_data: Dictionary = _play_data_keys()
	var offenders: PackedStringArray = PackedStringArray()
	for key: String in texts:
		if play_data.has(key) or DEBUG_KEYS.has(key):
			continue
		var word: String = blame_in(key)
		if not word.is_empty():
			offenders.append("%s: '%s' in \"%s\"" % [texts[key], word, key.left(120)])
	assert_eq(offenders, PackedStringArray(), "player texts with a blame word (spec 15.39)")


## The allowlists stay honest: each entry is still a text the game shows, so
## a reworded text cannot leave a stale exception behind.
func test_every_exception_is_still_shown() -> void:
	var texts: Dictionary = _player_texts()
	for key: String in PARTICLE_SENSE:
		assert_true(texts.has(key), "PARTICLE_SENSE entry still shown: %s" % key)
	for key: String in DEBUG_KEYS:
		assert_true(texts.has(key), "DEBUG_KEYS entry still shown: %s" % key)
	for key: String in _play_data_keys():
		assert_true(texts.has(key), "play data text still shown: %s" % key.left(60))
