extends Node2D
## 처음 화면. 어둠 속에 검객 하나가 서 있다. 아무 키나 누르면 지팡이를 두드리고,
## 그 소리가 퍼지며 대숲과 제목 글씨가 먹선으로 드러난 뒤 메뉴가 나온다.
## 메뉴: 이어하기, 새로하기, 설정, 끝내기. 키보드와 패드 모두로 고른다.
## 메뉴에 머무는 동안에도 검객은 가끔 지팡이를 두드린다.

enum Mode { WAIT, REVEAL, MENU, SETTINGS, CONFIRM, LEAVING }

## 무대: 바닥만 있는 작은 맵 (20 x 12 칸 = 320 x 192)
const MAP_ROWS: Array[String] = [
	"....................",
	"....................",
	"....................",
	"....................",
	"....................",
	"....................",
	"....................",
	"....................",
	"....................",
	"....................",
	"####################",
	"####################",
]
const LOGO := preload("res://assets/sprites/title_logo.png")
const HERO_SHEET := preload("res://assets/sprites/swordsman.png")
const BAMBOO := preload("res://assets/sprites/backdrop_bamboo.png")
const JANGSEUNG := preload("res://assets/sprites/jangseung.png")
const INK := preload("res://shaders/ink_sprite.tres")
const FONT := preload("res://assets/fonts/Galmuri11-Bold.ttf")
const FONT_SIZE := 12
const COL_NOTE := Color(Color("7d7d8c"), 0.6)   ## 회색을 옅게 (팔레트 안에서)
const VEIL := Color(Color("050508"), 0.88)

const HERO_AT := Vector2(104, 160)
const LOGO_AT := Vector2(160, 50)
const MENU_TOP := 104.0
const REVEAL_TIME := 1.0      ## 첫 두드림 뒤 메뉴가 나오기까지
const MENU_FADE := 0.5
const AUTO_TAP := 5.5         ## 메뉴에서 저절로 두드리는 간격
const LEAVE_TIME := 1.0
const RESIDUE := 0.22         ## 한 번 드러난 제목이 희미하게 남는 정도

## 대숲 소품: (x, 그림 번호, 뒤집기)
const BAMBOO_SPOTS := [[10, 0, false], [38, 2, true], [282, 1, false], [312, 3, true]]

var mode := Mode.WAIT
var map: LevelMap
var menu: MenuList
var confirm: MenuList
var settings: SettingsPanel

var _t := 0.0             ## 지금 상태에 들어온 뒤 지난 시간
var _tap_t := 0.0
var _residue := 0.0
var _after_leave := ""    ## 어두워진 뒤 할 일: "new" 또는 "continue"
var _hero: Sprite2D
var _hero_anim: SheetAnimator
var _logo_echo: Sprite2D
var _ui: Control
var _fade: ColorRect

@onready var vision: SoundVision = $Vision
@onready var terrain: TileMapLayer = $Terrain
@onready var backdrop: Node2D = $Backdrop
@onready var props: Node2D = $Props
@onready var ui_layer: CanvasLayer = $UiLayer


func _ready() -> void:
	Controls.in_menu = true
	get_tree().paused = false
	map = LevelMap.from_rows(PackedStringArray(MAP_ROWS))
	vision.setup(map)
	terrain.tile_set = LevelBuilder.make_tileset("bamboo")
	LevelBuilder.paint_terrain(terrain, map)
	_place_props()
	_make_logo()
	_make_hero()
	_make_ui()
	add_child(Sfx.make_bed("wind_loop", -20.0))


# ---------------------------------------------------------------- 무대

func _place_props() -> void:
	for spot in BAMBOO_SPOTS:
		var s := Sprite2D.new()
		s.texture = BAMBOO
		s.hframes = 4
		s.frame = spot[1]
		s.flip_h = spot[2]
		s.centered = false
		s.offset = Vector2(-32, -96)
		s.position = Vector2(spot[0], 160)
		backdrop.add_child(s)
	var totem := Sprite2D.new()
	totem.texture = JANGSEUNG
	totem.hframes = 2
	totem.offset = Vector2(0, -16)
	totem.position = Vector2(236, 160)
	props.add_child(totem)


