extends Node
## Prosedural Offroad Ses Motoru (AudioStreamGenerator):
## Dizel motor devri/yuku, camur sesi, vinc, korna, UI tiklamalari ve sakin dag muzigi.

const MIX_RATE: float = 11025.0
const MAX_VOICES: int = 8

var muted: bool = false
var music_muted: bool = false
var master_volume: float = 0.85
var sfx_volume: float = 0.9
var music_volume: float = 0.55

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _v_active: PackedInt32Array
var _v_wave: PackedInt32Array
var _v_freq: PackedFloat32Array
var _v_phase: PackedFloat32Array
var _v_dur: PackedFloat32Array
var _v_elapsed: PackedFloat32Array
var _v_vol: PackedFloat32Array

var _eng_rpm: float = 750.0
var _eng_load: float = 0.0
var _eng_heavy: float = 0.0
var _eng_live: float = 0.0
var _eng_ph: float = 0.0
var _eng_ph2: float = 0.0
var _eng_lp: float = 0.0
var _music_timer: float = 0.6
var _music_step: int = 0

const MELODY := [220.0, 0.0, 261.6, 293.7, 329.6, 0.0, 293.7, 261.6, 196.0, 0.0, 246.9, 261.6, 220.0, 0.0, 164.8, 0.0]
const BASS := [110.0, 0.0, 110.0, 0.0, 82.4, 0.0, 98.0, 0.0, 98.0, 0.0, 110.0, 0.0, 82.4, 0.0, 110.0, 0.0]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_v_active.resize(MAX_VOICES); _v_wave.resize(MAX_VOICES); _v_freq.resize(MAX_VOICES)
	_v_phase.resize(MAX_VOICES); _v_dur.resize(MAX_VOICES); _v_elapsed.resize(MAX_VOICES)
	_v_vol.resize(MAX_VOICES)
	if DisplayServer.get_name() == "headless":
		return
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.09
	_player = AudioStreamPlayer.new()
	_player.stream = gen
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

func _process(delta: float) -> void:
	if _playback == null:
		return
	if _eng_live > 0.0:
		_eng_live = maxf(0.0, _eng_live - delta)
	if not muted and not music_muted and music_volume > 0.02:
		_music_timer -= delta
		if _music_timer <= 0.0:
			_music_timer = 0.52
			var f_m: float = MELODY[_music_step % MELODY.size()]
			var f_b: float = BASS[_music_step % BASS.size()]
			if f_m > 0.0:
				tone(f_m, 0.34, "triangle", 0.045 * music_volume)
			if f_b > 0.0:
				tone(f_b, 0.42, "sine", 0.055 * music_volume)
			_music_step += 1
	_fill_buffer()

func set_engine(rpm: float, load_factor: float, heavy_truck: bool = false) -> void:
	_eng_rpm = clampf(rpm, 600.0, 6000.0)
	_eng_load = clampf(load_factor, 0.0, 1.0)
	_eng_heavy = 1.0 if heavy_truck else 0.0
	_eng_live = 0.25

func tone(freq: float, dur: float = 0.08, wave: String = "triangle", vol: float = 0.14) -> void:
	if muted or _playback == null:
		return
	var w := 2
	match wave:
		"sine": w = 0
		"square": w = 1
		"saw": w = 3
		"noise": w = 4
	for i in range(MAX_VOICES):
		if _v_active[i] == 0:
			_v_active[i] = 1
			_v_wave[i] = w
			_v_freq[i] = freq
			_v_phase[i] = 0.0
			_v_dur[i] = maxf(0.015, dur)
			_v_elapsed[i] = 0.0
			_v_vol[i] = vol * sfx_volume
			return

func click() -> void:
	tone(620.0, 0.03, "triangle", 0.11)

func shift_clunk() -> void:
	tone(145.0, 0.06, "square", 0.10)
	tone(95.0, 0.09, "noise", 0.08)

func winch_tick() -> void:
	tone(410.0, 0.035, "saw", 0.07)

func horn(heavy: bool = false) -> void:
	if heavy:
		tone(185.0, 0.28, "saw", 0.15)
		tone(233.0, 0.28, "square", 0.12)
	else:
		tone(392.0, 0.22, "triangle", 0.14)
		tone(493.9, 0.22, "square", 0.10)

func success() -> void:
	tone(523.3, 0.10, "triangle", 0.14)
	tone(659.3, 0.14, "triangle", 0.14)
	tone(784.0, 0.22, "triangle", 0.16)

func warn() -> void:
	tone(220.0, 0.14, "square", 0.12)

func _fill_buffer() -> void:
	var frames: int = _playback.get_frames_available()
	if frames <= 0:
		return
	var dt: float = 1.0 / MIX_RATE
	var base_eng_f: float = (34.0 if _eng_heavy > 0.5 else 48.0) + (_eng_rpm / 6000.0) * (72.0 if _eng_heavy > 0.5 else 115.0)
	var eng_gain: float = (0.045 + _eng_load * 0.075) * sfx_volume * (1.0 if _eng_live > 0.0 else 0.0)
	for _k in range(frames):
		var s: float = 0.0
		if not muted:
			if eng_gain > 0.001:
				_eng_ph = fmod(_eng_ph + base_eng_f * dt, 1.0)
				_eng_ph2 = fmod(_eng_ph2 + base_eng_f * 2.01 * dt, 1.0)
				var raw: float = (1.0 if _eng_ph < 0.45 else -1.0) * 0.55 + sin(_eng_ph2 * TAU) * 0.45
				_eng_lp = lerpf(_eng_lp, raw, 0.22)
				s += _eng_lp * eng_gain
			for i in range(MAX_VOICES):
				if _v_active[i] == 0:
					continue
				_v_elapsed[i] += dt
				if _v_elapsed[i] >= _v_dur[i]:
					_v_active[i] = 0
					continue
				var env: float = 1.0 - (_v_elapsed[i] / _v_dur[i])
				_v_phase[i] = fmod(_v_phase[i] + _v_freq[i] * dt, 1.0)
				var p: float = _v_phase[i]
				var v: float = 0.0
				match _v_wave[i]:
					0: v = sin(p * TAU)
					1: v = 1.0 if p < 0.5 else -1.0
					2: v = absf(p * 4.0 - 2.0) - 1.0
					3: v = p * 2.0 - 1.0
					4: v = randf() * 2.0 - 1.0
				s += v * _v_vol[i] * env
		s = clampf(s * master_volume, -0.85, 0.85)
		_playback.push_frame(Vector2(s, s))
