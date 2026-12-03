class_name LevelMap
extends RefCounted
## 글자로 그린 맵 파일을 읽는다.
##   ;  로 시작하는 줄은 주석
##   #  땅과 벽       =  밟고 서는 발판(아래에서 뚫고 올라감)
##   ^  숨은 가시     .  또는 공백은 빈 칸
##   그 밖의 글자는 물체(적, 장승, 바위 글씨 등). 물체는 서 있을 칸에 적는다.

const TILE := 16

var width := 0
var height := 0
var solid := PackedByteArray()
var oneway := PackedByteArray()
var spikes: Array[Vector2i] = []
var entities: Array[Dictionary] = []  # {"code": "b", "cell": Vector2i}


static func load_file(path: String) -> LevelMap:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("맵 파일을 열 수 없음: %s" % path)
		return null
	var rows: PackedStringArray = []
	for line in f.get_as_text().split("\n"):
		var row := line.trim_suffix("\r")
		if row.begins_with(";"):
			continue
		rows.append(row)
	while not rows.is_empty() and rows[rows.size() - 1].strip_edges() == "":
		rows.remove_at(rows.size() - 1)
	return from_rows(rows)


## 코드 안에 적어 둔 작은 맵 (처음 화면 같은 곳)
static func from_rows(rows: PackedStringArray) -> LevelMap:
	var m := LevelMap.new()
	m._parse(rows)
	return m


func _parse(rows: PackedStringArray) -> void:
	height = rows.size()
	for r in rows:
		width = maxi(width, r.length())
	solid.resize(width * height)
	oneway.resize(width * height)
	for y in height:
		var r := rows[y]
		for x in width:
			var ch := r[x] if x < r.length() else "."
			match ch:
				"#":
					solid[y * width + x] = 1
				"=":
					oneway[y * width + x] = 1
				"^":
					spikes.append(Vector2i(x, y))
				".", " ":
					pass  # 빈 칸
				_:
					entities.append({"code": ch, "cell": Vector2i(x, y)})


## 바깥은 막힌 것으로 본다 (소리도 바깥으로 새지 않는다).
func is_solid(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= width or y >= height:
		return true
	return solid[y * width + x] == 1


func is_oneway(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= width or y >= height:
		return false
	return oneway[y * width + x] == 1


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


func cell_of(world: Vector2) -> Vector2i:
	return Vector2i(floori(world.x / TILE), floori(world.y / TILE))


func cell_center(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * TILE, (c.y + 0.5) * TILE)


## 칸 바닥 한가운데 (서 있는 물체의 발 위치)
func cell_feet(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * TILE, (c.y + 1) * TILE)


func pixel_size() -> Vector2:
	return Vector2(width * TILE, height * TILE)


func entities_with(code: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for e in entities:
		if e["code"] == code:
			result.append(e)
	return result
