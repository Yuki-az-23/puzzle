extends "res://tests/test_base.gd"
## audio_synth.gd: every named sound renders to a sane, non-clipping buffer,
## loops close without a click, and the block-wise renderer gives the same
## result as rendering in one go. The sung sounds are checked by ear, in
## numbers: the formant bands of the voice over time (the vowel order), and
## the F variants keep those bands where they are. The world phrases differ in
## their notes, not only in loudness.

const AudioSynth := preload("res://src/systems/audio_synth.gd")

const INT16_MAX: int = 32767
const INT16_MIN: int = -32768


# Raw 16-bit samples of a stream.
func _pcm(stream: AudioStreamWAV) -> PackedInt32Array:
	var samples: PackedInt32Array = PackedInt32Array()
	var data: PackedByteArray = stream.data
	var count: int = data.size() >> 1
	samples.resize(count)
	for i: int in range(count):
		samples[i] = data.decode_s16(i * 2)
	return samples


# How far the largest jump between two neighbouring samples (the wrap from the
# last sample to the first included) stands out from the jumps of the loudest
# passages: the largest jump divided by the jump only 0.1% of all samples
# exceed. Smooth material stays near 1; a click is a single far larger jump.
func _click_ratio(samples: PackedInt32Array) -> float:
	var count: int = samples.size()
	var jumps: Array[int] = []
	jumps.resize(count)
	for i: int in range(count):
		jumps[i] = absi(samples[i] - samples[(i + count - 1) % count])
	jumps.sort()
	var typical: int = maxi(jumps[int(float(count) * 0.999)], 1)
	return float(jumps[count - 1]) / float(typical)


# [lowest sample, highest sample, RMS as a fraction of full scale,
#  largest jump between two neighbouring samples]
func _stats(samples: PackedInt32Array) -> Array[float]:
	var low: int = 0
	var high: int = 0
	var sum_squares: float = 0.0
	var max_jump: int = 0
	for i: int in range(samples.size()):
		var s: int = samples[i]
		low = mini(low, s)
		high = maxi(high, s)
		sum_squares += float(s) * float(s)
		if i > 0:
			max_jump = maxi(max_jump, absi(s - samples[i - 1]))
	var rms: float = sqrt(sum_squares / float(maxi(samples.size(), 1))) / 32768.0
	return [float(low), float(high), rms, float(max_jump)]


func test_name_lists() -> void:
	# 29 + one level-complete phrase per world (spec 9) + rewind (spec 15.19).
	assert_eq(AudioSynth.SFX_NAMES.size(), 35)
	# 4 layers in C (or both keys) + 3 F major partners (spec 15.13).
	assert_eq(AudioSynth.MUSIC_LAYERS.size(), 7)
	var seen: Dictionary = {}
	for sound: StringName in AudioSynth.SFX_NAMES + AudioSynth.MUSIC_LAYERS:
		assert_false(seen.has(sound), "duplicate name %s" % sound)
		seen[sound] = true
		assert_true(AudioSynth.has_sound(sound), String(sound))
		assert_not_null(AudioSynth.build(sound), String(sound))
	# The sounds the design calls for (spec section 9 and the audio task).
	for required: StringName in [
		&"place", &"rotate", &"remove", &"reject", &"pulse", &"move", &"merge", &"shatter",
		&"refine", &"collapse", &"duplicate", &"fragment", &"collect", &"lost", &"combo_2",
		&"combo_3", &"combo_5", &"perfect_turn", &"near_miss", &"overload_warning",
		&"stasis_warning", &"level_complete", &"level_failed", &"ui_press", &"ui_focus",
	]:
		assert_true(AudioSynth.SFX_NAMES.has(required), String(required))


func test_every_sfx_is_a_sane_buffer() -> void:
	var peak_limit: float = AudioSynth.TARGET_PEAK * 32767.0 + 1.0
	for sound: StringName in AudioSynth.SFX_NAMES:
		var label: String = String(sound)
		var stream: AudioStreamWAV = AudioSynth.synthesize(sound)
		assert_not_null(stream, label)
		if stream == null:
			continue
		assert_eq(stream.format, AudioStreamWAV.FORMAT_16_BITS, label)
		assert_false(stream.stereo, label)
		assert_eq(stream.mix_rate, AudioSynth.SFX_RATE, label)
		assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_DISABLED, label)

		var samples: PackedInt32Array = _pcm(stream)
		var seconds: float = float(samples.size()) / float(stream.mix_rate)
		assert_true(samples.size() > 0, "%s is not empty" % label)
		assert_true(seconds >= 0.02 and seconds <= 2.5, "%s length %.3f s" % [label, seconds])
		assert_near(stream.get_length(), seconds, label, 0.001)

		var stats: Array[float] = _stats(samples)
		var peak: float = maxf(absf(stats[0]), absf(stats[1]))
		assert_true(peak <= peak_limit, "%s peak %d stays under the target" % [label, int(peak)])
		assert_true(peak >= peak_limit * 0.95, "%s is normalised (peak %d)" % [label, int(peak)])
		assert_true(stats[0] > float(INT16_MIN) and stats[1] < float(INT16_MAX), "%s never hits full scale" % label)
		assert_true(stats[2] > 0.02, "%s is audible (rms %.4f)" % [label, stats[2]])
		assert_true(stats[2] < 0.75, "%s is not a wall of sound (rms %.4f)" % [label, stats[2]])
		# One-shots start and end at silence, so they cannot click.
		assert_true(absi(samples[0]) < 330, "%s starts at silence (%d)" % [label, samples[0]])
		assert_true(absi(samples[samples.size() - 1]) < 330, "%s ends at silence (%d)" % [label, samples[samples.size() - 1]])


