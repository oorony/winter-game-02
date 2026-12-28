extends TestCase
## 마을에 생기는 일 (이슈 #55). 규칙은 docs/events.md

const RULES: TownEventRules = preload("res://data/town_events.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const DAYS: int = 7
const MIGRANTS: TownEvent.Kind = TownEvent.Kind.MIGRANTS
const DROUGHT: TownEvent.Kind = TownEvent.Kind.DROUGHT
const PLAGUE: TownEvent.Kind = TownEvent.Kind.PLAGUE
const HARVEST: TownEvent.Kind = TownEvent.Kind.HARVEST
const RATS: TownEvent.Kind = TownEvent.Kind.RATS
const THIEF: TownEvent.Kind = TownEvent.Kind.THIEF


func _village(food: int = 100000, people: int = 40) -> Village:
	var village: Village = Village.new(VILLAGE)
	village.food = food
	village.people = people
	return village


## waves웨이브 동안 생긴 일. 웨이브마다 배열 하나
func _run(random_seed: int, waves: int, village: Village = _village()) -> Array[Array]:
	var events: TownEvents = TownEvents.new(RULES, random_seed)
	var all: Array[Array] = []
	for wave: int in waves:
		var found: Array[TownEvent] = []
		for day: int in DAYS:
			var event: TownEvent = events.roll(village, 12, wave + 1, day + 2)
			if event != null:
				found.append(event)
		all.append(found)
	return all


func test_bad_events_stay_under_the_limit() -> void:
	var worst: int = 0
	var kinds: Dictionary[TownEvent.Kind, int] = {}
	for random_seed: int in 40:
		var bad: Array = _run(random_seed, 20).map(func(wave: Array) -> int:
			for event: TownEvent in wave:
				kinds[event.kind] = kinds.get(event.kind, 0) + 1
			return wave.filter(func(event: TownEvent) -> bool: return event.kind in [DROUGHT, PLAGUE]).size())
		for i: int in bad.size() - 2:
			worst = maxi(worst, bad[i] + bad[i + 1] + bad[i + 2])
	check(worst == 1, "이어진 3웨이브에 가뭄과 전염병은 한 번까지")
	check(kinds.size() == RULES.weights.values().filter(func(weight: float) -> bool: return weight > 0.0).size(), "켜 둔 일이 모두 생김")
	check_near(float(kinds[DROUGHT]) / kinds[PLAGUE], 1.0, 0.35, "가뭄과 전염병은 비슷하게 생김")


func test_migrants_come_only_with_plenty_of_food() -> void:
	var events: TownEvents = TownEvents.new(RULES, 1)
	var village: Village = _village()
	village.food = ceili(village.meals(12) * RULES.migrants_food_days)
	check(events.has_plenty(village, 12), "넉넉하면 올 수 있음")
	village.food -= 1
	check(not events.has_plenty(village, 12), "모자라면 안 옴")
	var kinds: Array[TownEvent.Kind] = []
	for wave: Array in _run(3, 60, village):
		for event: TownEvent in wave:
			kinds.append(event.kind)
	check(not kinds.is_empty() and MIGRANTS not in kinds, "식량이 모자라면 이주민은 안 옴")


func test_migrants_can_be_refused() -> void:
	var village: Village = _village()
	var events: TownEvents = TownEvents.new(RULES, 1)
	var upset: int = 0
	var total: int = 0
	var in_range: bool = true
	for random_seed: int in 60:
		for wave: Array in _run(random_seed, 10):
			for event: TownEvent in wave:
				if event.kind == MIGRANTS:
					total += 1
					upset += 1 if event.morale < 0.0 else 0
					in_range = in_range and event.amount >= 4 and event.amount <= 8
	check(village.people == 40, "읽기만 해서는 바뀌지 않음")
	check(in_range, "인구의 10~20%가 옴")
	check_near(float(upset) / total, RULES.upset_chance, 0.06, "적은 확률로 사기가 떨어짐")
	var event: TownEvent = TownEvent.new(MIGRANTS)
	event.amount = 5
	check(event.has_choice(), "받을지 고름")
	events.apply(event, village)
	check(village.people == 45, "받으면 인구가 늘어남")


func test_drought_lowers_every_field() -> void:
	var village: Village = _village(100000, 16)
	for i: int in 3:
		village.end_day(0)
	village.people = 16
	var before: Array = range(4).map(village.field_level)
	TownEvents.new(RULES, 1).apply(TownEvent.new(DROUGHT), village)
	check(before == [4, 4, 4, 4] and range(4).map(village.field_level) == [2, 2, 2, 2], "모든 밭이 2단계씩 내려감")
	check(not TownEvent.new(DROUGHT).has_choice() and not TownEvent.new(PLAGUE).has_choice(), "나쁜 일은 고를 수 없음")


func test_plague_takes_people() -> void:
	var village: Village = _village(100, 10)
	village.assign(8)
	var event: TownEvent = TownEvent.new(PLAGUE)
	event.amount = 4
	var events: TownEvents = TownEvents.new(RULES, 1)
	events.apply(event, village)
	check(village.people == 6 and village.workers == 6 and village.farmers() == 0, "농부부터 줄고, 모자라면 일하는 사람도 줄어듦")
	event.amount = 99
	events.apply(event, village)
	check(village.people == 0 and village.workers == 0, "0보다 줄지 않음")


func test_same_seed_same_events() -> void:
	var runs: Array = [5, 5, 6].map(func(random_seed: int) -> Array:
		return _run(random_seed, 20).map(func(wave: Array) -> Array: return wave.map(func(event: TownEvent) -> Array: return [event.kind, event.amount, event.morale])))
	check(runs[0] == runs[1] and runs[0] != runs[2], "같은 seed면 같은 일이 생김")


## 하루에 생기는 일은 40%이고 긍정과 부정이 반반이다. 맞추기 시작하는 날 전만 센다
func test_chance_and_halves() -> void:
	var good: int = 0
	var total: int = 0
	var days: int = 0
	for random_seed: int in 60:
		var events: TownEvents = TownEvents.new(RULES, random_seed)
		var village: Village = _village()
		for wave: int in 20:
			for day: int in range(2, RULES.balance_day):
				var event: TownEvent = events.roll(village, 12, wave + 1, day)
				days += 1
				if event != null:
					total += 1
					good += 1 if event.kind in TownEvent.GOOD else 0
	check_near(float(total) / days, RULES.chance, 0.03, "하루에 40%")
	check_near(float(good) / total, 0.5, 0.05, "긍정과 부정이 반반")


func test_good_and_bad_stay_close() -> void:
	var worst: int = 0
	var most_early: int = 0
	for random_seed: int in 150:
		var events: TownEvents = TownEvents.new(RULES, random_seed)
		var village: Village = _village()
		for wave: int in 10:
			var difference: int = 0
			for day: int in range(2, DAYS + 2):
				var event: TownEvent = events.roll(village, 12, wave + 1, day)
				if event != null:
					difference += 1 if event.kind in TownEvent.GOOD else -1
				if day < RULES.balance_day:
					most_early = maxi(most_early, absi(difference))
				else:
					worst = maxi(worst, absi(difference))
	check(most_early > RULES.balance_limit, "5일차 전에는 운에 맡김")
	check(worst == RULES.balance_limit, "5일차부터 7일이 끝날 때까지 차이는 2까지")


func test_missing_side_is_forced() -> void:
	for side: int in [3, -3]:
		var events: TownEvents = TownEvents.new(RULES.duplicate(), 1)
		events.rules.chance = 0.0
		var village: Village = _village()
		check(events.roll(village, 12, 1, 4) == null, "확률이 0이면 안 생김")
		events.balance = side
		check(events.roll(village, 12, 1, 4) == null, "5일차 전에는 맞추지 않음")
		var event: TownEvent = events.roll(village, 12, 1, 5)
		check(event != null and (event.kind in TownEvent.GOOD) == (side < 0) and absi(events.balance) == 2, "차이가 3이면 모자란 쪽이 반드시 나옴")
		check(events.roll(village, 12, 1, 6) == null, "2로 줄면 그만둠")
		events.balance = side
		check(events.roll(village, 12, 2, 5) == null and events.balance == 0, "다음 웨이브에는 새로 셈")


## 식량, 금화, 농부가 없어서 풍년, 쥐 떼, 좀도둑이 일어날 수 없는 마을
func _bare_village() -> Village:
	var village: Village = _village(0)
	village.gold = 0
	while not village.growable_fields().is_empty():
		village.raise_field(village.growable_fields()[0])
	return village


func test_missing_good_event_is_filled_with_migrants() -> void:
	for random_seed: int in 20:
		var events: TownEvents = TownEvents.new(RULES.duplicate(), random_seed)
		events.rules.chance = 0.0
		var village: Village = _bare_village()
		events.roll(village, 12, 1, 2)
		events.balance = -3
		# 떠돌이 상인은 언제나 올 수 있으므로 빼고 본다
		events.rules.weights = RULES.weights.duplicate()
		events.rules.weights[TownEvent.Kind.PEDDLER] = 0.0
		check([MIGRANTS, HARVEST].all(func(kind: TownEvent.Kind) -> bool: return not events.can_happen(kind, village, 12, 1)), "좋은 일이 하나도 일어날 수 없는 날")
		var event: TownEvent = events.roll(village, 12, 1, 5)
		check(event != null and event.kind == MIGRANTS and event.has_choice() and event.amount > 0 and events.balance == -2, "식량이 모자라도 이주민이 오고, 받을지 고름")


func test_missing_bad_event_is_filled_with_a_disaster() -> void:
	var kinds: Dictionary[TownEvent.Kind, bool] = {}
	for random_seed: int in 20:
		var events: TownEvents = TownEvents.new(RULES.duplicate(), random_seed)
		events.rules.chance = 0.0
		var village: Village = _bare_village()
		events.roll(village, 12, 2, 2)
		events._disaster_wave = 1
		events.balance = 3
		check(not events.can_happen(DROUGHT, village, 12, 2), "앞 웨이브에 나와서 나쁜 일이 하나도 일어날 수 없는 날")
		var event: TownEvent = events.roll(village, 12, 2, 5)
		check(event != null and event.kind in [DROUGHT, PLAGUE] and events.balance == 2, "제한을 넘어 또 나옴")
		if event != null:
			kinds[event.kind] = true
	check(kinds.size() == 2, "가뭄과 전염병이 모두 나올 수 있음")


func test_conditions_hold_when_not_balancing() -> void:
	for day: int in [4, 5]:
		var events: TownEvents = TownEvents.new(RULES.duplicate(), 1)
		events.rules.chance = 1.0
		events.rules.weights = RULES.weights.duplicate()
		events.rules.weights[TownEvent.Kind.PEDDLER] = 0.0
		events._disaster_wave = 1
		var village: Village = _bare_village()
		for i: int in 30:
			check(events.roll(village, 12, 2, day) == null, "차이를 맞추는 때가 아니면 조건을 지켜서 아무 일도 없음")


func test_impossible_events_are_left_out() -> void:
	var events: TownEvents = TownEvents.new(RULES, 1)
	var village: Village = _village(0, 0)
	village.gold = 0
	for kind: TownEvent.Kind in [HARVEST, RATS, THIEF]:
		check(not events.can_happen(kind, village, 12, 1), "농부, 식량, 금화가 없으면 일어나지 않음")
	village.people = 4
	village.food = 1
	village.gold = 1
	for kind: TownEvent.Kind in [HARVEST, RATS, THIEF]:
		check(events.can_happen(kind, village, 12, 1), "있으면 일어날 수 있음")
	for i: int in 5:
		village.raise_field(0)
	check(village.field_level(0) == VILLAGE.food_by_level.size() and not events.can_happen(HARVEST, village, 12, 1), "모든 밭이 끝까지 올랐으면 풍년은 없음")


func test_weights_decide_which_comes() -> void:
	var rules: TownEventRules = RULES.duplicate()
	rules.chance = 1.0
	rules.weights = {RATS: 3.0, THIEF: 1.0, DROUGHT: 0.0}
	var events: TownEvents = TownEvents.new(rules, 1)
	var village: Village = _village()
	var counts: Dictionary[TownEvent.Kind, int] = {RATS: 0, THIEF: 0}
	for i: int in 2000:
		var event: TownEvent = events.roll(village, 12, 1, 2)
		if event != null:
			counts[event.kind] += 1
	check_near(float(counts[RATS]) / counts[THIEF], 3.0, 0.5, "잘 나오는 정도만큼 나오고, 0이면 안 나옴")


func test_new_events_change_the_village() -> void:
	var rules: TownEventRules = RULES.duplicate()
	rules.chance = 1.0
	var stolen: Dictionary[int, bool] = {}
	for random_seed: int in 60:
		var village: Village = _village(155, 16)
		village.gold = 10
		rules.weights = {HARVEST: 1.0, RATS: 1.0, THIEF: 1.0}
		var events: TownEvents = TownEvents.new(rules, random_seed)
		var event: TownEvent = events.roll(village, 12, 1, 2)
		events.apply(event, village)
		var levels: int = range(village.field_count()).reduce(func(sum: int, i: int) -> int: return sum + village.field_level(i), 0)
		match event.kind:
			HARVEST:
				check(levels == 5 and village.field_level(0) == 2 and village.food == 155 and village.gold == 10, "풍년은 밭 하나만 1단계 오름")
			RATS:
				check(village.food == 139 and levels == 4 and village.gold == 10, "쥐 떼는 식량의 10%")
			THIEF:
				stolen[10 - village.gold] = true
				check(village.food == 155 and levels == 4, "좀도둑은 금화만")
	check(stolen.size() == 2 and 1 in stolen and 2 in stolen, "금화는 1개나 2개")
	var poor: Village = _village(155, 16)
	poor.gold = 1
	rules.weights = {THIEF: 1.0}
	for random_seed: int in 10:
		var event: TownEvent = TownEvents.new(rules, random_seed).roll(poor, 12, 1, 2)
		check(event == null or event.amount == 1, "가진 금화보다 많이 훔치지 않음")


func test_raised_field_keeps_the_order() -> void:
	var village: Village = _village(100000, 16)
	village.raise_field(3)
	village.raise_field(0)
	village.raise_field(2)
	check(range(4).map(village.field_level) == [3, 2, 1, 1], "단계가 높은 밭이 앞에 옴")
