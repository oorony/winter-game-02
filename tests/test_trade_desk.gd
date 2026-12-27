extends TestCase
## 펜촉으로 사고파는 창 (이슈 #98, #79)

const SWORD: ItemData = preload("res://data/items/sword.tres")
const ARMOR: ItemData = preload("res://data/items/armor.tres")


func _open_desk(state: RunState) -> TradeDesk:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var desk: TradeDesk = (load("res://ui/trade_desk.tscn") as PackedScene).instantiate()
	tree.root.add_child(desk)
	desk.open(state)
	return desk


func _card(desk: TradeDesk, title: String) -> TradeCard:
	for card: TradeCard in desk.cards.get_children():
		if card.title.begins_with(title):
			return card
	return null


## 카드는 누른 뒤에 다시 만들어지므로 한 프레임 기다린다
func _press(card: TradeCard) -> void:
	card.pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame


func test_press_to_trade() -> void:
	var state: RunState = RunState.new(RunFlow.RULES, 500.0, 1, RunFlow.VILLAGE, RunFlow.MORALE)
	var village: Village = state.village
	village.gold = 1
	village.wood = 3
	village.stone = 1
	village.food = 120
	state.items.append_array([SWORD, SWORD, ARMOR])
	var desk: TradeDesk = await _open_desk(state)
	check(_card(desk, "나무").title == "나무 3" and _card(desk, SWORD.display_name).title == "%s 2" % SWORD.display_name, "가진 수가 보임")
	check(_card(desk, "돌").disabled, "모자라면 못 누름")
	await _press(_card(desk, "나무"))
	check(village.wood == 1 and village.gold == 2 and _card(desk, "나무").disabled, "나무 2개를 금화 1에 팖")
	await _press(_card(desk, SWORD.display_name))
	check(state.items == [SWORD, ARMOR] and village.gold == 3 and desk.money_label.text == "금화 3", "아이템 하나를 팖")
	await _press(_card(desk, "식량 1"))
	check(village.food == 20 and village.gold == 4, "식량 100을 금화 1에 팖")
	for i: int in 4:
		await _press(_card(desk, "식량 사기"))
	check(village.food == 220 and village.gold == 0 and _card(desk, "식량 사기").disabled, "금화 1에 식량 50을 삼. 금화가 없으면 못 누름")
	for i: int in 7:
		desk.undo_button.pressed.emit()
	check(village.gold == 1 and village.wood == 3 and village.food == 120 and state.items == [SWORD, SWORD, ARMOR] and desk.undo_button.disabled, "되돌리기를 누른 만큼 거꾸로 되돌아감")
	await _press(_card(desk, "나무"))
	desk.open(state)
	check(desk.undo_button.disabled, "창을 다시 열면 지난 것은 못 되돌림")
	desk.queue_free()
