class_name WorkNote
extends PanelContainer
## 마을에서 다친 성벽이나 빈터를 눌렀을 때 뜨는 작은 창. 드는 날과 금화를 보여주고, 시작한 일은 job_started로 알린다.

signal job_started(job: DayJob)
signal closed

@export var title_label: Label
@export var cost_label: Label
@export var crew_label: Label
@export var start_button: Button
@export var close_button: Button

var _start: Callable


func _ready() -> void:
	start_button.pressed.connect(_on_start_pressed)
	close_button.pressed.connect(closed.emit)


func open_repair(builders: Builders, cell: int) -> void:
	var keeper: WallKeeper = builders.keeper
	var states: Dictionary[BattleWall.State, String] = {
		BattleWall.State.WHOLE: "금이 감 (체력 %d%%)" % ceili(keeper.wall.hp_ratio(cell) * 100.0),
		BattleWall.State.BROKEN: "부서짐", BattleWall.State.COLLAPSED: "무너짐",
	}
	var title: String = "%s: %s" % ["성문" if Field.is_gate_cell(cell) else "성벽", states[keeper.wall.state_of(cell)]]
	_open(builders, title, keeper.rules.days_for(keeper.wall, cell), keeper.rules.gold_for(keeper.wall, cell))
	start_button.text = "수리하기"
	start_button.disabled = not builders.can_repair(cell)
	_start = builders.repair.bind(cell)


func open_build(builders: Builders, plan: BuildPlan) -> void:
	_open(builders, "%s 짓기" % Buildings.NAMES[plan.kind], plan.days, plan.gold)
	start_button.text = "짓기"
	start_button.disabled = not builders.can_build(plan)
	_start = builders.build.bind(plan)


func _open(builders: Builders, title: String, days: int, gold: int) -> void:
	var have: int = builders.buildings.village.gold
	title_label.text = title
	cost_label.text = "%d일, 금화 %d (가진 금화 %d)" % [builders.days_for(days), gold, have]
	cost_label.modulate = VillagePanel.WARNING_COLOR if have < gold else Color.WHITE
	crew_label.text = "건설소에서 한 명이 일합니다 (쉬는 사람 %d명)" % builders.idle() if builders.idle() > 0 else "건설소에 쉬는 사람이 없습니다"
	var idle_crew: Array[Crafter] = builders.crew.idle_at(Crafter.Skill.BUILD)
	if not idle_crew.is_empty() and idle_crew[0].is_helper():
		crew_label.text = "첫 일을 맡은 농부는 기술자가 되어 인구에서 빠집니다"
	crew_label.modulate = VillagePanel.WARNING_COLOR if builders.idle() <= 0 else Color.WHITE
	show()


func _on_start_pressed() -> void:
	var job: DayJob = _start.call()
	if job != null:
		job_started.emit(job)
	closed.emit()
