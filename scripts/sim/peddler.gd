class_name Peddler
extends RefCounted
## 떠돌이 상인이 가져온 물건과, 그것을 금화로 사는 계산. 화면은 없다. 규칙은 docs/events.md 3번
## 온 날에만 머문다. RunState.peddler가 null이 아니면 지금 살 수 있다.

enum Ware { IRON, BONE, ITEM, BLUEPRINT }

## 파는 물건 하나
class Offer:
	var ware: Ware
	var price: int
	## 한 번에 받는 개수
	var amount: int = 1
	## 장비일 때만 있다
	var item: ItemData = null
	var is_sold: bool = false

	func label() -> String:
		return item.display_name if ware == Ware.ITEM else "%s %d개" % ["철" if ware == Ware.IRON else "뼈", amount]

var offers: Array[Offer] = []


## goods: 가져올 수 있는 장비. 같은 random_seed면 물건이 항상 같다.
func _init(rules: TownEventRules, goods: Array[ItemData], random_seed: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = random_seed
	var wares: Array[Ware] = rules.peddler_sells.duplicate()
	var items: Array[ItemData] = goods.duplicate()
	while offers.size() < rules.peddler_offers:
		# 파는 종류가 모자라면 남은 자리는 서로 다른 장비로 채운다
		var ware: Ware = Ware.ITEM if wares.is_empty() else wares.pop_at(rng.randi_range(0, wares.size() - 1))
		var offer: Offer = Offer.new()
		offer.ware = ware
		offer.price = rules.peddler_prices[ware]
		if ware == Ware.BONE:
			offer.amount = rules.peddler_bones
		elif ware == Ware.IRON:
			offer.amount = rules.peddler_irons
		elif ware == Ware.ITEM:
			if items.is_empty():
				if wares.is_empty():
					return
				continue
			offer.item = items.pop_at(rng.randi_range(0, items.size() - 1))
		offers.append(offer)


func can_buy(index: int, village: Village) -> bool:
	return not offers[index].is_sold and village.gold >= offers[index].price


## 물건 하나를 산다. 장비는 stock(RunState.items)에 넣는다. 이미 샀거나 금화가 모자라면 아무것도 바꾸지 않고 false.
func buy(index: int, village: Village, stock: Array[ItemData]) -> bool:
	if not can_buy(index, village):
		return false
	var offer: Offer = offers[index]
	offer.is_sold = true
	village.gold -= offer.price
	if offer.ware == Ware.ITEM:
		stock.append(offer.item)
	elif offer.ware == Ware.IRON:
		village.iron += offer.amount
	else:
		village.bone += offer.amount
	village.changed.emit()
	return true