func test_music_layers_loop_without_a_click() -> void:
	var lengths: Array[int] = []
	for layer: StringName in AudioSynth.MUSIC_LAYERS:
		var label: String = String(layer)
		var stream: AudioStreamWAV = AudioSynth.synthesize(layer)
		assert_not_null(stream, label)
		if stream == null:
			continue
		var samples: PackedInt32Array = _pcm(stream)
		assert_eq(stream.format, AudioStreamWAV.FORMAT_16_BITS, label)
		assert_eq(stream.mix_rate, AudioSynth.MUSIC_RATE, label)
		assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_FORWARD, label)
		assert_eq(stream.loop_begin, 0, label)
		assert_eq(stream.loop_end, samples.size(), label)
		var seconds: float = stream.get_length()
		assert_true(seconds >= 4.0 and seconds <= 30.0, "%s length %.2f s" % [label, seconds])
		lengths.append(roundi(seconds))

		var stats: Array[float] = _stats(samples)
		assert_true(stats[0] > float(INT16_MIN) and stats[1] < float(INT16_MAX), "%s never hits full scale" % label)
		assert_true(stats[2] > 0.02, "%s is audible" % label)
		# The jump from the last sample back to the first must be no larger
		# than the jumps inside the loop: that is what "no click" means.
		var wrap_jump: int = absi(samples[0] - samples[samples.size() - 1])
		assert_true(float(wrap_jump) <= stats[3] + 1.0, "%s wraps smoothly (jump %d, largest inside %d)" % [label, wrap_jump, int(stats[3])])
		# No click anywhere, the wrap included: no jump stands out from the
		# steepest slopes of the notes themselves. (An absolute limit would
		# only measure pitch: a full-scale 660 Hz sine already moves 11000
		# per sample at this rate.)
		var ratio: float = _click_ratio(samples)
		assert_true(ratio < 1.5, "%s has no click (largest jump %.2f x the steepest passages)" % [label, ratio])
		# The detector does see a click: one sample knocked out of place.
		var clicked: PackedInt32Array = samples.duplicate()
		var at: int = clicked.size() / 2
		clicked[at] = clicked[at] - 20000 if clicked[at] > 0 else clicked[at] + 20000
		assert_true(_click_ratio(clicked) > 1.5, "%s: the click check notices a 20000 step (%.2f)" % [label, _click_ratio(clicked)])
		# And a loop cut at the wrong place: the same audio, ending early.
		var cut: PackedInt32Array = samples.slice(0, _loudest_index(samples))
		assert_true(_click_ratio(cut) > 1.5 or absi(cut[0] - cut[cut.size() - 1]) > int(stats[3]),
				"%s: a badly cut loop is noticed" % label)

	# Different lengths that share no factor: the mix takes hours to repeat.
	# An F major layer ("_f", spec 15.13) is the same length as its C major
	# partner, because the two play in step and are crossfaded; the families
	# are what must not share a factor.
	var family_lengths: Dictionary[String, int] = {}
	for i: int in range(lengths.size()):
		var family: String = String(AudioSynth.MUSIC_LAYERS[i]).trim_suffix("_f")
		if family_lengths.has(family):
			assert_eq(lengths[i], family_lengths[family], "%s loops with its C partner" % AudioSynth.MUSIC_LAYERS[i])
		else:
			family_lengths[family] = lengths[i]
	var families: Array[int] = []
	families.assign(family_lengths.values())
	assert_eq(families.size(), 4, "four layer families")
	for i: int in range(families.size()):
		for j: int in range(i + 1, families.size()):
			assert_eq(_gcd(families[i], families[j]), 1, "loop lengths %d and %d" % [families[i], families[j]])


func _loudest_index(samples: PackedInt32Array) -> int:
	var best: int = 0
	for i: int in range(samples.size()):
		if absi(samples[i]) > absi(samples[best]):
			best = i
	return maxi(best, 16)


func _gcd(a: int, b: int) -> int:
	while b != 0:
		var rest: int = a % b
		a = b
		b = rest
	return a


