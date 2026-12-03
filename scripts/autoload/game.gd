extends Node
## 게임 진행: 어느 스테이지를 하고 있는지, 장면 전환.

const STAGES: Array[String] = [
	"res://data/stages/stage1.tres",
]

const FONT_PATHS: Array[String] = [
	"res://assets/fonts/Galmuri11-Bold.ttf",
	"res://assets/fonts/Galmuri11-Condensed.ttf",
]

var stage_index := 0
var stage: Stage
var resume_checkpoint := -1    ## 이어하기로 시작할 장승 번호 (-1 이면 스테이지 처음부터)

## 이번 판 기록 (업적에 쓴다)
var kills := 0
var assassinations := 0
var deaths := 0
var coop_played := false       ## 이번 판에 2P 가 한 번이라도 들어왔나


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_fonts()


## 픽셀 글꼴은 흐리게 번지지 않게 계단 그대로 그린다.
func _setup_fonts() -> void:
	for path in FONT_PATHS:
		var font: FontFile = load(path)
		font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		font.hinting = TextServer.HINTING_NONE
		font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		font.generate_mipmaps = false


func current_stage_data() -> StageData:
	return load(STAGES[stage_index])


func on_stage_ready(s: Stage) -> void:
	stage = s
	Controls.in_menu = false


func on_checkpoint(index: int) -> void:
	resume_checkpoint = index


func on_enemy_killed(quiet: bool) -> void:
	kills += 1
	if quiet:
		assassinations += 1


func on_respawn() -> void:
	deaths += 1


## 2P 가 들어오거나 나갔다 (업적과 저장에 쓴다)
func on_coop_changed(joined: bool) -> void:
	if joined:
		coop_played = true
