class_name PeddlerDesk
extends PanelContainer
## 떠돌이 상인의 창: 가져온 물건을 그림으로 늘어놓는다. 물건을 누르면 bought가 나오고, 사는 일은 받은 쪽이 한 뒤 refresh()를 부른다.

signal bought(index: int)
signal closed

const CARD_SIZE: Vector2 = Vector2(210.0, 250.0)

@export var money_label: Label
@export var goods: Container
@export var close_button: Button

var _peddler: Peddler
var _village: Village


func _ready() -> void:
	close_button.pressed.connect(closed.emit)


func open(peddler: Peddler, village: Village) -> void:
	_peddler = peddler
	_village = village
	refresh()
	show()


func refresh() -> void:
	for child: Node in goods.get_children():
		goods.remove_child(child)
		child.queue_free()
	money_label.text = "금화 %d" % _village.gold
	for i: int in _peddler.offers.size():
		var offer: Peddler.Offer = _peddler.offers[i]
		var is_item: bool = offer.ware == Peddler.Ware.ITEM
		var note: String = "%s\n" % ForgeDesk.effects_of(offer.item) if is_item else ""
		note += "샀음" if offer.is_sold else "금화 %d" % offer.price
		var picture: TradeCard.Picture = TradeCard.Picture.IRON if offer.ware == Peddler.Ware.IRON else TradeCard.Picture.BONE
		var card: TradeCard = TradeCard.new(TradeCard.Picture.ITEM if is_item else picture, offer.label(), note, _peddler.can_buy(i, _village), offer.item.id if is_item else &"")
		card.custom_minimum_size = CARD_SIZE
		# 누른 카드는 refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
		card.pressed.connect(bought.emit.bind(i), CONNECT_DEFERRED)
		goods.add_child(card)
