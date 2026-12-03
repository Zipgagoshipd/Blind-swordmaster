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
