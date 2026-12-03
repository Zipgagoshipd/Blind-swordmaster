extends Node
## 효과음 재생. 소리 버스(SFX/UI)를 만들고, 귀가 먹먹할 때 낮은음만 들리게 막는다.
## 게임 소리는 AudioStreamPlayer2D 로 좌우 패닝과 거리 감쇠를 받는다.

const DIR := "res://assets/sfx/"
const POOL_2D := 40
const POOL_UI := 8

## 같은 소리의 변형 개수 (step → step_1.wav ~ step_3.wav)
const VARIANTS := {
	"step": 3,
	"step_run": 2,
	"slash": 2,
}

## 반복 재생하는 소리
const LOOPS: Array[String] = ["stream_loop", "rain_loop", "wind_loop"]

var _cache := {}
var _pool2d: Array[AudioStreamPlayer2D] = []
var _pool_ui: Array[AudioStreamPlayer] = []
var _next2d := 0
var _next_ui := 0
var _lowpass: AudioEffectLowPassFilter
var _deaf := 0.0
var _tinnitus: AudioStreamPlayer
var _quitting := false        ## 끝내는 중에는 새 소리를 내지 않는다
var _loops := []              ## make_loop, make_bed 로 만든 소리 (끝낼 때 멈추려고, 지워진 것도 섞여 있다)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	for i in POOL_2D:
		var p := AudioStreamPlayer2D.new()
		p.bus = "SFX"
		p.max_distance = 720.0
		p.attenuation = 1.4
		add_child(p)
		_pool2d.append(p)
	for i in POOL_UI:
		var p := AudioStreamPlayer.new()
		p.bus = "UI"
		add_child(p)
		_pool_ui.append(p)
	_tinnitus = AudioStreamPlayer.new()
	_tinnitus.bus = "UI"
	add_child(_tinnitus)
	_load_all()
	Settings.apply()
	# 창을 닫을 때도 소리를 먼저 멈추고 끝낸다
	get_tree().set_auto_accept_quit(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


## 다른 길로 끝날 때도 (명령줄 --quit-after 등) 소리를 모두 멈추고 오디오 스레드가 치울 틈을 준다.
## 이때 장면의 노드들은 이미 나무에서 빠졌지만 아직 지워지지 않았다.
func _exit_tree() -> void:
	stop_all()
	for p in _pool2d + _pool_ui + [_tinnitus] + _loops:
		if is_instance_valid(p):
			p.set("stream", null)
	# 재생이 다 치워지면 소리마다 붙잡는 곳이 여기 _cache 하나만 남는다 (길어야 0.3초 기다린다)
	var until := Time.get_ticks_msec() + 300
	while Time.get_ticks_msec() < until:
		if _cache.values().all(func(a: AudioStream) -> bool: return a.get_reference_count() <= 1):
			break
		OS.delay_msec(5)


func _setup_buses() -> void:
	if AudioServer.get_bus_index("SFX") < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "SFX")
		AudioServer.set_bus_send(i, "Master")
		_lowpass = AudioEffectLowPassFilter.new()
		_lowpass.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(i, _lowpass)
	else:
		_lowpass = AudioServer.get_bus_effect(AudioServer.get_bus_index("SFX"), 0) as AudioEffectLowPassFilter
	if AudioServer.get_bus_index("UI") < 0:
		AudioServer.add_bus()
		var j := AudioServer.bus_count - 1
		AudioServer.set_bus_name(j, "UI")
		AudioServer.set_bus_send(j, "Master")


func stream(sound_name: String) -> AudioStream:
	var file := sound_name
	if VARIANTS.has(sound_name):
		file = "%s_%d" % [sound_name, randi_range(1, int(VARIANTS[sound_name]))]
	if not _cache.has(file):
		_load_file(file)
	return _cache[file]


