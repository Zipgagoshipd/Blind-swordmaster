class_name DrumYokai
extends Enemy
## 북 요괴. 주기적으로 북을 쳐서 모든 것을 하얗게 드러내지만, 그 뒤 잠깐 귀가 먹먹해진다.
## 북을 치기 0.4초 전에 숨을 크게 들이켠다. 칠 때 가까이 있으면 충격파에 맞는다 (막기·패링 가능).
## 북과 북 사이의 틈을 노려 베어야 한다.

@export var beat_interval := 4.2       ## 평소 북 간격
@export var beat_interval_alert := 2.8 ## 눈치챈 뒤 북 간격
@export var shock_radius := 40.0
@export var deaf_seconds := 2.2

var _beat := 2.5


func ambient_tick(delta: float) -> void:
	if state != State.CALM and state != State.SUSPICIOUS and state != State.CHASE:
		return
	_beat -= delta
	if _beat <= 0.0:
		_start_windup()


## 충격파는 앞뒤를 가리지 않는다.
func strike_rect() -> Rect2:
	return Rect2(global_position.x - shock_radius, global_position.y - 30.0, shock_radius * 2.0, 30.0)


## 둥: 가까우면 화면 전체가 드러나고 귀가 먹먹해진다. 멀면 큰 주홍 파동만.
func on_strike_start() -> void:
	_beat = beat_interval_alert if is_aware() else beat_interval
	var near := _nearest_player_distance()
	var vision := SoundVision.current
	if vision:
		if near < 360.0:
			var k := clampf(1.15 - near / 400.0, 0.45, 1.0)
			vision.big_sound(k, deaf_seconds * k)
		vision.emit(center(), SoundVision.Ch.ENEMY, 14.0, 1.0, 0.0, self)
	Sfx.play_at("drum", center(), 2.0, randf_range(0.95, 1.03))
	reveal(1.0, 1.6)
	Fx.shake(4.0 if near < 200.0 else 1.5)


func _nearest_player_distance() -> float:
	var best := INF
	for p in _players():
		best = minf(best, p.global_position.distance_to(global_position))
	return best
