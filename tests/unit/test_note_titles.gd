extends "res://tests/test_base.gd"
## The words of the notes of "What happened" (AttemptAnalysis; mobile audit
## 2026-12-22, rule G6): every note's `title` is ONE plain sentence that says
## what happened where, `cost_text` is a quiet line of its own, `try` is the
## advice on the back of the card. Every kind of note has a sample here, with
## its exact words, and no sentence uses a word that only the code knows.

const AttemptAnalysis := preload("res://src/systems/attempt_analysis.gd")
const OperatorFactory := preload("res://src/operators/operator_factory.gd")

## Words a newcomer does not know, or that name a cell by numbers (rule G2).
## "Turn a piece" is an everyday verb; "turn 2" for a wave is not.
const CODE_WORDS: Array[String] = ["row ", "column", "turn 1", "turn 2", "last turn", "every turn", "turns", "density", "operator",
	"cascade", "triggered", "whole level", "stock", "resolve", "grid", "best known", " - ", "arrangement", "attempt"]
## The longest title that stays on two lines of a card at 402 points.
const TITLE_MAX: int = 84


func _record(turn: int, overrides: Dictionary = {}) -> Dictionary:
	var record: Dictionary = {
		"turn": turn, "arrangement": [], "emitted": 1, "collected": 1, "lost": 0,
		"collected_points": 10, "multiplier": 1, "combo_bonus": 0, "perfect": true,
		"perfect_bonus": 100, "efficiency_bonus": 0, "near_miss_bonus": 0, "score_gained": 110,
		"chaos_before": 50.0, "chaos_after": 50.0, "in_equilibrium": true, "timed_out": false,
		"outcome": "", "zone_delivered": [1], "combos": [], "losses": [], "capped": [], "endings": [],
	}
	record.merge(overrides, true)
	return record


func _attempt(turns: Array, overrides: Dictionary = {}) -> Dictionary:
	var attempt: Dictionary = {
		"level_number": 1, "outcome": "incomplete", "won": false, "score": 0, "stars": 0,
		"turns_played": turns.size(), "turns_total": maxi(1, turns.size()), "chaos": 50.0,
		"entropy_enabled": false, "combo_ids": [], "operators_unused": 36,
		"zones": [_zone(0, 1)], "efficiency_bonus": 0, "near_miss_bonus": 0, "turns": turns,
	}
	attempt.merge(overrides, true)
	return attempt


func _won(turns: Array, overrides: Dictionary = {}) -> Dictionary:
	var attempt: Dictionary = _attempt(turns, {"outcome": "win", "won": true, "score": 50, "stars": 1, "zones": [_zone(1, 1)]})
	attempt.merge(overrides, true)
	return attempt


func _zone(delivered: int, need: int, index: int = 0) -> Dictionary:
	return {"zone_index": index, "pos": [6, 3], "delivered": delivered, "required": need, "waiting": 0, "need": need}


func _loss(reason: String, count: int, type: int = RED, cell: Array = [3, 3]) -> Dictionary:
	return {"reason": reason, "cell": cell, "at": cell, "type": type, "count": count, "density": count}


func _note(level: LevelData, attempt: Dictionary, kind: String) -> Dictionary:
	for mistake: Dictionary in AttemptAnalysis.analyse(level, attempt)["mistakes"]:
		if str(mistake["kind"]) == kind:
			return mistake
	return {}


func _chaos_level(stock: Dictionary = {}) -> LevelData:
	var overrides: Dictionary = {"entropy": entropy_dict()}
	if not stock.is_empty():
		overrides["operators_available"] = stock
	return make_level(overrides)


