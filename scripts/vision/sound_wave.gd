class_name SoundWave
extends RefCounted
## 음파 하나. 타일 격자 위를 가까운 칸부터 차례로 퍼진다.
## 벽은 소리를 막고 모퉁이는 돌아 들어간다.
## 거리는 정수 비용 다익스트라(곧게 10, 대각선 14)를 비용별 바구니로 돌려서 구하고,
## 매 프레임 '지금까지 소리가 닿았을 거리'까지만 꺼내 밝히므로 퍼지는 모습이 그대로 보인다.

const STRAIGHT := 10
const DIAGONAL := 14
const DIRS: Array[Vector3i] = [
	Vector3i(1, 0, STRAIGHT), Vector3i(-1, 0, STRAIGHT), Vector3i(0, 1, STRAIGHT), Vector3i(0, -1, STRAIGHT),
	Vector3i(1, 1, DIAGONAL), Vector3i(1, -1, DIAGONAL), Vector3i(-1, 1, DIAGONAL), Vector3i(-1, -1, DIAGONAL),
]

var origin: Vector2i
var origin_px := Vector2.ZERO ## 소리가 난 정확한 자리 (고리 그리기용)
var channel := 0
var radius := 6.0             ## 퍼지는 칸 수
var power := 1.0              ## 근원에서의 밝기
var hear := 0.0               ## 적이 듣는 크기 (0이면 못 듣는다)
var speed := 30.0             ## 초당 퍼지는 칸 수
var source: Object            ## 소리를 낸 것
var reveals_hidden := false   ## 가시처럼 소리 없는 것도 드러내나
var fake := false             ## 흉내 요괴가 만든 가짜
var age := 0.0
var finished := false
var touched := {}             ## 이미 반응한 대상 (음파 하나에 한 번씩)

var _map: LevelMap
var _half := 0
var _size := 0
var _dist := PackedInt32Array()
var _buckets: Array = []      ## 비용마다 [x0, y0, x1, y1, ...]
var _bucket := 0
var _max_cost := 0


func _init(map: LevelMap, at: Vector2i, ch: int, radius_cells: float, base_power: float) -> void:
	_map = map
	origin = at
	channel = ch
	radius = radius_cells
	power = base_power
	_max_cost = maxi(1, int(radius * STRAIGHT))
	_half = int(ceil(radius)) + 2
	_size = _half * 2 + 1
	_dist.resize(_size * _size)
	_dist.fill(-1)
	_buckets.resize(_max_cost + DIAGONAL + 1)
	for i in _buckets.size():
		_buckets[i] = []
	_push(at.x, at.y, 0)


## 이번 프레임에 소리가 닿는 칸들을 밝힌다.
func advance(delta: float, field: SoundVision) -> void:
	if finished:
		return
	age += delta
	var front := mini(int(age * speed * STRAIGHT), _max_cost)
	while _bucket <= front:
		var list: Array = _buckets[_bucket]
		var i := 0
		while i < list.size():
			var x: int = list[i]
			var y: int = list[i + 1]
			i += 2
			if _dist[_local(x, y)] == _bucket:
				_visit(x, y, _bucket, field)
		_buckets[_bucket] = []
		_bucket += 1
	if _bucket > _max_cost:
		finished = true


## 거리(비용)에 따른 밝기. 근원 1, 끝으로 갈수록 0.4배.
func strength_at(cost: int) -> float:
	return power * (1.0 - 0.6 * float(cost) / float(_max_cost))


## 이 칸에 소리가 이미 닿았으면 그 세기, 아니면 -1
func strength_if_reached(c: Vector2i) -> float:
	var lx := c.x - origin.x + _half
	var ly := c.y - origin.y + _half
	if lx < 0 or ly < 0 or lx >= _size or ly >= _size:
		return -1.0
	var d := _dist[ly * _size + lx]
	if d < 0 or d >= _bucket:
		return -1.0
	return strength_at(d)


## 소리가 지금 얼마나 멀리 퍼졌는지 (칸)
func front_cells() -> float:
	return minf(age * speed, radius)


func _visit(x: int, y: int, cost: int, field: SoundVision) -> void:
	field.light_cell(x, y, channel, strength_at(cost))
	# 벽은 밝아지기만 하고 소리를 넘기지 않는다
	if _map.is_solid(x, y):
		return
	for d in DIRS:
		var nx := x + d.x
		var ny := y + d.y
		if nx < 0 or ny < 0 or nx >= _map.width or ny >= _map.height:
			continue
		# 대각선은 양옆이 모두 트여 있어야 지나간다 (벽 틈으로 새지 않게)
		if d.x != 0 and d.y != 0 and (_map.is_solid(x + d.x, y) or _map.is_solid(x, y + d.y)):
			continue
		var cost2 := cost + d.z
		if cost2 <= _max_cost:
			_push(nx, ny, cost2)


func _push(x: int, y: int, cost: int) -> void:
	var lx := x - origin.x + _half
	var ly := y - origin.y + _half
	if lx < 0 or ly < 0 or lx >= _size or ly >= _size:
		return
	var li := ly * _size + lx
	var old := _dist[li]
	if old != -1 and old <= cost:
		return
	_dist[li] = cost
	var bucket: Array = _buckets[cost]
	bucket.append(x)
	bucket.append(y)


func _local(x: int, y: int) -> int:
	return (y - origin.y + _half) * _size + (x - origin.x + _half)
