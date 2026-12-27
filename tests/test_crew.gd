extends TestCase
## 건설소와 대장간의 기술자 (이슈 #96). 규칙은 docs/builders.md

const RULES: CraftRules = preload("res://data/craft.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const RUN: RunRules = preload("res://data/run_rules.tres")
const PETER: UnitData = preload("res://data/units/peter.tres")
const SLASHER: UnitData = preload("res://data/units/slasher.tres")
const BUILD: Crafter.Skill = Crafter.Skill.BUILD
const SMITH: Crafter.Skill = Crafter.Skill.SMITH


func _crew() -> Crew:
	return Crew.new(RULES, Village.new(VILLAGE))


func _raise(one: Crafter, skill: Crafter.Skill, level: int) -> void:
	while one.level(skill) < level:
		one.gain(skill, RULES.exp_for(one.level(skill)) - one.experience(skill))


func test_farmers_become_crafters() -> void:
	var crew: Crew = _crew()
	var village: Village = crew.village
	var people: int = village.people
	var meals: int = village.meals(0)
	var room: int = VILLAGE.workers_per_building
	for i: int in room:
		check(crew.add_farmer(BUILD) != null, "농사짓던 사람을 데려옴")
	check(crew.add_farmer(BUILD) == null and crew.has_room(SMITH), "건물마다 4명까지")
	check(village.people == people - room and crew.eaters() == room, "일반 인구에서 빠짐")
	check(village.meals(crew.eaters()) == meals + room * (3 - VILLAGE.farmer_eats), "하루에 식량 3을 먹음")
	village.people = 0
	check(crew.add_farmer(SMITH) == null and village.people == 0, "농부가 없으면 못 데려옴")


func test_exp_is_the_days_it_took() -> void:
	var state: RunState = RunState.new(RUN, 500.0, 1, VILLAGE)
	state.begin_prep()
	var crew: Crew = Crew.new(RULES, state.village)
	var one: Crafter = crew.add_farmer(BUILD)
	var job: DayJob = DayJob.new("대장간 짓기", 2)
	check(crew.work_on(job, [one], BUILD) and one.is_busy() and one.doing == "대장간 짓기" and crew.idle_at(BUILD).is_empty(), "일하는 동안은 바쁨")
	state.jobs.append(job)
	check(not crew.work_on(DayJob.new("성벽 수리", 2), [one], BUILD), "한 번에 한 가지 일만 함")
	state.end_day()
	check(one.is_busy() and not one.has_skill(), "다 될 때까지는 경험치가 없음")
	state.end_day()
	check(not one.is_busy() and one.has_skill() and one.experience(BUILD) == 2.0, "걸린 날만큼 경험치를 얻음")
	check(one.level(SMITH) == 1 and one.experience(SMITH) == 0.0, "대장 기술은 그대로")


func test_levels_make_work_faster() -> void:
	var days: Array = [1, 3, 4, 6, 7, 10, 30].map(func(level: int) -> int: return RULES.days_for(level, 4))
	check(days == [4, 4, 3, 3, 2, 1, 1], "레벨이 3 오를 때마다 하루씩 빠르고, 가장 빨라도 1일")
	var crew: Crew = _crew()
	var one: Crafter = crew.add_farmer(BUILD)
	_raise(one, BUILD, 4)
	var job: DayJob = DayJob.new("성벽 수리", 3)
	crew.work_on(job, [one], BUILD)
	check(job.days_left == 2, "기술이 좋으면 빨리 끝남")
	var before: float = one.experience(BUILD)
	job.finished.emit()
	check(one.experience(BUILD) == before + 2.0, "빨리 끝난 만큼 경험치도 적음")
	check(RULES.exp_for(5) > RULES.exp_for(4), "레벨이 높을수록 올리기 힘듦")
	check(one.gain(SMITH, 100.0) == one.level(SMITH) - 1 and one.level(SMITH) > 3, "한 번에 여러 레벨도 오름")


func test_a_team_shares_the_work() -> void:
	var crew: Crew = _crew()
	for i: int in 4:
		crew.add_farmer(SMITH)
	var team: Array[Crafter] = crew.at(SMITH)
	_raise(team[3], SMITH, 13)
	check(crew.days_for(team, SMITH, 3) == 2, "평균 4레벨이라 하루 빠름")
	check(crew.at(SMITH)[0] == team[3], "기술이 높은 사람이 앞")
	var job: DayJob = DayJob.new("나무칼 만들기", 3)
	check(not crew.work_on(DayJob.new("성벽 수리", 3), team, BUILD), "대장간 사람은 건설을 못 함")
	check(crew.work_on(job, team, SMITH) and crew.idle_at(SMITH).is_empty(), "네 명이 함께 만듦")
	job.finished.emit()
	check(team.all(func(one: Crafter) -> bool: return one.has_skill() and not one.is_busy()), "모두 경험치를 얻음")


func test_going_back_to_the_farm_loses_skill() -> void:
	var crew: Crew = _crew()
	var people: int = crew.village.people
	var one: Crafter = crew.add_farmer(BUILD)
	_raise(one, BUILD, 3)
	check(crew.move(one, SMITH) and one.place == SMITH and one.level(BUILD) == 3, "대장간으로 옮겨도 건설 기술은 남음")
	var job: DayJob = DayJob.new("나무칼 만들기", 3)
	crew.work_on(job, [one], SMITH)
	check(not crew.leave(one) and not crew.move(one, BUILD), "일하는 중에는 못 뺌")
	job.finished.emit()
	check(crew.leave(one) and crew.village.people == people and crew.eaters() == 0, "다시 농부가 됨")
	check(not crew.leave(one) and crew.village.people == people, "두 번 돌아가지 않음")
	check(crew.add_farmer(BUILD).level(BUILD) == 1, "기술 레벨은 사라짐")


func test_elites_can_work_too() -> void:
	var crew: Crew = _crew()
	var people: int = crew.village.people
	var peter: Crafter = crew.add_elite(PETER, BUILD)
	check(peter != null and crew.has(PETER) and crew.at(BUILD).size() == 1, "정예도 한 명으로 셈")
	check(crew.village.people == people and crew.eaters() == 0, "정예는 인구가 아니고 식량은 병사로 이미 셈")
	check(crew.add_elite(PETER, SMITH) == null and crew.add_elite(SLASHER, SMITH) == null, "두 곳에 있을 수 없고, 일반 병사는 안 됨")
	_raise(peter, BUILD, 5)
	check(crew.leave(peter) and not crew.has(PETER) and crew.village.people == people, "빼도 농부가 되지 않음")
	check(crew.add_elite(PETER, SMITH).level(BUILD) == 5, "다시 오면 기술이 이어짐")
	crew.forget(PETER)
	check(not crew.has(PETER) and crew.has_room(SMITH) and crew.add_elite(PETER, BUILD).level(BUILD) == 1, "죽으면 잊음")
