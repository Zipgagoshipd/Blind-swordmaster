class_name LevelBuilder
extends RefCounted
## LevelMap 으로 타일을 칠하고 충돌 상자를 만든다.
## 충돌은 타일마다 두지 않고 큰 사각형으로 합쳐서 이음새에 걸리지 않게 한다.

const TILE := LevelMap.TILE
const UP := 1
const RIGHT := 2
const DOWN := 4
const LEFT := 8


static func make_tileset(theme: String) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	var src := TileSetAtlasSource.new()
	src.texture = load("res://assets/tiles/tiles_%s.png" % theme)
	src.texture_region_size = Vector2i(TILE, TILE)
	for row in 3:
		for col in 16:
			src.create_tile(Vector2i(col, row))
	for col in 4:
		src.create_tile(Vector2i(col, 3))
	ts.add_source(src, 0)
	return ts


## 땅 타일: 공기와 닿은 면을 비트로 골라 먹선이 바깥에만 생기게 한다.
static func paint_terrain(layer: TileMapLayer, map: LevelMap) -> void:
	layer.clear()
	for y in map.height:
		for x in map.width:
			if not map.is_solid(x, y):
				continue
			var mask := 0
			if not _blocks(map, x, y - 1):
				mask |= UP
			if not _blocks(map, x + 1, y):
				mask |= RIGHT
			if not _blocks(map, x, y + 1):
				mask |= DOWN
			if not _blocks(map, x - 1, y):
				mask |= LEFT
			var variant := (x * 73 + y * 151) % 3
			layer.set_cell(Vector2i(x, y), 0, Vector2i(mask, variant))


## 맵 가장자리 바깥은 이어진 땅으로 보고 선을 긋지 않는다.
static func _blocks(map: LevelMap, x: int, y: int) -> bool:
	if x < 0 or x >= map.width or y >= map.height:
		return true
	if y < 0:
		return map.is_solid(x, 0)
	return map.is_solid(x, y)


static func paint_platforms(layer: TileMapLayer, map: LevelMap) -> void:
	layer.clear()
	for y in map.height:
		for x in map.width:
			if not map.is_oneway(x, y):
				continue
			var left := map.is_oneway(x - 1, y)
			var right := map.is_oneway(x + 1, y)
			var kind := 2
			if not left and not right:
				kind = 0
			elif not left:
				kind = 1
			elif not right:
				kind = 3
			layer.set_cell(Vector2i(x, y), 0, Vector2i(kind, 3))


## 단단한 칸을 큰 사각형으로 묶어 충돌 모양을 만든다. 맵 좌우와 위에는 벽을 둔다.
static func build_collision(body: StaticBody2D, map: LevelMap) -> void:
	for child in body.get_children():
		child.queue_free()
	var used := PackedByteArray()
	used.resize(map.width * map.height)
	for y in map.height:
		var x := 0
		while x < map.width:
			var i := y * map.width + x
			if map.solid[i] != 1 or used[i] == 1:
				x += 1
				continue
			var x2 := x
			while x2 + 1 < map.width and map.solid[i + (x2 + 1 - x)] == 1 and used[i + (x2 + 1 - x)] == 0:
				x2 += 1
			var y2 := y
			while y2 + 1 < map.height and _row_free(map, used, x, x2, y2 + 1):
				y2 += 1
			for yy in range(y, y2 + 1):
				for xx in range(x, x2 + 1):
					used[yy * map.width + xx] = 1
			_add_rect(body, Rect2(x * TILE, y * TILE, (x2 - x + 1) * TILE, (y2 - y + 1) * TILE))
			x = x2 + 1
	var size := map.pixel_size()
	_add_rect(body, Rect2(-TILE, -TILE * 4, TILE, size.y + TILE * 8))
	_add_rect(body, Rect2(size.x, -TILE * 4, TILE, size.y + TILE * 8))
	_add_rect(body, Rect2(0, -TILE * 2, size.x, TILE))


static func _row_free(map: LevelMap, used: PackedByteArray, x0: int, x1: int, y: int) -> bool:
	for x in range(x0, x1 + 1):
		var i := y * map.width + x
		if map.solid[i] != 1 or used[i] == 1:
			return false
	return true


