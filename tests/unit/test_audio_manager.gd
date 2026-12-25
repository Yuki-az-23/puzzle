extends "res://tests/test_base.gd"
## audio_manager.gd: the sound table, buses, volumes, rate limits, voice
## stealing, the GameEvents -> sound mapping, and music start-up.
##
## The unit tests run before the scene tree exists, so nothing is really
## played here: AudioManager skips the engine's play() outside the tree and
## does everything else. Every test drives the manager's clock by hand
## (clock_override_msec), so rate limits do not depend on how fast it runs.

const AudioManagerScript := preload("res://src/systems/audio_manager.gd")
const AudioSynth := preload("res://src/systems/audio_synth.gd")
const GameEventsScript := preload("res://src/autoload/game_events.gd")

const START_MSEC: int = 100000


## Stands in for SaveManager: get_value / set_value on a dictionary.
class FakeSave:
	extends Node
	var values: Dictionary = {}
	var writes: int = 0

	func get_value(section: String, key: String, default: Variant = null) -> Variant:
		return values.get("%s/%s" % [section, key], default)

	func set_value(section: String, key: String, value: Variant) -> void:
		values["%s/%s" % [section, key]] = value
		writes += 1


## Stands in for AudioInit.
class FakeAudioInit:
	extends Node
	signal audio_unlocked
	var audio_initialized: bool = false

	func unlock() -> void:
		audio_initialized = true
		audio_unlocked.emit()


var _nodes: Array[Node] = []
var _events: Node = null
var _master_mute: bool = false


func before_each() -> void:
	_master_mute = AudioServer.is_bus_mute(0)


func after_each() -> void:
	for node: Node in _nodes:
		node.free()
	_nodes.clear()
	AudioServer.set_bus_mute(0, _master_mute)


func _keep(node: Node) -> Node:
	_nodes.append(node)
	return node


# A manager that went through _ready() and is bound to a fresh GameEvents.
func _make(save: Node = null, audio_init: Node = null) -> AudioManagerScript:
	var audio: AudioManagerScript = AudioManagerScript.new()
	_keep(audio)
	audio.auto_bind = false
	audio.clock_override_msec = START_MSEC
	audio._ready()
	_events = _keep(GameEventsScript.new())
	audio.bind(_events, save, audio_init)
	return audio


func _plays(audio: AudioManagerScript, sfx: StringName) -> int:
	return audio.play_counts.get(sfx, 0)


func _skips(audio: AudioManagerScript, sfx: StringName) -> int:
	return audio.skip_counts.get(sfx, 0)


func _total_plays(audio: AudioManagerScript) -> int:
	var total: int = 0
	for sfx: StringName in audio.play_counts:
		total += audio.play_counts[sfx]
	return total


# Lets `msec` pass and runs one frame.
func _advance(audio: AudioManagerScript, msec: int) -> void:
	audio.clock_override_msec += msec
	audio._process(float(msec) / 1000.0)


# The first sound-effect player (the one a play() uses when no voice is busy).
func _first_player(audio: AudioManagerScript) -> AudioStreamPlayer:
	return audio.get_node(^"Sfx0") as AudioStreamPlayer


func _bus_db(bus: StringName) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


# --- table, buses ------------------------------------------------------------

func test_sound_table_matches_the_synth() -> void:
	var audio: AudioManagerScript = _make()
	var names: Array[StringName] = audio.get_sfx_names()
	assert_eq(names.size(), AudioSynth.SFX_NAMES.size())
	for sfx: StringName in AudioSynth.SFX_NAMES:
		assert_true(audio.has_sfx(sfx), "%s is playable" % sfx)
		assert_true(names.has(sfx), "%s is listed" % sfx)
	for sfx: StringName in names:
		var label: String = String(sfx)
		assert_true(AudioSynth.has_sound(sfx), "%s can be synthesised" % label)
		var spec: Array = AudioManagerScript.SOUNDS[sfx]
		assert_eq(spec.size(), 4, label)
		var gain_db: float = spec[0]
		var interval: int = spec[1]
		var voices: int = spec[3]
		assert_true(gain_db <= 0.0 and gain_db >= -40.0, "%s gain %.1f dB" % [label, gain_db])
		assert_true(interval >= 20, "%s cannot repeat within a few ms (%d ms)" % [label, interval])
		assert_true(voices >= 1 and voices <= AudioManagerScript.POOL_SIZE, label)
	for layer: StringName in AudioSynth.MUSIC_LAYERS:
		assert_true(AudioManagerScript.MUSIC_GAIN_DB.has(layer), String(layer))
		assert_false(audio.has_sfx(layer), "%s is music, not a sound effect" % layer)
	# The particle tick is the quietest and most rate-limited cascade sound.
	var move_spec: Array = AudioManagerScript.SOUNDS[&"move"]
	var collect_spec: Array = AudioManagerScript.SOUNDS[&"collect"]
	var move_gain: float = move_spec[0]
	var collect_gain: float = collect_spec[0]
	assert_true(move_gain <= collect_gain - 12.0, "the move tick is very quiet")


func test_buses_are_created_and_master_is_left_alone() -> void:
	for bus: StringName in [&"SFX", &"Music", &"Reverb", &"MusicC", &"MusicF"]:
		var existing: int = AudioServer.get_bus_index(bus)
		if existing > 0:
			AudioServer.remove_bus(existing)
	AudioServer.set_bus_mute(0, true)
	var master_db: float = AudioServer.get_bus_volume_db(0)

	var audio: AudioManagerScript = _make()
	# Spec 15.13: SFX and Music go through the Reverb bus to Master, and the
	# two music keys through Music. Every send goes to a bus on the left.
	var sends: Dictionary[StringName, StringName] = {
		&"Reverb": &"Master", &"SFX": &"Reverb", &"Music": &"Reverb",
		&"MusicC": &"Music", &"MusicF": &"Music",
	}
	for bus: StringName in sends:
		var index: int = AudioServer.get_bus_index(bus)
		assert_true(index > 0, "%s bus exists" % bus)
		assert_eq(AudioServer.get_bus_send(index), sends[bus], "%s sends to %s" % [bus, sends[bus]])
		assert_true(AudioServer.get_bus_index(sends[bus]) < index, "%s sends to a bus on its left" % bus)
		assert_false(AudioServer.is_bus_mute(index), "%s is not muted" % bus)
	var bus_count: int = AudioServer.bus_count

	# A second manager (or a second _ready) reuses the buses.
	_make()
	assert_eq(AudioServer.bus_count, bus_count, "no duplicate buses")

	audio.set_sfx_volume(0.0)
	audio.set_music_volume(0.0)
	audio.set_sfx_volume(1.0)
	audio.play(&"place")
	assert_true(AudioServer.is_bus_mute(0), "the Master mute still is what AudioInit set")
	AudioServer.set_bus_mute(0, false)
	audio.set_sfx_volume(0.0)
	audio.play(&"place")
	assert_false(AudioServer.is_bus_mute(0), "volume 0 does not mute Master")
	assert_near(AudioServer.get_bus_volume_db(0), master_db, "Master volume untouched")

	var sfx_players: int = 0
	var music_players: int = 0
	for child: Node in audio.get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player == null:
			continue
		if player.bus == &"SFX":
			sfx_players += 1
		elif player.bus in [&"Music", &"MusicC", &"MusicF"]:
			music_players += 1
	assert_eq(sfx_players, AudioManagerScript.POOL_SIZE)
	assert_eq(music_players, AudioSynth.MUSIC_LAYERS.size())


