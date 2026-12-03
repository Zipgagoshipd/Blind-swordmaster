class_name Checkpoint
extends Node2D
## 장승. 닿으면 방울이 울리고 여기서 다시 시작한다. 체력도 다 찬다.
## 한 번 깨운 장승은 가끔 작게 울려서 돌아올 길을 알려 준다.

const TEX := preload("res://assets/sprites/jangseung.png")

var index := 0           ## 스테이지 안에서 몇 번째 장승인지 (저장용)
var active := false

var _sprite: Sprite2D
var _pulse := 0.0


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = TEX
	_sprite.hframes = 2
	_sprite.offset = Vector2(0, -16)
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	if Stage.current == null:
		return
	if active:
		_pulse -= delta
		if _pulse <= 0.0:
			_pulse = 5.5
			if SoundVision.current:
				SoundVision.current.emit(global_position + Vector2(0, -20), SoundVision.Ch.ENV, 4.0, 0.5)
		return
	for p in Stage.current.players:
		if p.downed:
			continue
		var d := p.global_position - global_position
		if absf(d.x) < 14.0 and absf(d.y) < 28.0:
			activate(true)
			return


## 장승을 깨운다. loud 가 false 면 (이어하기로 불러올 때) 조용히.
func activate(loud: bool) -> void:
	active = true
	_sprite.frame = 1
	_pulse = 5.5
	if loud:
		Sfx.play_at("checkpoint_bell", global_position + Vector2(0, -20), -2.0)
		if SoundVision.current:
			SoundVision.current.emit(global_position + Vector2(0, -20), SoundVision.Ch.ENV, 10.0, 1.0)
	if Stage.current:
		Stage.current.set_checkpoint(self, loud)
