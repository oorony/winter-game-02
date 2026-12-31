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
## 본성 지하에 가둔 사람. people에 들고 농부만큼 먹지만 농사는 짓지 않는다
var jailed: int = 0
var gold: int
## 대장간에서 장비를 만들거나 성벽을 고칠 때 쓰는 재료
var wood: int
var stone: int
## 해골 웨이브를 막으면 얻는다. 뼈 장비를 만들 때 쓴다
var bone: int = 0
## 골렘 웨이브를 막으면 얻는다. 철 장비와 대포를 만들 때 쓴다
var iron: int = 0
## 슬라임 웨이브를 막으면 얻는다. 기름솥을 만들 때 쓴다
var slime: int = 0
var food: int
## 밭마다의 풍작 단계. 항상 높은 밭이 앞이다. 여기에 없는 밭은 1단계다
var _levels: Array[int] = []
## 아직 한 명이 되지 못한 인구 변화. 조금씩 늘어도 며칠 모이면 한 명이 된다
var _part: float = 0.0
## 날마다 늘어나는 인구에 곱하는 값. 축제를 열면 그 웨이브 동안 커진다. 줄어들 때는 쓰지 않는다
var growth_boost: float = 1.0


func _init(new_rules: VillageRules) -> void:
	rules = new_rules
	people = rules.start_people
	food = rules.start_food
	gold = rules.start_gold
	wood = rules.start_wood
	stone = rules.start_stone


## 나무와 돌을 더한 수
func goods() -> int:
	return wood + stone


## 나무와 돌을 합쳐서 amount만큼 쓴다. 많이 가진 쪽부터 써서 두 가지가 고르게 남는다.
func spend_goods(amount: int) -> void:
	for i: int in mini(amount, goods()):
		if wood >= stone:
			wood -= 1
		else:
			stone -= 1


func farmers() -> int:
	return people - workers - jailed


## 하루에 만드는 식량
func harvest() -> int:
	var total: int = 0
	for i: int in field_count():
		total += farmers_in(i) * rules.food_by_level[field_level(i) - 1]
	return total


## 농부가 있는 밭과, 비었지만 아직 단계가 남은 밭의 수
func field_count() -> int:
	return maxi(ceili(float(farmers()) / rules.farmers_per_field), _levels.size())


func field_level(index: int) -> int:
	return _levels[index] if index < _levels.size() else 1


## 농부는 단계가 높은 앞쪽 밭부터 채운다. 그래서 농부를 빼면 단계가 낮은 밭부터 빈다.
func farmers_in(index: int) -> int:
	return clampi(farmers() - index * rules.farmers_per_field, 0, rules.farmers_per_field)


## 오늘을 끝내면 바뀔 단계. 꽉 차면 오르고, 텅 비면 내려가고, 덜 차면 그대로다.
func field_change(index: int) -> int:
	var level: int = field_level(index)
	if farmers_in(index) == rules.farmers_per_field:
		return 1 if level < rules.food_by_level.size() else 0
	return -1 if farmers_in(index) == 0 and level > 1 else 0


## 하루에 먹어야 하는 식량
func meals(soldiers: int) -> int:
	return (farmers() + jailed) * rules.farmer_eats + workers * rules.worker_eats + soldiers * rules.soldier_eats


## 오늘을 끝내면 모자랄 식량. 넉넉하면 0
func shortage(soldiers: int) -> int:
	return maxi(meals(soldiers) - food - harvest(), 0)


## 오늘을 끝내면 늘거나 줄 인구. 하루 변화를 미리 보여줄 때도 쓴다. hunger는 주민이 못 먹은 비율 (Pantry.Rations.people_hunger)
func people_change(soldiers: int, hunger: float = 0.0) -> int:
	return _whole(_part + _growth(soldiers, hunger))


## 하루를 끝낸다. 모자란 식량은 빚으로 남지 않고, 대신 인구가 덜 늘거나 준다.
func end_day(soldiers: int, hunger: float = 0.0) -> void:
	var growth: float = _part + _growth(soldiers, hunger)
	food = maxi(food + harvest() - meals(soldiers), 0)
	_grow_fields()
	_part = growth - _whole(growth)
	change_people(_whole(growth))
	changed.emit()


## 인구를 더하거나 뺀다. 모자라면 가둔 사람과 건물에 앉은 사람의 수도 맞춘다. changed는 부른 쪽이 보낸다.
func change_people(amount: int) -> void:
	people = maxi(people + amount, 0)
	jailed = mini(jailed, people)
	workers = mini(workers, people - jailed)


func _growth(soldiers: int, hunger: float) -> float:
	var growth: float = Census.growth(rules, people, soldiers, hunger)
	return growth * growth_boost if growth > 0.0 else growth


## 건물에 배정한 사람 수를 바꾼다. 사람이 모자라면 바꾸지 않고 false.
func assign(count: int) -> bool:
	if count < 0 or count > people - jailed:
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


## 적이 밭을 짓밟아 단계가 내려간다. is_all이 아니면 절반만 내려가고, 좋은 밭만 망가지지 않게 하나 건너 하나씩 고른다.
func trample_fields(is_all: bool) -> void:
	var levels: Array[int] = []
	for i: int in _levels.size():
		var level: int = _levels[i] - (rules.trample_drop if is_all or i % 2 == 0 else 0)
		if level > 1:
			levels.append(level)
	levels.sort()
	levels.reverse()
	_levels = levels
	changed.emit()


## 농부가 있고 풍작 단계가 더 오를 수 있는 밭의 번호
func growable_fields() -> Array[int]:
	var fields: Array[int] = []
	for i: int in field_count():
		if farmers_in(i) > 0 and field_level(i) < rules.food_by_level.size():
			fields.append(i)
	return fields


## 밭 하나의 단계를 1 올린다. 높은 밭이 앞에 오도록 순서도 맞춘다.
func raise_field(index: int) -> void:
	var levels: Array[int] = _levels.duplicate()
	if index < levels.size():
		levels[index] = mini(levels[index] + 1, rules.food_by_level.size())
	else:
		levels.append(2)
	levels.sort()
	levels.reverse()
	_levels = levels
	changed.emit()


## 오늘 일한 농부로 밭의 단계를 바꾼다. 꽉 찬 밭은 앞에만 있으므로 순서는 그대로 높은 밭부터다.
func _grow_fields() -> void:
	var levels: Array[int] = []
	for i: int in field_count():
		var level: int = field_level(i) + field_change(i)
		# 1단계인 밭은 새로 만든 밭과 같으므로 적어 두지 않는다
		if level > 1:
			levels.append(level)
	_levels = levels


## 0쪽으로 버린 정수. 0.03을 여러 번 더해 생기는 아주 작은 오차는 무시한다
func _whole(value: float) -> int:
	return int(value + signf(value) * 0.0001)