# --- play() ------------------------------------------------------------------

func test_play_starts_a_voice() -> void:
	var audio: AudioManagerScript = _make()
	assert_eq(audio.get_active_voice_count(), 0)
	audio.play(&"place")
	assert_eq(_plays(audio, &"place"), 1)
	assert_eq(audio.get_active_voice_count(), 1)
	var player: AudioStreamPlayer = _first_player(audio)
	assert_true(player.stream == audio.get_stream(&"place"), "the player holds the synthesised stream")
	assert_near(player.pitch_scale, 1.0)
	var spec: Array = AudioManagerScript.SOUNDS[&"place"]
	var gain_db: float = spec[0]
	assert_near(player.volume_db, gain_db, "table gain", 0.01)
	# The voice is free again once the sound is over.
	_advance(audio, int(audio.get_stream(&"place").get_length() * 1000.0) + 50)
	assert_eq(audio.get_active_voice_count(), 0)


func test_every_sound_plays() -> void:
	var audio: AudioManagerScript = _make()
	audio.synthesize_all()
	assert_true(audio.is_synthesis_finished())
	for sfx: StringName in audio.get_sfx_names():
		assert_true(audio.play_pitched(sfx), "%s started" % sfx)
		assert_eq(_plays(audio, sfx), 1, String(sfx))
		_advance(audio, 3000)
	assert_eq(audio.get_active_voice_count(), 0)


func test_unknown_sound_is_a_safe_warning() -> void:
	# A warning, not an error: expected_errors stays 0.
	var audio: AudioManagerScript = _make()
	audio.play(&"does_not_exist")
	audio.play(&"does_not_exist")
	audio.play(&"")
	audio.play(&"music_drone")
	assert_false(audio.play_pitched(&"does_not_exist", 2.0, 0.5))
	audio.play_delayed(&"does_not_exist", 0.1)
	_advance(audio, 200)
	assert_eq(_total_plays(audio), 0)
	assert_eq(audio.get_active_voice_count(), 0)
	assert_false(audio.has_sfx(&"does_not_exist"))
	assert_null(audio.get_stream(&"does_not_exist"))
	# The manager still works afterwards.
	audio.play(&"ui_press")
	assert_eq(_plays(audio, &"ui_press"), 1)


func test_play_before_ready_is_safe() -> void:
	var audio: AudioManagerScript = AudioManagerScript.new()
	_keep(audio)
	audio.play(&"place")
	audio.play(&"does_not_exist")
	assert_false(audio.play_pitched(&"collect", 1.5))
	audio.set_sfx_volume(0.5)
	assert_near(audio.get_sfx_volume(), 0.5)
	assert_eq(_total_plays(audio), 0)
	assert_false(audio.is_music_playing())


func test_extreme_pitch_and_volume_are_clamped() -> void:
	var audio: AudioManagerScript = _make()
	assert_true(audio.play_pitched(&"collect", 1000.0, 1000.0))
	var player: AudioStreamPlayer = _first_player(audio)
	assert_near(player.pitch_scale, 4.0)
	var spec: Array = AudioManagerScript.SOUNDS[&"collect"]
	var gain_db: float = spec[0]
	assert_true(player.volume_db <= gain_db + 6.1, "at most +6 dB (%.1f)" % player.volume_db)
	audio.reset_rate_limits()
	assert_true(audio.play_pitched(&"collect", 0.0, 0.0))
	assert_near(player.pitch_scale, 0.25)
	assert_true(player.volume_db >= -80.0 and player.volume_db < -40.0, "nearly silent, still finite")


# --- volumes -----------------------------------------------------------------

func test_volume_setters_clamp() -> void:
	var save: FakeSave = FakeSave.new()
	_keep(save)
	var audio: AudioManagerScript = _make(save)
	audio.set_sfx_volume(2.5)
	assert_near(audio.get_sfx_volume(), 1.0)
	assert_near(_bus_db(&"SFX"), 0.0, "full volume is 0 dB", 0.01)
	audio.set_sfx_volume(-3.0)
	assert_near(audio.get_sfx_volume(), 0.0)
	assert_true(_bus_db(&"SFX") <= -79.0, "volume 0 is silent")
	audio.set_sfx_volume(0.5)
	assert_near(audio.get_sfx_volume(), 0.5)
	assert_near(_bus_db(&"SFX"), linear_to_db(0.5), "half volume", 0.01)
	audio.set_sfx_volume(NAN)
	assert_near(audio.get_sfx_volume(), 0.5, "NaN is ignored")
	audio.set_sfx_volume(INF)
	assert_near(audio.get_sfx_volume(), 1.0)
	audio.set_sfx_volume(-INF)
	assert_near(audio.get_sfx_volume(), 0.0)

	audio.set_music_volume(7.0)
	assert_near(audio.get_music_volume(), 1.0)
	audio.set_music_volume(-0.1)
	assert_near(audio.get_music_volume(), 0.0)
	audio.set_music_volume(NAN)
	assert_near(audio.get_music_volume(), 0.0, "NaN is ignored")
	audio.set_music_volume(0.25)
	assert_near(audio.get_music_volume(), 0.25)

	# What was stored is the clamped value.
	assert_near(float(save.values["audio/sfx_volume"]), 0.0)
	assert_near(float(save.values["audio/music_volume"]), 0.25)
	var writes: int = save.writes
	audio.set_music_volume(0.25)
	assert_eq(save.writes, writes, "an unchanged value is not written again")


func test_volumes_are_restored_from_the_save() -> void:
	var save: FakeSave = FakeSave.new()
	_keep(save)
	save.values["audio/sfx_volume"] = 0.25
	save.values["audio/music_volume"] = 0.6
	var audio: AudioManagerScript = _make(save)
	assert_near(audio.get_sfx_volume(), 0.25)
	assert_near(audio.get_music_volume(), 0.6)
	assert_near(_bus_db(&"SFX"), linear_to_db(0.25), "applied to the bus", 0.01)
	assert_eq(save.writes, 0, "restoring does not write")

	# Damaged values fall back to the defaults or are clamped.
	save.values["audio/sfx_volume"] = "loud"
	save.values["audio/music_volume"] = 40
	audio.bind(_events, save)
	assert_near(audio.get_sfx_volume(), AudioManagerScript.DEFAULT_SFX_VOLUME)
	assert_near(audio.get_music_volume(), 1.0)
	save.values["audio/sfx_volume"] = NAN
	save.values["audio/music_volume"] = null
	audio.bind(_events, save)
	assert_near(audio.get_sfx_volume(), AudioManagerScript.DEFAULT_SFX_VOLUME)
	assert_near(audio.get_music_volume(), AudioManagerScript.DEFAULT_MUSIC_VOLUME)


func test_default_volumes() -> void:
	var save: FakeSave = FakeSave.new()
	_keep(save)
	var audio: AudioManagerScript = _make(save)
	assert_near(audio.get_sfx_volume(), AudioManagerScript.DEFAULT_SFX_VOLUME)
	assert_near(audio.get_music_volume(), AudioManagerScript.DEFAULT_MUSIC_VOLUME)
	assert_true(AudioManagerScript.DEFAULT_MUSIC_VOLUME <= 0.4, "music is quiet by default")
	assert_true(AudioManagerScript.DEFAULT_MUSIC_VOLUME < AudioManagerScript.DEFAULT_SFX_VOLUME)
	# Without a save node the setters still work.
	var bare: AudioManagerScript = _make()
	bare.set_sfx_volume(0.3)
	assert_near(bare.get_sfx_volume(), 0.3)


