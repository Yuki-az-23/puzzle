extends Node
## Sound effects and music (autoload "AudioManager").
##
## Every sound is synthesised at runtime by audio_synth.gd; the project has no
## audio files. Gameplay code normally never calls play(): this node listens
## to GameEvents and picks the sounds itself (see "Event mapping" below).
##
## Contract:
##   play(sfx)                 play a named sound effect once
##   set_sfx_volume(linear)    0.0-1.0, saved through SaveManager
##   get_sfx_volume()          0.0-1.0
##   set_music_volume(linear)  0.0-1.0, saved through SaveManager
##   get_music_volume()        0.0-1.0
## Extras: play_pitched(), play_delayed(), has_sfx(), get_sfx_names(),
## get_stream(), is_synthesis_finished(), synthesize_all(),
## set_music_enabled(), set_music_hold(), is_music_held(),
## is_music_playing(), reset_rate_limits(),
## get_active_voice_count(), level_complete_sound(), chord_pitch(),
## collect_pitch(), bind(); play_counts / skip_counts for the debug overlay.
##
## Sound effect names (keys of SOUNDS):
##   ui_press, ui_focus                  button activated / focus moved
##   place, rotate, remove, reject       operator edits; reject = refused
##   pulse                               the player starts the pulse
##   rewind                              the player rewound a wave (spec
##                                       15.19): a soft fall, quieter than pulse
##   spawn, move, pass                   particle appears / steps / crosses an
##                                       operator unchanged
##   merge, shatter, refine, collapse    Adder and Subtractor results
##   duplicate, duplicate_triple         Multiplier: two or three copies
##   fragment                            Divider
##   collect, collect_refined            particle delivered (pitch rises with
##                                       density)
##   lost                                particle lost
##   combo_2, combo_3, combo_5           combo chords: 2, 3 and 5 notes
##   perfect_turn, near_miss             end-of-turn / end-of-level bonuses
##   overload_warning, stasis_warning    chaos near a limit
##   level_complete, level_failed        level_complete is the world-neutral
##                                       phrase
##   level_complete_1 .. _5              the phrase of each world (1-5)
##
## Event mapping (GameEvents signal -> sound):
##   operator_placed -> place (pitch varies a little per operator type)
##   operator_removed -> remove          operator_rotated -> rotate
##   placement_rejected -> reject        pulse_started -> pulse
##   wave_rewound -> rewind
##   ui_pressed -> ui_press              ui_focus_moved -> ui_focus
##   cascade_event, by event "t":
##     spawn -> spawn                    move -> move
##     collect -> collect / collect_refined, pitch by density
##     lost -> lost
##     operate -> one sound per kind in the event's "actions" (or its "kind"):
##       pass, merge (pitch by output density), shatter, refine, collapse,
##       duplicate (duplicate_triple for 3 or more copies), fragment
##     combo -> combo_2 (Perfect Loop, Quantum Collapse a tone higher),
##              combo_3 (Fragment-Gather-Resolve), combo_5 (Full Spectrum)
##     entropy -> overload_warning / stasis_warning, once each time chaos
##                comes within WARNING_MARGIN of the level's threshold
##   A cascade_event marked "skipped": true (the burst the board emits in one
##   frame when the player skips a replay) plays nothing: its chaos still
##   moves the mood and the warning state, quietly.
##   turn_finished -> perfect_turn when result.perfect and the turn does not end the try without a win
##   level_finished, by summary.outcome:
##     win -> near_miss first when near_miss_bonus > 0, then the level-complete
##            phrase of the level's world (level_complete_sound(summary)):
##            summary "world", else the world of summary "level_number", else
##            the world of the level that level_started reported; the neutral
##            level_complete when none of them is known
##     overload -> overload_warning, then level_failed
##     stasis -> stasis_warning, then level_failed
##     incomplete -> level_failed
##
## Buses, created at runtime when missing (a bus can only send to a bus left
## of it, so they are also put in this order):
##   Master <- Reverb <- SFX
##                    <- Music <- MusicC, MusicF
## Master mute belongs to AudioInit (AudioInit.user_muted); this class never
## touches Master. Nothing plays while AudioInit reports audio as locked
## (web, before the first user gesture); music starts after the unlock.
##
## ATMOSPHERE (spec 15.13). The Reverb bus holds an AudioEffectReverb that
## follows the chaos of the level being played: dry and tight towards order,
## moderate in the equilibrium band, wide and washy towards chaos
## (EntropyMood.reverb_*). Chaos is read from level_started, the replayed
## "entropy" cascade events and turn_finished, so the reverb moves with the
## replay; outside an entropy level the mood is neutral (p = 0). The mood
## glides at MOOD_RAMP_PER_SEC, so the reverb never jumps. Both SFX and music
## pass through it, after their own volume, so the volume settings hold.
## (With the web export's sample playback, bus effects may not be applied;
## the reverb then simply is not heard. Nothing else depends on it.)
##
## The music flows between C major and F major: each layer with a key
## (AudioSynth.MUSIC_LAYER_KEYS) plays on MusicC or MusicF, partner layers
## start at the same loop position, and key_cycle (music_key_cycle.gd)
## crossfades the two buses with an equal-power curve over several seconds,
## every 2-4 phrases, never cutting a stream. The mood biases it: more time in
## C (home) in equilibrium and order, drifting towards F as chaos rises.
## get_music_key() is the key heard most (C while the music is off). The
## collect pluck uses that key's major pentatonic (COLLECT_SEMITONES /
## COLLECT_SEMITONES_F) and the chords (combos, perfect turn, near miss,
## every level-complete phrase) are raised a fourth (KEY_F_PITCH) in F, so
## effects stay consonant with the music. A sound with a sung vowel is not
## raised by playing it faster, which would raise its formants too and change
## the vowel: play_pitched() asked for one of AudioSynth.KEY_F_VARIANTS at
## KEY_F_PITCH plays that sound's F variant at its own pitch instead (notes a
## fourth up, formants unchanged). Rate limits, voices and play_counts still
## go by the sound's own name.
##
## Polyphony: POOL_SIZE players. Every sound has a minimum interval between
## two plays, a priority and a voice limit (see SOUNDS). When all players are
## busy the least important, then oldest, voice is stolen; a sound less
## important than everything playing is dropped. Many voices at once are
## turned down a little (DUCK_*), so a 30-particle cascade does not clip.
##
## Synthesis takes about 500 ms in total (measured headless, music and the F
## variants included; on a slow phone's browser about 7 s), so it is spread
## over frames and startup does not stall. synthesis_budget() is its share of
## a frame: WARMUP_BUDGET_USEC while the picture stands still, and
## WARMUP_BUDGET_PULSE_USEC while a pulse plays, whose frames have little to
## spare. A sound that is needed earlier is finished on the spot (at most
## about 45 ms, for the sung World 5 phrase and the perfect-turn chord with
## its vowel pad).

