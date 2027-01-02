extends TestCase
## 병력 명부와 묘지 (이슈 #58 후기)

const PETER: UnitData = preload("res://data/units/peter.tres")
const SWORD: ItemData = preload("res://data/items/sword.tres")
const RECORD: String = "user://test_roster_book.cfg"


func _open_flow() -> RunFlow:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new(RECORD)
	tree.root.add_child(main)
	flow.state.events.rules = TownEventRules.new()
	return flow


func _close_flow(flow: RunFlow) -> void:
	flow.get_parent().free()
	DirAccess.remove_absolute(RECORD)


func _press(button: BaseButton) -> void:
	button.pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame


func _rows(book: RosterBook) -> Array:
	return book.rows.get_children().filter(func(child: Node) -> bool: return child is RosterRow)


## 능력치 칸의 이름과 숫자
func _stats(book: RosterBook) -> Dictionary:
	var stats: Dictionary = {}
	for cell: StatCell in book.attack_grid.get_children() + book.defense_grid.get_children():
		stats[cell.stat] = cell.value
	return stats


func test_book_shows_everyone_and_gear() -> void:
	var flow: RunFlow = await _open_flow()
	var state: RunState = flow.state
	var peter: UnitData = state.roster.add(PETER, 1).unit
	flow.placement.board.refill(flow.placement.board.waiting + ([peter] as Array[UnitData]))
	state.items.append(SWORD)
	flow.office.book.pressed.emit()
	var book: RosterBook = flow.roster_book
	check(book.visible and flow.cover.visible and _rows(book).size() == state.roster.all().size(), "책을 누르면 모든 유닛이 보임")
	var first: RosterRow = _rows(book)[0]
	check(first.soldier.unit == peter and first.doing.is_empty() and first.is_picked and "목수" in book.job_label.text and book.name_label.text == peter.display_name, "정예가 앞에 오고 목수인지 보임")
	check(book.numbers["정예"] == 1 and book.numbers["인구"] == state.village.people, "정예와 인구의 수")
	var stats: Dictionary = _stats(book)
	check(stats["AD"] == UnitInfo._number(peter.stats.ad) and stats["방어력"] == UnitInfo._number(peter.stats.armor), "능력치가 이름과 값의 칸으로 보임")
	check((book.skill_box.get_child(0) as SkillCard).skill == peter.skills[0], "기술이 보임")
	await _press(book.stock_box.get_child(0))
	check(peter.items == [SWORD] and state.items.is_empty() and (book.worn_box.get_child(0) as GearButton).item == SWORD, "남은 장비를 누르면 낌")
	await _press(book.worn_box.get_child(0))
	check(peter.items.is_empty() and state.items == [SWORD], "낀 장비를 누르면 빠짐")
	state.training.is_resting = false
	state.training.train(peter)
	await _press(_rows(book)[1])
	check("훈련 중" in (_rows(book)[0] as RosterRow).doing and not book.gear_box.visible, "하는 일이 보이고, 병사에게는 장비 칸이 없음")
	state.training.leave(peter)
	state.send_scouts(ScoutMission.new(preload("res://data/scout.tres"), [peter], 1, ScoutMission.Danger.LOW))
	await _press(_rows(book)[0])
	check("정찰 중" in (_rows(book)[0] as RosterRow).doing and (book.stock_box.get_child(0) as GearButton).disabled, "정찰을 나가 있으면 보이기만 하고 장비는 못 바꿈")
	book.close_button.pressed.emit()
	check(not flow.cover.visible, "닫힘")
	_close_flow(flow)


## 어떤 장비를 둘 껴도 칸의 수, 자리, 크기가 그대로이고 숫자만 바뀐다
func test_gear_does_not_move_the_page() -> void:
	var flow: RunFlow = await _open_flow()
	var soldier: Soldier = flow.state.roster.add(preload("res://data/units/martin.tres"), 1)
	flow.office.book.pressed.emit()
	var book: RosterBook = flow.roster_book
	var items: Array[ItemData] = []
	for file: String in DirAccess.get_files_at("res://data/items"):
		if file.trim_suffix(".remap").ends_with(".tres"):
			items.append(load("res://data/items/" + file.trim_suffix(".remap")))
	var layouts: Dictionary = {}
	for first: ItemData in items:
		check(first.id in GearButton.PICTURES, "%s: 장비 그림이 있음" % first.display_name)
		for second: ItemData in items:
			soldier.equip(first)
			soldier.equip(second)
			book._refresh()
			await (Engine.get_main_loop() as SceneTree).process_frame
			var boxes: Array = []
			for box: Container in [book.attack_grid, book.defense_grid, book.skill_box, book.worn_box]:
				boxes.append_array(box.get_children().map(func(child: Control) -> Rect2: return child.get_global_rect()))
			layouts[str(boxes)] = true
			check(_stats(book) == UnitInfo.stat_values(soldier.unit), "%s, %s: 숫자가 지금 능력치와 같음" % [first.display_name, second.display_name])
			soldier.unequip(second)
			soldier.unequip(first)
	check(layouts.size() == 1, "장비를 껴도 배치가 그대로임 (%d가지)" % layouts.size())
	_close_flow(flow)