## kind (or "kind/variant") -> [the note, its exact title, its exact advice].
func _samples() -> Dictionary:
	var plain: LevelData = make_level()
	# The page has no board in sight: an Observer has its tag there only where
	# its number does not tell which one it is.
	var two: LevelData = make_level({"collection_zones": [collector([6, 3], ["red"], 1), collector([6, 1], ["blue"], 1)]})
	var apart: LevelData = make_level({"collection_zones": [collector([6, 3], ["red"], 4), collector([6, 1], ["blue"], 3)]})
	var chaos: LevelData = _chaos_level()
	var combo: LevelData = make_level({"required_combos": ["perfect_loop"]})
	var solved: LevelData = make_level({"solution": [{"turn": 0, "actions": [
		{"op": "place", "type": "adder", "pos": [3, 3], "dir": "right"}]}]})
	var spare: int = int(AttemptAnalysis.play_reference(solved)["operators_unused"])
	var samples: Dictionary = {}
	samples["collector"] = [_note(plain, _attempt([_record(0)], {"zones": [_zone(0, 3)]}), "collector"),
		"The Observer got 0 of 3.", "It needs 3 more: turn more Amplitude circle particles toward it."]
	samples["collector/two"] = [_note(two, _attempt([_record(0)], {"zones": [_zone(1, 1), _zone(0, 3, 1)]}), "collector"),
		"Observer O2 got 0 of 3.", "It needs 3 more: turn more Frequency square particles toward it."]
	samples["collector/apart"] = [_note(apart, _attempt([_record(0)], {"zones": [_zone(4, 4), _zone(0, 3, 1)]}), "collector"),
		"One Observer got 0 of 3.", "It needs 3 more: turn more Frequency square particles toward it."]
	samples["too_many"] = [_note(plain, _attempt([_record(0)], {"zones": [_zone(5, 4)]}), "too_many"),
		"The Observer got 5 of 4: one more than it asks.", "Send one less."]
	samples["too_many/two"] = [_note(two, _attempt([_record(0)], {"zones": [_zone(6, 4), _zone(1, 1, 1)]}), "too_many"),
		"Observer O1 got 6 of 4: 2 more than it asks.", "Send 2 less."]
	samples["too_many/apart"] = [_note(apart, _attempt([_record(0)], {"zones": [_zone(6, 4), _zone(3, 3, 1)]}), "too_many"),
		"One Observer got 6 of 4: 2 more than it asks.", "Send 2 less."]
	samples["required_combo"] = [_note(combo, _attempt([_record(0)], {"zones": [_zone(1, 1)]}), "required_combo"),
		"This level needs the combo Perfect Loop. It did not happen.", "One particle has to pass Kin [+] then Tide [-], in that order."]
	samples["overload"] = [_note(chaos, _attempt([_record(0), _record(1, {"lost": 2})], {"outcome": "overload", "chaos": 97.0, "entropy_enabled": true}), "overload"),
		"Wave 2: chaos rose to 97%. The level ends at 95%.", "Let fewer particles miss. Echoes [*] and Prisms [/] raise chaos; Kin [+] and Tides [-] lower it."]
	samples["stasis"] = [_note(chaos, _attempt([_record(0)], {"outcome": "stasis", "chaos": 3.0, "entropy_enabled": true}), "stasis"),
		"Wave 1: chaos fell to 3%. The level ends at 5%.", "Use fewer Kin [+] and Tides [-]: they lower chaos. Echoes [*] and Prisms [/] raise chaos."]
	samples["balance/end"] = [_note(chaos, _attempt([_record(0, {"in_equilibrium": false, "chaos_after": 80.0, "perfect": false})], {"entropy_enabled": true, "chaos": 80.0, "zones": [_zone(1, 1)]}), "balance"),
		"Chaos ended at 80%. To win it must be from 30% to 70%.", "Echoes [*] and Prisms [/] raise chaos; Kin [+] and Tides [-] lower it."]
	samples["balance/above"] = [_note(chaos, _won([_record(0, {"in_equilibrium": false, "chaos_after": 80.0, "perfect": false}), _record(1)], {"entropy_enabled": true}), "balance"),
		"Wave 1: chaos rose to 80%, above the Equilibrium zone.", "Echoes [*] and Prisms [/] raise chaos; Kin [+] and Tides [-] lower it."]
	samples["balance/below"] = [_note(chaos, _won([_record(0, {"in_equilibrium": false, "chaos_after": 20.0, "perfect": false}), _record(1)], {"entropy_enabled": true}), "balance"),
		"Wave 1: chaos fell to 20%, below the Equilibrium zone.", "Use fewer Kin [+] and Tides [-]: they lower chaos. Echoes [*] and Prisms [/] raise chaos."]
	samples["wall"] = [_note(plain, _attempt([_record(0), _record(1, {"lost": 3, "losses": [_loss("wall", 3)]})]), "wall"),
		"Wave 2: 3 particles hit a Barrier.", "Place a piece on their way, or turn one, so they bend before the Barrier."]
	samples["exit"] = [_note(plain, _attempt([_record(0), _record(1, {"lost": 3, "losses": [_loss("exit", 3)]})]), "exit"),
		"Wave 2: 3 particles missed everything.", "Place a piece on their way, or turn one, so they bend before the edge."]
	samples["exit/one"] = [_note(plain, _attempt([_record(0, {"lost": 1, "losses": [_loss("exit", 1)]})]), "exit"),
		"Wave 1: 1 particle missed everything.", "Place a piece on their way, or turn one, so they bend before the edge."]
	samples["rejected"] = [_note(plain, _attempt([_record(0, {"lost": 2, "losses": [_loss("rejected", 2, BLUE, [6, 3])]})]), "rejected"),
		"Wave 1: the Observer turned away 2 Frequency square particles.", "It takes only Amplitude circle. No Observer on this board takes Frequency square particles. A Prism [/] can change their type."]
	samples["rejected/two"] = [_note(two, _attempt([_record(0, {"lost": 1, "losses": [_loss("rejected", 1, RED, [6, 1])]})]), "rejected"),
		"Wave 1: Observer O2 turned away 1 Amplitude circle particle.", "It takes only Frequency square. Send Amplitude circle particles to an Observer that takes them."]
	samples["rejected/apart"] = [_note(apart, _attempt([_record(0, {"lost": 1, "losses": [_loss("rejected", 1, RED, [6, 1])]})]), "rejected"),
		"Wave 1: one Observer turned away 1 Amplitude circle particle.", "It takes only Frequency square. Send Amplitude circle particles to an Observer that takes them."]
	samples["timeout"] = [_note(plain, _attempt([_record(0, {"lost": 4, "losses": [_loss("timeout", 4)]})]), "timeout"),
		"Wave 1: 4 particles went round in a loop.", "Give them a way out: turn one piece of the loop toward an Observer."]
	samples["cap"] = [_note(plain, _attempt([_record(0, {"capped": [{"cell": [3, 3], "units": 2, "type": RED, "merges": 1}]})]), "cap"),
		"Wave 1: a Kin was given 11. It keeps 9; 2 were lost.", "Let fewer particles meet there, or send some of them another way."]
	samples["cap/many"] = [_note(plain, _attempt([_record(0, {"capped": [{"cell": [3, 3], "units": 5, "type": RED, "merges": 2}]})]), "cap"),
		"Wave 1: a Kin was given more than 9. It keeps 9; 5 were lost.", "Let fewer particles meet there, or send some of them another way."]
	samples["half_combo"] = [_note(plain, _attempt([_record(0, {"endings": [{"chain": [MULTIPLIER], "cell": [3, 3], "end": "collect", "count": 4}]})]), "half_combo"),
		"Wave 1: 4 particles were one piece short of the combo Quantum Collapse.", "Put Tide [-] next on their way. That makes the combo: the wave's points x2, and 75 more."]
	samples["half_combo/two"] = [_note(plain, _attempt([_record(0, {"endings": [{"chain": [DIVIDER], "cell": [3, 3], "end": "collect", "count": 1}]})]), "half_combo"),
		"Wave 1: 1 particle was two pieces short of the combo Fragment-Gather-Resolve.", ""]
	samples["perfect"] = [_note(chaos, _won([_record(0, {"perfect": false, "lost": 1})], {"entropy_enabled": true}), "perfect"),
		"Wave 1: not perfect. Some particles were lost.", "A wave is perfect when something reaches an Observer, no particle is lost, no Kin is given more than 9 and chaos ends in the Equilibrium zone. It earns 100 points."]
	samples["perfect/nothing"] = [_note(plain, _won([_record(0, {"perfect": false, "collected": 0}), _record(1)]), "perfect"),
		"Wave 1: not perfect. Nothing reached an Observer.", "A wave is perfect when something reaches an Observer, no particle is lost and no Kin is given more than 9. It earns 100 points."]
	samples["perfect/no_kin"] = [_note(_chaos_level({"subtractor": 2}), _won([_record(0, {"perfect": false, "lost": 1})], {"entropy_enabled": true}), "perfect"),
		"Wave 1: not perfect. Some particles were lost.", "A wave is perfect when something reaches an Observer, no particle is lost and chaos ends in the Equilibrium zone. It earns 100 points."]
	samples["near_miss"] = [_note(chaos, _won([_record(0)], {"entropy_enabled": true, "chaos": 50.0}), "near_miss"),
		"Chaos ended at 50%, not near an edge of the Equilibrium zone.", "End the last wave with chaos inside the Equilibrium zone, at most 5 from an edge. That earns 200 points."]
	samples["efficiency"] = [_note(solved, _won([_record(0, {"arrangement": [[ADDER, 2, 3, 1, 0]]})], {"operators_unused": spare - 2}), "efficiency"),
		"You ended with 2 more pieces on the board than the best play.", "Each piece you keep in the tray earns 50 points. Look for one that does not change where the particles go, and take it off."]
	samples["unused"] = [_note(solved, _won([_record(0)], {"operators_unused": spare}), "unused"),
		"No Kin [+] stood on the board at a pulse. The best play uses it.", "Put one on a stream, and look how the number in the Observer changes."]
	return samples