const AudioSynth := preload("res://src/systems/audio_synth.gd")
const EntropyMood := preload("res://src/systems/entropy_mood.gd")
const EntropyManager := preload("res://src/systems/entropy_manager.gd")
const MusicKeyCycle := preload("res://src/systems/music_key_cycle.gd")
const GameTypes := preload("res://src/systems/game_types.gd")

const SFX_BUS: StringName = &"SFX"
const MUSIC_BUS: StringName = &"Music"
const MASTER_BUS: StringName = &"Master"
## Holds the reverb; SFX and Music send to it.
const REVERB_BUS: StringName = &"Reverb"
## The C major and F major music layers (they send to Music).
const MUSIC_C_BUS: StringName = &"MusicC"
const MUSIC_F_BUS: StringName = &"MusicF"
## How fast the mood position (-1..1) may move, per second.
const MOOD_RAMP_PER_SEC: float = 0.5
## Pitch scale that moves a C major sound to F major (up a fourth).
const KEY_F_PITCH: float = AudioSynth.KEY_F_PITCH
## Chords synthesised in C that are raised by KEY_F_PITCH while the music is
## in F (the collect pluck has its own scale, COLLECT_SEMITONES_F).
const KEYED_SOUNDS: Array[StringName] = [
	&"combo_2", &"combo_3", &"combo_5", &"perfect_turn", &"near_miss", &"level_complete",
	&"level_complete_1", &"level_complete_2", &"level_complete_3", &"level_complete_4",
	&"level_complete_5",
]

## Players available for sound effects at the same time.
const POOL_SIZE: int = 12
const DEFAULT_SFX_VOLUME: float = 0.8
const DEFAULT_MUSIC_VOLUME: float = 0.3
const SAVE_SECTION: String = "audio"
const SAVE_KEY_SFX: String = "sfx_volume"
const SAVE_KEY_MUSIC: String = "music_volume"
const SILENT_DB: float = -80.0
## Synthesis time per frame while sounds are still being prepared: on a
## picture that stands still, and while a pulse plays.
const WARMUP_BUDGET_USEC: int = 6000
const WARMUP_BUDGET_PULSE_USEC: int = 1500
const MUSIC_FADE_SEC: float = 4.0
## Chaos within this distance of the overload / stagnation threshold warns.
const WARNING_MARGIN: float = 10.0
## Each voice already playing beyond DUCK_FREE_VOICES lowers a new one by
## DUCK_DB_PER_VOICE (down to DUCK_FLOOR_DB), so dense cascades do not clip.
const DUCK_FREE_VOICES: int = 3
const DUCK_DB_PER_VOICE: float = -1.5
const DUCK_FLOOR_DB: float = -9.0

## Sound effect -> [gain in dB, minimum milliseconds between two plays,
## priority (higher wins when the pool is full), voices it may hold at once].
const SOUNDS: Dictionary = {
	&"ui_press": [-14.0, 40, 3, 2],
	&"ui_focus": [-20.0, 30, 1, 1],
	&"place": [-8.0, 40, 4, 2],
	&"rotate": [-14.0, 40, 3, 2],
	&"remove": [-12.0, 40, 3, 2],
	&"reject": [-12.0, 120, 3, 1],
	&"pulse": [-9.0, 200, 6, 1],
	&"rewind": [-17.0, 300, 5, 1],
	&"spawn": [-18.0, 50, 1, 2],
	&"move": [-26.0, 70, 0, 1],
	&"pass": [-20.0, 60, 1, 1],
	&"merge": [-12.0, 60, 4, 2],
	&"shatter": [-8.0, 60, 4, 2],
	&"refine": [-9.0, 60, 4, 2],
	&"collapse": [-6.0, 80, 5, 2],
	&"duplicate": [-11.0, 60, 4, 2],
	&"duplicate_triple": [-12.0, 60, 4, 2],
	&"fragment": [-12.0, 60, 4, 2],
	&"collect": [-9.0, 45, 5, 3],
	&"collect_refined": [-8.0, 45, 5, 3],
	&"lost": [-15.0, 80, 2, 2],
	&"combo_2": [-7.0, 120, 7, 2],
	&"combo_3": [-6.0, 120, 7, 2],
	&"combo_5": [-5.0, 120, 8, 1],
	&"perfect_turn": [-5.0, 500, 8, 1],
	&"near_miss": [-7.0, 500, 8, 1],
	&"overload_warning": [-17.0, 1000, 7, 1],
	&"stasis_warning": [-9.0, 1000, 7, 1],
	&"level_complete": [-4.0, 500, 9, 1],
	&"level_failed": [-9.0, 500, 9, 1],
	&"level_complete_1": [-4.0, 500, 9, 1],
	&"level_complete_2": [-4.0, 500, 9, 1],
	&"level_complete_3": [-4.0, 500, 9, 1],
	&"level_complete_4": [-4.0, 500, 9, 1],
	&"level_complete_5": [-4.0, 500, 9, 1],
}

## Music layer -> gain in dB.
const MUSIC_GAIN_DB: Dictionary = {
	&"music_drone": -12.0,
	&"music_pad": -12.0,
	&"music_bells_a": -9.0,
	&"music_bells_b": -9.0,
	&"music_drone_f": -12.0,
	&"music_pad_f": -12.0,
	&"music_bells_b_f": -9.0,
}

## Operate action kind -> sound.
const OPERATE_SOUNDS: Dictionary = {
	&"pass": &"pass",
	&"merge": &"merge",
	&"shatter": &"shatter",
	&"refine": &"refine",
	&"collapse": &"collapse",
	&"duplicate": &"duplicate",
	&"fragment": &"fragment",
}

## Combo id -> [sound, pitch scale].
const COMBO_SOUNDS: Dictionary = {
	&"perfect_loop": [&"combo_2", 1.0],
	&"quantum_collapse": [&"combo_2", 1.122462],
	&"fragment_gather_resolve": [&"combo_3", 1.0],
	&"full_spectrum": [&"combo_5", 1.0],
}