# --- rate limits, polyphony --------------------------------------------------

func test_repeats_within_the_interval_are_dropped() -> void:
	var audio: AudioManagerScript = _make()
	var spec: Array = AudioManagerScript.SOUNDS[&"move"]
	var interval: int = spec[1]
	assert_true(audio.play_pitched(&"move"))
	assert_false(audio.play_pitched(&"move"), "same millisecond")
	audio.clock_override_msec += interval - 1
	assert_false(audio.play_pitched(&"move"), "one millisecond too early")
	audio.clock_override_msec += 1
	assert_true(audio.play_pitched(&"move"), "the interval has passed")
	assert_eq(_plays(audio, &"move"), 2)
	assert_eq(_skips(audio, &"move"), 2)
	# Another sound is not held back by it.
	assert_true(audio.play_pitched(&"collect"))
	# reset_rate_limits() forgets everything.
	audio.reset_rate_limits()
	assert_eq(audio.get_active_voice_count(), 0)
	assert_true(audio.play_pitched(&"move"))


# The voices that started in the current millisecond, as mix instructions.
func _started_now(audio: AudioManagerScript) -> Array[Dictionary]:
	var started: Array[Dictionary] = []
	var now: int = audio.clock_override_msec
	for i: int in range(AudioManagerScript.POOL_SIZE):
		if audio._voice_start[i] != now or audio._voice_end[i] <= now:
			continue
		var player: AudioStreamPlayer = audio.get_node("Sfx%d" % i) as AudioStreamPlayer
		started.append({
			"at": now, "stream": player.stream, "pitch": player.pitch_scale,
			"gain": db_to_linear(player.volume_db),
		})
	return started


# Mixes the recorded voices the way the SFX bus would (every voice rings out
# to its end, also one that was stolen: the real mix is never louder).
# Returns the peak of the sum, where 1.0 is full scale.
func _mixed_peak(plays: Array[Dictionary], from_msec: int, length_msec: int) -> float:
	var rate: int = AudioSynth.SFX_RATE
	var mix: PackedFloat32Array = PackedFloat32Array()
	mix.resize(length_msec * rate / 1000)
	var decoded: Dictionary = {}
	for play: Dictionary in plays:
		var stream: AudioStreamWAV = play["stream"]
		if not decoded.has(stream):
			decoded[stream] = AudioSynth.decode(stream)
		var samples: PackedFloat32Array = decoded[stream]
		var at: int = play["at"]
		var pitch: float = play["pitch"]
		var gain: float = play["gain"]
		var start: int = (at - from_msec) * rate / 1000
		var count: int = mini(int(float(samples.size()) / pitch), mix.size() - start)
		for j: int in range(count):
			mix[start + j] += samples[int(float(j) * pitch)] * gain
	var peak: float = 0.0
	for value: float in mix:
		peak = maxf(peak, absf(value))
	return peak


func test_a_thirty_particle_cascade_does_not_clip() -> void:
	var audio: AudioManagerScript = _make()
	audio.synthesize_all()
	audio.set_sfx_volume(1.0)
	var began: int = audio.clock_override_msec
	var plays: Array[Dictionary] = []
	var most_voices: int = 0
	var steps: int = 14
	# A busy cascade, one step every 60 ms: in each step 30 particles move,
	# 10 are collected (every density, half of them refined), 5 are lost and
	# 5 operators act; chords and warnings land on top of it.
	for step: int in range(steps):
		for id: int in range(30):
			_events.emit_signal(&"cascade_event", {"t": &"move", "id": id, "from": Vector2i(id, 0), "to": Vector2i(id, 1), "path": [Vector2i(id, 1)]})
		for id: int in range(10):
			var density: int = (id + step) % 9 + 1
			_events.emit_signal(&"cascade_event", {"t": &"collect", "id": id, "pos": Vector2i(6, 3), "zone_index": 0, "points": 10 * density, "density": density, "refined": id % 2 == 0, "type": RED})
		for id: int in range(5):
			_events.emit_signal(&"cascade_event", {"t": &"lost", "id": 20 + id, "pos": Vector2i(7, id), "reason": &"exit"})
		var kinds: Array[StringName] = [&"duplicate", &"merge", &"collapse", &"fragment", &"shatter"]
		for id: int in range(5):
			var kind: StringName = kinds[(id + step) % kinds.size()]
			_events.emit_signal(&"cascade_event", {
				"t": &"operate", "pos": Vector2i(id, 3), "op": MULTIPLIER, "dir": RIGHT, "kind": kind,
				"inputs": [id], "removed": [id], "outputs": [{"id": 40, "type": RED, "density": 6, "state": DENSE}],
				"actions": [{"kind": kind, "inputs": [id], "outputs": [40, 41, 42]}],
			})
		if step % 4 == 1:
			_events.emit_signal(&"cascade_event", {"t": &"combo", "name": "Full Spectrum", "id": &"full_spectrum", "multiplier": 5, "bonus": 400, "pos": Vector2i(2, 3)})
		if step % 4 == 3:
			_events.emit_signal(&"cascade_event", {"t": &"combo", "name": "Perfect Loop", "id": &"perfect_loop", "multiplier": 2, "bonus": 50, "pos": Vector2i(2, 3)})
		_events.emit_signal(&"cascade_event", {"t": &"entropy", "chaos": 90.0 if step >= 6 else 50.0})
		if step == steps - 1:
			var result: TurnResult = TurnResult.new()
			result.perfect = true
			_events.emit_signal(&"turn_finished", result)
			_events.emit_signal(&"level_finished", {"outcome": &"win", "near_miss_bonus": 0})
		plays.append_array(_started_now(audio))
		most_voices = maxi(most_voices, audio.get_active_voice_count())
		_advance(audio, 60)
	# The level-complete phrase waits for the perfect-turn chord.
	for i: int in range(20):
		plays.append_array(_started_now(audio))
		_advance(audio, 50)

	var events_sent: int = steps * 51
	var peak: float = _mixed_peak(plays, began, audio.clock_override_msec - began + 2500)
	print("       cascade burst: %d events -> %d sounds, at most %d voices at once, peak of the mix %.2f (1.0 = full scale)" % [
		events_sent, _total_plays(audio), most_voices, peak,
	])
	# A sound whose player was taken by a more important one in the very same
	# millisecond never sounded, so it is not in the mix.
	assert_true(plays.size() <= _total_plays(audio) and plays.size() >= _total_plays(audio) / 2,
			"%d of %d started sounds were mixed" % [plays.size(), _total_plays(audio)])
	# With every player busy the tick is the first thing to go.
	assert_true(_plays(audio, &"move") >= 1 and _plays(audio, &"move") <= steps, "at most one tick per step (%d)" % _plays(audio, &"move"))
	assert_true(_skips(audio, &"move") >= 300, "most ticks are dropped")
	var collects: int = _plays(audio, &"collect") + _plays(audio, &"collect_refined")
	assert_true(collects >= steps and collects <= steps * 2, "collects are heard every step (%d)" % collects)
	assert_eq(_plays(audio, &"combo_5"), 4)
	assert_eq(_plays(audio, &"overload_warning"), 1)
	assert_eq(_plays(audio, &"perfect_turn"), 1)
	assert_eq(_plays(audio, &"level_complete"), 1)
	assert_true(most_voices <= AudioManagerScript.POOL_SIZE)
	assert_true(_total_plays(audio) <= events_sent / 6, "%d sounds for %d events" % [_total_plays(audio), events_sent])
	assert_true(peak > 0.2, "the cascade is audible (peak %.2f)" % peak)
	assert_true(peak < 1.0, "the mix stays under full scale at full volume (peak %.2f)" % peak)


