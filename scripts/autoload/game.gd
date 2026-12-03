extends Node
## 게임 진행: 어느 스테이지를 하고 있는지, 장면 전환, 이번 판 기록.

const STAGES: Array[String] = [
	"res://data/stages/stage1.tres",
	"res://data/stages/stage2.tres",
	"res://data/stages/stage3.tres",
	"res://data/stages/stage4.tres",
]
const STAGE_SCENE := "res://scenes/stage/stage.tscn"
const ENDING_SCENE := "res://scenes/ui/ending.tscn"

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


## 스테이지를 연다. checkpoint 가 0 이상이면 그 장승 앞에서 시작한다.
func start_stage(index: int, checkpoint := -1) -> void:
	stage_index = clampi(index, 0, STAGES.size() - 1)
	resume_checkpoint = checkpoint
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(STAGE_SCENE)


## 출구에 닿았다: 다음 스테이지로
func on_stage_cleared() -> void:
	if stage_index + 1 < STAGES.size():
		start_stage(stage_index + 1, -1)
	else:
		finish_game()


## 마지막 종을 울렸다: 끝 화면으로
func finish_game() -> void:
	stage = null
	resume_checkpoint = -1
	get_tree().paused = false
	Engine.time_scale = 1.0
	Controls.in_menu = true
	get_tree().change_scene_to_file(ENDING_SCENE)


## 처음 화면으로 (프로젝트의 첫 장면)
func to_title() -> void:
	stage = null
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


func on_enemy_killed(quiet: bool) -> void:
	kills += 1
	if quiet:
		assassinations += 1


func on_parry() -> void:
	parries += 1


func on_respawn() -> void:
	deaths += 1


## 2P 가 들어오거나 나갔다
func on_coop_changed(joined: bool) -> void:
	if joined:
		coop_played = true


## "12분 05초" 꼴
func time_text() -> String:
	var t := int(play_time)
	return "%d분 %02d초" % [t / 60, t % 60]
