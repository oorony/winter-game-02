class_name SiteDesk
extends PanelContainer
## 벌목장과 광산 창: 일하는 사람 네 칸만 보여준다. 빈 칸을 누르면 농부가 오고, 사람을 누르면 농사로 돌아간다.

## 일하는 사람이 바뀌었다. 인구와 식량 표시를 고칠 때 쓴다
signal changed
signal closed

@export var title_label: Label
@export var slots: Container
@export var hint_label: Label
@export var close_button: Button

var _sites: Worksites
var _kind: Buildings.Kind


func _ready() -> void:
	close_button.pressed.connect(closed.emit)


func open(sites: Worksites, kind: Buildings.Kind) -> void:
	_sites = sites
	_kind = kind
	title_label.text = Buildings.NAMES[kind]
	_refresh()
	show()


func _refresh() -> void:
	for child: Node in slots.get_children():
		slots.remove_child(child)
		child.queue_free()
	var count: int = _sites.staff(_kind)
	for i: int in _sites.seats():
		var is_here: bool = i < count
		var slot: WorkerSlot = WorkerSlot.new(null, "농부" if is_here else "", "일하는 중" if is_here else "")
		slot.disabled = not is_here and _sites.buildings.village.farmers() <= 0
		# 누른 칸은 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
		slot.pressed.connect(_change.bind(_sites.remove if is_here else _sites.add), CONNECT_DEFERRED)
		slots.add_child(slot)
	var names: PackedStringArray = []
	for goods: WorksiteRules.Goods in Worksites.RULES[_kind].goods:
		names.append(Worksites.GOODS_NAMES[goods])
	var days: int = _sites.sites[_kind].days_to_gold(count)
	var income: String = "농부를 보내면 금화를 법니다"
	if days > 0:
		income = "%s 금화 +1" % ("오늘" if days == 1 else "%d일 뒤" % (days - 1))
	hint_label.text = "%s\n가끔 %s도 찾습니다" % [income, ", ".join(names)]


func _change(action: Callable) -> void:
	action.call(_kind)
	_refresh()
	changed.emit()