func test_voice_limit_restarts_the_oldest_voice_of_a_sound() -> void:
	var audio: AudioManagerScript = _make()
	var spec: Array = AudioManagerScript.SOUNDS[&"collect"]
	var interval: int = spec[1]
	var max_voices: int = spec[3]
	for i: int in range(max_voices + 2):
		assert_true(audio.play_pitched(&"collect", 1.0 + 0.1 * float(i)))
		audio.clock_override_msec += interval
	assert_eq(audio.get_active_voice_count(), max_voices, "never more than its voice limit")
	# The first player was the oldest: it now carries a later play.
	assert_true(_first_player(audio).pitch_scale > 1.25, "the oldest voice was restarted")


func test_full_pool_steals_the_least_important_voice() -> void:
	var audio: AudioManagerScript = _make()
	audio.synthesize_all()
	# Fill all players but one with long sounds of priority 7 and higher (the
	# two short chords twice, a rate-limit interval apart).
	var fillers: Array[StringName] = [
		&"combo_2", &"combo_3", &"", &"combo_2", &"combo_3", &"combo_5", &"perfect_turn",
		&"near_miss", &"overload_warning", &"stasis_warning", &"level_complete", &"level_failed",
	]
	for sfx: StringName in fillers:
		if sfx == &"":
			audio.clock_override_msec += 130
			continue
		assert_true(audio.play_pitched(sfx), "%s started" % sfx)
	assert_eq(audio.get_active_voice_count(), AudioManagerScript.POOL_SIZE - 1)
	# One player is left: a quiet tick takes it.
	assert_true(audio.play_pitched(&"move"))
	assert_eq(audio.get_active_voice_count(), AudioManagerScript.POOL_SIZE, "the pool is full")
	audio.clock_override_msec += 1
	# A more important sound steals the tick's player...
	assert_true(audio.play_pitched(&"collect"), "collect steals the tick")
	assert_eq(audio.get_active_voice_count(), AudioManagerScript.POOL_SIZE)
	var holders: int = 0
	for child: Node in audio.get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player != null and player.stream == audio.get_stream(&"move"):
			holders += 1
	assert_eq(holders, 0, "no player holds the tick any more")
	# ...and a sound less important than everything playing is dropped.
	assert_false(audio.play_pitched(&"ui_focus"), "nothing to steal from")
	assert_eq(_skips(audio, &"ui_focus"), 1)
	assert_false(audio.play_pitched(&"spawn"))
	# Equal priority steals the oldest equal voice.
	assert_true(audio.play_pitched(&"collect_refined"))
	assert_eq(audio.get_active_voice_count(), AudioManagerScript.POOL_SIZE)


func test_busy_mix_is_turned_down() -> void:
	var audio: AudioManagerScript = _make()
	audio.synthesize_all()
	var spec: Array = AudioManagerScript.SOUNDS[&"merge"]
	var gain_db: float = spec[0]
	for sfx: StringName in [&"combo_5", &"perfect_turn", &"level_complete", &"near_miss", &"level_failed", &"stasis_warning"]:
		audio.play_pitched(sfx)
	assert_eq(audio.get_active_voice_count(), 6)
	audio.play_pitched(&"merge")
	var merge_player: AudioStreamPlayer = null
	for child: Node in audio.get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player != null and player.stream == audio.get_stream(&"merge"):
			merge_player = player
	assert_not_null(merge_player)
	var expected: float = gain_db + AudioManagerScript.DUCK_DB_PER_VOICE * float(6 - AudioManagerScript.DUCK_FREE_VOICES)
	assert_near(merge_player.volume_db, expected, "ducked by the voices already playing", 0.01)
	assert_true(merge_player.volume_db >= gain_db + AudioManagerScript.DUCK_FLOOR_DB - 0.01)


# --- GameEvents --------------------------------------------------------------

func test_player_actions_map_to_sounds() -> void:
	var audio: AudioManagerScript = _make()
	_events.emit_signal(&"operator_placed", MULTIPLIER, Vector2i(2, 3))
	assert_eq(_plays(audio, &"place"), 1)
	assert_near(_first_player(audio).pitch_scale, AudioManagerScript.PLACE_PITCHES[MULTIPLIER], "pitch by operator type")
	_events.emit_signal(&"operator_rotated", Vector2i(2, 3))
	assert_eq(_plays(audio, &"rotate"), 1)
	_events.emit_signal(&"operator_removed", Vector2i(2, 3))
	assert_eq(_plays(audio, &"remove"), 1)
	_events.emit_signal(&"placement_rejected", Vector2i(0, 3))
	assert_eq(_plays(audio, &"reject"), 1)
	_events.emit_signal(&"pulse_started", 0)
	assert_eq(_plays(audio, &"pulse"), 1)
	_events.emit_signal(&"ui_pressed")
	assert_eq(_plays(audio, &"ui_press"), 1)
	_events.emit_signal(&"ui_focus_moved")
	assert_eq(_plays(audio, &"ui_focus"), 1)
	# Signals this class has no sound for are simply not connected.
	_events.emit_signal(&"navigate", &"title", {})
	_events.emit_signal(&"announce", "Level 1")
	assert_eq(_total_plays(audio), 7)
	# An operator type outside the table still gives the thud.
	audio.reset_rate_limits()
	_events.emit_signal(&"operator_placed", 99, Vector2i(1, 1))
	assert_eq(_plays(audio, &"place"), 2)
	assert_near(_first_player(audio).pitch_scale, 1.0)


