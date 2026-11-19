extends RefCounted
## Procedural sound synthesis: every sound in the game is computed here from
## oscillators and filtered noise. The project ships no audio files.
##
##     const AudioSynth := preload("res://src/systems/audio_synth.gd")
##     var job: AudioSynth.Job = AudioSynth.build(&"collect")
##     job.finish()                       # or job.step(3000) once per frame
##     var stream: AudioStreamWAV = job.stream
##
## Pure code, no scene tree. A sound is described as a Job: a list of Voices
## (one oscillator or noise source with an envelope) plus optional post steps.
## A Job renders in small blocks, so the caller can spread the work over frames
## (GDScript synthesis is slow and a web export has one thread). The result is
## a 16-bit mono AudioStreamWAV, normalised to TARGET_PEAK so it never clips.
##
## build(name) knows every name in SFX_NAMES and MUSIC_LAYERS, and the F
## variants of KEY_F_VARIANTS (see "MUSIC IN TWO KEYS"). Sound effects
## are one-shots that start and end at silence. Music layers are loops whose
## voices wrap around the loop end, so they repeat without a click.
##
## MUSIC IN TWO KEYS (spec 15.13): the music flows between C major and F major
## (I <-> IV). MUSIC_LAYER_KEYS gives each layer's key: the drone, the pad and
## the second bell layer exist twice, once in C (root C, B natural) and once
## in F (root F, B flat), voiced so each note of one moves by a step or less
## to its partner in the other; the first bell layer uses only notes common
## to both keys and plays all the time. AudioManager crossfades the C and F
## layers (music_key_cycle.gd). The sound effects are in C; AudioManager
## raises the tonal ones a fourth (KEY_F_PITCH) while F is the key, by
## playing them faster. That would also raise the formants of a sung vowel
## by a third and blur it into another vowel, so the two sounds that sing
## (perfect_turn, level_complete_5) have a pre-rendered F variant instead
## (KEY_F_VARIANTS): every note a fourth higher, the formant centres where
## they are. build() knows the variants; they are not in SFX_NAMES, because
## nobody plays them by name: AudioManager swaps one in when it raises the
## sound to F.
##
## LEVEL COMPLETE (spec 9: "a satisfying musical phrase matching the world's
## theme"). There is one phrase per world, level_complete_1 .. _5, picked with
## level_complete_sound(world); plain level_complete is the world-neutral
## phrase, used when the world is not known. All are in C, so AudioManager
## raises them a fourth in F like the other chords. The themes:
##   1 Accumulation    notes enter one by one and keep sounding, so the chord
##                     piles up from the bass to the top
##   2 Resolution      a dominant seventh (G B D F) that resolves to C major,
##                     the leading notes stepping into place
##   3 Multiplication  every note comes doubled (note, then its octave) and
##                     the pairs come closer; it lands on C over three octaves
##   4 Division        one high glassy note splits into two, then four, and
##                     the pieces settle onto C major
##   5 Equilibrium     two voices in contrary motion meet in the middle, over
##                     a balanced chord and the sung "ah" of the vowel pad
##
## EQUILIBRIUM VOICE (spec 9: "EQUILIBRIUM vocal sample + harmonic resolution
## chord"). The game has no samples, so perfect_turn sings it: a vowel pad
## built additively, every harmonic of the sung note weighted by the formant
## resonances of a vowel (formant_partials(), VOWEL_FORMANTS), with a slightly
## detuned double of the low harmonics for a choir-like shimmer and a breath
## of band noise. Over the resolution chord it glides through the vowels of
## the word, "eh" -> "ee" -> "oo" (e-QUI-li-BRI-um), by crossfading one pad
## per vowel. It is a vocal colour, not intelligible speech: consonants cannot
## be made this way, so the word itself is not spoken.

enum Wave { SINE, TRIANGLE, SAW, SQUARE, FM, NOISE_LOW, NOISE_HIGH, NOISE_BAND }

## Sample rate of sound effects.
const SFX_RATE: int = 22050
## Sample rate of music layers (soft low tones; half the work of SFX_RATE).
const MUSIC_RATE: int = 11025
## Samples rendered between two looks at the clock.
const BLOCK_SAMPLES: int = 1024
const PEAK_BLOCK_SAMPLES: int = 8192
## Peak of every finished sound, as a fraction of full scale.
const TARGET_PEAK: float = 0.9
const FULL_SCALE: float = 32767.0
const NOISE_SCALE: float = 2.0 / 2147483648.0
## Highest boost given to low-passed noise to make up for the filter's loss.
const MAX_NOISE_MAKEUP: float = 12.0

## Every sound effect build() can make.
const SFX_NAMES: Array[StringName] = [
	&"ui_press", &"ui_focus",
	&"place", &"rotate", &"remove", &"reject",
	&"pulse", &"rewind", &"spawn", &"move", &"pass",
	&"merge", &"shatter", &"refine", &"collapse",
	&"duplicate", &"duplicate_triple", &"fragment",
	&"collect", &"collect_refined", &"lost",
	&"combo_2", &"combo_3", &"combo_5",
	&"perfect_turn", &"near_miss",
	&"overload_warning", &"stasis_warning",
	&"level_complete", &"level_failed",
	&"level_complete_1", &"level_complete_2", &"level_complete_3",
	&"level_complete_4", &"level_complete_5",
]

## Sound effect -> its F major variant, rendered a fourth higher with the
## vowel formants held where they are (see "MUSIC IN TWO KEYS" above).
const KEY_F_VARIANTS: Dictionary = {
	&"perfect_turn": &"perfect_turn_f",
	&"level_complete_5": &"level_complete_5_f",
}
## Pitch ratio of a fourth (C major -> F major): 2^(5/12).
const KEY_F_PITCH: float = 1.3348398541700344

## The level-complete phrase of each world, world 1 first (see the header).
const LEVEL_COMPLETE_SOUNDS: Array[StringName] = [
	&"level_complete_1", &"level_complete_2", &"level_complete_3",
	&"level_complete_4", &"level_complete_5",
]

## Vowel -> its formants as [centre Hz, bandwidth Hz, gain] (a high voice,
## after Peterson and Barney; bandwidths widened so a sparse harmonic series
## still lands in each resonance).
const VOWEL_FORMANTS: Dictionary = {
	&"ah": [[850.0, 130.0, 1.0], [1220.0, 150.0, 0.55], [2810.0, 220.0, 0.2]],
	&"eh": [[610.0, 120.0, 1.0], [2330.0, 180.0, 0.45], [2990.0, 240.0, 0.2]],
	&"ee": [[310.0, 100.0, 1.0], [2790.0, 200.0, 0.4], [3310.0, 260.0, 0.2]],
	&"oo": [[370.0, 100.0, 1.0], [950.0, 140.0, 0.35], [2670.0, 220.0, 0.1]],
}
## Highest harmonic a vowel pad uses, and the weakest one it keeps (relative
## to its strongest).
const VOWEL_MAX_HZ: float = 4000.0
const VOWEL_MIN_PARTIAL: float = 0.08

## The looping layers of the ambient music bed. Their lengths (8, 11, 13 and
## 17 seconds) share no factor, so the combination repeats only after hours.
## The "_f" layers are the F major partners of the C major layers of the same
## name and have the same length (see MUSIC_LAYER_KEYS).
const MUSIC_LAYERS: Array[StringName] = [
	&"music_drone", &"music_pad", &"music_bells_a", &"music_bells_b",
	&"music_drone_f", &"music_pad_f", &"music_bells_b_f",
]

