class_name StageData
extends Resource
## 스테이지 한 판의 설정. data/stages/*.tres 로 저장한다.

@export var title := ""                 ## 화면에 뜨는 이름
@export var chapter := ""               ## 이름 위의 작은 머리말 ("첫째 마당")
@export_file("*.txt") var map_path := ""  ## 글자 맵 파일
@export_enum("bamboo", "village", "temple", "tower") var theme := "bamboo"
@export_multiline var intro_line := ""   ## 시작할 때 주인공 혼잣말

@export_group("날씨와 바탕 소리")
@export var rain := false               ## 비: 윤곽이 희미하게 늘 보이고, 적 발소리가 빗소리에 묻힌다
@export var bed_sound := ""             ## 계속 깔리는 바탕 소리 (assets/sfx 의 이름)
@export var bed_db := -14.0

## 바위 글씨. 맵의 숫자 1~9 가 이 목록의 1~9 번째 줄이다.
## {attack} {block} {sound} {jump} {quiet} 은 지금 쓰는 장치의 키 이름으로 바뀐다.
@export var hints: Array[String] = []