func test_replaying_a_real_turn() -> void:
	# Three red density 1 -> Adder -> Subtractor -> collector: a merge, a
	# refine, the Perfect Loop combo and one refined particle collected.
	var session: GameSession = make_session({
		"sources": [source([0, 3], "red", "right", [3])],
		"collection_zones": [collector([6, 3], ["red"], 3)],
		"entropy": entropy_dict(),
	})
	var audio: AudioManagerScript = _make()
	_events.set(&"current_session", session)
	_events.emit_signal(&"level_started", session)
	assert_true(session.place_operator(ADDER, Vector2i(2, 3), RIGHT))
	_events.emit_signal(&"operator_placed", ADDER, Vector2i(2, 3))
	_advance(audio, 300)
	assert_true(session.place_operator(SUBTRACTOR, Vector2i(4, 3), RIGHT))
	_events.emit_signal(&"operator_placed", SUBTRACTOR, Vector2i(4, 3))
	_advance(audio, 300)

	_events.emit_signal(&"pulse_started", session.turn_index)
	var result: TurnResult = session.resolve_pulse()
	assert_not_null(result)
	var event_count: int = 0
	for step: Variant in result.steps:
		var events: Array = step
		for event: Dictionary in events:
			_events.emit_signal(&"cascade_event", event)
			event_count += 1
		_advance(audio, 250)
	assert_true(event_count >= 10, "%d events replayed" % event_count)
	assert_eq(_plays(audio, &"place"), 2)
	assert_eq(_plays(audio, &"pulse"), 1)
	assert_eq(_plays(audio, &"spawn"), 1, "three spawns in one step give one sound")
	assert_eq(_skips(audio, &"spawn"), 2)
	assert_true(_plays(audio, &"move") >= 3, "a tick on the steps where something moved")
	assert_eq(_plays(audio, &"merge"), 1)
	assert_eq(_plays(audio, &"refine"), 1)
	assert_eq(_plays(audio, &"combo_2"), 1, "Perfect Loop")
	assert_eq(_plays(audio, &"collect_refined"), 1)
	assert_eq(_plays(audio, &"collect"), 0)
	assert_eq(_plays(audio, &"lost"), 0)
	assert_eq(_plays(audio, &"overload_warning") + _plays(audio, &"stasis_warning"), 0, "chaos stayed in the middle")

	assert_true(result.perfect)
	_events.emit_signal(&"turn_finished", result)
	assert_eq(_plays(audio, &"perfect_turn"), 1)
	assert_eq(session.outcome, GameTypes.OUTCOME_WIN)
	_events.emit_signal(&"level_finished", session.get_summary())
	assert_eq(_plays(audio, &"level_complete_1"), 0, "waits for the perfect-turn chord")
	_advance(audio, 800)
	assert_eq(_plays(audio, &"level_complete_1"), 1, "level 1: the World 1 phrase")
	assert_eq(_plays(audio, &"level_complete"), 0)
	assert_eq(_plays(audio, &"level_failed"), 0)


func test_operate_kinds_map_to_sounds() -> void:
	var audio: AudioManagerScript = _make()
	var expected: Dictionary = {
		&"pass": &"pass", &"merge": &"merge", &"shatter": &"shatter", &"refine": &"refine",
		&"collapse": &"collapse", &"duplicate": &"duplicate", &"fragment": &"fragment",
	}
	for kind: StringName in expected:
		var sound: StringName = expected[kind]
		_events.emit_signal(&"cascade_event", {
			"t": &"operate", "pos": Vector2i(2, 3), "op": ADDER, "dir": RIGHT, "kind": kind,
			"inputs": [1], "removed": [], "outputs": [{"id": 1, "type": RED, "density": 3, "state": DENSE, "pos": Vector2i(2, 3), "dir": RIGHT, "chain": [ADDER], "speed": 1, "source_index": 0}],
			"actions": [{"kind": kind, "inputs": [1], "outputs": [1]}],
		})
		assert_eq(_plays(audio, sound), 1, "%s -> %s" % [kind, sound])
		_advance(audio, 1000)
	assert_eq(_total_plays(audio), expected.size())

	# Three copies from a Multiplier: the three-ping version.
	_events.emit_signal(&"cascade_event", {
		"t": &"operate", "pos": Vector2i(2, 3), "op": MULTIPLIER, "dir": RIGHT, "kind": &"duplicate",
		"inputs": [1], "removed": [1], "outputs": [],
		"actions": [{"kind": &"duplicate", "inputs": [1], "outputs": [2, 3, 4]}],
	})
	assert_eq(_plays(audio, &"duplicate_triple"), 1)
	assert_eq(_plays(audio, &"duplicate"), 1)
	_advance(audio, 1000)

	# Only the dominant "kind", no action list.
	_events.emit_signal(&"cascade_event", {"t": &"operate", "kind": &"collapse"})
	assert_eq(_plays(audio, &"collapse"), 2)
	_advance(audio, 1000)

	# A Subtractor that collapses one group and shatters another: both sounds,
	# and never more than two for one operator.
	_events.emit_signal(&"cascade_event", {
		"t": &"operate", "pos": Vector2i(4, 3), "op": SUBTRACTOR, "dir": RIGHT, "kind": &"collapse",
		"inputs": [1, 2, 3], "removed": [2], "outputs": [],
		"actions": [
			{"kind": &"shatter", "inputs": [2], "outputs": []},
			{"kind": &"refine", "inputs": [3], "outputs": [3]},
			{"kind": &"collapse", "inputs": [1], "outputs": [1]},
		],
	})
	assert_eq(_plays(audio, &"collapse"), 3, "the dominant kind is played")
	assert_eq(_plays(audio, &"shatter"), 2)
	assert_eq(_plays(audio, &"refine"), 1, "the third kind is left out")


func test_merge_pitch_rises_with_the_merged_density() -> void:
	var audio: AudioManagerScript = _make()
	var last_pitch: float = 0.0
	for density: int in [2, 4, 6, 9]:
		audio.reset_rate_limits()
		_events.emit_signal(&"cascade_event", {
			"t": &"operate", "kind": &"merge",
			"outputs": [{"id": 9, "type": RED, "density": density, "state": DENSE}],
			"actions": [{"kind": &"merge", "inputs": [1, 2], "outputs": [9], "discarded": 0}],
		})
		var pitch: float = _first_player(audio).pitch_scale
		assert_true(pitch > last_pitch, "density %d: pitch %.2f" % [density, pitch])
		last_pitch = pitch
	assert_eq(_plays(audio, &"merge"), 4)


func test_collect_pitch_rises_with_density() -> void:
	var audio: AudioManagerScript = _make()
	var last_pitch: float = 0.0
	for density: int in range(1, 10):
		audio.reset_rate_limits()
		_events.emit_signal(&"cascade_event", {
			"t": &"collect", "id": 1, "pos": Vector2i(6, 3), "zone_index": 0,
			"points": density * 10, "density": density, "refined": false, "type": BLUE,
		})
		var pitch: float = _first_player(audio).pitch_scale
		assert_true(pitch > last_pitch, "density %d: pitch %.3f" % [density, pitch])
		last_pitch = pitch
	assert_eq(_plays(audio, &"collect"), 9)
	assert_near(_first_player(audio).pitch_scale, pow(2.0, 19.0 / 12.0), "density 9 is an octave and a fifth up", 0.001)
	# Out-of-range densities are clamped, not errors.
	for density: int in [0, -4, 50]:
		audio.reset_rate_limits()
		_events.emit_signal(&"cascade_event", {"t": &"collect", "density": density, "refined": true})
	assert_eq(_plays(audio, &"collect_refined"), 3)
	assert_near(_first_player(audio).pitch_scale, pow(2.0, 19.0 / 12.0), "", 0.001)


