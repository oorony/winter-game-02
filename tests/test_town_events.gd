extends TestCase
## 마을에 생기는 일 (이슈 #55). 규칙은 docs/events.md 2번

const RULES: TownEventRules = preload("res://data/town_events.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const MORALE: MoraleRules = preload("res://data/morale.tres")
const DAYS: int = 7
const MIGRANTS: TownEvent.Kind = TownEvent.Kind.MIGRANTS
const DROUGHT: TownEvent.Kind = TownEvent.Kind.DROUGHT
const PLAGUE: TownEvent.Kind = TownEvent.Kind.PLAGUE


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
			var event: TownEvent = events.roll(village, 12, wave + 1)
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
			return wave.filter(func(event: TownEvent) -> bool: return not event.has_choice()).size())
		for i: int in bad.size() - 2:
			worst = maxi(worst, bad[i] + bad[i + 1] + bad[i + 2])
	check(worst == 1, "이어진 3웨이브에 나쁜 일은 한 번까지")
	check(kinds.size() == 3, "세 가지 일이 모두 생김")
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
	check(not kinds.is_empty() and MIGRANTS not in kinds, "식량이 모자라면 나쁜 일만 생김")


func test_migrants_can_be_refused() -> void:
	var village: Village = _village()
	var morale: Morale = Morale.new(MORALE)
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
					in_range = in_range and event.people >= 4 and event.people <= 8
	check(village.people == 40, "읽기만 해서는 바뀌지 않음")
	check(in_range, "인구의 10~20%가 옴")
	check_near(float(upset) / total, RULES.upset_chance, 0.06, "적은 확률로 사기가 떨어짐")
	var event: TownEvent = TownEvent.new(MIGRANTS)
	event.people = 5
	check(event.has_choice(), "받을지 고름")
	events.apply(event, village, morale)
	check(village.people == 45 and morale.value == MORALE.normal, "받으면 인구가 늘어남")
	event.morale = -RULES.upset_drop
	events.apply(event, village, morale)
	check(morale.value == MORALE.normal - RULES.upset_drop and morale.last_reason == Morale.Reason.EVENT, "운이 나쁘면 사기가 떨어짐")


func test_drought_lowers_every_field() -> void:
	var village: Village = _village(100000, 16)
	for i: int in 3:
		village.end_day(0)
	village.people = 16
	var before: Array = range(4).map(village.field_level)
	TownEvents.new(RULES, 1).apply(TownEvent.new(DROUGHT), village, Morale.new(MORALE))
	check(before == [4, 4, 4, 4] and range(4).map(village.field_level) == [2, 2, 2, 2], "모든 밭이 2단계씩 내려감")
	check(not TownEvent.new(DROUGHT).has_choice() and not TownEvent.new(PLAGUE).has_choice(), "나쁜 일은 고를 수 없음")


func test_plague_takes_people() -> void:
	var village: Village = _village(100, 10)
	village.assign(8)
	var event: TownEvent = TownEvent.new(PLAGUE)
	event.people = 4
	var events: TownEvents = TownEvents.new(RULES, 1)
	events.apply(event, village, Morale.new(MORALE))
	check(village.people == 6 and village.workers == 6 and village.farmers() == 0, "농부부터 줄고, 모자라면 일하는 사람도 줄어듦")
	event.people = 99
	events.apply(event, village, Morale.new(MORALE))
	check(village.people == 0 and village.workers == 0, "0보다 줄지 않음")


func test_same_seed_same_events() -> void:
	var runs: Array = [5, 5, 6].map(func(random_seed: int) -> Array:
		return _run(random_seed, 20).map(func(wave: Array) -> Array: return wave.map(func(event: TownEvent) -> Array: return [event.kind, event.people, event.morale])))
	check(runs[0] == runs[1] and runs[0] != runs[2], "같은 seed면 같은 일이 생김")
