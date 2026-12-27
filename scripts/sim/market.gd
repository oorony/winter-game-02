class_name Market
extends RefCounted
## 가진 나무, 돌, 아이템을 팔아 금화를 받는다. 화면은 없다. 식량은 Village.sell_food()로 판다.

var rules: MarketRules
var village: Village
## 아무도 끼지 않은 아이템. RunState.items를 그대로 받아 함께 쓴다
var stock: Array[ItemData]


func _init(new_rules: MarketRules, new_village: Village, new_stock: Array[ItemData]) -> void:
	rules = new_rules
	village = new_village
	stock = new_stock


## 나무를 모두 팔면 받는 금화. 모자란 나머지는 팔 수 없다
func wood_worth() -> int:
	return _worth(village.wood)


## 돌을 모두 팔면 받는 금화
func stone_worth() -> int:
	return _worth(village.stone)


## 금화 amount만큼을 받고 나무를 판다. 모자라면 아무것도 바꾸지 않고 false.
func sell_wood(amount: int) -> bool:
	if amount <= 0 or amount > wood_worth():
		return false
	village.wood -= amount * rules.goods_per_gold
	_earn(amount)
	return true


## 금화 amount만큼을 받고 돌을 판다. 모자라면 아무것도 바꾸지 않고 false.
func sell_stone(amount: int) -> bool:
	if amount <= 0 or amount > stone_worth():
		return false
	village.stone -= amount * rules.goods_per_gold
	_earn(amount)
	return true


## 아이템 하나를 판다. 정예가 끼고 있는 것은 먼저 빼야 한다(Forge.take_back). 가진 것이 없으면 false.
func sell_item(item: ItemData) -> bool:
	if item not in stock:
		return false
	stock.erase(item)
	_earn(rules.gold_per_item)
	return true


func _worth(count: int) -> int:
	@warning_ignore("integer_division")
	return count / rules.goods_per_gold


func _earn(gold: int) -> void:
	village.gold += gold
	village.changed.emit()