## 제목 글씨: 소리가 닿을 때만 보이는 먹선 한 벌, 한 번 드러난 뒤 희미하게 남는 한 벌
func _make_logo() -> void:
	var logo := Sprite2D.new()
	logo.texture = LOGO
	logo.position = LOGO_AT
	props.add_child(logo)
	_logo_echo = Sprite2D.new()
	_logo_echo.texture = LOGO
	_logo_echo.position = LOGO_AT
	_logo_echo.material = INK
	_logo_echo.z_index = 130
	_logo_echo.self_modulate = Color(SoundVision.COL_P1, 0.0)
	props.add_child(_logo_echo)


func _make_hero() -> void:
	_hero = Sprite2D.new()
	_hero.texture = HERO_SHEET
	_hero.hframes = 6
	_hero.vframes = 11
	_hero.offset = Vector2(0, -16)
	_hero.material = INK
	_hero.z_index = 150
	_hero.position = HERO_AT
	add_child(_hero)
	_hero_anim = SheetAnimator.new(_hero, {
		"idle": {"row": 0, "frames": 4, "fps": 5.0, "loop": true},
		"tap": {"row": 9, "frames": 3, "fps": 14.0, "loop": false},
	})
	_hero_anim.finished.connect(func(_n: String) -> void: _hero_anim.play("idle"))
	_hero_anim.play("idle")


func _make_ui() -> void:
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.draw.connect(_draw_ui)
	ui_layer.add_child(_ui)
	menu = MenuList.new()
	menu.top = MENU_TOP
	menu.row_h = 14
	menu.visible = false
	menu.active = false
	_ui.add_child(menu)
	menu.chosen.connect(_on_menu_chosen)
	menu.start_pressed.connect(func() -> void: _on_menu_chosen(menu.current_id()))
	confirm = MenuList.new()
	confirm.top = MENU_TOP + 14.0
	confirm.row_h = 14
	confirm.visible = false
	confirm.active = false
	_ui.add_child(confirm)
	confirm.chosen.connect(_on_confirm_chosen)
	confirm.cancelled.connect(_back_to_menu)
	settings = SettingsPanel.new()
	settings.visible = false
	_ui.add_child(settings)
	settings.closed.connect(_back_to_menu)
	_fade = ColorRect.new()
	_fade.color = Color("050508")
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	ui_layer.add_child(_fade)


# ---------------------------------------------------------------- 흐름

func _input(event: InputEvent) -> void:
	if mode != Mode.WAIT:
		return
	var pressed := false
	if event is InputEventKey:
		pressed = event.pressed and not event.echo
	elif event is InputEventJoypadButton or event is InputEventMouseButton:
		pressed = event.pressed
	if pressed:
		_first_tap()


func _first_tap() -> void:
	_set_mode(Mode.REVEAL)
	_tap(16.0, -1.0)


func _process(delta: float) -> void:
	_t += delta
	_hero_anim.update(delta)
	_update_hero_light()
	match mode:
		Mode.REVEAL:
			if _t >= REVEAL_TIME:
				_open_menu()
		Mode.MENU, Mode.CONFIRM:
			menu.alpha = clampf(_t / MENU_FADE, 0.0, 1.0) if mode == Mode.MENU else 1.0
			_tap_t += delta
			if _tap_t >= AUTO_TAP:
				_tap(11.0, -13.0)
		Mode.LEAVING:
			_fade.modulate.a = clampf(_t / LEAVE_TIME, 0.0, 1.0)
			if _t >= LEAVE_TIME + 0.15:
				_go()
	var want := RESIDUE if mode == Mode.MENU or mode == Mode.CONFIRM or mode == Mode.REVEAL else 0.0
	_residue = move_toward(_residue, want, delta * 0.35)
	_logo_echo.self_modulate.a = _residue
	_ui.queue_redraw()


func _set_mode(m: Mode) -> void:
	mode = m
	_t = 0.0


## 지팡이를 두드린다: 소리가 퍼지며 둘레가 드러난다.
func _tap(radius: float, db: float) -> void:
	_tap_t = 0.0
	_hero_anim.play("tap", true)
	var tip := HERO_AT + Vector2(8.0, -6.0)
	vision.emit(tip, SoundVision.Ch.P1, radius, 1.0, 0.0, null, true)
	Sfx.play("staff_tap", db, randf_range(0.97, 1.03), "SFX")


