# 청검 (聽劍)

앞을 못 보는 검객이 죽장검 하나로 역병과 요괴가 도는 산길을 지나 버려진 산사의 종루까지 오르는 2D 픽셀 액션.
화면은 거의 검고, 소리가 난 곳만 잠깐 먹선으로 드러난다. 소리를 내면 적도 듣는다.
마당의 요괴를 모두 쓰러뜨려야 솟대 출구가 열린다. 남은 수는 오른쪽 위에 나온다.
혼자 끝까지 할 수 있고, 2P 는 언제든 들어오고 나갈 수 있다.

## 실행

Godot 4.7 (표준판)으로 `project.godot` 를 열고 F5. 명령줄로는 `godot --path .`

## 조작

| | 1P 키보드 | 2P 키보드 | 패드 |
|---|---|---|---|
| 이동 | A / D | ← / → | 왼쪽 스틱, 십자키 |
| 뛰기 (공중에서 한 번 더) | Space | ↑, Num0 | A |
| 조용히 걷기 | Shift | ↓ | LB, LT |
| 공격 (길게 눌렀다 떼면 특수기) | J | Num1, . | X |
| 막기 (때맞추면 받아치기) | K | Num2, / | B |
| 소리 (1P 지팡이, 2P 방울) | L | Num3, ; | Y |
| 멈춤 | Esc | | Menu |
| 2P 들어오기 | | 숫자패드 Enter | 둘째 패드의 Menu |

- F11 전체 화면. 키는 설정 > 키 바꾸기에서 바꾼다.
- 메뉴는 마우스로도 된다: 가리키면 고르고, 왼쪽 단추로 누르고, 오른쪽 단추로 돌아간다. 게임 중에는 커서를 숨긴다.
- 쓰러진 동료 곁에서 막기를 길게 누르면 일으킨다. 2P 나가기는 멈춤 메뉴에 있다.

## 폴더

- `scripts/autoload` 설정, 입력 장치 배정, 소리, 손맛 효과, 진행과 저장, 스팀
- `scripts/vision` 소리 시야: 격자 위 음파 전파, 가림막 셰이더 값, 잔상
- `scripts/player` `scripts/enemy` `scripts/boss` 검객과 무녀, 적 아홉 (산적, 자객, 흉내 요괴, 북 요괴, 도깨비, 창귀, 여우불, 왕거미, 땅귀), 범종 요괴
- `scripts/stage` 맵 읽기, 지형(셰이더로 칸 지도를 바로 그림)과 충돌, 먼 배경, 장승, 비석, 솟대 출구, 비
- `scripts/ui` 처음 화면, 메뉴, 설정, 키 바꾸기, 멈춤, HUD, 끝 화면
- `levels/*.txt` 글자로 그린 맵. 머리 주석에 글자 뜻이 있다
- `data/stages/*.tres` 맵 파일, 그림 갈래, 날씨와 바탕 소리
- `tools/` 그림과 효과음 생성기 (Python 3 + Pillow + numpy), 맵 검사기. 사람 그림은 `tools/puppet.py` 의 뼈대 인형으로 자세를 잡아 굽고, 풍경은 `tools/scene.py` 와 `tools/scenery.py` 의 조각으로 그린다
- `tests/` 헤드리스 점검

## 맵 고치기

`levels/stageN.txt` 를 고친 뒤 `python3 tools/check_level.py` 로 시작에서 모든 장승과 출구, 요괴까지 2단 점프 없이 닿는지,
한번 떨어지면 못 돌아오는 곳이 없는지 본다.

## 점검

모두 `godot --headless --path . res://tests/<이름>.tscn` 으로 돌리고 마지막 줄을 본다.

- `smoke_test` 모든 스크립트 컴파일, 움직임, 소리 시야 (SMOKE OK)
- `combat_test` 받아치기, 몰래 베기, 발도, 연달아 맞으면 반격, 새 요괴 다섯, 가시, 다시 시작 (COMBAT OK)
- `coop_test` 2P 참여와 나가기, 방울과 정화, 부활, 데려오기 (COOP OK)
- `stages_test` 네 마당의 장승을 밟고, 요괴가 남으면 출구가 닫혀 있는지 본 뒤 다 쓰러뜨리고 넘는다. 범종 요괴와 남은 요괴를 쓰러뜨리고 종을 쳐 끝 화면까지 (STAGES OK). 뒤에 `-- coop` 을 붙이면 2P 와 함께
- `menu_test` 처음 화면, 설정, 키 바꾸기, 저장, 멈춤, 이어하기 (MENU OK)
- `perf_test` 마당마다, 그리고 범종 요괴와 싸우는 동안 게임 코드가 한 프레임에 쓰는 시간 (PERF OK)

화면을 찍어 볼 때는 `tests/screenshot.gd` 머리의 사용법을 본다.

## 저장 위치

`user://` 아래 `save.json` (이어하기), `settings.json` (설정과 키), `achievements.json` (스팀 없이 깬 업적).
Windows 는 `%APPDATA%\Cheonggeom`, Linux 는 `~/.local/share/Cheonggeom`.

## 스팀

- GodotSteam (GDExtension)을 넣으면 `SteamManager` 가 저절로 붙어 업적을 올리고, 오버레이가 열리면 멈춘다.
  없으면 업적은 로컬 파일에만 적히고 게임은 그대로 돈다.
- 업적 API 이름은 `scripts/autoload/steam_manager.gd` 의 `ACHIEVEMENTS` 와 같게 스팀웍스에 만든다.
- 내보내기는 `export_presets.cfg` 의 Windows Desktop, Linux. 맵 글자 파일과 글꼴 라이선스는 넣고 tests, tools 는 뺀다.

## 에셋과 라이선스

- 그림과 효과음은 모두 `tools/` 의 스크립트로 만든 것이다. 바깥 에셋은 쓰지 않았다.
- 글꼴은 갈무리 (Galmuri11, Lee Minseo), SIL Open Font License 1.1. 원문은 `assets/fonts/OFL.txt`.
  게임에 넣어 팔 수 있고, 글꼴 파일만 따로 팔 수는 없다.