## Music layer -> its key: &"C", &"F", or &"" for a layer that fits both and
## always plays.
const MUSIC_LAYER_KEYS: Dictionary = {
	&"music_drone": &"C",
	&"music_pad": &"C",
	&"music_bells_a": &"",
	&"music_bells_b": &"C",
	&"music_drone_f": &"F",
	&"music_pad_f": &"F",
	&"music_bells_b_f": &"F",
}

# Note frequencies (equal temperament, A4 = 440 Hz). The sound effects are
# written in C major pentatonic so overlapping sounds stay consonant; the
# music adds B (C major) and B flat (F major).
const A2: float = 110.0
const C3: float = 130.81
const D3: float = 146.83
const E3: float = 164.81
const F3: float = 174.61
const G3: float = 196.0
const A3: float = 220.0
const BB3: float = 233.08
const B3: float = 246.94
const C4: float = 261.63
const D4: float = 293.66
const E4: float = 329.63
const F4: float = 349.23
const G4: float = 392.0
const A4: float = 440.0
const BB4: float = 466.16
const B4: float = 493.88
const C5: float = 523.25
const D5: float = 587.33
const E5: float = 659.25
const F5: float = 698.46
const G5: float = 783.99
const A5: float = 880.0
const B5: float = 987.77
const C6: float = 1046.5
const D6: float = 1174.66
const E6: float = 1318.51
const G6: float = 1567.98


## The sample loops, kept in one place. (Static functions of the script itself
## cannot be called from the Job inner class, so they live in their own class.)
class Dsp:
	extends RefCounted

	## Renders up to `max_samples` more samples of `v` into `buf` (added to what
	## is there). With `wrap` the voice continues at the start of the buffer when
	## it reaches the end. Returns the number of samples rendered.
	static func render_voice(v: Voice, buf: PackedFloat32Array, max_samples: int, wrap: bool) -> int:
		var size: int = buf.size()
		var body_end: int = v.length - v.release
		var rendered: int = 0
		while rendered < max_samples and v.cursor < v.length:
			var c: int = v.cursor
			var segment_end: int = body_end
			var gain_mul: float = 1.0
			var gain_add: float = 0.0
			if c < v.attack:
				segment_end = v.attack
				gain_add = v.amp / float(v.attack)
			elif c < body_end:
				gain_mul = v.decay
			else:
				if c == body_end:
					v.release_step = v.gain / float(v.release)
				segment_end = v.length
				gain_add = -v.release_step
			var at: int = v.start + c
			if wrap:
				at = at % size
			var count: int = mini(mini(segment_end - c, max_samples - rendered), size - at)
			if count <= 0:
				v.cursor = v.length  # ran past the end of a one-shot buffer
				break
			_run(v, buf, at, count, gain_mul, gain_add)
			v.cursor += count
			rendered += count
		return rendered

	# The inner loops. Everything is copied into locals first: member access in a
	# per-sample loop is what makes GDScript synthesis slow.
	static func _run(v: Voice, buf: PackedFloat32Array, at: int, count: int, gm: float, ga: float) -> void:
		var g: float = v.gain
		var ph: float = v.phase
		var inc: float = v.inc
		var gl: float = v.glide
		var end: int = at + count
		match v.wave:
			Wave.SINE:
				if gl == 1.0:
					for i: int in range(at, end):
						buf[i] += sin(ph) * g
						ph += inc
						g = g * gm + ga
				else:
					for i: int in range(at, end):
						buf[i] += sin(ph) * g
						ph += inc
						inc *= gl
						g = g * gm + ga
			Wave.TRIANGLE:
				for i: int in range(at, end):
					buf[i] += asin(sin(ph)) * 0.63661977 * g
					ph += inc
					inc *= gl
					g = g * gm + ga
			Wave.SAW:
				for i: int in range(at, end):
					buf[i] += (fposmod(ph, TAU) * 0.31830989 - 1.0) * g
					ph += inc
					inc *= gl
					g = g * gm + ga
			Wave.SQUARE:
				for i: int in range(at, end):
					buf[i] += tanh(sin(ph) * 3.0) * g
					ph += inc
					inc *= gl
					g = g * gm + ga
			Wave.FM:
				var mph: float = v.mod_phase
				var minc: float = v.mod_inc
				var index: float = v.mod_index
				var index_decay: float = v.mod_decay
				for i: int in range(at, end):
					buf[i] += sin(ph + sin(mph) * index) * g
					ph += inc
					mph += minc
					index *= index_decay
					g = g * gm + ga
				v.mod_phase = mph
				v.mod_index = index
			Wave.NOISE_LOW:
				var s: int = v.seed_state
				var lp: float = v.lp
				for i: int in range(at, end):
					s = (s * 1103515245 + 12345) & 0x7fffffff
					lp += inc * (float(s) * NOISE_SCALE - 1.0 - lp)
					buf[i] += lp * g
					inc *= gl
					g = g * gm + ga
				v.seed_state = s
				v.lp = lp
			Wave.NOISE_HIGH:
				var s: int = v.seed_state
				var lp: float = v.lp
				for i: int in range(at, end):
					s = (s * 1103515245 + 12345) & 0x7fffffff
					var x: float = float(s) * NOISE_SCALE - 1.0
					lp += inc * (x - lp)
					buf[i] += (x - lp) * g
					inc *= gl
					g = g * gm + ga
				v.seed_state = s
				v.lp = lp
			Wave.NOISE_BAND:
				var s: int = v.seed_state
				var lp: float = v.lp
				var lp2: float = v.lp2
				for i: int in range(at, end):
					s = (s * 1103515245 + 12345) & 0x7fffffff
					lp += inc * (float(s) * NOISE_SCALE - 1.0 - lp)
					lp2 += inc * 0.3 * (lp - lp2)
					buf[i] += (lp - lp2) * g
					inc *= gl
					g = g * gm + ga
				v.seed_state = s
				v.lp = lp
				v.lp2 = lp2
		v.gain = g
		v.phase = ph
		v.inc = inc

	## Applies one post step to buf[from:to]. `state` carries filter memory from
	## the previous block; the new state is returned.
	static func apply_post(step: Array, buf: PackedFloat32Array, from: int, to: int, state: float) -> float:
		if step.is_empty():
			return state
		var kind: StringName = step[0]
		match kind:
			&"clip":
				var drive: float = step[1]
				for i: int in range(from, to):
					buf[i] = tanh(buf[i] * drive)
			&"lowpass":
				var k: float = step[1]
				var lp: float = state
				for i: int in range(from, to):
					lp += k * (buf[i] - lp)
					buf[i] = lp
				return lp
			&"echo":
				var delay: int = step[1]
				var feedback: float = step[2]
				for i: int in range(maxi(from, delay), to):
					buf[i] += buf[i - delay] * feedback
		return state

	## Writes buf[from:to] x `scale` into `data` as little-endian 16-bit samples.
	static func write_pcm16(buf: PackedFloat32Array, data: PackedByteArray, from: int, to: int, scale: float) -> void:
		for i: int in range(from, to):
			data.encode_s16(i * 2, int(buf[i] * scale))

	## Wraps 16-bit mono PCM bytes in an AudioStreamWAV.
	static func make_stream(data: PackedByteArray, rate: int, loop: bool) -> AudioStreamWAV:
		var stream: AudioStreamWAV = AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = rate
		stream.stereo = false
		stream.data = data
		if loop:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = data.size() >> 1
		return stream


