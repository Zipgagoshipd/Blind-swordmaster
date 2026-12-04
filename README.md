# 청검 (聽劍)

두 눈을 잃은 내금위장이 대왕 요괴의 정수를 마시면 눈을 되찾는다는 말을 듣고, 죽장검 하나로 요괴가 도는 다섯 마당을 지나는 2D 픽셀 액션.
화면은 거의 검고, 소리가 난 곳만 잠깐 먹선으로 드러난다. 소리를 내면 적도 듣는다.
마당의 요괴를 모두 쓰러뜨려야 솟대 출구가 열린다. 남은 수는 오른쪽 위에 나온다.
마지막 마당에서 대왕 요괴를 쓰러뜨리고 남은 요괴까지 베면, 쓰러진 몸의 정수 곁에서 상호작용 키로 마신다.
처음 켜면 처음 이야기가, 정수를 마시면 끝 이야기가 나온다. 본 이야기는 설정에서 다시 볼 수 있다.
혼자 끝까지 할 수 있고, 2P 는 언제든 들어오고 나갈 수 있다. 휴대폰(안드로이드)에서는 화면 단추로 한다.

## 실행

Godot 4.7 (표준판)으로 `project.godot` 를 열고 F5. 명령줄로는 `godot --path .`

## 조작

| | 1P 키보드 | 2P 키보드 | 패드 |
|---|---|---|---|
| 이동 | A / D | ← / → | 왼쪽 스틱, 십자키 |
| 뛰기 (공중에서 한 번 더) | Space | ↑, Num0 | A |
| 아래 (누른 채 뛰면 발판 아래로) | S | ↓ | 십자키 ↓, 스틱 아래 |
| 조용히 걷기 | Shift | ↓ | LB, LT |
| 공격 (길게 눌렀다 떼면 특수기) | J | Num1, . | X |
| 막기 (때맞추면 받아치기) | K | Num2, / | B |
| 소리 (1P 지팡이, 2P 방울) | L | Num3, ; | Y |
| 상호작용 (정수 마시기) | E | Num5, ' | RB |
| 멈춤 | Esc | | Menu |
| 2P 들어오기 | | 숫자패드 Enter | 둘째 패드의 Menu |

- F11 전체 화면. 키는 설정 > 키 바꾸기에서 바꾼다.
- 메뉴는 마우스로도 된다: 가리키면 고르고, 왼쪽 단추로 누르고, 오른쪽 단추로 돌아간다. 게임 중에는 커서를 숨긴다.
- 쓰러진 동료 곁에서 막기를 길게 누르면 일으킨다. 2P 나가기는 멈춤 메뉴에 있다.
- 이야기는 아무 키나 눌러 넘기고, Esc 를 길게 누르면 건너뛴다.
- 휴대폰: 왼쪽 아래 판의 좌우 칸으로 걷고, 아래 칸을 누른 채 뛰면 발판 아래로 내려간다.
  오른쪽 아래 단추로 뛰기·공격·막기·소리·상호작용, 판 곁 단추로 조용히 걷기를 켜고 끈다.
  위 가운데 단추가 멈춤이고, 뒤로 가기는 Esc 와 같다. 이야기는 화면을 눌러 넘기고 길게 누르면 건너뛴다.

## 폴더

- `scripts/autoload` 설정, 입력 장치 배정, 소리, 손맛 효과, 진행과 저장, 스팀
- `scripts/vision` 소리 시야: 격자 위 음파 전파, 가림막 셰이더 값, 잔상
- `scripts/player` `scripts/enemy` `scripts/boss` 검객과 무녀, 적 열 (산적, 자객, 흉내 요괴, 북 요괴, 도깨비, 창귀, 여우불, 왕거미, 땅귀, 호위 요괴), 대왕 요괴와 화살비, 정수
- `scripts/story` 처음·끝 이야기: 재생기, 천연색 장면과 소리로만 보이는 먹선 무대
- `scripts/stage` 맵 읽기, 지형(셰이더로 칸 지도를 바로 그림)과 충돌, 먼 배경, 장승, 비석, 솟대 출구, 비
- `scripts/ui` 처음 화면, 메뉴, 설정, 키 바꾸기, 멈춤, HUD, 끝 화면, 휴대폰 화면 단추
- `levels/*.txt` 글자로 그린 맵. 머리 주석에 글자 뜻이 있다
- `data/stages/*.tres` 맵 파일, 그림 갈래, 날씨와 바탕 소리
- `tools/` 그림과 효과음 생성기 (Python 3 + Pillow + numpy), 맵 검사기. 사람 그림은 `tools/puppet.py` 의 뼈대 인형으로 자세를 잡아 굽고, 풍경은 `tools/scene.py` 와 `tools/scenery.py` 의 조각으로 그린다. 앱 아이콘은 `tools/gen_icon.py`
- `tests/` 헤드리스 점검

