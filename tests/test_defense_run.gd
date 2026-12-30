extends TestCase
## 방어시설을 하루하루의 흐름과 전투 뒤에 잇는 것 (이슈 #243, docs/defenses.md 2, 6번)

const BALLISTA: DefenseData = preload("res://data/defenses/ballista.tres")
const CATAPULT: DefenseData = preload("res://data/defenses/catapult.tres")
const BARRICADE: DefenseData = preload("res://data/defenses/barricade.tres")
const SWORD: ItemData = preload("res://data/items/sword.tres")
const ARCHER: UnitData = preload("res://data/units/ranged.tres")
const BORIS: UnitData = preload("res://data/units/boris.tres")
const TEST_RECORD: String = "user://test_defense_run.cfg"


## 방어시설을 만들 수 있고, 한 명이 앉은 대장간이 있는 판
func _state() -> RunState:
	var state: RunState = RunState.new(RunFlow.RULES, 500.0, 1, RunFlow.VILLAGE)
	_add_defenses(state)
	state.village.gold = 20
	state.village.wood = 20
	state.village.stone = 20
	state.buildings.built.append(Buildings.Kind.FORGE)
	check(state.builders.crew.add_farmer(Crafter.Skill.SMITH) != null, "대장간에 앉음")
	return state


func _add_defenses(state: RunState) -> void:
	state.forge.rules = state.forge.rules.duplicate()
	state.forge.rules.defenses = [BARRICADE, BALLISTA, CATAPULT]


func _opened(state: RunState) -> Array:
	return state.letters.map(func(letter: Letter) -> String: return letter.title).filter(func(title: String) -> bool: return title.begins_with("새로 열림"))


func _open_main() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("RunFlow").record = BestRecord.new(TEST_RECORD)
	tree.root.add_child(main)
	return main


## 만들어 둔 시설에 대기 중인 병사 한 명을 태워 놓는다
func _put(flow: RunFlow, data: DefenseData, zone: Zone, cell: Vector2i) -> Defense:
	var board: PlacementBoard = flow.placement.board
	var defense: Defense = Defense.new(data)
	flow.state.forge.defenses.append(defense)
	if data.needs_crew:
		var soldier: UnitData = board.waiting.filter(func(unit: UnitData) -> bool: return not unit.is_elite)[0]
		board.waiting.erase(soldier)
		defense.board(soldier)
	check(zone.place_defense(defense, cell), "%s을 놓음" % data.display_name)
	return defense


func test_letters_tell_what_opened() -> void:
	var state: RunState = _state()
	state.buildings.built.erase(Buildings.Kind.FORGE)
	state.end_day()
	check(_opened(state).is_empty(), "대장간이 없으면 안 열림")
	state.buildings.built.append(Buildings.Kind.FORGE)
	state.end_day()
	check(_opened(state) == ["새로 열림: 바리케이드, 발리스타"], "같은 날 열린 것은 서류 한 장으로 알림")
	state.roster.add(BORIS, 1)
	state.end_day()
	check(_opened(state).back() == "새로 열림: 투석기" and _opened(state).size() == 2, "석공이 오면 투석기가 열림")


func test_making_takes_days_and_a_worker() -> void:
	var state: RunState = _state()
	state.forge.open_defenses(false)
	check(not state.make_defense(CATAPULT) and state.jobs.is_empty() and state.forge_days_left() == 0, "안 열린 것은 못 만듦")
	check(state.make_defense(BARRICADE) and state.forge_days_left() == 3, "만들기 시작함")
	check(state.builders.crew.idle_at(Crafter.Skill.SMITH).is_empty() and not state.make_item(SWORD) and not state.make_defense(BALLISTA), "앉은 사람이 바쁘고, 다른 것은 못 만듦")
	for i: int in 3:
		check(state.forge.defenses.is_empty(), "아직 다 안 됨")
		state.end_day()
	check(state.forge.defenses.size() == 4 and state.forge_days_left() == 0, "3일 뒤에 4개가 나옴")
	check(state.make_item(SWORD) and state.forge_days_left() == 3, "이어서 장비를 만들 수 있음")


func test_after_a_battle() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	var board: PlacementBoard = flow.placement.board
	var before: int = flow._soldiers()
	var walls: Array[Zone] = board.zones.filter(func(zone: Zone) -> bool: return zone.kind == Combat.ZoneKind.WALL)
	var gate: Zone = board.zones.filter(func(zone: Zone) -> bool: return zone.kind == Combat.ZoneKind.GATE)[0]
	var kept: Defense = _put(flow, BALLISTA, walls[1], Vector2i.ZERO)
	var broken: Defense = _put(flow, BALLISTA, walls[2], Vector2i(2, 0))
	var empty: Defense = _put(flow, CATAPULT, walls[3], Vector2i.ZERO)
	var fresh: Defense = _put(flow, BARRICADE, gate, Vector2i(10, 0))
	var hit: Defense = _put(flow, BARRICADE, gate, Vector2i(20, 0))
	# 시설이 부서진 구역에 다른 유닛도 있다. 순서가 어긋나면 엉뚱한 유닛이 빠진다
	var other: UnitData = board.waiting[0]
	board.move(other, null, walls[2])
	check(flow._soldiers() == before, "탄 병사도 식량을 먹는 수에 들어감")
	var survivor: UnitData = broken.crew
	var lost: UnitData = empty.crew
	flow._on_battle_started(board.zones, flow.state.wave)
	flow.battle_view.set_process(false)
	var sim: BattleSim = flow.battle_view.sim
	for body: BattleUnit in sim.defenses:
		if body.defense == broken:
			body.hp = 0.0
		elif body.defense == hit:
			body.hp -= 10.0
			body.lowest_hp = body.hp
	var fallen: BattleUnit = sim.crews[empty]
	fallen.hp = 0.0
	sim.units.erase(fallen)
	sim.result = Combat.Result.WIN
	check(flow._fallen_text().ends_with(ScoutPaper.count_names([lost])), "잃은 유닛에 탄 병사도 나옴: %s" % flow._fallen_text())
	flow._on_battle_closed()
	check(flow.state.forge.defenses == [kept, empty, fresh], "부서진 시설과 맞은 바리케이드만 사라짐")
	check(walls[1].defenses == [kept] and kept.crew != null and gate.defenses == [fresh], "남은 시설은 병사를 태운 채 다음 웨이브에도 그 자리에 있음")
	check(walls[2].defenses.is_empty() and survivor in walls[2].units and other in walls[2].units and walls[2].cells[walls[2].units.find(survivor)] == Vector2i(2, 0), "시설만 부서지면 병사는 그 자리에 섬")
	check(empty.crew == null and flow.state.graves.size() == 1 and flow.state.graves[0].unit == lost and flow.state.roster.soldier_of(lost) == null, "쓰러진 병사는 묘지로 감")
	check(flow._soldiers() == before - 1, "죽은 한 명만 줄어듦")
	flow.start_run()
	check(board.zones.all(func(zone: Zone) -> bool: return zone.defenses.is_empty()) and flow.state.forge.defenses.is_empty(), "새 판에는 지난 판의 시설이 없음")
	main.free()
	DirAccess.remove_absolute(TEST_RECORD)
