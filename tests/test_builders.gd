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


func _open(path: String) -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var window: Node = (load(path) as PackedScene).instantiate()
	tree.root.add_child(window)
	return window


func test_note_starts_jobs() -> void:
	var note: WorkNote = await _open("res://ui/work_note.tscn")
	var builders: Builders = _builders(2)
	var jobs: Array[DayJob] = []
	note.job_started.connect(func(job: DayJob) -> void: jobs.append(job))
	note.open_repair(builders, 0)
	check(note.title_label.text == "성벽: 부서짐" and note.cost_label.text.begins_with("3일, 금화 2 ") and not note.start_button.disabled, "누른 성벽의 상태와 드는 것이 보임")
	note.start_button.pressed.emit()
	check(jobs.size() == 1 and builders.keeper.repairing == [0], "수리를 시작함")
	note.open_build(builders, FORGE)
	check(note.title_label.text == "대장간 짓기", "빈터를 누르면 지을 건물이 보임")
	note.start_button.pressed.emit()
	check(jobs.size() == 2 and FORGE.kind in builders.building, "건설을 시작함")
	note.open_repair(builders, 1)
	check(note.start_button.disabled and "쉬는 사람이 없습니다" in note.crew_label.text, "쉬는 사람이 없으면 까닭이 보이고 막힘")
	note.queue_free()


func test_desk_shows_only_the_crew() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var desk: BuilderDesk = await _open("res://ui/builder_desk.tscn")
	var builders: Builders = _builders(2)
	builders.repair(0)
	desk.open(builders)
	var slots: Array = desk.slots.get_children()
	check(slots.map(func(slot: WorkerSlot) -> bool: return slot.is_filled) == [true, true, false, false], "네 칸에 배정한 사람이 보임")
	check(slots[0].is_busy and slots[0].disabled and not slots[1].disabled, "일하는 사람은 뺄 수 없음")
	slots[3].pressed.emit()
	await tree.process_frame
	check(builders.total() == 3, "빈 칸을 누르면 한 명이 옴")
	(desk.slots.get_child(1) as WorkerSlot).pressed.emit()
	await tree.process_frame
	check(builders.total() == 2, "쉬는 사람을 누르면 돌아감")
	desk.queue_free()
