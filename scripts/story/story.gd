extends StoryPlayer
## 청검의 이야기. Game.story_part 가 "prologue" 면 처음 이야기, "epilogue" 면 끝 이야기.
## 눈이 보이던 때와 정수를 마신 뒤는 천연색 그림으로, 눈먼 동안은 소리로만 보이는 먹선 무대로 보여 준다.
## 끝나면(건너뛰어도) Game.on_story_finished 로 알린다.

const PALACE_FEET := 172.0
const BATTLE_FEET := 160.0
const VILLAGE_FEET := 170.0
const INK_FEET := InkShot.GROUND_Y

var part := "prologue"


func _ready() -> void:
	super()
	part = Game.story_part
	_run.call_deferred()


func _run() -> void:
	if part == "epilogue":
		await epilogue()
	else:
		await prologue()
	set_process_unhandled_input(false)
	Game.on_story_finished(part)


# ================================================================ 처음 이야기

func prologue() -> void:
	await _palace_order()
	await _night_battle()
	await _alone_training()
	await _old_man_on_the_road()


## 궁궐: 무과에 급제해 내금위장이 된 검객이 왕명을 받는다
func _palace_order() -> void:
	sight("palace", 160.0)
	for spot in [[262.0, 1], [286.0, 1], [394.0, -1], [418.0, -1]]:
		actor("guard", spot[0], PALACE_FEET, spot[1])
	var captain := actor("captain", 316.0, PALACE_FEET, 1, "attention")
	var king := actor("king", 354.0, PALACE_FEET, -1)
	bed("wind_loop", -24.0)
	pan(320.0, 6.0, false)
	await fade(0.0, 1.6)
	await narrate("무과에 급제한 그는 내금위에 들어 왕을 지켰다.")
	await until(func() -> bool: return not panning())
	await narrate("왕에게는 가장 충실한 검객이었고, 동료들에게는 가장 믿음직한 대장이었다.")
	king.play("command")
	await say("왕", "요괴들이 백성을 해친다 하니, 내금위가 가서 소탕하라.")
	captain.play("bow")
	sfx("step_quiet", -8.0)
	await say("대장", "명을 받들겠사옵니다.")
	king.play("stand")
	await wait(0.5)
	await fade(1.0, 1.2)


## 밤 산길: 요괴를 베다가 눈을 잃는다
func _night_battle() -> void:
	sight("battle", 200.0)
	bed("wind_loop", -20.0)
	bed("fire_crackle", -18.0)
	actor("guard", 96.0, BATTLE_FEET, 1, "torch")
	var g2 := actor("guard", 130.0, BATTLE_FEET, 1, "fight")
	actor("guard", 156.0, BATTLE_FEET, 1, "fight")
	var captain := actor("captain", 204.0, BATTLE_FEET, 1, "ready")
	var dok := actor("dokkaebi", 380.0, BATTLE_FEET, -1, "walk")
	var wraith := actor("wraith", 300.0, BATTLE_FEET - 6.0, -1, "idle")
	wraith.fade = 0.0
	await fade(0.0, 1.2)
	sfx("dokkaebi_roar", -6.0)
	await walk(dok, 254.0, 46.0, "walk", "windup")
	sfx("sword_draw", -4.0)
	captain.play("slash", true)
	await wait(0.16)
	sfx("slash_1", -2.0)
	flash(Color.WHITE, 0.55)
	shake(3.0)
	dok.play("hurt", true)
	await wait(0.3)
	dok.play("die", true)
	sfx("enemy_die", -4.0)
	await wait(0.8)
	# 창귀가 옆에서 덮친다
	wraith.fade_speed = 6.0
	wraith.fade_to = 1.0
	sfx("wraith_wail", -4.0)
	wraith.play("attack", true)
	await walk(wraith, 222.0, 260.0, "attack", "attack")
	sfx("hit_flesh", 0.0)
	flash(Color("ff3a24"), 0.9, 1.4)
	shake(6.0)
	captain.play("hurt", true)
	wraith.fade_speed = 2.0
	wraith.fade_to = 0.0
	await wait(0.6)
	captain.play("clutch")
	sfx("tinnitus", -6.0)
	g2.play("shout")
	await say("군사", "대장님!")
	await fade(1.0, 0.9)
	await narrate("그날 밤, 그는 두 눈을 잃었다.", true)


## 대숲: 홀로 검을 갈며 소리로 보는 법을 익힌다
func _alone_training() -> void:
	ink("bamboo", 20, 160.0)
	var hero := actor("swordsman", 160.0, INK_FEET, 1, "stand")
	hero.make_ink(SoundVision.COL_P1, 0.38)
	await fade(0.0, 1.0)
	await narrate("그는 내금위를 떠났다.")
	await _tap(hero, 12.0)
	await wait(1.2)
	await narrate("요괴에게 갚아 주리라. 그 마음 하나로 홀로 검을 갈았다.")
	for i in 3:
		hero.play("attack", true)
		sfx("slash_2" if i % 2 else "slash_1", -6.0)
		ink_shot.sound(hero.position + Vector2(18.0, -12.0), 6.0 + i * 2.0)
		await wait(0.55)
	hero.play("stand")
	await _tap(hero, 20.0)
	await wait(0.8)
	await narrate("이윽고 소리만으로\n모든 것이 선 자리를 알게 되었다.")
	await fade(1.0, 1.0)