## 모든 아군 유닛의 글이 정해진 자리 안에 들어간다
func test_every_unit_fits_in_the_book() -> void:
	var flow: RunFlow = await _open_flow()
	var book: RosterBook = flow.roster_book
	for file: String in DirAccess.get_files_at("res://data/units"):
		if not file.trim_suffix(".remap").ends_with(".tres"):
			continue
		var soldier: Soldier = flow.state.roster.add(load("res://data/units/" + file.trim_suffix(".remap")), 1)
		book.open(flow.state)
		book._pick(soldier)
		await (Engine.get_main_loop() as SceneTree).process_frame
		var unit: UnitData = soldier.unit
		check(BookArt.width_of(book, unit.display_name) < 180.0, "%s: 이름이 레벨과 안 겹침" % unit.display_name)
		for card: Node in book.skill_box.get_children():
			if card is SkillCard:
				check(BookArt.width_of(book, card.skill.display_name) + BookArt.width_of(book, card.power()) + 40.0 < card.size.x, "%s: 기술 이름이 위력과 안 겹침" % unit.display_name)
		check(book.page.custom_minimum_size.y <= book.detail.size.y, "%s: 스크롤 없이 한눈에 보임 (%d)" % [unit.display_name, book.page.custom_minimum_size.y])
	_close_flow(flow)


func test_the_dead_get_graves() -> void:
	var flow: RunFlow = await _open_flow()
	var state: RunState = flow.state
	var soldier: Soldier = state.roster.soldier_of(flow.placement.board.waiting[0])
	soldier.level = 4
	state.wave_number = 3
	state._forget([soldier.unit], "정찰")
	var grave: Grave = state.graves[0]
	check(state.graves.size() == 1 and grave.unit == soldier.unit and grave.level == 4 and grave.wave == 3 and grave.place == "정찰", "누가 몇 레벨에 어디서 죽었는지 남음")
	flow._show_day()
	flow.town.building_opened.emit(Buildings.Kind.GRAVE)
	check(flow.graveyard.visible and flow.graveyard.stones.get_child_count() == 1 and "1명" in flow.graveyard.count_label.text, "묘지를 누르면 비석이 보임")
	check(flow.town.places.back().graves == 1, "마을의 묘지에도 비석이 생김")
	flow.start_run()
	check(flow.state.graves.is_empty(), "새 판에는 없음")
	_close_flow(flow)


## 정찰에서 죽은 유닛이 하루 보고에 바로 나온다. 정찰 보고를 읽지 않아도 알 수 있다
func test_scouts_that_died_are_in_the_day_report() -> void:
	var flow: RunFlow = await _open_flow()
	var state: RunState = flow.state
	var rules: ScoutRules = (load("res://data/scout.tres") as ScoutRules).duplicate()
	rules.strong_death = [1.0, 1.0]
	rules.weak_death = [1.0, 1.0]
	var lost: Array[UnitData] = flow.placement.board.waiting.slice(0, 2)
	var count: int = state.roster.all().size()
	flow._on_mission_sent(ScoutMission.new(rules, lost, 1, ScoutMission.Danger.LOW))
	flow.office.day_ended.emit()
	check("잃은 유닛: %s" % ScoutPaper.count_names(lost) in flow.day_paper.village_label.text, "하루 보고에 누가 죽었는지 나옴")
	check(state.graves.size() == 2 and state.roster.all().size() == count - 2, "묘지에도 두 명")
	_close_flow(flow)


func test_the_fallen_are_shown_after_the_battle() -> void:
	var flow: RunFlow = await _open_flow()
	var board: PlacementBoard = flow.placement.board
	board.zones[0].add(board.waiting[0])
	board.zones[0].add(board.waiting[1])
	flow._on_battle_started(board.zones, flow.state.wave)
	check(flow._fallen_text() == "잃은 유닛: 없음", "아무도 안 죽었으면 없음")
	flow.battle_view._placed[1].hp = 0.0
	check(flow._fallen_text() == "잃은 유닛: %s 1" % board.placed_units()[1].display_name and flow._fallen_text() in flow._reward_text(flow._reward()), "승리 화면에 누가 죽었는지 나옴")
	_close_flow(flow)


func test_glossary_opens_over_other_windows() -> void:
	var flow: RunFlow = await _open_flow()
	flow.office.book.pressed.emit()
	flow.roster_book.glossary_button.pressed.emit()
	check(flow.glossary.visible and flow.roster_book.visible, "명부 위에 용어사전이 뜸")
	flow.glossary.close_button.pressed.emit()
	check(not flow.glossary.visible and flow.roster_book.visible, "닫으면 보던 명부가 그대로 있음")
	flow._close_windows()
	flow.glossary_button.pressed.emit()
	check(flow.glossary.visible and flow.glossary.list.get_child_count() == Glossary.TERMS.size() * 2, "화면 위의 단추로도 열리고 모든 용어가 있음")
	_close_flow(flow)


## 병력 명부의 칸에 나오는 말은 모두 용어사전에서 찾을 수 있다
func test_every_stat_is_in_the_glossary() -> void:
	for name: String in RosterBook.ATTACK_STATS.keys() + RosterBook.DEFENSE_STATS.keys():
		var stat: String = name.trim_suffix(" 방어")
		check(stat in Glossary.TERMS or stat == "이동 속도", "%s: 용어사전에 있음" % stat)