## WHICH OBSERVER (faults F23, M19: "Observer O2 got 22 of 19" and no "O2" to
## be seen). A card names one of several by its number; on the board the line
## of a note stands there because the player tapped that very Observer; what
## is heard has the tag in both places.
func test_a_note_names_an_observer_as_the_player_can_see_it() -> void:
	var apart: LevelData = make_level({"collection_zones": [collector([6, 3], ["red"], 4), collector([6, 1], ["blue"], 3)]})
	var cases: Array = [
		["collector", {"zones": [_zone(4, 4), _zone(0, 3, 1)]}, _record(0),
			"One Observer got 0 of 3.", "This Observer got 0 of 3.", "Observer O2 got 0 of 3."],
		["too_many", {"zones": [_zone(5, 4), _zone(3, 3, 1)]}, _record(0),
			"One Observer got 5 of 4: one more than it asks.", "This Observer got 5 of 4: one more than it asks.", "Observer O1 got 5 of 4: one more than it asks."],
		["rejected", {}, _record(0, {"lost": 2, "losses": [_loss("rejected", 2, RED, [6, 1])]}),
			"Wave 1: one Observer turned away 2 Amplitude circle particles.", "Wave 1: the Observer turned away 2 Amplitude circle particles.", "Wave 1: Observer O2 turned away 2 Amplitude circle particles."],
	]
	for case: Array in cases:
		var attempt: Dictionary = _attempt([case[2]], case[1])
		var analysis: Dictionary = AttemptAnalysis.analyse(apart, attempt)
		var note: Dictionary = _note(apart, attempt, case[0])
		assert_eq(note["title"], case[3], "%s: on its card" % case[0])
		assert_true(str(note["what"]).begins_with(case[5]), "%s: the card, heard: %s" % [case[0], note["what"]])
		var found: bool = false
		for marker: Dictionary in analysis["markers"]:
			if str(marker["kind"]) == str(case[0]):
				found = true
				assert_eq(marker["title"], case[4], "%s: on the board, after a tap on it" % case[0])
				assert_eq(marker["text"], "Last try. " + str(case[5]), "%s: on the board, heard" % case[0])
		assert_true(found, "%s marks its Observer" % case[0])
	# The level's only one needs no telling apart, on the board either.
	for marker: Dictionary in AttemptAnalysis.analyse(make_level(), _attempt([_record(0)], {"zones": [_zone(0, 3)]}))["markers"]:
		assert_eq(marker["title"], "The Observer got 0 of 3.")


