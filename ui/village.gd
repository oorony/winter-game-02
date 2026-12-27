class_name Village
extends RefCounted
## 마을의 인구, 금화, 식량과 하루 계산. 화면은 없다.
## 병사가 된 사람은 people에 들지 않는다. 병사 수는 필요할 때마다 받고, 정예도 병사로 센다.

signal changed

var rules: VillageRules
## 병사가 아닌 인구. 건물에 배정된 사람도 든다
var people: int
## 건물에 배정된 사람. 나머지는 알아서 농사를 짓는다
var workers: int = 0
var gold: int
var food: int
## 아직 한 명이 되지 못한 인구 변화. 조금씩 늘어도 며칠 모이면 한 명이 된다
var _part: float = 0.0


func _init(new_rules: VillageRules) -> void:
	rules = new_rules
	people = rules.start_people
	food = rules.start_food
	gold = rules.start_gold


func farmers() -> int:
	return people - workers


## 하루에 만드는 식량
func harvest() -> int:
	return farmers() * rules.food_per_farmer


## 하루에 먹어야 하는 식량
func meals(soldiers: int) -> int:
	return farmers() * rules.farmer_eats + workers * rules.worker_eats + soldiers * rules.soldier_eats


## 오늘을 끝내면 모자랄 식량. 넉넉하면 0
func shortage(soldiers: int) -> int:
	return maxi(meals(soldiers) - food - harvest(), 0)


## 오늘을 끝내면 늘거나 줄 인구. 하루 변화를 미리 보여줄 때도 쓴다.
func people_change(soldiers: int) -> int:
	return _whole(_part + _growth(soldiers))


## 하루를 끝낸다. 모자란 식량은 빚으로 남지 않고, 대신 인구가 덜 늘거나 준다.
func end_day(soldiers: int) -> void:
	var growth: float = _part + _growth(soldiers)
	food = maxi(food + harvest() - meals(soldiers), 0)
	people = maxi(people + _whole(growth), 0)
	_part = growth - _whole(growth)
	workers = mini(workers, people)
	changed.emit()


## 건물에 배정한 사람 수를 바꾼다. 사람이 모자라면 바꾸지 않고 false.
func assign(count: int) -> bool:
	if count < 0 or count > people:
		return false
	workers = count
	changed.emit()
	return true


## 금화 amount만큼을 받고 식량을 판다. 식량이 모자라면 팔지 않고 false.
func sell_food(amount: int) -> bool:
	var cost: int = amount * rules.food_per_gold
	if amount <= 0 or cost > food:
		return false
	food -= cost
	gold += amount
	changed.emit()
	return true


## 오늘 늘거나 줄 인구. 모자란 비율이 hunger_limit이면 0, 그보다 크면 줄어든다.
func _growth(soldiers: int) -> float:
	var hunger: float = float(shortage(soldiers)) / maxi(meals(soldiers), 1)
	return people * maxf(rules.growth_rate * (1.0 - hunger / rules.hunger_limit), -rules.max_loss_rate)


## 0쪽으로 버린 정수. 0.03을 여러 번 더해 생기는 아주 작은 오차는 무시한다
func _whole(value: float) -> int:
	return int(value + signf(value) * 0.0001)
