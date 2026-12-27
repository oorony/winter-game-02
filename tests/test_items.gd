extends TestCase
## 기본 무기 (이슈 #50): 끼우기, 전투에 주는 효과, 쓰러진 유닛의 아이템이 돌아오기

const WARRIOR: UnitData = preload("res://data/units/warrior.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")
const STORM: UnitData = preload("res://data/units/storm_mage.tres")
const RAIDER: UnitData = preload("res://data/enemies/raider.tres")
const SWORD: ItemData = preload("res://data/items/sword.tres")
const ARMOR: ItemData = preload("res://data/items/armor.tres")
const ITEM_DIR: String = "res://data/items/"


func _items() -> Array[ItemData]:
	var items: Array[ItemData] = []
	for file: String in DirAccess.get_files_at(ITEM_DIR):
		items.append(load(ITEM_DIR + file))
	return items


## 성문 앞에 유닛 하나, 적 한 명이 바로 옆에 있는 전투
func _duel(unit: UnitData) -> BattleSim:
	var zone: Zone = Zone.new()
	zone.kind = Combat.ZoneKind.GATE
	zone.rect = Rect2(560.0, 800.0, 480.0, 80.0)
	zone.add(unit)
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = RAIDER
	var wave: WaveData = WaveData.new()
	wave.entries = [entry]
	var sim: BattleSim = BattleSim.new()
	sim.setup([zone], wave, 1)
	sim.step()
	sim.units[1].position = sim.units[0].position
	return sim


func test_item_files_are_valid() -> void:
	var stats: StatBlock = StatBlock.new()
	var open_count: int = 0
	for item: ItemData in _items():
		check(item.id != &"" and item.display_name != "" and not item.bonus.is_empty(), "%s: 이름과 효과가 있음" % item.resource_path)
		check(item.bonus.keys().all(func(stat: StringName) -> bool: return stat in stats), "%s: 있는 능력치만 올림" % item.display_name)
		open_count += 0 if item.needs_blueprint else 1
	check(open_count > 0 and open_count < _items().size(), "처음부터 만들 수 있는 것과 설계도가 필요한 것이 모두 있음")


func test_equip_changes_only_that_unit() -> void:
	var ad: float = WARRIOR.stats.ad
	var armed: UnitData = WARRIOR.with_item(SWORD)
	check_near(armed.stats.ad, ad + SWORD.bonus[&"ad"], 0.001, "낀 유닛이 강해짐")
	check(WARRIOR.stats.ad == ad and WARRIOR.items.is_empty(), "같은 종류의 다른 유닛은 그대로")
	check(armed.id == WARRIOR.id and armed.skills == WARRIOR.skills and STORM.with_item(SWORD).slot_cost == STORM.slot_cost, "나머지는 원래 유닛과 같음")


func test_two_items_at_most() -> void:
	var one: UnitData = WARRIOR.with_item(SWORD)
	var two: UnitData = one.with_item(ARMOR)
	check(one.items == [SWORD] and two.items == [SWORD, ARMOR], "두 개까지 낌")
	check_near(two.stats.ad - one.stats.ad, 0.0, 0.001, "앞에 낀 아이템이 두 번 더해지지 않음")
	check_near(two.stats.max_hp, WARRIOR.stats.max_hp + ARMOR.bonus[&"max_hp"], 0.001, "두 번째 아이템도 더해짐")
	check(not two.can_equip() and two.with_item(SWORD) == two, "세 번째는 못 낌")
	check_near(WARRIOR.with_item(SWORD).with_item(SWORD).stats.ad, WARRIOR.stats.ad + SWORD.bonus[&"ad"] * 2.0, 0.001, "같은 아이템도 두 개 낄 수 있음")


func test_common_units_wear_nothing() -> void:
	check(not MELEE.can_equip() and MELEE.with_item(SWORD) == MELEE, "정예가 아니면 못 낌")


func test_unequip_goes_back() -> void:
	var two: UnitData = WARRIOR.with_item(SWORD).with_item(ARMOR)
	var one: UnitData = two.without_item(SWORD)
	check(one.items == [ARMOR] and one.stats.ad == WARRIOR.stats.ad, "뺀 만큼 약해짐")
	check(one.without_item(ARMOR) == WARRIOR, "모두 빼면 원래 유닛")
	check(WARRIOR.without_item(SWORD) == WARRIOR, "없는 것은 못 뺌")


func test_items_work_in_battle() -> void:
	var damage: Array[float] = []
	for unit: UnitData in [WARRIOR, WARRIOR.with_item(SWORD)]:
		var sim: BattleSim = _duel(unit)
		var enemy: BattleUnit = sim.units[1]
		sim._attack(sim.units[0], enemy)
		damage.append(RAIDER.stats.max_hp - enemy.hp)
	check(damage[1] > damage[0], "칼을 끼면 더 세게 때림")
	check(_duel(WARRIOR.with_item(ARMOR)).units[0].hp == WARRIOR.stats.max_hp + ARMOR.bonus[&"max_hp"], "갑옷을 끼면 체력이 늘어난 채로 시작")


func test_items_of_the_dead_come_back() -> void:
	var sim: BattleSim = _duel(WARRIOR.with_item(SWORD).with_item(ARMOR))
	sim.step()
	check(sim.dropped_items.is_empty(), "살아 있으면 돌려주지 않음")
	sim.units[0].hp = 0.0
	sim.step()
	check(sim.dropped_items == [SWORD, ARMOR], "쓰러지면 끼고 있던 것이 모두 돌아옴")
	sim.step()
	check(sim.dropped_items.size() == 2, "한 번만 돌려줌")
	sim.setup([], WaveData.new(), 1)
	check(sim.dropped_items.is_empty(), "새 전투에서는 비어 있음")
