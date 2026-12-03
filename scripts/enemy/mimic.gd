class_name Mimic
extends Enemy
## 소리흉내 요괴. 주인공의 발소리와 지팡이(2P 가 있으면 방울) 소리를 흉내 내 가짜 파동을 만든다.
## 가짜는 색이 미묘하게 다르고 박자가 어긋난다. 무녀의 정화가 닿으면 옥색으로 드러난다.
## 제 발소리는 내지 않는다. 덮칠 때만 쉭 하는 소리를 낸다.

## 흉내 발소리 박자 (사람 걸음보다 들쭉날쭉하다)
const RHYTHM: Array[float] = [0.34, 0.26, 0.44, 0.3, 0.39, 0.24]

var _next := 2.0
var _steps_left := 0
var _step_timer := 0.0
var _rhythm_i := 0
var _fake_ch := SoundVision.Ch.FAKE1


func ambient_tick(delta: float) -> void:
	if state == State.WINDUP or state == State.STRIKE or state == State.STAGGER or state == State.HURT:
		return
	if _steps_left > 0:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_fake_step()
		return
	_next -= delta
	if _next <= 0.0:
		_begin_mimicry()


func _begin_mimicry() -> void:
	_next = randf_range(1.6, 2.6) if is_aware() else randf_range(2.6, 4.6)
	var coop := Stage.current != null and Stage.current.players.size() > 1
	_fake_ch = SoundVision.Ch.FAKE2 if coop and randf() < 0.5 else SoundVision.Ch.FAKE1
	if randf() < 0.3:
		_fake_call()
	else:
		_steps_left = randi_range(3, 5)
		_step_timer = 0.0


## 가짜 발소리 한 걸음
func _fake_step() -> void:
	_steps_left -= 1
	_step_timer = RHYTHM[_rhythm_i % RHYTHM.size()]
	_rhythm_i += 1
	_fake_sound(global_position + Vector2(0.0, -6.0), 3.0, 0.6, "step", -9.0, 0.9)


## 가짜 지팡이(또는 방울) 소리
func _fake_call() -> void:
	if _fake_ch == SoundVision.Ch.FAKE2:
		_fake_sound(center(), 13.0, 0.85, "bell_2p", -5.0, 0.93)
	else:
		_fake_sound(center(), 11.0, 0.85, "staff_tap", -4.0, 0.9)


func _fake_sound(at: Vector2, radius: float, power: float, sound: String, db: float, pitch: float) -> void:
	var vision := SoundVision.current
	if vision:
		var w := vision.emit(at, _fake_ch, radius, power, 0.0, self)
		if w:
			w.fake = true
		# 정화된 곳에서 흉내 내면 정체가 옥색으로 드러난다
		if vision.is_purified(at):
			reveal(1.0, 1.4, SoundVision.COL_PURIFY)
	Sfx.play_at(sound, at, db, pitch)
