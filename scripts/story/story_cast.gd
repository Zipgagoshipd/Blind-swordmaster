class_name StoryCast
extends RefCounted
## 이야기 장면에 나오는 인물들의 그림표: 그림 파일, 칸 크기, 칸 안의 발바닥 높이, 동작.
## 동작 하나는 시트의 한 줄 안에서 start 칸부터 frames 장이다 (SheetAnimator 표 형식).
## 사람 그림은 tools/gen_story_people.py 가 만들고 줄 순서도 거기 머리말과 같다.
## 요괴 둘과 눈먼 검객은 게임 속 회색조 그림을 그대로 쓴다 (요괴는 tint 로 천연색을 입힌다).


static func anim(row: int, start: int, frames := 1, fps := 6.0, loop := true) -> Dictionary:
	return {"row": row, "start": start, "frames": frames, "fps": fps, "loop": loop}


## kind 의 그림표: {"sheet", "frame"(칸 크기), "feet"(칸 위에서 발바닥까지), "anims", "tint"(있으면)}
static func info(kind: String) -> Dictionary:
	match kind:
		"captain":
			return _person("captain", {
				"stand": anim(0, 0, 2, 1.5), "walk": anim(1, 0, 6, 9.0),
				"attention": anim(2, 0), "bow": anim(2, 1),
				"ready": anim(3, 0), "slash": anim(3, 1, 3, 11.0, false),
				"hurt": anim(4, 0, 2, 7.0, false), "clutch": anim(4, 2),
			})
		"guard":
			return _person("guard", {
				"stand": anim(0, 0, 2, 1.5), "walk": anim(1, 0, 6, 9.0),
				"attention": anim(2, 0), "bow": anim(2, 1),
				"plead": anim(3, 0), "shout": anim(3, 1),
				"torch_walk": anim(4, 0, 6, 9.0), "torch": anim(4, 0),
				"fight": anim(5, 0),
				"dead_up": anim(6, 0), "dead_down": anim(6, 1), "dead_still": anim(6, 2),
			})
		"king":
			return _person("king", {"stand": anim(0, 0, 2, 1.5), "command": anim(1, 0)})
		"king_armor":
			return _person("king_armor", {
				"stand": anim(0, 0, 2, 1.5), "walk": anim(1, 0, 6, 8.0),
				"gesture": anim(2, 0), "draw": anim(3, 0), "dead": anim(4, 0),
			})
		"hero":
			return _person("hero", {
				"stand": anim(0, 0, 2, 1.5), "walk": anim(1, 0, 6, 9.0),
				"open": anim(2, 0), "look": anim(2, 1),
				"head_down": anim(3, 0), "drink": anim(3, 1), "bow": anim(3, 2), "blade": anim(3, 3),
				"draw": anim(4, 0),
			})
		"elder", "elder_ink":
			return _person(kind, {
				"stand": anim(0, 0, 2, 1.5), "talk": anim(1, 0, 2, 4.0),
				"talk2": anim(2, 0), "point": anim(2, 1), "laugh": anim(3, 0, 2, 6.0),
			})
		"daewang_true":
			return {
				"sheet": "res://assets/story/daewang_true.png", "frame": Vector2i(128, 120), "feet": 118,
				"anims": {"emerge": anim(0, 0), "stand": anim(0, 1), "laugh": anim(0, 1, 2, 5.0)},
			}
		"swordsman":
			return {
				"sheet": "res://assets/sprites/swordsman.png", "frame": Vector2i(64, 48), "feet": 48,
				"anims": {
					"stand": anim(0, 0, 6, 6.0), "walk": anim(1, 0, 8, 10.0),
					"attack": anim(4, 0, 6, 20.0, false), "tap": anim(9, 0, 4, 16.0, false),
				},
			}
		"dokkaebi":
			return _yokai("res://assets/sprites/dokkaebi.png", Vector2i(80, 64),
				[Color("5c1c1a"), Color("d0603e"), Color("3a0e0e"), Color("170506")])
		"wraith":
			return _yokai("res://assets/sprites/wraith.png", Vector2i(64, 48),
				[Color("2c3a58"), Color("a7bcdc"), Color("1a2238"), Color("070a14")])
	push_error("이야기 인물이 없다: %s" % kind)
	return {}


static func _person(sheet_name: String, anims: Dictionary) -> Dictionary:
	return {"sheet": "res://assets/story/%s.png" % sheet_name, "frame": Vector2i(64, 64), "feet": 62, "anims": anims}


## 게임 속 요괴 시트 (줄: idle, walk, run, windup, attack, stagger, hurt, die). tint: 어두운 몸, 밝은 몸, 안쪽 선, 윤곽
static func _yokai(path: String, frame: Vector2i, tint: Array) -> Dictionary:
	return {
		"sheet": path, "frame": frame, "feet": frame.y, "tint": tint,
		"anims": {
			"idle": anim(0, 0, 6, 6.0), "walk": anim(1, 0, 8, 10.0), "run": anim(2, 0, 8, 14.0),
			"windup": anim(3, 0, 4, 10.0, false), "attack": anim(4, 0, 5, 18.0, false),
			"hurt": anim(6, 0, 2, 8.0, false), "die": anim(7, 0, 5, 9.0, false),
		},
	}
