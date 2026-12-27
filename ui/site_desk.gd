class_name SiteDesk
extends PanelContainer
## 벌목장과 광산 창: 일하는 사람 네 칸만 보여준다. 빈 칸을 누르면 농부와 정예 가운데 골라 앉히고, 앉은 사람을 누르면 빠진다.
## 벌목장에는 목수, 광산에는 광부 정예가 앉을 수 있다.

## 일하는 사람이 바뀌었다. 인구와 식량 표시를 고칠 때 쓴다
signal changed
signal closed

@export var title_label: Label
@export var slots: Container
@export var hint_label: Label
@export var close_button: Button
## 빈 칸을 누르면 뜨는, 누구를 보낼지 고르는 창
@export var picker: Control
@export var picker_cards: Container
@export var picker_close: Button

var _state: RunState
var _sites: Worksites
var _kind: Buildings.Kind


func _ready() -> void:
	close_button.pressed.connect(closed.emit)
	picker_close.pressed.connect(picker.hide)


func open(state: RunState, kind: Buildings.Kind) -> void:
	_state = state
	_sites = state.sites
	_kind = kind
	title_label.text = Buildings.NAMES[kind]
	picker.hide()
	_refresh()
	show()


func _refresh() -> void:
	_clear(slots)
	for unit: UnitData in _sites.experts(_kind):
		_add_slot(slots, WorkerSlot.new(null, unit.display_name, _worth(), unit.color), _sites.remove_expert.bind(unit))
	for i: int in _sites.staff(_kind):
		_add_slot(slots, WorkerSlot.new(null, "농부", "일하는 중"), _sites.remove.bind(_kind))
	for i: int in _sites.seats() - _sites.headcount(_kind):
		var empty: WorkerSlot = WorkerSlot.new(null)
		empty.pressed.connect(_open_picker, CONNECT_DEFERRED)
		slots.add_child(empty)
	var names: PackedStringArray = []
	for goods: WorksiteRules.Goods in Worksites.RULES[_kind].goods:
		names.append(Worksites.GOODS_NAMES[goods])
	var days: int = _sites.sites[_kind].days_to_gold(_sites.power(_kind))
	var income: String = "빈 자리를 눌러 사람을 보내면 금화를 법니다"
	if days > 0:
		income = "%d일 뒤 금화 +1" % days
	hint_label.text = "%s\n가끔 %s도 찾습니다" % [income, ", ".join(names)]


## 농부와, 이곳에서 일할 수 있는 정예. 다른 일을 하는 정예는 어디에 있는지 적고 어둡게 보여준다
func _open_picker() -> void:
	_clear(picker_cards)
	var farmers: int = _sites.buildings.village.farmers()
	_add_slot(picker_cards, WorkerSlot.new(null, "인구에서", "농부 %d명" % farmers), _sites.add.bind(_kind)).disabled = farmers <= 0
	for soldier: Soldier in _state.roster.all():
		var unit: UnitData = soldier.unit
		if _sites.is_expert(_kind, unit) and unit not in _sites.experts(_kind):
			var job: String = _state.where_is(unit)
			_add_slot(picker_cards, WorkerSlot.new(null, unit.display_name, job if not job.is_empty() else _worth(), unit.color), _sites.add_expert.bind(_kind, unit)).disabled = not job.is_empty()
	picker.show()


## 정예 한 명이 농부 몇 명 몫인지
func _worth() -> String:
	return "농부 %d명 몫" % Worksites.RULES[_kind].expert_power


## 누른 칸은 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
func _add_slot(box: Container, slot: WorkerSlot, action: Callable) -> WorkerSlot:
	slot.pressed.connect(_change.bind(action), CONNECT_DEFERRED)
	box.add_child(slot)
	return slot


func _change(action: Callable) -> void:
	action.call()
	picker.hide()
	_refresh()
	changed.emit()


func _clear(box: Container) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()
