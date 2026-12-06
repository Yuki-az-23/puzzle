extends "res://tests/test_base.gd"
## audio_manager.gd, the atmosphere part (spec 15.13): the Reverb bus and how
## it follows the level's chaos, the C major <-> F major music buses, and the
## collect pluck / chords following the key that is heard.
##
## Like test_audio_manager.gd these run before the scene tree exists, so
## nothing is really played; the manager's clock is driven by hand.

const AudioManagerScript := preload("res://src/systems/audio_manager.gd")
const AudioSynth := preload("res://src/systems/audio_synth.gd")
const GameEventsScript := preload("res://src/autoload/game_events.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")
const EntropyMood := preload("res://src/systems/entropy_mood.gd")
const MusicKeyCycle := preload("res://src/systems/music_key_cycle.gd")

const C_PENTATONIC: Array[int] = [0, 2, 4, 7, 9]
const F_PENTATONIC: Array[int] = [0, 2, 5, 7, 9]


## Stands in for a GameSession: what the manager reads from level_started.
class FakeSession:
	extends RefCounted
	var entropy: EntropyManager = null
	var chaos: float = 50.0


## Stands in for a TurnResult.
class FakeResult:
	extends RefCounted
	var chaos_after: float = 50.0
	var perfect: bool = false


var _nodes: Array[Node] = []
var _events: Node = null


func after_each() -> void:
	for node: Node in _nodes:
		node.free()
	_nodes.clear()


func _make() -> AudioManagerScript:
	var audio: AudioManagerScript = AudioManagerScript.new()
	_nodes.append(audio)
	audio.auto_bind = false
	audio.clock_override_msec = 100000
	audio._ready()
	_events = GameEventsScript.new()
	_nodes.append(_events)
	audio.bind(_events)
	return audio


func _advance(audio: AudioManagerScript, msec: int) -> void:
	audio.clock_override_msec += msec
	audio._process(float(msec) / 1000.0)


func _bus_db(bus: StringName) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


# An entropy level like level 7: band 30-70, stasis 5, overload 95.
func _session(chaos: float) -> FakeSession:
	var session: FakeSession = FakeSession.new()
	var entropy: EntropyManager = EntropyManager.new()
	entropy.enabled = true
	entropy.equilibrium_min = 30.0
	entropy.equilibrium_max = 70.0
	entropy.stagnation_threshold = 5.0
	entropy.overload_threshold = 95.0
	entropy.chaos = chaos
	session.entropy = entropy
	session.chaos = chaos
	return session


func _start(audio: AudioManagerScript, session: FakeSession) -> void:
	_events.set(&"current_session", session)
	_events.emit_signal(&"level_started", session)


# Semitone class (0-11) of a pitch scale relative to C.
func _pitch_class(pitch: float) -> int:
	return posmod(roundi(12.0 * log(pitch) / log(2.0)), 12)


func _playing_audio(audio: AudioManagerScript) -> void:
	audio.synthesize_all()
	_advance(audio, 16)


# --- reverb ------------------------------------------------------------------

func test_reverb_bus_holds_one_reverb() -> void:
	var audio: AudioManagerScript = _make()
	var index: int = AudioServer.get_bus_index(&"Reverb")
	assert_true(index > 0, "the Reverb bus exists")
	var reverbs: int = 0
	for i: int in range(AudioServer.get_bus_effect_count(index)):
		if AudioServer.get_bus_effect(index, i) is AudioEffectReverb:
			reverbs += 1
			assert_true(AudioServer.is_bus_effect_enabled(index, i), "the reverb is on")
	assert_eq(reverbs, 1, "one reverb")
	assert_not_null(audio.get_reverb())
	# A second manager reuses it.
	_make()
	assert_eq(AudioServer.get_bus_effect_count(index), 1, "no second reverb")
	assert_eq(AudioServer.get_bus_volume_db(index), 0.0, "the reverb bus itself is not a volume control")


func test_neutral_mood_without_an_entropy_level() -> void:
	var audio: AudioManagerScript = _make()
	_advance(audio, 16)
	assert_eq(audio.get_mood_target(), 0.0, "no level: balanced")
	var plain: FakeSession = FakeSession.new()  # a level with "entropy": null
	_start(audio, plain)
	_advance(audio, 16)
	assert_eq(audio.get_mood_target(), 0.0, "level without entropy: balanced")
	var reverb: AudioEffectReverb = audio.get_reverb()
	assert_near(reverb.wet, EntropyMood.reverb_wet(0.0), "moderate reverb", 0.001)


