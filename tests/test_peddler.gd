extends TestCase
## 떠돌이 상인과 축제 (이슈 #211). 규칙은 docs/events.md 2번과 3번

const RULES: TownEventRules = preload("res://data/town_events.tres")


func _state(rules: TownEventRules = TownEventRules.new(), random_seed: int = 1) -> RunState:
	var state: RunState = RunState.new(RunFlow.RULES, 500.0, random_seed, RunFlow.VILLAGE, RunFlow.MORALE, RunFlow.GROWTH, RunFlow.TRAINING, RunFlow.INN)
	state.events.rules = rules
	return state


## 첫날 밤에 반드시 상인이 오는 판
func _state_with_peddler(random_seed: int = 1) -> RunState:
	var rules: TownEventRules = RULES.duplicate()
	rules.chance = 1.0
	rules.weights = {TownEvent.Kind.PEDDLER: 1.0}
	var state: RunState = _state(rules, random_seed)
	state.begin_prep()
	# 나쁜 일이 뽑힌 날에는 아무 일도 없으므로 올 때까지 보낸다
	for i: int in 50:
		if state.peddler == null:
			state.end_day()
	state.village.gold = 100
	return state


func test_peddler_brings_materials_and_gear() -> void:
	var goods: Array[ItemData] = Builders.FORGE.items
	for random_seed: int in 30:
		var offers: Array[Peddler.Offer] = Peddler.new(RULES, goods, random_seed).offers
		var bones: Array = offers.filter(func(offer: Peddler.Offer) -> bool: return offer.ware == Peddler.Ware.BONE)
		var gear: Array = offers.filter(func(offer: Peddler.Offer) -> bool: return offer.ware == Peddler.Ware.ITEM)
		var irons: Array = offers.filter(func(offer: Peddler.Offer) -> bool: return offer.ware == Peddler.Ware.IRON)
		check(offers.size() == 3 and bones.size() == 1 and irons.size() == 1 and gear.size() == 1, "철, 뼈, 장비를 하나씩")
		check(irons[0].price == 3 and irons[0].amount == 1, "철은 1개에 금화 3")
		check(bones[0].price == 3 and bones[0].amount == 2 and gear[0].price == 5, "정한 값에 팖")
	check(RULES.peddler_prices[Peddler.Ware.BLUEPRINT] == 8, "설계도는 값만 정해 둠")
	check(Peddler.new(RULES, [], 1).offers.size() == 2, "팔 장비가 없으면 철과 뼈만 가져옴")


func test_peddler_sells_each_thing_once() -> void:
	var state: RunState = _state_with_peddler()
	check(state.peddler != null and state.letters.back().title == "떠돌이 상인" and "금화 5" in state.letters.back().text, "상인이 오면 물건과 값이 적힌 서류가 옴")
	for i: int in state.peddler.offers.size():
		var offer: Peddler.Offer = state.peddler.offers[i]
		var bone: int = state.village.bone
		var iron: int = state.village.iron
		var stock: int = state.items.size()
		state.village.gold = offer.price - 1
		check(not state.buy_offer(i) and state.village.gold == offer.price - 1 and state.items.size() == stock and state.village.bone == bone, "금화가 모자라면 못 삼")
		state.village.gold = 100
		check(state.buy_offer(i) and state.village.gold == 100 - offer.price, "값을 치름")
		if offer.ware == Peddler.Ware.BONE:
			check(state.village.bone == bone + 2, "뼈를 받음")
		elif offer.ware == Peddler.Ware.IRON:
			check(state.village.iron == iron + 1, "철을 받음")
		else:
			check(state.items.size() == stock + 1 and state.items.back() == offer.item, "장비를 받음")
		check(not state.buy_offer(i) and state.village.gold == 100 - offer.price, "두 번 살 수 없음")
		check("%s 삼" % offer.label() in state.letters.back().text, "산 것이 서류에 남음")
	state.events.rules = TownEventRules.new()
	state.end_day()
	check(state.peddler == null and not state.buy_offer(0), "하루가 지나면 떠남")


## 한 웨이브를 막고 다음 준비를 연 판. lost명을 잃었다
func _after_battle(lost: int) -> RunState:
	var rules: TownEventRules = RULES.duplicate()
	rules.chance = 0.0
	var state: RunState = _state(rules)
	state.begin_prep()
	state.take_reward(WaveReward.new(), state.start_units().slice(0, lost), 10)
	state.clear_wave(500.0)
	state.begin_prep(10)
	state.village.gold = 10
	state.village.food = 10000
	return state


func test_festival_is_offered_only_without_losses() -> void:
	check(_state().letters.is_empty() and _after_battle(1).letters.is_empty(), "한 명이라도 죽으면 묻지 않음")
	var state: RunState = _after_battle(0)
	check(state.letters.size() == 1 and state.letters[0].asks_festival and state.day == 1 and state.events.balance == 0, "모두 살면 다음 1일차에 물어보고, 랜덤 이벤트로 세지 않음")
	state.answer_letter(false)
	check(state.village.gold == 10 and state.village.growth_boost == 1.0, "넘어가면 그대로")
	state.begin_prep(10)
	check(state.letters.is_empty(), "한 번만 물어봄")


