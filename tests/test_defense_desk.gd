extends TestCase
## 방어시설을 만들고, 놓고, 태우고, 고치는 화면 (이슈 #247)

const BALLISTA: DefenseData = preload("res://data/defenses/ballista.tres")
const CATAPULT: DefenseData = preload("res://data/defenses/catapult.tres")
const BARRICADE: DefenseData = preload("res://data/defenses/barricade.tres")
const ARCHER: UnitData = preload("res://data/units/ranged.tres")
const FRIDA: UnitData = preload("res://data/units/frida.tres")


func _add(path: String) -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var node: Node = (load(path) as PackedScene).instantiate()
	tree.root.add_child(node)
	return node


## 궁병 셋과 정예 하나, 주어진 방어시설이 대기 중인 배치 화면
func _screen(kinds: Array[DefenseData]) -> Placement:
	var screen: Placement = await _add("res://scenes/placement/placement.tscn")
	screen.board.defenses.clear()
	for kind: DefenseData in kinds:
		screen.board.defenses.append(Defense.new(kind))
	var units: Array[UnitData] = [ARCHER.duplicate(), ARCHER.duplicate(), ARCHER.duplicate(), FRIDA.duplicate()]
	screen.board.reset(units)
	return screen


func _zone(board: PlacementBoard, kind: Combat.ZoneKind) -> Zone:
	return board.zones.filter(func(zone: Zone) -> bool: return zone.kind == kind)[0]


func _view(screen: Placement, zone: Zone) -> ZoneView:
	return screen.zone_layer.get_child(screen.board.zones.find(zone))


## 구역의 칸 하나를 눌렀다 뗀다
func _click(view: ZoneView, cell: Vector2i) -> void:
	for is_down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = is_down
		event.position = (Vector2(cell) + Vector2.ONE / 2.0) * view._zone.slot_size()
		view._gui_input(event)


func _cards(screen: Placement) -> Array:
	return screen.waiting_list.chips.get_children().filter(func(chip: Control) -> bool: return chip is DefenseChip)


func test_place_seat_and_take_out_by_clicks() -> void:
	var screen: Placement = await _screen([BALLISTA, BALLISTA, BARRICADE])
	var board: PlacementBoard = screen.board
	var wall: Zone = _zone(board, Combat.ZoneKind.WALL)
	var view: ZoneView = _view(screen, wall)
	check(_cards(screen).map(func(card: DefenseChip) -> int: return card.count) == [2, 1], "종류마다 카드 하나에 남은 수가 보임")
	board.pick_defense(BALLISTA)
	_click(view, Vector2i(0, 0))
	check(wall.defenses.size() == 1 and _cards(screen)[0].count == 1 and board.picked_defense == BALLISTA, "누른 칸에 놓이고 카드는 켜져 있음")
	_click(view, Vector2i(3, 0))
	check(wall.defenses.size() == 2 and board.picked_defense == null and _cards(screen).size() == 1, "다 놓으면 카드가 꺼지고 사라짐")
	var first: Defense = wall.defenses[0]
	var elite: UnitData = board.waiting[3]
	board.pick(elite)
	_click(view, Vector2i(0, 0))
	check(first.crew == null and first in wall.defenses and board.picked == elite, "정예는 못 타고, 시설도 그대로")
	board.pick(board.waiting[0])
	_click(view, Vector2i(1, 1))
	check(first.crew != null and board.waiting.size() == 3 and first.crew not in board.waiting, "빈 시설을 누르면 고른 병종의 병사가 탐")
	var soldier: UnitData = first.crew
	check(not board.move(soldier, null, wall) and board.placed_count() == 1 and board.unit_count() == 4, "탄 병사는 다른 자리에 또 놓을 수 없고, 수에는 들어감")
	board.forget_pick()
	_click(view, Vector2i(0, 0))
	check(first.crew == null and soldier in board.waiting and first in wall.defenses, "한 번 누르면 병사가 내림")
	_click(view, Vector2i(0, 0))
	check(first not in wall.defenses and board.waiting_defenses().size() == 2, "빈 시설을 누르면 거둬짐")
	screen.queue_free()


