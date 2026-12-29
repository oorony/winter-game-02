extends TestCase
## 적이 왕의 건물의 아래쪽에 닿아 때리는지 (이슈 #250, docs/combat.md 4번)

const LAYOUT: JSON = preload("res://assets/art/town/town_layout.json")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")


func test_base_is_the_bottom_of_the_picture() -> void:
	var rect: Array = LAYOUT.data["castle"]["rect"]
	var wall: Dictionary = LAYOUT.data["front_wall"]
	# 마을 그림의 1픽셀은 전장의 2픽셀이고, 성벽의 왼쪽 끝이 전장의 왼쪽 끝이다
	var scale: float = Field.wall_cell_width() / float(wall["cell_width"])
	var left: float = (rect[0] - wall["left"]) * scale
	var foot: float = 0.0
	for prop: Dictionary in LAYOUT.data["fixed"]:
		if prop["prop"] == "castle":
			foot = (prop["at"][1] - rect[1]) / float(rect[3])
	check(left <= Field.KEEP_BASE.position.x and left + rect[2] * scale >= Field.KEEP_BASE.end.x, "그림의 너비 안")
	var top: float = 1620.0
	check_near((Field.KEEP_BASE.end.y - top) / (rect[3] * scale), foot, 0.02, "그림이 땅에 닿는 높이까지")
	check(Field.KEEP == Field.KEEP_BASE.get_center() and Rect2(Vector2.ZERO, Field.SIZE).encloses(Field.KEEP_BASE), "전장 안에 있음")


func test_enemies_stop_at_the_base_and_hit_it() -> void:
	for data: UnitData in [SKELETON, GOLEM]:
		for spot: Vector2 in [Vector2(800.0, 1500.0), Vector2(200.0, 1700.0), Vector2(1500.0, 2150.0)]:
			var sim: BattleSim = BattleSim.new()
			sim.setup([], WaveData.new(), 1)
			var enemy: BattleUnit = sim._add_unit(data, true, spot)
			var full: float = sim.keep_hp
			while sim.keep_hp == full and sim.result == Combat.Result.RUNNING:
				sim.step()
			var gap: float = enemy.position.distance_to(Field.nearest_keep_spot(enemy.position)) - data.body_radius
			check(sim.keep_hp < full and gap >= 0.0 and gap <= enemy.reach(), "%s: 바닥에 닿아서 때림 (%s에서)" % [data.display_name, spot])


func test_line_before_the_keep_did_not_move() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var placement: Placement = (main.get_node("RunFlow") as RunFlow).placement
	var zone: Rect2 = placement._make_zone(Combat.ZoneKind.KEEP, Field.KEEP - Vector2(0.0, Placement.KEEP_DISTANCE)).rect
	check(zone.get_center() == Vector2(800.0, 1500.0) and zone.end.y < 1620.0, "배치 자리는 그대로이고 그림에 가려지지 않음")
	main.free()


func test_units_before_the_keep_run_to_save_it() -> void:
	var melee: UnitData = load("res://data/units/slasher.tres")
	var ranged: UnitData = load("res://data/units/short_bowman.tres")
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	var golem: BattleUnit = sim._add_unit(GOLEM, true, Vector2(800.0, 1800.0))
	var guard: BattleUnit = sim._add_unit(melee, false, Vector2(800.0, 1500.0))
	var archer: BattleUnit = sim._add_unit(ranged, false, Vector2(900.0, 1500.0))
	var outside: BattleUnit = sim._add_unit(melee, false, Vector2(800.0, 800.0))
	sim.step()
	check(guard.position == guard.home, "아직 왕의 건물에 닿지 않은 먼 적은 쫓지 않음")
	while not sim.was_keep_hit:
		sim.step()
	while not sim._in_reach(guard, golem) and golem.hp > 0.0 and sim.result == Combat.Result.RUNNING:
		sim.step()
	check(golem.hp > 0.0 and sim._in_reach(guard, golem), "왕의 건물이 맞으면 달려가서 닿음")
	check(archer.position == archer.home and outside.position == outside.home, "멀리서 쏘는 유닛과 성벽 밖의 유닛은 자리를 지킴")
