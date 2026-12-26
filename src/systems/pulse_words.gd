extends RefCounted
## What is said aloud of a pulse (screen readers; the banner on the board has
## the points alone): what enters the grid, and what became of it.
##
##     const PulseWords := preload("res://src/systems/pulse_words.gd")
##     PulseWords.started(result, 3)          # "Pulse started. Wave 1 of 3. 3 particles enter the grid."
##     PulseWords.finished(result, 3, true)   # "Wave 1 of 3 finished. 1 particle collected, worth 3 in all. Nothing was lost. Plus 30 points."
##
## THE NUMBERS ADD UP: particles that meet in a Kin go on as one, so a count
## alone says "3 particles enter the grid" and then "1 collected, 0 lost".
## What was collected and what was lost is therefore said with its worth, and
## so is what enters when a particle of it is worth more than 1. What the
## pieces change on the way is said as well: what a Kin destroys past 9 (then
## it is not said that nothing was lost), what an Echo adds, what a Tide takes
## away. test_pulse_words adds the spoken numbers up on every level.
## Of the lost it says how many an Observer turned away, and why: that is what
## there is to learn from them.
## A level with one wave names none (waves are taught on level 11, spec 15.41),
## and one whose stars count pieces has no points (`with_points`). The points
## are without what waiting cost or care gave back (spec 15.29): the board says
## that right after them, and then the score (GameBoard.care_spoken()).
## Whole sentences, each a text of its own. Pure: no scene tree.

const TurnResult := preload("res://src/systems/turn_result.gd")
const GameTypes := preload("res://src/systems/game_types.gd")
const Names := preload("res://src/systems/names.gd")
const I18n := preload("res://src/systems/i18n.gd")


## The pulse has been sent, on a level with `waves` waves.
static func started(result: TurnResult, waves: int) -> String:
	var parts: PackedStringArray = PackedStringArray([I18n.t("Pulse started.")])
	if waves > 1:
		parts.append(I18n.t("Wave %d of %d.") % [result.turn + 1, waves])
	var count: int = result.emitted_count
	var worth: int = result.emitted_worth()
	if worth == count:
		parts.append(I18n.tn("%d particle enters the grid.", "%d particles enter the grid.", count) % count)
	else:
		parts.append(I18n.tn("%d particle enters the grid, worth %d in all.", "%d particles enter the grid, worth %d in all.", count) % [count, worth])
	return " ".join(parts)


## Its last particle has gone. `with_points`: the level has a score.
static func finished(result: TurnResult, waves: int, with_points: bool) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if waves > 1:
		parts.append(I18n.t("Wave %d of %d finished.") % [result.turn + 1, waves])
	else:
		parts.append(I18n.t("Pulse finished."))
	if result.collected_count > 0:
		parts.append(I18n.tn("%d particle collected, worth %d in all.", "%d particles collected, worth %d in all.", result.collected_count) % [
			result.collected_count, result.collected_worth()])
	elif result.turned_away() > 0:
		parts.append(I18n.t("Nothing was collected."))
	else:
		parts.append(I18n.t("Nothing reached an %s.") % Names.OBSERVER)
	if result.lost_count > 0:
		parts.append(I18n.tn("%d particle lost, worth %d in all.", "%d particles lost, worth %d in all.", result.lost_count) % [
			result.lost_count, result.lost_worth()])
		if result.turned_away() > 0:
			parts.append(_turned_away(result.turned_away(), result.lost_count))
	elif result.capped_density == 0:
		parts.append(I18n.t("Nothing was lost."))
	if result.capped_density > 0:
		parts.append(I18n.t("A particle holds at most %d, so %d is destroyed.") % [GameTypes.MAX_DENSITY, result.capped_density])
	var added: int = result.changed_worth(GameTypes.OpType.MULTIPLIER)
	if added > 0:
		parts.append(I18n.t("%s added %d.") % [Names.operator(GameTypes.OpType.MULTIPLIER), added])
	var taken: int = -result.changed_worth(GameTypes.OpType.SUBTRACTOR)
	if taken > 0:
		parts.append(I18n.t("%s took away %d.") % [Names.operator(GameTypes.OpType.SUBTRACTOR), taken])
	if with_points:
		var gained: int = result.score_gained - result.care_points
		var points: int = absi(gained)
		if gained < 0:
			parts.append(I18n.tn("Minus %d point.", "Minus %d points.", points) % points)
		else:
			parts.append(I18n.tn("Plus %d point.", "Plus %d points.", points) % points)
	if result.multiplier > 1:
		parts.append(I18n.t("Combo multiplier %d.") % result.multiplier)
	return " ".join(parts)


## Why `count` of the `lost` particles are lost: an Observer turned them away.
static func _turned_away(count: int, lost: int) -> String:
	if count < lost:
		return I18n.tn("%d of them ran into an %s that does not take its type.", "%d of them ran into an %s that does not take their type.", count) % [count, Names.OBSERVER]
	if count == 1:
		return I18n.t("It ran into an %s that does not take its type.") % Names.OBSERVER
	return I18n.t("They ran into an %s that does not take their type.") % Names.OBSERVER
