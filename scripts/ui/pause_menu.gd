class_name PauseMenu
extends Control
## 일시정지: 계속하기, 설정, 2P 나가기, 처음 화면으로.
## Esc 나 패드 Menu 버튼으로 열고, 창이 포커스를 잃거나 스팀 오버레이가 열려도 저절로 열린다.

const VEIL := Color(Color("050508"), 0.9)

var stage: Stage
var list: MenuList
var settings: SettingsPanel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	list = MenuList.new()
	list.row_h = 15
	add_child(list)
	list.chosen.connect(_on_chosen)
	list.cancelled.connect(close)
	list.start_pressed.connect(close)
	settings = SettingsPanel.new()
	settings.visible = false
	add_child(settings)
	settings.closed.connect(_on_settings_closed)
	Controls.pause_requested.connect(_on_pause_requested)
	SteamManager.overlay_toggled.connect(_on_overlay)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		open()


func _on_pause_requested(_player_index: int) -> void:
	# 열려 있을 때의 Esc·Menu 는 메뉴 쪽에서 (뒤로 가기) 처리한다
	if not visible:
		open()


func _on_overlay(active: bool) -> void:
	if active:
		open()


## 열 수 없을 때: 마당이 끝나 넘어가는 중, 이미 열림
func can_open() -> bool:
	return stage != null and not visible and not stage.is_leaving()


func open() -> void:
	if not can_open():
		return
	visible = true
	get_tree().paused = true
	# 메뉴만 보이게 HUD 는 잠깐 숨긴다
	stage.hud.visible = false
	settings.visible = false
	list.visible = true
	_rebuild()
	list.index = 0
	list.activate()
	Sfx.play("sheath", -10.0, 1.1)


func close() -> void:
	if not visible:
		return
	visible = false
	list.active = false
	stage.hud.visible = true
	get_tree().paused = false
	Controls.show_cursor(false)
	Sfx.play("step_quiet", -6.0)


func _rebuild() -> void:
	var rows: Array[Dictionary] = [{"id": "resume", "text": "계속하기", "kind": "button"}]
	rows.append({"id": "settings", "text": "설정", "kind": "button"})
	if stage.players.size() > 1:
		rows.append({"id": "leave", "text": "2P 나가기", "kind": "button"})
	rows.append({"id": "title", "text": "처음 화면으로", "kind": "button"})
	list.set_items(rows, false)
	# 줄 수에 맞춰 화면 가운데에
	list.top = floorf((get_viewport_rect().size.y - rows.size() * list.row_h) * 0.5)


func _on_chosen(id: String) -> void:
	match id:
		"resume":
			close()
		"settings":
			list.visible = false
			list.active = false
			settings.open()
			Sfx.play("staff_tap", -10.0, 1.1)
		"leave":
			stage.remove_second_player()
			_rebuild()
			Sfx.play("bell_2p", -10.0, 0.9)
			close()
		"title":
			visible = false
			Game.to_title()


func _on_settings_closed() -> void:
	list.visible = true
	list.activate()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), VEIL)