## Semitones above C4 of the collect pluck for density 1-9 (C major
## pentatonic: C D E G A), used while the music is in C.
const COLLECT_SEMITONES: Array[int] = [0, 2, 4, 7, 9, 12, 14, 16, 19]
## The same in F major pentatonic (F G A C D, same register), used in F.
const COLLECT_SEMITONES_F: Array[int] = [0, 2, 5, 7, 9, 12, 14, 17, 19]
## Pitch scale of the place thud per operator type (Adder, Subtractor,
## Multiplier, Divider).
const PLACE_PITCHES: Array[float] = [1.0, 0.92, 1.08, 1.16]

## Set to false before the node enters the tree to stop it from looking up the
## GameEvents / SaveManager / AudioInit autoloads (tests call bind() instead).
var auto_bind: bool = true

## How often each sound actually started, and how often it was skipped by the
## rate limit or a full pool (debug overlay, tests).
var play_counts: Dictionary[StringName, int] = {}
var skip_counts: Dictionary[StringName, int] = {}
## How often the MusicC / MusicF volumes were written (tests: only on change).
var key_bus_writes: int = 0
## Total synthesis time so far, in microseconds.
var synthesis_usec: int = 0
## Tests: when >= 0 this replaces the real clock (milliseconds) for rate
## limits, voice lifetimes and delayed sounds.
var clock_override_msec: int = -1

var _sfx_volume: float = DEFAULT_SFX_VOLUME
var _music_volume: float = DEFAULT_MUSIC_VOLUME

var _events: Node = null
var _save: Node = null
# World (1-5) of the level level_started last reported, 0 when unknown.
var _level_world: int = 0
var _audio_init: Node = null

var _streams: Dictionary[StringName, AudioStreamWAV] = {}
var _jobs: Dictionary[StringName, AudioSynth.Job] = {}
var _pending: Array[StringName] = []
## A pulse is being shown (from its start to the end of its replay).
var _pulse_plays: bool = false

var _players: Array[AudioStreamPlayer] = []
var _voice_sound: Array[StringName] = []
var _voice_start: PackedInt64Array = PackedInt64Array()
var _voice_end: PackedInt64Array = PackedInt64Array()
var _voice_priority: PackedInt32Array = PackedInt32Array()
var _last_played: Dictionary[StringName, int] = {}
var _warned: Dictionary[StringName, bool] = {}
var _queue: Array[Dictionary] = []

var _music_players: Array[AudioStreamPlayer] = []
var _music_enabled: bool = true
var _music_hold: bool = false
var _music_started: bool = false
var _music_fade: float = 0.0

## -1 while chaos is in the stasis warning band, 1 in the overload band.
var _chaos_alarm: int = 0
var _last_perfect_msec: int = -1000000

## The C major <-> F major schedule; it advances while the music plays.
var key_cycle: MusicKeyCycle = MusicKeyCycle.new()
## Tests / debug: when not NaN, the mood position used instead of the one
## from the level's chaos.
var mood_override: float = NAN

var _reverb: AudioEffectReverb = null
# The entropy of the level being played (null: neutral mood), its session
# (weak, to notice when the level is left) and the chaos last replayed.
var _mood_entropy: EntropyManager = null
var _mood_session: WeakRef = null
var _mood_chaos: float = 50.0
# The mood position heard now (glides towards the target) and the one the
# reverb was last set to.
var _mood_position: float = 0.0
var _mood_applied: float = INF
# The C and F gains last written to MusicC / MusicF (INF: write again). Each
# write crosses the JavaScript bridge on the web, so it is made on change only.
var _key_gains_applied: Vector2 = Vector2(INF, INF)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # menus keep their sounds while paused
	_ensure_buses()
	_build_players()
	_pending.assign(_all_sounds())
	if auto_bind:
		bind(get_node_or_null(^"/root/GameEvents"), get_node_or_null(^"/root/SaveManager"), get_node_or_null(^"/root/AudioInit"))
	else:
		_apply_bus_volumes()


func _process(delta: float) -> void:
	_flush_queue(_now())
	_warm_up(synthesis_budget())
	_update_mood(delta)
	_update_music(delta)


# ----------------------------------------------------------------------------
# Public API
# ----------------------------------------------------------------------------

## Plays the sound effect named `sfx` once. An unknown name logs one warning
## and is otherwise ignored. Safe to call at any time, also before _ready().
func play(sfx: StringName) -> void:
	play_pitched(sfx)


## Plays `sfx` with a pitch scale (1.0 = as synthesised) and a linear volume
## factor. At KEY_F_PITCH a sound with an F variant (AudioSynth.KEY_F_VARIANTS)
## plays that variant unscaled, so its vowel keeps its formants. Returns true
## when the sound started; false when it is unknown, was played too recently,
## lost to more important sounds, or audio is not ready.
func play_pitched(sfx: StringName, pitch_scale: float = 1.0, volume_linear: float = 1.0) -> bool:
	if not SOUNDS.has(sfx):
		if not _warned.has(sfx):
			_warned[sfx] = true
			push_warning("AudioManager: unknown sound effect '%s'" % sfx)
		return false
	if _players.is_empty() or not _is_unlocked():
		return false

	var spec: Array = SOUNDS[sfx]
	var gain_db: float = spec[0]
	var interval: int = spec[1]
	var priority: int = spec[2]
	var max_voices: int = spec[3]
	var now: int = _now()
	var last: int = _last_played.get(sfx, -1000000)
	if now - last < interval:
		_count(skip_counts, sfx)
		return false

	var pitch: float = clampf(pitch_scale, 0.25, 4.0)
	var stream_name: StringName = sfx
	var variant: StringName = AudioSynth.KEY_F_VARIANTS.get(sfx, &"")
	if variant != &"" and is_equal_approx(pitch, KEY_F_PITCH):
		stream_name = variant
		pitch = 1.0
	var stream: AudioStreamWAV = _stream_for(stream_name)
	if stream == null:
		return false
	var active: int = _active_voice_count(now)
	var voice: int = _pick_voice(sfx, priority, max_voices, now)
	if voice < 0:
		_count(skip_counts, sfx)
		return false

	var duck_db: float = maxf(DUCK_DB_PER_VOICE * float(maxi(active - DUCK_FREE_VOICES, 0)), DUCK_FLOOR_DB)
	var player: AudioStreamPlayer = _players[voice]
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = gain_db + duck_db + linear_to_db(clampf(volume_linear, 0.001, 2.0))
	_start_player(player)

	_voice_sound[voice] = sfx
	_voice_start[voice] = now
	_voice_end[voice] = now + int(stream.get_length() / pitch * 1000.0) + 20
	_voice_priority[voice] = priority
	_last_played[sfx] = now
	_count(play_counts, sfx)
	return true


