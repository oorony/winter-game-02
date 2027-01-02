extends TestCase
## 저지와 무게 (docs/combat.md 3번)

const MELEE: UnitData = preload("res://data/units/melee.tres")
const RANGED: UnitData = preload("res://data/units/ranged.tres")
const WARRIOR: UnitData = preload("res://data/units/warrior.tres")
const SHIELD: UnitData = preload("res://data/units/bastian.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")


## 아무리 맞아도 쓰러지지 않고, 때려도 아프지 않은 복사본. 도발이 저지와 섞이지 않게 스킬을 뺀다
func _tough(unit: UnitData) -> UnitData:
	var copy: UnitData = unit.duplicate()
	copy.mana_skill = null
	copy.stats = unit.stats.duplicate()
	copy.stats.max_hp = 100000.0
	copy.stats.ad = 1.0
	return copy


## 다가가지 않고 제자리에 서 있는 복사본
func _still(unit: UnitData) -> UnitData:
	var copy: UnitData = _tough(unit)
	copy.stats.move_speed = 0.0
	return copy


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()


func _held(sim: BattleSim) -> int:
	return sim.units.filter(func(unit: BattleUnit) -> bool: return unit.blocked_by != 0).size()


func test_holds_only_as_many_as_its_number() -> void:
	for unit: UnitData in [MELEE, WARRIOR, SHIELD, RANGED]:
		var sim: BattleSim = _sim()
		var ally: BattleUnit = sim._add_unit(_still(unit), false, Vector2(800.0, 500.0))
		for i: int in 6:
			sim._add_unit(_tough(SKELETON), true, Vector2(720.0 + 32.0 * i, 440.0))
		var most: int = 0
		for i: int in 200:
			sim.step()
			most = maxi(most, _held(sim))
			check(ally.blocking <= unit.block, "%s: 저지 수를 넘기지 않음" % unit.display_name)
		check(most == unit.block and ally.blocking == unit.block, "%s: %d마리를 붙잡음 (%d)" % [unit.display_name, unit.block, most])
		_run(sim, 5.0)
		var passed: int = sim.units.filter(func(enemy: BattleUnit) -> bool: return enemy.is_enemy and enemy.blocked_by == 0 and enemy.position.y > ally.position.y + 100.0).size()
		check(passed == 6 - unit.block, "%s: 넘친 적은 옆으로 돌아 지나감 (%d)" % [unit.display_name, passed])


func test_held_enemy_fights_its_blocker() -> void:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = sim._add_unit(_still(MELEE), false, Vector2(800.0, 500.0))
	var enemy: BattleUnit = sim._add_unit(_tough(SKELETON), true, Vector2(800.0, 440.0))
	_run(sim, 2.0)
	var spot: Vector2 = enemy.position
	# 더 가까운 원거리가 와도 붙잡은 유닛과 싸운다
	sim._add_unit(_still(RANGED), false, enemy.position + Vector2(24.0, 0.0))
	_run(sim, 2.0)
	check(enemy.blocked_by == ally.uid and enemy.target_uid == ally.uid and ally.hp < ally.data.stats.max_hp, "붙잡은 유닛과 싸움")
	check(enemy.position.distance_to(spot) < 5.0, "멈춰 서 있음")


func test_golem_and_flyers_are_never_held() -> void:
	var flyer: UnitData = _tough(SKELETON)
	flyer.place = Combat.Place.AIR
	for enemy_data: UnitData in [_tough(GOLEM), flyer]:
		var sim: BattleSim = _sim()
		var shield: BattleUnit = sim._add_unit(_still(SHIELD), false, Vector2(800.0, 500.0))
		var enemy: BattleUnit = sim._add_unit(enemy_data, true, Vector2(790.0, 400.0))
		for i: int in roundi(260.0 / enemy_data.stats.move_speed / BattleSim.TICK):
			sim.step()
			check(enemy.blocked_by == 0 and shield.blocking == 0, "붙잡히지 않음")
		check(enemy.position.y > 600.0, "방패 정예도 지나감")


func test_letting_go() -> void:
	for how: String in ["죽음", "기절", "빙결"]:
		var sim: BattleSim = _sim()
		var ally: BattleUnit = sim._add_unit(_still(MELEE), false, Vector2(800.0, 500.0))
		var enemy: BattleUnit = sim._add_unit(_tough(SKELETON), true, Vector2(800.0, 460.0))
		_run(sim, 1.0)
		check(enemy.blocked_by == ally.uid, "먼저 붙잡혀 있음")
		if how == "죽음":
			ally.hp = 0.0
		else:
			ally.effects[StatusEffects.STUN if how == "기절" else StatusEffects.FREEZE] = 5.0
		_run(sim, 0.2)
		check(enemy.blocked_by == 0, "%s: 풀려남" % how)


func _boss() -> UnitData:
	var boss: UnitData = _tough(SKELETON)
	boss.block_cost = 4
	boss.body_radius *= 2.0
	return boss


## 저지 수를 4 차지하는 보스는 닿은 유닛들의 저지 수를 더해 4가 되면 붙잡힌다
func test_boss_is_held_together() -> void:
	for case: Array in [[SHIELD, 1, true], [WARRIOR, 1, false], [WARRIOR, 2, true], [MELEE, 3, false], [MELEE, 4, true]]:
		var sim: BattleSim = _sim()
		var enemy: BattleUnit = sim._add_unit(_boss(), true, Vector2(800.0, 500.0))
		for i: int in case[1]:
			sim._add_unit(_still(case[0]), false, enemy.position + Vector2.from_angle(TAU * i / case[1]) * 46.0)
		sim.step()
		check((enemy.blocked_by != 0) == case[2], "%s %d명이 보스를 %s" % [case[0].display_name, case[1], "막음" if case[2] else "못 막음"])
		var used: int = sim.units.reduce(func(total: int, unit: BattleUnit) -> int: return total + unit.blocking, 0)
		check(used == (4 if case[2] else 0), "쓴 저지 수를 더하면 보스가 차지하는 수 (%d)" % used)


