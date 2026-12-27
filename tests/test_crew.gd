extends TestCase
## 건설소와 대장간의 기술자 (이슈 #96, #109). 규칙은 docs/builders.md

const RULES: CraftRules = preload("res://data/craft.tres")
const FORGE: ForgeRules = preload("res://data/forge.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const RUN: RunRules = preload("res://data/run_rules.tres")
const SWORD: ItemData = preload("res://data/items/sword.tres")
const PETER: UnitData = preload("res://data/units/peter.tres")
const SLASHER: UnitData = preload("res://data/units/slasher.tres")
const BUILD: Crafter.Skill = Crafter.Skill.BUILD
const SMITH: Crafter.Skill = Crafter.Skill.SMITH


func _crew(village: Village = Village.new(VILLAGE)) -> Crew:
	return Crew.new(RULES, FORGE, village)


## 일 하나를 시작해 바로 끝낸 기술자
func _crafter(crew: Crew, place: Crafter.Skill) -> Crafter:
	var one: Crafter = crew.add_farmer(place)
	var job: DayJob = DayJob.new("성벽 수리", 1)
	crew.work_on(job, one)
	job.finished.emit()
	return one


func _raise(one: Crafter, skill: Crafter.Skill, level: int) -> void:
	while one.level(skill) < level:
		one.gain(skill, RULES.exp_for(one.level(skill)) - one.experience(skill))


func test_seats() -> void:
	var crew: Crew = _crew()
	for i: int in 4:
		check(crew.add_farmer(BUILD) != null, "건설소는 4명까지")
	check(crew.add_farmer(BUILD) == null, "다섯 명째는 못 앉힘")
	check(crew.add_farmer(SMITH) != null and not crew.has_room(SMITH), "대장간은 한 명")
	check(crew.add_farmer(SMITH) == null and crew.add_elite(PETER, SMITH) == null and crew.at(SMITH).size() == 1, "대장간에 두 명째는 못 앉힘")
	var empty: Crew = _crew()
	empty.village.people = 0
	check(empty.add_farmer(SMITH) == null and empty.members.is_empty(), "농부가 없으면 못 데려옴")


func test_becomes_a_crafter_at_the_first_job() -> void:
	var crew: Crew = _crew()
	var village: Village = crew.village
	var people: int = village.people
	var meals: int = village.meals(0)
	var one: Crafter = crew.add_farmer(BUILD)
	check(one.is_helper() and village.people == people and village.farmers() == people - 1 and crew.eaters() == 0, "앉혀만 두면 아직 일반 인구")
	check(village.meals(crew.eaters()) == meals - VILLAGE.farmer_eats + 3, "건물에 있으면 식량 3")
	check(crew.leave(one) and village.farmers() == people and crew.resting.is_empty(), "그냥 되돌릴 수 있음")
	one = crew.add_farmer(BUILD)
	check(crew.work_on(DayJob.new("성벽 수리", 2), one), "일을 시작함")
	check(one.is_trained and village.people == people - 1 and village.workers == 0 and crew.eaters() == 1, "첫 일을 시작하면 기술자가 되어 일반 인구에서 빠짐")
	check(village.meals(crew.eaters()) == meals - VILLAGE.farmer_eats + 3, "식량은 그대로 3")


func test_exp_is_the_days_it_took() -> void:
	var state: RunState = RunState.new(RUN, 500.0, 1, VILLAGE)
	state.begin_prep()
	var crew: Crew = _crew(state.village)
	var one: Crafter = crew.add_farmer(BUILD)
	var job: DayJob = DayJob.new("대장간 짓기", 2)
	check(crew.work_on(job, one) and one.is_busy() and one.doing == "대장간 짓기" and crew.idle_at(BUILD).is_empty(), "일하는 동안은 바쁨")
	state.jobs.append(job)
	check(not crew.work_on(DayJob.new("성벽 수리", 2), one), "한 번에 한 가지 일만 함")
	state.end_day()
	check(one.is_busy() and one.experience(BUILD) == 0.0, "다 될 때까지는 경험치가 없음")
	state.end_day()
	check(not one.is_busy() and one.experience(BUILD) == 2.0, "걸린 날만큼 경험치를 얻음")
	check(one.level(SMITH) == 1 and one.experience(SMITH) == 0.0, "대장 기술은 그대로")


func test_levels_make_work_faster() -> void:
	check(RULES.exp_for(1) == 3.0 and is_equal_approx(RULES.exp_for(3), 3.0 * 1.25 * 1.25), "처음 3, 레벨마다 1.25배")
	var days: Array = [1, 3, 4, 6, 7, 10, 30].map(func(level: int) -> int: return RULES.days_for(level, 4))
	check(days == [4, 4, 3, 3, 2, 1, 1], "레벨이 3 오를 때마다 하루씩 빠르고, 가장 빨라도 1일")
	var crew: Crew = _crew()
	var one: Crafter = _crafter(crew, BUILD)
	_raise(one, BUILD, 4)
	var before: float = one.experience(BUILD)
	var job: DayJob = DayJob.new("성벽 수리", 3)
	crew.work_on(job, one)
	check(job.days_left == 2, "기술이 좋으면 빨리 끝남")
	job.finished.emit()
	check(one.experience(BUILD) == before + 2.0, "빨리 끝난 만큼 경험치도 적음")
	check(one.gain(SMITH, 100.0) == one.level(SMITH) - 1 and one.level(SMITH) > 3, "한 번에 여러 레벨도 오름")


func test_one_smith_makes_items() -> void:
	var crew: Crew = _crew()
	crew.village.wood = 10
	crew.village.stone = 10
	var forge: Forge = Forge.new(FORGE, crew.village, [], [])
	check(forge.start(SWORD, crew.idle_at(SMITH).size()) == null, "사람이 없으면 못 만듦")
	var smith: Crafter = _crafter(crew, SMITH)
	_raise(smith, SMITH, 4)
	_raise(smith, BUILD, 9)
	var job: DayJob = forge.start(SWORD, crew.idle_at(SMITH).size())
	check(crew.work_on(job, smith) and job.days_left == 2, "그 한 명의 대장 기술만큼 빨라짐")
	job.finished.emit()
	check(forge.stock == [SWORD] and not smith.is_busy(), "다 만들면 쉼")


func test_crafters_rest_with_their_skill() -> void:
	var crew: Crew = _crew()
	var people: int = crew.village.people
	var one: Crafter = _crafter(crew, BUILD)
	_raise(one, BUILD, 3)
	check(crew.leave(one) and crew.resting == [one] and crew.at(BUILD).is_empty() and crew.has_room(BUILD), "자리에서 빼면 쉼")
	check(crew.village.people == people - 1 and crew.eaters() == 1, "농부가 되지 않고 식량도 먹음")
	check(not crew.leave(one) and not crew.work_on(DayJob.new("성벽 수리", 2), one), "쉬는 동안에는 일을 못 맡김")
	check(crew.seat(one, SMITH) and crew.resting.is_empty() and one.place == SMITH and one.level(BUILD) == 3, "대장간에 앉혀도 건설 기술은 남음")
	check(not crew.seat(one, BUILD), "앉은 사람을 또 앉힐 수 없음")
	var other: Crafter = _crafter(crew, BUILD)
	crew.leave(other)
	check(not crew.seat(other, SMITH) and crew.resting == [other], "자리가 없으면 그대로 쉼")
	crew.work_on(DayJob.new("나무칼 만들기", 3), one)
	check(not crew.leave(one) and not crew.to_farmer(one) and crew.at(SMITH) == [one], "일하는 중에는 못 뺌")


func test_going_back_to_the_farm_loses_skill() -> void:
	var crew: Crew = _crew()
	var people: int = crew.village.people
	var seated: Crafter = _crafter(crew, BUILD)
	var rested: Crafter = _crafter(crew, BUILD)
	crew.leave(rested)
	check(crew.to_farmer(seated) and crew.to_farmer(rested) and crew.village.farmers() == people and crew.eaters() == 0, "앉아 있어도 쉬고 있어도 농부가 됨")
	check(not crew.to_farmer(rested) and crew.village.people == people, "두 번 돌아가지 않음")
	var fresh: Crafter = crew.add_farmer(BUILD)
	check(fresh.level(BUILD) == 1 and fresh.experience(BUILD) == 0.0 and not crew.to_farmer(fresh), "기술은 사라짐. 아직 기술자가 아니면 leave로 되돌림")


func test_hungry_village_empties_seats() -> void:
	var crew: Crew = _crew()
	var crafter: Crafter = _crafter(crew, BUILD)
	crew.add_farmer(BUILD)
	crew.add_farmer(BUILD)
	crew.village.people = 1
	crew.village.workers = 1
	crew.village.changed.emit()
	check(crew.at(BUILD).size() == 2 and crafter in crew.members and crew.helpers() == 1, "인구가 줄면 일반 인구만 자리를 비움")


func test_elites_can_work_too() -> void:
	var crew: Crew = _crew()
	var people: int = crew.village.people
	var peter: Crafter = crew.add_elite(PETER, BUILD)
	check(peter != null and crew.has(PETER) and crew.at(BUILD).size() == 1, "정예도 한 명으로 셈")
	crew.work_on(DayJob.new("성벽 수리", 2), peter)
	check(crew.village.people == people and crew.village.workers == 0 and crew.eaters() == 0, "정예는 인구가 아니고 식량은 병사로 이미 셈")
	check(crew.add_elite(PETER, SMITH) == null and crew.add_elite(SLASHER, SMITH) == null, "두 곳에 있을 수 없고, 일반 병사는 안 됨")
	peter.doing = ""
	_raise(peter, BUILD, 5)
	check(not crew.to_farmer(peter) and crew.leave(peter) and not crew.has(PETER) and crew.resting.is_empty() and crew.village.people == people, "빼도 농부가 되지 않고, 쉬는 기술자에도 들지 않음")
	check(crew.add_elite(PETER, SMITH).level(BUILD) == 5, "다시 오면 기술이 이어짐")
	crew.forget(PETER)
	check(not crew.has(PETER) and crew.has_room(SMITH) and crew.add_elite(PETER, BUILD).level(BUILD) == 1, "죽으면 잊음")
