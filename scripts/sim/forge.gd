class_name Forge
extends RefCounted
## 대장간에서 아이템과 방어시설을 만들고, 만든 아이템을 정예에게 끼운다. 화면은 없고, 날은 DayJob이 센다. 규칙은 docs/smithy.md
## 대장간 사람이 모두 붙어서 한 번에 하나만 만든다.

var rules: ForgeRules
var village: Village
## 아무도 끼지 않은 아이템. RunState.items를 그대로 받아 함께 쓴다
var stock: Array[ItemData]
## 잠겨 있다가 열린 아이템. RunState.blueprints를 그대로 받아 함께 쓴다. 한 번 열리면 닫히지 않는다
var opened: Array[ItemData]
## 만드는 중인 아이템. 없으면 null
var making: ItemData = null
## 만드는 중인 방어시설. 없으면 null. 아이템과 함께 만들지 못한다
var making_defense: DefenseData = null
## 만들어 둔 방어시설. 놓은 것도 들어 있다
var defenses: Array[Defense] = []
## 조건이 맞아서 열린 방어시설. 한 번 열리면 닫히지 않는다
var opened_defenses: Array[DefenseData] = []


func _init(new_rules: ForgeRules, new_village: Village, new_stock: Array[ItemData], new_opened: Array[ItemData]) -> void:
	rules = new_rules
	village = new_village
	stock = new_stock
	opened = new_opened


## 만드느라 바쁜 사람 수. 이 사람들은 대장간에서 뺄 수 없다
func busy_workers() -> int:
	return rules.workers if is_busy() else 0


func is_busy() -> bool:
	return making != null or making_defense != null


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
	return not is_busy() and workers >= rules.workers and item in rules.items and not is_locked(item) and has_materials(item)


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


## 조건이 맞는 방어시설을 연다. 대장간이 있을 때 날마다 부르고, 이번에 새로 열린 것을 돌려준다 (알림에 쓴다).
## has_builder는 목수나 석공이 있는지
func open_defenses(has_builder: bool) -> Array[DefenseData]:
	var fresh: Array[DefenseData] = rules.defenses.filter(func(data: DefenseData) -> bool: return data not in opened_defenses and _is_ready(data, has_builder))
	opened_defenses.append_array(fresh)
	return fresh


func _is_ready(data: DefenseData, has_builder: bool) -> bool:
	match data.opens_with:
		DefenseData.Opening.BUILDER:
			return has_builder
		DefenseData.Opening.SLIME:
			return village.slime > 0
		DefenseData.Opening.IRON:
			return opened.any(func(item: ItemData) -> bool: return item.iron > 0)
	return true


func can_make_defense(data: DefenseData, workers: int) -> bool:
	return not is_busy() and workers >= rules.workers and data in opened_defenses and _has_materials_for(data)


func _has_materials_for(data: DefenseData) -> bool:
	return village.gold >= data.gold and village.wood >= data.wood and village.stone >= data.stone and village.iron >= data.iron and village.slime >= data.slime


## start()와 같지만 방어시설을 만든다. 시작할 수 없으면 아무것도 바꾸지 않고 null.
func start_defense(data: DefenseData, workers: int) -> DayJob:
	if not can_make_defense(data, workers):
		return null
	var job: DayJob = DayJob.new("%s 만들기" % data.display_name, rules.days, DayJob.Kind.MAKE)
	job.finished.connect(_finish_defense)
	making_defense = data
	village.gold -= data.gold
	village.wood -= data.wood
	village.stone -= data.stone
	village.iron -= data.iron
	village.slime -= data.slime
	village.changed.emit()
	return job


## 시설에 타 있는 병사 모두. 구역의 칸을 따로 쓰지 않아서 Zone.units에는 없다
func crew() -> Array[UnitData]:
	var aboard: Array[UnitData] = []
	for defense: Defense in defenses:
		if defense.crew != null:
			aboard.append(defense.crew)
	return aboard


## 웨이브를 막은 뒤 한 번 부른다. 시설의 남은 체력과 쓰러진 병사를 옮겨 적고, 무너진 칸 위의 시설을 잃고, 없어진 것을 구역에서도 치운다.
## 없어진 시설에 탔던 병사가 살아 있으면 그 자리에 세운다. 구역의 유닛이 늘어나므로, 쓰러진 유닛을 구역에서 뺀 뒤에 부른다. 없어진 것을 돌려준다.
func finish_battle(sim: BattleSim, zones: Array[Zone]) -> Array[Defense]:
	for unit: BattleUnit in sim.defenses:
		unit.defense.hp = unit.hp
		# 기름솥은 부으면, 바리케이드는 맞으면 쓴 것이다
		if unit.has_poured or (not unit.defense.data.needs_crew and unit.lowest_hp < unit.start_hp):
			unit.defense.is_used = true
	for defense: Defense in sim.crews:
		if sim.crews[defense].hp <= 0.0:
			defense.crew = null
	for zone: Zone in zones:
		if zone.kind == Combat.ZoneKind.WALL and sim.wall.state_of(BattleWall.cell_at(zone.rect.get_center().x)) == BattleWall.State.COLLAPSED:
			for defense: Defense in zone.defenses:
				defense.hp = 0.0
	var gone: Array[Defense] = _clear_broken_defenses()
	for zone: Zone in zones:
		for defense: Defense in gone:
			var index: int = zone.defenses.find(defense)
			if index == -1:
				continue
			var cell: Vector2i = zone.defense_cells[index]
			zone.remove_defense(defense)
			if defense.crew != null:
				zone.place(defense.leave(), cell)
	return gone


## 부서진 것과 쓴 1회용을 치우고, 치운 것을 돌려준다.
func _clear_broken_defenses() -> Array[Defense]:
	var gone: Array[Defense] = defenses.filter(func(defense: Defense) -> bool: return not defense.is_kept())
	for defense: Defense in gone:
		defenses.erase(defense)
	return gone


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


func _finish_defense() -> void:
	for i: int in making_defense.made_count:
		defenses.append(Defense.new(making_defense))
	making_defense = null
