extends Node
## 스팀 연결과 업적.
## GodotSteam(GDExtension)이 깔려 있으면 Steam 싱글턴으로 업적을 올리고 오버레이가 열리면 알려 준다.
## 없으면(에디터, 스팀 밖 실행) 깬 업적을 user://achievements.json 에만 적고 게임은 그대로 돈다.
## 스팀 웍스 관리 화면에 아래 ACHIEVEMENTS 의 이름(API 이름)과 같은 업적을 만들어 두면 된다.

signal overlay_toggled(active: bool)
signal achievement_unlocked(id: String)

const LOCAL_PATH := "user://achievements.json"

## API 이름 → 화면에 쓸 이름과 설명
const ACHIEVEMENTS := {
	"STAGE_BAMBOO": ["대숲을 지나다", "첫째 마당을 지났다"],
	"STAGE_VILLAGE": ["빗속의 마을", "둘째 마당을 지났다"],
	"STAGE_TEMPLE": ["거짓 소리", "셋째 마당을 지났다"],
	"STAGE_TOWER": ["종루를 오르다", "넷째 마당을 지났다"],
	"ESSENCE": ["정수", "대왕 요괴의 정수를 마셨다"],
	"FIRST_PARRY": ["칼 소리를 듣다", "적의 칼을 처음으로 받아쳤다"],
	"PARRY_TWENTY": ["칼을 듣는 귀", "한 판에 스무 번 받아쳤다"],
	"QUIET_TEN": ["소리 없는 칼", "한 판에 열 명을 몰래 베었다"],
	"NO_FALL": ["쓰러지지 않고", "한 번도 장승으로 돌아가지 않고 끝냈다"],
	"TOGETHER": ["둘이서", "2인 협동으로 끝까지 갔다"],
}

var steam: Object = null      ## GodotSteam 싱글턴 (없으면 null)
var running := false          ## 스팀에 붙어 있나
var unlocked := {}            ## 깬 업적 (이 컴퓨터 기록)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_local()
	_connect_steam()


func _process(_delta: float) -> void:
	if running:
		steam.call("run_callbacks")


func _connect_steam() -> void:
	if not Engine.has_singleton("Steam"):
		return
	steam = Engine.get_singleton("Steam")
	# 판마다 이름이 조금씩 달라서 있는 쪽을 부른다 (앱 번호는 steam_appid.txt 나 스팀 실행기가 정한다)
	if steam.has_method("steamInitEx"):
		steam.call("steamInitEx")
	elif steam.has_method("steamInit"):
		steam.call("steamInit")
	running = steam.has_method("isSteamRunning") and bool(steam.call("isSteamRunning"))
	if not running:
		return
	if steam.has_signal("overlay_toggled"):
		steam.connect("overlay_toggled", _on_overlay_toggled)
	# 스팀 밖에서 깬 업적도 올려 둔다
	for id in unlocked.keys():
		steam.call("setAchievement", id)
	if not unlocked.is_empty():
		steam.call("storeStats")


## 업적을 깬다. 이미 깼으면 아무 일도 없다.
func unlock(id: String) -> void:
	if not ACHIEVEMENTS.has(id):
		push_error("없는 업적: %s" % id)
		return
	if unlocked.has(id):
		return
	unlocked[id] = Time.get_datetime_string_from_system()
	_save_local()
	if running:
		steam.call("setAchievement", id)
		steam.call("storeStats")
	print("업적: %s" % ACHIEVEMENTS[id][0])
	achievement_unlocked.emit(id)


func is_unlocked(id: String) -> bool:
	return unlocked.has(id)


func _on_overlay_toggled(active: bool, _user_initiated := false, _app_id := 0) -> void:
	overlay_toggled.emit(active)


func _load_local() -> void:
	if not FileAccess.file_exists(LOCAL_PATH):
		return
	var f := FileAccess.open(LOCAL_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) == TYPE_DICTIONARY:
		unlocked = data


func _save_local() -> void:
	var f := FileAccess.open(LOCAL_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(unlocked, "\t"))
