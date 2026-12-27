class_name BuilderDesk
extends PanelContainer
## 건설소 창: 다친 성벽을 골라 고치고 새 건물을 짓는다. 시작한 일은 job_started로 알린다.

signal job_started(job: DayJob)
signal closed

const FONT_SIZE: int = 22

@export var title_label: Label
@export var wall_strip: WallStrip
@export var cell_label: Label
@export var repair_button: Button
@export var plan_list: Container
@export var hint_label: Label
@export var close_button: Button

var _builders: Builders
var _cell: int = Field.GATE_FIRST_CELL


func _ready() -> void:
	wall_strip.cell_pressed.connect(_pick)
	repair_button.pressed.connect(func() -> void: _start(_builders.repair(_cell)))
	close_button.pressed.connect(closed.emit)


func open(builders: Builders) -> void:
	_builders = builders
	# 고칠 곳이 있으면 첫 번째를 골라 둔다
	var damaged: Array[int] = builders.keeper.damaged_cells()
	_cell = Field.GATE_FIRST_CELL if damaged.is_empty() else damaged[0]
	show()
	_refresh()


func _pick(cell: int) -> void:
	_cell = cell
	_refresh()


func _start(job: DayJob) -> void:
	if job != null:
		job_started.emit(job)
	_refresh()


func _refresh() -> void:
	var gold: int = _builders.buildings.village.gold
	title_label.text = "건설소   쉬는 사람 %d / %d명   금화 %d" % [maxi(_builders.idle(), 0), _builders.total(), gold]
	wall_strip.show_wall(_builders.keeper, _cell)
	cell_label.text = _cell_text()
	repair_button.disabled = not _builders.can_repair(_cell)
	_rebuild_plans()
	hint_label.text = "일 하나에 한 명이 붙습니다" if _builders.idle() > 0 else "쉬는 사람이 없습니다. 마을에서 건설소로 사람을 보내세요"


func _cell_text() -> String:
	var keeper: WallKeeper = _builders.keeper
	var place: String = "성문" if Field.is_gate_cell(_cell) else "성벽"
	if (Field.GATE_FIRST_CELL if Field.is_gate_cell(_cell) else _cell) in keeper.repairing:
		return "%s: 고치는 중" % place
	var days: int = keeper.rules.days_for(keeper.wall, _cell)
	if days == 0:
		return "%s: 멀쩡함" % place
	var states: Dictionary[BattleWall.State, String] = {
		BattleWall.State.WHOLE: "금이 감 (체력 %d%%)" % ceili(keeper.wall.hp_ratio(_cell) * 100.0),
		BattleWall.State.BROKEN: "부서짐", BattleWall.State.COLLAPSED: "무너짐",
	}
	return "%s: %s   %s" % [place, states[keeper.wall.state_of(_cell)], _cost(days, keeper.rules.gold_for(keeper.wall, _cell))]


func _rebuild_plans() -> void:
	for child: Node in plan_list.get_children():
		# 바로 떼어 내야 새 줄이 옛 줄 아래로 밀리지 않는다
		plan_list.remove_child(child)
		child.queue_free()
	for plan: BuildPlan in _builders.plans:
		var row: HBoxContainer = HBoxContainer.new()
		var label: Label = Label.new()
		label.text = "%s: %s" % [Buildings.NAMES[plan.kind], _plan_text(plan)]
		label.add_theme_font_size_override(&"font_size", FONT_SIZE)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var button: Button = Button.new()
		button.text = "짓기"
		button.disabled = not _builders.can_build(plan)
		button.custom_minimum_size = repair_button.custom_minimum_size
		button.add_theme_font_size_override(&"font_size", FONT_SIZE)
		# 누른 버튼은 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
		button.pressed.connect(func() -> void: _start(_builders.build(plan)), CONNECT_DEFERRED)
		row.add_child(button)
		plan_list.add_child(row)


func _plan_text(plan: BuildPlan) -> String:
	if _builders.buildings.is_built(plan.kind):
		return "다 지음"
	return "짓는 중" if plan.kind in _builders.building else _cost(plan.days, plan.gold)


func _cost(days: int, gold: int) -> String:
	var short: bool = gold > _builders.buildings.village.gold
	return "%d일, 금화 %d%s" % [days, gold, " (금화가 모자람)" if short else ""]
