class_name TrayAudio
extends Node

## Zero-bloat procedural tactile audio engine for DiceLock.
## Synthesizes material-aware dice impacts (Ivory, Brass, Obsidian, Crimson Enamel),
## wooden cup rattle, dice-on-dice clacks, wood rail knocks, warm copy chimes,
## UI switch ticks, and optional seamless looping cozy ambient audio (Soft Rain / Warm Hearth).

const SAMPLE_RATE := 44100
const VOICE_POOL_SIZE := 10

var muted: bool = false

var _voices: Array[AudioStreamPlayer] = []
var _voice_cursor: int = 0
var _rng := RandomNumberGenerator.new()

var _bounce_streams: Dictionary = {} # TrayThemeLibrary.DiceSkin -> Array[AudioStream]
var _clack_streams: Dictionary = {}  # TrayThemeLibrary.DiceSkin -> AudioStreamWAV
var _wood_knock_stream: AudioStreamWAV
var _custom_dice_samples: Array[AudioStream] = [] # Optional drop-in real recordings in res://assets/audio/dice/
var _chime_stream: AudioStreamWAV
var _tick_stream: AudioStreamWAV


func _ready() -> void:
	_rng.randomize()
	for i in range(VOICE_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "Voice_%d" % i
		add_child(p)
		_voices.append(p)

	_load_custom_dice_samples()
	_synthesize_all()


func _load_custom_dice_samples() -> void:
	var dir := DirAccess.open("res://assets/audio/dice")
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and (fname.ends_with(".ogg") or fname.ends_with(".wav")):
			var res := load("res://assets/audio/dice/" + fname)
			if res is AudioStream:
				_custom_dice_samples.append(res)
		fname = dir.get_next()
	dir.list_dir_end()


func _synthesize_all() -> void:
	# 3 subtly distinct multi-modal "corner-then-flat" impact variations per dice material
	_bounce_streams[TrayThemeLibrary.DiceSkin.IVORY] = [
		_synth_dice_impact(1160.0, 2420.0, 0.095, 0.27, 0.013, 101),
		_synth_dice_impact(1230.0, 2580.0, 0.090, 0.25, 0.017, 102),
		_synth_dice_impact(1095.0, 2310.0, 0.098, 0.28, 0.011, 103),
	]
	_bounce_streams[TrayThemeLibrary.DiceSkin.BRUSHED_BRASS] = [
		_synth_dice_impact(1820.0, 3950.0, 0.155, 0.50, 0.014, 201),
		_synth_dice_impact(1910.0, 4120.0, 0.145, 0.46, 0.018, 202),
		_synth_dice_impact(1740.0, 3780.0, 0.160, 0.52, 0.012, 203),
	]
	_bounce_streams[TrayThemeLibrary.DiceSkin.OBSIDIAN_GOLD] = [
		_synth_dice_impact(2340.0, 4780.0, 0.105, 0.36, 0.012, 301),
		_synth_dice_impact(2480.0, 5020.0, 0.098, 0.34, 0.016, 302),
		_synth_dice_impact(2220.0, 4560.0, 0.108, 0.38, 0.010, 303),
	]
	_bounce_streams[TrayThemeLibrary.DiceSkin.CRIMSON_ENAMEL] = [
		_synth_dice_impact(1370.0, 2890.0, 0.095, 0.30, 0.013, 401),
		_synth_dice_impact(1445.0, 3040.0, 0.092, 0.28, 0.016, 402),
		_synth_dice_impact(1310.0, 2760.0, 0.098, 0.31, 0.011, 403),
	]

	# Crisp dice-on-dice clacks (higher resonance, minimal felt thump)
	_clack_streams[TrayThemeLibrary.DiceSkin.IVORY] = _synth_dice_clack(2150.0, 3850.0, 0.055)
	_clack_streams[TrayThemeLibrary.DiceSkin.BRUSHED_BRASS] = _synth_dice_clack(2900.0, 5400.0, 0.110)
	_clack_streams[TrayThemeLibrary.DiceSkin.OBSIDIAN_GOLD] = _synth_dice_clack(3400.0, 6200.0, 0.068)
	_clack_streams[TrayThemeLibrary.DiceSkin.CRIMSON_ENAMEL] = _synth_dice_clack(2350.0, 4100.0, 0.060)

	_wood_knock_stream = _synth_wood_knock(0.075)
	_chime_stream = _synth_copy_chime(0.34)
	_tick_stream = _synth_ui_tick(0.028)


func set_muted(is_muted: bool) -> void:
	muted = is_muted


func play_bounce(strength: float, skin: TrayThemeLibrary.DiceSkin) -> void:
	if muted:
		return
	var clamped := clampf(strength, 0.15, 1.0)
	var db := linear_to_db(clamped * 0.68)
	var pitch := _rng.randf_range(0.93, 1.08) + (1.0 - clamped) * 0.05

	if not _custom_dice_samples.is_empty():
		var sample: AudioStream = _custom_dice_samples[_rng.randi_range(0, _custom_dice_samples.size() - 1)]
		_play_stream(sample, db, pitch)
		return

	var variants: Array = _bounce_streams.get(skin, _bounce_streams[TrayThemeLibrary.DiceSkin.IVORY])
	var stream: AudioStream = variants[_rng.randi_range(0, variants.size() - 1)]
	_play_stream(stream, db, pitch)

	# Layer occasional crisp dice-on-dice clack or subtle wood rail knock
	if clamped > 0.50 and _rng.randf() < 0.42:
		var clack: AudioStreamWAV = _clack_streams.get(skin, _clack_streams[TrayThemeLibrary.DiceSkin.IVORY])
		_play_stream(clack, linear_to_db(clamped * 0.30), _rng.randf_range(0.90, 1.14))
	elif clamped > 0.75 and _rng.randf() < 0.22:
		_play_stream(_wood_knock_stream, linear_to_db(clamped * 0.26), _rng.randf_range(0.92, 1.08))


func play_copy_chime() -> void:
	if muted:
		return
	_play_stream(_chime_stream, -7.0, 1.0)


func play_ui_tick() -> void:
	if muted:
		return
	_play_stream(_tick_stream, -14.5, _rng.randf_range(0.97, 1.04))


func _play_stream(stream: AudioStream, volume_db: float, pitch_scale: float) -> void:
	if stream == null or _voices.is_empty():
		return
	var player := _voices[_voice_cursor]
	_voice_cursor = (_voice_cursor + 1) % _voices.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()


## Synthesizes a realistic multi-modal "corner hit -> flat slap" felt+material dice impact.
func _synth_dice_impact(
	freq_a: float,
	freq_b: float,
	duration: float,
	ring_amount: float,
	slap_delay: float,
	seed_val: int
) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var noise_rng := RandomNumberGenerator.new()
	noise_rng.seed = seed_val

	var freq_c := freq_a * 1.414
	var freq_d := freq_b * 1.29
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		# Initial corner-edge felt thump + resonant modes
		var thump := sin(TAU * 138.0 * t) * exp(-t * 46.0) * 0.50
		var ring_decay := exp(-t * (26.0 / maxf(0.15, ring_amount)))
		var clack := (
			sin(TAU * freq_a * t) * 0.45
			+ sin(TAU * freq_b * t) * 0.30
			+ sin(TAU * freq_c * t) * 0.15
			+ sin(TAU * freq_d * t) * 0.10
		) * ring_decay * ring_amount

		# Secondary micro-slap (~12-18ms later) when die settles flat onto the felt
		var slap := 0.0
		if t >= slap_delay:
			var ts := t - slap_delay
			slap = (
				sin(TAU * 175.0 * ts) * exp(-ts * 62.0) * 0.32
				+ sin(TAU * freq_a * 0.94 * ts) * exp(-ts * 54.0) * ring_amount * 0.42
			)

		# Dry physical contact transient (ultra-short band-shaped impulse, zero breathy whoosh)
		var raw_noise := noise_rng.randf_range(-1.0, 1.0)
		lp = lp * 0.55 + raw_noise * 0.45
		var contact := lp * exp(-t * 210.0) * 0.48
		_write_s16(pcm, i, thump + clack + slap + contact)

	return _wrap_wav(pcm, false)


## Synthesizes a sharp dice-on-dice clink.
func _synth_dice_clack(freq_a: float, freq_b: float, duration: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 68.0)
		var s := (sin(TAU * freq_a * t) * 0.58 + sin(TAU * freq_b * t) * 0.42) * env * 0.75
		_write_s16(pcm, i, s)
	return _wrap_wav(pcm, false)


## Synthesizes a hollow walnut wood rail knock.
func _synth_wood_knock(duration: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var body := sin(TAU * 320.0 * t) * exp(-t * 36.0) * 0.62
		var overtone := sin(TAU * 690.0 * t) * exp(-t * 58.0) * 0.28
		_write_s16(pcm, i, body + overtone)
	return _wrap_wav(pcm, false)


## Synthesizes a warm three-harmonic two-note chime (C5 -> G5) on Copy.
func _synth_copy_chime(duration: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)

	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var note1 := (sin(TAU * 523.25 * t) * 0.42 + sin(TAU * 1046.5 * t) * 0.10) * exp(-t * 13.0)
		var note2 := 0.0
		if t >= 0.062:
			var t2 := t - 0.062
			note2 = (
				sin(TAU * 783.99 * t2) * 0.48
				+ sin(TAU * 1567.98 * t2) * 0.14
				+ sin(TAU * 2351.97 * t2) * 0.05
			) * exp(-t2 * 10.5)
		_write_s16(pcm, i, note1 + note2)

	return _wrap_wav(pcm, false)


## Synthesizes a quiet, crisp mechanical switch tick.
func _synth_ui_tick(duration: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		_write_s16(pcm, i, sin(TAU * 1650.0 * t) * exp(-t * 145.0) * 0.55)
	return _wrap_wav(pcm, false)


static func _write_s16(pcm: PackedByteArray, idx: int, value: float) -> void:
	var s16 := int(clampf(value, -0.98, 0.98) * 32767.0)
	pcm[idx * 2] = s16 & 0xFF
	pcm[idx * 2 + 1] = (s16 >> 8) & 0xFF


func _wrap_wav(pcm_data: PackedByteArray, loop: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm_data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = pcm_data.size() / 2
	return wav