func test_combo_chords_escalate() -> void:
	var audio: AudioManagerScript = _make()
	var expected: Dictionary = {
		&"perfect_loop": &"combo_2", &"quantum_collapse": &"combo_2",
		&"fragment_gather_resolve": &"combo_3", &"full_spectrum": &"combo_5",
	}
	var plays_before: int = 0
	for combo: Dictionary in GameTypes.COMBOS:
		var combo_id: StringName = combo["id"]
		assert_true(expected.has(combo_id), "combo %s has a chord" % combo_id)
		var sound: StringName = expected[combo_id]
		plays_before = _plays(audio, sound)
		_events.emit_signal(&"cascade_event", {
			"t": &"combo", "name": combo["name"], "id": combo_id,
			"multiplier": combo["multiplier"], "bonus": combo["bonus"], "pos": Vector2i(4, 3),
		})
		assert_eq(_plays(audio, sound), plays_before + 1, "%s -> %s" % [combo_id, sound])
		_advance(audio, 2000)
	# More notes and a longer chord for the bigger combos.
	var two: float = audio.get_stream(&"combo_2").get_length()
	var three: float = audio.get_stream(&"combo_3").get_length()
	var five: float = audio.get_stream(&"combo_5").get_length()
	assert_true(two < three and three < five, "chord lengths %.2f < %.2f < %.2f" % [two, three, five])
	# A combo this class does not know is chosen by its multiplier.
	_events.emit_signal(&"cascade_event", {"t": &"combo", "id": &"future_combo", "multiplier": 5})
	assert_eq(_plays(audio, &"combo_5"), 2)
	_advance(audio, 2000)
	_events.emit_signal(&"cascade_event", {"t": &"combo", "id": &"future_combo", "multiplier": 3})
	assert_eq(_plays(audio, &"combo_3"), 2)
	_advance(audio, 2000)
	_events.emit_signal(&"cascade_event", {"t": &"combo"})
	assert_eq(_plays(audio, &"combo_2"), 3)


func test_spawn_move_and_lost() -> void:
	var audio: AudioManagerScript = _make()
	_events.emit_signal(&"cascade_event", {"t": &"spawn", "id": 1, "type": RED, "density": 1, "state": DRIFTING, "pos": Vector2i(0, 3), "dir": RIGHT, "source_index": 0})
	_events.emit_signal(&"cascade_event", {"t": &"move", "id": 1, "from": Vector2i(0, 3), "to": Vector2i(1, 3), "path": [Vector2i(1, 3)]})
	for reason: StringName in [&"exit", &"wall", &"rejected", &"timeout"]:
		_advance(audio, 500)
		_events.emit_signal(&"cascade_event", {"t": &"lost", "id": 1, "pos": Vector2i(7, 3), "reason": reason})
	assert_eq(_plays(audio, &"spawn"), 1)
	assert_eq(_plays(audio, &"move"), 1)
	assert_eq(_plays(audio, &"lost"), 4)


func test_chaos_warnings_sound_once_per_approach() -> void:
	var audio: AudioManagerScript = _make()
	# No session: the default thresholds (5 and 95) with a margin of 10.
	for chaos: float in [50.0, 70.0, 84.9]:
		_events.emit_signal(&"cascade_event", {"t": &"entropy", "chaos": chaos})
	assert_eq(_plays(audio, &"overload_warning"), 0)
	for chaos: float in [85.0, 88.0, 93.0]:
		_advance(audio, 2000)
		_events.emit_signal(&"cascade_event", {"t": &"entropy", "chaos": chaos})
	assert_eq(_plays(audio, &"overload_warning"), 1, "once while it stays in the band")
	_advance(audio, 2000)
	_events.emit_signal(&"cascade_event", {"t": &"entropy", "chaos": 60.0})
	_events.emit_signal(&"cascade_event", {"t": &"entropy", "chaos": 90})
	assert_eq(_plays(audio, &"overload_warning"), 2, "again after it left and came back")
	_advance(audio, 2000)
	_events.emit_signal(&"cascade_event", {"t": &"entropy", "chaos": 15.0})
	_events.emit_signal(&"cascade_event", {"t": &"entropy", "chaos": 9.0})
	assert_eq(_plays(audio, &"stasis_warning"), 1)

	# A level with its own thresholds: overload at 80 warns from 70.
	var session: GameSession = make_session({"entropy": entropy_dict({"overload_threshold": 80, "stagnation_threshold": 20, "equilibrium_min": 40, "equilibrium_max": 60})})
	_events.set(&"current_session", session)
	_events.emit_signal(&"level_started", session)
	_advance(audio, 2000)
	_events.emit_signal(&"cascade_event", {"t": &"entropy", "chaos": 50.0})
	_events.emit_signal(&"cascade_event", {"t": &"entropy", "chaos": 71.0})
	assert_eq(_plays(audio, &"overload_warning"), 3)
	_advance(audio, 2000)
	_events.emit_signal(&"cascade_event", {"t": &"entropy", "chaos": 29.0})
	assert_eq(_plays(audio, &"stasis_warning"), 2)


## Audit A4: a skip emits the rest of the replay in one frame, each event
## marked "skipped": true. None of them plays a sound (no cluster); the
## chaos they carry still moves the mood and the warning state, quietly.
func test_a_skipped_burst_is_quiet() -> void:
	var audio: AudioManagerScript = _make()
	var burst: Array[Dictionary] = [
		{"t": &"spawn", "id": 1, "type": RED, "density": 1, "state": DRIFTING, "pos": Vector2i(0, 3), "dir": RIGHT, "source_index": 0},
		{"t": &"move", "id": 1, "from": Vector2i(0, 3), "to": Vector2i(1, 3), "path": [Vector2i(1, 3)]},
		{"t": &"collect", "id": 1, "pos": Vector2i(1, 3), "density": 3},
		{"t": &"lost", "id": 2, "pos": Vector2i(7, 3), "reason": &"exit"},
		{"t": &"combo", "name": &"perfect_loop"},
		{"t": &"entropy", "chaos": 90.0},
	]
	for event: Dictionary in burst:
		_events.emit_signal(&"cascade_event", event.merged({"skipped": true}))
	assert_eq(_total_plays(audio), 0, "a skipped burst plays nothing")
	_advance(audio, 2000)
	_events.emit_signal(&"cascade_event", {"t": &"entropy", "chaos": 92.0})
	assert_eq(_plays(audio, &"overload_warning"), 0, "the skipped chaos set the warning state: no late warning in the same band")
	_events.emit_signal(&"cascade_event", {"t": &"spawn", "id": 3, "type": RED, "density": 1, "state": DRIFTING, "pos": Vector2i(0, 3), "dir": RIGHT, "source_index": 0})
	assert_eq(_plays(audio, &"spawn"), 1, "an unmarked event plays as before")


func test_turn_finished() -> void:
	var audio: AudioManagerScript = _make()
	var plain: TurnResult = TurnResult.new()
	plain.perfect = false
	_events.emit_signal(&"turn_finished", plain)
	assert_eq(_plays(audio, &"perfect_turn"), 0)
	var perfect: TurnResult = TurnResult.new()
	perfect.perfect = true
	perfect.perfect_bonus = 100
	_events.emit_signal(&"turn_finished", perfect)
	assert_eq(_plays(audio, &"perfect_turn"), 1)
	_events.emit_signal(&"turn_finished", null)
	_events.emit_signal(&"turn_finished", RefCounted.new())
	assert_eq(_plays(audio, &"perfect_turn"), 1)


