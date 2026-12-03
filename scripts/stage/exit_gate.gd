class_name ExitGate
extends Node2D
## 출구: 솟대. 바람 소리와 호박색 음파로 갈 곳을 알린다. 서 있는 사람이 닿으면 다음 마당으로.

const TEX := preload("res://assets/sprites/sotdae.png")
const PULSE := 3.0

var _pulse := 1.0
var _used := false


func _ready() -> void:
	var s := Sprite2D.new()
	s.texture = TEX
	s.offset = Vector2(0, -24)
	add_child(s)
	var wind := Sfx.make_loop("wind_loop", -4.0)
	wind.position = Vector2(0, -24)
	add_child(wind)


func _physics_process(delta: float) -> void:
	if Stage.current == null or _used:
		return
	_pulse -= delta
	if _pulse <= 0.0:
		_pulse = PULSE
		if SoundVision.current:
			SoundVision.current.emit(global_position + Vector2(0, -30), SoundVision.Ch.ENV, 6.0, 0.7)
	for p in Stage.current.players:
		if p.downed:
			continue
		var d := p.global_position - global_position
		if absf(d.x) < 12.0 and absf(d.y) < 30.0:
			_used = true
			Stage.current.clear_stage()
			return
