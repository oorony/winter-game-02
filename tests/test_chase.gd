extends TestCase
## 알아채고 따라가기, 거리 띠, 제자리로 돌아오기 (docs/combat.md 2번, 4번)

const MELEE: UnitData = preload("res://data/units/slasher.tres")
const ARCHER: UnitData = preload("res://data/units/short_bowman.tres")
const SHIELD: UnitData = preload("res://data/units/bastian.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
const CONFIG: BattleConfig = preload("res://data/battle.tres")
const HOME: Vector2 = Vector2(800.0, 500.0)


## 쓰러지지 않고 움직이지 않는 복사본
func _still(unit: UnitData, is_tank: bool = false) -> UnitData:
	var copy: UnitData = unit.duplicate()
	copy.stats = unit.stats.duplicate()
	copy.stats.max_hp = 100000.0
	copy.stats.move_speed = 0.0
	copy.is_tank = is_tank
	return copy


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


## from에서 몸 바깥끼리 gap만큼 떨어진 적
func _foe(sim: BattleSim, unit: BattleUnit, gap: float, way: Vector2, is_tank: bool = false) -> BattleUnit:
	var data: UnitData = _still(SKELETON, is_tank)
	return sim._add_unit(data, true, unit.position + way * (gap + unit.data.body_radius + data.body_radius))


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()


func test_every_melee_notices_and_shooters_do_not() -> void:
	for folder: String in ["units", "enemies"]:
		for file: String in ResourceLoader.list_directory("res://data/" + folder):
			var unit: UnitData = load("res://data/%s/%s" % [folder, file])
			var chases: bool = unit.longest_reach() < 100.0 and (not unit.aims_at_buildings() or (unit.behavior != null and unit.behavior.perches))
			check(unit.notice_range == (250.0 if chases else 0.0), "%s: %s" % [unit.display_name, "250 안을 알아챔" if chases else "따라가지 않음"])


func test_notices_from_where_it_stands() -> void:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = sim._add_unit(MELEE, false, HOME)
	var foe: BattleUnit = _foe(sim, ally, 251.0, Vector2.RIGHT)
	sim.step()
	check(ally.target_uid == 0 and ally.position == HOME, "알아채는 사거리 밖의 적은 두고 봄")
	foe.position.x -= 2.0
	sim.step()
	check(ally.target_uid == foe.uid and ally.position.x > HOME.x, "안에 들어오면 다가감")
	# 제자리에서는 멀지만, 지금 서 있는 곳에서는 가깝다
	ally.position = HOME + Vector2(200.0, 0.0)
	foe.position = HOME + Vector2(400.0, 0.0)
	sim.step()
	check(ally.target_uid == foe.uid, "제자리가 아니라 지금 서 있는 곳에서 잼")
	foe.position = HOME + Vector2(700.0, 0.0)
	sim.step()
	check(ally.target_uid == 0, "사거리 밖으로 나가면 쫓지 않음")


func test_looks_around_waits_and_goes_home() -> void:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = sim._add_unit(MELEE, false, HOME)
	var first: BattleUnit = _foe(sim, ally, 100.0, Vector2.UP)
	var second: BattleUnit = _foe(sim, ally, 200.0, Vector2.UP)
	_run(sim, 0.5)
	check(ally.target_uid == first.uid, "가까운 적부터")
	first.hp = 0.0
	sim.step()
	sim.step()
	check(ally.target_uid == second.uid, "쓰러지면 바로 다음 상대를 고름")
	var spot: Vector2 = ally.position
	second.hp = 0.0
	sim.step()
	spot = ally.position
	var waited: float = 0.0
	while ally.position == spot and waited < 5.0:
		sim.step()
		waited += BattleSim.TICK
	check(absf(waited - CONFIG.return_delay) <= BattleSim.TICK * 2.0, "잠깐 기다렸다가 돌아감 (%.2f초)" % waited)
	_run(sim, 0.2)
	var third: BattleUnit = _foe(sim, ally, 100.0, Vector2.UP)
	sim.step()
	check(ally.target_uid == third.uid, "돌아가다가도 적이 들어오면 따라감")
	third.hp = 0.0
	_run(sim, 5.0)
	check(ally.position.is_equal_approx(HOME), "제자리로 돌아옴")


func test_wall_units_and_shooters_stay() -> void:
	for data: UnitData in [MELEE, ARCHER]:
		var sim: BattleSim = _sim()
		var ally: BattleUnit = sim._add_unit(data, false, Vector2(800.0, Field.WALL_Y))
		ally.place = Combat.Place.WALL
		_foe(sim, ally, data.longest_reach() + 60.0, Vector2.UP)
		_run(sim, 1.0)
		check(ally.position == ally.home and ally.target_uid == 0, "%s: 성벽 위에서는 자리를 떠나지 않음" % data.display_name)
	var ground: BattleSim = _sim()
	var archer: BattleUnit = ground._add_unit(ARCHER, false, HOME)
	_foe(ground, archer, ARCHER.longest_reach() + 60.0, Vector2.UP)
	_run(ground, 1.0)
	check(archer.position == HOME, "원거리는 땅에서도 쫓아가지 않음")


func test_bands_put_near_foes_before_far_tanks() -> void:
	# [유닛, 보통 적까지의 거리, 탱커까지의 거리, 탱커를 때리는지]
	var reach: float = MELEE.longest_reach()
	for row: Array in [
		[MELEE, reach + 10.0, reach + 70.0, true], [MELEE, reach + 70.0, reach + 90.0, false],
		[MELEE, reach - 10.0, reach - 1.0, true], [MELEE, reach - 1.0, reach + 5.0, false],
		[ARCHER, 20.0, 90.0, true], [ARCHER, 90.0, 110.0, false], [ARCHER, 210.0, 290.0, true],
	]:
		var sim: BattleSim = _sim()
		var ally: BattleUnit = sim._add_unit(row[0], false, HOME)
		var plain: BattleUnit = _foe(sim, ally, row[1], Vector2.LEFT)
		var tank: BattleUnit = _foe(sim, ally, row[2], Vector2.RIGHT, true)
		sim.step()
		check(ally.target_uid == (tank.uid if row[3] else plain.uid), "%s: 적 %d, 탱커 %d이면 %s" % [row[0].display_name, row[1], row[2], "탱커" if row[3] else "가까운 적"])


func test_enemies_use_bands_too() -> void:
	check(SHIELD.draws_attacks() and not MELEE.draws_attacks() and not SKELETON.draws_attacks(), "아군의 탱커는 방패 유형")
	for far: float in [90.0, 120.0]:
		var sim: BattleSim = _sim()
		var enemy: BattleUnit = sim._add_unit(SKELETON, true, Vector2(800.0, 1200.0))
		var archer: BattleUnit = sim._add_unit(_still(ARCHER), false, enemy.position + Vector2(-60.0 - 22.0, 0.0))
		var shield: BattleUnit = sim._add_unit(_still(SHIELD), false, enemy.position + Vector2(far + SKELETON.body_radius + SHIELD.body_radius, 0.0))
		sim.step()
		check(enemy.target_uid == (shield.uid if far < 105.0 else archer.uid), "적도 같은 띠에서는 탱커, 먼 띠의 탱커(%d)보다는 가까운 딜러" % far)
	var golem_sim: BattleSim = _sim()
	var golem: BattleUnit = golem_sim._add_unit(GOLEM, true, Vector2(800.0, 1200.0))
	golem_sim._add_unit(_still(SHIELD), false, Vector2(900.0, 1200.0))
	golem_sim.step()
	check(golem.target_uid == 0, "건물을 노리는 적은 거리 띠를 쓰지 않음")


func test_foe_behind_the_wall_is_measured_by_the_way_around() -> void:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = sim._add_unit(MELEE, false, Vector2(200.0, 950.0))
	var foe: BattleUnit = sim._add_unit(_still(SKELETON), true, Vector2(200.0, 1050.0))
	_run(sim, 1.0)
	check(ally.position == ally.home, "성벽 바로 건너편이라도 돌아가는 길이 멀면 자리를 지킴")
	ally.home = Vector2(620.0, 900.0)
	ally.position = ally.home
	foe.position = Vector2(620.0, 1060.0)
	_run(sim, 6.0)
	check(ally.target_uid == foe.uid and foe.hp < foe.start_hp, "성문이 가까우면 지나가서 싸움")
