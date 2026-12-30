class_name BuilderDesk
extends PanelContainer
## 건설소 창: 배정한 사람 네 칸과 지을 수 있는 건물, 다친 방어시설을 보여준다. 빈 칸을 누르면 인구, 쉬는 기술자, 정예 가운데 골라 앉히고, 쉬는 사람을 누르면 빠진다.
## 건물을 고르면 마을에서 놓을 자리를 정한다. 수리는 마을의 성벽을 눌러서 한다 (WorkNote).

## 앉은 사람이 바뀌었다. 인구와 식량 표시를 고칠 때 쓴다
signal changed
## 지을 건물을 골랐다. 놓을 자리는 마을에서 정한다
signal plan_picked(plan: BuildPlan)
## 고칠 방어시설을 골랐다. 드는 것은 작은 창(WorkNote)에서 보여준다
signal defense_picked(defense: Defense)
signal closed

const FONT_SIZE: int = 32

@export var slots: Container
@export var hint_label: Label
## 지을 건물의 카드. 대장간 창에는 없다
@export var plans_box: Container
@export var close_button: Button
## 빈 칸을 누르면 뜨는, 누구를 보낼지 고르는 창
@export var picker: Control
@export var picker_cards: Container
@export var picker_close: Button
## 기술자를 농부로 돌리기 전에 뜨는 경고
@export var warning: Control
@export var warning_label: Label
@export var warning_yes: Button
@export var warning_no: Button

## 사람을 앉히는 곳. 대장간 창(ForgeDesk)은 SMITH로 바꾼다
var skill: Crafter.Skill = Crafter.Skill.BUILD
var _builders: Builders
var _elites: Array[UnitData] = []
## 정예가 지금 하는 일을 돌려준다. 비어 있지 않으면 고를 수 없다
var _where: Callable = func(_unit: UnitData) -> String: return ""
## 농부로 돌릴지 묻고 있는 기술자
var _leaving: Crafter


func _ready() -> void:
	close_button.pressed.connect(closed.emit)
	picker_close.pressed.connect(picker.hide)
	warning_no.pressed.connect(warning.hide)
	warning_yes.pressed.connect(func() -> void:
		warning.hide()
		_change(_builders.crew.to_farmer.bind(_leaving)))


## elites: 모든 정예. where: 정예가 지금 하는 일 (RunState.where_is). 일하는 정예는 까닭과 함께 어둡게 보인다.
func open(builders: Builders, elites: Array[UnitData], where: Callable = _where) -> void:
	_where = where
	_builders = builders
	_elites = elites
	picker.hide()
	warning.hide()
	show()
	_refresh()


func _refresh() -> void:
	_clear(slots)
	var crew: Crew = _builders.crew
	var here: Array[Crafter] = crew.at(skill)
	for i: int in crew.seats(skill):
		var slot: WorkerSlot = WorkerSlot.new(here[i] if i < here.size() else null, "", "", WorkerSlot.CLOTH_COLOR, skill)
		slot.disabled = slot.is_busy
		# 누른 칸은 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
		slot.pressed.connect(_change.bind(crew.leave.bind(here[i])) if i < here.size() else _open_picker, CONNECT_DEFERRED)
		slots.add_child(slot)
	hint_label.text = "빈 자리를 눌러 사람을 보내고, 쉬는 사람을 눌러 뺍니다"
	if plans_box != null:
		_show_plans()


## 다 지은 건물은 빠지고, 지을 수 없는 건물은 까닭과 함께 어둡게 보인다
func _show_plans() -> void:
	_clear(plans_box)
	for defense: Defense in _builders.damaged_defenses():
		var why: String = "" if _builders.idle() > 0 else "\n쉬는 사람 없음"
		var card: TradeCard = TradeCard.new(TradeCard.Picture.DEFENSE, defense.data.display_name, "체력 %d%%\n고치기" % ceili(defense.hp / defense.data.max_hp * 100.0) + why, why.is_empty(), defense.data.id)
		card.pressed.connect(defense_picked.emit.bind(defense), CONNECT_DEFERRED)
		plans_box.add_child(card)
	for plan: BuildPlan in _builders.plans:
		if not _builders.buildings.is_built(plan.kind):
			var card: PlanCard = PlanCard.new(_builders, plan)
			card.pressed.connect(plan_picked.emit.bind(plan), CONNECT_DEFERRED)
			plans_box.add_child(card)
	var idle: Array[Crafter] = _builders.crew.idle_at(skill)
	if not idle.is_empty() and idle[0].is_helper():
		hint_label.text = "첫 일을 맡은 농부는 기술자가 되어 인구에서 빠집니다"


func _open_picker() -> void:
	_clear(picker_cards)
	var crew: Crew = _builders.crew
	var farmer: WorkerSlot = WorkerSlot.new(null, "인구에서", "농부 %d명" % crew.village.farmers())
	farmer.disabled = crew.village.farmers() <= 0
	farmer.pressed.connect(_change.bind(crew.add_farmer.bind(skill)), CONNECT_DEFERRED)
	picker_cards.add_child(farmer)
	for one: Crafter in crew.resting:
		var box: VBoxContainer = VBoxContainer.new()
		var card: WorkerSlot = WorkerSlot.new(one, "", "", WorkerSlot.CLOTH_COLOR, skill)
		card.pressed.connect(_change.bind(crew.seat.bind(one, skill)), CONNECT_DEFERRED)
		box.add_child(card)
		var button: Button = Button.new()
		button.text = "농부로"
		button.custom_minimum_size.y = 44.0
		button.add_theme_font_size_override(&"font_size", FONT_SIZE)
		button.pressed.connect(_warn.bind(one))
		box.add_child(button)
		picker_cards.add_child(box)
	for unit: UnitData in _elites:
		# 이미 이곳에 앉은 정예는 위에 보인다
		if not crew.at(skill).any(func(one: Crafter) -> bool: return one.unit == unit):
			var job: String = _where.call(unit)
			var card: WorkerSlot = WorkerSlot.new(null, unit.display_name, job if not job.is_empty() else "정예", unit.color)
			card.disabled = not job.is_empty() or crew.has(unit)
			card.pressed.connect(_change.bind(crew.add_elite.bind(unit, skill)), CONNECT_DEFERRED)
			picker_cards.add_child(card)
	picker.show()


func _warn(one: Crafter) -> void:
	_leaving = one
	warning_label.text = "농부가 되면 기술 레벨이 모두 사라집니다\n(건설 %d, 대장 %d)" % [one.level(Crafter.Skill.BUILD), one.level(Crafter.Skill.SMITH)]
	warning.show()


func _change(action: Callable) -> void:
	action.call()
	picker.hide()
	_refresh()
	changed.emit()


func _clear(box: Container) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()
