extends TestCase
## 대장간 창: 만들고 정예에게 끼우기 (이슈 #51). 규칙은 docs/smithy.md

const BORIS: UnitData = preload("res://data/units/boris.tres")
const FRIDA: UnitData = preload("res://data/units/frida.tres")
const SWORD: ItemData = preload("res://data/items/sword.tres")
const STAFF: ItemData = preload("res://data/items/staff.tres")


func _open_desk() -> ForgeDesk:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var desk: ForgeDesk = (load("res://ui/forge_desk.tscn") as PackedScene).instantiate()
	tree.root.add_child(desk)
	var state: RunState = RunState.new(RunFlow.RULES, 500.0, 1, RunFlow.VILLAGE, RunFlow.MORALE, RunFlow.GROWTH)
	state.village.wood = 10
	state.village.stone = 10
	state.buildings.built.append(Buildings.Kind.FORGE)
	var elites: Array[UnitData] = [state.roster.add(BORIS, 1).unit]
	desk.open_forge(state, elites, elites)
	return desk


## 누른 칸은 다시 만들어지므로 한 프레임 기다린다
func _press(button: BaseButton) -> void:
	button.pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame


func _item(desk: ForgeDesk, item: ItemData) -> TradeCard:
	return desk.item_cards.get_children().filter(func(card: TradeCard) -> bool: return card.item_id == item.id)[0]


func test_one_smith_makes_items() -> void:
	var desk: ForgeDesk = await _open_desk()
	var state: RunState = desk._state
	check(desk.slots.get_child_count() == 1 and desk.item_cards.get_children().all(func(card: TradeCard) -> bool: return card.disabled), "자리는 하나이고, 사람이 없으면 못 만듦")
	check(not state.make_item(SWORD) and state.jobs.is_empty(), "사람이 없으면 시작되지 않음")
	await _press(desk.slots.get_child(0))
	await _press(desk.picker_cards.get_child(0))
	check(not _item(desk, SWORD).disabled and _item(desk, STAFF).disabled and "마법사 필요" in _item(desk, STAFF).note, "앉히면 만들 수 있고, 지팡이는 마법사가 있어야 함")
	check("AD +6" in _item(desk, SWORD).note and "나무 2 돌 1" in _item(desk, SWORD).note, "효과와 드는 재료가 보임")
	await _press(_item(desk, SWORD))
	check(state.jobs.size() == 1 and state.village.wood == 8 and "3일 남음" in _item(desk, SWORD).note, "누르면 만들기 시작하고 남은 날이 보임")
	check(desk.item_cards.get_children().all(func(card: TradeCard) -> bool: return card.disabled) and (desk.slots.get_child(0) as WorkerSlot).disabled, "한 번에 하나이고, 일하는 사람은 못 뺌")
	state.roster.add(FRIDA, 1)
	for i: int in 3:
		state.end_day()
	check(state.items == [SWORD] and state.builders.crew.at(Crafter.Skill.SMITH)[0].experience(Crafter.Skill.SMITH) + state.builders.crew.at(Crafter.Skill.SMITH)[0].level(Crafter.Skill.SMITH) > 1.0, "다 되면 창고에 들어가고 대장 기술이 오름")
	desk._refresh()
	check(not _item(desk, STAFF).disabled, "마법사가 오면 다음 날 지팡이가 열림")
	desk.queue_free()


func test_pick_an_item_then_an_elite() -> void:
	var desk: ForgeDesk = await _open_desk()
	var state: RunState = desk._state
	state.items.append_array([SWORD, SWORD, SWORD])
	desk._refresh()
	var unit: UnitData = desk._wearers[0]
	var ad: float = unit.stats.ad
	await _press(desk.elite_cards.get_child(0).get_child(0))
	check(unit.items.is_empty(), "장비를 고르지 않으면 아무 일도 없음")
	await _press(desk.stock_box.get_child(0))
	await _press(desk.elite_cards.get_child(0).get_child(0))
	await _press(desk.elite_cards.get_child(0).get_child(0))
	check(unit.items == [SWORD, SWORD] and state.items == [SWORD] and unit.stats.ad == ad + 12.0, "고른 장비를 이어서 두 개까지 낌")
	check((desk.elite_cards.get_child(0).get_child(0) as TrainingCard).disabled, "다 차면 못 누름")
	await _press(desk.elite_cards.get_child(0).get_child(1))
	check(unit.items == [SWORD] and state.items.size() == 2, "낀 장비를 누르면 빠짐")
	desk.queue_free()


func test_bone_gear_has_its_own_tab() -> void:
	var desk: ForgeDesk = await _open_desk()
	check(not desk.bone_tab.visible and desk.item_cards.get_child_count() == 5, "뼈를 얻기 전에는 나무 장비만")
	desk._state.village.bone = 2
	desk._refresh()
	await _press(desk.bone_tab)
	check(desk.bone_tab.visible and desk.item_cards.get_child_count() == 4 and "연구 필요" in (desk.item_cards.get_child(0) as TradeCard).note, "뼈를 누르면 뼈 장비 4개와 연구가 필요하다는 말")
	await _press(desk.wood_tab)
	check(desk.item_cards.get_child_count() == 5, "다시 나무 장비")
	check(not desk.iron_tab.visible, "철을 얻기 전에는 철 장비를 숨김")
	desk._state.village.iron = 2
	desk._refresh()
	await _press(desk.iron_tab)
	check(desk.item_cards.get_child_count() == 4 and "연구 필요" in (desk.item_cards.get_child(0) as TradeCard).note, "철을 누르면 철 장비 4개")
	desk._state.forge.opened.append_array(desk._state.forge.locked_iron_items())
	desk._refresh()
	check("철 2" in (desk.item_cards.get_child(0) as TradeCard).note and "무게 +1" in (desk.item_cards.get_child(2) as TradeCard).note, "열리면 드는 철과 무게가 보임")
	desk.queue_free()