## One oscillator or noise source with an attack / decay / release envelope.
## Created through the Job builder methods; holds its own render state so it
## can be rendered a block at a time.
class Voice:
	extends RefCounted
	var wave: int = Wave.SINE
	## First sample in the job buffer, and length in samples.
	var start: int = 0
	var length: int = 0
	## Linear fade-in and fade-out lengths in samples (0 = none).
	var attack: int = 0
	var release: int = 0
	## Level reached at the end of the attack.
	var amp: float = 1.0
	## Per-sample gain multiplier between attack and release (1 = hold).
	var decay: float = 1.0
	## Oscillators: phase in radians and its per-sample step. Noise: `inc` is
	## the low-pass coefficient.
	var phase: float = 0.0
	var inc: float = 0.0
	## Per-sample multiplier on `inc` (pitch or filter sweep; 1 = none).
	var glide: float = 1.0
	# FM only.
	var mod_phase: float = 0.0
	var mod_inc: float = 0.0
	var mod_index: float = 0.0
	var mod_decay: float = 1.0
	# Noise only.
	var lp: float = 0.0
	var lp2: float = 0.0
	var seed_state: int = 1
	# Render state.
	var cursor: int = 0
	var gain: float = 0.0
	var release_step: float = 0.0


## A sound being built: voices, post steps, and the incremental renderer.
class Job:
	extends RefCounted
	var name: StringName = &""
	var rate: int = SFX_RATE
	## Length in samples.
	var length: int = 0
	## True for a seamless loop: voices wrap around the end of the buffer.
	var loop: bool = false
	var voices: Array[Voice] = []
	## Post steps, applied in order after the voices: [&"clip", drive],
	## [&"lowpass", coefficient], [&"echo", delay_samples, feedback].
	var post: Array[Array] = []
	## Finished sound; null until `done`.
	var stream: AudioStreamWAV = null
	var done: bool = false
	## Time spent rendering so far, in microseconds.
	var usec: int = 0
	## Peak of the mix before normalisation.
	var raw_peak: float = 0.0

	var _buf: PackedFloat32Array = PackedFloat32Array()
	var _data: PackedByteArray = PackedByteArray()
	var _stage: int = 0
	var _index: int = 0
	var _cursor: int = 0
	var _post_state: float = 0.0
	var _scale: float = 0.0
	var _noise_seed: int = 12345

	func _init(p_name: StringName = &"", seconds: float = 0.1, p_rate: int = SFX_RATE, p_loop: bool = false) -> void:
		name = p_name
		rate = p_rate
		loop = p_loop
		length = maxi(roundi(seconds * float(p_rate)), 16)

	## Length in seconds.
	func seconds() -> float:
		return float(length) / float(rate)

	## Adds an oscillator. `at` and `dur` are seconds; the pitch glides from
	## `f0` to `f1` Hz; `tau` is the decay time constant in seconds (0 = hold).
	func tone(wave: int, at: float, dur: float, f0: float, f1: float, amp: float, attack: float = 0.003, tau: float = 0.0, release: float = 0.02) -> Voice:
		var v: Voice = _voice(wave, at, dur, amp, attack, tau, release)
		v.inc = TAU * f0 / float(rate)
		if v.length > 0 and f1 > 0.0 and not is_equal_approx(f0, f1):
			v.glide = pow(f1 / f0, 1.0 / float(v.length))
		return v

	## Adds a two-operator FM voice (glassy, bell-like). The modulator runs at
	## `freq` x `ratio`; its depth starts at `index` and decays with `index_tau`.
	func fm(at: float, dur: float, freq: float, ratio: float, index: float, index_tau: float, amp: float, attack: float = 0.002, tau: float = 0.0, release: float = 0.02) -> Voice:
		var v: Voice = _voice(Wave.FM, at, dur, amp, attack, tau, release)
		v.inc = TAU * freq / float(rate)
		v.mod_inc = v.inc * ratio
		v.mod_index = index
		if index_tau > 0.0:
			v.mod_decay = exp(-1.0 / (index_tau * float(rate)))
		return v

	## Adds filtered noise. `mode` is Wave.NOISE_LOW / NOISE_HIGH / NOISE_BAND;
	## the cutoff sweeps from `fc0` to `fc1` Hz.
	func noise(mode: int, at: float, dur: float, fc0: float, fc1: float, amp: float, attack: float = 0.003, tau: float = 0.0, release: float = 0.02) -> Voice:
		var v: Voice = _voice(mode, at, dur, amp, attack, tau, release)
		var k0: float = _coefficient(fc0)
		var k1: float = _coefficient(fc1) if fc1 > 0.0 else k0
		v.inc = k0
		if v.length > 0 and not is_equal_approx(k0, k1):
			v.glide = pow(k1 / k0, 1.0 / float(v.length))
		if mode != Wave.NOISE_HIGH:
			# A one-pole low-pass leaves little of white noise: make up for it.
			var k: float = sqrt(k0 * k1)
			v.amp *= minf(1.0 / sqrt(k / (2.0 - k)), MAX_NOISE_MAKEUP)
		_noise_seed = (_noise_seed * 1103515245 + 12345) & 0x7fffffff
		v.seed_state = _noise_seed
		return v

	## Adds a sine that fills the whole buffer at a constant level with no
	## envelope. For loops: use a frequency with a whole number of cycles in
	## the loop (a multiple of 1 / seconds()) and it repeats seamlessly.
	func sustain(freq: float, amp: float) -> Voice:
		var v: Voice = Voice.new()
		v.wave = Wave.SINE
		v.length = length
		v.amp = amp
		v.gain = amp
		v.inc = TAU * freq / float(rate)
		voices.append(v)
		return v

	func add_post(step: Array) -> void:
		post.append(step)

	## Renders for about `budget_usec` microseconds (a negative budget means
	## "until finished"). Returns true once the sound is finished.
	func step(budget_usec: int) -> bool:
		if done:
			return true
		var began: int = Time.get_ticks_usec()
		var deadline: int = began + budget_usec
		while not done:
			_advance()
			if budget_usec >= 0 and Time.get_ticks_usec() >= deadline:
				break
		usec += Time.get_ticks_usec() - began
		return done

	## Renders everything that is left, in one go.
	func finish() -> void:
		step(-1)

	func _coefficient(cutoff_hz: float) -> float:
		return clampf(1.0 - exp(-TAU * cutoff_hz / float(rate)), 0.0005, 0.999)

	func _voice(wave: int, at: float, dur: float, amp: float, attack: float, tau: float, release: float) -> Voice:
		var v: Voice = Voice.new()
		v.wave = wave
		v.amp = amp
		v.start = maxi(roundi(at * float(rate)), 0)
		var count: int = roundi(dur * float(rate))
		if loop:
			v.start = v.start % length
			count = mini(count, length)
		else:
			count = mini(count, length - v.start)
		if count < 4:
			return v  # nothing audible fits: the voice is not added
		v.length = count
		v.attack = clampi(roundi(attack * float(rate)), 1, count >> 1)
		v.release = clampi(roundi(release * float(rate)), 1, count - v.attack)
		if tau > 0.0:
			v.decay = exp(-1.0 / (tau * float(rate)))
		voices.append(v)
		return v

	# One block of work on the current stage.
	func _advance() -> void:
		match _stage:
			0:  # allocate (resize zero-fills)
				_buf.resize(length)
				_stage = 1
			1:  # voices
				if _index >= voices.size():
					_stage = 2
					_index = 0
					_cursor = 0
					return
				var v: Voice = voices[_index]
				Dsp.render_voice(v, _buf, BLOCK_SAMPLES, loop)
				if v.cursor >= v.length:
					_index += 1
			2:  # post steps
				if _index >= post.size():
					_stage = 3
					_cursor = 0
					return
				var post_end: int = mini(_cursor + BLOCK_SAMPLES, length)
				_post_state = Dsp.apply_post(post[_index], _buf, _cursor, post_end, _post_state)
				_cursor = post_end
				if _cursor >= length:
					_index += 1
					_cursor = 0
					_post_state = 0.0
			3:  # peak (max / min of a slice run in engine code)
				var peak_end: int = mini(_cursor + PEAK_BLOCK_SAMPLES, length)
				var chunk: Array = Array(_buf.slice(_cursor, peak_end))
				var high: float = chunk.max()
				var low: float = chunk.min()
				raw_peak = maxf(raw_peak, maxf(absf(high), absf(low)))
				_cursor = peak_end
				if _cursor >= length:
					_scale = FULL_SCALE * TARGET_PEAK / raw_peak if raw_peak > 0.000001 else 0.0
					_data.resize(length * 2)
					_stage = 4
					_cursor = 0
			4:  # 16-bit PCM
				var pcm_end: int = mini(_cursor + BLOCK_SAMPLES, length)
				Dsp.write_pcm16(_buf, _data, _cursor, pcm_end, _scale)
				_cursor = pcm_end
				if _cursor >= length:
					_stage = 5
			_:
				stream = Dsp.make_stream(_data, rate, loop)
				_buf = PackedFloat32Array()
				_data = PackedByteArray()
				voices.clear()
				done = true


