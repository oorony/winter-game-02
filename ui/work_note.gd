class_name WorkNote
extends PanelContainer
## 마을에서 다친 성벽이나 빈터를 눌렀을 때 뜨는 작은 창. 드는 날과 금화를 보여주고, 성벽은 나무와 돌로도 고친다. 시작한 일은 job_started로 알린다.

signal job_started(job: DayJob)
signal closed

@export var title_label: Label
@export var cost_label: Label
@export var crew_label: Label
@export var start_button: Button
## 금화 대신 나무와 돌로 시작한다. 성벽을 고칠 때만 보인다
@export var goods_button: Button
@export var close_button: Button

var _start: Callable
var _start_with_goods: Callable


func _ready() -> void:
	start_button.pressed.connect(func() -> void: _begin(_start))
	goods_button.pressed.connect(func() -> void: _begin(_start_with_goods))
	close_button.pressed.connect(closed.emit)


func open_repair(builders: Builders, cell: int) -> void:
	var keeper: WallKeeper = builders.keeper
	var states: Dictionary[BattleWall.State, String] = {
		BattleWall.State.WHOLE: "금이 감 (체력 %d%%)" % ceili(keeper.wall.hp_ratio(cell) * 100.0),
		BattleWall.State.BROKEN: "부서짐", BattleWall.State.COLLAPSED: "무너짐",
	}
	var title: String = "%s: %s" % ["성문" if Field.is_gate_cell(cell) else "성벽", states[keeper.wall.state_of(cell)]]
	var village: Village = builders.buildings.village
	_open(builders, title, "%d일  (가진 금화 %d, 나무 %d, 돌 %d)" % [builders.days_for(keeper.rules.days_for(keeper.wall, cell)), village.gold, village.wood, village.stone])
	start_button.text = "금화 %d로 수리" % keeper.rules.gold_for(keeper.wall, cell)
	start_button.disabled = not builders.can_repair(cell)
	goods_button.text = "나무·돌 %d개로 수리" % keeper.rules.goods_for(keeper.wall, cell)
	goods_button.disabled = not builders.can_repair_with_goods(cell)
	goods_button.show()
	_start = builders.repair.bind(cell)
	_start_with_goods = builders.repair.bind(cell, true)


func open_build(builders: Builders, plan: BuildPlan) -> void:
	var have: int = builders.buildings.village.gold
	_open(builders, "%s 짓기" % Buildings.NAMES[plan.kind], "%d일, 금화 %d (가진 금화 %d)" % [builders.days_for(plan.days), plan.gold, have], have < plan.gold)
	goods_button.hide()
	start_button.text = "짓기"
	start_button.disabled = not builders.can_build(plan)
	_start = builders.build.bind(plan)


func _open(builders: Builders, title: String, cost: String, is_short: bool = false) -> void:
	title_label.text = title
	cost_label.text = cost
	cost_label.modulate = VillagePanel.WARNING_COLOR if is_short else Color.WHITE
	crew_label.text = "건설소에서 한 명이 일합니다 (쉬는 사람 %d명)" % builders.idle() if builders.idle() > 0 else "건설소에 쉬는 사람이 없습니다"
	var idle_crew: Array[Crafter] = builders.crew.idle_at(Crafter.Skill.BUILD)
	if not idle_crew.is_empty() and idle_crew[0].is_helper():
		crew_label.text = "첫 일을 맡은 농부는 기술자가 되어 인구에서 빠집니다"
	crew_label.modulate = VillagePanel.WARNING_COLOR if builders.idle() <= 0 else Color.WHITE
	show()


func _begin(start: Callable) -> void:
	var job: DayJob = start.call()
	if job != null:
		job_started.emit(job)
	closed.emit()
