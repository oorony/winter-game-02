extends TestCase
## 인구, 금화, 식량의 하루 계산 (이슈 #43). 숫자는 시험용으로 정해서, 조정해도 규칙만 검사한다.

const REAL_RULES: VillageRules = preload("res://data/village_rules.tres")


## 농부 한 명이 4를 만들고 2를 먹는 마을
func _village(people: int, food: int) -> Village:
	var rules: VillageRules = VillageRules.new()
	rules.start_people = people
	rules.start_food = food
	rules.start_gold = 5
	rules.farmers_per_field = 4
	rules.food_by_level = [4]
	rules.farmer_eats = 2
	rules.worker_eats = 3
	rules.soldier_eats = 3
	rules.food_per_gold = 2
	rules.growth_rate = 0.1
	rules.hunger_limit = 0.5
	rules.max_loss_rate = 0.2
	return Village.new(rules)


func test_everyone_eats_and_only_farmers_harvest() -> void:
	var village: Village = _village(10, 100)
	check(village.assign(4) and village.farmers() == 6, "배정하지 않은 사람은 농사를 지음")
	check(village.harvest() == 24, "농부만 식량을 만듦")
	check(village.meals(5) == 6 * 2 + 4 * 3 + 5 * 3, "농부 2, 건물 3, 병사 3씩 먹음")
	village.end_day(5)
	check(village.food == 100 + 24 - 39, "하루가 지나면 그만큼 바뀜")


func test_people_grow_when_fed() -> void:
	var village: Village = _village(20, 0)
	check(village.people_change(0) == 2, "하루 변화를 미리 알 수 있음")
	village.end_day(0)
	check(village.people == 22, "미리 보여준 만큼 늚")
	var small: Village = _village(5, 100)
	small.end_day(0)
	check(small.people == 5, "한 명이 안 되면 아직 늘지 않음")
	small.end_day(0)
	check(small.people == 6, "모이면 한 명이 됨")


func test_hunger_slows_then_shrinks() -> void:
	# 농부 20명은 80을 만들고 40을 먹는다. 병사가 많을수록 모자란다
	var fed: Village = _village(20, 0)
	var slow: Village = _village(20, 0)
	var starved: Village = _village(20, 0)
	check(slow.shortage(20) == 20 and starved.shortage(100) == 260, "모자란 양")
	fed.end_day(20)
	slow.end_day(20, 0.2)
	starved.end_day(100, 0.8)
	check(slow.people < fed.people and slow.people >= 20, "조금 모자라면 덜 늚")
	check(starved.people < 20 and starved.people >= 16, "많이 모자라면 줄지만 하루에 정한 비율까지만")
	check(slow.food == 0 and starved.food == 0, "식량은 0보다 작아지지 않음")


func test_workers_never_exceed_people() -> void:
	var village: Village = _village(10, 0)
	check(not village.assign(11) and not village.assign(-1) and village.workers == 0, "있는 사람보다 많이 배정할 수 없음")
	village.assign(10)
	for i: int in 60:
		village.end_day(50, 1.0)
	check(village.people >= 0 and village.workers <= village.people and village.farmers() >= 0, "인구가 줄면 배정된 사람도 줄어듦")


func test_sell_food() -> void:
	var village: Village = _village(10, 21)
	check(village.sell_food(10) and village.food == 1 and village.gold == 15, "식량 2에 금화 1")
	check(not village.sell_food(1) and not village.sell_food(0) and village.food == 1 and village.gold == 15, "모자라면 팔지 않음")


func test_real_numbers_give_a_choice() -> void:
	var village: Village = Village.new(REAL_RULES)
	var run: RunRules = load("res://data/run_rules.tres")
	var soldiers: int = run.start_melee + run.start_ranged
	village.assign(village.people / 2)
	check(village.harvest() < village.meals(soldiers), "처음부터 절반을 건물로 보내면 모자람")
	village.assign(0)
	for i: int in run.prep_days:
		check(village.shortage(soldiers) == 0, "모두 농사지으면 첫 웨이브까지 굶지 않음")
		village.end_day(soldiers)
	check(village.harvest() > village.meals(soldiers), "밭이 자라면 처음 병사를 먹이고 남음")
	check(village.food > REAL_RULES.start_food, "첫 웨이브 전에 식량이 늘어남")


