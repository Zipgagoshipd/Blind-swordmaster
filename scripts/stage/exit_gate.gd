class_name ExitGate
extends Node2D
## 출구: 솟대. 요괴가 하나라도 남아 있으면 닫혀 있다 (닿으면 둔하게 막힌다).
## 마지막 요괴가 쓰러지면 크게 울려 자리를 알리고, 그 뒤로는 바람 소리와 호박색 음파로 갈 곳을 알린다.
## 열린 뒤 서 있는 사람이 닿으면 다음 마당으로.

const TEX := preload("res://assets/sprites/sotdae.png")
const PULSE := 3.0

var _pulse := 1.0
var _used := false
var _open := false
var _knock := 0.0


func _ready() -> void:
	var s := Sprite2D.new()
	s.texture = TEX
	s.offset = Vector2(0, -24)
	add_child(s)
	var wind := Sfx.make_loop("wind_loop", -4.0)
	wind.position = Vector2(0, -24)
	add_child(wind)


func is_open() -> bool:
	return _open


func _physics_process(delta: float) -> void:
	if Stage.current == null or _used:
		return
	_knock = maxf(0.0, _knock - delta)
	if not _open and Stage.current.remaining_enemies() == 0:
		_on_opened()
	if _open:
		_pulse -= delta
		if _pulse <= 0.0:
			_pulse = PULSE
			_emit(6.0, 0.7)
	for p in Stage.current.players:
		if p.downed:
			continue
		var d := p.global_position - global_position
		if absf(d.x) < 12.0 and absf(d.y) < 30.0:
			if _open:
				_used = true
				Stage.current.clear_stage()
			elif _knock <= 0.0:
				_knock_locked()
			return


## 마지막 요괴가 쓰러졌다: 솟대가 크게 울려 어디로 갈지 알린다
func _on_opened() -> void:
	_open = true
	_pulse = PULSE
	_emit(16.0, 1.0)
	Sfx.play_at("checkpoint_bell", global_position + Vector2(0, -30), -2.0, 0.9)


## 닫힌 솟대에 닿았다: 둔하게 막히는 소리와 작은 음파
func _knock_locked() -> void:
	_knock = 1.0
	_emit(3.0, 0.5)
	Sfx.play_at("clang_block", global_position + Vector2(0, -20), -10.0, 0.6)


func _emit(radius: float, power: float) -> void:
	if SoundVision.current:
		SoundVision.current.emit(global_position + Vector2(0, -30), SoundVision.Ch.ENV, radius, power)