func test_painting_seats_soldiers() -> void:
	var screen: Placement = await _screen([BALLISTA])
	var board: PlacementBoard = screen.board
	var wall: Zone = _zone(board, Combat.ZoneKind.WALL)
	board.place_defense(board.defenses[0], wall, Vector2i.ZERO)
	board.pick(board.waiting[0])
	var row: float = wall.rect.position.y + wall.slot_size().y / 2.0
	board.paint(Vector2(wall.rect.position.x + 2.0, row), Vector2(wall.rect.end.x - 2.0, row))
	check(board.defenses[0].crew != null and wall.units.size() == 2 and board.waiting.size() == 1, "지나가면 빈 시설에 한 명 타고 빈칸에도 한 명씩 섬")
	screen.queue_free()


func test_wrong_places_say_why() -> void:
	var kinds: Array[DefenseData] = [BALLISTA]
	for i: int in 7:
		kinds.append(BARRICADE)
	var screen: Placement = await _screen(kinds)
	var board: PlacementBoard = screen.board
	var wall: Zone = _zone(board, Combat.ZoneKind.WALL)
	var gate: Zone = _zone(board, Combat.ZoneKind.GATE)
	check("성벽 위" in board.why_not(board.defenses[0], gate, Vector2i.ZERO) and "성벽 앞" in board.why_not(board.defenses[1], wall, Vector2i.ZERO), "놓는 구역이 아니면 까닭을 알려줌")
	for i: int in 6:
		check(board.place_defense(board.defenses[i + 1], gate, Vector2i(i * 2, 0)), "바리케이드 %d" % (i + 1))
	check(not board.place_defense(board.defenses[7], gate, Vector2i(20, 0)) and "6개" in board.why_not(board.defenses[7], gate, Vector2i(20, 0)), "여섯 개까지만")
	check(board.place_defense(board.defenses[1], gate, Vector2i(30, 1)) and gate.defenses.size() == 6, "여섯 개여도 옮길 수는 있음")
	var view: ZoneView = _view(screen, gate)
	view._show_seat(ARCHER, (Vector2(30.5, 1.5)) * gate.slot_size())
	check("타지 않습니다" in screen.hint_label.text, "바리케이드에는 병사가 타지 않는다고 알려줌")
	screen.queue_free()


func test_moving_keeps_the_crew() -> void:
	var screen: Placement = await _screen([BALLISTA])
	var board: PlacementBoard = screen.board
	var walls: Array[Zone] = board.zones.filter(func(zone: Zone) -> bool: return zone.kind == Combat.ZoneKind.WALL)
	var ballista: Defense = board.defenses[0]
	board.place_defense(ballista, walls[0], Vector2i.ZERO)
	var soldier: UnitData = board.waiting[0]
	board.seat(soldier, null, ballista)
	var chip: DefenseChip = DefenseChip.new(ballista, walls[0], Vector2i.ZERO)
	var there: Vector2 = Vector2(2.0, 1.0) * walls[1].slot_size()
	var view: ZoneView = _view(screen, walls[1])
	check(view._can_drop_data(there, chip), "다른 칸으로 끌 수 있음")
	view._drop_data(there, chip)
	check(walls[0].defenses.is_empty() and walls[1].defenses == [ballista] and ballista.crew == soldier, "탄 채로 옮겨짐")
	screen.waiting_list._drop_data(Vector2.ZERO, chip)
	check(walls[1].defenses.is_empty() and soldier in board.waiting and board.waiting.size() == 4, "대기 목록에 끌어다 놓으면 시설과 병사가 모두 돌아옴")
	chip.free()
	screen.queue_free()


