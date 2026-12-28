extends TestCase
## 여관 손님과 정예 데려오기 (이슈 #56). 규칙은 docs/inn.md

const RULES: InnRules = preload("res://data/inn.tres")
const FINE: Combat.Grade = Combat.Grade.FINE
const RARE: Combat.Grade = Combat.Grade.RARE


func _village(gold: int) -> Village:
	var village: Village = Village.new(VillageRules.new())
	village.gold = gold
	return village


## 공짜 한 명을 이미 데려온 여관
func _paid_inn(random_seed: int = 1) -> Inn:
	var inn: Inn = Inn.new(RULES, random_seed)
	inn.hire(inn.guests[0], _village(0))
	inn.welcome()
	return inn


func _count(guests: Array[UnitData], grade: Combat.Grade) -> int:
	return guests.filter(func(guest: UnitData) -> bool: return guest.grade == grade).size()


func test_rules_match_the_plan() -> void:
	check(RULES.elites.size() == 26 and RULES.guests == 5, "26명 가운데 5명이 머묾")
	check(RULES.prices[FINE] == 6 and RULES.prices[RARE] == 12, "고급 6, 희귀 12")
	for elite: UnitData in RULES.elites:
		check(elite.is_elite and elite.grade in RULES.prices and elite.grade in RULES.chances, "%s: 가격과 확률이 있음" % elite.display_name)


func test_five_different_guests() -> void:
	for i: int in 30:
		var guests: Array[UnitData] = Inn.new(RULES, i).guests
		var ids: Dictionary[StringName, bool] = {}
		for guest: UnitData in guests:
			ids[guest.id] = true
		check(guests.size() == 5 and ids.size() == 5, "seed %d: 서로 다른 5명" % i)
	check(Inn.new(RULES, 7).guests == Inn.new(RULES, 7).guests, "같은 seed면 같은 손님")
	check(Inn.new(RULES, 7).guests != Inn.new(RULES, 8).guests, "seed가 다르면 다른 손님")


func test_grade_chances() -> void:
	var inn: Inn = Inn.new(RULES, 1)
	var rare: int = 0
	for i: int in 1000:
		inn.welcome()
		rare += _count(inn.guests, RARE)
	check_near(rare / 5000.0, 0.3, 0.03, "희귀가 30%쯤")


func test_first_one_is_free() -> void:
	var inn: Inn = Inn.new(RULES, 1)
	var village: Village = _village(0)
	var first: UnitData = inn.guests[2]
	check(inn.price_of(first) == 0 and inn.hire(first, village) and village.gold == 0, "첫 한 명은 공짜")
	check(inn.guests.size() == 4 and first not in inn.guests, "자리는 비어 있음")
	check(not inn.can_hire(inn.guests[0], 0) and inn.price_of(inn.guests[0]) == RULES.prices[inn.guests[0].grade], "두 번째부터는 금화가 듦")


func test_needs_gold() -> void:
	var inn: Inn = _paid_inn()
	var guest: UnitData = inn.guests[0]
	var price: int = RULES.prices[guest.grade]
	var poor: Village = _village(price - 1)
	check(not inn.hire(guest, poor) and poor.gold == price - 1 and inn.guests.size() == 5, "금화가 모자라면 아무것도 안 바뀜")
	var village: Village = _village(price + 5)
	check(inn.hire(guest, village) and village.gold == 5, "등급의 가격만큼 냄")
	check(inn.price_of(inn.guests[0]) == RULES.prices[inn.guests[0].grade] + RULES.price_growth and RULES.price_growth == 2, "살 때마다 다음 정예가 2씩 비싸짐")
	check(not inn.hire(guest, _village(1000)), "이미 데려온 사람은 또 못 데려옴")


func test_hired_never_come_back() -> void:
	var inn: Inn = _paid_inn()
	var village: Village = _village(100000)
	var hired: Array[UnitData] = []
	var skipped: UnitData = inn.guests[4]
	var came_again: bool = false
	for i: int in 3:
		hired.append(inn.guests[0])
		inn.hire(inn.guests[0], village)
	for i: int in 200:
		inn.welcome()
		came_again = came_again or skipped in inn.guests
		check(not inn.guests.any(func(guest: UnitData) -> bool: return guest in hired), "데려온 정예는 살았든 죽었든 안 옴")
	check(came_again, "고르지 않은 손님은 또 올 수 있음")


func test_running_out_of_people() -> void:
	var inn: Inn = Inn.new(RULES, 3)
	var village: Village = _village(100000)
	var met: int = 0
	for i: int in 10:
		for guest: UnitData in inn.guests.duplicate():
			met += int(inn.hire(guest, village))
		inn.welcome()
	check(met == 26 and inn.guests.is_empty(), "모두 데려오면 더 오지 않음")