## 농부 4명이 밭 하나를 맡고, 단계마다 3, 4, 5를 만드는 마을. 인구는 바뀌지 않는다
func _field_village(people: int) -> Village:
	var village: Village = _village(people, 1000)
	village.rules.growth_rate = 0.0
	village.rules.food_by_level = [3, 4, 5]
	return village


func _levels(village: Village) -> Array[int]:
	var levels: Array[int] = []
	for i: int in village.field_count():
		levels.append(village.field_level(i))
	return levels


func test_only_full_fields_grow() -> void:
	var village: Village = _field_village(9)
	check(_levels(village) == [1, 1, 1] and village.farmers_in(2) == 1 and village.harvest() == 27, "9명은 밭 3곳에 4, 4, 1명")
	check(village.field_change(0) == 1 and village.field_change(2) == 0, "내일 자랄 밭을 미리 알 수 있음")
	village.end_day(0)
	check(_levels(village) == [2, 2, 1], "꽉 찬 밭 2곳만 자람")
	check(village.harvest() == 8 * 4 + 3, "농부는 자기 밭의 단계만큼 만듦")
	for i: int in 5:
		village.end_day(0)
	check(_levels(village) == [3, 3, 1] and village.field_change(0) == 0, "끝 단계에서 멈춤")


func test_low_fields_empty_first() -> void:
	var village: Village = _field_village(8)
	village.assign(4)
	village.end_day(0)
	village.assign(0)
	village.end_day(0)
	check(_levels(village) == [3, 2], "먼저 채운 밭이 더 자람")
	village.assign(4)
	check(village.farmers_in(0) == 4 and village.farmers_in(1) == 0, "빼면 낮은 밭부터 빔")
	check(village.field_count() == 2 and village.field_change(1) == -1, "빈 밭도 단계가 남아 있으면 보임")
	village.end_day(0)
	check(_levels(village) == [3], "빈 밭은 하루에 한 단계씩 시듦")
	village.assign(6)
	village.end_day(0)
	check(_levels(village) == [3], "덜 찬 밭은 그대로")
	village.assign(8)
	for i: int in 5:
		village.end_day(0)
	check(village.field_count() == 0 and village.harvest() == 0, "농부가 없으면 밭이 모두 사라짐")


func test_panel_shows_change_and_who_starves() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var panel: VillagePanel = (load("res://ui/village_panel.tscn") as PackedScene).instantiate()
	tree.root.add_child(panel)
	var state: RunState = RunState.new(load("res://data/run_rules.tres"), 500.0, 1, _village(20, 1).rules)
	panel.show_village(state, 0)
	check(panel.people_label.text.contains("오늘 +2") and panel.food_label.text.contains("오늘 +40 (만듦 80, 먹음 40)"), "하루 변화와 까닭을 보여줌")
	check(panel.gold_label.text == "금화 5   세금 3일 뒤 +1" and not panel.order_box.visible, "다음 세금을 미리 보여주고, 넉넉하면 고를 것이 없음")
	panel.show_village(state, 100)
	check(panel.order_box.visible and panel.reason_label.text == "병사가 굶어서 체력이 회복되지 않음\n주민이 굶어서 인구가 줄어듦", "모자라면 누가 굶는지 알려줌")
	check(panel.people_label.text.contains("오늘 -2") and panel.gold_label.text.contains("세금 1일 뒤 +2"), "모자라면 인구가 준다고 알려줌")
	panel.people_button.pressed.emit()
	check(state.pantry.order == Pantry.Order.PEOPLE_FIRST and panel.reason_label.text == "병사가 굶어서 체력이 회복되지 않음" and panel.people_label.text.contains("오늘 +12"), "주민 먼저를 고르면 바로 바뀜")
	check(panel.food_label.text.contains("오늘 -1 "), "가진 것보다 많이 줄지 않음")
	panel.queue_free()


func test_enemies_trample_fields() -> void:
	var village: Village = _field_village(16)
	village.rules.food_by_level = [3, 4, 5, 6, 7]
	village.rules.trample_drop = 2
	for i: int in 3:
		village.end_day(0)
	check(_levels(village) == [4, 4, 4, 4], "밭 4곳이 모두 4단계")
	village.trample_fields(false)
	check(_levels(village) == [4, 4, 2, 2], "성벽 안으로 들어오면 절반만 2씩 내려가고, 높은 밭이 앞에 있음")
	village.trample_fields(true)
	check(_levels(village) == [2, 2, 1, 1], "왕의 건물까지 오면 모두 내려가지만 1보다 낮아지지 않음")
