class_name Forge
extends RefCounted
## 대장간에서 아이템을 만들고, 만든 것을 유닛에게 끼운다. 화면은 없고, 날은 DayJob이 센다.
## 하나에 대장간 사람 한 명이 붙는다. 쉬는 사람과 금화가 있으면 여러 개를 함께 만든다.

var rules: ForgeRules
## 아무도 끼지 않은 아이템. RunState.items를 그대로 받아 함께 쓴다
var stock: Array[ItemData]
## 만드는 중인 아이템
var making: Array[ItemData] = []


func _init(new_rules: ForgeRules, new_stock: Array[ItemData]) -> void:
	rules = new_rules
	stock = new_stock


## 만드느라 바쁜 사람 수. 이 사람들은 대장간에서 뺄 수 없다
func busy_workers() -> int:
	return making.size()


## 설계도를 찾아야 만들 수 있는데 아직 못 찾은 아이템인지
func is_locked(item: ItemData, blueprints: Array[ItemData]) -> bool:
	return item.needs_blueprint and item not in blueprints


## idle_workers는 대장간 사람 가운데 지금 아무 일도 하지 않는 사람 수
func can_make(item: ItemData, idle_workers: int, gold: int, blueprints: Array[ItemData]) -> bool:
	return idle_workers > 0 and item in rules.items and not is_locked(item, blueprints) and gold >= item.gold


## 금화를 쓰고 만들기 시작한다. 돌려준 일을 RunState.jobs에 넣는다. 시작할 수 없으면 아무것도 바꾸지 않고 null.
func start(item: ItemData, idle_workers: int, village: Village, blueprints: Array[ItemData]) -> DayJob:
	if not can_make(item, idle_workers, village.gold, blueprints):
		return null
	var job: DayJob = DayJob.new("%s 만들기" % item.display_name, rules.days)
	job.finished.connect(_finish.bind(item))
	making.append(item)
	village.gold -= item.gold
	village.changed.emit()
	return job


## 남은 아이템 하나를 끼운다. 아이템이 없거나 낄 자리가 없으면 아무것도 바꾸지 않고 false.
func give(item: ItemData, soldier: Soldier) -> bool:
	if item not in stock or not soldier.equip(item):
		return false
	stock.erase(item)
	return true


## 낀 아이템을 빼서 되돌려 놓는다. 끼고 있지 않으면 false.
func take_back(item: ItemData, soldier: Soldier) -> bool:
	if not soldier.unequip(item):
		return false
	stock.append(item)
	return true


func _finish(item: ItemData) -> void:
	making.erase(item)
	stock.append(item)