func test_level_finished_outcomes() -> void:
	var audio: AudioManagerScript = _make()
	var session: GameSession = make_session()
	var summary: Dictionary = session.get_summary()

	summary["outcome"] = GameTypes.OUTCOME_WIN
	summary["near_miss_bonus"] = 0
	_events.emit_signal(&"level_finished", summary)
	assert_eq(_plays(audio, &"level_complete_1"), 1, "at once when no chord is in the way")
	assert_eq(_plays(audio, &"near_miss"), 0)
	_advance(audio, 5000)

	summary["near_miss_bonus"] = GameTypes.NEAR_MISS_BONUS
	_events.emit_signal(&"level_finished", summary)
	assert_eq(_plays(audio, &"near_miss"), 1, "the sting comes first")
	assert_eq(_plays(audio, &"level_complete_1"), 1)
	_advance(audio, 400)
	assert_eq(_plays(audio, &"level_complete_1"), 1)
	_advance(audio, 500)
	assert_eq(_plays(audio, &"level_complete_1"), 2, "the phrase follows the sting")
	_advance(audio, 5000)

	summary["outcome"] = GameTypes.OUTCOME_OVERLOAD
	_events.emit_signal(&"level_finished", summary)
	assert_eq(_plays(audio, &"overload_warning"), 1)
	assert_eq(_plays(audio, &"level_failed"), 0)
	_advance(audio, 800)
	assert_eq(_plays(audio, &"level_failed"), 1)
	_advance(audio, 5000)

	summary["outcome"] = GameTypes.OUTCOME_STASIS
	_events.emit_signal(&"level_finished", summary)
	assert_eq(_plays(audio, &"stasis_warning"), 1)
	_advance(audio, 800)
	assert_eq(_plays(audio, &"level_failed"), 2)
	_advance(audio, 5000)

	summary["outcome"] = GameTypes.OUTCOME_INCOMPLETE
	_events.emit_signal(&"level_finished", summary)
	assert_eq(_plays(audio, &"level_failed"), 3)
	_advance(audio, 5000)

	# No outcome (god mode, a level left early): silence.
	var plays: int = _total_plays(audio)
	summary["outcome"] = GameTypes.OUTCOME_NONE
	_events.emit_signal(&"level_finished", summary)
	_advance(audio, 5000)
	assert_eq(_total_plays(audio), plays)


func test_level_complete_phrase_matches_the_world() -> void:
	var audio: AudioManagerScript = _make()
	# From the summary: "world" first, then "level_number".
	for n: int in range(1, GameTypes.LEVEL_COUNT + 1):
		var world: int = GameTypes.world_of(n)
		var expected: StringName = StringName("level_complete_%d" % world)
		assert_eq(audio.level_complete_sound({"level_number": n}), expected, "level %d" % n)
		assert_eq(audio.level_complete_sound({"world": world, "level_number": 99}), expected, "world %d wins" % world)
	assert_eq(audio.level_complete_sound({}), &"level_complete", "unknown world: the neutral phrase")
	assert_eq(audio.level_complete_sound({"level_number": "x", "world": 9}), &"level_complete")
	# Without either, the level level_started reported.
	var session: GameSession = make_session({"number": 54})
	_events.emit_signal(&"level_started", session)
	assert_eq(audio.level_complete_sound({}), &"level_complete_4", "level 54 is in World 4")
	_events.emit_signal(&"level_started", null)
	assert_eq(audio.level_complete_sound({}), &"level_complete")
	# Through the event: each world's win plays its own phrase, once.
	for world: int in range(1, 6):
		_advance(audio, 5000)
		_events.emit_signal(&"level_finished", {"outcome": &"win", "near_miss_bonus": 0, "level_number": GameTypes.first_of_world(world)})
		for other: int in range(1, 6):
			assert_eq(_plays(audio, StringName("level_complete_%d" % other)), 1 if other <= world else 0,
					"after the World %d win: phrase %d" % [world, other])
	assert_eq(_plays(audio, &"level_complete"), 0)


func test_a_new_level_drops_delayed_sounds() -> void:
	var audio: AudioManagerScript = _make()
	_events.emit_signal(&"level_finished", {"outcome": &"overload"})
	_events.emit_signal(&"level_started", null)
	_advance(audio, 2000)
	assert_eq(_plays(audio, &"level_failed"), 0, "the restart cancelled it")
	assert_eq(_plays(audio, &"overload_warning"), 1)


func test_junk_payloads_are_safe() -> void:
	var audio: AudioManagerScript = _make()
	var junk: Array[Dictionary] = [
		{},
		{"t": 5},
		{"t": null},
		{"t": &"unknown_event"},
		{"t": "collect"},
		{"t": &"collect", "density": "heavy", "refined": 1},
		{"t": &"operate"},
		{"t": &"operate", "kind": 7, "actions": "none", "outputs": 3},
		{"t": &"operate", "kind": &"teleport", "actions": [5, null, {"kind": &"teleport"}, {"outputs": "x"}]},
		{"t": &"operate", "kind": &"merge", "outputs": [null, {"density": "x"}, 4]},
		{"t": &"operate", "kind": &"duplicate", "actions": [{"kind": &"duplicate", "outputs": null}]},
		{"t": &"combo", "id": 12, "multiplier": "many"},
		{"t": &"entropy"},
		{"t": &"entropy", "chaos": "high"},
		{"t": &"entropy", "chaos": NAN},
		{"t": &"lost", "reason": 3},
	]
	for event: Dictionary in junk:
		_advance(audio, 1500)
		_events.emit_signal(&"cascade_event", event)
	_events.emit_signal(&"level_finished", {})
	_events.emit_signal(&"level_finished", {"outcome": 3, "near_miss_bonus": "yes"})
	_events.emit_signal(&"level_finished", {"outcome": &"win", "near_miss_bonus": "yes"})
	_events.emit_signal(&"turn_finished", null)
	_events.emit_signal(&"level_started", null)
	_events.emit_signal(&"operator_placed", -1, Vector2i(-5, -5))
	_events.set(&"current_session", RefCounted.new())
	_events.emit_signal(&"cascade_event", {"t": &"entropy", "chaos": 99.0})
	_advance(audio, 3000)
	# The string "collect" counts (events may come from JSON); the rest of the
	# junk falls back to something harmless.
	assert_eq(_plays(audio, &"collect"), 2)
	assert_eq(_plays(audio, &"merge"), 1)
	assert_eq(_plays(audio, &"combo_2"), 1)
	assert_eq(_plays(audio, &"lost"), 1)
	assert_true(_total_plays(audio) >= 5)


func test_rebinding_does_not_double_the_sounds() -> void:
	var audio: AudioManagerScript = _make()
	var first_events: Node = _events
	audio.bind(first_events)
	audio.bind(first_events)
	first_events.emit_signal(&"ui_pressed")
	assert_eq(_plays(audio, &"ui_press"), 1, "connected once")
	# Bound to another bus: the old one is no longer heard.
	var second_events: Node = _keep(GameEventsScript.new())
	audio.bind(second_events)
	_advance(audio, 500)
	first_events.emit_signal(&"ui_pressed")
	assert_eq(_plays(audio, &"ui_press"), 1)
	second_events.emit_signal(&"ui_pressed")
	assert_eq(_plays(audio, &"ui_press"), 2)
	audio.bind(null)
	_advance(audio, 500)
	second_events.emit_signal(&"ui_pressed")
	assert_eq(_plays(audio, &"ui_press"), 2)


# --- locked audio, music, synthesis ------------------------------------------