## 발판은 위쪽 몇 픽셀만 밟힌다. 아래에서는 뚫고 올라간다.
static func build_platforms(body: StaticBody2D, map: LevelMap) -> void:
	for child in body.get_children():
		child.queue_free()
	for y in map.height:
		var x := 0
		while x < map.width:
			if not map.is_oneway(x, y):
				x += 1
				continue
			var x2 := x
			while map.is_oneway(x2 + 1, y):
				x2 += 1
			var shape := _add_rect(body, Rect2(x * TILE, y * TILE, (x2 - x + 1) * TILE, 5))
			shape.one_way_collision = true
			shape.one_way_collision_margin = 6.0
			x = x2 + 1


static func _add_rect(body: StaticBody2D, r: Rect2) -> CollisionShape2D:
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	shape.shape = rect
	shape.position = r.position + r.size * 0.5
	body.add_child(shape)
	return shape


## 배경 소품 간격 (칸). 대숲은 빽빽하게, 마을과 절은 듬성듬성.
const PROP_GAP := {
	"bamboo": Vector2i(3, 6),
	"village": Vector2i(7, 12),
	"temple": Vector2i(7, 12),
	"tower": Vector2i(6, 10),
}
const PROP_FRAMES := 4
const PROP_SIZE := Vector2i(64, 96)


## 땅 위에 배경 소품(대나무, 초가, 석등...)을 세운다. 지형보다 뒤에 그려져서 소리가 닿을 때만 보인다.
## 같은 맵이면 늘 같은 자리에 선다.
static func place_props(root: Node2D, map: LevelMap, theme: String) -> void:
	for child in root.get_children():
		child.queue_free()
	var path := "res://assets/sprites/backdrop_%s.png" % theme
	if not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path)
	var heights := _prop_heights(tex)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d:%d" % [theme, map.width, map.height])
	var gap: Vector2i = PROP_GAP.get(theme, Vector2i(6, 10))
	# 물체(장승, 비석, 출구, 적) 바로 뒤에는 세우지 않는다
	var busy := {}
	for e in map.entities:
		var c: Vector2i = e["cell"]
		for dx in range(-1, 2):
			busy[Vector2i(c.x + dx, c.y)] = true
	for y in range(1, map.height - 1):
		var x := rng.randi_range(0, gap.x)
		while x < map.width:
			if _is_floor(map, x, y) and not busy.has(Vector2i(x, y)):
				var frame := rng.randi_range(0, PROP_FRAMES - 1)
				# 위가 낮으면 더 작은 소품으로 바꿔 본다
				var room := _headroom(map, x, y)
				if heights[frame] > room * LevelMap.TILE:
					frame = _shortest_fitting(heights, room * LevelMap.TILE)
				if frame >= 0:
					var s := Sprite2D.new()
					s.texture = tex
					s.hframes = PROP_FRAMES
					s.frame = frame
					s.centered = false
					s.offset = Vector2(-PROP_SIZE.x * 0.5, -PROP_SIZE.y)
					s.position = map.cell_feet(Vector2i(x, y))
					s.flip_h = rng.randf() < 0.5
					root.add_child(s)
				x += rng.randi_range(gap.x, gap.y)
			else:
				x += 1


## 소품마다 실제로 그려진 높이 (픽셀)
static func _prop_heights(tex: Texture2D) -> Array[int]:
	var img := tex.get_image()
	var out: Array[int] = []
	for k in PROP_FRAMES:
		var region := img.get_region(Rect2i(k * PROP_SIZE.x, 0, PROP_SIZE.x, PROP_SIZE.y))
		var used := region.get_used_rect()
		out.append(PROP_SIZE.y - used.position.y)
	return out


static func _shortest_fitting(heights: Array[int], limit: int) -> int:
	var best := -1
	for k in heights.size():
		if heights[k] <= limit and (best < 0 or heights[k] < heights[best]):
			best = k
	return best


## 서 있을 수 있는 칸: 비었고 바로 아래가 땅
static func _is_floor(map: LevelMap, x: int, y: int) -> bool:
	return not map.is_solid(x, y) and not map.is_oneway(x, y) and map.is_solid(x, y + 1) \
		and map.is_solid(x - 1, y + 1) and map.is_solid(x + 1, y + 1)


## 그 칸 위로 비어 있는 칸 수 (소품이 천장을 뚫지 않게)
static func _headroom(map: LevelMap, x: int, y: int) -> int:
	var n := 0
	var yy := y
	while yy >= 0 and not map.is_solid(x, yy) and not map.is_solid(x - 1, yy) and not map.is_solid(x + 1, yy):
		n += 1
		yy -= 1
	return n
