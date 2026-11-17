extends "res://tests/test_base.gd"
## audio_synth.gd: every named sound renders to a sane, non-clipping buffer,
## loops close without a click, and the block-wise renderer gives the same
## result as rendering in one go.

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
	assert_eq(AudioSynth.SFX_NAMES.size(), 29)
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
