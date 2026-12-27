class_name InnDesk
extends PanelContainer
## 여관 창: 손님 다섯 명을 나란히 보여준다. 데려오는 일은 hired를 받은 쪽이 하고, refresh()로 다시 그린다.

signal hired(guest: UnitData)
signal closed

@export var money_label: Label
@export var guests: Container
@export var hint_label: Label
@export var close_button: Button

var _inn: Inn
var _village: Village


func _ready() -> void:
	close_button.pressed.connect(closed.emit)


func open(inn: Inn, village: Village) -> void:
	_inn = inn
	_village = village
	refresh()
	show()


func refresh() -> void:
	for child: Node in guests.get_children():
		guests.remove_child(child)
		child.queue_free()
	money_label.text = "금화 %d" % _village.gold
	for guest: UnitData in _inn.guests:
		var card: GuestCard = GuestCard.new(guest, _inn.price_of(guest), _inn.can_hire(guest, _village.gold))
		# 누른 카드는 refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
		card.hire_pressed.connect(hired.emit.bind(guest), CONNECT_DEFERRED)
		guests.add_child(card)
	if _inn.is_free:
		hint_label.text = "첫 한 명은 공짜로 데려올 수 있습니다"
	elif _inn.guests.is_empty():
		hint_label.text = "남은 손님이 없습니다. 웨이브를 막으면 새 손님이 옵니다"
	else:
		hint_label.text = "웨이브를 막으면 손님이 바뀝니다. 정예도 하루에 식량을 %d씩 먹습니다" % _village.rules.soldier_eats
