extends TestCase
## 거인: 성벽 위의 유닛부터 때리고, 그다음 성벽을 부수고 왕의 건물로 간다 (이슈 #188, docs/enemies.md 3번)

const GIANT: UnitData = preload("res://data/enemies/giant.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")
const RANGED: UnitData = preload("res://data/units/ranged.tres")


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": GIANT, "order": 0})
	return sim


## 제자리에 서서 아무것도 하지 않는, 아주 튼튼한 아군
func _still(unit: UnitData) -> UnitData:
	var copy: UnitData = unit.duplicate()
	copy.stats = unit.stats.duplicate()
	copy.stats.max_hp = 100000.0
	copy.stats.move_speed = 0.0
	copy.hits = 0
	copy.hits_from_wall = 0
	return copy


func _on_wall(sim: BattleSim, spot: Vector2) -> BattleUnit:
	var unit: BattleUnit = sim._add_unit(_still(RANGED), false, spot)
	unit.place = Combat.Place.WALL
	return unit


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()


func test_hits_the_wall_top_before_the_wall() -> void:
	# 앞줄과 뒷줄 모두 닿는다
	for y: float in [-20.0, 20.0]:
		var sim: BattleSim = _sim()
		var archer: BattleUnit = _on_wall(sim, Vector2(1000.0, Field.WALL_Y + y))
		var giant: BattleUnit = sim._add_unit(GIANT, true, Vector2(850.0, 850.0))
		_run(sim, 10.0)
		check(archer.hp < archer.start_hp and archer.place == Combat.Place.WALL, "성벽 위의 유닛을 때림 (y %+d)" % y)
		var is_whole: bool = range(Field.WALL_CELLS).all(func(cell: int) -> bool: return sim.wall.hp_ratio(cell) == 1.0)
		check(is_whole, "그동안 성벽은 치지 않음")
		archer.hp = 0.0
		_run(sim, 5.0)
		check(sim.wall.hp_ratio(BattleWall.cell_at(giant.position.x)) < 1.0, "성벽 위가 비면 성벽을 부숨")


func test_then_breaks_in_and_takes_the_keep() -> void:
	var sim: BattleSim = _sim()
	sim._add_unit(GIANT, true, Vector2(800.0, 850.0))
	while sim.result == Combat.Result.RUNNING:
		sim.step()
	check(sim.was_breached and sim.keep_hp == 0.0, "성벽을 부수고 들어가 왕의 건물을 함락함")


func test_is_not_blocked_and_pushes_units_in_the_way() -> void:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = sim._add_unit(_still(MELEE), false, Vector2(800.0, 600.0))
	var giant: BattleUnit = sim._add_unit(GIANT, true, Vector2(805.0, 480.0))
	_run(sim, 8.0)
	check(giant.position.y > 750.0 and giant.blocked_by == 0, "붙잡히지 않고 지나감")
	check(ally.hp < ally.start_hp and ally.position.distance_to(Vector2(800.0, 600.0)) > 20.0, "길에 있는 유닛은 치며 밀어냄")


func test_is_big_and_soft() -> void:
	check(GIANT.stats.armor == 30.0 and GIANT.weight == 5, "방어력 30, 무게 5")
	for entry: WaveEntry in RunFlow.RULES.enemies:
		check(entry.enemy == GIANT or (entry.enemy.stats.max_hp < GIANT.stats.max_hp and entry.enemy.color != GIANT.color), "%s보다 체력이 높고 색이 다름" % entry.enemy.display_name)