## 검객은 늘 아주 희미하게, 소리가 밝으면 또렷하게 (게임 속과 같게)
func _update_hero_light() -> void:
	var light := vision.light_at(HERO_AT + Vector2(0.0, -12.0))
	_hero.self_modulate = Color(SoundVision.COL_P1, clampf(0.38 + 0.55 * light, 0.38, 1.0))


func _open_menu() -> void:
	_set_mode(Mode.MENU)
	var has_save := Game.has_save()
	var rows: Array[Dictionary] = [
		{"id": "continue", "text": "이어하기", "kind": "button", "enabled": has_save,
			"note": (Game.save_label() + "부터") if has_save else ""},
		{"id": "new", "text": "새로하기", "kind": "button", "note": "2P 는 게임 중에: " + Controls.join_hint()},
		{"id": "settings", "text": "설정", "kind": "button"},
		{"id": "quit", "text": "끝내기", "kind": "button"},
	]
	menu.set_items(rows, false)
	menu.select("continue" if has_save else "new")
	menu.visible = true
	menu.alpha = 0.0
	menu.activate()


func _back_to_menu() -> void:
	confirm.visible = false
	confirm.active = false
	menu.visible = true
	menu.activate()
	mode = Mode.MENU
	_t = MENU_FADE


func _on_menu_chosen(id: String) -> void:
	match id:
		"continue":
			_leave("continue")
		"new":
			if Game.has_save():
				_ask_overwrite()
			else:
				_leave("new")
		"settings":
			_set_mode(Mode.SETTINGS)
			menu.visible = false
			menu.active = false
			settings.open()
			Sfx.play("staff_tap", -10.0, 1.1)
		"quit":
			menu.active = false
			Sfx.quit_game()


## 이어하던 기록이 있으면 한 번 더 묻는다
func _ask_overwrite() -> void:
	_set_mode(Mode.CONFIRM)
	menu.visible = false
	menu.active = false
	var rows: Array[Dictionary] = [
		{"id": "yes", "text": "처음부터", "kind": "button"},
		{"id": "no", "text": "그만두기", "kind": "button"},
	]
	confirm.set_items(rows, false)
	confirm.select("no")
	confirm.visible = true
	confirm.activate()
	Sfx.play("drip", -10.0, 0.8)


func _on_confirm_chosen(id: String) -> void:
	if id == "yes":
		confirm.active = false
		_leave("new")
	else:
		_back_to_menu()


func _leave(what: String) -> void:
	_after_leave = what
	menu.active = false
	_set_mode(Mode.LEAVING)
	_tap(20.0, 0.0)


func _go() -> void:
	set_process(false)
	if _after_leave == "continue":
		Game.continue_game()
	else:
		Game.new_game()


# ---------------------------------------------------------------- 글자

func _draw_ui() -> void:
	var ascent := FONT.get_ascent(FONT_SIZE)
	match mode:
		Mode.WAIT, Mode.REVEAL:
			var a := (0.45 + 0.3 * sin(_t * 2.4)) if mode == Mode.WAIT else maxf(0.0, 0.6 - _t * 2.0)
			_center("두드려라", 118.0 + ascent, Color(MenuList.COL_OFF, a))
		Mode.MENU:
			var note := str(menu.current_item().get("note", ""))
			if note != "":
				_center(note, 164.0 + ascent, Color(COL_NOTE, menu.alpha))
			_version(ascent)
		Mode.CONFIRM:
			_center("이어하던 기록이 지워진다.", MENU_TOP - 2.0 + ascent, MenuList.COL_OFF)
		Mode.SETTINGS:
			_ui.draw_rect(Rect2(Vector2.ZERO, _ui.size), VEIL)


func _version(ascent: float) -> void:
	var v := "v" + str(ProjectSettings.get_setting("application/config/version", ""))
	var w := FONT.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	_ui.draw_string(FONT, Vector2(_ui.size.x - w - 4.0, 4.0 + ascent), v, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
		Color(COL_NOTE, menu.alpha * 0.8))


func _center(text: String, baseline: float, col: Color) -> void:
	var tw := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	_ui.draw_string(FONT, Vector2(floorf((_ui.size.x - tw) * 0.5), baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		FONT_SIZE, col)