# ----------------------------------------------------------------------------
# Public helpers
# ----------------------------------------------------------------------------

## The level-complete phrase of `world` (1-5); the world-neutral
## level_complete for any other number.
static func level_complete_sound(world: int) -> StringName:
	if world < 1 or world > LEVEL_COMPLETE_SOUNDS.size():
		return &"level_complete"
	return LEVEL_COMPLETE_SOUNDS[world - 1]


## The partials of a voice singing `f0` Hz on `vowel` (a VOWEL_FORMANTS key):
## [Vector2(frequency Hz, relative amplitude)] for every harmonic up to
## VOWEL_MAX_HZ that reaches VOWEL_MIN_PARTIAL, the strongest at 1.0. A
## harmonic's level is the sum of the formant resonances at its frequency
## over a source that falls with the harmonic number. Empty for an unknown
## vowel or a frequency that is not positive.
static func formant_partials(f0: float, vowel: StringName) -> Array[Vector2]:
	var kept: Array[Vector2] = []
	if f0 <= 0.0 or not VOWEL_FORMANTS.has(vowel):
		return kept
	var formants: Array = VOWEL_FORMANTS[vowel]
	var partials: Array[Vector2] = []
	var strongest: float = 0.0
	var k: int = 1
	while float(k) * f0 <= VOWEL_MAX_HZ:
		var freq: float = float(k) * f0
		var envelope: float = 0.05
		for formant: Array in formants:
			var centre: float = formant[0]
			var width: float = formant[1]
			var gain: float = formant[2]
			var off: float = (freq - centre) / width
			envelope += gain / (1.0 + off * off)
		var amp: float = envelope / pow(float(k), 0.7)
		partials.append(Vector2(freq, amp))
		strongest = maxf(strongest, amp)
		k += 1
	for partial: Vector2 in partials:
		var relative: float = partial.y / strongest
		if relative >= VOWEL_MIN_PARTIAL:
			kept.append(Vector2(partial.x, relative))
	return kept


## True when build() knows `sound` (a sound effect, an F variant or a music
## layer).
static func has_sound(sound: StringName) -> bool:
	return SFX_NAMES.has(sound) or MUSIC_LAYERS.has(sound) or KEY_F_VARIANTS.values().has(sound)


## Renders `sound` completely and returns it; null for an unknown name.
static func synthesize(sound: StringName) -> AudioStreamWAV:
	var job: Job = build(sound)
	if job == null:
		return null
	job.finish()
	return job.stream


## The samples of a 16-bit mono stream as floats in -1..1 (tests, debugging).
static func decode(stream: AudioStreamWAV) -> PackedFloat32Array:
	var samples: PackedFloat32Array = PackedFloat32Array()
	if stream == null or stream.format != AudioStreamWAV.FORMAT_16_BITS:
		return samples
	var data: PackedByteArray = stream.data
	var count: int = data.size() >> 1
	samples.resize(count)
	for i: int in range(count):
		samples[i] = float(data.decode_s16(i * 2)) / 32768.0
	return samples


# ----------------------------------------------------------------------------
# Recipes
# ----------------------------------------------------------------------------

## The unrendered Job for `sound`, or null for an unknown name.
static func build(sound: StringName) -> Job:
	match sound:
		&"ui_press": return _ui_press()
		&"ui_focus": return _ui_focus()
		&"place": return _place()
		&"rotate": return _rotate()
		&"remove": return _remove()
		&"reject": return _reject()
		&"pulse": return _pulse()
		&"rewind": return _rewind()
		&"spawn": return _spawn()
		&"move": return _move()
		&"pass": return _pass()
		&"merge": return _merge()
		&"shatter": return _shatter()
		&"refine": return _refine()
		&"collapse": return _collapse()
		&"duplicate": return _pings(&"duplicate", [E5, A5])
		&"duplicate_triple": return _pings(&"duplicate_triple", [E5, A5, C6])
		&"fragment": return _fragment()
		&"collect": return _collect(false)
		&"collect_refined": return _collect(true)
		&"lost": return _lost()
		&"combo_2": return _combo(&"combo_2", [C5, G5], 0.75, 0.22)
		&"combo_3": return _combo(&"combo_3", [C5, E5, G5], 0.9, 0.26)
		&"combo_5": return _combo(&"combo_5", [C5, E5, G5, B5, D6], 1.4, 0.4)
		&"perfect_turn": return perfect_turn_job()
		&"perfect_turn_f": return perfect_turn_job(&"perfect_turn_f", KEY_F_PITCH)
		&"near_miss": return _near_miss()
		&"overload_warning": return _overload_warning()
		&"stasis_warning": return _stasis_warning()
		&"level_complete": return _level_complete()
		&"level_failed": return _level_failed()
		&"level_complete_1": return _complete_accumulation()
		&"level_complete_2": return _complete_resolution()
		&"level_complete_3": return _complete_multiplication()
		&"level_complete_4": return _complete_division()
		&"level_complete_5": return equilibrium_job()
		&"level_complete_5_f": return equilibrium_job(&"level_complete_5_f", KEY_F_PITCH)
		&"music_drone": return _music_drone()
		&"music_drone_f": return _music_drone_f()
		&"music_pad": return _music_pad(&"music_pad", [E4, G3, C4, B3])
		&"music_pad_f": return _music_pad(&"music_pad_f", [F4, A3, C4, BB3])
		# Notes common to C major and F major only.
		&"music_bells_a": return _music_bells(&"music_bells_a", 13.0, [E5, A4, D5], [0.8, 5.3, 9.1])
		# B resolves up to C in C major; B flat falls to A in F major.
		&"music_bells_b": return _music_bells(&"music_bells_b", 17.0, [G4, B4, C5], [2.0, 8.3, 13.6])
		&"music_bells_b_f": return _music_bells(&"music_bells_b_f", 17.0, [C5, BB4, A4], [2.0, 8.3, 13.6])
	return null


