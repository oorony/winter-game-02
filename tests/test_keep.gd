extends TestCase
## 적이 왕의 건물의 아래쪽에 닿아 때리는지 (이슈 #250, docs/combat.md 4번)

const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")


func test_base_is_the_bottom_of_the_picture() -> void:
	var picture: Rect2 = TownLayout.to_rect(TownLayout.data["castle"]["rect"])
	var base: Rect2 = Rect2(FieldSpot.of(Field.KEEP_BASE.position) / Town.DOT, Field.KEEP_BASE.size / Town.DOT)
	check(picture.encloses(base), "본성 그림 안에 있음")
	for thing: Dictionary in TownLayout.data["fixed"]:
		if thing["prop"] == "castle":
			check_near(base.end.y, thing["at"][1], 1.0, "그림이 땅에 닿는 곳까지")
	check(Field.KEEP == Field.KEEP_BASE.get_center(), "가운데가 맞음")


func test_enemies_stop_at_the_base_and_hit_it() -> void:
	for data: UnitData in [SKELETON, GOLEM]:
		for spot: Vector2 in [Vector2(800.0, 1400.0), Vector2(200.0, 1600.0), Vector2(1500.0, 2100.0)]:
			var sim: BattleSim = BattleSim.new()
			sim.setup([], WaveData.new(), 1)
			var enemy: BattleUnit = sim._add_unit(data, true, spot)
			var full: float = sim.keep_hp
			while sim.keep_hp == full and sim.result == Combat.Result.RUNNING:
				sim.step()
			var gap: float = enemy.position.distance_to(Field.nearest_keep_spot(enemy.position)) - data.body_radius
			check(sim.keep_hp < full and gap >= 0.0 and gap <= enemy.reach(), "%s: 바닥에 닿아서 때림 (%s에서)" % [data.display_name, spot])


func test_units_before_the_keep_run_to_save_it() -> void:
	var melee: UnitData = load("res://data/units/slasher.tres")
	var ranged: UnitData = load("res://data/units/short_bowman.tres")
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	var golem: BattleUnit = sim._add_unit(GOLEM, true, Vector2(800.0, 1720.0))
	var guard: BattleUnit = sim._add_unit(melee, false, Vector2(800.0, 1400.0))
	var archer: BattleUnit = sim._add_unit(ranged, false, Vector2(900.0, 1400.0))
	var outside: BattleUnit = sim._add_unit(melee, false, Vector2(800.0, 800.0))
	sim.step()
	check(guard.position == guard.home, "아직 왕의 건물에 닿지 않은 먼 적은 쫓지 않음")
	while not sim.was_keep_hit:
		sim.step()
	while not sim._in_reach(guard, golem) and golem.hp > 0.0 and sim.result == Combat.Result.RUNNING:
		sim.step()
	check(golem.hp > 0.0 and sim._in_reach(guard, golem), "왕의 건물이 맞으면 달려가서 닿음")
	check(archer.position == archer.home and outside.position == outside.home, "멀리서 쏘는 유닛과 성벽 밖의 유닛은 자리를 지킴")
