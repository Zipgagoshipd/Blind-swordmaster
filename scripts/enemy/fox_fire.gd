class_name FoxFire
extends Node2D
## 여우가 뱉는 도깨비불. 천천히 날아가며 타닥 소리와 작은 주홍 파동을 흘려서 어둠 속에서도 보인다.
## 맞으면 아프고, 막으면 꺼지고, 때맞춰 받아치면 되돌아가 요괴를 태운다.

const SPEED := 120.0
const RETURN_SPEED := 190.0
const LIFE := 3.2
const RETURN_DAMAGE := 2
const RADIUS := 4.0

var velocity := Vector2.ZERO
var shooter: Enemy                 ## 쏜 여우
var reflected_by: Player           ## 받아친 사람. 있으면 요괴를 맞힌다.
var _age := 0.0
var _crackle := 0.0
var _trail: Array[Vector2] = []
var _hit := {}


## from 에서 aim 쪽으로 날린다.
func launch(from: Vector2, aim: Vector2, by: Enemy) -> void:
	global_position = from
	velocity = (aim - from).normalized() * SPEED
	shooter = by


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > LIFE or Stage.current == null:
		_burst(false)
		return
	_trail.push_front(global_position)
	if _trail.size() > 6:
		_trail.pop_back()
	global_position += velocity * delta
	var map := Stage.current.map
	var c := map.cell_of(global_position)
	if not map.in_bounds(c) or map.is_solid(c.x, c.y):
		_burst(true)
		return
	_crackle -= delta
	if _crackle <= 0.0:
		_crackle = 0.16
		_emit_crackle()
	if reflected_by == null:
		_check_players()
	else:
		_check_enemies()
	queue_redraw()


## 타닥: 작은 파동. 적의 것이라 주홍, 받아친 뒤에는 받아친 사람 색
func _emit_crackle() -> void:
	if SoundVision.current == null:
		return
	if reflected_by == null:
		SoundVision.current.emit(global_position, SoundVision.Ch.ENEMY, 2.2, 0.7, 0.0, shooter)
	else:
		SoundVision.current.emit(global_position, reflected_by.channel(), 2.2, 0.7, 0.0, reflected_by)
	if randf() < 0.5:
		Sfx.play_at("fire_crackle", global_position, -14.0, randf_range(0.9, 1.15))


func _check_players() -> void:
	for p in Stage.current.players:
		if p.downed or _hit.has(p) or not p.hurt_rect().grow(RADIUS).has_point(global_position):
			continue
		_hit[p] = true
		match p.receive_attack(self, 1, global_position):
			Player.Defense.PARRIED:
				_reflect(p)
			Player.Defense.BLOCKED, Player.Defense.HIT:
				_burst(true)
		return


## 받아쳤다: 쏜 쪽으로 더 빠르게 되돌아간다
func _reflect(p: Player) -> void:
	reflected_by = p
	_age = 0.0
	var aim := global_position - velocity
	if is_instance_valid(shooter) and shooter.state != Enemy.State.DEAD:
		aim = shooter.center()
	velocity = (aim - global_position).normalized() * RETURN_SPEED
	Sfx.play_at("fox_fire", global_position, -4.0, 1.3)


func _check_enemies() -> void:
	for n in get_tree().get_nodes_in_group("enemies"):
		if _hit.has(n) or not n.has_method("receive_hit") or not n.call("is_hittable"):
			continue
		var r: Rect2 = n.call("hurt_rect")
		if r.grow(RADIUS).has_point(global_position):
			_hit[n] = true
			n.call("receive_hit", reflected_by, RETURN_DAMAGE, "fire")
			_burst(true)
			return


## 꺼진다. loud 면 퍽 소리와 불티
func _burst(loud: bool) -> void:
	if loud:
		var col := SoundVision.COL_ENEMY if reflected_by == null else reflected_by.color()
		Sfx.play_at("fire_pop", global_position, -6.0)
		Fx.sparks(global_position, col, 8, Vector2.ZERO, 70.0)
		Fx.flash(global_position, col, 5.0)
		if SoundVision.current:
			SoundVision.current.emit(global_position, SoundVision.Ch.ENV, 3.0, 0.8)
	queue_free()


func _draw() -> void:
	var col := SoundVision.COL_ENEMY if reflected_by == null else reflected_by.color()
	# 꼬리: 지나온 자리에 작아지는 불씨
	for i in _trail.size():
		var k := 1.0 - float(i + 1) / float(_trail.size() + 1)
		var at := (_trail[i] - global_position).round()
		draw_rect(Rect2(at - Vector2(1, 1) * k * 2.0, Vector2(2, 2) * k * 2.0), Color(col, 0.5 * k))
	# 흔들리는 불꽃 몸통과 하얀 심지
	var flick := sin(_age * 31.0) * 0.6
	draw_circle(Vector2.ZERO, RADIUS + 1.0 + flick, Color(col, 0.35))
	draw_circle(Vector2.ZERO, RADIUS - 1.0, Color(col, 0.9))
	draw_rect(Rect2(-1, -2 - roundf(flick), 2, 2), Color(1, 1, 1, 0.95))
	draw_rect(Rect2(-1, -1, 2, 2), Color(1, 1, 1, 0.9))