# A struck, bell-like note: a sine with two quieter, faster-fading partials.
static func _bell(job: Job, at: float, dur: float, freq: float, amp: float, tau: float, attack: float = 0.003) -> void:
	job.tone(Wave.SINE, at, dur, freq, freq, amp, attack, tau, 0.03)
	job.tone(Wave.SINE, at, dur * 0.7, freq * 2.0, freq * 2.0, amp * 0.28, attack, tau * 0.55, 0.02)
	job.tone(Wave.SINE, at, dur * 0.45, freq * 3.01, freq * 3.01, amp * 0.1, attack, tau * 0.3, 0.02)


# A soft sustained note: a sine and a quiet octave, slow attack.
static func _soft(job: Job, at: float, dur: float, freq: float, amp: float, tau: float, attack: float = 0.03) -> void:
	job.tone(Wave.SINE, at, dur, freq, freq, amp, attack, tau, 0.08)
	job.tone(Wave.SINE, at, dur, freq * 2.0, freq * 2.0, amp * 0.18, attack, tau * 0.7, 0.08)


# Short sharp noise click that gives a note a hard edge.
static func _click(job: Job, at: float, amp: float) -> void:
	job.noise(Wave.NOISE_HIGH, at, 0.02, 5000.0, 5000.0, amp, 0.001, 0.004, 0.004)


static func _ui_press() -> Job:
	var job: Job = Job.new(&"ui_press", 0.08)
	job.tone(Wave.SINE, 0.0, 0.07, 620.0, 480.0, 1.0, 0.002, 0.02, 0.01)
	job.tone(Wave.TRIANGLE, 0.0, 0.03, 1240.0, 960.0, 0.25, 0.001, 0.008, 0.005)
	return job


static func _ui_focus() -> Job:
	var job: Job = Job.new(&"ui_focus", 0.05)
	job.tone(Wave.SINE, 0.0, 0.045, 980.0, 980.0, 1.0, 0.002, 0.012, 0.008)
	job.tone(Wave.SINE, 0.0, 0.03, 1960.0, 1960.0, 0.15, 0.001, 0.006, 0.005)
	return job


# Soft click / thud.
static func _place() -> Job:
	var job: Job = Job.new(&"place", 0.2)
	job.tone(Wave.SINE, 0.0, 0.18, 170.0, 62.0, 1.0, 0.002, 0.045, 0.03)
	job.tone(Wave.SINE, 0.0, 0.08, 340.0, 300.0, 0.2, 0.002, 0.02, 0.02)
	job.noise(Wave.NOISE_LOW, 0.0, 0.03, 1800.0, 400.0, 0.35, 0.001, 0.008, 0.008)
	return job


# Quick upward turn with a tick where it lands.
static func _rotate() -> Job:
	var job: Job = Job.new(&"rotate", 0.14)
	job.tone(Wave.SINE, 0.0, 0.1, 380.0, 720.0, 0.8, 0.004, 0.05, 0.02)
	job.noise(Wave.NOISE_BAND, 0.0, 0.1, 900.0, 3000.0, 0.25, 0.02, 0.04, 0.02)
	job.tone(Wave.SINE, 0.085, 0.05, 900.0, 900.0, 0.5, 0.002, 0.012, 0.01)
	return job


# The reverse of placing: a short fall.
static func _remove() -> Job:
	var job: Job = Job.new(&"remove", 0.2)
	job.tone(Wave.SINE, 0.0, 0.18, 460.0, 150.0, 0.9, 0.003, 0.06, 0.03)
	job.noise(Wave.NOISE_BAND, 0.0, 0.12, 2500.0, 500.0, 0.2, 0.005, 0.04, 0.02)
	return job


# Dull double blip.
static func _reject() -> Job:
	var job: Job = Job.new(&"reject", 0.2)
	job.tone(Wave.TRIANGLE, 0.0, 0.07, 150.0, 140.0, 1.0, 0.004, 0.05, 0.02)
	job.tone(Wave.SINE, 0.0, 0.07, 75.0, 70.0, 0.5, 0.004, 0.05, 0.02)
	job.tone(Wave.TRIANGLE, 0.09, 0.1, 118.0, 105.0, 1.0, 0.004, 0.06, 0.03)
	job.tone(Wave.SINE, 0.09, 0.1, 59.0, 52.5, 0.5, 0.004, 0.06, 0.03)
	return job


# Pulse start: a low thump under a rising whoosh.
static func _pulse() -> Job:
	var job: Job = Job.new(&"pulse", 0.65)
	job.tone(Wave.SINE, 0.0, 0.5, 95.0, 48.0, 1.0, 0.004, 0.14, 0.1)
	job.tone(Wave.SINE, 0.05, 0.5, G4 * 0.5, G4, 0.35, 0.15, 0.0, 0.3)
	job.noise(Wave.NOISE_BAND, 0.0, 0.45, 300.0, 3500.0, 0.3, 0.25, 0.0, 0.2)
	_bell(job, 0.32, 0.3, G5, 0.14, 0.1)
	return job


# Rewind (spec 15.19): a short soft fall, like tape pulled back: a sine and a
# faint octave gliding down under a breath of falling band noise. Slow attack
# and release, no click. It is a glide, not a note, so it has no key and
# AudioManager never raises it to F.
static func _rewind() -> Job:
	var job: Job = Job.new(&"rewind", 0.44)
	job.tone(Wave.SINE, 0.0, 0.4, 560.0, 190.0, 0.7, 0.06, 0.16, 0.14)
	job.tone(Wave.SINE, 0.02, 0.32, 1120.0, 380.0, 0.1, 0.05, 0.1, 0.12)
	job.noise(Wave.NOISE_BAND, 0.0, 0.38, 2600.0, 500.0, 0.2, 0.08, 0.12, 0.14)
	return job


static func _spawn() -> Job:
	var job: Job = Job.new(&"spawn", 0.1)
	job.tone(Wave.SINE, 0.0, 0.09, 280.0, 620.0, 1.0, 0.003, 0.03, 0.015)
	return job


# Particle step: a tiny tick (played very quietly and rate-limited).
static func _move() -> Job:
	var job: Job = Job.new(&"move", 0.035)
	job.tone(Wave.SINE, 0.0, 0.03, 1400.0, 1100.0, 1.0, 0.001, 0.007, 0.006)
	return job


# A particle crosses an operator unchanged.
static func _pass() -> Job:
	var job: Job = Job.new(&"pass", 0.07)
	job.tone(Wave.SINE, 0.0, 0.06, 660.0, 760.0, 1.0, 0.004, 0.02, 0.012)
	return job


