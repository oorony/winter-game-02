extends TestCase
## 성벽 위의 방어시설과 탄 병사 (이슈 #243, docs/defenses.md 2번)

const BALLISTA: DefenseData = preload("res://data/defenses/ballista.tres")
const OIL: DefenseData = preload("res://data/defenses/oil.tres")
const ARCHER: UnitData = preload("res://data/units/ranged.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const GIANT: UnitData = preload("res://data/enemies/giant.tres")


## 성벽의 2번 칸에 병사 한 명이 탄 시설 하나
func _tower(data: DefenseData, crew: UnitData) -> Zone:
	var zone: Zone = Zone.new()
	zone.kind = Combat.ZoneKind.WALL
	zone.rect = Rect2(Field.wall_cell_width() * 2.0, 960.0, Field.wall_cell_width(), 80.0)
	var defense: Defense = Defense.new(data)
	if crew != null:
		defense.board(crew)
	check(zone.place_defense(defense, Vector2i.ZERO), "성벽 위에 놓음")
	return zone


func _sim(zone: Zone, old_wall: BattleWall = null) -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([zone], WaveData.new(), 1, old_wall)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()


func test_crew_stands_in_its_defense() -> void:
	var zone: Zone = _tower(BALLISTA, ARCHER)
	var sim: BattleSim = _sim(zone)
	var body: BattleUnit = sim.defenses[0]
	var crew: BattleUnit = sim.crews[zone.defenses[0]]
	check(body.on_wall and crew.on_wall and crew.position == body.position and crew.covered_by == body.uid, "시설과 병사가 같은 자리에 섬")
	var empty: BattleSim = _sim(_tower(BALLISTA, null))
	check(empty.defenses.size() == 1 and empty.crews.is_empty(), "병사를 안 태워도 시설은 서 있음")


func test_only_the_oil_crew_keeps_fighting() -> void:
	for data: DefenseData in [BALLISTA, OIL]:
		var zone: Zone = _tower(data, ARCHER)
		var sim: BattleSim = _sim(zone)
		var enemy: BattleUnit = sim._add_unit(SKELETON, true, sim.defenses[0].position + Vector2(0.0, -200.0))
		var crew: BattleUnit = sim.crews.values()[0]
		var did_fight: bool = false
		for i: int in roundi(4.0 / BattleSim.TICK):
			sim.step()
			did_fight = did_fight or sim.events.any(func(event: Dictionary) -> bool: return event["type"] == &"attack" and event["from"] == crew.uid)
		check(enemy.hp < enemy.start_hp and did_fight == data.crew_fights, "%s에 탄 병사가 자기 무기로 싸우는지: %s" % [data.display_name, data.crew_fights])


func test_defense_is_hit_before_its_crew() -> void:
	var zone: Zone = _tower(BALLISTA, ARCHER)
	var sim: BattleSim = _sim(zone)
	var body: BattleUnit = sim.defenses[0]
	var crew: BattleUnit = sim.crews[zone.defenses[0]]
	var giant: BattleUnit = sim._add_unit(GIANT, true, Vector2(body.position.x, 850.0))
	check(giant.can_hit(body) and not giant.can_hit(crew), "시설이 서 있으면 병사는 맞지 않음")
	while body.hp > 0.0 and sim._ticks < 1000:
		sim.step()
		check(crew.hp == crew.start_hp, "시설이 대신 맞음")
	check(body.hp <= 0.0 and body not in sim.units and crew in sim.units and crew.on_wall and crew.covered_by == 0, "시설만 부서지고 병사는 그 자리에 남음")
	var before: float = giant.hp
	_run(sim, 1.0)
	check(giant.hp < before, "남은 병사는 다시 싸움")
	_run(sim, 10.0)
	check(crew.hp < crew.start_hp, "이제는 병사가 맞음")


func test_wall_collapse_takes_the_defense() -> void:
	var zone: Zone = _tower(BALLISTA, ARCHER)
	var sim: BattleSim = _sim(zone)
	var body: BattleUnit = sim.defenses[0]
	var crew: BattleUnit = sim.crews[zone.defenses[0]]
	for cell: int in [1, 2, 3]:
		sim._wall_hits[cell] = 100000.0
	_run(sim, 3.0)
	check(sim.wall.state_of(2) == BattleWall.State.COLLAPSED and body.hp <= 0.0, "칸이 무너지면 시설을 잃음")
	check(crew.hp <= 0.0 or (crew.place == Combat.Place.GROUND and crew.hp < crew.start_hp and crew.covered_by == 0), "병사는 다른 유닛처럼 떨어짐")
	var next: BattleSim = _sim(_tower(BALLISTA, ARCHER), sim.wall)
	check(next.defenses.is_empty() and next.crews.values()[0].place == Combat.Place.GROUND and next.crews.values()[0].covered_by == 0, "이미 무너진 칸이면 병사만 아래에서 시작함")


func test_what_is_written_back() -> void:
	var forge: Forge = Forge.new(load("res://data/forge.tres"), Village.new(RunFlow.VILLAGE), [], [])
	for how: String in ["다침", "시설이 부서짐", "병사가 쓰러짐"]:
		var zone: Zone = _tower(BALLISTA, ARCHER)
		var defense: Defense = zone.defenses[0]
		forge.defenses.assign([defense])
		var sim: BattleSim = _sim(zone)
		var body: BattleUnit = sim.defenses[0]
		var crew: BattleUnit = sim.crews[defense]
		body.hp = 0.0 if how == "시설이 부서짐" else 50.0
		if how == "병사가 쓰러짐":
			crew.hp = 0.0
		_run(sim, 0.1)
		var gone: Array[Defense] = forge.finish_battle(sim, [zone])
		match how:
			"다침":
				check(gone.is_empty() and defense.hp == 50.0 and defense.crew == ARCHER and zone.defenses == [defense], "다친 시설은 다친 채로 남고 병사도 타 있음")
			"시설이 부서짐":
				check(gone == [defense] and zone.defenses.is_empty() and defense.crew == null and zone.units == [ARCHER] and zone.cells == [Vector2i.ZERO], "부서진 시설은 사라지고, 살아남은 병사는 그 자리에 섬")
			"병사가 쓰러짐":
				check(gone.is_empty() and defense.crew == null and not defense.is_working(), "병사가 쓰러지면 빈 시설이 남음")


## 구역의 유닛과 순서가 어긋나면 엉뚱한 병사가 죽은 것으로 적힌다
func test_battle_view_does_not_mix_up_crew_and_units() -> void:
	var view: BattleView = load("res://scenes/main.tscn").instantiate().get_node("BattleView")
	var root: Node = view.get_parent()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var zone: Zone = _tower(BALLISTA, ARCHER)
	zone.add(ARCHER)
	zone.add(ARCHER)
	view.start([zone], WaveData.new(), 1)
	view.sim.units[1].hp = 0.0
	check(view.sim.units.size() == 4 and view._placed.size() == 3, "시설은 빼고, 탄 병사는 피해 표에 넣음")
	check(view.placed_alive() == [true, false], "구역의 유닛만 순서대로 셈")
	root.free()
