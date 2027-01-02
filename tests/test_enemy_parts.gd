extends TestCase
## 해골, 골렘, 슬라임이 정해진 행동을 하는지 (이슈 #184, docs/enemies.md 2번)

const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
const SLIME: UnitData = preload("res://data/enemies/slime.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()


func test_skeletons_gather_loosely_and_come_straight() -> void:
	var alone: BattleSim = _sim()
	var one: BattleUnit = alone._add_unit(SKELETON, true, Vector2(700.0, 100.0))
	_run(alone, 5.0)
	check_near(one.position.x, 700.0, 0.1, "혼자면 곧장 옴")
	var sim: BattleSim = _sim()
	var left: BattleUnit = sim._add_unit(SKELETON, true, Vector2(700.0, 100.0))
	var right: BattleUnit = sim._add_unit(SKELETON, true, Vector2(790.0, 100.0))
	_run(sim, 5.0)
	var gap: float = right.position.x - left.position.x
	check(gap < 80.0 and gap >= SKELETON.body_radius * 2.0 - 1.0, "둘이면 조금 모임 (%.0f)" % gap)


func test_golem_pushes_back_the_unit_it_hits() -> void:
	var sim: BattleSim = _sim()
	var still: UnitData = MELEE.duplicate()
	still.stats = MELEE.stats.duplicate()
	still.stats.max_hp = 100000.0
	still.stats.move_speed = 0.0
	var ally: BattleUnit = sim._add_unit(still, false, Vector2(800.0, 700.0))
	var golem: BattleUnit = sim._add_unit(GOLEM, true, Vector2(800.0, 630.0))
	while ally.hp == ally.start_hp:
		sim.step()
	_run(sim, 0.2)
	check_near(ally.position.y, 700.0 + GOLEM.behavior.push / MELEE.weight, 5.0, "맞은 병사가 뒤로 밀림")
	check(golem.position.y > 630.0, "골렘은 멈추지 않음")


## 42px를 걸을 때마다 둘레 128px의 병사가 조금 밀린다. 성벽 위의 병사와 먼 병사는 그대로다
func test_golem_shakes_the_ground_as_it_walks() -> void:
	var sim: BattleSim = _sim()
	var still: UnitData = MELEE.duplicate()
	still.stats = MELEE.stats.duplicate()
	still.stats.max_hp = 100000.0
	still.stats.move_speed = 0.0
	var golem: BattleUnit = sim._add_unit(GOLEM, true, Vector2(800.0, 400.0))
	var near: BattleUnit = sim._add_unit(still, false, Vector2(910.0, 440.0))
	var far: BattleUnit = sim._add_unit(still, false, Vector2(960.0, 440.0))
	var high: BattleUnit = sim._add_unit(still, false, Vector2(700.0, 440.0))
	high.place = Combat.Place.WALL
	var steps: Array[int] = []
	var times: Array[float] = []
	for i: int in roundi(5.0 / BattleSim.TICK):
		sim.step()
		for event: Dictionary in sim.events:
			if event["type"] == &"step":
				steps.append(event["count"])
				times.append(i * BattleSim.TICK)
	check(steps == [1, 2], "5초 동안 두 번 디딤 %s" % [steps])
	check_near(times[1] - times[0], 2.4, 0.06, "한 걸음에 2.4초")
	check(near.position.x > 910.0 + GOLEM.behavior.step_push / MELEE.weight * 0.8, "가까운 병사는 밖으로 밀림 (%.0f)" % near.position.x)
	check(far.position == Vector2(960.0, 440.0) and high.position == Vector2(700.0, 440.0), "먼 병사와 성벽 위의 병사는 밀리지 않음")
	check(golem.trodden > 84.0 and near.hp == near.start_hp, "밀리기만 하고 다치지 않음")


func test_slime_wavers_but_reaches_the_wall() -> void:
	var sim: BattleSim = _sim()
	var slime: BattleUnit = sim._add_unit(SLIME, true, Vector2(800.0, 100.0))
	var least: float = 800.0
	var most: float = 800.0
	for i: int in roundi(25.0 / BattleSim.TICK):
		sim.step()
		least = minf(least, slime.position.x)
		most = maxf(most, slime.position.x)
	check(most - least > 20.0, "좌우로 흔들리며 옴 (%.0f)" % (most - least))
	check(sim.wall.hp_ratio(BattleWall.cell_at(slime.position.x)) < 1.0, "그래도 성벽까지 와서 침")


func test_slime_splits_once() -> void:
	var sim: BattleSim = _sim()
	var slime: BattleUnit = sim._add_unit(SLIME, true, Vector2(800.0, 300.0))
	var full: float = SLIME.stats.max_hp
	slime.hp = 0.0
	sim.step()
	check(sim.units.size() == SLIME.split_count and SLIME.split_count == 2 and slime not in sim.units, "죽으면 둘로 갈라짐")
	for piece: BattleUnit in sim.units:
		check(piece.is_enemy and is_equal_approx(piece.hp, SLIME.stats.max_hp * SLIME.split_rate) and is_equal_approx(piece.data.stats.ad, SLIME.stats.ad * SLIME.split_rate), "체력과 공격력이 줄어듦")
		check(piece.data.body_radius < SLIME.body_radius and piece.data.id == SLIME.id, "몸은 작고, 같은 종류임")
	_run(sim, 1.0)
	check(sim.units[0].distance_to(sim.units[1]) < 40.0 and sim.units[0].position.distance_to(sim.units[1].position) >= sim.units[0].data.body_radius * 2.0 - 1.0, "겹치지 않게 벌어짐")
	for piece: BattleUnit in sim.units:
		piece.hp = 0.0
	sim.step()
	check(sim.units.is_empty(), "갈라진 것은 다시 갈라지지 않음")
	check(SLIME.split_count == 2 and SLIME.stats.max_hp == full, "원래 데이터는 그대로")


func test_frozen_slime_does_not_split() -> void:
	var sim: BattleSim = _sim()
	var slime: BattleUnit = sim._add_unit(SLIME, true, Vector2(800.0, 300.0))
	slime.effects[StatusEffects.FREEZE] = 1.0
	slime.hp = 0.0
	sim.step()
	check(sim.units.is_empty(), "언 채로 죽으면 갈라지지 않음")


func test_battle_goes_on_until_the_pieces_die() -> void:
	var sim: BattleSim = _sim()
	sim._spawns.clear()
	var slime: BattleUnit = sim._add_unit(SLIME, true, Vector2(800.0, 300.0))
	slime.hp = 0.0
	sim.step()
	check(sim.result == Combat.Result.RUNNING, "갈라진 것이 남아 있으면 아직 이긴 것이 아님")
	for piece: BattleUnit in sim.units:
		piece.hp = 0.0
	sim.step()
	check(sim.result == Combat.Result.WIN, "모두 쓰러뜨리면 이김")


func test_strong_slime_splits_into_smaller_blocks() -> void:
	var boss: UnitData = SLIME.duplicate()
	boss.block_cost = 4
	boss.slot_cost = 8
	var piece: UnitData = boss.split_piece()
	check(piece.block_cost == 2 and piece.slot_cost == 4 and SLIME.split_piece().block_cost == 1, "강한 슬라임의 조각은 저지 수를 절반만 차지함")