func test_festival_costs_and_cheers() -> void:
	var state: RunState = _after_battle(0)
	var letter: Letter = state.letters[0]
	var rations: Pantry.Rations = state.rations_for(10)
	check(letter.food_cost == rations.army_meals + rations.people_meals and letter.food_cost > 0, "하루에 먹는 만큼 듦")
	var morale: float = state.morale.value
	var plain: float = Census.growth(state.village.rules, state.village.people, 10, 0.0)
	state.answer_letter(true)
	check(state.village.gold == 7 and state.village.food == 10000 - letter.food_cost, "금화 3과 식량을 씀")
	check(state.morale.value == morale + 10.0, "사기가 바로 10 오름")
	check_near(state.village._growth(10, 0.0), plain * 1.5, 0.001, "인구가 1.5배로 늘어남")
	check(state.village._growth(10, 1.0) == Census.growth(state.village.rules, state.village.people, 10, 1.0), "굶어서 줄 때는 그대로")
	state.end_day(10)
	check(state.village.growth_boost == 1.5, "날이 지나도 이어짐")
	state.begin_prep(10)
	check(state.village.growth_boost == 1.0, "다음 웨이브에는 돌아옴")


func test_festival_needs_gold_and_food() -> void:
	for is_gold: bool in [true, false]:
		var state: RunState = _after_battle(0)
		if is_gold:
			state.village.gold = 2
		else:
			state.village.food = state.letters[0].food_cost - 1
		var gold: int = state.village.gold
		var food: int = state.village.food
		check(not state.can_accept(state.letters[0]), "%s 모자라면 열 수 없음" % ("금화가" if is_gold else "식량이"))
		state.answer_letter(true)
		check(state.village.gold == gold and state.village.food == food and state.village.growth_boost == 1.0 and "넘어가기" in state.past_letters.back().text, "눌러도 넘어간 것과 같음")


func test_festival_button_is_off_when_short() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new("user://test_peddler.cfg")
	tree.root.add_child(main)
	flow.state.letters = [Letter.festival(5, RULES), Letter.opened("시험", "읽기만 함")]
	flow.state.village.gold = 2
	flow._open_papers()
	var texts: Array = flow.journal.list.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	var buttons: Array[Node] = flow.journal.list.find_children("*", "Button", true, false)
	check("금화가 1 모자랍니다" in texts, "왜 못 여는지 보임")
	check(buttons.size() == 2 and buttons[0].disabled and not buttons[1].disabled, "모자라면 여는 단추가 꺼짐")
	buttons[1].pressed.emit()
	await tree.process_frame
	check(flow.state.letters.is_empty() and flow.state.past_letters.size() == 2, "넘어가면 남은 서류가 없음")
	main.free()
	DirAccess.remove_absolute("user://test_peddler.cfg")


func test_peddler_may_sell_locked_gear() -> void:
	var found: bool = false
	for i: int in 20:
		var state: RunState = _state_with_peddler(i)
		found = found or state.peddler.offers.any(func(offer: Peddler.Offer) -> bool: return offer.item != null and state.forge.is_locked(offer.item))
	check(found, "아직 만들 수 없는 장비도 팖")


func test_peddler_desk_sells_and_stays_until_night() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new("user://test_peddler.cfg")
	tree.root.add_child(main)
	var state: RunState = flow.state
	var event: TownEvent = TownEvent.new(TownEvent.Kind.PEDDLER)
	event.peddler = Peddler.new(RULES, Builders.FORGE.items, 1)
	state.peddler = event.peddler
	state.letters = [Letter.of_event(event), Letter.opened("시험", "다음 서류")]
	state.village.gold = 6
	flow._show_day()
	flow._open_event(flow._news().back())
	var cards: Array[Node] = flow.peddler_desk.goods.get_children()
	check(flow.peddler_desk.visible and not flow.journal.visible and cards.size() == 3, "상인을 누르면 물건 세 가지가 보임")
	(cards[0] as TradeCard).pressed.emit()
	await tree.process_frame
	cards = flow.peddler_desk.goods.get_children()
	check(event.peddler.offers[0].is_sold and state.village.gold == 6 - event.peddler.offers[0].price and "샀음" in (cards[0] as TradeCard).note, "누르면 사고, 샀다고 보임")
	check((cards[0] as TradeCard).disabled, "두 번 살 수 없음")
	flow.peddler_desk.close_button.pressed.emit()
	check(not flow.cover.visible, "마을에서 만났으면 닫고 끝남")
	flow._open_papers()
	check(flow._news().size() == 1 and flow._news()[0].source == flow.state.peddler, "떠날 때까지 두루마리가 남음")
	flow.journal.list.find_children("*", "Button", true, false)[0].pressed.emit()
	await tree.process_frame
	check(flow.peddler_desk.visible and not flow.journal.visible, "일지에서도 다시 만날 수 있음")
	flow.peddler_desk.close_button.pressed.emit()
	check(flow.journal.visible and state.past_letters.any(func(letter: Letter) -> bool: return "삼" in letter.text), "닫으면 일지로 돌아가고, 산 것이 남음")
	main.free()
	DirAccess.remove_absolute("user://test_peddler.cfg")