## The brief form a note has where the line over the board has room for one
## short line only (a phone at font scale 2.0; rule E3), for every kind that
## marks a cell. The player has just tapped that cell, so it need not be named.
func test_a_note_that_marks_a_cell_has_a_brief_form() -> void:
	var briefs: Dictionary = {
		"collector": "It got 0 of 3.", "collector/two": "It got 0 of 3.", "collector/apart": "It got 0 of 3.",
		"too_many": "It got 5 of 4.", "too_many/two": "It got 6 of 4.", "too_many/apart": "It got 6 of 4.",
		"wall": "Hit a Barrier.", "exit": "Missed everything.", "exit/one": "Missed everything.",
		"rejected": "Not its type.", "rejected/two": "Not its type.", "rejected/apart": "Not its type.",
		"timeout": "Went in a loop.", "cap": "A Kin keeps 9.", "cap/many": "A Kin keeps 9.",
		"half_combo": "One piece short.", "half_combo/two": "Two pieces short.",
	}
	var samples: Dictionary = _samples()
	for key: String in samples:
		var note: Dictionary = (samples[key] as Array)[0]
		if (note.get("cells", []) as Array).is_empty():
			assert_false(briefs.has(key), "%s marks no cell" % key)
			continue
		assert_true(briefs.has(key), "%s marks a cell, so it needs a brief form" % key)
		assert_eq(str(note.get("brief", "")), str(briefs.get(key, "")), key)
		assert_true(str(note.get("brief", "")).length() <= 18, "%s: one line of 320 px at font scale 2.0" % key)