## 길 위: 노인을 만나 대왕 요괴와 정수 이야기를 듣는다
func _old_man_on_the_road() -> void:
	ink("village", 30, 160.0)
	var hero := actor("swordsman", 30.0, INK_FEET, 1, "walk")
	hero.make_ink(SoundVision.COL_P1, 0.38)
	var elder := actor("elder_ink", 244.0, INK_FEET, -1, "stand")
	elder.make_ink(SoundVision.COL_ENV, 0.0)
	await fade(0.0, 1.0)
	hero.walk_to(190.0, 26.0)
	while hero.moving and not skipping:
		await _tap(hero, 9.0, false)
		await wait(1.0)
	await narrate("어느 날, 길을 걷던 그는 한 노인과 마주쳤다.")
	await _voice(elder, "talk", "젊은이가 벌써 실명이라니.. 안타깝구먼..")
	await _voice(elder, "talk", "자네. 시력을 되찾고 싶나?")
	await _voice(elder, "talk2", "시력을 되찾고 싶으면 대왕 요괴를 잡아 요괴 몸 속에 있는 *정수*를 마시면 된다네.")
	await _voice(elder, "talk", "어때. 한번 해볼텐가?")
	sfx("sheath", -8.0)
	await wait(0.8)
	elder.set_face(1)
	await _voice(elder, "point", "놈은 저 고개 너머 마을에 있다네.")
	elder.play("stand")
	await wait(0.6)
	hero.walk_to(500.0, 28.0)
	pan(320.0, 6.0, false)
	for i in 4:
		await _tap(hero, 10.0, false)
		await wait(1.1)
	await fade(1.0, 1.4)


## 지팡이로 땅을 두드린다
func _tap(hero: StoryActor, radius: float, stop := true) -> void:
	if stop:
		hero.play("tap", true)
	sfx("staff_tap", -2.0, randf_range(0.97, 1.03))
	ink_shot.sound(hero.position + Vector2(8.0 * (-1.0 if hero.flip_h else 1.0), -2.0), radius)
	if stop:
		await wait(0.3)
		hero.play("stand")


## 목소리가 퍼지며 말하는 이가 드러난다
func _voice(who: StoryActor, anim_name: String, text: String) -> void:
	who.play(anim_name)
	ink_shot.sound(who.position + Vector2(0.0, -40.0), 7.0, SoundVision.Ch.ENV, 0.9)
	await say("노인", text)


# ================================================================ 끝 이야기

func epilogue() -> void:
	await _eyes_open()
	await _the_day_before()
	await _that_evening()
	await _old_man_laughs()
	await _by_the_king()


## 정수를 마시자 눈이 뜨인다. 눈앞에 쓰러진 것은 요괴가 아니었다.
func _eyes_open() -> void:
	cover(Color.WHITE)
	sight("village_dawn", 224.0)
	_bodies()
	var hero := actor("hero", 214.0, VILLAGE_FEET, 1, "drink")
	bed("wind_loop", -22.0)
	await fade(0.0, 2.6, Color.WHITE)
	await wait(0.6)
	hero.play("head_down")
	await wait(1.0)
	hero.play("open")
	sfx("chime", -10.0, 0.8)
	await wait(1.2)
	hero.play("look")
	await pan(130.0, 3.0)
	await narrate("눈앞에 쓰러져 있는 것은 요괴가 아니었다.")
	await narrate("내금위의 동료들이었다.")
	hero.play("open")
	await pan(288.0, 3.4)
	await walk(hero, 240.0, 22.0, "walk", "open")
	await say("검객", "전하……?")
	await narrate("대왕 요괴는, 전투 갑옷을 입은 왕이었다.")
	await fade(1.0, 1.4)


## 마을 마당에 쓰러진 사람들 (내금위 다섯과 갑옷 입은 왕)
func _bodies() -> void:
	for b in [[92.0, "dead_up", 1], [150.0, "dead_down", -1], [322.0, "dead_still", -1], [372.0, "dead_up", -1],
			[414.0, "dead_down", 1]]:
		actor("guard", b[0], VILLAGE_FEET + 1.0, b[2], b[1])
	actor("king_armor", 272.0, VILLAGE_FEET + 1.0, -1, "dead")


