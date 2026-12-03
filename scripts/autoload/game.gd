extends Node
## 게임 진행: 어느 스테이지를 하고 있는지, 장면 전환, 이번 판 기록, 이어하기 저장.
## 저장은 user://save.json 한 파일 (스팀 클라우드가 user:// 를 그대로 동기화할 수 있게).
## 마당에 들어설 때와 장승을 깨울 때 저장하고, 끝까지 가면 지운다.

const STAGES: Array[String] = [
	"res://data/stages/stage1.tres",
	"res://data/stages/stage2.tres",
	"res://data/stages/stage3.tres",
	"res://data/stages/stage4.tres",
]
const STAGE_SCENE := "res://scenes/stage/stage.tscn"
const ENDING_SCENE := "res://scenes/ui/ending.tscn"
const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1
## 마당을 지나면 깨는 업적 (마지막 마당은 끝에서 따로)
const STAGE_ACHIEVEMENTS: Array[String] = ["STAGE_BAMBOO", "STAGE_VILLAGE", "STAGE_TEMPLE"]

const FONT_PATHS: Array[String] = [
	"res://assets/fonts/Galmuri11-Bold.ttf",
	"res://assets/fonts/Galmuri11-Condensed.ttf",
]

var stage_index := 0
var stage: Stage
var resume_checkpoint := -1    ## 이어하기로 시작할 장승 번호 (-1 이면 스테이지 처음부터)

## 이번 판 기록 (업적과 끝 화면에 쓴다)
var kills := 0
var assassinations := 0
var parries := 0
var deaths := 0
var play_time := 0.0
var coop_played := false       ## 이번 판에 2P 가 한 번이라도 들어왔나


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_fonts()


func _process(delta: float) -> void:
	if stage != null and is_instance_valid(stage) and not get_tree().paused:
		play_time += delta


## 픽셀 글꼴은 흐리게 번지지 않게 계단 그대로 그린다.
func _setup_fonts() -> void:
	for path in FONT_PATHS:
		var font: FontFile = load(path)
		font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		font.hinting = TextServer.HINTING_NONE
		font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		font.generate_mipmaps = false


func current_stage_data() -> StageData:
	return load(STAGES[clampi(stage_index, 0, STAGES.size() - 1)])


# ---------------------------------------------------------------- 장면 전환

## 새 판: 기록을 지우고 첫 스테이지부터
func new_game() -> void:
	kills = 0
	assassinations = 0
	parries = 0
	deaths = 0
	play_time = 0.0
	coop_played = Controls.slot(1).active
	start_stage(0, -1)


## 이어하기: 저장된 마당의 저장된 장승 앞에서. 저장이 없으면 새 판.
func continue_game() -> void:
	var data := read_save()
	if data.is_empty():
		new_game()
		return
	kills = int(data.get("kills", 0))
	assassinations = int(data.get("assassinations", 0))
	parries = int(data.get("parries", 0))
	deaths = int(data.get("deaths", 0))
	play_time = float(data.get("play_time", 0.0))
	coop_played = bool(data.get("coop_played", false))
	start_stage(int(data.get("stage", 0)), int(data.get("checkpoint", -1)))


## 스테이지를 연다. checkpoint 가 0 이상이면 그 장승 앞에서 시작한다.
func start_stage(index: int, checkpoint := -1) -> void:
	stage_index = clampi(index, 0, STAGES.size() - 1)
	resume_checkpoint = checkpoint
	get_tree().paused = false
	Engine.time_scale = 1.0
	save_progress()
	get_tree().change_scene_to_file(STAGE_SCENE)


## 출구에 닿았다: 다음 스테이지로
func on_stage_cleared() -> void:
	if stage_index < STAGE_ACHIEVEMENTS.size():
		SteamManager.unlock(STAGE_ACHIEVEMENTS[stage_index])
	if stage_index + 1 < STAGES.size():
		start_stage(stage_index + 1, -1)
	else:
		finish_game()


## 마지막 종을 울렸다: 끝 화면으로. 이어하기 저장은 지운다.
func finish_game() -> void:
	SteamManager.unlock("BELL_CLEANSED")
	if deaths == 0:
		SteamManager.unlock("NO_FALL")
	if coop_played:
		SteamManager.unlock("TOGETHER")
	stage = null
	resume_checkpoint = -1
	delete_save()
	get_tree().paused = false
	Engine.time_scale = 1.0
	Controls.in_menu = true
	get_tree().change_scene_to_file(ENDING_SCENE)


## 처음 화면으로 (프로젝트의 첫 장면). 2P 자리는 비운다.
func to_title() -> void:
	stage = null
	Controls.leave_slot()
	get_tree().paused = false
	Engine.time_scale = 1.0
	Controls.in_menu = true
	get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))


# ---------------------------------------------------------------- 스테이지가 알려 주는 것

func on_stage_ready(s: Stage) -> void:
	stage = s
	Controls.in_menu = false


func on_checkpoint(index: int) -> void:
	resume_checkpoint = index
	save_progress()


func on_enemy_killed(quiet: bool) -> void:
	kills += 1
	if quiet:
		assassinations += 1
		if assassinations >= 10:
			SteamManager.unlock("QUIET_TEN")


func on_parry() -> void:
	parries += 1
	SteamManager.unlock("FIRST_PARRY")
	if parries >= 20:
		SteamManager.unlock("PARRY_TWENTY")


func on_respawn() -> void:
	deaths += 1


## 2P 가 들어오거나 나갔다
func on_coop_changed(joined: bool) -> void:
	if joined:
		coop_played = true


# ---------------------------------------------------------------- 저장

func has_save() -> bool:
	return not read_save().is_empty()


func save_progress() -> void:
	var data := {
		"version": SAVE_VERSION,
		"stage": stage_index,
		"checkpoint": resume_checkpoint,
		"kills": kills,
		"assassinations": assassinations,
		"parries": parries,
		"deaths": deaths,
		"play_time": play_time,
		"coop_played": coop_played,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


## 저장 내용. 없거나 깨졌으면 빈 사전.
func read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or not data.has("stage"):
		return {}
	return data


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


## 이어하기 줄 옆에 쓸 글: "둘째 마당 · 비 오는 마을"
func save_label() -> String:
	var data := read_save()
	if data.is_empty():
		return ""
	var d: StageData = load(STAGES[clampi(int(data["stage"]), 0, STAGES.size() - 1)])
	return d.title


## "12분 05초" 꼴
func time_text() -> String:
	var t := int(play_time)
	return "%d분 %02d초" % [t / 60, t % 60]
