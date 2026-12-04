class_name Spider
extends Enemy
## 왕거미. 천장에 줄을 걸고 매달려 있다가 아래로 지나가면 떨어져 덮친다.
## 매달린 동안은 가끔 딸깍거린다. 드러날 때 천장까지 이어진 줄도 같이 보인다.
## 땅에 내려오면 빠르게 쫓아와 문다. 물기 전에 쉭쉭거린다.

const SILK_TOP := 32.0     ## 매달린 그림에서 줄이 붙는 높이 (발밑에서 위로)

@export var drop_below := 22.0    ## 바로 밑으로 이만큼 가까이 지나가면 떨어진다
@export var drop_alert := 90.0    ## 눈치챈 뒤 상대가 이 안에 있으면 떨어진다

var _hanging := false
var _dropping := false
var _anchor := Vector2.ZERO        ## 줄이 걸린 천장 자리
var _fall_gravity := 900.0
var _click := 2.0


func _ready() -> void:
	super._ready()
	_fall_gravity = gravity
	_find_ceiling()


## 처음 자리 위로 천장(이나 발판 밑)을 찾는다. 있으면 거기에 줄을 걸고 매달린다.
func _find_ceiling() -> void:
	var map := _map()
	if map == null:
		return
	var c := map.cell_of(global_position + Vector2(0.0, -SILK_TOP - 2.0))
	for k in 12:
		if map.is_solid(c.x, c.y - k) or map.is_oneway(c.x, c.y - k):
			_anchor = Vector2(global_position.x, (c.y - k + 1) * LevelMap.TILE)
			_hang()
			return


func _hang() -> void:
	_hanging = true
	_dropping = false
	gravity = 0.0
	velocity = Vector2.ZERO


func animation_table() -> Dictionary:
	var t := super.animation_table()
	t["hang"] = {"row": 8, "frames": 4, "fps": 5.0, "loop": true}
	return t


func ambient_tick(delta: float) -> void:
	if _hanging:
		_hang_tick(delta)
		return
	if _dropping and is_on_floor():
		_land()


## 매달린 동안: 딸깍거리고, 밑으로 누가 지나가면 떨어진다.
func _hang_tick(delta: float) -> void:
	velocity = Vector2.ZERO
	_click -= delta
	if _click <= 0.0:
		_click = randf_range(3.0, 5.0)
		make_sound("spider_click", 2.4, 0.5, 0.0, -11.0)
	for p in _players():
		var d := p.global_position - global_position
		if d.y < -4.0:
			continue
		if absf(d.x) < drop_below or (state == State.CHASE and absf(d.x) < drop_alert):
			target = p.global_position
			target_player = p
			_drop()
			return


## 줄을 끊고 떨어진다
func _drop() -> void:
	_hanging = false
	_dropping = true
	gravity = _fall_gravity
	velocity.y = maxf(velocity.y, 40.0)
	make_sound("silk_zip", 4.0, 0.8, 0.0, -4.0)
	_silk_ghost(SoundVision.COL_ENEMY, 0.8)


## 내려앉았다: 곧바로 쫓는다
func _land() -> void:
	_dropping = false
	Fx.dust(global_position, 6)
	make_sound("land", 3.0, 0.7, 0.0, -6.0)
	if is_instance_valid(target_player):
		facing = 1 if target_player.global_position.x > global_position.x else -1
	if state == State.CALM or state == State.SUSPICIOUS:
		_set_state(State.CHASE)


## 매달린 동안은 움직이지 않는다
func _calm(delta: float) -> void:
	if _hanging or _dropping:
		return
	super._calm(delta)


func _suspicious(delta: float) -> void:
	if _hanging or _dropping:
		return
	super._suspicious(delta)


func _chase(delta: float) -> void:
	if _hanging or _dropping:
		return
	super._chase(delta)


## 매달린 채 맞으면 떨어진다
func receive_hit(attacker: Player, dmg: int, kind: String) -> bool:
	var hit := super.receive_hit(attacker, dmg, kind)
	if hit and _hanging and state != State.DEAD:
		_drop()
	return hit


## 문다: 낮고 짧게
func strike_rect() -> Rect2:
	var x0 := global_position.x if facing > 0 else global_position.x - attack_reach
	return Rect2(x0, global_position.y - 18.0, attack_reach, 18.0)


## 드러날 때 줄도 같이 보인다
func reveal(strength: float, life := 1.1, col := SoundVision.COL_ENEMY) -> void:
	super.reveal(strength, life, col)
	if _hanging:
		var c := col
		c.a = strength
		_silk_ghost(c, life)


func _silk_ghost(col: Color, life: float) -> void:
	if SoundVision.current == null:
		return
	var g := SilkGhost.new()
	SoundVision.current.ghosts.add_child(g)
	g.setup(_anchor, global_position + Vector2(0.0, -SILK_TOP), col, life)


func _pick_animation() -> void:
	if _hanging:
		sprite.flip_h = facing < 0
		anim.play("hang")
		return
	super._pick_animation()


func die(killer: Player, quiet: bool) -> void:
	_hanging = false
	gravity = _fall_gravity
	super.die(killer, quiet)


func reset_to_home() -> void:
	super.reset_to_home()
	gravity = _fall_gravity
	_hanging = false
	_dropping = false
	if _anchor != Vector2.ZERO:
		_hang()
