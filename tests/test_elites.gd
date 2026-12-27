extends TestCase
## 정예: 기술이 닿는 모양, 쌓이는 상태, 주변을 강화하는 특성, 합류하는 순서

const WARRIOR: UnitData = preload("res://data/units/warrior.tres")
const STORM: UnitData = preload("res://data/units/storm_mage.tres")
const FIRE_ICE: UnitData = preload("res://data/units/fire_ice_mage.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const RUN_RULES: RunRules = preload("res://data/run_rules.tres")


## 움직이지도 때리지도 않는 튼튼한 적
func _dummy() -> UnitData:
	var data: UnitData = UnitData.new()
	data.stats = StatBlock.new()
	data.stats.max_hp = 10000.0
	return data


## 첫 번째 적에서 spots만큼 떨어진 곳에 적을 세우고, 유닛이 기술 하나를 쓰게 한다.
func _cast(caster: UnitData, skill_index: int, spots: Array[float]) -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	var unit: BattleUnit = sim._add_unit(caster, false, Vector2(400.0, 500.0))
	for i: int in unit.cooldowns.size():
		unit.cooldowns[i] = 0.0 if i == skill_index else 99.0
	for x: float in spots:
		sim._add_unit(_dummy(), true, Vector2(400.0 + x, 460.0))
	sim._attack(unit, sim.units[1])
	sim._update_status()
	return sim


## 적마다 받은 피해
func _damage(sim: BattleSim) -> Array[float]:
	var taken: Array[float] = []
	for unit: BattleUnit in sim.units.slice(1):
		taken.append(unit.data.stats.max_hp - unit.hp)
	return taken


func test_area_hits_everyone_near_target() -> void:
	var taken: Array[float] = _damage(_cast(WARRIOR, 0, [0.0, 50.0, -50.0, 200.0]))
	check(taken[0] > 0.0 and is_equal_approx(taken[0], taken[1]) and is_equal_approx(taken[0], taken[2]), "범위 안의 적은 모두 똑같이 맞음")
	check(taken[3] == 0.0, "범위 밖의 적은 맞지 않음")


func test_chain_jumps_and_gets_weaker() -> void:
	# 한 명씩 건너가면 닿지만, 첫 상대에게서는 멀다
	var taken: Array[float] = _damage(_cast(STORM, 1, [0.0, 100.0, 200.0, 300.0, 400.0]))
	check(taken[0] > taken[1] and taken[1] > taken[2] and taken[2] > taken[3] and taken[3] > 0.0, "옮겨 갈수록 약해짐")
	check(taken[4] == 0.0, "정한 횟수까지만 옮겨 감")
	check(_damage(_cast(STORM, 1, [0.0, 300.0]))[1] == 0.0, "너무 멀면 옮겨 가지 않음")


func test_each_skill_builds_its_status() -> void:
	var expected: Array[Array] = [
		[WARRIOR, 0, Combat.Status.CRACK, 1.0], [WARRIOR, 0, Combat.Status.SHOCK, 1.0],
		[STORM, 0, Combat.Status.WET, 1.0], [STORM, 1, Combat.Status.SHOCK, 1.0],
		[FIRE_ICE, 0, Combat.Status.HEAT, 1.0], [FIRE_ICE, 1, Combat.Status.HEAT, -1.0],
	]
	for row: Array in expected:
		var caster: UnitData = row[0]
		var sim: BattleSim = _cast(caster, row[1], [0.0, 40.0])
		for unit: BattleUnit in sim.units.slice(1):
			check(unit.status[row[2]] * row[3] > 0.0, "%s: %s이(가) 상태를 쌓음" % [caster.display_name, caster.skills[row[1]].display_name])


func test_warrior_makes_nearby_allies_stronger() -> void:
	var dealt: Array[float] = []
	for distance: float in [100.0, 1000.0]:
		var sim: BattleSim = _cast(MELEE, 0, [0.0])
		var warrior: BattleUnit = sim._add_unit(WARRIOR, false, Vector2(400.0 + distance, 500.0))
		check(is_equal_approx(sim._power_rate(warrior), 1.0), "자기 자신은 강해지지 않음")
		var foe: BattleUnit = sim.units[1]
		foe.hp = 10000.0
		sim.units[0].cooldowns[0] = 0.0
		sim._attack(sim.units[0], foe)
		dealt.append(10000.0 - foe.hp)
		sim._add_unit(WARRIOR, false, Vector2(400.0, 500.0))
		check(is_equal_approx(sim._power_rate(sim.units[0]), 1.0 + WARRIOR.aura_power), "전사가 둘이어도 한 번만")
		check(is_equal_approx(sim._power_rate(foe), 1.0), "적은 강해지지 않음")
	check(is_equal_approx(dealt[0], dealt[1] * (1.0 + WARRIOR.aura_power)), "전사 옆의 근접병이 더 세게 때림")


func test_elites_join_one_by_one() -> void:
	var state: RunState = RunState.new(RUN_RULES, 500.0, 1)
	var joined: Array[Array] = [state.start_units().filter(func(unit: UnitData) -> bool: return unit.is_elite)]
	for i: int in 7:
		state.clear_wave(500.0)
		joined.append(state.reinforcements().filter(func(unit: UnitData) -> bool: return unit.is_elite))
	var ids: Array = joined.map(func(units: Array) -> Array: return units.map(func(unit: UnitData) -> StringName: return unit.id))
	check(ids == [[RUN_RULES.elites[0].id], [], [RUN_RULES.elites[1].id], [], [RUN_RULES.elites[2].id], [], [], []], "1, 3, 5웨이브에 한 명씩 합류")