## 그날, 궁궐: 대왕 요괴가 나타났다는 첩보에 왕이 몸소 나선다
func _the_day_before() -> void:
	sight("palace", 320.0)
	await sepia(1.0)
	for spot in [[262.0, 1], [286.0, 1], [394.0, -1], [418.0, -1]]:
		actor("guard", spot[0], PALACE_FEET, spot[1])
	actor("guard", 318.0, PALACE_FEET, 1, "bow")
	var king := actor("king", 354.0, PALACE_FEET, -1)
	await fade(0.0, 1.2)
	await narrate("그날, 마을에 대왕 요괴가 나타났다는 첩보가 들어왔다.")
	king.play("command")
	await say("왕", "내 직접 가겠다. 내금위는 나를 따르라.")
	await fade(1.0, 1.0)


## 그날 해 질 녘, 마을: 요괴 대신 검객이 서 있었다
func _that_evening() -> void:
	sight("village_dusk", 160.0)
	bed("wind_loop", -22.0)
	var hero := actor("hero", 336.0, VILLAGE_FEET, -1, "stand")
	var king := actor("king_armor", 20.0, VILLAGE_FEET, 1, "walk")
	var guards: Array[StoryActor] = []
	for x in [-14.0, -40.0, -64.0]:
		guards.append(actor("guard", x, VILLAGE_FEET, 1, "torch_walk"))
	await fade(0.0, 1.0)
	king.walk_to(206.0, 26.0)
	for i in guards.size():
		guards[i].walk_to(172.0 - i * 26.0, 26.0, "torch_walk", "torch")
	await narrate("요괴는 어디에도 없었다.")
	await until(func() -> bool: return not king.moving)
	await pan(250.0, 2.4)
	await narrate("그곳에는 왕이 가장 아끼던 검객이자, 내금위가 가장 믿던 대장이 서 있었다.")
	guards[0].play("plead")
	await say("군사", "대장님! 저희입니다!")
	king.play("gesture")
	await say("왕", "칼을 거두어라. 나다.")
	await narrate("그는 믿지 않았다.")
	hero.play("draw")
	sfx("iaido", -2.0)
	flash(Color.WHITE, 1.0, 3.0)
	shake(5.0)
	await wait(0.3)
	cover()
	for s in [["clang_parry", 0.5], ["slash_1", 0.7], ["clang_block", 0.4], ["clang_kill", 1.4]]:
		sfx(s[0], -4.0)
		await wait(s[1])
	await sepia(0.0)


## 다시 새벽: 노인이 웃으며 나타나 둔갑을 푼다
func _old_man_laughs() -> void:
	sight("village_dawn", 200.0)
	bed("wind_loop", -22.0)
	_bodies()
	var hero := actor("hero", 240.0, VILLAGE_FEET, 1, "open")
	var elder := actor("elder", 128.0, VILLAGE_FEET, 1, "stand")
	elder.fade = 0.0
	await fade(0.0, 1.0)
	await wait(0.6)
	sfx("dokkaebi_laugh", -10.0, 0.7)
	elder.fade_speed = 1.5
	elder.fade_to = 1.0
	elder.play("laugh")
	await wait(0.8)
	hero.set_face(-1)
	hero.play("look")
	await say("노인", "눈을 뜨니 좀 보이는가.")
	elder.play("talk")
	await say("노인", "고맙네, 젊은이. 내 손으로는 못 할 일이었지.")
	# 둔갑을 푼다
	sfx("fox_yip", -2.0, 0.6)
	sfx("purify", -4.0)
	flash(Color("d9c8ff"), 1.0, 1.6)
	shake(4.0)
	elder.fade = 0.0
	elder.fade_speed = 0.0
	var fox := actor("daewang_true", 120.0, VILLAGE_FEET + 2.0, 1, "emerge")
	var motes := StoryMotes.new()
	world.add_child(motes)
	motes.burst(Rect2(96.0, 90.0, 48.0, 80.0), 40, Color("e9dcff"), 30.0, 1.4)
	await wait(0.5)
	fox.play("stand")
	await wait(0.6)
	fox.play("laugh")
	sfx("dokkaebi_laugh", -2.0, 0.55)
	await narrate("대왕 요괴는, 노인이 둔갑한 것이었다.")
	# 흩어져 사라진다
	sfx("wraith_moan", -8.0, 0.7)
	fox.fade_speed = 0.7
	fox.fade_to = 0.0
	for i in 6:
		motes.burst(Rect2(70.0, 20.0, 100.0, 150.0), 24, Color("e9dcff"), 26.0, 1.8)
		await wait(0.25)
	await wait(1.0)
	hero.set_face(1)
	hero.play("open")


## 왕의 곁에서
func _by_the_king() -> void:
	var hero: StoryActor = null
	for c in world.get_children():
		if c is StoryActor and (c as StoryActor).kind == "hero":
			hero = c
	if hero:
		await pan(288.0, 2.0)
		await walk(hero, 252.0, 18.0, "walk", "bow")
	await say("검객", "전하… 소신이… 무슨 짓을……")
	await wait(1.2)
	if hero:
		hero.play("blade")
	sfx("sword_draw", -10.0, 0.9)
	await wait(1.4)
	cover()
	await wait(1.6)
	await narrate("검객은 왕의 곁에서 자결하였다.", true)
	await wait(0.8)
