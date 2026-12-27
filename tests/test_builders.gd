extends TestCase
## 건설소 사람의 성벽 수리와 건설, 그 창 (이슈 #48, #49)

const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const FORGE: BuildPlan = preload("res://data/buildings/forge.tres")
const BUILDER: Buildings.Kind = Buildings.Kind.BUILDER


## 0번과 1번 칸이 부서졌고, 건설소에 crew명이 있는 마을
func _builders(crew: int, gold: int = 1000) -> Builders:
	var village: Village = Village.new(VILLAGE)
	village.gold = gold
	var builders: Builders = Builders.new(Buildings.new(village), [FORGE])
	for i: int in crew:
		builders.buildings.add(BUILDER)
	var wall: BattleWall = builders.keeper.wall.copy()
	wall.damage(0, INF)
	wall.damage(1, INF)
	builders.keeper.after_battle(wall)
	return builders


func test_repair_and_building_share_people() -> void:
	var builders: Builders = _builders(2)
	check(builders.repair(0) != null and builders.build(FORGE) != null and builders.idle() == 0, "수리와 건설을 함께 하고 한 명씩 붙음")
	check(builders.buildings.village.gold == 1000 - FORGE.gold - Builders.REPAIR.broken_gold, "금화를 일마다 씀")
	check(builders.repair(1) == null and not builders.can_repair(1), "쉬는 사람이 없으면 더 못 함")


func test_building_takes_days() -> void:
	var state: RunState = RunState.new(load("res://data/run_rules.tres"), 500.0, 1, VILLAGE)
	state.begin_prep()
	var forge: Buildings.Kind = Buildings.Kind.FORGE
	check(state.builders.build(FORGE) == null and not state.buildings.is_built(forge), "사람이 없으면 못 지음")
	state.buildings.add(BUILDER)
	state.village.gold = FORGE.gold - 1
	check(state.builders.build(FORGE) == null, "금화가 모자라면 못 지음")
	state.village.gold = FORGE.gold
	var job: DayJob = state.builders.build(FORGE)
	state.jobs.append(job)
	check(job.title == "대장간 짓기" and state.village.gold == 0 and FORGE.days >= 3, "3일 이상 걸리는 일이 됨")
	state.village.gold = 1000
	state.buildings.add(BUILDER)
	check(not state.builders.can_build(FORGE), "짓는 중에는 또 지을 수 없음")
	for i: int in FORGE.days - 1:
		state.end_day()
	check(not state.buildings.is_built(forge), "다 될 때까지는 빈터")
	state.end_day()
	check(state.buildings.is_built(forge) and state.builders.idle() == 2 and not state.builders.can_build(FORGE), "제날에 완성되고 사람이 돌아옴")


func test_desk_starts_jobs() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var desk: BuilderDesk = (load("res://ui/builder_desk.tscn") as PackedScene).instantiate()
	tree.root.add_child(desk)
	var builders: Builders = _builders(2)
	var jobs: Array[DayJob] = []
	desk.job_started.connect(func(job: DayJob) -> void: jobs.append(job))
	desk.open(builders)
	check("부서짐   3일" in desk.cell_label.text and not desk.repair_button.disabled, "고칠 첫 칸이 골라져 있음")
	desk.repair_button.pressed.emit()
	check(jobs.size() == 1 and "고치는 중" in desk.cell_label.text and desk.repair_button.disabled, "수리를 시작함")
	desk.wall_strip.cell_pressed.emit(5)
	check(desk.cell_label.text == "성문: 멀쩡함" and desk.repair_button.disabled, "멀쩡한 곳은 고칠 수 없음")
	(desk.plan_list.get_child(0).get_child(1) as Button).pressed.emit()
	await tree.process_frame
	check(jobs.size() == 2 and "짓는 중" in (desk.plan_list.get_child(0).get_child(0) as Label).text, "건설을 시작함")
	check("쉬는 사람 0 / 2명" in desk.title_label.text and "없습니다" in desk.hint_label.text, "쉬는 사람이 없다고 알려줌")
	desk.queue_free()


func test_town_keeps_busy_builders() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var town: Town = (load("res://ui/town.tscn") as PackedScene).instantiate()
	tree.root.add_child(town)
	var builders: Builders = _builders(2)
	town.show_town(builders, 0)
	check(town.job_button.text == "훈련하기" and not town.crew.visible, "훈련소에는 사람을 보내지 않고 훈련만 함")
	town._pick(BUILDER)
	builders.repair(0)
	check(town.job_button.visible and not town.remove_button.disabled, "쉬는 사람은 뺄 수 있음")
	town.remove_button.pressed.emit()
	check(builders.total() == 1 and town.remove_button.disabled, "일하는 사람은 뺄 수 없음")
	town.queue_free()