func test_crew_can_be_called_away_and_filled_again() -> void:
	var screen: Placement = await _screen([BALLISTA])
	var board: PlacementBoard = screen.board
	board.place_defense(board.defenses[0], _zone(board, Combat.ZoneKind.WALL), Vector2i.ZERO)
	board.fill()
	var soldier: UnitData = board.defenses[0].crew
	check(soldier != null and not soldier.is_elite and board.waiting.is_empty() and board.placed_count() == 4, "자동 채우기가 빈 시설에도 병사를 태움")
	check(soldier in board.all_units() and soldier in board.scout_units(), "탄 병사도 훈련과 정찰에 보낼 수 있음")
	board.call_back([soldier])
	check(board.defenses[0].crew == null and board.waiting == [soldier], "정찰을 보내면 시설에서 내림")
	screen.queue_free()


func _state() -> RunState:
	var state: RunState = RunState.new(RunFlow.RULES, 500.0, 1, RunFlow.VILLAGE)
	state.village.gold = 20
	state.village.wood = 20
	state.village.stone = 20
	state.buildings.built.append(Buildings.Kind.FORGE)
	return state


func test_forge_desk_makes_defenses() -> void:
	var desk: ForgeDesk = await _add("res://ui/forge_desk.tscn")
	var state: RunState = _state()
	state.builders.crew.add_farmer(Crafter.Skill.SMITH)
	desk.open_forge(state, [], [])
	desk.defense_tab.pressed.emit()
	var card: Callable = func(data: DefenseData) -> TradeCard:
		return desk.item_cards.get_children().filter(func(one: TradeCard) -> bool: return one.item_id == data.id)[0]
	check(desk.item_cards.get_child_count() == state.forge.rules.defenses.size() and card.call(BARRICADE).disabled and "내일" in card.call(BARRICADE).note, "아직 안 열린 것은 까닭이 보임")
	state.forge.open_defenses(false)
	desk._refresh()
	check(not card.call(BARRICADE).disabled and "4개씩" in card.call(BARRICADE).note and "나무 4" in card.call(BARRICADE).note, "1회용과 드는 재료가 보임")
	check(card.call(CATAPULT).disabled and "석공" in card.call(CATAPULT).note, "투석기는 목수나 석공이 있어야 함")
	card.call(BARRICADE).pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame
	check(state.forge.making_defense == BARRICADE and "3일 남음" in card.call(BARRICADE).note and card.call(BALLISTA).disabled, "누르면 만들기 시작하고, 한 번에 하나만")
	for i: int in 3:
		state.end_day()
	desk._refresh()
	check("가진 것 4" in card.call(BARRICADE).note, "다 되면 가진 수가 늘어남")
	desk.queue_free()


func test_builders_fix_damaged_defenses() -> void:
	var state: RunState = _state()
	var ballista: Defense = Defense.new(BALLISTA)
	var barricade: Defense = Defense.new(BARRICADE)
	ballista.hp = 60.0
	barricade.hp = 60.0
	state.forge.defenses.append_array([ballista, barricade])
	check(state.builders.damaged_defenses() == [ballista] and state.builders.fix(ballista) == null, "1회용은 안 고치고, 사람이 없으면 못 고침")
	state.builders.crew.add_farmer(Crafter.Skill.BUILD)
	var desk: BuilderDesk = await _add("res://ui/builder_desk.tscn")
	var note: WorkNote = await _add("res://ui/work_note.tscn")
	desk.defense_picked.connect(func(defense: Defense) -> void: note.open_fix(state.builders, defense))
	desk.open(state.builders, [])
	var card: TradeCard = desk.plans_box.get_child(0)
	check("체력 30%" in card.note and not card.disabled, "건설소에 다친 시설이 보임")
	card.pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame
	check("발리스타" in note.title_label.text and "금화 2" in note.start_button.text, "누르면 드는 금화가 보임")
	note.job_started.connect(func(job: DayJob) -> void: state.jobs.append(job))
	note.start_button.pressed.emit()
	check(state.village.gold == 18 and state.jobs.size() == 1 and state.builders.damaged_defenses().is_empty(), "수리를 시작함")
	for i: int in Builders.REPAIR.defense_days:
		state.end_day()
	check(ballista.hp == BALLISTA.max_hp and state.builders.idle() == 1, "날이 지나면 다 나음")
	desk.queue_free()
	note.queue_free()