func test_boss_breaks_free_when_one_drops_out() -> void:
	for how: String in ["죽음", "빙결", "대신할 유닛이 있음"]:
		var sim: BattleSim = _sim()
		var enemy: BattleUnit = sim._add_unit(_boss(), true, Vector2(800.0, 500.0))
		var helpers: Array[BattleUnit] = []
		for i: int in 3 if how == "대신할 유닛이 있음" else 2:
			helpers.append(sim._add_unit(_still(WARRIOR), false, enemy.position + Vector2.from_angle(TAU * i / 3.0) * 46.0))
		sim.step()
		check(enemy.blockers.size() == 2, "둘이 함께 붙잡음")
		if how == "죽음":
			helpers[0].hp = 0.0
		else:
			helpers[0].effects[StatusEffects.FREEZE] = 5.0
		sim.step()
		sim.step()
		check((enemy.blocked_by != 0) == (helpers.size() == 3), "%s: %s" % [how, "이어서 붙잡음" if helpers.size() == 3 else "풀려남"])
		check(helpers.size() == 3 or helpers[1].blocking == 0, "%s: 남은 유닛은 다른 적을 막을 수 있음" % how)


func test_no_holding_through_a_whole_wall() -> void:
	for is_open: bool in [false, true]:
		var sim: BattleSim = _sim()
		if is_open:
			sim.wall.damage(1, INF)
		var x: float = Field.wall_cell_width() * 1.5
		var long_arm: UnitData = _still(MELEE)
		long_arm.skills = [MELEE.skills[0].duplicate()]
		long_arm.skills[0].attack_range = 60.0
		sim._add_unit(long_arm, false, Vector2(x, Field.WALL_Y + sim.config.wall_contact_inside))
		var enemy: BattleUnit = sim._add_unit(_tough(SKELETON), true, Vector2(x, Field.WALL_Y - sim.config.wall_contact))
		sim.step()
		check((enemy.blocked_by != 0) == is_open, "멀쩡한 성벽 너머는 못 붙잡고, 구멍이면 붙잡음")


## 붙잡지 못하는 유닛이 길을 모두 막고 서도, 적이 아무것도 못 하고 서 있지는 않는다
func test_enemy_hits_whoever_stands_in_the_way() -> void:
	var sim: BattleSim = _sim()
	for i: int in 70:
		sim._add_unit(_still(RANGED), false, Vector2(10.0 + 23.0 * i, 500.0))
	sim._add_unit(_tough(SKELETON), true, Vector2(800.0, 440.0))
	_run(sim, 4.0)
	check(sim.units.any(func(unit: BattleUnit) -> bool: return not unit.is_enemy and unit.hp < unit.data.stats.max_hp), "길을 막은 유닛을 침")


func test_only_much_heavier_units_shove() -> void:
	# 때려서 미는 것(Behavior.push)은 빼고, 걸어가며 밀치는 것만 본다
	var golem: UnitData = _tough(GOLEM)
	golem.behavior = null
	for case: Array in [[MELEE, true], [RANGED, true], [WARRIOR, false], [SHIELD, false]]:
		var sim: BattleSim = _sim()
		var ally: BattleUnit = sim._add_unit(_still(case[0]), false, Vector2(800.0, 500.0))
		sim._add_unit(golem, true, Vector2(795.0, 420.0))
		_run(sim, 6.0)
		check((ally.position.distance_to(Vector2(800.0, 500.0)) > 5.0) == case[1], "골렘이 %s을 %s" % [case[0].display_name, "밀침" if case[1] else "못 밀침"])


func test_big_units_can_still_reach_each_other() -> void:
	# 사거리는 몸 바깥부터 재므로, 몸이 두 배로 커도 붙으면 때린다
	var boss: UnitData = _tough(GOLEM)
	boss.body_radius *= 2.0
	var sim: BattleSim = _sim()
	var ally: BattleUnit = sim._add_unit(_tough(MELEE), false, Vector2(800.0, 500.0))
	var enemy: BattleUnit = sim._add_unit(boss, true, Vector2(800.0, 380.0))
	_run(sim, 2.0)
	check(enemy.hp < boss.stats.max_hp and ally.hp < ally.data.stats.max_hp, "커다란 적과도 서로 때림")


func test_numbers_match_the_plan() -> void:
	for file: String in ResourceLoader.list_directory("res://data/units"):
		var unit: UnitData = load("res://data/units/" + file)
		var expected: Vector2i = Vector2i(0, 1)
		if unit.longest_reach() < PlacementBoard.MELEE_REACH:
			expected = Vector2i(2, 3) if unit.is_elite else Vector2i(1, 2)
			if unit.combat_type != null and unit.combat_type.id == &"shield":
				expected = Vector2i(4, 5)
		check(Vector2i(unit.block, unit.weight) == expected, "%s: 저지 수 %d, 무게 %d" % [unit.display_name, expected.x, expected.y])
	check(GOLEM.weight == 5 and RunFlow.RULES.boss_block_cost == 4, "골렘의 무게 5, 보스는 저지 수 4를 차지함")