func test_every_kind_has_a_plain_title() -> void:
	var samples: Dictionary = _samples()
	for key: String in samples:
		var sample: Array = samples[key]
		var note: Dictionary = sample[0]
		if note.is_empty():
			fail("%s: the sample gives no such note" % key)
			continue
		assert_eq(str(note.get("title", "")), str(sample[1]), key)
		if not str(sample[2]).is_empty():
			assert_eq(str(note.get("try", "")), str(sample[2]), key + ", its advice")
	# The combo the best play reaches needs a level with one: checked below.
	var covered: Dictionary = {"combo_missed": true}
	for key: String in samples:
		covered[key.get_slice("/", 0)] = true
	for kind: String in AttemptAnalysis.KINDS:
		assert_true(covered.has(kind), "a sample of every kind: %s" % kind)


func test_no_note_uses_a_word_only_the_code_knows() -> void:
	var samples: Dictionary = _samples()
	for key: String in samples:
		var note: Dictionary = (samples[key] as Array)[0]
		var title: String = str(note.get("title", ""))
		assert_true(title.length() <= TITLE_MAX, "%s: at most %d letters, has %d" % [key, TITLE_MAX, title.length()])
		assert_true(title.ends_with(".") and not title.contains(".."), "%s: a sentence: %s" % [key, title])
		for text: String in [title, str(note.get("try", "")), str(note.get("cost_text", ""))]:
			# A combo's own name ("Fragment-Gather-Resolve") is a name.
			var words: String = text
			for combo: Dictionary in GameTypes.COMBOS:
				words = words.replace(str(combo["name"]), "")
			for word: String in CODE_WORDS:
				assert_false(words.to_lower().contains(word), "%s: no '%s' in: %s" % [key, word, text])


func test_combo_the_best_play_reaches() -> void:
	for n: int in shipped_levels():
		var level: LevelData = LevelData.load_from_file(level_path(n))
		var reference: Dictionary = AttemptAnalysis.play_reference(level)
		for combo_id: String in reference["combo_ids"]:
			if level.required_combos.has(StringName(combo_id)) or level.stars_by_pieces:
				continue
			var note: Dictionary = _note(level, _won([_record(0)]), "combo_missed")
			assert_true(str(note.get("title", "")).begins_with("The combo ") and str(note["title"]).ends_with(" did not happen. The best play makes it."), str(note.get("title", "")))
			assert_true(str(note["try"]).begins_with("One particle has to pass ") and str(note["try"]).ends_with(", in that order."), str(note["try"]))
			return
	fail("no shipped level has a combo that is not required")


func test_the_spoken_sentence_adds_the_place() -> void:
	var note: Dictionary = (_samples()["exit"] as Array)[0]
	assert_eq(str(note["what"]), "Wave 2: 3 particles missed everything. Where: row 4, column 4.")
	assert_eq(str(note["place"]), "row 4, column 4")
	var short: Dictionary = (_samples()["collector"] as Array)[0]
	assert_eq(str(short["what"]), "The Observer got 0 of 3. Where: row 4, column 7. It takes only Amplitude circle.")
	var perfect: Dictionary = (_samples()["perfect"] as Array)[0]
	assert_eq(str(perfect["what"]), str(perfect["title"]), "a note without a cell has no place to add")


