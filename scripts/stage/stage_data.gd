class_name StageData
extends Resource
## 스테이지 한 판의 설정. data/stages/*.tres 로 저장한다.

@export_file("*.txt") var map_path := ""  ## 글자 맵 파일
@export_enum("bamboo", "village", "temple", "tower") var theme := "bamboo"

@export_group("날씨와 바탕 소리")
@export var rain := false               ## 비: 윤곽이 희미하게 늘 보이고, 적 발소리가 빗소리에 묻힌다
@export var bed_sound := ""             ## 계속 깔리는 바탕 소리 (assets/sfx 의 이름)
@export var bed_db := -14.0