func test_unknown_name() -> void:
	assert_false(AudioSynth.has_sound(&"does_not_exist"))
	assert_null(AudioSynth.build(&"does_not_exist"))
	assert_null(AudioSynth.synthesize(&"does_not_exist"))
	assert_null(AudioSynth.synthesize(&""))
	assert_eq(AudioSynth.decode(null).size(), 0)


func test_block_wise_rendering_matches_one_go() -> void:
	for sound: StringName in [&"collapse", &"stasis_warning", &"overload_warning", &"music_bells_b"]:
		var whole: AudioSynth.Job = AudioSynth.build(sound)
		whole.finish()
		var stepped: AudioSynth.Job = AudioSynth.build(sound)
		var steps: int = 0
		# A zero budget does exactly one block of work per call.
		while not stepped.step(0):
			steps += 1
			if steps > 100000:
				fail("%s never finished" % sound)
				break
		assert_true(steps > 10, "%s took %d steps" % [sound, steps])
		assert_true(stepped.done and whole.done)
		assert_true(stepped.stream.data == whole.stream.data, "%s: same samples either way" % sound)
		assert_true(stepped.step(0), "a finished job stays finished")


func test_synthesis_is_deterministic() -> void:
	# Noise comes from a seeded generator, not from the global one.
	for sound: StringName in [&"shatter", &"pulse", &"collect"]:
		var first: AudioStreamWAV = AudioSynth.synthesize(sound)
		var second: AudioStreamWAV = AudioSynth.synthesize(sound)
		assert_true(first.data == second.data, String(sound))


func test_one_level_complete_phrase_per_world() -> void:
	assert_eq(AudioSynth.LEVEL_COMPLETE_SOUNDS.size(), 5)
	for world: int in range(1, 6):
		var sound: StringName = AudioSynth.level_complete_sound(world)
		assert_eq(sound, StringName("level_complete_%d" % world))
		assert_true(AudioSynth.SFX_NAMES.has(sound), String(sound))
	for odd: int in [0, -1, 6, 99]:
		assert_eq(AudioSynth.level_complete_sound(odd), &"level_complete", "world %d" % odd)

	var phrases: Array[PackedInt32Array] = []
	for world: int in range(1, 6):
		var sound: StringName = AudioSynth.level_complete_sound(world)
		var label: String = String(sound)
		var stream: AudioStreamWAV = AudioSynth.synthesize(sound)
		assert_not_null(stream, label)
		if stream == null:
			return
		# A phrase, not a blip, and short enough not to hold up the result screen.
		var seconds: float = stream.get_length()
		assert_true(seconds >= 1.5 and seconds <= 2.4, "%s length %.2f s" % [label, seconds])
		var samples: PackedInt32Array = _pcm(stream)
		# Not silent anywhere that matters: sound in the opening, the middle
		# and the held chord, and quiet at the very end.
		var quarter: int = samples.size() / 4
		var held: float = 0.0
		for part: int in range(3):
			var slice: PackedInt32Array = samples.slice(part * quarter, (part + 1) * quarter)
			var rms: float = _stats(slice)[2]
			held = rms
			assert_true(rms > 0.02, "%s is audible in quarter %d (rms %.4f)" % [label, part + 1, rms])
		# The phrase fades out: its last 50 ms are far quieter than the held
		# chord, and it ends at silence, not cut off mid-note.
		var tail: PackedInt32Array = samples.slice(samples.size() - AudioSynth.SFX_RATE / 20)
		var tail_rms: float = _stats(tail)[2]
		assert_true(tail_rms < held * 0.1, "%s fades out (last 50 ms rms %.4f, held %.4f)" % [label, tail_rms, held])
		var last: int = samples[samples.size() - 1]
		assert_true(absi(last) < 200, "%s ends at silence (%d)" % [label, last])
		# Deterministic: the same samples every time.
		var again: AudioStreamWAV = AudioSynth.synthesize(sound)
		assert_true(again.data == stream.data, "%s is deterministic" % label)
		phrases.append(samples)
	# Five distinct phrases: no two share their samples, and no phrase is just
	# another one played louder or softer (their loudness shapes differ).
	var neutral: PackedInt32Array = _pcm(AudioSynth.synthesize(&"level_complete"))
	for i: int in range(phrases.size()):
		assert_false(phrases[i] == neutral, "world %d differs from the neutral phrase" % (i + 1))
		for j: int in range(i + 1, phrases.size()):
			assert_false(phrases[i] == phrases[j], "worlds %d and %d differ" % [i + 1, j + 1])
			var distance: float = _envelope_distance(phrases[i], phrases[j])
			assert_true(distance > 0.05, "worlds %d and %d have different shapes (%.3f)" % [i + 1, j + 1, distance])


## Highest cosine similarity two phrase pitch profiles may have.
const PHRASE_MAX_SIMILARITY: float = 0.8
## Opening frames of a phrase's pitch profile (start in seconds, 150 ms each).
const PROFILE_FRAMES: Array[float] = [0.0, 0.15, 0.3, 0.45]


