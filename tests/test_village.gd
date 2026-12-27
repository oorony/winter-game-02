extends TestCase
## 인구, 금화, 식량의 하루 계산 (이슈 #43). 숫자는 시험용으로 정해서, 조정해도 규칙만 검사한다.

const REAL_RULES: VillageRules = preload("res://data/village_rules.tres")


## 농부 한 명이 4를 만들고 2를 먹는 마을
func _village(people: int, food: int) -> Village:
	var rules: VillageRules = VillageRules.new()
	rules.start_people = people
	rules.start_food = food
	rules.start_gold = 5
	rules.food_per_farmer = 4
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
	fed.end_day(0)
	slow.end_day(20)
	starved.end_day(100)
	check(slow.people < fed.people and slow.people >= 20, "조금 모자라면 덜 늚")
	check(starved.people < 20 and starved.people >= 16, "많이 모자라면 줄지만 하루에 정한 비율까지만")
	check(slow.food == 0 and starved.food == 0, "식량은 0보다 작아지지 않음")


func test_workers_never_exceed_people() -> void:
	var village: Village = _village(10, 0)
	check(not village.assign(11) and not village.assign(-1) and village.workers == 0, "있는 사람보다 많이 배정할 수 없음")
	village.assign(10)
	for i: int in 60:
		village.end_day(50)
	check(village.people >= 0 and village.workers <= village.people and village.farmers() >= 0, "인구가 줄면 배정된 사람도 줄어듦")


func test_sell_food() -> void:
	var village: Village = _village(10, 21)
	check(village.sell_food(10) and village.food == 1 and village.gold == 15, "식량 2에 금화 1")
	check(not village.sell_food(1) and not village.sell_food(0) and village.food == 1 and village.gold == 15, "모자라면 팔지 않음")


func test_real_numbers_give_a_choice() -> void:
	var village: Village = Village.new(REAL_RULES)
	var run: RunRules = load("res://data/run_rules.tres")
	var soldiers: int = run.start_melee + run.start_ranged
	check(village.harvest() > village.meals(soldiers), "모두 농사지으면 처음 병사를 먹이고 남음")
	village.assign(village.people / 2)
	check(village.harvest() < village.meals(soldiers), "절반을 건물로 보내면 모자람")


func test_panel_shows_change_and_sells() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var panel: VillagePanel = (load("res://ui/village_panel.tscn") as PackedScene).instantiate()
	tree.root.add_child(panel)
	var village: Village = _village(20, 25)
	panel.show_village(village, 0, Morale.new(MoraleRules.new()))
	check(panel.people_label.text.contains("오늘 +2") and panel.food_label.text.contains("오늘 +40 (만듦 80, 먹음 40)"), "하루 변화와 까닭을 보여줌")
	panel.sell_button.pressed.emit()
	check(village.gold == 15 and panel.gold_label.text == "금화 15" and panel.sell_button.disabled, "팔면 바로 바뀌고, 모자라면 못 누름")
	panel.show_village(village, 100, Morale.new(MoraleRules.new()))
	check(panel.reason_label.text.contains("줄어듦") and panel.people_label.text.contains("오늘 -1"), "모자라면 인구가 준다고 알려줌")
	check(panel.food_label.text.contains("오늘 -5 "), "가진 것보다 많이 줄지 않음")
	panel.queue_free()
