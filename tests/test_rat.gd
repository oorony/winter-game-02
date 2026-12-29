extends TestCase
## 쥐: 아주 많이 떼로 몰려와 뚫린 구멍으로 쏟아져 들어온다 (이슈 #185, docs/enemies.md 3번)

const RAT: UnitData = preload("res://data/enemies/rat.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": RAT, "order": 0})
	return sim


## 전장의 위쪽에 넓게 흩어진 쥐
func _swarm(sim: BattleSim, count: int) -> Array[BattleUnit]:
	var rats: Array[BattleUnit] = []
	for i: int in count:
		@warning_ignore("integer_division")
		rats.append(sim._add_unit(RAT, true, Vector2(150.0 + 130.0 * (i % 11), 300.0 + 40.0 * (i / 11))))
	return rats


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()


## 가운데에서 떨어진 가로 거리의 평균
func _spread(rats: Array[BattleUnit]) -> float:
	var middle: float = rats.reduce(func(sum: float, rat: BattleUnit) -> float: return sum + rat.position.x, 0.0) / rats.size()
	return rats.reduce(func(sum: float, rat: BattleUnit) -> float: return sum + absf(rat.position.x - middle), 0.0) / rats.size()


func test_the_swarm_pours_into_a_far_hole() -> void:
	var sim: BattleSim = _sim()
	sim.wall.damage(9, 100000.0)
	var rats: Array[BattleUnit] = _swarm(sim, 33)
	_run(sim, 45.0)
	var inside: int = rats.filter(func(rat: BattleUnit) -> bool: return rat.position.y > Field.WALL_Y).size()
	check(inside == 33, "왼쪽 끝에 있던 쥐까지 모두 오른쪽 구멍으로 들어옴 (%d)" % inside)
	var is_whole: bool = range(9).all(func(cell: int) -> bool: return sim.wall.hp_ratio(cell) == 1.0)
	check(is_whole, "가는 길의 성벽은 치지 않음")


func test_without_a_hole_it_breaks_the_wall() -> void:
	var sim: BattleSim = _sim()
	_swarm(sim, 33)
	while sim.result == Combat.Result.RUNNING:
		sim.step()
	check(sim.was_breached and sim.keep_hp == 0.0, "구멍이 없으면 성벽이나 성문을 부수고 들어가 왕의 건물을 함락함")


func test_moves_as_a_pack() -> void:
	var sim: BattleSim = _sim()
	var rats: Array[BattleUnit] = []
	for i: int in 12:
		rats.append(sim._add_unit(RAT, true, Vector2(500.0 + 55.0 * i, 150.0)))
	var before: float = _spread(rats)
	_run(sim, 6.0)
	check(_spread(rats) < before * 0.8, "가면서 한 덩어리로 뭉침 (%.0f → %.0f)" % [before, _spread(rats)])


func test_one_soldier_holds_only_one() -> void:
	check(RAT.block_cost == 1 and RAT.weight == 1, "저지 차지 1, 무게 1")
	var sim: BattleSim = _sim()
	var strong: UnitData = MELEE.duplicate()
	strong.stats = MELEE.stats.duplicate()
	strong.stats.max_hp = 100000.0
	strong.stats.ad = 0.0
	strong.stats.move_speed = 0.0
	var ally: BattleUnit = sim._add_unit(strong, false, Vector2(800.0, 600.0))
	for i: int in 6:
		sim._add_unit(RAT, true, Vector2(720.0 + 32.0 * i, 520.0))
	_run(sim, 3.0)
	check(ally.blocking == 1, "병사 하나는 한 마리만 붙잡음")


func test_is_weak_fast_and_many() -> void:
	for entry: WaveEntry in RunFlow.RULES.enemies:
		if entry.enemy == RAT:
			continue
		var name: String = entry.enemy.display_name
		var count: int = RunFlow.RULES.enemies.filter(func(other: WaveEntry) -> bool: return other.enemy == RAT)[0].count
		check(entry.enemy.stats.max_hp > RAT.stats.max_hp * 2.0 and entry.enemy.stats.move_speed < RAT.stats.move_speed and entry.count < count, "%s보다 약하고 빠르고 많음" % name)
		check(entry.enemy.body_radius > RAT.body_radius and entry.enemy.color != RAT.color, "%s보다 작고 색이 다름" % name)


## 전투 화면은 1초에 20번 계산하므로 한 번에 50ms를 넘으면 느려진다. 가장 많이 나올 때의 수로 잰다
func test_a_full_swarm_is_not_too_slow() -> void:
	var sim: BattleSim = _sim()
	_swarm(sim, RunFlow.RULES.max_count)
	for i: int in 30:
		sim._add_unit(MELEE, false, Vector2(440.0 + 24.0 * i, 700.0))
	var start: int = Time.get_ticks_usec()
	_run(sim, 10.0)
	var each: float = (Time.get_ticks_usec() - start) / 1000.0 / 200.0
	print("쥐 %d마리: 계산 한 번에 평균 %.1fms" % [RunFlow.RULES.max_count, each])
	check(each < 50.0, "쥐가 가장 많을 때도 제때 계산함 (%.1fms)" % each)
