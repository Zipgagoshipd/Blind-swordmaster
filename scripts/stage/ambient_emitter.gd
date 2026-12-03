class_name AmbientEmitter
extends Node2D
## 환경 소리: 일정한 간격으로 호박색 음파를 내며 주변을 조금씩 비춘다. 길잡이 역할.
##   chime 풍경, drip 물방울, stream 개울(계속 흐르는 소리), thunder 천둥(아주 큰 소리)

const KINDS := {
	"chime": {"sound": "chime", "radius": 7.5, "interval": 4.2, "jitter": 1.2, "power": 0.85, "volume": -5.0},
	"drip": {"sound": "drip", "radius": 4.5, "interval": 2.6, "jitter": 0.9, "power": 0.65, "volume": -7.0},
	"stream": {"sound": "", "radius": 5.5, "interval": 1.0, "jitter": 0.35, "power": 0.5, "volume": -3.0, "loop": "stream_loop"},
	"thunder": {"sound": "thunder", "radius": 0.0, "interval": 19.0, "jitter": 5.0, "power": 0.9, "volume": -1.0},
}

@export_enum("chime", "drip", "stream", "thunder") var kind := "chime"

var _info: Dictionary
var _timer := 0.0


func _ready() -> void:
	_info = KINDS[kind]
	_timer = randf_range(0.3, float(_info["interval"]))
	if kind == "thunder":
		_timer = randf_range(7.0, 12.0)
	if _info.has("loop"):
		add_child(Sfx.make_loop(_info["loop"], float(_info["volume"])))


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = float(_info["interval"]) + randf_range(-1.0, 1.0) * float(_info["jitter"])
	_sound()


func _sound() -> void:
	var vision := SoundVision.current
	if kind == "thunder":
		# 화면 전체가 하얗게 드러났다가 잠깐 귀가 먹먹해진다
		if vision:
			vision.big_sound(float(_info["power"]), 1.8)
		Sfx.play("thunder", float(_info["volume"]), randf_range(0.9, 1.05))
		return
	if vision:
		vision.emit(global_position, SoundVision.Ch.ENV, float(_info["radius"]), float(_info["power"]))
	var sound: String = _info["sound"]
	if sound != "":
		Sfx.play_at(sound, global_position, float(_info["volume"]), randf_range(0.94, 1.06))
