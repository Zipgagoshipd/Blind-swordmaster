class_name SpikeTrap
extends Node2D
## 바닥 가시. 소리를 내지 않아서 지팡이나 방울(또는 아주 큰 소리)로만 드러난다.

const TEX := preload("res://assets/sprites/spikes.png")

var cell := Vector2i.ZERO


func _ready() -> void:
	if SoundVision.current:
		SoundVision.current.add_listener(self)


func _exit_tree() -> void:
	if SoundVision.current:
		SoundVision.current.remove_listener(self)


func listen_cells() -> Array[Vector2i]:
	return [cell]


func on_wave(wave: SoundWave, _strength: float) -> void:
	if wave.reveals_hidden:
		_reveal(SoundVision.channel_color(wave.channel).lightened(0.3), 1.6)


func on_flash(_strength: float) -> void:
	_reveal(SoundVision.COL_FLASH, 1.1)


func _reveal(color: Color, life: float) -> void:
	if SoundVision.current:
		SoundVision.current.ghosts.stamp(TEX, global_position, color, life)