func test_reverb_follows_chaos_and_glides() -> void:
	var audio: AudioManagerScript = _make()
	var reverb: AudioEffectReverb = audio.get_reverb()
	_start(audio, _session(50.0))
	_advance(audio, 16)
	var balanced_wet: float = reverb.wet

	# Chaos rises during the replay: the reverb gets wetter, step by step.
	_events.emit_signal(&"cascade_event", {"t": &"entropy", "chaos": 95.0})
	assert_near(audio.get_mood_target(), 1.0, "overload is p = 1", 0.0001)
	_advance(audio, 16)
	assert_true(reverb.wet > balanced_wet, "wetter towards chaos")
	assert_true(audio.get_mood_position() < 0.05, "it glides, it does not jump (%.3f)" % audio.get_mood_position())
	var last_wet: float = reverb.wet
	for i: int in range(200):
		_advance(audio, 16)
		assert_true(reverb.wet >= last_wet - 0.000001, "rises smoothly")
		last_wet = reverb.wet
	assert_near(audio.get_mood_position(), 1.0, "arrives", 0.0001)
	assert_near(reverb.wet, EntropyMood.reverb_wet(1.0), "washy in chaos", 0.0001)
	assert_near(reverb.room_size, EntropyMood.reverb_room(1.0), "wide room", 0.0001)
	assert_near(reverb.damping, EntropyMood.reverb_damping(1.0), "bright", 0.0001)

	# turn_finished carries chaos_after: into deep order, dry and tight.
	var result: FakeResult = FakeResult.new()
	result.chaos_after = 5.0
	_events.emit_signal(&"turn_finished", result)
	assert_near(audio.get_mood_target(), -1.0, "stasis is p = -1", 0.0001)
	for i: int in range(300):
		_advance(audio, 16)
	assert_near(audio.get_mood_position(), -1.0, "deep order", 0.0001)
	assert_near(reverb.wet, EntropyMood.reverb_wet(-1.0), "dry in order", 0.0001)
	assert_true(reverb.wet < balanced_wet and balanced_wet < EntropyMood.reverb_wet(1.0), "order < balance < chaos")
	assert_true(reverb.wet <= 0.3, "subtle at most")


func test_leaving_the_level_returns_to_neutral() -> void:
	var audio: AudioManagerScript = _make()
	_start(audio, _session(90.0))
	_advance(audio, 16)
	assert_true(audio.get_mood_target() > 0.5)
	_events.set(&"current_session", null)
	_advance(audio, 16)
	assert_eq(audio.get_mood_target(), 0.0, "back to the menu: neutral")


func test_mood_override_and_bad_values() -> void:
	var audio: AudioManagerScript = _make()
	audio.mood_override = 7.0
	assert_eq(audio.get_mood_target(), 1.0, "clamped")
	audio.mood_override = NAN
	_start(audio, _session(50.0))
	_events.emit_signal(&"cascade_event", {"t": &"entropy", "chaos": "lots"})
	_advance(audio, 16)
	assert_eq(audio.get_mood_target(), 0.0, "a bad event is ignored")


# --- the two keys --------------------------------------------------------------

func test_layers_sit_on_their_key_bus() -> void:
	var audio: AudioManagerScript = _make()
	for layer: StringName in AudioSynth.MUSIC_LAYERS:
		var player: AudioStreamPlayer = audio.get_node(NodePath(String(layer).to_pascal_case())) as AudioStreamPlayer
		assert_not_null(player, String(layer))
		var key: StringName = AudioSynth.MUSIC_LAYER_KEYS.get(layer, &"")
		var expected: StringName = &"Music"
		if key == &"C":
			expected = &"MusicC"
		elif key == &"F":
			expected = &"MusicF"
		assert_eq(player.bus, expected, String(layer))
	var keyed: Dictionary[StringName, int] = {&"C": 0, &"F": 0}
	for layer: StringName in AudioSynth.MUSIC_LAYERS:
		var key: StringName = AudioSynth.MUSIC_LAYER_KEYS.get(layer, &"")
		if keyed.has(key):
			keyed[key] += 1
	assert_true(keyed[&"C"] >= 2 and keyed[&"F"] >= 2, "both keys have their own layers")