## Plays `sfx` after `delay_sec` seconds (real time, also while paused).
func play_delayed(sfx: StringName, delay_sec: float, pitch_scale: float = 1.0, volume_linear: float = 1.0) -> void:
	if delay_sec <= 0.0:
		play_pitched(sfx, pitch_scale, volume_linear)
		return
	_queue.append({
		"at": _now() + int(delay_sec * 1000.0),
		"sfx": sfx,
		"pitch": pitch_scale,
		"volume": volume_linear,
	})


## True when `sfx` is a sound effect name play() accepts.
func has_sfx(sfx: StringName) -> bool:
	return SOUNDS.has(sfx)


## Every sound effect name play() accepts.
func get_sfx_names() -> Array[StringName]:
	var names: Array[StringName] = []
	names.assign(SOUNDS.keys())
	return names


## Sets the sound-effect volume (linear, 0.0-1.0) and saves it.
func set_sfx_volume(linear: float) -> void:
	var value: float = _clamp_volume(linear, _sfx_volume)
	var changed: bool = not is_equal_approx(value, _sfx_volume)
	_sfx_volume = value
	_apply_bus_volumes()
	if changed:
		_store(SAVE_KEY_SFX, value)


## Sound-effect volume (linear, 0.0-1.0).
func get_sfx_volume() -> float:
	return _sfx_volume


## Sets the music volume (linear, 0.0-1.0) and saves it.
func set_music_volume(linear: float) -> void:
	var value: float = _clamp_volume(linear, _music_volume)
	var changed: bool = not is_equal_approx(value, _music_volume)
	_music_volume = value
	_apply_bus_volumes()
	if changed:
		_store(SAVE_KEY_MUSIC, value)


## Music volume (linear, 0.0-1.0).
func get_music_volume() -> float:
	return _music_volume


## Turns the ambient music bed on or off (on by default). Turning it on only
## asks for it: it starts once its layers are synthesised and audio is unlocked.
func set_music_enabled(enabled: bool) -> void:
	_music_enabled = enabled
	if not enabled:
		_stop_music()


func is_music_enabled() -> bool:
	return _music_enabled


## Holds the music back (true) or lets it go (false). A hold only stops the
## music from STARTING: music that already plays goes on, and sound effects
## are not touched. Releasing the hold lets the normal start happen (on the
## next frame, once the layers are synthesised and audio is unlocked). The
## creator splash holds it, so the game is silent until the player continues.
func set_music_hold(held: bool) -> void:
	_music_hold = held


func is_music_held() -> bool:
	return _music_hold


## True once the music layers have been started.
func is_music_playing() -> bool:
	return _music_started


## Microseconds of a frame that go to sounds that are not ready yet.
func synthesis_budget() -> int:
	return WARMUP_BUDGET_PULSE_USEC if _pulse_plays else WARMUP_BUDGET_USEC


## True when every sound effect, F variant and music layer has been
## synthesised.
func is_synthesis_finished() -> bool:
	return _pending.is_empty() and _streams.size() >= _all_sounds().size()


## Synthesises everything that is still missing, right now (blocks for a few
## hundred milliseconds; meant for tests and loading screens).
func synthesize_all() -> void:
	for sound: StringName in _all_sounds():
		_stream_for(sound)
	_pending.clear()


## The synthesised stream of a sound effect, F variant or music layer (made
## now when it is not ready yet); null for an unknown name.
func get_stream(sound: StringName) -> AudioStreamWAV:
	return _stream_for(sound)


## Forgets when each sound last played and frees every voice, so the next
## play() is not held back (tests, level restarts).
func reset_rate_limits() -> void:
	_last_played.clear()
	for i: int in range(_voice_end.size()):
		_voice_end[i] = 0


## Number of sound-effect voices playing right now.
func get_active_voice_count() -> int:
	return _active_voice_count(_now())


## The key the music is heard in most right now: &"C" or &"F" (always C
## while the music is not playing).
func get_music_key() -> StringName:
	if not _music_started:
		return MusicKeyCycle.KEY_C
	return key_cycle.current_key()


## The mood position the reverb and the key bias follow now: -1 deep order,
## 0 balanced (and every level without entropy), 1 deep chaos. It glides
## towards the level's chaos at MOOD_RAMP_PER_SEC.
func get_mood_position() -> float:
	return _mood_position


## The reverb on the Reverb bus (null only when the bus could not be made).
func get_reverb() -> AudioEffectReverb:
	return _reverb


## Pitch scale of the collect pluck for `density` (1-9, clamped) in the
## current key's major pentatonic.
func collect_pitch(density: int) -> float:
	var steps: Array[int] = COLLECT_SEMITONES_F if get_music_key() == MusicKeyCycle.KEY_F else COLLECT_SEMITONES
	var index: int = clampi(density, 1, steps.size()) - 1
	return pow(2.0, float(steps[index]) / 12.0)


## The level-complete phrase for the level_finished `summary`: the phrase of
## its world (AudioSynth.level_complete_sound), taken from summary "world",
## else from summary "level_number", else from the level that level_started
## last reported; the world-neutral level_complete when none is known.
func level_complete_sound(summary: Dictionary) -> StringName:
	var world: int = _as_int(summary.get("world"), 0)
	if world < 1 or world > GameTypes.WORLD_COUNT:
		var number: int = _as_int(summary.get("level_number"), 0)
		world = GameTypes.world_of(number) if number >= 1 else _level_world
	return AudioSynth.level_complete_sound(world)


## Pitch scale that puts the chord `sfx` in the current key: KEY_F_PITCH for
## KEYED_SOUNDS while the music is in F, otherwise 1.0. (play_pitched() turns
## KEY_F_PITCH into the F variant for the sounds that have one.)
func chord_pitch(sfx: StringName) -> float:
	if KEYED_SOUNDS.has(sfx) and get_music_key() == MusicKeyCycle.KEY_F:
		return KEY_F_PITCH
	return 1.0


## Connects to the given nodes instead of the autoloads: `events` is a
## GameEvents, `save` a SaveManager (volumes are restored from it and stored
## to it), `audio_init` an AudioInit. Any of them may be null.
func bind(events: Node, save: Node = null, audio_init: Node = null) -> void:
	_disconnect_events()
	_events = events
	_save = save
	_audio_init = audio_init
	_connect_events()
	_restore_volumes()
	_apply_bus_volumes()
	if _audio_init != null and _audio_init.has_signal(&"audio_unlocked"):
		var callback: Callable = _on_audio_unlocked
		if not _audio_init.is_connected(&"audio_unlocked", callback):
			_audio_init.connect(&"audio_unlocked", callback)


# ----------------------------------------------------------------------------
# GameEvents handlers
# ----------------------------------------------------------------------------

