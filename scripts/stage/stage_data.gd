class_name StageData
extends Resource
## 스테이지 한 판의 설정. data/stages/*.tres 로 저장한다.

@export var title := ""                 ## 화면에 뜨는 이름
@export_file("*.txt") var map_path := ""  ## 글자 맵 파일
@export_enum("bamboo", "village", "temple", "tower") var theme := "bamboo"
@export_multiline var intro_line := ""   ## 시작할 때 주인공 혼잣말
