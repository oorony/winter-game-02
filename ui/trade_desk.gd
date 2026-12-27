class_name TradeDesk
extends PanelContainer
## 펜촉 창: 가진 재료와 아이템, 식량을 카드로 보여준다. 카드를 누르면 금화 1만큼 바로 팔거나 산다. 규칙은 docs/gold.md

## 사거나 팔았다. 집무실의 숫자를 고칠 때 쓴다
signal changed
signal closed

@export var money_label: Label
@export var cards: Container
@export var close_button: Button

var _state: RunState


func _ready() -> void:
	close_button.pressed.connect(closed.emit)


func open(state: RunState) -> void:
	_state = state
	_refresh()
	show()


func _refresh() -> void:
	for child: Node in cards.get_children():
		cards.remove_child(child)
		child.queue_free()
	var village: Village = _state.village
	var market: Market = _state.market
	var per: int = market.rules.goods_per_gold
	money_label.text = "금화 %d" % village.gold
	_add(TradeCard.Picture.WOOD, "나무 %d" % village.wood, "%d → 금화 1" % per, market.wood_worth() > 0, market.sell_wood.bind(1))
	_add(TradeCard.Picture.STONE, "돌 %d" % village.stone, "%d → 금화 1" % per, market.stone_worth() > 0, market.sell_stone.bind(1))
	var food_cost: int = village.rules.food_per_gold
	_add(TradeCard.Picture.FOOD, "식량 %d" % village.food, "%d → 금화 1" % food_cost, village.food >= food_cost, village.sell_food.bind(1))
	_add(TradeCard.Picture.FOOD, "식량 사기", "금화 1 → %d" % _state.pantry.rules.food_bought_per_gold, village.gold > 0, _state.pantry.buy.bind(1))
	var counts: Dictionary[ItemData, int] = {}
	for item: ItemData in _state.items:
		counts[item] = counts.get(item, 0) + 1
	for item: ItemData in counts:
		_add(TradeCard.Picture.ITEM, "%s %d" % [item.display_name, counts[item]], "1 → 금화 %d" % market.rules.gold_per_item, true, market.sell_item.bind(item), item.id)


func _add(picture: TradeCard.Picture, title: String, note: String, is_ready: bool, trade: Callable, item_id: StringName = &"") -> void:
	var card: TradeCard = TradeCard.new(picture, title, note, is_ready, item_id)
	# 누른 카드는 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
	card.pressed.connect(_trade.bind(trade), CONNECT_DEFERRED)
	cards.add_child(card)


func _trade(trade: Callable) -> void:
	trade.call()
	_refresh()
	changed.emit()
