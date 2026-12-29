extends TestCase
## 유닛의 능력치 보이기 (이슈 #81)

const WARRIOR: UnitData = preload("res://data/units/warrior.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
const RANGED: UnitData = preload("res://data/units/ranged.tres")
const SWORD: ItemData = preload("res://data/items/sword.tres")
const RULES: StatusRules = preload("res://data/status.tres")


func test_text_has_every_stat() -> void:
	var text: String = UnitInfo.text_of(WARRIOR)
	for part: String in ["전사 (정예)", "체력 %d" % WARRIOR.stats.max_hp, "AD %d" % WARRIOR.stats.ad, "AP 0", "방어력 %d" % WARRIOR.stats.armor, "마법저항력", "방어관통력", "이동 속도", "초마다", "사거리", "같은 편 피해 +20%"]:
		check(part in text, "%s이(가) 보임" % part)
	check(not "온도 0" in text, "전투 밖에서는 쌓인 상태를 적지 않음")
	check("균열 x2" in UnitInfo.text_of(GOLEM) and "출혈 x0" in UnitInfo.text_of(GOLEM), "적의 몸도 보임")


func test_mana_and_skill_are_shown() -> void:
	check("마나" not in UnitInfo.text_of(WARRIOR), "스킬이 없으면 마나를 적지 않음")
	var unit: UnitData = WARRIOR.duplicate()
	unit.mana_skill = SkillData.new()
	unit.mana_skill.display_name = "깊이 찌르기"
	unit.mana_skill.description = "한 적을 세게 찌름"
	var text: String = UnitInfo.text_of(unit)
	check("마나 100" in text and "[스킬: 깊이 찌르기]" in text and "마나가 가득 차면   사거리 40" in text and "한 적을 세게 찌름" in text, "필요한 마나와 스킬 설명이 보임")
	var fighter: BattleUnit = BattleUnit.new(1, unit, false, Vector2.ZERO)
	fighter.gain_mana(24.0)
	check("마나 24 / 100" in UnitInfo.text_of(unit, fighter, RULES), "전투에서는 지금 마나")


func test_equipment_changes_the_numbers() -> void:
	var armed: UnitData = WARRIOR.with_item(SWORD)
	var text: String = UnitInfo.text_of(armed)
	check("장비: %s" % SWORD.display_name in text and "AD %s" % UnitInfo._number(armed.stats.ad) in text, "장비와 더해진 능력치가 보임")


func test_fighter_shows_hp_and_status() -> void:
	var fighter: BattleUnit = BattleUnit.new(1, GOLEM, true, Vector2.ZERO)
	fighter.hp = 99.2
	fighter.status[Combat.Status.CRACK] = 37.0
	fighter.status[Combat.Status.SHOCK] = 12.0
	var text: String = UnitInfo.text_of(GOLEM, fighter, RULES)
	check("체력 100 / %d" % GOLEM.stats.max_hp in text, "지금 체력")
	check("균열 37" in text and "충격 12 / %d" % RULES.stun_limit in text, "쌓인 상태")


func test_click_picks_a_unit_in_battle() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var view: BattleView = (load("res://scenes/battlefield/battle_view.tscn") as PackedScene).instantiate()
	tree.root.add_child(view)
	var zone: Zone = Zone.new()
	zone.kind = Combat.ZoneKind.GATE
	zone.rect = Rect2(Field.GATE_X - 200.0, Field.WALL_Y - 200.0, 400.0, 80.0)
	zone.add(RANGED)
	zone.add(WARRIOR)
	view.start([zone], SampleBattle.wave(), 1)
	view.speed = 0.0
	check(not view.unit_info.visible, "처음에는 창이 없음")
	var unit: BattleUnit = view.sim.units[1]
	view.pick(view.unit_at(view._spot(unit, 1.0)))
	check(view.picked == unit and view.unit_info.visible and unit.data.display_name in view.unit_info.label.text, "누른 유닛의 능력치가 보임")
	for x: float in [100.0, Field.SIZE.x - 100.0]:
		unit.position.x = x - FieldSpot.OFFSET.x
		view._previous.clear()
		view.pick(null)
		view.pick(unit)
		check((view.unit_info.get_rect().get_center().x > view.get_viewport_rect().size.x / 2.0) == (x == 100.0), "창은 누른 유닛의 반대쪽에 뜸")
	unit.hp = 0.0
	view.speed = 1.0
	view._process(0.0)
	check(view.picked == null and not view.unit_info.visible, "쓰러지면 창이 닫힘")
	view.pick(view.sim.units[0])
	view.pick(view.unit_at(Vector2(-5000.0, 0.0)))
	check(not view.unit_info.visible, "빈 곳을 누르면 닫힘")
	view.queue_free()


func test_chip_shows_the_same_text() -> void:
	var chip: UnitChip = UnitChip.new(WARRIOR, null)
	check(chip.tooltip_text == UnitInfo.text_of(WARRIOR), "배치 화면에서 마우스를 올리면 같은 내용")
	chip.free()


func test_soldier_shows_level_and_hp() -> void:
	var soldier: Soldier = Soldier.new(RANGED, 1, load("res://data/growth.tres"))
	soldier.level = 3
	soldier.hp = 20.0
	soldier.experience = 40.0
	var text: String = UnitInfo.text_of(soldier.unit, null, null, soldier)
	check("레벨 3   잠재력 1" in text and "체력 20 / %d" % RANGED.stats.max_hp in text and "경험치 40 / " in text, "레벨, 잠재력, 경험치, 지금 체력")
	check(not "레벨" in UnitInfo.text_of(RANGED), "적처럼 레벨이 없으면 적지 않음")


func test_colors_do_not_change_the_words() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var info: UnitInfo = (load("res://ui/unit_info.tscn") as PackedScene).instantiate()
	tree.root.add_child(info)
	info.label.text = UnitInfo.styled(UnitInfo.text_of(WARRIOR))
	# 아이콘은 빈칸 하나로 세므로 빈칸을 빼고 견준다
	check(info.label.get_parsed_text().replace(" ", "") == UnitInfo.text_of(WARRIOR).replace(" ", ""), "색과 아이콘을 넣어도 글은 그대로")
	info.queue_free()


func test_places_are_shown() -> void:
	var text: String = UnitInfo.text_of(WARRIOR)
	check("때리는 곳: 지상\n성벽 위에 서면: 지상  성벽 위" in text and not "있는 곳" in text, "근접은 성벽 위에 섰을 때도 적음")
	check("때리는 곳: 건물" in UnitInfo.text_of(GOLEM) and "때리는 곳: 지상  성벽 위  공중" in UnitInfo.text_of(RANGED), "골렘은 건물만, 원거리는 공중도")
	var fighter: BattleUnit = BattleUnit.new(1, WARRIOR, false, Vector2.ZERO)
	fighter.place = Combat.Place.WALL
	text = UnitInfo.text_of(WARRIOR, fighter, RULES)
	check("있는 곳: 성벽 위\n때리는 곳: 지상  성벽 위" in text and not "성벽 위에 서면" in text, "전투에서는 지금 있는 곳과 지금 때릴 수 있는 곳")
	check(UnitInfo.styled(text).count("[img") == 3, "곳마다 아이콘이 붙음")
	var bird: UnitData = GOLEM.duplicate()
	bird.place = Combat.Place.AIR
	check("있는 곳: 공중" in UnitInfo.text_of(bird), "나는 유닛은 싸우기 전에도 적음")


func test_shows_how_many_it_can_block() -> void:
	check("막을 수 있는 수 %d" % WARRIOR.block in UnitInfo.text_of(WARRIOR) and "막" not in UnitInfo.text_of(RANGED), "근접만 막는 수가 보임")
	var fighter: BattleUnit = BattleUnit.new(1, WARRIOR, false, Vector2.ZERO)
	fighter.blocking = 1
	check("막는 중 1 / %d" % WARRIOR.block in UnitInfo.text_of(WARRIOR, fighter, RULES), "전투에서는 지금 막는 수")
	var boss: UnitData = UnitData.new()
	boss.block_cost = 4
	check("막으려면 4 필요" in UnitInfo.text_of(boss), "보스는 막는 데 필요한 수")


func test_blunt_shows_its_stun_chance() -> void:
	check("기절 10%" in UnitInfo.text_of(WARRIOR) and "충격 +" not in UnitInfo.text_of(WARRIOR), "타격은 쌓이는 충격 대신 기절 확률이 보임")