func test_what_a_note_cost_is_a_line_of_its_own() -> void:
	var samples: Dictionary = _samples()
	assert_eq(str((samples["collector"] as Array)[0]["cost_text"]), "This cost the win.")
	assert_eq((samples["collector"] as Array)[0]["costs"], AttemptAnalysis.COST_WIN)
	assert_eq(str((samples["exit"] as Array)[0]["cost_text"]), "", "points mean nothing on a try that was not won")
	assert_eq((samples["exit"] as Array)[0]["costs"], &"")
	var far: LevelData = make_level({"stars": {"1_star": 0, "2_star": 500, "3_star": 900}})
	assert_eq(str(_note(far, _won([_record(0, {"perfect": false, "lost": 1})]), "perfect")["cost_text"]), "About 100 points.", "450 points short of the next star")
	# A win 60 points short of its next star: a note worth more cost that star.
	var level: LevelData = _chaos_level()
	var near: Dictionary = _note(level, _won([_record(0)], {"entropy_enabled": true, "chaos": 50.0, "score": level.star_2 - 60}), "near_miss")
	assert_eq(str(near["cost_text"]), "This cost a star.")
	assert_eq(near["costs"], AttemptAnalysis.COST_STAR)


func test_the_board_gets_the_title() -> void:
	var level: LevelData = make_level()
	var analysis: Dictionary = AttemptAnalysis.analyse(level, _attempt([_record(0), _record(1, {"lost": 3, "losses": [_loss("exit", 3)]})]))
	var found: bool = false
	for marker: Dictionary in analysis["markers"]:
		if str(marker["kind"]) != "exit":
			continue
		found = true
		assert_eq(str(marker["title"]), "Wave 2: 3 particles missed everything.")
		assert_eq(str(marker["text"]), "Last try. Wave 2: 3 particles missed everything.")
	assert_true(found, "a marker for the exit")


## A sentence names no row and no column, so what happened in several places is
## ONE card, its waves, particles and places together: "Wave 3: 1 particle
## missed everything." stood twice under each other on level 35. The board
## keeps a mark for each place, with the sentence of that place.
func test_several_places_are_one_card() -> void:
	var level: LevelData = make_level()
	var analysis: Dictionary = AttemptAnalysis.analyse(level, _attempt([
		_record(0, {"lost": 1, "losses": [_loss("exit", 1, RED, [6, 1])]}),
		_record(1, {"lost": 4, "losses": [_loss("exit", 2, RED, [6, 1]), _loss("wall", 2, RED, [1, 1])]}),
		_record(2, {"lost": 3, "losses": [_loss("exit", 1, BLUE, [6, 5]), _loss("wall", 1, RED, [2, 1]), _loss("timeout", 1, RED, [3, 3])]}),
	]))
	var titles: Dictionary[String, Dictionary] = {}
	for mistake: Dictionary in analysis["mistakes"]:
		assert_false(titles.has(str(mistake["kind"])), "one card of the kind %s" % mistake["kind"])
		titles[str(mistake["kind"])] = mistake
	var exits: Dictionary = titles["exit"]
	assert_eq(str(exits["title"]), "Waves 1-3: 4 particles missed everything.")
	assert_eq(exits["turns"], [1, 2, 3])
	assert_eq(exits["cells"], [[6, 1], [6, 5]])
	assert_eq(int(exits["cost"]), 4 * GameTypes.POINTS_PER_DENSITY)
	assert_eq(str(exits["what"]), "Waves 1-3: 4 particles missed everything. Where: row 2, column 7 and row 6, column 7.")
	assert_eq(str((titles["wall"] as Dictionary)["title"]), "Waves 2-3: 3 particles hit a Barrier.")
	assert_eq(str((titles["timeout"] as Dictionary)["title"]), "Wave 3: 1 particle went round in a loop.")
	assert_eq(int(analysis["total"]), (analysis["mistakes"] as Array).size(), "the cards are counted, not the places")
	var marked: Array[String] = []
	for marker: Dictionary in analysis["markers"]:
		if str(marker["kind"]) == "exit":
			marked.append("%d %s %s" % [int(marker["turn"]), str(marker["cells"]), str(marker["title"])])
	marked.sort()
	assert_eq(marked, [
		"1 [[6, 1]] Waves 1-2: 3 particles missed everything.",
		"2 [[6, 1]] Waves 1-2: 3 particles missed everything.",
		"3 [[6, 5]] Wave 3: 1 particle missed everything.",
	] as Array[String], "a mark for each place")


