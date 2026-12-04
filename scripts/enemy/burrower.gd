class_name Burrower
extends Enemy
## 땅귀. 땅속을 다니며 발소리를 쫓는다. 땅속에 있는 동안은 벨 수 없고, 흙 둔덕과 부스럭 소리로만 드러난다.
## 곁에 오면 땅이 우르릉 울리고 (0.4초) 발톱을 치켜올리며 솟구친다. 그 뒤 잠깐 땅 위에 머물다 다시 파고든다.
## 땅 위에 있는 동안이 벨 기회다.

@export var surface_time := 4.5    ## 솟구친 뒤 땅 위에 머무는 시간
@export var sink_time := 0.5

var _under := true
var _surface_left := 0.0
var _sinking := 0.0


func _ready() -> void:
	super._ready()
	_go_under()


func animation_table() -> Dictionary:
	var t := super.animation_table()
	t["mound"] = {"row": 8, "frames": 6, "fps": 8.0, "loop": true}
	t["sink"] = {"row": 9, "frames": 4, "fps": 8.0, "loop": false}
	t["rise"] = {"row": 10, "frames": 4, "fps": 10.0, "loop": false}
	return t


## 땅속으로: 벨 수 없고, 걸음마다 흙이 부스럭거린다
func _go_under() -> void:
	_under = true
	_sinking = 0.0
	step_sound = "dirt_crumble"
	step_radius = 2.4
	step_db = -9.0


## 땅 위로: 벨 수 있고, 걸음은 가볍다
func _go_up() -> void:
	_under = false
	_surface_left = surface_time
	step_sound = "enemy_step_light"
	step_radius = 3.0
	step_db = -6.0


func ambient_tick(delta: float) -> void:
	if _sinking > 0.0:
		_sinking -= delta
		if _sinking <= 0.0:
			_go_under()
		return
	if _under:
		return
	if state == State.CALM or state == State.SUSPICIOUS or state == State.CHASE:
		_surface_left -= delta
		if _surface_left <= 0.0:
			_start_sink()


## 다시 파고든다
func _start_sink() -> void:
	_sinking = sink_time
	velocity.x = 0.0
	anim.play("sink", true)
	make_sound("dirt_crumble", 4.0, 0.8, 0.0, -4.0)
	Fx.dust(global_position, 8)


func is_hittable() -> bool:
	return super.is_hittable() and not _under


func _calm(delta: float) -> void:
	if _sinking > 0.0:
		_halt(delta)
		return
	super._calm(delta)


func _suspicious(delta: float) -> void:
	if _sinking > 0.0:
		_halt(delta)
		return
	super._suspicious(delta)


func _chase(delta: float) -> void:
	if _sinking > 0.0:
		_halt(delta)
		return
	super._chase(delta)


## 땅속에서는 우르릉 울리며 솟을 준비를 한다 (규칙대로 0.4초 전 신호)
func _start_windup() -> void:
	if not _under:
		super._start_windup()
		return
	_set_state(State.WINDUP)
	velocity.x = 0.0
	anim.play("rise", true)
	make_sound("dirt_rumble", 7.0, 1.0, 0.0, -1.0)


## 땅속에서 치면 발톱을 치켜올리며 솟구친다
func on_strike_start() -> void:
	if not _under:
		super.on_strike_start()
		return
	_go_up()
	make_sound("dirt_burst", 8.0, 1.0, 0.0, 0.0)
	Fx.dust(global_position, 14)
	Fx.shake(2.5)


## 솟구치는 발톱은 높이 닿는다
func strike_rect() -> Rect2:
	var x0 := global_position.x - 4.0 if facing > 0 else global_position.x - attack_reach + 4.0
	return Rect2(x0, global_position.y - 36.0, attack_reach, 36.0)


func hurt_rect() -> Rect2:
	if _under:
		return Rect2(global_position.x - 8.0, global_position.y - 6.0, 16.0, 6.0)
	return super.hurt_rect()


func center() -> Vector2:
	if _under:
		return global_position + Vector2(0.0, -3.0)
	return super.center()


func _pick_animation() -> void:
	if _sinking > 0.0:
		sprite.flip_h = facing < 0
		return
	if _under and state != State.WINDUP:
		sprite.flip_h = facing < 0
		anim.play("mound")
		return
	super._pick_animation()


func reset_to_home() -> void:
	super.reset_to_home()
	_go_under()
