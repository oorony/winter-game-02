class_name Pantry
extends RefCounted
## 식량을 사고, 모자란 날 병사와 주민 가운데 누구부터 먹일지 정한다. 기술자는 병사와 함께 먹는다. 화면은 없다. 규칙은 docs/food.md 3, 4번

enum Order { ARMY_FIRST, PEOPLE_FIRST }

## 하루치 식량을 나눈 결과. 하루를 끝내기 전에 보여줄 때도, 끝낼 때도 쓴다
class Rations:
	## 하루에 먹어야 하는 식량. 병사와 정예와 기술자 / 나머지 인구
	var army_meals: int = 0
	var people_meals: int = 0
	## 그 가운데 모자란 식량. 0이면 배불리 먹는다
	var army_short: int = 0
	var people_short: int = 0

	## 모두 배불리 먹었는지. 아니면 그날은 체력이 회복되지 않는다 (Roster.end_day)
	func is_army_fed() -> bool:
		return army_short == 0

	## 주민이 못 먹은 비율. 클수록 인구가 덜 늘고, 많이 모자라면 줄어든다
	func people_hunger() -> float:
		return float(people_short) / maxi(people_meals, 1)

var rules: PantryRules
var village: Village
## 플레이어가 고른 순서. 바꿀 때까지 날마다 이어진다
var order: Order = Order.ARMY_FIRST


func _init(new_rules: PantryRules, new_village: Village) -> void:
	rules = new_rules
	village = new_village


## 오늘을 끝내면 누가 얼마나 굶는지. 아무것도 바꾸지 않으므로 village.end_day()보다 먼저 부른다.
## soldiers는 병사와 정예의 수(정찰을 나간 유닛과 오늘 뽑은 새 병사도), crafters는 Crew.eaters()
func rations(soldiers: int, crafters: int = 0) -> Rations:
	var result: Rations = Rations.new()
	result.army_meals = soldiers * village.rules.soldier_eats + crafters * village.rules.worker_eats
	result.people_meals = village.meals(0)
	var food: int = village.food + village.harvest()
	if order == Order.ARMY_FIRST:
		result.army_short = maxi(result.army_meals - food, 0)
		result.people_short = maxi(result.people_meals - maxi(food - result.army_meals, 0), 0)
	else:
		result.people_short = maxi(result.people_meals - food, 0)
		result.army_short = maxi(result.army_meals - maxi(food - result.people_meals, 0), 0)
	return result


## 금화 gold만큼 식량을 산다. 금화가 모자라면 아무것도 바꾸지 않고 false.
func buy(gold: int) -> bool:
	if gold <= 0 or gold > village.gold:
		return false
	village.gold -= gold
	village.food += gold * rules.food_bought_per_gold
	village.changed.emit()
	return true
