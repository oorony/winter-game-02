extends TestCase
## 희귀 물리 정예의 스킬 4개 (docs/skills.md 5번)

const CONFIG: BattleConfig = preload("res://data/battle.tres")
const RULES: StatusRules = preload("res://data/status.tres")
const ALICE: UnitData = preload("res://data/units/alice.tres")
const LIESEL: UnitData = preload("res://data/units/liesel.tres")
const ROWAN: UnitData = preload("res://data/units/rowan.tres")
const ISOLDE: UnitData = preload("res://data/units/isolde.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
## 성벽 안쪽의 빈 곳
const INSIDE: Vector2 = Vector2(800.0, 1300.0)


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


## 제자리에 서서 오래 버티고 때리지 않는 적
func _foe(sim: BattleSim, offset: Vector2, hp: float = 100000.0) -> BattleUnit:
	var data: UnitData = SKELETON.duplicate()
	data.stats = SKELETON.stats.duplicate()
	data.stats.max_hp = hp
	data.stats.move_speed = 0.0
	data.skills = []
	return sim._add_unit(data, true, INSIDE + offset)


## 제자리에 선, 마나가 가득 찬 정예
func _hero(sim: BattleSim, origin: UnitData) -> BattleUnit:
	var data: UnitData = origin.duplicate()
	data.stats = origin.stats.duplicate()
	data.stats.move_speed = 0.0
	var unit: BattleUnit = sim._add_unit(data, false, INSIDE)
	unit.mana = data.mana_max
	return unit


## 이만큼 싸우는 동안 스킬에 맞은 유닛의 uid를 순서대로 적는다.
func _struck(sim: BattleSim, unit: BattleUnit, seconds: float) -> Array[int]:
	var uids: Array[int] = []
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()
		for event: Dictionary in sim.events:
			if event["type"] == &"attack" and event["from"] == unit.uid and event["skill"] == unit.data.mana_skill:
				uids.append(event["to"])
	return uids


func test_each_has_its_own_skill() -> void:
	for pair: Array in [[ALICE, &"flurry"], [LIESEL, &"skewer"], [ROWAN, &"arrow_shower"], [ISOLDE, &"weak_spot"]]:
		var unit: UnitData = pair[0]
		check(unit.mana_skill != null and unit.mana_skill.id == pair[1], "%s: %s" % [unit.display_name, pair[1]])
		var swings: int = ceili(unit.mana_max / CONFIG.mana_per_attack)
		check(swings >= 4 and swings <= 5, "%s: 평타 4~5번에 스킬 한 번 (%d)" % [unit.display_name, swings])


func test_skill_does_not_wait_for_the_basic_attack() -> void:
	for origin: UnitData in [ALICE, LIESEL, ROWAN, ISOLDE]:
		var sim: BattleSim = _sim()
		var hero: BattleUnit = _hero(sim, origin)
		_foe(sim, Vector2(0.0, -50.0))
		hero.cooldowns[0] = 5.0
		sim.step()
		check(hero.mana < hero.data.mana_max, "%s: 평타를 기다리지 않고 바로 씀" % origin.display_name)


func test_flurry_cuts_one_enemy_four_times() -> void:
	var sim: BattleSim = _sim()
	var alice: BattleUnit = _hero(sim, ALICE)
	var foe: BattleUnit = _foe(sim, Vector2(0.0, -50.0))
	_foe(sim, Vector2(50.0, 0.0))
	check(_struck(sim, alice, 0.9) == [foe.uid, foe.uid, foe.uid, foe.uid], "한 적만 네 번")
	check(ALICE.mana_skill.bleed == 40.0, "한 번마다 출혈 40%")


func test_skewer_hits_everyone_in_a_line() -> void:
	var sim: BattleSim = _sim()
	var liesel: BattleUnit = _hero(sim, LIESEL)
	var first: BattleUnit = _foe(sim, Vector2(0.0, -50.0))
	var second: BattleUnit = _foe(sim, Vector2(8.0, -110.0))
	var beside: BattleUnit = _foe(sim, Vector2(60.0, -60.0))
	var behind: BattleUnit = _foe(sim, Vector2(0.0, 60.0))
	var far: BattleUnit = _foe(sim, Vector2(0.0, -250.0))
	var uids: Array[int] = _struck(sim, liesel, 0.5)
	check(uids == [first.uid, second.uid], "한 줄의 적은 모두 한 번씩 맞음 (%s)" % str(uids))
	check(beside.uid not in uids and behind.uid not in uids and far.uid not in uids, "옆, 뒤, 먼 곳은 맞지 않음")


func test_arrow_shower_hits_the_five_nearest() -> void:
	var sim: BattleSim = _sim()
	var rowan: BattleUnit = _hero(sim, ROWAN)
	var foes: Array[int] = []
	for i: int in 7:
		foes.append(_foe(sim, Vector2(0.0, -80.0 - 45.0 * i)).uid)
	var uids: Array[int] = _struck(sim, rowan, 0.5)
	uids.sort()
	check(uids == foes.slice(0, 5), "가까운 다섯에게 한 발씩 (%s)" % str(uids))
	var small: BattleSim = _sim()
	var alone: BattleUnit = _hero(small, ROWAN)
	_foe(small, Vector2(0.0, -80.0))
	check(_struck(small, alone, 0.5).size() == 1, "적이 하나면 한 발만")


func test_weak_spot_picks_the_toughest() -> void:
	var sim: BattleSim = _sim()
	var isolde: BattleUnit = _hero(sim, ISOLDE)
	_foe(sim, Vector2(0.0, -80.0), 5000.0)
	var tough: BattleUnit = _foe(sim, Vector2(100.0, -300.0), 9000.0)
	_foe(sim, Vector2(0.0, -900.0), 90000.0)
	check(_struck(sim, isolde, 0.5) == [tough.uid], "사거리 안에서 체력이 가장 많은 적을 맞힘")
	check(tough.has_effect(StatusEffects.WEAK), "약점이 드러남")


func test_weak_spot_reaches_farther_than_the_basic_attack() -> void:
	var sim: BattleSim = _sim()
	var isolde: BattleUnit = _hero(sim, ISOLDE)
	var foe: BattleUnit = _foe(sim, Vector2(-650.0, 0.0))
	check(isolde.distance_to(foe) > ISOLDE.skills[0].attack_range, "평타로는 닿지 않음")
	check(_struck(sim, isolde, 1.0) == [foe.uid], "스킬은 멀리 있는 적에게도 닿음")


func test_weak_enemy_takes_more_damage_for_a_while() -> void:
	var sim: BattleSim = _sim()
	var isolde: BattleUnit = _hero(sim, ISOLDE)
	var foe: BattleUnit = _foe(sim, Vector2(0.0, -80.0))
	var swing: SkillData = ISOLDE.skills[0]
	var losses: Array[float] = []
	for i: int in 2:
		var before: float = foe.hp
		sim._hit(isolde, foe, swing, 1.0, 1.0)
		losses.append(before - foe.hp)
		StatusEffects.hit(foe, ISOLDE.mana_skill, 1.0, RULES, 1.0, 1.0)
	check(is_equal_approx(losses[1], losses[0] * 1.2), "피해를 20% 더 받음")
	foe.effects[StatusEffects.BLEED] = 10.0
	check(is_equal_approx(StatusEffects.pass_time(foe, 1.0, RULES), RULES.bleed_damage), "출혈의 피해는 그대로")
	StatusEffects.hit(foe, ISOLDE.mana_skill, 1.0, RULES, 1.0, 1.0)
	check(is_equal_approx(foe.effects[StatusEffects.WEAK], 5.0) and is_equal_approx(foe.damage_rate(), 1.2), "다시 맞으면 시간만 새로 셈")
	StatusEffects.pass_time(foe, 5.0, RULES)
	check(foe.damage_rate() == 1.0, "5초가 지나면 돌아옴")
