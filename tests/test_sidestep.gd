extends TestCase
## 바리케이드를 옆으로 비껴가는 적 (이슈 #278, docs/defenses.md 4번)

const BARRICADE: DefenseData = preload("res://data/defenses/barricade.tres")
const RAT: UnitData = preload("res://data/enemies/rat.tres")
const WOLF: UnitData = preload("res://data/enemies/wolf.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const MOST: int = 6


## 성벽 앞의 한가운데에 바리케이드를 count개 나란히 세운 전투
func _sim(count: int, spacing: int = 2) -> BattleSim:
	var zone: Zone = Zone.new()
	zone.kind = Combat.ZoneKind.GATE
	zone.rect = Rect2(0.0, 600.0, 1600.0, 80.0)
	for i: int in count:
		@warning_ignore("integer_division")
		var column: int = 32 + spacing * i - spacing * (count - 1) / 2
		check(zone.place_defense(Defense.new(BARRICADE), Vector2i(column, 0)), "바리케이드 %d" % (i + 1))
	var sim: BattleSim = BattleSim.new()
	sim.setup([zone], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": RAT, "order": 0})
	return sim


func _middle(sim: BattleSim) -> Vector2:
	return sim.defenses.reduce(func(sum: Vector2, one: BattleUnit) -> Vector2: return sum + one.position, Vector2.ZERO) / sim.defenses.size()


func _was_hit(sim: BattleSim) -> bool:
	return sim.defenses.any(func(one: BattleUnit) -> bool: return one.hp < one.start_hp)


## 바리케이드 가운데에서 offset만큼 옆, 위쪽 200에서 한 마리가 내려온다. 한 번이라도 붙잡혔거나 바리케이드를 쳤으면 false
func _slips_past(count: int, enemy: UnitData, offset: float, spacing: int = 2) -> bool:
	var sim: BattleSim = _sim(count, spacing)
	var unit: BattleUnit = sim._add_unit(enemy, true, _middle(sim) + Vector2(offset, -200.0))
	for i: int in 160:
		sim.step()
		if unit.blocked_by != 0 or _was_hit(sim):
			return false
	return unit.position.y > _middle(sim).y + 60.0


func test_one_barricade_does_not_stop_a_rat() -> void:
	for offset: float in [-50.0, -20.0, 0.0, 5.0, 40.0]:
		check(_slips_past(1, RAT, offset), "%d에서 온 쥐가 붙잡히지 않고 지나감" % offset)
	check(_slips_past(1, WOLF, 0.0), "늑대도 붙잡히지 않고 지나감")
	check(not _slips_past(1, SKELETON, 0.0), "해골은 전처럼 붙잡힘")


func test_a_row_stops_rats() -> void:
	for offset: float in [-40.0, 0.0, 40.0]:
		check(not _slips_past(MOST, RAT, offset), "나란히 세우면 %d에서 온 쥐는 막힘" % offset)
	check(not _slips_past(MOST, WOLF, 0.0), "늑대도 돌아갈 길이 없으면 막힘")
	check(_slips_past(MOST, RAT, 150.0), "줄의 끝에서는 비껴감")


func test_gaps_between_barricades() -> void:
	check(not _slips_past(MOST, RAT, 0.0, 4), "틈이 좁아 붙잡힐 곳이면 이어진 줄로 봄")
	check(_slips_past(2, RAT, 10.0, 6), "틈이 넓으면 사이로 지나감")


func test_the_edge_of_the_field_is_not_a_way() -> void:
	var sim: BattleSim = _sim(1)
	var wood: BattleUnit = sim.defenses[0]
	wood.position.x = 30.0
	var rat: BattleUnit = sim._add_unit(RAT, true, wood.position + Vector2(-10.0, -150.0))
	for i: int in 120:
		sim.step()
		if rat.blocked_by != 0:
			break
	check(rat.blocked_by == 0 and rat.position.x > wood.position.x, "전장 끝에 붙은 바리케이드는 안쪽으로 돌아감")


func test_a_swarm_flows_around() -> void:
	var sim: BattleSim = _sim(1)
	var rats: Array[BattleUnit] = []
	for i: int in 40:
		@warning_ignore("integer_division")
		rats.append(sim._add_unit(RAT, true, _middle(sim) + Vector2(-90.0 + 20.0 * (i % 10), -300.0 + 25.0 * (i / 10))))
	var caught: Dictionary[BattleUnit, bool] = {}
	for i: int in 200:
		sim.step()
		for rat: BattleUnit in rats:
			if rat.blocked_by != 0:
				caught[rat] = true
	var passed: int = rats.filter(func(rat: BattleUnit) -> bool: return rat.position.y > _middle(sim).y + 60.0).size()
	check(passed >= 36 and caught.size() <= 4, "떼로 와도 거의 다 비껴감 (지나감 %d, 붙잡힘 %d)" % [passed, caught.size()])