func test_world_phrases_differ_in_their_notes() -> void:
	# Distinct melodies, not one tune with another loudness: compare what is
	# heard, pitch by pitch. Each phrase becomes a pitch profile (the level of
	# every semitone C3-C7 in each 150 ms of its opening, where the themes
	# play, each frame scaled to length 1); two phrases share their notes as
	# far as the cosine of their profiles. All of them land on C major, so the
	# held chord is left out.
	var names: Array[StringName] = []
	names.assign(AudioSynth.LEVEL_COMPLETE_SOUNDS)
	names.append(&"level_complete")
	var profiles: Array[PackedFloat32Array] = []
	for sound: StringName in names:
		profiles.append(_pitch_profile(AudioSynth.decode(AudioSynth.synthesize(sound))))
	var closest: float = 0.0
	for i: int in range(profiles.size()):
		for j: int in range(i + 1, profiles.size()):
			var similarity: float = _cosine(profiles[i], profiles[j])
			closest = maxf(closest, similarity)
			assert_true(similarity < PHRASE_MAX_SIMILARITY, "%s and %s play different notes (similarity %.3f)" % [names[i], names[j], similarity])
	print("       phrase pitch profiles: closest pair %.3f (limit %.2f)" % [closest, PHRASE_MAX_SIMILARITY])
	# The measure itself: a phrase matches itself, and the same notes played
	# softer are the same notes.
	var own: PackedFloat32Array = profiles[0]
	assert_near(_cosine(own, own), 1.0, "a phrase matches itself", 0.0001)
	var softer: PackedFloat32Array = AudioSynth.decode(AudioSynth.synthesize(&"level_complete_1"))
	for k: int in range(softer.size()):
		softer[k] *= 0.5
	assert_near(_cosine(own, _pitch_profile(softer)), 1.0, "loudness does not change the notes", 0.0001)


# The pitch profile of a phrase (see test_world_phrases_differ_in_their_notes).
func _pitch_profile(samples: PackedFloat32Array) -> PackedFloat32Array:
	var profile: PackedFloat32Array = PackedFloat32Array()
	for at: float in PROFILE_FRAMES:
		var frame: PackedFloat32Array = PackedFloat32Array()
		var length: float = 0.0
		for midi: int in range(48, 97):
			var hz: float = 440.0 * pow(2.0, float(midi - 69) / 12.0)
			var level: float = _tone_level(samples, at, at + 0.15, hz)
			frame.append(level)
			length += level * level
		length = maxf(sqrt(length), 0.000001)
		for k: int in range(frame.size()):
			profile.append(frame[k] / length)
	return profile