## 맵 고치기

`levels/stageN.txt` 를 고친 뒤 `python3 tools/check_level.py` 로 시작에서 모든 장승과 출구, 요괴까지 2단 점프 없이 닿는지,
한번 떨어지면 못 돌아오는 곳이 없는지 본다.

## 점검

모두 `godot --headless --path . res://tests/<이름>.tscn` 으로 돌리고 마지막 줄을 본다.

- `smoke_test` 모든 스크립트 컴파일, 움직임, 소리 시야 (SMOKE OK)
- `combat_test` 받아치기, 몰래 베기, 발도, 연달아 맞으면 반격, 새 요괴 다섯, 가시, 다시 시작 (COMBAT OK)
- `coop_test` 2P 참여와 나가기, 방울과 정화, 부활, 데려오기 (COOP OK)
- `stages_test` 네 마당의 장승을 밟고, 요괴가 남으면 출구가 닫혀 있는지 본 뒤 다 쓰러뜨리고 넘는다. 마지막 마당에서 대왕 요괴의 수(호위 부르기, 휘두르기, 돌진, 내려찍기와 땅울림, 화살비, 둘째 국면)를 받아 내고 쓰러뜨린 뒤, 남은 요괴까지 베고 정수를 마셔 끝 이야기와 끝 화면까지 (STAGES OK). 뒤에 `-- coop` 을 붙이면 2P 와 함께
- `menu_test` 처음 화면, 설정, 키 바꾸기, 저장, 멈춤, 이어하기 (MENU OK)
- `perf_test` 마당마다, 그리고 대왕 요괴와 싸우는 동안 게임 코드가 한 프레임에 쓰는 시간 (PERF OK)
- `story_test` 처음 켜면 처음 이야기, 건너뛰기, 설정에서 다시 보기, 끝 이야기와 끝 화면 (STORY OK)
- `touch_test` 휴대폰 화면 단추로 걷기·뛰기·베기, 여러 손가락, 조용히 걷기, 발판 내려가기, 멈춤, 뒤로 가기 (TOUCH OK)

화면을 찍어 볼 때는 `tests/screenshot.gd` 머리의 사용법을 본다.

## 저장 위치

`user://` 아래 `save.json` (이어하기: 마당, 장승, 쓰러뜨린 요괴), `settings.json` (설정과 키), `achievements.json` (스팀 없이 깬 업적).
Windows 는 `%APPDATA%\Cheonggeom`, Linux 는 `~/.local/share/Cheonggeom`, 안드로이드는 앱 저장소 안 (앱을 지우면 같이 지워진다).

## 스팀

- GodotSteam (GDExtension)을 넣으면 `SteamManager` 가 저절로 붙어 업적을 올리고, 오버레이가 열리면 멈춘다.
  없으면 업적은 로컬 파일에만 적히고 게임은 그대로 돈다.
- 업적 API 이름은 `scripts/autoload/steam_manager.gd` 의 `ACHIEVEMENTS` 와 같게 스팀웍스에 만든다.
- 내보내기는 `export_presets.cfg` 의 Windows Desktop, Linux. 맵 글자 파일과 글꼴 라이선스는 넣고 tests, tools 는 뺀다.

## 안드로이드

- `export_presets.cfg` 의 Android: APK 하나 (Gradle 없이), arm64, 가로 화면, 패키지 이름 `kr.cheonggeom.game`.
- 필요한 것: Godot 4.7 의 Android 내보내기 틀, JDK 17 이상, Android SDK (platform-tools, build-tools 의 apksigner).
  편집기 설정 > 내보내기 > Android 에 JDK 와 SDK 자리를 적는다.
- 서명 키는 저장소에 넣지 않고 환경 변수로 준다: `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER`, `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`.
  그다음 `godot --headless --path . --export-release Android build/android/Cheonggeom.apk`
- 플레이 스토어에 올리려면 자기 키로 서명하고, Gradle 빌드로 AAB 를 만든다.

## 에셋과 라이선스

- 그림과 효과음은 모두 `tools/` 의 스크립트로 만든 것이다. 바깥 에셋은 쓰지 않았다.
- 글꼴은 갈무리 (Galmuri11, Lee Minseo), SIL Open Font License 1.1. 원문은 `assets/fonts/OFL.txt`.
  게임에 넣어 팔 수 있고, 글꼴 파일만 따로 팔 수는 없다.
