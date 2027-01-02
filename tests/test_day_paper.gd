extends TestCase
## 하루 보고 서류 (이슈 #119). 기준은 planning.md 3번

const GROWTH: GrowthRules = preload("res://data/growth.tres")
const TRAINING: TrainingRules = preload("res://data/training.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const SLASHER: UnitData = preload("res://data/units/slasher.tres")


func test_lines_match_what_really_changed() -> void:
	var ground: TrainingGround = TrainingGround.new(TRAINING, Roster.new(GROWTH, 1), Village.new(VILLAGE))
	ground.village.gold = 1
	var soldier: Soldier = ground.roster.recruit(SLASHER)
	soldier.experience = GROWTH.exp_for(1) - TRAINING.train_exp * 2.0
	var before: Dictionary[StringName, float] = {&"max_hp": soldier.unit.stats.max_hp, &"ad": soldier.unit.stats.ad}
	ground.train(soldier.unit)
	ground.add_farmer()
	check(ground.end_day().map(DayPaper.line_of) == ["%s Lv 1  레벨업까지 1일" % SLASHER.display_name, "농부  병사까지 1일"], "칸마다 남은 날이 나옴")
	var lines: Array = ground.end_day().map(DayPaper.line_of)
	check("Lv 1 → 2" in lines[0] and "병종을 고르세요" in lines[1], "오른 레벨과, 훈련이 끝난 농부")
	for stat: StringName in before:
		var gain: float = soldier.unit.stats.get(stat) - before[stat]
		check(gain <= 0.0 or "%s +%s" % [DayPaper.STAT_NAMES[stat], UnitInfo._number(gain)] in lines[0], "%s: 실제로 오른 만큼 적힘" % stat)


func test_paper_shows_food_and_people() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var paper: DayPaper = (load("res://ui/day_paper.tscn") as PackedScene).instantiate()
	tree.root.add_child(paper)
	paper.write([], [100, 91], [30, 31], ["세금: 금화 +1"])
	check(paper.village_label.text == "식량 100 → 91 (-9)\n인구 30 → 31 (+1)\n세금: 금화 +1", "식량과 인구가 얼마나 변했는지 적음")
	check(paper.text().begins_with("어제는 훈련한 사람이 없습니다"), "훈련하지 않은 날")
	paper.queue_free()