func _cosine(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var dot: float = 0.0
	var aa: float = 0.0
	var bb: float = 0.0
	for k: int in range(mini(a.size(), b.size())):
		dot += a[k] * b[k]
		aa += a[k] * a[k]
		bb += b[k] * b[k]
	return dot / maxf(sqrt(aa * bb), 0.000001)


# Amplitude of the `hz` component of `samples` (at SFX_RATE) between
# `from_sec` and `to_sec`: Goertzel over a Hann window.
func _tone_level(samples: PackedFloat32Array, from_sec: float, to_sec: float, hz: float) -> float:
	var from: int = clampi(roundi(from_sec * float(AudioSynth.SFX_RATE)), 0, samples.size())
	var to: int = clampi(roundi(to_sec * float(AudioSynth.SFX_RATE)), from, samples.size())
	var count: int = to - from
	if count < 2:
		return 0.0
	var coeff: float = 2.0 * cos(TAU * hz / float(AudioSynth.SFX_RATE))
	var step: float = TAU / float(count - 1)
	var s1: float = 0.0
	var s2: float = 0.0
	for k: int in range(count):
		var s0: float = samples[from + k] * (0.5 - 0.5 * cos(step * float(k))) + coeff * s1 - s2
		s2 = s1
		s1 = s0
	var power: float = s1 * s1 + s2 * s2 - coeff * s1 * s2
	return sqrt(maxf(power, 0.0)) * 4.0 / float(count)


# Mean absolute difference of the two loudness envelopes (RMS per 50 ms,
# each scaled to its own loudest window) over the shorter length.
func _envelope_distance(a: PackedInt32Array, b: PackedInt32Array) -> float:
	var ea: Array[float] = _envelope(a)
	var eb: Array[float] = _envelope(b)
	var count: int = mini(ea.size(), eb.size())
	var total: float = 0.0
	for i: int in range(count):
		total += absf(ea[i] - eb[i])
	return total / float(maxi(count, 1))


func _envelope(samples: PackedInt32Array) -> Array[float]:
	var window: int = AudioSynth.SFX_RATE / 20
	var out: Array[float] = []
	var loudest: float = 0.0
	var start: int = 0
	while start + window <= samples.size():
		var rms: float = _stats(samples.slice(start, start + window))[2]
		out.append(rms)
		loudest = maxf(loudest, rms)
		start += window
	for i: int in range(out.size()):
		out[i] = out[i] / maxf(loudest, 0.000001)
	return out


func test_formant_partials() -> void:
	for vowel: StringName in AudioSynth.VOWEL_FORMANTS:
		for f0: float in [196.0, 392.0, 523.25]:
			var label: String = "%s on %.0f Hz" % [vowel, f0]
			var partials: Array[Vector2] = AudioSynth.formant_partials(f0, vowel)
			assert_true(partials.size() >= 2, "%s has partials (%d)" % [label, partials.size()])
			var strongest: float = 0.0
			for partial: Vector2 in partials:
				# Whole harmonics of the sung note, in range, normalised.
				var k: float = partial.x / f0
				assert_near(k, roundf(k), label, 0.0001)
				assert_true(partial.x <= AudioSynth.VOWEL_MAX_HZ, label)
				assert_true(partial.y >= AudioSynth.VOWEL_MIN_PARTIAL and partial.y <= 1.0, label)
				strongest = maxf(strongest, partial.y)
			assert_near(strongest, 1.0, label)
	# The formants shape the spectrum: on G3 the strongest harmonic of "ah"
	# sits near its first formant (850 Hz), that of "ee" low (F1 310 Hz), and "ee"
	# keeps a second peak high up (near 2790 Hz) that "oo" does not have.
	assert_near(_strongest_hz(AudioSynth.formant_partials(196.0, &"ah")), 784.0, "ah", 1.0)
	assert_true(_strongest_hz(AudioSynth.formant_partials(196.0, &"ee")) < 500.0, "ee peaks low")
	assert_true(_level_near(AudioSynth.formant_partials(196.0, &"ee"), 2744.0) > 2.0 * _level_near(AudioSynth.formant_partials(196.0, &"oo"), 2744.0),
			"ee is brighter than oo")
	assert_eq(AudioSynth.formant_partials(0.0, &"ah").size(), 0)
	assert_eq(AudioSynth.formant_partials(392.0, &"zz").size(), 0)


func _strongest_hz(partials: Array[Vector2]) -> float:
	var best: Vector2 = Vector2.ZERO
	for partial: Vector2 in partials:
		if partial.y > best.y:
			best = partial
	return best.x


func _level_near(partials: Array[Vector2], hz: float) -> float:
	for partial: Vector2 in partials:
		if absf(partial.x - hz) < 1.0:
			return partial.y
	return 0.0


## Windows (seconds) of the perfect-turn voice where one vowel sounds alone.
const EH_WINDOW: Vector2 = Vector2(0.2, 0.4)
const EE_WINDOW: Vector2 = Vector2(0.64, 0.76)
const OO_WINDOW: Vector2 = Vector2(1.05, 1.4)
## The second-formant band of eh and ee, and the band of oo's second formant.
const HIGH_BAND: Vector2 = Vector2(1800.0, 3400.0)
const LOW_BAND: Vector2 = Vector2(700.0, 1300.0)


func test_perfect_turn_sings_over_the_chord() -> void:
	# The "equilibrium" voice (spec 9), heard: each sung note (G4 and C5)
	# alone, its harmonics measured in the window of each vowel.
	var job: AudioSynth.Job = AudioSynth.build(&"perfect_turn")
	assert_true(job.seconds() <= 2.0, "a bonus, not a song (%.2f s)" % job.seconds())
	for f0: float in [AudioSynth.G4, AudioSynth.C5]:
		var sung: Array[float] = [f0]
		var voice: PackedFloat32Array = _render(AudioSynth.perfect_turn_job(&"probe", 1.0, false, sung))
		_assert_vowel_order(voice, f0, "%.0f Hz" % f0)
	# The voice is in the real sound, over the chord: the chord alone has
	# next to nothing in the second-formant band (its highest partial is
	# E5 x 2), the full sound has the voice's harmonics there.
	var none: Array[float] = []
	var chord: PackedFloat32Array = _render(AudioSynth.perfect_turn_job(&"probe", 1.0, true, none))
	var full: PackedFloat32Array = AudioSynth.decode(AudioSynth.synthesize(&"perfect_turn"))
	for window: Vector2 in [EH_WINDOW, EE_WINDOW]:
		for f0: float in [AudioSynth.G4, AudioSynth.C5]:
			var with_voice: float = _band_share(full, window, f0, HIGH_BAND)
			var without: float = _band_share(chord, window, f0, HIGH_BAND)
			print("       %.0f Hz at %.2f s: band share %.5f, chord alone %.6f" % [f0, window.x, with_voice, without])
			assert_true(with_voice > 0.002 and with_voice > 20.0 * without,
					"%.0f Hz is sung over the chord at %.2f s (band share %.4f, chord alone %.5f)" % [f0, window.x, with_voice, without])


func test_f_variants_keep_the_formants() -> void:
	# In F the notes go up a fourth and the formants stay: the voice of
	# perfect_turn_f sings G4 x KEY_F_PITCH (= C5), and its vowels have the
	# same second-formant band as in C. A pitch-scaled C voice would carry
	# that band up by a third (x 1.33).
	assert_near(AudioSynth.KEY_F_PITCH, pow(2.0, 5.0 / 12.0), "a fourth", 0.000001)
	for sound: StringName in AudioSynth.KEY_F_VARIANTS:
		var variant: StringName = AudioSynth.KEY_F_VARIANTS[sound]
		assert_true(AudioSynth.has_sound(variant), String(variant))
		assert_false(AudioSynth.SFX_NAMES.has(variant), "%s is not played by name" % variant)
		var stream: AudioStreamWAV = AudioSynth.synthesize(variant)
		assert_not_null(stream, String(variant))
		if stream != null:
			assert_near(stream.get_length(), AudioSynth.synthesize(sound).get_length(), "%s lasts as long as %s" % [variant, sound], 0.001)
	var sung: Array[float] = [AudioSynth.G4]
	var raised: float = AudioSynth.G4 * AudioSynth.KEY_F_PITCH
	var in_c: PackedFloat32Array = _render(AudioSynth.perfect_turn_job(&"probe", 1.0, false, sung))
	var in_f: PackedFloat32Array = _render(AudioSynth.perfect_turn_job(&"probe", AudioSynth.KEY_F_PITCH, false, sung))
	assert_true(_tone_level(in_f, EH_WINDOW.x, EH_WINDOW.y, raised) > 5.0 * _tone_level(in_f, EH_WINDOW.x, EH_WINDOW.y, AudioSynth.G4),
			"the F voice sings a fourth higher")
	_assert_vowel_order(in_f, raised, "in F")
	for window: Vector2 in [EH_WINDOW, EE_WINDOW]:
		var centre_c: float = _band_centroid(in_c, window, AudioSynth.G4, HIGH_BAND)
		var centre_f: float = _band_centroid(in_f, window, raised, HIGH_BAND)
		print("       second formant at %.2f s: %.0f Hz in C, %.0f Hz in F" % [window.x, centre_c, centre_f])
		assert_true(absf(centre_f - centre_c) < 0.1 * centre_c,
				"second formant held at %.2f s: %.0f Hz in C, %.0f Hz in F (pitch scaling would give %.0f)" % [window.x, centre_c, centre_f, centre_c * AudioSynth.KEY_F_PITCH])
	# The real variants are built the same way: perfect_turn_f and
	# level_complete_5_f sing the formant partials of the raised notes, and
	# their breath noise stays on the vowel's second formant.
	var turn_notes: Array[float] = [AudioSynth.G4 * AudioSynth.KEY_F_PITCH, AudioSynth.C5 * AudioSynth.KEY_F_PITCH]
	var turn_vowels: Array[StringName] = [&"eh", &"ee", &"oo"]
	_assert_sings(AudioSynth.build(&"perfect_turn_f"), turn_notes, turn_vowels)
	var phrase_notes: Array[float] = [AudioSynth.C5 * AudioSynth.KEY_F_PITCH]
	var phrase_vowels: Array[StringName] = [&"ah"]
	_assert_sings(AudioSynth.build(&"level_complete_5_f"), phrase_notes, phrase_vowels)
	for sound: StringName in AudioSynth.KEY_F_VARIANTS:
		var filters: Array[float] = _noise_filters(AudioSynth.build(sound))
		assert_false(filters.is_empty(), "%s has a breath" % sound)
		assert_eq(_noise_filters(AudioSynth.build(AudioSynth.KEY_F_VARIANTS[sound])), filters,
				"%s keeps the breath on the formant" % sound)


# eh -> ee -> oo, read from the harmonics of `f0` in `samples`: the second
# formant rises from eh (2330 Hz) to ee (2790 Hz), then falls to oo (950 Hz),
# which leaves the high band nearly empty.
func _assert_vowel_order(samples: PackedFloat32Array, f0: float, label: String) -> void:
	var eh: float = _band_centroid(samples, EH_WINDOW, f0, HIGH_BAND)
	var ee: float = _band_centroid(samples, EE_WINDOW, f0, HIGH_BAND)
	var tilt_eh: float = _band_power(samples, EH_WINDOW, f0, HIGH_BAND) / maxf(_band_power(samples, EH_WINDOW, f0, LOW_BAND), 1e-12)
	var tilt_ee: float = _band_power(samples, EE_WINDOW, f0, HIGH_BAND) / maxf(_band_power(samples, EE_WINDOW, f0, LOW_BAND), 1e-12)
	var tilt_oo: float = _band_power(samples, OO_WINDOW, f0, HIGH_BAND) / maxf(_band_power(samples, OO_WINDOW, f0, LOW_BAND), 1e-12)
	print("       %s: centroid eh %.0f ee %.0f; high/low eh %.3f ee %.3f oo %.4f" % [label, eh, ee, tilt_eh, tilt_ee, tilt_oo])
	assert_true(eh > 2000.0 and eh < 2700.0, "%s: eh has its second formant near 2330 Hz (%.0f)" % [label, eh])
	assert_true(ee > eh + 150.0, "%s: ee is brighter than eh (%.0f > %.0f Hz)" % [label, ee, eh])
	assert_true(tilt_oo < 0.25 * minf(tilt_eh, tilt_ee),
			"%s: oo moves the second formant down (high/low %.3f; eh %.3f, ee %.3f)" % [label, tilt_oo, tilt_eh, tilt_ee])
	assert_true(_band_power(samples, OO_WINDOW, f0, LOW_BAND) > 0.0001, "%s: oo is sung" % label)


func _render(job: AudioSynth.Job) -> PackedFloat32Array:
	job.finish()
	return AudioSynth.decode(job.stream)


# Summed power of the harmonics of `f0` inside `band` (Hz) in `window` (s).
func _band_power(samples: PackedFloat32Array, window: Vector2, f0: float, band: Vector2) -> float:
	var total: float = 0.0
	var k: int = ceili(band.x / f0)
	while float(k) * f0 <= band.y:
		var level: float = _tone_level(samples, window.x, window.y, float(k) * f0)
		total += level * level
		k += 1
	return total


# Power-weighted mean frequency of the harmonics of `f0` inside `band`.
func _band_centroid(samples: PackedFloat32Array, window: Vector2, f0: float, band: Vector2) -> float:
	var total: float = 0.0
	var weighted: float = 0.0
	var k: int = ceili(band.x / f0)
	while float(k) * f0 <= band.y:
		var level: float = _tone_level(samples, window.x, window.y, float(k) * f0)
		total += level * level
		weighted += level * level * float(k) * f0
		k += 1
	return weighted / maxf(total, 1e-12)


# _band_power as a share of the power of the whole window.
func _band_share(samples: PackedFloat32Array, window: Vector2, f0: float, band: Vector2) -> float:
	var from: int = roundi(window.x * float(AudioSynth.SFX_RATE))
	var to: int = roundi(window.y * float(AudioSynth.SFX_RATE))
	var mean_square: float = 0.0
	for k: int in range(from, to):
		mean_square += samples[k] * samples[k]
	mean_square /= float(maxi(to - from, 1))
	# A sine of amplitude a has power a^2 / 2.
	return _band_power(samples, window, f0, band) * 0.5 / maxf(mean_square, 1e-12)


# `job` has a sine at every formant partial of each note in `notes` on each
# vowel in `vowels`.
func _assert_sings(job: AudioSynth.Job, notes: Array[float], vowels: Array[StringName]) -> void:
	var frequencies: Dictionary = {}
	for voice: AudioSynth.Voice in job.voices:
		if voice.wave == AudioSynth.Wave.SINE:
			frequencies[roundi(voice.inc * float(job.rate) / TAU)] = true
	for note: float in notes:
		for vowel: StringName in vowels:
			for partial: Vector2 in AudioSynth.formant_partials(note, vowel):
				assert_true(frequencies.has(roundi(partial.x)), "%s: %s on %.0f Hz has its partial at %.0f Hz" % [job.name, vowel, note, partial.x])


# The filter coefficients of the band-noise voices of `job`, in order.
func _noise_filters(job: AudioSynth.Job) -> Array[float]:
	var filters: Array[float] = []
	for voice: AudioSynth.Voice in job.voices:
		if voice.wave == AudioSynth.Wave.NOISE_BAND:
			filters.append(snappedf(voice.inc, 0.000001))
	return filters


func test_voice_envelope_and_bounds() -> void:
	var job: AudioSynth.Job = AudioSynth.Job.new(&"probe", 0.1)
	assert_eq(job.length, 2205)
	assert_near(job.seconds(), 0.1)
	job.tone(AudioSynth.Wave.SINE, 0.0, 0.1, 440.0, 440.0, 1.0, 0.01, 0.0, 0.02)
	assert_eq(job.voices.size(), 1)
	var voice: AudioSynth.Voice = job.voices[0]
	assert_eq(voice.attack, 221)
	assert_eq(voice.release, 441)
	# A voice that starts after the end, or has no room, is not added.
	job.tone(AudioSynth.Wave.SINE, 0.5, 0.1, 440.0, 440.0, 1.0)
	job.tone(AudioSynth.Wave.SINE, 0.0999, 0.1, 440.0, 440.0, 1.0)
	assert_eq(job.voices.size(), 1)
	# A voice that would run past the end is cut to fit.
	job.tone(AudioSynth.Wave.TRIANGLE, 0.05, 1.0, 220.0, 440.0, 0.5)
	assert_eq(job.voices.size(), 2)
	assert_eq(job.voices[1].start + job.voices[1].length, job.length)
	job.finish()
	var samples: PackedFloat32Array = AudioSynth.decode(job.stream)
	assert_eq(samples.size(), 2205)
	assert_near(samples[0], 0.0, "starts at zero", 0.001)
	assert_near(samples[samples.size() - 1], 0.0, "ends at zero", 0.005)


func test_loop_voice_wraps_around() -> void:
	var job: AudioSynth.Job = AudioSynth.Job.new(&"probe_loop", 1.0, AudioSynth.MUSIC_RATE, true)
	# Starts 0.2 s before the end and lasts 0.5 s: 0.3 s land at the start.
	job.tone(AudioSynth.Wave.SINE, 0.8, 0.5, 300.0, 300.0, 1.0, 0.05, 0.0, 0.05)
	job.finish()
	var samples: PackedFloat32Array = AudioSynth.decode(job.stream)
	var count: int = samples.size()
	assert_eq(count, AudioSynth.MUSIC_RATE)
	var head: float = 0.0
	var middle: float = 0.0
	var tail: float = 0.0
	for i: int in range(count):
		var level: float = absf(samples[i])
		if i < count * 2 / 10:
			head = maxf(head, level)
		elif i > count * 4 / 10 and i < count * 7 / 10:
			middle = maxf(middle, level)
		elif i > count * 85 / 100:
			tail = maxf(tail, level)
	assert_true(head > 0.5, "the wrapped part is at the start of the loop")
	assert_true(tail > 0.5, "the first part is at the end of the loop")
	assert_near(middle, 0.0, "silence in between", 0.001)
	assert_true(absf(samples[0] - samples[count - 1]) < 0.2, "continuous across the wrap")


func test_post_steps() -> void:
	var buf: PackedFloat32Array = PackedFloat32Array([0.0, 1.0, 0.0, 0.0, 5.0, -5.0])
	AudioSynth.Dsp.apply_post([&"echo", 2, 0.5], buf, 0, 4, 0.0)
	assert_near(buf[3], 0.5, "echo of the 1.0 two samples earlier")
	AudioSynth.Dsp.apply_post([&"clip", 1.0], buf, 4, 6, 0.0)
	assert_true(buf[4] < 1.0 and buf[4] > 0.99, "soft clip keeps the peak under 1")
	assert_true(buf[5] > -1.0 and buf[5] < -0.99)
	var flat: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
	var state: float = AudioSynth.Dsp.apply_post([&"lowpass", 0.5], flat, 0, 2, 0.0)
	assert_near(flat[0], 0.5)
	assert_near(flat[1], 0.75)
	assert_near(state, 0.75)
	state = AudioSynth.Dsp.apply_post([&"lowpass", 0.5], flat, 2, 4, state)
	assert_near(flat[3], 0.9375, "the filter state carries across blocks")
	assert_near(AudioSynth.Dsp.apply_post([], flat, 0, 4, 0.25), 0.25, "an empty step does nothing")


func test_synthesis_time() -> void:
	var sfx_usec: int = 0
	var slowest_usec: int = 0
	var slowest: StringName = &""
	for sound: StringName in AudioSynth.SFX_NAMES:
		var job: AudioSynth.Job = AudioSynth.build(sound)
		job.finish()
		sfx_usec += job.usec
		if job.usec > slowest_usec:
			slowest_usec = job.usec
			slowest = sound
	var music_usec: int = 0
	for layer: StringName in AudioSynth.MUSIC_LAYERS:
		var job: AudioSynth.Job = AudioSynth.build(layer)
		job.finish()
		music_usec += job.usec
	print("       synthesis: %d sound effects %.1f ms (slowest %s %.1f ms), %d music layers %.1f ms" % [
		AudioSynth.SFX_NAMES.size(), float(sfx_usec) / 1000.0, slowest, float(slowest_usec) / 1000.0,
		AudioSynth.MUSIC_LAYERS.size(), float(music_usec) / 1000.0,
	])
	# Generous limits: this only catches a renderer that became far slower.
	assert_true(sfx_usec < 3000000, "all sound effects in %.1f ms" % (float(sfx_usec) / 1000.0))
	assert_true(music_usec < 3000000, "all music layers in %.1f ms" % (float(music_usec) / 1000.0))
	# One call with a small budget returns promptly instead of finishing the job.
	var slow_job: AudioSynth.Job = AudioSynth.build(&"music_pad")
	var began: int = Time.get_ticks_usec()
	var finished: bool = slow_job.step(1000)
	var took: int = Time.get_ticks_usec() - began
	assert_false(finished, "a 1 ms budget does not finish an 11 second layer")
	assert_true(took < 50000, "a 1 ms budget returned after %d usec" % took)