func test_no_two_cards_of_a_real_try_say_the_same() -> void:
	var tries: int = 0
	for number: int in shipped_levels():
		var level: LevelData = LevelData.load_from_file(level_path(number))
		# Nothing placed, and the first wave's pieces of the stored solution
		# left where they are.
		for placed: bool in [false, true]:
			var session: GameSession = GameSession.create(level)
			if placed:
				session.apply_actions(level.solution_actions(0))
			while not session.is_finished:
				session.resolve_pulse()
				if not session.is_finished:
					session.begin_plan()
			if session.outcome == GameTypes.OUTCOME_WIN:
				continue
			tries += 1
			var said: Array[String] = []
			for mistake: Dictionary in AttemptAnalysis.analyse_session(session)["mistakes"]:
				# Without its numbers: "Wave 2: 2 particles ..." after
				# "Wave 1: 1 particle ..." says the same once more.
				var sentence: String = ""
				for word: String in str(mistake["title"]).replace("particles", "particle").split(" "):
					if str(mistake["kind"]) in ["collector", "too_many", "rejected"] or not word.trim_suffix(":").trim_suffix(".").replace("-", "").is_valid_int():
						sentence += word + " "
				assert_false(said.has(sentence.replace("Waves", "Wave")), "level %d: '%s' is said once" % [number, mistake["title"]])
				said.append(sentence.replace("Waves", "Wave"))
	assert_true(tries > 80, "%d real tries" % tries)


func test_nothing_stands_above_the_notes_of_a_try_that_was_not_won() -> void:
	assert_eq(AttemptAnalysis.star_line(false, 0, 0, 100, 200), "")
	assert_eq(str(AttemptAnalysis.analyse(make_level(), _attempt([_record(0)]))["star_line"]), "")


## The chaos advice names only the pieces the level gives: level 35, the first
## with a gauge, has Kins and Tides and nothing that raises chaos.
func test_chaos_advice_names_only_pieces_in_the_tray() -> void:
	var over: Dictionary = {"outcome": "overload", "chaos": 97.0, "entropy_enabled": true}
	var under: Dictionary = {"outcome": "stasis", "chaos": 3.0, "entropy_enabled": true}
	var kins: LevelData = _chaos_level({"adder": 2, "subtractor": 1, "multiplier": 0, "divider": 0})
	assert_eq(str(_note(kins, _attempt([_record(0, {"lost": 1})], over), "overload")["try"]), "Let fewer particles miss. Kin [+] and Tides [-] lower chaos.")
	assert_eq(str(_note(kins, _attempt([_record(0)], over), "overload")["try"]), "Kin [+] and Tides [-] lower chaos.", "nothing missed, so nothing is said about it")
	assert_eq(str(_note(kins, _attempt([_record(0)], under), "stasis")["try"]), "Use fewer Kin [+] and Tides [-]: they lower chaos.")
	var echo: LevelData = _chaos_level({"adder": 0, "subtractor": 0, "multiplier": 2, "divider": 0})
	assert_eq(str(_note(echo, _attempt([_record(0)], over), "overload")["try"]), "Echoes [*] raise chaos.")
	assert_eq(str(_note(echo, _attempt([_record(0)], under), "stasis")["try"]), "Use more Echoes [*]: they raise chaos.")


## What an Observer that got too few should hear depends on where its
## particles went.
func test_advice_for_an_observer_that_got_too_few() -> void:
	var level: LevelData = make_level()
	var missed: Dictionary = _attempt([_record(0, {"lost": 2, "losses": [_loss("exit", 2)]})], {"zones": [_zone(1, 3)]})
	assert_eq(str(_note(level, missed, "collector")["try"]), "It needs 2 more. Particles it takes, worth 2 together, went elsewhere: the other notes show where.")
	var capped: Dictionary = _attempt([_record(0, {"capped": [{"cell": [3, 3], "units": 2, "type": RED, "merges": 1}]})], {"zones": [_zone(9, 11)]})
	assert_eq(str(_note(level, capped, "collector")["try"]), "It needs 2 more. A Kin keeps at most 9, and 2 were lost there: let fewer particles meet at one Kin.")
	var any: LevelData = make_level({"collection_zones": [collector([6, 3], ["red", "blue", "green", "yellow"], 3)]})
	assert_eq(str(_note(any, _attempt([_record(0)], {"zones": [_zone(0, 3)]}), "collector")["try"]), "It needs 3 more: turn more particles toward it.")
