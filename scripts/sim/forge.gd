class_name Forge
extends RefCounted
## 대장간에서 아이템을 만들고, 만든 것을 정예에게 끼운다. 화면은 없고, 날은 DayJob이 센다. 규칙은 docs/smithy.md
## 대장간 사람이 모두 붙어서 한 번에 하나만 만든다.

var rules: ForgeRules
var village: Village
## 아무도 끼지 않은 아이템. RunState.items를 그대로 받아 함께 쓴다
var stock: Array[ItemData]
## 잠겨 있다가 열린 아이템. RunState.blueprints를 그대로 받아 함께 쓴다. 한 번 열리면 닫히지 않는다
var opened: Array[ItemData]
## 만드는 중인 아이템. 없으면 null
var making: ItemData = null


func _init(new_rules: ForgeRules, new_village: Village, new_stock: Array[ItemData], new_opened: Array[ItemData]) -> void:
	rules = new_rules
	village = new_village
	stock = new_stock
	opened = new_opened


## 만드느라 바쁜 사람 수. 이 사람들은 대장간에서 뺄 수 없다
func busy_workers() -> int:
	return 0 if making == null else rules.workers


func is_locked(item: ItemData) -> bool:
	return item.needs_blueprint and item not in opened


## 마법사가 있으면 지팡이를 연다. 대장간이 있을 때 날마다 부르고, 이번에 새로 열린 것을 돌려준다 (알림에 쓴다).
func open_new(has_mage: bool) -> Array[ItemData]:
	var fresh: Array[ItemData] = rules.items.filter(func(item: ItemData) -> bool: return has_mage and item.opens_with_mage and is_locked(item))
	opened.append_array(fresh)
	return fresh


## 뼈로 만드는 아이템 가운데 아직 잠긴 것. 재료 연구로 한꺼번에 열린다
func locked_bone_items() -> Array[ItemData]:
	return rules.items.filter(func(item: ItemData) -> bool: return item.bone > 0 and is_locked(item))


## 철로 만드는 아이템 가운데 아직 잠긴 것
func locked_iron_items() -> Array[ItemData]:
	return rules.items.filter(func(item: ItemData) -> bool: return item.iron > 0 and is_locked(item))


func has_materials(item: ItemData) -> bool:
	return village.wood >= item.wood and village.stone >= item.stone and village.bone >= item.bone and village.iron >= item.iron


## workers는 지금 대장간에 있는 사람 수
func can_make(item: ItemData, workers: int) -> bool:
	return making == null and workers >= rules.workers and item in rules.items and not is_locked(item) and has_materials(item)


## 재료를 쓰고 만들기 시작한다. 돌려준 일을 RunState.jobs에 넣는다. 시작할 수 없으면 아무것도 바꾸지 않고 null.
func start(item: ItemData, workers: int) -> DayJob:
	if not can_make(item, workers):
		return null
	var job: DayJob = DayJob.new("%s 만들기" % item.display_name, rules.days, DayJob.Kind.MAKE)
	job.finished.connect(_finish)
	making = item
	village.wood -= item.wood
	village.stone -= item.stone
	village.bone -= item.bone
	village.iron -= item.iron
	village.changed.emit()
	return job


## 남은 아이템 하나를 정예에게 끼운다. 아이템이 없거나 낄 수 없으면 아무것도 바꾸지 않고 false.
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


func _finish() -> void:
	stock.append(making)
	making = null