## 처음 울릴 때 디스크를 읽느라 끊기지 않게 효과음을 시작할 때 모두 읽어 둔다
func _load_all() -> void:
	for f in ResourceLoader.list_directory(DIR):
		if f.get_extension() == "wav":
			_load_file(f.get_basename())


func _load_file(file: String) -> void:
	var s: AudioStream = load(DIR + file + ".wav")
	if s is AudioStreamWAV and LOOPS.has(file):
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	_cache[file] = s


## 월드 위치에서 나는 소리 (좌우 패닝, 거리 감쇠)
func play_at(sound_name: String, pos: Vector2, volume_db := 0.0, pitch := 1.0) -> AudioStreamPlayer2D:
	var p := _pool2d[_next2d]
	_next2d = (_next2d + 1) % _pool2d.size()
	p.stop()
	p.stream = stream(sound_name)
	p.global_position = pos
	p.volume_db = volume_db
	p.pitch_scale = pitch
	if not _quitting:
		p.play()
	return p


## 위치 없는 소리 (메뉴 소리, 화면 전체가 울리는 큰 소리)
func play(sound_name: String, volume_db := 0.0, pitch := 1.0, bus := "UI") -> AudioStreamPlayer:
	var p := _pool_ui[_next_ui]
	_next_ui = (_next_ui + 1) % _pool_ui.size()
	p.stop()
	p.stream = stream(sound_name)
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.bus = bus
	if not _quitting:
		p.play()
	return p


## 반복 소리용 플레이어를 만들어 준다 (개울, 비). 호출한 쪽이 자식으로 붙인다.
func make_loop(sound_name: String, volume_db := 0.0) -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()
	p.stream = stream(sound_name)
	p.bus = "SFX"
	p.volume_db = volume_db
	p.max_distance = 520.0
	p.attenuation = 1.6
	p.autoplay = true
	_keep_loop(p)
	return p


## 계속 깔리는 바탕 소리 (비, 바람). 위치 없이 들리고 귀가 먹먹하면 같이 먹먹해진다.
func make_bed(sound_name: String, volume_db := 0.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream(sound_name)
	p.bus = "SFX"
	p.volume_db = volume_db
	p.autoplay = true
	_keep_loop(p)
	return p


func _keep_loop(p: Node) -> void:
	var alive := []
	for n in _loops:
		if is_instance_valid(n):
			alive.append(n)
	alive.append(p)
	_loops = alive


## 모든 소리를 멈춘다 (게임을 끝낼 때 재생 중인 소리가 남지 않게).
func stop_all() -> void:
	for p in _pool2d:
		p.stop()
	for p in _pool_ui:
		p.stop()
	_tinnitus.stop()
	for n in _loops:
		if is_instance_valid(n):
			n.call("stop")


## 소리를 멈추고 잠깐 기다렸다가 끝낸다 (오디오 쪽이 정리할 틈을 준다).
func quit_game(code := 0) -> void:
	if _quitting:
		return
	_quitting = true
	stop_all()
	await get_tree().create_timer(0.2, true, false, true).timeout
	get_tree().quit(code)


## 귀 먹먹함 0..1. 높은 소리가 깎이고 전체가 줄어든다.
func set_deaf(amount: float) -> void:
	_deaf = clampf(amount, 0.0, 1.0)
	if _lowpass:
		_lowpass.cutoff_hz = lerpf(20000.0, 380.0, pow(_deaf, 0.6))
	var idx := AudioServer.get_bus_index("SFX")
	if idx >= 0:
		var base := linear_to_db(maxf(Settings.sfx_volume, 0.001))
		AudioServer.set_bus_volume_db(idx, base - 7.0 * _deaf)


## 큰 소리 직후 귀울림
func ring_ears(strength: float) -> void:
	if _quitting:
		return
	_tinnitus.stream = stream("tinnitus")
	_tinnitus.volume_db = linear_to_db(clampf(strength, 0.05, 1.0)) - 4.0
	_tinnitus.play()