## Audit A7: the MusicC / MusicF volumes are written only when their gains
## change (on the web each write crosses the JavaScript bridge), not on
## every frame; a crossfade still writes them as they move.
func test_key_bus_volumes_are_written_only_on_change() -> void:
	var audio: AudioManagerScript = _make()
	_advance(audio, 16)
	var writes: int = audio.key_bus_writes
	for i: int in range(120):
		_advance(audio, 16)
	assert_eq(audio.key_bus_writes, writes, "no music: two seconds of frames write nothing")
	assert_near(_bus_db(&"MusicC"), 0.0, "C still full", 0.001)
	_playing_audio(audio)
	var before: int = audio.key_bus_writes
	var changes: int = 0
	var last: Vector2 = Vector2(audio.key_cycle.gain_c(), audio.key_cycle.gain_f())
	for i: int in range(3000):
		_advance(audio, 50)
		var now: Vector2 = Vector2(audio.key_cycle.gain_c(), audio.key_cycle.gain_f())
		if now != last:
			changes += 1
		last = now
	assert_true(audio.key_bus_writes - before <= changes + 1, "one write per change of the gains (%d writes, %d changes)" % [audio.key_bus_writes - before, changes])
	assert_true(audio.key_bus_writes > before, "a crossfade writes")


func test_key_buses_crossfade_with_equal_power() -> void:
	var audio: AudioManagerScript = _make()
	_advance(audio, 16)
	assert_eq(audio.get_music_key(), &"C", "C while no music plays")
	assert_near(_bus_db(&"MusicC"), 0.0, "C full", 0.001)
	assert_true(_bus_db(&"MusicF") <= -79.0, "F silent")

	_playing_audio(audio)
	assert_true(audio.is_music_playing())
	var seen: Dictionary[StringName, bool] = {}
	var largest_step_db: float = 0.0
	var last_c: float = _bus_db(&"MusicC")
	for i: int in range(3000):  # 150 s at 20 fps: several key changes
		_advance(audio, 50)
		seen[audio.get_music_key()] = true
		var c: float = db_to_linear(_bus_db(&"MusicC"))
		var f: float = db_to_linear(_bus_db(&"MusicF"))
		assert_near(c * c + f * f, 1.0, "equal power", 0.01)
		if c > 0.05 and db_to_linear(last_c) > 0.05:
			largest_step_db = maxf(largest_step_db, absf(_bus_db(&"MusicC") - last_c))
		last_c = _bus_db(&"MusicC")
	assert_true(seen.has(&"C") and seen.has(&"F"), "the music flows between both keys")
	assert_true(audio.key_cycle.changes >= 2, "more than one change in 150 s (%d)" % audio.key_cycle.changes)
	assert_true(largest_step_db < 1.0, "no step in the crossfade (largest %.2f dB per frame)" % largest_step_db)

	audio.set_music_enabled(false)
	assert_eq(audio.get_music_key(), &"C", "back home when the music stops")


func test_chaos_biases_the_music_towards_f() -> void:
	var calm: AudioManagerScript = _make()
	_start(calm, _session(50.0))
	_playing_audio(calm)
	var calm_f: float = 0.0
	for i: int in range(2400):
		_advance(calm, 50)
		calm_f += calm.key_cycle.f_weight()
	var wild: AudioManagerScript = _make()
	_start(wild, _session(94.0))
	_playing_audio(wild)
	var wild_f: float = 0.0
	for i: int in range(2400):
		_advance(wild, 50)
		wild_f += wild.key_cycle.f_weight()
	assert_true(wild_f > calm_f, "more F in chaos (%.0f vs %.0f)" % [wild_f, calm_f])
	assert_true(calm_f > 0.0, "F is heard in equilibrium too")
	assert_true(wild_f < 2400.0, "C is heard in chaos too")


func test_collect_pluck_follows_the_key() -> void:
	for key: StringName in [&"C", &"F"]:
		var audio: AudioManagerScript = _make()
		_playing_audio(audio)
		if key == &"F":
			audio.key_cycle.stage = MusicKeyCycle.Stage.HOLD_F
			audio.key_cycle.stage_length = 1000.0
		assert_eq(audio.get_music_key(), key)
		var scale: Array[int] = F_PENTATONIC if key == &"F" else C_PENTATONIC
		for density: int in range(1, 10):
			var pitch: float = audio.collect_pitch(density)
			assert_true(scale.has(_pitch_class(pitch)), "density %d in %s: pitch class %d" % [density, key, _pitch_class(pitch)])
			# Through the event, the voice gets that pitch.
			audio.reset_rate_limits()
			_advance(audio, 400)
			_events.emit_signal(&"cascade_event", {"t": &"collect", "density": density})
			var played: bool = false
			for child: Node in audio.get_children():
				var player: AudioStreamPlayer = child as AudioStreamPlayer
				if player != null and player.bus == &"SFX" and player.stream == audio.get_stream(&"collect") and is_equal_approx(player.pitch_scale, pitch):
					played = true
			assert_true(played, "collect %d played at the %s pitch" % [density, key])
		assert_eq(audio.collect_pitch(0), audio.collect_pitch(1), "clamped below")
		assert_eq(audio.collect_pitch(99), audio.collect_pitch(9), "clamped above")


