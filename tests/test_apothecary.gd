extends TestCase
## 약제사의 물약 (이슈 #331, docs/skills.md 5번)

const HEALER: UnitData = preload("res://data/units/apothecary.tres")
const DONAT: UnitData = preload("res://data/units/donat.tres")
const SLASHER: UnitData = preload("res://data/units/slasher.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const CONFIG: BattleConfig = preload("res://data/battle.tres")
## 성벽 안쪽의 빈 곳
const INSIDE: Vector2 = Vector2(800.0, 1300.0)
const GREEN: SkillData = preload("res://data/skills/green_potion.tres")


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


## 제자리에 서서 때리지 않는 유닛. lost: 이번 전투에서 잃은 체력
func _stander(sim: BattleSim, offset: Vector2, lost: float = 0.0, is_enemy: bool = false, max_hp: float = 1000.0) -> BattleUnit:
	var data: UnitData = (SKELETON if is_enemy else SLASHER).duplicate()
	data.stats = data.stats.duplicate()
	data.stats.max_hp = max_hp
	data.stats.move_speed = 0.0
	data.skills = []
	var unit: BattleUnit = sim._add_unit(data, is_enemy, INSIDE + offset)
	unit.hp -= lost
	return unit


## 마나가 가득 찬 약제사
func _healer(sim: BattleSim) -> BattleUnit:
	var unit: BattleUnit = sim._add_unit(HEALER, false, INSIDE)
	unit.mana = HEALER.mana_max
	return unit


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()


## 물약이 터질 때까지 돌리고, 걸린 시간을 돌려준다. 터지지 않으면 -1
func _until_burst(sim: BattleSim) -> float:
	for i: int in 100:
		sim.step()
		if sim.events.any(func(event: Dictionary) -> bool: return event["type"] == &"burst"):
			return (i + 1) * BattleSim.TICK
	return -1.0


func test_data() -> void:
	var cure: CureData = GREEN.cure
	check(HEALER.grade == Combat.Grade.RARE and HEALER.is_mage() and HEALER.combat_type == null, "희귀이고 마법사로 셈")
	for stat: String in ["max_hp", "move_speed", "ap", "ad", "armor", "magic_resist"]:
		check(HEALER.stats.get(stat) == DONAT.stats.get(stat), "%s이 도나트와 같음" % stat)
	check([cure.time, cure.heal_rate, cure.toughness, GREEN.radius] == [4.0, 0.02, 0.15, 54.0], "docs/skills.md의 숫자")
	var swings: int = ceili(HEALER.mana_max / CONFIG.mana_per_attack)
	check(swings in [4, 5], "평타 4~5번에 한 번")


func test_basic_attack_hits_an_area() -> void:
	var sim: BattleSim = _sim()
	var healer: BattleUnit = sim._add_unit(HEALER, false, INSIDE)
	var foes: Array[BattleUnit] = []
	for x: float in [0.0, 38.0, 90.0]:
		foes.append(_stander(sim, Vector2(x, -200.0), 0.0, true))
	_run(sim, 1.0)
	var damage: float = DamageCalc.magic(HEALER, foes[0].data, HEALER.skills[0])
	check_near(foes[0].data.stats.max_hp - foes[0].hp, damage, 0.01, "노린 적이 한 번 맞음")
	check_near(foes[1].data.stats.max_hp - foes[1].hp, damage, 0.01, "둘레의 적도 똑같이 맞음")
	check(foes[2].hp == foes[2].data.stats.max_hp, "범위 밖은 맞지 않음")
	check(healer.mana > 0.0, "마나가 참")


func test_heals_little_by_little() -> void:
	var sim: BattleSim = _sim()
	var healer: BattleUnit = _healer(sim)
	var ally: BattleUnit = _stander(sim, Vector2(200.0, 0.0), 500.0)
	sim.step()
	check(healer.mana == 0.0 and healer.brew == GREEN and sim.potions.is_empty(), "먼저 물약을 꺼냄")
	var seconds: float = _until_burst(sim)
	check_near(seconds, 0.9 + 200.0 / GREEN.flight_speed, 0.1, "0.9초 뒤에 던지고, 날아가서 터짐")
	check(sim.events.any(func(event: Dictionary) -> bool: return event["type"] == &"status" and event["name"] == StatusEffects.CURE and event["uid"] == ally.uid), "화면에 알림")
	check(ally.hp > 500.0 and ally.hp < 502.0, "한 번에 차오르지 않음")
	_run(sim, 1.0)
	check_near(ally.hp, 521.0, 0.1, "1초에 최대 체력의 2%")
	_run(sim, 5.0)
	check_near(ally.hp, 580.0, 0.01, "4초 동안 8%")
	check(not ally.has_effect(StatusEffects.CURE) and ally.extra_toughness() == 0.0, "끝나면 내구력도 돌아옴")


func test_not_above_the_start() -> void:
	var sim: BattleSim = _sim()
	_healer(sim)
	var ally: BattleUnit = _stander(sim, Vector2(100.0, 0.0))
	# 다친 채로 전투에 나와 조금 더 다쳤다
	ally.start_with(400.0)
	ally.hp = 370.0
	_run(sim, 7.0)
	check(ally.hp == 400.0, "전투를 시작할 때의 체력까지만")


func test_waits_until_someone_is_hurt() -> void:
	var sim: BattleSim = _sim()
	var healer: BattleUnit = _healer(sim)
	var foe: BattleUnit = _stander(sim, Vector2(0.0, -200.0), 0.0, true)
	var old_wound: BattleUnit = _stander(sim, Vector2(100.0, 0.0))
	old_wound.start_with(300.0)
	var far: BattleUnit = _stander(sim, Vector2(500.0, 0.0), 500.0)
	_run(sim, 4.0)
	check(healer.mana == HEALER.mana_max and healer.brew == null, "전투 전에 다친 아군과 멀리 있는 아군뿐이면 기다림")
	check(foe.hp < foe.data.stats.max_hp and far.hp == 500.0, "기다리는 동안 평타는 침")
	old_wound.hp -= 10.0
	sim.step()
	check(healer.brew == GREEN, "맞으면 바로 꺼냄")


func test_picks_the_lowest_share() -> void:
	var sim: BattleSim = _sim()
	var healer: BattleUnit = _healer(sim)
	_stander(sim, Vector2(-150.0, 0.0), 60.0, false, 100.0)
	var big: BattleUnit = _stander(sim, Vector2(150.0, 0.0), 700.0)
	sim.step()
	check(healer.brew_uid == big.uid, "남은 체력이 많아도 비율이 낮은 아군")


func test_only_those_in_the_burst() -> void:
	var sim: BattleSim = _sim()
	_healer(sim)
	var target: BattleUnit = _stander(sim, Vector2(200.0, 0.0), 500.0)
	var near: BattleUnit = _stander(sim, Vector2(240.0, 0.0), 100.0)
	var late: BattleUnit = _stander(sim, Vector2(200.0, 200.0), 100.0)
	var on_wall: BattleUnit = _stander(sim, Vector2(200.0, 40.0), 100.0)
	on_wall.place = Combat.Place.WALL
	var foe: BattleUnit = _stander(sim, Vector2(200.0, -45.0), 100.0, true)
	_until_burst(sim)
	check(target.has_effect(StatusEffects.CURE) and near.has_effect(StatusEffects.CURE), "범위 안의 아군은 모두 받음")
	check(not on_wall.has_effect(StatusEffects.CURE) and not foe.has_effect(StatusEffects.CURE), "다른 높이의 아군과 적은 받지 않음")
	near.position += Vector2(300.0, 0.0)
	late.position = target.position + Vector2(0.0, 40.0)
	_run(sim, 5.0)
	check_near(near.hp, 980.0, 0.01, "범위를 벗어나도 끝까지 나음")
	check(late.hp == 900.0, "나중에 들어온 아군은 받지 못함")


func test_hit_again_only_restarts_the_time() -> void:
	var sim: BattleSim = _sim()
	var healer: BattleUnit = _healer(sim)
	var ally: BattleUnit = _stander(sim, Vector2(100.0, 0.0), 500.0)
	_until_burst(sim)
	_run(sim, 2.0)
	var before: float = ally.hp
	sim._burst(Potion.new(healer, ally, GREEN))
	check(ally.effects[StatusEffects.CURE] == 4.0 and ally.extra_toughness() == 0.15, "시간만 처음부터, 내구력은 더해지지 않음")
	_run(sim, 6.0)
	check_near(ally.hp, before + 80.0, 0.01, "그때부터 4초 더 나음")


func test_toughness() -> void:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = _stander(sim, Vector2(100.0, 0.0), 500.0)
	var foe: BattleUnit = sim._add_unit(SKELETON, true, INSIDE)
	var full: float = DamageCalc.physical(foe.data, ally.data, foe.data.skills[0])
	sim._burst(Potion.new(ally, ally, GREEN))
	var before: float = ally.hp
	sim._hit(foe, ally, foe.data.skills[0], 1.0, 1.0)
	check_near(before - ally.hp, full * 0.85, 0.01, "받는 피해가 15% 줄어듦")
	ally.data.stats.toughness = 0.55
	check_near(DamageCalc.physical(foe.data, ally.data, foe.data.skills[0], 0.0, ally.extra_toughness()), full * 0.4, 0.01, "모두 더해서 60%까지")
	check_near(DamageCalc.magic(HEALER, ally.data, HEALER.skills[0], ally.extra_toughness()), HEALER.stats.ap * 0.6 * 0.4, 0.01, "마법 피해도 줄어듦")


func test_does_not_raise_the_dead() -> void:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = _stander(sim, Vector2(100.0, 0.0), 500.0)
	sim._burst(Potion.new(ally, ally, GREEN))
	ally.hp = -1.0
	sim.step()
	check(ally not in sim.units, "쓰러질 만큼 맞으면 낫지 않고 쓰러짐")


func test_target_falls_before_the_throw() -> void:
	var sim: BattleSim = _sim()
	var healer: BattleUnit = _healer(sim)
	var first: BattleUnit = _stander(sim, Vector2(100.0, 0.0), 900.0)
	var second: BattleUnit = _stander(sim, Vector2(-200.0, 0.0), 100.0)
	sim.step()
	first.hp = 0.0
	_until_burst(sim)
	check(second.has_effect(StatusEffects.CURE), "다른 아군에게 던짐")
	healer.mana = HEALER.mana_max
	healer.rest_left = 0.0
	second.effects.clear()
	sim.step()
	second.hp = 0.0
	_run(sim, 1.0)
	check(healer.mana == HEALER.mana_max and healer.brew == null and sim.potions.is_empty(), "아무도 없으면 마나를 되돌려 받음")


func test_stands_still_and_heals_itself() -> void:
	var sim: BattleSim = _sim()
	var healer: BattleUnit = _healer(sim)
	var foe: BattleUnit = _stander(sim, Vector2(0.0, -200.0), 0.0, true)
	healer.hp -= 100.0
	_run(sim, 1.6)
	check(foe.hp == foe.data.stats.max_hp and healer.position == INSIDE, "동작이 끝날 때까지 서서 평타를 치지 않음")
	_run(sim, 5.0)
	check_near(healer.hp, 224.0, 0.01, "다친 것이 자기뿐이면 자기 발밑에 던짐")


func test_text_has_no_damage() -> void:
	check(SkillCard.new(GREEN, 100, 300.0).power() == "", "명부에 위력을 적지 않음")
	var text: String = UnitInfo.text_of(HEALER)
	check("[스킬: 초록 물약]\n" in text and "[보라 물약] 마법 x0.6" in text, "능력치 창에도 평타만 위력이 보임")
