class_name SiteDesk
extends PanelContainer
## 벌목장과 광산 창: 일하는 사람 네 칸만 보여준다. 빈 칸을 누르면 농부가 오고, 사람을 누르면 돌아간다.
## 벌목장에는 목수, 광산에는 광부도 앉힐 수 있어서, 쉬는 정예가 있으면 아래에 나온다.

## 일하는 사람이 바뀌었다. 인구와 식량 표시를 고칠 때 쓴다
signal changed
signal closed

@export var title_label: Label
@export var slots: Container
## 앉힐 수 있는 정예. 없으면 숨는다
@export var expert_cards: Container
@export var hint_label: Label
@export var close_button: Button

var _sites: Worksites
var _kind: Buildings.Kind
## 앉힐 수 있는 정예. 자리에서 빼면 다시 들어온다
var _free: Array[UnitData] = []


func _ready() -> void:
	close_button.pressed.connect(closed.emit)


## units: 다른 일을 하지 않는 유닛
func open(sites: Worksites, kind: Buildings.Kind, units: Array[UnitData]) -> void:
	_sites = sites
	_kind = kind
	_free = units.filter(func(unit: UnitData) -> bool: return sites.is_expert(kind, unit))
	title_label.text = Buildings.NAMES[kind]
	_refresh()
	show()


func _refresh() -> void:
	for box: Container in [slots, expert_cards]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var experts: Array[UnitData] = _sites.experts(_kind)
	for unit: UnitData in experts:
		_add_slot(slots, WorkerSlot.new(null, unit.display_name, _worth(), unit.color), _unseat.bind(unit))
	for i: int in _sites.staff(_kind):
		_add_slot(slots, WorkerSlot.new(null, "농부", "일하는 중"), _sites.remove.bind(_kind))
	var is_full: bool = _sites.headcount(_kind) >= _sites.seats()
	for i: int in _sites.seats() - _sites.headcount(_kind):
		_add_slot(slots, WorkerSlot.new(null), _sites.add.bind(_kind)).disabled = _sites.buildings.village.farmers() <= 0
	for unit: UnitData in _free:
		_add_slot(expert_cards, WorkerSlot.new(null, unit.display_name, _worth(), unit.color), _seat.bind(unit)).disabled = is_full
	expert_cards.visible = not _free.is_empty()
	var names: PackedStringArray = []
	for goods: WorksiteRules.Goods in Worksites.RULES[_kind].goods:
		names.append(Worksites.GOODS_NAMES[goods])
	var days: int = _sites.sites[_kind].days_to_gold(_sites.power(_kind))
	var income: String = "농부를 보내면 금화를 법니다"
	if days > 0:
		income = "%s 금화 +1" % ("오늘" if days == 1 else "%d일 뒤" % (days - 1))
	hint_label.text = "%s\n가끔 %s도 찾습니다" % [income, ", ".join(names)]


## 정예 한 명이 농부 몇 명 몫인지
func _worth() -> String:
	return "농부 %d명 몫" % Worksites.RULES[_kind].expert_power


## 누른 칸은 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
func _add_slot(box: Container, slot: WorkerSlot, action: Callable) -> WorkerSlot:
	slot.pressed.connect(_change.bind(action), CONNECT_DEFERRED)
	box.add_child(slot)
	return slot


func _seat(unit: UnitData) -> void:
	if _sites.add_expert(_kind, unit):
		_free.erase(unit)


func _unseat(unit: UnitData) -> void:
	_sites.remove_expert(unit)
	_free.append(unit)


func _change(action: Callable) -> void:
	action.call()
	_refresh()
	# 정예가 앉을 자리가 없어지면 창도 함께 줄어든다
	reset_size()
	changed.emit()