func test_chords_follow_the_key() -> void:
	var audio: AudioManagerScript = _make()
	_playing_audio(audio)
	for sfx: StringName in AudioManagerScript.KEYED_SOUNDS:
		assert_eq(audio.chord_pitch(sfx), 1.0, "%s in C" % sfx)
	audio.key_cycle.stage = MusicKeyCycle.Stage.HOLD_F
	audio.key_cycle.stage_length = 1000.0
	for sfx: StringName in AudioManagerScript.KEYED_SOUNDS:
		assert_near(audio.chord_pitch(sfx), pow(2.0, 5.0 / 12.0), "%s up a fourth in F" % sfx, 0.000001)
	assert_eq(audio.chord_pitch(&"place"), 1.0, "noises keep their pitch")
	audio.reset_rate_limits()
	_events.emit_signal(&"cascade_event", {"t": &"combo", "id": &"full_spectrum", "multiplier": 5})
	var found: bool = false
	for child: Node in audio.get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player != null and player.stream == audio.get_stream(&"combo_5"):
			found = is_equal_approx(player.pitch_scale, AudioManagerScript.KEY_F_PITCH)
	assert_true(found, "the combo chord is played in F")
	# The world's level-complete phrase is raised a fourth in F too.
	audio.reset_rate_limits()
	_events.emit_signal(&"level_finished", {"outcome": &"win", "near_miss_bonus": 0, "level_number": 23})
	# It sings, so in F it is its pre-rendered F variant at its own pitch
	# (notes a fourth up, formants kept), not the C phrase played faster.
	assert_eq(_player_pitch(audio, &"level_complete_5_f"), 1.0, "the World 5 phrase is played in F, as its F variant")
	assert_eq(_player_pitch(audio, &"level_complete_5"), -1.0, "not the C phrase sped up")
	assert_eq(audio.play_counts.get(&"level_complete_5", 0), 1, "counted under its own name")


func test_sung_sounds_use_their_f_variant() -> void:
	var audio: AudioManagerScript = _make()
	_playing_audio(audio)
	var result: FakeResult = FakeResult.new()
	result.perfect = true
	# In C: the perfect-turn chord as synthesised.
	_events.emit_signal(&"turn_finished", result)
	assert_eq(_player_pitch(audio, &"perfect_turn"), 1.0, "in C the C chord")
	assert_eq(_player_pitch(audio, &"perfect_turn_f"), -1.0)
	audio.reset_rate_limits()
	_advance(audio, 3000)
	# In F: the F variant, unscaled.
	audio.key_cycle.stage = MusicKeyCycle.Stage.HOLD_F
	audio.key_cycle.stage_length = 1000.0
	_events.emit_signal(&"turn_finished", result)
	assert_eq(_player_pitch(audio, &"perfect_turn_f"), 1.0, "in F the F variant at its own pitch")
	assert_eq(audio.play_counts.get(&"perfect_turn", 0), 2, "both plays count as perfect_turn")
	# The same rule for a direct call; other pitches still scale the C sound.
	audio.reset_rate_limits()
	_advance(audio, 3000)
	assert_true(audio.play_pitched(&"perfect_turn", 1.5))
	assert_eq(_player_pitch(audio, &"perfect_turn"), 1.5, "only the F transposition swaps in the variant")
	audio.reset_rate_limits()
	_advance(audio, 3000)
	assert_true(audio.play_pitched(&"combo_5", AudioManagerScript.KEY_F_PITCH))
	assert_near(_player_pitch(audio, &"combo_5"), AudioManagerScript.KEY_F_PITCH, "a chord without a voice is still pitch scaled")
	# The variants are part of the warm-up.
	for variant: StringName in AudioSynth.KEY_F_VARIANTS.values():
		assert_not_null(audio.get_stream(variant), String(variant))
	assert_true(audio.is_synthesis_finished())


# Pitch scale of the player now holding the stream of `sound`; -1 when none.
func _player_pitch(audio: AudioManagerScript, sound: StringName) -> float:
	var stream: AudioStreamWAV = audio.get_stream(sound)
	for child: Node in audio.get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player != null and player.bus == &"SFX" and player.stream == stream and stream != null:
			return player.pitch_scale
	return -1.0