# Warm rising tone.
static func _merge() -> Job:
	var job: Job = Job.new(&"merge", 0.42)
	job.tone(Wave.SINE, 0.0, 0.4, G4 * 0.5, G4, 1.0, 0.04, 0.25, 0.08)
	job.tone(Wave.TRIANGLE, 0.0, 0.4, G4 * 0.25, G4 * 0.5, 0.35, 0.05, 0.25, 0.08)
	job.tone(Wave.SINE, 0.0, 0.4, D5 * 0.5, D5, 0.3, 0.08, 0.2, 0.08)
	job.tone(Wave.SINE, 0.28, 0.14, G5, G5, 0.2, 0.005, 0.04, 0.03)
	return job


# Crystalline break: bright glassy partials falling away.
static func _shatter() -> Job:
	var job: Job = Job.new(&"shatter", 0.42)
	var partials: Array[float] = [2093.0, 2794.0, 3520.0, 4435.0, 5588.0, 6645.0]
	for i: int in range(partials.size()):
		var at: float = 0.006 * float(i)
		var amp: float = 0.8 - 0.1 * float(i)
		var voice: Voice = job.fm(at, 0.3, partials[i], 3.5, 1.2, 0.03, amp, 0.001, 0.03 + 0.008 * float(i), 0.03)
		voice.glide = pow(0.96, 1.0 / float(maxi(voice.length, 1)))
	job.noise(Wave.NOISE_HIGH, 0.0, 0.05, 4000.0, 4000.0, 0.5, 0.001, 0.012, 0.01)
	job.tone(Wave.SINE, 0.0, 0.05, 900.0, 300.0, 0.4, 0.001, 0.015, 0.01)
	return job


# Sharp resolve tone: an open fifth with a hard edge.
static func _refine() -> Job:
	var job: Job = Job.new(&"refine", 0.4)
	job.tone(Wave.SINE, 0.0, 0.38, E5, E5, 0.9, 0.002, 0.09, 0.04)
	job.tone(Wave.SINE, 0.0, 0.38, B5, B5, 0.5, 0.002, 0.08, 0.04)
	job.tone(Wave.SINE, 0.0, 0.2, E6, E6, 0.2, 0.002, 0.04, 0.03)
	_click(job, 0.0, 0.25)
	return job


# Sharp resolve tone over a low rumble that decays.
static func _collapse() -> Job:
	var job: Job = Job.new(&"collapse", 0.85)
	job.tone(Wave.SINE, 0.0, 0.07, G5, G5, 0.7, 0.002, 0.04, 0.015)
	job.tone(Wave.SINE, 0.06, 0.5, C5, C5, 0.9, 0.003, 0.12, 0.05)
	job.tone(Wave.SINE, 0.06, 0.5, G4, G4, 0.4, 0.003, 0.12, 0.05)
	_click(job, 0.0, 0.25)
	job.noise(Wave.NOISE_LOW, 0.02, 0.8, 140.0, 60.0, 0.5, 0.03, 0.22, 0.2)
	job.tone(Wave.SINE, 0.02, 0.8, 62.0, 41.0, 0.8, 0.02, 0.25, 0.2)
	return job


# Quick ascending pings, one per copy.
static func _pings(sound: StringName, notes: Array[float]) -> Job:
	var job: Job = Job.new(sound, 0.25 + 0.075 * float(notes.size()))
	for i: int in range(notes.size()):
		_bell(job, 0.075 * float(i), 0.22, notes[i], 0.8, 0.05)
	return job


# Shatter variant for a split: a sprinkle of falling glass pings.
static func _fragment() -> Job:
	var job: Job = Job.new(&"fragment", 0.5)
	var notes: Array[float] = [E6, C6, A5, G5]
	for i: int in range(notes.size()):
		var at: float = 0.045 * float(i)
		job.fm(at, 0.28, notes[i], 2.76, 0.9, 0.04, 0.7, 0.002, 0.06, 0.03)
	job.fm(0.0, 0.2, 3136.0, 3.5, 1.0, 0.03, 0.2, 0.001, 0.05, 0.03)
	job.noise(Wave.NOISE_HIGH, 0.0, 0.04, 4500.0, 4500.0, 0.3, 0.001, 0.01, 0.01)
	return job


# Pleasant pluck on C4. The player's pitch scale raises it with density; the
# refined version adds a shimmer on top.
static func _collect(refined: bool) -> Job:
	var job: Job = Job.new(&"collect_refined" if refined else &"collect", 0.55 if refined else 0.4)
	job.tone(Wave.SINE, 0.0, 0.38, C4, C4, 1.0, 0.002, 0.1, 0.04)
	job.tone(Wave.SINE, 0.0, 0.3, C5, C5, 0.45, 0.002, 0.06, 0.03)
	job.tone(Wave.SINE, 0.0, 0.2, G5, G5, 0.2, 0.002, 0.035, 0.03)
	job.tone(Wave.TRIANGLE, 0.0, 0.05, C4, C4, 0.25, 0.001, 0.012, 0.01)
	if refined:
		job.tone(Wave.SINE, 0.0, 0.5, G4, G4, 0.3, 0.003, 0.12, 0.05)
		job.tone(Wave.SINE, 0.03, 0.5, C6, C6, 0.3, 0.004, 0.14, 0.05)
		job.tone(Wave.SINE, 0.07, 0.45, G6, G6, 0.2, 0.004, 0.12, 0.05)
	return job


# Soft down-tone.
static func _lost() -> Job:
	var job: Job = Job.new(&"lost", 0.32)
	job.tone(Wave.SINE, 0.0, 0.3, E4, E4 * 0.5, 1.0, 0.01, 0.11, 0.06)
	job.tone(Wave.TRIANGLE, 0.0, 0.3, E4 * 0.5, E4 * 0.25, 0.2, 0.01, 0.11, 0.06)
	return job


# Combo chord: the notes enter a moment apart over a soft root.
static func _combo(sound: StringName, notes: Array[float], seconds: float, tau: float) -> Job:
	var job: Job = Job.new(sound, seconds)
	var gap: float = 0.07
	for i: int in range(notes.size()):
		var at: float = gap * float(i)
		_bell(job, at, seconds - at - 0.02, notes[i], 0.8, tau)
	_soft(job, 0.0, seconds - 0.05, C4, 0.3, tau * 1.2, 0.01)
	if notes.size() >= 3:
		_bell(job, gap * float(notes.size()), seconds * 0.5, C6, 0.22, tau * 0.6)
	if notes.size() >= 5:
		_soft(job, 0.0, seconds - 0.05, C3, 0.35, tau * 1.5, 0.02)
		_bell(job, gap * 6.5, seconds * 0.4, G6, 0.18, tau * 0.5)
	return job


# A sung vowel: one sine per formant partial of `f0` (formant_partials), the
# strong ones (half the strongest or more) doubled a little sharp for a
# choir-like beat, and a breath of band noise at the second formant. Envelope
# arguments as in tone().
static func _vowel(job: Job, at: float, dur: float, f0: float, vowel: StringName, amp: float, attack: float, release: float, tau: float = 0.0) -> void:
	var partials: Array[Vector2] = formant_partials(f0, vowel)
	for i: int in range(partials.size()):
		var partial: Vector2 = partials[i]
		job.tone(Wave.SINE, at, dur, partial.x, partial.x, amp * partial.y, attack, tau, release)
		if partial.y >= 0.5:
			var sharp: float = partial.x * 1.0045
			job.tone(Wave.SINE, at, dur, sharp, sharp, amp * partial.y * 0.45, attack, tau, release)
	var formants: Array = VOWEL_FORMANTS.get(vowel, [])
	if formants.size() >= 2:
		var second: Array = formants[1]
		var centre: float = second[0]
		job.noise(Wave.NOISE_BAND, at, dur, centre, centre, amp * 0.025, attack, tau, release)