func _signal_table() -> Dictionary[StringName, Callable]:
	return {
		&"level_started": _on_level_started,
		&"operator_placed": _on_operator_placed,
		&"operator_removed": _on_operator_removed,
		&"operator_rotated": _on_operator_rotated,
		&"placement_rejected": _on_placement_rejected,
		&"pulse_started": _on_pulse_started,
		&"wave_rewound": _on_wave_rewound,
		&"cascade_event": _on_cascade_event,
		&"turn_finished": _on_turn_finished,
		&"level_finished": _on_level_finished,
		&"ui_pressed": _on_ui_pressed,
		&"ui_focus_moved": _on_ui_focus_moved,
	}


func _connect_events() -> void:
	if _events == null:
		return
	var table: Dictionary[StringName, Callable] = _signal_table()
	for signal_name: StringName in table:
		var callback: Callable = table[signal_name]
		if _events.has_signal(signal_name) and not _events.is_connected(signal_name, callback):
			_events.connect(signal_name, callback)


func _disconnect_events() -> void:
	if _events == null or not is_instance_valid(_events):
		return
	var table: Dictionary[StringName, Callable] = _signal_table()
	for signal_name: StringName in table:
		var callback: Callable = table[signal_name]
		if _events.has_signal(signal_name) and _events.is_connected(signal_name, callback):
			_events.disconnect(signal_name, callback)


func _on_level_started(session: RefCounted) -> void:
	_chaos_alarm = 0
	_queue.clear()
	_track_mood_session(session)
	_level_world = _session_world(session)


# World (1-5) of the level `session` plays, 0 when it cannot be told.
func _session_world(session: Object) -> int:
	if session == null or not is_instance_valid(session):
		return 0
	var level: Variant = session.get(&"level")
	if not (level is Object) or not is_instance_valid(level):
		return 0
	var level_object: Object = level
	var world: int = _as_int(level_object.get(&"world"), 0)
	if world >= 1 and world <= GameTypes.WORLD_COUNT:
		return world
	var number: int = _as_int(level_object.get(&"number"), 0)
	return GameTypes.world_of(number) if number >= 1 else 0


func _on_operator_placed(op_type: int, _pos: Vector2i) -> void:
	var pitch: float = 1.0
	if op_type >= 0 and op_type < PLACE_PITCHES.size():
		pitch = PLACE_PITCHES[op_type]
	play_pitched(&"place", pitch)


func _on_operator_removed(_pos: Vector2i) -> void:
	play(&"remove")


func _on_operator_rotated(_pos: Vector2i) -> void:
	play(&"rotate")


func _on_placement_rejected(_pos: Vector2i) -> void:
	play(&"reject")


func _on_pulse_started(_turn: int) -> void:
	_pulse_plays = true
	play(&"pulse")


func _on_wave_rewound(_turn: int, _to_first: bool) -> void:
	# The rebuilt session starts with a clean alarm state and no queued sounds
	# of the waves that were undone.
	_chaos_alarm = 0
	_queue.clear()
	play(&"rewind")


func _on_ui_pressed() -> void:
	play(&"ui_press")


func _on_ui_focus_moved() -> void:
	play(&"ui_focus")


func _on_cascade_event(event: Dictionary) -> void:
	if _as_bool(event.get("skipped")):
		# A skip's burst: no cluster of sounds (see the header).
		if _as_name(event.get("t")) == &"entropy":
			var skipped_chaos: Variant = event.get("chaos")
			if typeof(skipped_chaos) == TYPE_FLOAT or typeof(skipped_chaos) == TYPE_INT:
				var skipped_value: float = skipped_chaos
				_check_chaos(skipped_value, true)
				_mood_chaos = skipped_value
		return
	match _as_name(event.get("t")):
		&"spawn":
			play(&"spawn")
		&"move":
			play(&"move")
		&"collect":
			var pitch: float = collect_pitch(_as_int(event.get("density"), 1))
			var refined: bool = _as_bool(event.get("refined"))
			play_pitched(&"collect_refined" if refined else &"collect", pitch)
		&"lost":
			play(&"lost")
		&"operate":
			_play_operate(event)
		&"combo":
			_play_combo(event)
		&"entropy":
			var chaos: Variant = event.get("chaos")
			if typeof(chaos) == TYPE_FLOAT or typeof(chaos) == TYPE_INT:
				var chaos_value: float = chaos
				_check_chaos(chaos_value)
				_mood_chaos = chaos_value


func _on_turn_finished(result: RefCounted) -> void:
	_pulse_plays = false
	if result == null:
		return
	var chaos_after: Variant = result.get(&"chaos_after")
	if typeof(chaos_after) == TYPE_FLOAT or typeof(chaos_after) == TYPE_INT:
		_mood_chaos = chaos_after
	# No chord for a turn that ends the try without a win (overload, stasis,
	# incomplete): the perfect flag ignores a missed need.
	if GameTypes.celebrates(_as_bool(result.get(&"perfect")), _as_name(result.get(&"outcome"))):
		if play_pitched(&"perfect_turn", chord_pitch(&"perfect_turn")):
			_last_perfect_msec = _now()


func _on_level_finished(summary: Dictionary) -> void:
	match _as_name(summary.get("outcome")):
		&"win":
			# Leave room for a perfect-turn chord that has only just started.
			var delay: float = 0.0
			if _now() - _last_perfect_msec < 500:
				delay = 0.7
			if _as_int(summary.get("near_miss_bonus"), 0) > 0:
				play_delayed(&"near_miss", delay, chord_pitch(&"near_miss"))
				delay += 0.8
			var phrase: StringName = level_complete_sound(summary)
			play_delayed(phrase, delay, chord_pitch(phrase))
		&"overload":
			play(&"overload_warning")
			play_delayed(&"level_failed", 0.7)
		&"stasis":
			play(&"stasis_warning")
			play_delayed(&"level_failed", 0.7)
		&"incomplete":
			play(&"level_failed")


func _on_audio_unlocked() -> void:
	_update_music(0.0)