func test_nothing_plays_and_music_waits_while_audio_is_locked() -> void:
	var audio_init: FakeAudioInit = FakeAudioInit.new()
	_keep(audio_init)
	var audio: AudioManagerScript = _make(null, audio_init)
	audio.synthesize_all()
	assert_false(audio.play_pitched(&"ui_press"), "locked: no sound")
	_events.emit_signal(&"ui_pressed")
	for i: int in range(20):
		_advance(audio, 16)
	assert_eq(_total_plays(audio), 0)
	assert_false(audio.is_music_playing(), "music waits for the first user gesture")
	assert_true(_bus_db(&"Music") <= -79.0, "the music bus is silent until then")

	audio_init.unlock()
	assert_true(audio.is_music_playing(), "music starts with the unlock")
	assert_true(_bus_db(&"Music") <= -79.0, "and fades in from silence")
	assert_true(audio.play_pitched(&"ui_press"), "sound effects work too")
	# Every layer has its looping stream.
	var layers: int = 0
	for child: Node in audio.get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player == null or not player.bus in [&"Music", &"MusicC", &"MusicF"]:
			continue
		var stream: AudioStreamWAV = player.stream as AudioStreamWAV
		assert_not_null(stream)
		if stream != null:
			assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_FORWARD)
			layers += 1
		assert_true(player.volume_db <= -6.0, "layer gain %.1f dB" % player.volume_db)
	assert_eq(layers, AudioSynth.MUSIC_LAYERS.size())

	# The fade ends at the music volume.
	var last_db: float = _bus_db(&"Music")
	for i: int in range(10):
		_advance(audio, 500)
		assert_true(_bus_db(&"Music") >= last_db, "the fade only rises")
		last_db = _bus_db(&"Music")
	assert_near(_bus_db(&"Music"), linear_to_db(audio.get_music_volume()), "faded in", 0.01)
	audio.set_music_volume(0.1)
	assert_near(_bus_db(&"Music"), linear_to_db(0.1), "volume changes apply while playing", 0.01)

	audio.set_music_enabled(false)
	assert_false(audio.is_music_playing())
	assert_false(audio.is_music_enabled())
	_advance(audio, 100)
	assert_false(audio.is_music_playing(), "stays off")
	audio.set_music_enabled(true)
	_advance(audio, 16)
	assert_true(audio.is_music_playing(), "and comes back when asked")


func test_music_starts_only_when_its_layers_are_ready() -> void:
	# Unlocked from the start (desktop): music begins when synthesis is done.
	var audio: AudioManagerScript = _make()
	assert_false(audio.is_synthesis_finished())
	assert_false(audio.is_music_playing())
	audio._process(0.016)
	assert_false(audio.is_music_playing(), "one frame is not enough to make the music")
	audio.synthesize_all()
	audio._process(0.016)
	assert_true(audio.is_music_playing())


func test_synthesis_is_spread_over_frames() -> void:
	var audio: AudioManagerScript = _make()
	audio.set_music_enabled(false)
	assert_false(audio.is_synthesis_finished())
	var frames: int = 0
	var slowest_usec: int = 0
	var began: int = Time.get_ticks_usec()
	while not audio.is_synthesis_finished() and frames < 5000:
		var frame_began: int = Time.get_ticks_usec()
		audio._process(0.016)
		slowest_usec = maxi(slowest_usec, Time.get_ticks_usec() - frame_began)
		frames += 1
	var total_usec: int = Time.get_ticks_usec() - began
	print("       warm-up: %d frames, %.1f ms of synthesis, slowest frame %.2f ms (budget %.1f ms)" % [
		frames, float(audio.synthesis_usec) / 1000.0, float(slowest_usec) / 1000.0,
		float(audio.synthesis_budget()) / 1000.0,
	])
	assert_true(audio.is_synthesis_finished(), "finished after %d frames" % frames)
	assert_true(frames >= 10, "the work was spread over %d frames" % frames)
	# Generous: a frame may overrun its budget by one block of samples, and the
	# machine running the tests may be busy.
	assert_true(slowest_usec < 30000, "no frame took longer than 30 ms (%.2f ms)" % (float(slowest_usec) / 1000.0))
	assert_true(audio.synthesis_usec > 0 and audio.synthesis_usec <= total_usec)
	for sfx: StringName in audio.get_sfx_names():
		assert_not_null(audio.get_stream(sfx), String(sfx))
	# A sound that is needed before its turn is finished on the spot.
	var eager: AudioManagerScript = _make()
	assert_true(eager.play_pitched(&"level_complete"))
	assert_true(eager.synthesis_usec > 0)
	assert_false(eager.is_synthesis_finished())


func test_a_pulse_gets_the_frame_first() -> void:
	# While particles move, making the sounds steps back; on a board or a
	# menu that stands still it takes the time that is spare.
	var audio: AudioManagerScript = _make()
	var calm: int = audio.synthesis_budget()
	_events.emit_signal(&"pulse_started", 0)
	var moving: int = audio.synthesis_budget()
	assert_true(moving * 2 <= calm, "at most half as much during a pulse (%d of %d)" % [moving, calm])
	assert_true(moving >= 1000, "but never nothing")
	_events.emit_signal(&"turn_finished", null)
	assert_eq(audio.synthesis_budget(), calm, "and back after it")
	_events.emit_signal(&"pulse_started", 1)
	_events.emit_signal(&"level_started", null)
	assert_eq(audio.synthesis_budget(), calm, "also when another level starts during it")
	# Left for a menu in the middle of a pulse: no turn_finished comes, the
	# board clears the session.
	var session: RefCounted = RefCounted.new()
	_events.set(&"current_session", session)
	_events.emit_signal(&"level_started", session)
	_events.emit_signal(&"pulse_started", 0)
	audio._process(0.0)
	assert_eq(audio.synthesis_budget(), moving, "a frame in the pulse keeps it small")
	_events.set(&"current_session", null)
	audio._process(0.0)
	assert_eq(audio.synthesis_budget(), calm, "and back once the level was left")


func test_a_music_hold_stops_the_music_from_starting_only() -> void:
	# The creator splash holds the music back until the player continues.
	var audio: AudioManagerScript = _make()
	assert_false(audio.is_music_held(), "no hold to begin with")
	audio.set_music_hold(true)
	audio.synthesize_all()
	for i: int in 30:
		audio._process(0.016)
	assert_true(audio.is_synthesis_finished() and audio.is_music_enabled())
	assert_false(audio.is_music_playing(), "held: ready, but it does not start")
	audio.set_music_hold(false)
	audio._process(0.016)
	assert_true(audio.is_music_playing(), "released: the normal start happens")
	audio.set_music_hold(true)
	audio._process(0.016)
	assert_true(audio.is_music_held() and audio.is_music_playing(), "a hold does not stop music that already plays")


# On the web (sample playback) Godot 4.6's AudioServer.add_bus() at the end
# puts the browser's copy of the bus one place too far left, so the engine's
# bus numbers and the browser's stop matching and the game is silent (the
# Master unmute lands on another bus). Buses are added by growing bus_count.
func test_no_script_adds_a_bus_with_add_bus() -> void:
	var offenders: PackedStringArray = []
	for path: String in _scripts("res://src"):
		if FileAccess.get_file_as_string(path).contains("AudioServer.add_bus("):
			offenders.append(path)
	assert_eq(offenders, PackedStringArray(), "grow AudioServer.bus_count instead of add_bus() (web sample playback)")


func _scripts(dir_path: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return out
	for sub: String in dir.get_directories():
		out.append_array(_scripts(dir_path.path_join(sub)))
	for file: String in dir.get_files():
		if file.ends_with(".gd"):
			out.append(dir_path.path_join(file))
	return out