## The perfect-turn Job (build() uses the defaults, and `key` KEY_F_PITCH
## for perfect_turn_f): a suspended chord that settles onto C major, under the
## sung "equilibrium" swell (see the header). The notes in `sung` (G4 and C5,
## notes of both chords) glide eh -> ee -> oo over 0.08-0.63 s, 0.45-0.95 s
## and 0.78-1.52 s. Every note is multiplied by `key`; the vowel formants are
## not, so the vowels stay the same in any key. `chord` false leaves out the
## chord and `sung` empty leaves out the voice (tests hear the parts alone).
static func perfect_turn_job(sound: StringName = &"perfect_turn", key: float = 1.0, chord: bool = true, sung: Array[float] = [G4, C5]) -> Job:
	var job: Job = Job.new(sound, 1.55)
	if chord:
		var suspended: Array[float] = [G4, C5, D5]
		for freq: float in suspended:
			_soft(job, 0.0, 0.46, freq * key, 0.6, 0.2)
		var resolved: Array[float] = [C4, E4, G4, C5, E5]
		for freq: float in resolved:
			_soft(job, 0.36, 1.0, freq * key, 0.55, 0.45)
		_soft(job, 0.36, 1.0, C3 * key, 0.4, 0.5)
	for f0: float in sung:
		_vowel(job, 0.08, 0.55, f0 * key, &"eh", 0.16, 0.2, 0.2)
		_vowel(job, 0.45, 0.5, f0 * key, &"ee", 0.15, 0.18, 0.2)
		_vowel(job, 0.78, 0.74, f0 * key, &"oo", 0.17, 0.18, 0.45)
	return job


# Tension and release: a swelling tritone that resolves to C major.
static func _near_miss() -> Job:
	var job: Job = Job.new(&"near_miss", 0.95)
	job.tone(Wave.SINE, 0.0, 0.44, B4, C5, 0.7, 0.3, 0.0, 0.04)
	job.tone(Wave.SINE, 0.0, 0.44, F5, E5, 0.7, 0.3, 0.0, 0.04)
	job.tone(Wave.TRIANGLE, 0.0, 0.44, B4 * 0.5, C4, 0.25, 0.3, 0.0, 0.04)
	job.noise(Wave.NOISE_BAND, 0.0, 0.42, 500.0, 3000.0, 0.12, 0.3, 0.0, 0.05)
	var release: Array[float] = [C5, E5, G5, C6]
	for freq: float in release:
		_bell(job, 0.42, 0.5, freq, 0.6, 0.2)
	_soft(job, 0.42, 0.5, C4, 0.4, 0.2, 0.005)
	return job


# Low distorted hum, rising in pitch.
static func _overload_warning() -> Job:
	var job: Job = Job.new(&"overload_warning", 1.4)
	job.tone(Wave.SAW, 0.0, 1.35, 52.0, 98.0, 1.0, 0.5, 0.0, 0.25)
	job.tone(Wave.SAW, 0.0, 1.35, 52.6, 99.7, 0.8, 0.5, 0.0, 0.25)
	job.tone(Wave.SINE, 0.0, 1.35, 26.0, 49.0, 0.6, 0.4, 0.0, 0.25)
	job.add_post([&"clip", 2.5])
	job.add_post([&"lowpass", 0.35])
	return job


# Cold wind and a single fading tone.
static func _stasis_warning() -> Job:
	var job: Job = Job.new(&"stasis_warning", 1.6)
	job.noise(Wave.NOISE_BAND, 0.0, 1.55, 600.0, 1500.0, 0.5, 0.5, 0.0, 0.8)
	job.noise(Wave.NOISE_HIGH, 0.0, 1.55, 3000.0, 3000.0, 0.05, 0.6, 0.0, 0.8)
	job.tone(Wave.SINE, 0.15, 1.4, B5, B5, 0.5, 0.02, 0.4, 0.3)
	job.tone(Wave.SINE, 0.15, 1.4, B5 + 2.7, B5 + 2.7, 0.3, 0.02, 0.4, 0.3)
	job.tone(Wave.SINE, 0.15, 0.8, B5 * 2.0, B5 * 2.0, 0.08, 0.02, 0.2, 0.2)
	return job


# Short rising phrase that lands on a held C major chord.
static func _level_complete() -> Job:
	var job: Job = Job.new(&"level_complete", 1.7)
	var run: Array[float] = [C5, E5, G5, C6]
	for i: int in range(run.size()):
		_bell(job, 0.12 * float(i), 0.3, run[i], 0.8, 0.12)
	for freq: float in run:
		_bell(job, 0.52, 1.15, freq, 0.55, 0.4)
	_soft(job, 0.52, 1.15, C4, 0.4, 0.45, 0.01)
	_soft(job, 0.52, 1.15, C3, 0.35, 0.5, 0.01)
	return job


# World 1, Accumulation: the notes of C major enter one by one, low to high,
# and every one keeps sounding, so the chord piles up; a bell marks each
# arrival and a high C crowns the pile.
static func _complete_accumulation() -> Job:
	var job: Job = Job.new(&"level_complete_1", 1.95)
	var pile: Array[float] = [C4, E4, G4, C5, E5, G5]
	for i: int in range(pile.size()):
		var at: float = 0.15 * float(i)
		_soft(job, at, 1.88 - at, pile[i], 0.42, 0.9, 0.02)
		_bell(job, at, 0.3, pile[i] * 2.0, 0.3, 0.08)
	_bell(job, 0.9, 1.0, C6, 0.5, 0.35)
	_soft(job, 0.0, 1.88, C3, 0.35, 0.9, 0.3)
	return job


# World 2, Resolution: a dominant seventh (G B D F) falls F - D - B, then every
# leading note steps into place (B -> C, F -> E, D -> C) on C major.
static func _complete_resolution() -> Job:
	var job: Job = Job.new(&"level_complete_2", 1.95)
	var tension: Array[float] = [B4, D5, F5]
	for freq: float in tension:
		_soft(job, 0.0, 0.66, freq, 0.35, 0.4, 0.04)
	_soft(job, 0.0, 0.66, G3, 0.45, 0.4, 0.04)
	var falling: Array[float] = [F5, D5, B4]
	for i: int in range(falling.size()):
		_bell(job, 0.17 * float(i), 0.32, falling[i], 0.7, 0.1)
	var resolved: Array[float] = [C5, E5, G5, C6]
	for i: int in range(resolved.size()):
		_bell(job, 0.62 + 0.03 * float(i), 1.28, resolved[i], 0.6, 0.4)
	_soft(job, 0.62, 1.3, C4, 0.45, 0.5, 0.01)
	_soft(job, 0.62, 1.3, C3, 0.4, 0.55, 0.01)
	return job