# One sound per distinct action kind of an "operate" event (at most two, so a
# busy operator stays readable), falling back to the event's dominant kind.
func _play_operate(event: Dictionary) -> void:
	var kinds: Array[StringName] = []
	var copies: int = 0
	var actions: Variant = event.get("actions")
	if actions is Array:
		var action_list: Array = actions
		for item: Variant in action_list:
			if not item is Dictionary:
				continue
			var action: Dictionary = item
			var action_kind: StringName = _as_name(action.get("kind"))
			if action_kind != &"" and not kinds.has(action_kind):
				kinds.append(action_kind)
			if action_kind == &"duplicate":
				var action_outputs: Variant = action.get("outputs")
				if action_outputs is Array:
					var output_ids: Array = action_outputs
					copies = maxi(copies, output_ids.size())
	var dominant: StringName = _as_name(event.get("kind"))
	if kinds.is_empty() and dominant != &"":
		kinds.append(dominant)
	elif kinds.has(dominant):
		# The dominant kind goes first, so it wins when sounds have to be dropped.
		kinds.erase(dominant)
		kinds.push_front(dominant)

	var played: int = 0
	for kind: StringName in kinds:
		if played >= 2:
			break
		if not OPERATE_SOUNDS.has(kind):
			continue
		var sound: StringName = OPERATE_SOUNDS[kind]
		var pitch: float = 1.0
		if kind == &"merge":
			pitch = 1.0 + 0.06 * float(clampi(_max_output_density(event), 2, 9) - 2)
		elif kind == &"duplicate" and copies >= 3:
			sound = &"duplicate_triple"
		if play_pitched(sound, pitch):
			played += 1


func _play_combo(event: Dictionary) -> void:
	var combo_id: StringName = _as_name(event.get("id"))
	if COMBO_SOUNDS.has(combo_id):
		var entry: Array = COMBO_SOUNDS[combo_id]
		var sound: StringName = entry[0]
		var pitch: float = entry[1]
		play_pitched(sound, pitch * chord_pitch(sound))
		return
	# A combo this table does not know: pick the chord by its multiplier.
	var multiplier: int = _as_int(event.get("multiplier"), 2)
	var chord: StringName = &"combo_2"
	if multiplier >= 5:
		chord = &"combo_5"
	elif multiplier >= 3:
		chord = &"combo_3"
	play_pitched(chord, chord_pitch(chord))


func _max_output_density(event: Dictionary) -> int:
	var best: int = 0
	var outputs: Variant = event.get("outputs")
	if outputs is Array:
		var output_list: Array = outputs
		for item: Variant in output_list:
			if item is Dictionary:
				var output: Dictionary = item
				best = maxi(best, _as_int(output.get("density"), 0))
	return best


# Warns once each time chaos enters the band next to a threshold; `quiet`
# (a skipped burst) moves the state only.
func _check_chaos(chaos: float, quiet: bool = false) -> void:
	var limits: Vector2 = _chaos_limits()
	var alarm: int = 0
	if chaos >= limits.y - WARNING_MARGIN:
		alarm = 1
	elif chaos <= limits.x + WARNING_MARGIN:
		alarm = -1
	if alarm != _chaos_alarm:
		_chaos_alarm = alarm
		if quiet:
			return
		if alarm > 0:
			play(&"overload_warning")
		elif alarm < 0:
			play(&"stasis_warning")


# x = stagnation threshold, y = overload threshold of the current session
# (the GameTypes defaults when there is none).
func _chaos_limits() -> Vector2:
	var limits: Vector2 = Vector2(5.0, 95.0)
	if _events == null or not is_instance_valid(_events):
		return limits
	var session: Variant = _events.get(&"current_session")
	if not (session is Object) or not is_instance_valid(session):
		return limits
	var session_object: Object = session
	var entropy: Variant = session_object.get(&"entropy")
	if not (entropy is Object) or not is_instance_valid(entropy):
		return limits
	var entropy_object: Object = entropy
	var low: Variant = entropy_object.get(&"stagnation_threshold")
	var high: Variant = entropy_object.get(&"overload_threshold")
	if typeof(low) == TYPE_FLOAT or typeof(low) == TYPE_INT:
		limits.x = low
	if typeof(high) == TYPE_FLOAT or typeof(high) == TYPE_INT:
		limits.y = high
	return limits


# ----------------------------------------------------------------------------
# Atmosphere: mood, reverb, key
# ----------------------------------------------------------------------------

# Starts following `session` (a GameSession, or null for the neutral mood).
func _track_mood_session(session: Object) -> void:
	# A board left in the middle of a pulse sends no turn_finished; its session
	# goes then, so the budget of a still picture is back (_warmup_budget()).
	_pulse_plays = false
	_mood_entropy = null
	_mood_session = null
	_mood_chaos = 50.0
	if session == null or not is_instance_valid(session):
		return
	_mood_session = weakref(session)
	var entropy: Variant = session.get(&"entropy")
	if entropy is EntropyManager:
		_mood_entropy = entropy
	var chaos: Variant = session.get(&"chaos")
	if typeof(chaos) == TYPE_FLOAT or typeof(chaos) == TYPE_INT:
		_mood_chaos = chaos


# Notices a level being left (or another one being entered) without its
# own signal: GameEvents.current_session is the truth while bound.
func _follow_current_session() -> void:
	if _events == null or not is_instance_valid(_events):
		return
	var current: Variant = _events.get(&"current_session")
	var current_object: Object = null
	if current is Object and is_instance_valid(current):
		current_object = current
	var tracked: Object = null
	if _mood_session != null:
		var ref: Variant = _mood_session.get_ref()
		if ref is Object:
			tracked = ref
	# A tracked session that was freed also counts as a change.
	if current_object != tracked or (_mood_session != null and tracked == null):
		_track_mood_session(current_object)


## The mood position the atmosphere is heading to (mood_override when set).
func get_mood_target() -> float:
	if not is_nan(mood_override):
		return clampf(mood_override, -1.0, 1.0)
	return EntropyMood.position_for(_mood_entropy, _mood_chaos)


func _update_mood(delta: float) -> void:
	_follow_current_session()
	var step: float = MOOD_RAMP_PER_SEC * maxf(delta, 0.0)
	_mood_position = move_toward(_mood_position, get_mood_target(), step)
	if _mood_position != _mood_applied:
		_apply_reverb()
	if _music_started:
		key_cycle.advance(delta, EntropyMood.key_bias(_mood_position))
	_apply_key_volumes()


func _apply_reverb() -> void:
	_mood_applied = _mood_position
	if _reverb == null:
		return
	_reverb.wet = EntropyMood.reverb_wet(_mood_position)
	_reverb.room_size = EntropyMood.reverb_room(_mood_position)
	_reverb.damping = EntropyMood.reverb_damping(_mood_position)
	_reverb.spread = EntropyMood.reverb_spread(_mood_position)


