extends TestCase
## 고급 정예의 스킬 4개 (docs/skills.md 4번)

const CONFIG: BattleConfig = preload("res://data/battle.tres")
const MARTIN: UnitData = preload("res://data/units/martin.tres")
const NICOLE: UnitData = preload("res://data/units/nicole.tres")
const EDWIN: UnitData = preload("res://data/units/edwin.tres")
const BASTIAN: UnitData = preload("res://data/units/bastian.tres")
const SLASHER: UnitData = preload("res://data/units/slasher.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
## 성벽 안쪽의 빈 곳
const INSIDE: Vector2 = Vector2(800.0, 700.0)


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


## 오래 버티는 유닛. speed가 0이면 제자리에 있는다
func _tough(origin: UnitData, speed: float = 0.0) -> UnitData:
	var unit: UnitData = origin.duplicate()
	unit.stats = origin.stats.duplicate()
	unit.stats.max_hp = 100000.0
	unit.stats.move_speed = speed
	return unit


## 마나가 가득 찬 유닛을 놓는다.
func _ready_unit(sim: BattleSim, data: UnitData, spot: Vector2) -> BattleUnit:
	var unit: BattleUnit = sim._add_unit(_tough(data), false, spot)
	unit.mana = unit.data.mana_max
	return unit


## 이만큼 싸우는 동안 uid가 스킬로 맞힌 순간들 (step 번호)
func _skill_hits(sim: BattleSim, unit: BattleUnit, seconds: float) -> Array[int]:
	var ticks: Array[int] = []
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()
		for event: Dictionary in sim.events:
			if event["type"] == &"attack" and event["from"] == unit.uid and event["skill"] == unit.data.mana_skill:
				ticks.append(i)
	return ticks


func test_each_type_has_its_skill() -> void:
	for pair: Array in [[MARTIN, &"deep_stab"], [NICOLE, &"rapid_shots"], [EDWIN, &"full_draw"], [BASTIAN, &"taunt"]]:
		var unit: UnitData = pair[0]
		check(unit.mana_skill != null and unit.mana_skill.id == pair[1], "%s: %s" % [unit.display_name, pair[1]])
		var swings: int = ceili(unit.mana_max / CONFIG.mana_per_attack)
		check(swings >= 4 and swings <= 5, "%s: 평타 4~5번에 스킬 한 번 (%d)" % [unit.display_name, swings])


func test_deep_stab_ignores_most_armor() -> void:
	var plain: SkillData = MARTIN.mana_skill.duplicate()
	plain.armor_ignore = 0.0
	var gain_hard: float = DamageCalc.physical(MARTIN, SKELETON, MARTIN.mana_skill) / DamageCalc.physical(MARTIN, SKELETON, plain)
	check(gain_hard > 1.3, "단단한 해골에게 훨씬 세짐 (%.2f배)" % gain_hard)
	var bare: UnitData = _tough(SLASHER)
	bare.stats.armor = -50.0
	check(is_equal_approx(DamageCalc.physical(MARTIN, bare, MARTIN.mana_skill), DamageCalc.physical(MARTIN, bare, plain)), "깎을 방어력이 없으면 그대로")


func test_deep_stab_gathers_and_stands_still() -> void:
	var sim: BattleSim = _sim()
	var martin: BattleUnit = _ready_unit(sim, MARTIN, INSIDE)
	martin.data.stats.move_speed = MARTIN.stats.move_speed
	# 스킬은 닿지만 평타는 닿지 않는 거리라, 찌른 뒤에 다가가야 한다
	var foe: BattleUnit = sim._add_unit(_tough(SKELETON), true, INSIDE)
	foe.position.y -= MARTIN.body_radius + SKELETON.body_radius + (MARTIN.mana_skill.attack_range + MARTIN.skills[0].attack_range) / 2.0
	foe.data.behavior = null
	foe.data.skills = []
	foe.cooldowns = []
	var skill: SkillData = MARTIN.mana_skill
	var ticks: Array[int] = _skill_hits(sim, martin, skill.aim_time + 0.1)
	check(ticks == [roundi(skill.aim_time / BattleSim.TICK)], "기를 모은 뒤에 한 번 찌름 (%s)" % str(ticks))
	var spot: Vector2 = martin.position
	_skill_hits(sim, martin, skill.rest_time - 0.2)
	check(martin.position == spot and not martin.is_walking, "찌른 뒤에는 자세를 거둘 때까지 서 있음")
	_skill_hits(sim, martin, 0.5)
	check(martin.position != spot or martin.is_walking, "그 뒤에는 다시 다가감")


func test_rapid_shots_come_one_after_another() -> void:
	var sim: BattleSim = _sim()
	var nicole: BattleUnit = _ready_unit(sim, NICOLE, INSIDE)
	sim._add_unit(_tough(SKELETON), true, INSIDE + Vector2(0.0, -200.0))
	var ticks: Array[int] = _skill_hits(sim, nicole, 2.0)
	var gap: int = roundi(NICOLE.mana_skill.shot_gap / BattleSim.TICK)
	check(ticks.size() == NICOLE.mana_skill.shots, "정한 수만큼 쏨 (%d)" % ticks.size())
	check(ticks.size() == 2 and ticks[1] - ticks[0] == gap, "사이를 두고 이어서 쏨 (%s)" % str(ticks))
	check(ticks[0] >= roundi(NICOLE.mana_skill.aim_time / BattleSim.TICK) and NICOLE.mana_skill.aim_time == 0.8, "조준한 뒤에 쏨")
	check(nicole.shots_left == 0, "다 쏘면 끝")


func test_rapid_shots_move_on_when_the_target_dies() -> void:
	var sim: BattleSim = _sim()
	var nicole: BattleUnit = _ready_unit(sim, NICOLE, INSIDE)
	var weak: UnitData = _tough(SKELETON)
	weak.stats.max_hp = 1.0
	sim._add_unit(weak, true, INSIDE + Vector2(0.0, -100.0))
	var other: BattleUnit = sim._add_unit(_tough(SKELETON), true, INSIDE + Vector2(60.0, -300.0))
	_skill_hits(sim, nicole, 1.8)
	check(nicole.kills == 1 and other.hp < other.data.stats.max_hp, "쏘던 적이 죽으면 남은 화살은 다른 적에게")


func test_full_draw_reaches_farther() -> void:
	var sim: BattleSim = _sim()
	var edwin: BattleUnit = _ready_unit(sim, EDWIN, INSIDE)
	edwin.mana = 0.0
	var foe: BattleUnit = sim._add_unit(_tough(SKELETON), true, INSIDE + Vector2(-650.0, 0.0))
	check(edwin.distance_to(foe) > EDWIN.skills[0].attack_range and _skill_hits(sim, edwin, 1.0).is_empty(), "평타로는 닿지 않음")
	edwin.mana = edwin.data.mana_max
	var ticks: Array[int] = _skill_hits(sim, edwin, 2.5)
	check(ticks.size() == 1 and ticks[0] >= roundi(EDWIN.mana_skill.aim_time / BattleSim.TICK), "힘을 모은 뒤에 쏘고, 힘껏 당기면 닿음 (%s)" % str(ticks))


func test_taunt_pulls_even_golems_for_a_while() -> void:
	var sim: BattleSim = _sim()
	var bastian: BattleUnit = _ready_unit(sim, BASTIAN, INSIDE)
	var golem: BattleUnit = sim._add_unit(_tough(GOLEM, 40.0), true, INSIDE + Vector2(-150.0, 0.0))
	var far: BattleUnit = sim._add_unit(_tough(SKELETON), true, INSIDE + Vector2(-500.0, 0.0))
	sim.step()
	check(bastian.mana < bastian.data.mana_max and sim.events.any(func(event: Dictionary) -> bool: return event["type"] == &"skill" and event["uid"] == bastian.uid), "주변에 적이 있으면 바로 도발함")
	check(golem.has_effect(StatusEffects.TAUNT) and not far.has_effect(StatusEffects.TAUNT), "사거리 안의 적만 걸림")
	check(bastian.damage_dealt == 0.0, "도발은 피해를 주지 않음")
	sim.step()
	check(golem.target_uid == bastian.uid, "골렘도 도발한 유닛을 노림")
	for i: int in roundi(BASTIAN.mana_skill.taunt_time / BattleSim.TICK):
		bastian.mana = 0.0
		sim.step()
	check(not golem.has_effect(StatusEffects.TAUNT), "시간이 지나면 풀림")
	var before: float = sim._keep_distance(golem)
	for i: int in 40:
		bastian.mana = 0.0
		sim.step()
	check(sim._keep_distance(golem) < before - 20.0, "풀리면 다시 왕의 건물로 감")


## 방패를 치고 포효하는 동안은 걷지도 때리지도 않는다
func test_taunter_stands_still_while_roaring() -> void:
	var sim: BattleSim = _sim()
	var bastian: BattleUnit = _ready_unit(sim, BASTIAN, INSIDE)
	bastian.data.stats.move_speed = BASTIAN.stats.move_speed
	# 도발은 닿지만 걸어가야 때릴 수 있는 거리
	var foe: BattleUnit = sim._add_unit(_tough(SKELETON), true, INSIDE + Vector2(0.0, -150.0))
	foe.data.stats.move_speed = 0.0
	var skill: SkillData = BASTIAN.mana_skill
	for i: int in roundi(skill.rest_time / BattleSim.TICK):
		sim.step()
	check(bastian.position == INSIDE and bastian.damage_dealt == 0.0 and foe.has_effect(StatusEffects.TAUNT), "2초 동안 제자리에 섬")
	sim.step()
	check(bastian.position != INSIDE, "끝나면 다시 걸어감")
	var near: BattleUnit = _ready_unit(sim, BASTIAN, INSIDE + Vector2(300.0, 0.0))
	sim._add_unit(_tough(SKELETON), true, near.position + Vector2(0.0, -50.0))
	var waited: int = 0
	while near.damage_dealt == 0.0 and waited < 100:
		sim.step()
		waited += 1
	check_near(waited * BattleSim.TICK, skill.cooldown, BattleSim.TICK * 1.5, "방패를 다시 들고 나서 다음 평타를 침")
	check(absf(TauntView.time_of(TauntView.SHEET.data["skill"]["times"].size()) - skill.rest_time) < 0.05, "서 있는 시간이 그림의 길이와 같음")


func test_taunt_waits_and_ends_with_the_taunter() -> void:
	var sim: BattleSim = _sim()
	var bastian: BattleUnit = _ready_unit(sim, BASTIAN, INSIDE)
	sim.step()
	check(bastian.is_skill_ready(), "주변에 적이 없으면 마나를 쓰지 않고 기다림")
	var foe: BattleUnit = sim._add_unit(_tough(SKELETON), true, INSIDE + Vector2(0.0, -60.0))
	sim.step()
	check(sim._taunter_of(foe) == bastian and foe.blocked_by == 0, "도발에 걸리면 저지 수를 차지하지 않음")
	bastian.hp = 0.0
	check(sim._taunter_of(foe) == null, "도발한 유닛이 죽으면 풀림")


func test_taunt_does_not_cross_the_wall() -> void:
	var sim: BattleSim = _sim()
	var line: float = sim._wall_front()
	var bastian: BattleUnit = _ready_unit(sim, BASTIAN, Vector2(200.0, line + 80.0))
	var foe: BattleUnit = sim._add_unit(_tough(SKELETON), true, Vector2(200.0, line - 5.0))
	check(sim._is_inside(bastian.position) != sim._is_inside(foe.position), "성벽을 사이에 둠")
	check(bastian.distance_to(foe) <= BASTIAN.mana_skill.attack_range, "거리는 닿음")
	sim.step()
	check(bastian.is_skill_ready() and not foe.has_effect(StatusEffects.TAUNT), "멀쩡한 성벽 건너편의 적은 걸리지 않음")