# World 3, Multiplication: every note comes twice, then its octave, the pairs
# closer and closer together (the count multiplying); it lands on C major
# stacked over three octaves.
static func _complete_multiplication() -> Job:
	var job: Job = Job.new(&"level_complete_3", 1.95)
	var notes: Array[float] = [G4, C5, E5, G5]
	var starts: Array[float] = [0.0, 0.2, 0.34, 0.44]
	var gaps: Array[float] = [0.09, 0.07, 0.05, 0.04]
	for i: int in range(notes.size()):
		job.fm(starts[i], 0.25, notes[i], 2.0, 1.4, 0.05, 0.65, 0.002, 0.08, 0.03)
		job.fm(starts[i] + gaps[i], 0.25, notes[i] * 2.0, 2.0, 1.0, 0.05, 0.45, 0.002, 0.07, 0.03)
	var stack: Array[float] = [C4, C5, E5, G5, C6]
	for freq: float in stack:
		job.fm(0.56, 1.32, freq, 2.0, 1.2, 0.12, 0.5, 0.003, 0.45, 0.06)
	_soft(job, 0.56, 1.32, C3, 0.4, 0.55, 0.01)
	_soft(job, 0.56, 1.32, G4, 0.25, 0.5, 0.01)
	return job


# World 4, Division: one high glassy note splits into two, then into four
# falling sprinkles, and the pieces settle onto C major.
static func _complete_division() -> Job:
	var job: Job = Job.new(&"level_complete_4", 1.95)
	job.fm(0.0, 0.32, C6, 2.76, 1.1, 0.06, 0.8, 0.002, 0.12, 0.04)
	job.fm(0.2, 0.3, G5, 2.76, 0.9, 0.05, 0.6, 0.002, 0.1, 0.04)
	job.fm(0.2, 0.3, E5, 2.76, 0.9, 0.05, 0.6, 0.002, 0.1, 0.04)
	job.noise(Wave.NOISE_HIGH, 0.2, 0.03, 5000.0, 5000.0, 0.15, 0.001, 0.008, 0.008)
	var pieces: Array[float] = [C5, A4, G4, E4]
	for i: int in range(pieces.size()):
		job.fm(0.38 + 0.05 * float(i), 0.24, pieces[i] * 2.0, 2.76, 0.8, 0.04, 0.45, 0.002, 0.07, 0.03)
	var settled: Array[float] = [E4, G4, C5, E5]
	for freq: float in settled:
		_bell(job, 0.66, 1.22, freq, 0.5, 0.42)
	_soft(job, 0.66, 1.24, C4, 0.4, 0.5, 0.01)
	_soft(job, 0.66, 1.24, C3, 0.35, 0.55, 0.01)
	return job


## The World 5 phrase, Equilibrium (build() uses the defaults, and `key`
## KEY_F_PITCH for level_complete_5_f): a falling top voice (G F E) and a
## rising bass (C D E) meet on E; then a chord spread evenly around C5, with
## the sung "ah" of the equilibrium voice under it from 0.5 s. Every note is
## multiplied by `key`; the vowel formants are not.
static func equilibrium_job(sound: StringName = &"level_complete_5", key: float = 1.0) -> Job:
	var job: Job = Job.new(sound, 2.2)
	var top: Array[float] = [G5, F5, E5]
	var bass: Array[float] = [C3, D3, E3]
	for i: int in range(top.size()):
		var at: float = 0.2 * float(i)
		_bell(job, at, 0.36, top[i] * key, 0.6, 0.14)
		_soft(job, at, 0.3, bass[i] * key, 0.5, 0.18, 0.02)
	var balance: Array[float] = [C4, G4, C5, E5, G5, C6]
	for freq: float in balance:
		_bell(job, 0.62, 1.5, freq * key, 0.42, 0.5)
	_soft(job, 0.62, 1.52, C3 * key, 0.4, 0.6, 0.02)
	_vowel(job, 0.5, 1.62, C5 * key, &"ah", 0.2, 0.3, 0.5)
	return job


# Three falling notes onto A.
static func _level_failed() -> Job:
	var job: Job = Job.new(&"level_failed", 1.25)
	var notes: Array[float] = [E4, C4, A3]
	for i: int in range(notes.size()):
		var last: bool = i == notes.size() - 1
		var dur: float = 0.75 if last else 0.32
		var tau: float = 0.35 if last else 0.18
		var at: float = 0.22 * float(i)
		job.tone(Wave.SINE, at, dur, notes[i], notes[i], 1.0, 0.01, tau, 0.08)
		job.tone(Wave.TRIANGLE, at, dur, notes[i], notes[i], 0.2, 0.01, tau * 0.6, 0.08)
	job.tone(Wave.SINE, 0.44, 0.75, A2, A2, 0.4, 0.02, 0.3, 0.1)
	return job


# Music: a breathing drone on C and G (C major). Every frequency is a multiple
# of 1/8 Hz, so each sine closes exactly on the 8 second loop; the pairs a
# fraction of a hertz apart beat slowly against each other, which is the
# "breathing". (Rounding to 1/8 Hz moves a note by at most one cent.)
static func _music_drone() -> Job:
	var job: Job = Job.new(&"music_drone", 8.0, MUSIC_RATE, true)
	job.sustain(130.75, 0.5)
	job.sustain(130.875, 0.3)
	job.sustain(196.0, 0.22)
	job.sustain(195.75, 0.14)
	job.sustain(65.375, 0.16)
	return job


# Music: the F major drone (F2, F3 and the fifth C3 between them), built the
# same way as the C drone: whole cycles in 8 seconds and slow beating pairs.
static func _music_drone_f() -> Job:
	var job: Job = Job.new(&"music_drone_f", 8.0, MUSIC_RATE, true)
	job.sustain(174.625, 0.45)
	job.sustain(174.75, 0.27)
	job.sustain(130.75, 0.2)
	job.sustain(130.5, 0.12)
	job.sustain(87.25, 0.3)
	return job


# Music: four slow swells that overlap; the last one wraps around the end of
# the 11 second loop. The C and F versions start their swells at the same
# moments, so a crossfade moves each swell to its partner note.
static func _music_pad(sound: StringName, notes: Array[float]) -> Job:
	var job: Job = Job.new(sound, 11.0, MUSIC_RATE, true)
	var starts: Array[float] = [0.0, 3.0, 5.5, 8.0]
	for i: int in range(mini(notes.size(), starts.size())):
		job.tone(Wave.SINE, starts[i], 6.0, notes[i], notes[i], 0.5, 2.5, 0.0, 3.0)
		job.tone(Wave.SINE, starts[i], 6.0, notes[i] + 0.6, notes[i] + 0.6, 0.35, 2.5, 0.0, 3.0)
	return job


# Music: sparse soft bells, each followed by two fading echoes.
static func _music_bells(sound: StringName, seconds: float, notes: Array[float], starts: Array[float]) -> Job:
	var job: Job = Job.new(sound, seconds, MUSIC_RATE, true)
	for i: int in range(notes.size()):
		var at: float = starts[i]
		var freq: float = notes[i]
		job.tone(Wave.SINE, at, 2.5, freq, freq, 0.8, 0.012, 0.7, 0.3)
		job.tone(Wave.SINE, at, 1.2, freq * 2.0, freq * 2.0, 0.16, 0.012, 0.35, 0.2)
		job.tone(Wave.SINE, at + 0.5, 2.0, freq, freq, 0.32, 0.012, 0.6, 0.3)
		job.tone(Wave.SINE, at + 1.0, 1.5, freq, freq, 0.13, 0.012, 0.5, 0.3)
	return job