# Equal-power gains of the C and F layers; C alone while no music plays.
# Written only when they changed (_key_gains_applied).
func _apply_key_volumes() -> void:
	var gain_c: float = key_cycle.gain_c() if _music_started else 1.0
	var gain_f: float = key_cycle.gain_f() if _music_started else 0.0
	var gains: Vector2 = Vector2(gain_c, gain_f)
	if gains == _key_gains_applied:
		return
	_key_gains_applied = gains
	key_bus_writes += 1
	_set_bus_linear(MUSIC_C_BUS, gain_c)
	_set_bus_linear(MUSIC_F_BUS, gain_f)


# ----------------------------------------------------------------------------
# Voices
# ----------------------------------------------------------------------------

func _build_players() -> void:
	if not _players.is_empty():
		return
	for i: int in range(POOL_SIZE):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "Sfx%d" % i
		player.bus = SFX_BUS
		add_child(player)
		_players.append(player)
		_voice_sound.append(&"")
	_voice_start.resize(POOL_SIZE)
	_voice_end.resize(POOL_SIZE)
	_voice_priority.resize(POOL_SIZE)
	for layer: StringName in AudioSynth.MUSIC_LAYERS:
		var music: AudioStreamPlayer = AudioStreamPlayer.new()
		music.name = String(layer).to_pascal_case()
		music.bus = _music_bus_for(layer)
		var gain_db: float = MUSIC_GAIN_DB.get(layer, -12.0)
		music.volume_db = gain_db
		add_child(music)
		_music_players.append(music)


# Playback needs the scene tree. Outside it (unit tests run before the tree
# exists) everything else still happens, so the bookkeeping can be tested.
func _start_player(player: AudioStreamPlayer, from_sec: float = 0.0) -> void:
	if player.is_inside_tree():
		player.play(from_sec)


func _now() -> int:
	return clock_override_msec if clock_override_msec >= 0 else Time.get_ticks_msec()


func _active_voice_count(now: int) -> int:
	var count: int = 0
	for i: int in range(_voice_end.size()):
		if _voice_end[i] > now:
			count += 1
	return count


# The player a new sound should use, or -1 when it has to be dropped. A sound
# that already holds `max_voices` restarts its own oldest voice; otherwise a
# free player is used; otherwise the least important (then oldest) voice is
# stolen, but never from a sound more important than the new one.
func _pick_voice(sfx: StringName, priority: int, max_voices: int, now: int) -> int:
	var free: int = -1
	var same_count: int = 0
	var same_oldest: int = -1
	var steal: int = -1
	for i: int in range(_players.size()):
		if _voice_end[i] <= now:
			if free < 0:
				free = i
			continue
		if _voice_sound[i] == sfx:
			same_count += 1
			if same_oldest < 0 or _voice_start[i] < _voice_start[same_oldest]:
				same_oldest = i
		if steal < 0 or _voice_priority[i] < _voice_priority[steal] \
				or (_voice_priority[i] == _voice_priority[steal] and _voice_start[i] < _voice_start[steal]):
			steal = i
	if same_count >= max_voices and same_oldest >= 0:
		return same_oldest
	if free >= 0:
		return free
	if steal >= 0 and _voice_priority[steal] <= priority:
		return steal
	return -1


func _flush_queue(now: int) -> void:
	if _queue.is_empty():
		return
	var index: int = 0
	while index < _queue.size():
		var entry: Dictionary = _queue[index]
		var at: int = entry["at"]
		if at > now:
			index += 1
			continue
		_queue.remove_at(index)
		var sfx: StringName = entry["sfx"]
		var pitch: float = entry["pitch"]
		var volume: float = entry["volume"]
		play_pitched(sfx, pitch, volume)


# ----------------------------------------------------------------------------
# Synthesis
# ----------------------------------------------------------------------------

# The stream for `sound`, finishing its synthesis now when needed.
func _stream_for(sound: StringName) -> AudioStreamWAV:
	if _streams.has(sound):
		return _streams[sound]
	var job: AudioSynth.Job = _job_for(sound)
	if job == null:
		return null
	job.finish()
	_keep(job)
	return job.stream


func _job_for(sound: StringName) -> AudioSynth.Job:
	if _jobs.has(sound):
		return _jobs[sound]
	var job: AudioSynth.Job = AudioSynth.build(sound)
	if job != null:
		_jobs[sound] = job
	return job


# Every sound synthesis makes: the sound effects, their F variants and the
# music layers.
func _all_sounds() -> Array[StringName]:
	var sounds: Array[StringName] = []
	sounds.assign(AudioSynth.SFX_NAMES)
	for variant: StringName in AudioSynth.KEY_F_VARIANTS.values():
		sounds.append(variant)
	sounds.append_array(AudioSynth.MUSIC_LAYERS)
	return sounds


func _keep(job: AudioSynth.Job) -> void:
	_streams[job.name] = job.stream
	_jobs.erase(job.name)
	synthesis_usec += job.usec


# Works on the sounds that are not ready yet for about `budget_usec`.
func _warm_up(budget_usec: int) -> void:
	if _pending.is_empty():
		return
	var deadline: int = Time.get_ticks_usec() + budget_usec
	while not _pending.is_empty():
		var sound: StringName = _pending[0]
		if _streams.has(sound):
			_pending.remove_at(0)
			continue
		var job: AudioSynth.Job = _job_for(sound)
		if job == null:
			_pending.remove_at(0)
			continue
		var remaining: int = deadline - Time.get_ticks_usec()
		if remaining <= 0:
			return
		if not job.step(remaining):
			return
		_keep(job)
		_pending.remove_at(0)


# ----------------------------------------------------------------------------
# Music
# ----------------------------------------------------------------------------

func _update_music(delta: float) -> void:
	if not _music_started:
		if not _music_enabled or _music_hold or _music_players.is_empty() or not _is_unlocked():
			return
		for layer: StringName in AudioSynth.MUSIC_LAYERS:
			if not _streams.has(layer):
				return
		_start_music()
		return
	if _music_fade < 1.0:
		_music_fade = minf(_music_fade + delta / MUSIC_FADE_SEC, 1.0)
		_apply_bus_volumes()


func _start_music() -> void:
	_music_fade = 0.0
	_apply_bus_volumes()
	key_cycle.reset(EntropyMood.key_bias(_mood_position))
	# Each layer starts somewhere else in its loop, so no two sessions begin
	# with the same combination; a C layer and its F partner ("_f") share one
	# position, so the key changes line up with the same swell.
	var offsets: Dictionary[String, float] = {}
	for i: int in range(_music_players.size()):
		var layer: StringName = AudioSynth.MUSIC_LAYERS[i]
		var stream: AudioStreamWAV = _streams[layer]
		var player: AudioStreamPlayer = _music_players[i]
		player.stream = stream
		var family: String = String(layer).trim_suffix("_f")
		if not offsets.has(family):
			offsets[family] = randf() * 64.0
		var offset: float = offsets[family]
		_start_player(player, fmod(offset, maxf(stream.get_length(), 0.001)))
	_music_started = true
	_apply_key_volumes()


