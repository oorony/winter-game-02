extends TestCase
## 훈련소의 칸 (이슈 #325). 규칙은 docs/training.md

const RULES: TrainingRules = preload("res://data/training.tres")
const GROWTH: GrowthRules = preload("res://data/growth.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const SLASHER: UnitData = preload("res://data/units/slasher.tres")
const ELITE: UnitData = preload("res://data/units/storm_mage.tres")


func _ground() -> TrainingGround:
	var village: Village = Village.new(VILLAGE)
	village.gold = 100
	return TrainingGround.new(RULES, Roster.new(GROWTH, 1), village)


func test_one_person_for_each_place() -> void:
	var ground: TrainingGround = _ground()
	var soldier: UnitData = ground.roster.recruit(SLASHER).unit
	var elite: UnitData = ground.roster.add(ELITE, 0).unit
	check(ground.free_places() == 3 and ground.add_farmer() and ground.train(soldier) and ground.train(elite), "농부, 병사, 정예가 한 칸씩 쓰고 모두 세 칸")
	check(ground.has(soldier) and ground.has(elite) and ground.farmers() == 1 and ground.free_places() == 0, "칸에 들어감")
	check(not ground.add_farmer() and not ground.train(ground.roster.recruit(SLASHER).unit), "다 차면 못 넣음")
	ground.take_out(1)
	check(not ground.has(soldier) and ground.places[1] == null and ground.places[2].soldier.unit == elite, "빼도 다른 사람의 칸은 그대로")
	check(not ground.train(soldier, 2) and ground.train(soldier, 1), "고른 빈칸에만 들어감")
	check(not ground.train(soldier), "한 명이 두 칸에 들어가지 않음")


func test_farmer_becomes_a_soldier_in_two_days() -> void:
	var ground: TrainingGround = _ground()
	var people: int = ground.village.people
	check(ground.add_farmer() and ground.village.people == people - 1 and ground.village.gold == 99, "인구가 줄고 금화 1을 냄")
	check(ground.days_left(0) == 2 and ground.graduate(0, SLASHER) == null, "아직은 병사가 되지 않음")
	check(ground.end_day()[0].days_left == 1 and ground.ready_places().is_empty(), "하루 뒤에는 하루 남음")
	check(ground.end_day()[0].days_left == 0 and ground.ready_places() == [0] and ground.roster.all().is_empty(), "이틀 뒤에 병종을 고를 차례")
	check(ground.end_day().is_empty() and ground.ready_places() == [0], "고를 때까지 기다림")
	check(ground.graduate(0, ELITE) == null, "정해진 병종만 고를 수 있음")
	var unit: UnitData = ground.graduate(0, SLASHER)
	check(unit.id == SLASHER.id and ground.roster.soldier_of(unit).level == 1 and ground.free_places() == 3, "1레벨 병사가 되고 칸이 빔")


func test_farmer_needs_gold_and_people() -> void:
	var ground: TrainingGround = _ground()
	ground.village.gold = 0
	check(not ground.add_farmer(), "금화가 없으면 못 넣음")
	ground.village.gold = 1
	ground.village.assign(ground.village.people)
	check(not ground.add_farmer(), "건물에서 일하는 사람은 데려오지 않음")


func test_leaving_early() -> void:
	var ground: TrainingGround = _ground()
	var people: int = ground.village.people
	var soldier: Soldier = ground.roster.recruit(SLASHER)
	soldier.experience = 10.0
	ground.add_farmer()
	ground.train(soldier.unit)
	check(not ground.loses_by_leaving(0) and not ground.loses_by_leaving(1), "넣은 날에는 잃는 것이 없음")
	ground.take_out(0)
	check(ground.village.gold == 100 and ground.village.people == people, "넣은 날 빼면 금화도 돌아옴")
	ground.add_farmer()
	ground.end_day()
	check(ground.loses_by_leaving(0) and ground.places[1].earned == RULES.train_exp, "하루가 지나면 잃는 것이 생김")
	ground.take_out(0)
	ground.take_out(1)
	check(ground.village.gold == 99 and ground.village.people == people, "농부는 돌아오고 금화는 돌아오지 않음")
	check(soldier.experience == 10.0 and soldier.level == 1, "훈련으로 얻은 경험치만 사라짐")


func test_same_exp_for_every_level() -> void:
	var ground: TrainingGround = _ground()
	var rookie: Soldier = ground.roster.recruit(SLASHER)
	var veteran: Soldier = ground.roster.recruit(SLASHER)
	ground.roster.gain(veteran.unit, GROWTH.exp_for(1) + GROWTH.exp_for(2))
	ground.train(rookie.unit)
	ground.train(veteran.unit)
	check(ground.days_left(0) == ceili(GROWTH.exp_for(1) / RULES.train_exp) and ground.days_left(1) == ceili(GROWTH.exp_for(3) / RULES.train_exp), "레벨업에 필요한 만큼 걸림")
	ground.end_day()
	check(ground.places[0].earned == ground.places[1].earned, "레벨과 상관없이 같은 경험치")


func test_leaves_when_the_level_rises() -> void:
	var ground: TrainingGround = _ground()
	var soldier: Soldier = ground.roster.recruit(SLASHER)
	soldier.experience = GROWTH.exp_for(1) - RULES.train_exp * 1.5
	check(ground.days_for(soldier.unit) == 2, "전투에서 얻어 둔 경험치만큼 덜 걸림")
	var before: float = soldier.unit.stats.max_hp
	ground.train(soldier.unit)
	check(ground.end_day()[0].days_left == 1 and soldier.level == 1, "하루 남음")
	var result: TrainingGround.Result = ground.end_day()[0]
	check(soldier.level == 2 and result.levels == 1 and not ground.has(soldier.unit), "레벨이 오르고 칸에서 나옴")
	check(is_equal_approx(soldier.experience, RULES.train_exp * 0.5), "남은 경험치는 이어짐")
	check(is_equal_approx(result.gained[&"max_hp"], soldier.unit.stats.max_hp - before), "오른 능력치를 알려줌")


func test_rest_day() -> void:
	var ground: TrainingGround = _ground()
	var unit: UnitData = ground.roster.recruit(SLASHER).unit
	ground.train(unit)
	ground.is_resting = true
	check(not ground.can_add_farmer() and not ground.can_train(ground.roster.recruit(SLASHER).unit), "쉬는 날에는 못 넣음")
	check(ground.end_day().is_empty() and ground.has(unit) and ground.places[0].earned == 0.0, "들어가 있는 사람은 그대로이고 날도 안 셈")


func test_after_a_battle() -> void:
	var ground: TrainingGround = _ground()
	var fought: Soldier = ground.roster.recruit(SLASHER)
	var stayed: Soldier = ground.roster.recruit(SLASHER)
	ground.add_farmer()
	ground.train(fought.unit)
	ground.train(stayed.unit)
	ground.end_day()
	var given: Dictionary[UnitData, float] = ground.finish_battle([fought.unit, ground.roster.recruit(SLASHER).unit])
	check(given.size() == 1 and is_equal_approx(given[fought.unit], RULES.train_exp * 0.7) and is_equal_approx(fought.experience, RULES.train_exp * 0.7), "싸운 유닛은 70%를 받음")
	check(not ground.has(fought.unit), "칸에서 나옴")
	check(ground.has(stayed.unit) and ground.places[2].earned == RULES.train_exp and ground.days_left(0) == 1, "나가지 않은 유닛과 농부는 이어서 훈련함")
	check(ground.leave(stayed.unit) and not ground.leave(stayed.unit) and stayed.experience == 0.0, "떠난 유닛의 칸은 빔")