func _stop_music() -> void:
	for player: AudioStreamPlayer in _music_players:
		player.stop()
	_music_started = false
	_music_fade = 0.0
	key_cycle.reset()
	_apply_key_volumes()


# The bus of a music layer: MusicC / MusicF for a layer in one key, Music for
# a layer that fits both (AudioSynth.MUSIC_LAYER_KEYS).
func _music_bus_for(layer: StringName) -> StringName:
	var key: StringName = AudioSynth.MUSIC_LAYER_KEYS.get(layer, &"")
	if key == MusicKeyCycle.KEY_C:
		return MUSIC_C_BUS
	if key == MusicKeyCycle.KEY_F:
		return MUSIC_F_BUS
	return MUSIC_BUS


# ----------------------------------------------------------------------------
# Buses, volumes, saving
# ----------------------------------------------------------------------------

# Creates the bus when the layout does not have it. Never touches Master.
# It grows bus_count instead of calling the AudioServer's add_bus: on the web
# (sample playback) Godot 4.6's add_bus() at the end puts the browser's copy
# of the new bus one place too far left (Bus.addAt(-1) -> move(id, -1) ->
# splice(-2)), so from then on the engine's bus N and the browser's bus N are
# different buses: the Master unmute after the first gesture and every bus
# volume land on the wrong bus, and the game stays silent. Setting the count
# appends in order on both sides (Bus.setCount()).
func _ensure_bus(bus: StringName) -> void:
	if AudioServer.get_bus_index(bus) >= 0:
		return
	AudioServer.bus_count = AudioServer.bus_count + 1
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus)
	AudioServer.set_bus_send(index, MASTER_BUS)


# The whole layout of the header: creates what is missing, puts the buses in
# an order where each one sends to a bus on its left (a send to the right is
# ignored by the mixer), sets the sends and finds or adds the reverb.
func _ensure_buses() -> void:
	var chain: Array[StringName] = [REVERB_BUS, SFX_BUS, MUSIC_BUS, MUSIC_C_BUS, MUSIC_F_BUS]
	for bus: StringName in chain:
		_ensure_bus(bus)
	# Moving a bus keeps its effects, and sends are kept by name.
	var previous: int = 0
	for bus: StringName in chain:
		var index: int = AudioServer.get_bus_index(bus)
		if index <= previous:
			AudioServer.move_bus(index, -1)
			index = AudioServer.get_bus_index(bus)
		previous = index
	AudioServer.set_bus_send(AudioServer.get_bus_index(REVERB_BUS), MASTER_BUS)
	AudioServer.set_bus_send(AudioServer.get_bus_index(SFX_BUS), REVERB_BUS)
	AudioServer.set_bus_send(AudioServer.get_bus_index(MUSIC_BUS), REVERB_BUS)
	AudioServer.set_bus_send(AudioServer.get_bus_index(MUSIC_C_BUS), MUSIC_BUS)
	AudioServer.set_bus_send(AudioServer.get_bus_index(MUSIC_F_BUS), MUSIC_BUS)
	var reverb_index: int = AudioServer.get_bus_index(REVERB_BUS)
	_reverb = null
	for effect_index: int in range(AudioServer.get_bus_effect_count(reverb_index)):
		var effect: AudioEffect = AudioServer.get_bus_effect(reverb_index, effect_index)
		if effect is AudioEffectReverb:
			_reverb = effect
			break
	if _reverb == null:
		_reverb = AudioEffectReverb.new()
		_reverb.predelay_msec = 30.0
		_reverb.predelay_feedback = 0.2
		_reverb.hipass = 0.15
		_reverb.dry = 1.0
		AudioServer.add_bus_effect(reverb_index, _reverb)
	_mood_applied = INF
	_key_gains_applied = Vector2(INF, INF)
	_apply_reverb()
	_apply_key_volumes()


func _apply_bus_volumes() -> void:
	_set_bus_linear(SFX_BUS, _sfx_volume)
	# The music fade is done on the bus because that also works for sample
	# playback on the web, where a playing stream's own volume is fixed.
	_set_bus_linear(MUSIC_BUS, _music_volume * _music_fade * _music_fade)


func _set_bus_linear(bus: StringName, linear: float) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0:
		return
	var db: float = SILENT_DB if linear <= 0.0001 else maxf(linear_to_db(linear), SILENT_DB)
	AudioServer.set_bus_volume_db(index, db)


func _clamp_volume(linear: float, fallback: float) -> float:
	if is_nan(linear):
		return fallback
	return clampf(linear, 0.0, 1.0)


func _restore_volumes() -> void:
	if _save == null or not _save.has_method(&"get_value"):
		return
	var sfx: Variant = _save.call(&"get_value", SAVE_SECTION, SAVE_KEY_SFX, DEFAULT_SFX_VOLUME)
	var music: Variant = _save.call(&"get_value", SAVE_SECTION, SAVE_KEY_MUSIC, DEFAULT_MUSIC_VOLUME)
	_sfx_volume = _saved_volume(sfx, DEFAULT_SFX_VOLUME)
	_music_volume = _saved_volume(music, DEFAULT_MUSIC_VOLUME)


func _saved_volume(value: Variant, fallback: float) -> float:
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return fallback
	var number: float = value
	return _clamp_volume(number, fallback)


func _store(key: String, value: float) -> void:
	if _save != null and is_instance_valid(_save) and _save.has_method(&"set_value"):
		_save.call(&"set_value", SAVE_SECTION, key, value)


# False on the web until the player's first gesture (AudioInit owns that).
func _is_unlocked() -> bool:
	if _audio_init == null or not is_instance_valid(_audio_init):
		return true
	return _as_bool(_audio_init.get(&"audio_initialized"))


# ----------------------------------------------------------------------------
# Small helpers for untyped event data
# ----------------------------------------------------------------------------

func _count(counts: Dictionary[StringName, int], sfx: StringName) -> void:
	var before: int = counts.get(sfx, 0)
	counts[sfx] = before + 1


func _as_name(value: Variant) -> StringName:
	if typeof(value) == TYPE_STRING_NAME or typeof(value) == TYPE_STRING:
		return StringName(str(value))
	return &""


func _as_int(value: Variant, fallback: int) -> int:
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		var number: float = value
		return int(number)
	return fallback


func _as_bool(value: Variant) -> bool:
	return typeof(value) == TYPE_BOOL and value == true
