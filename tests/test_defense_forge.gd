extends TestCase
## 대장간에서 방어시설을 만드는 계산 (이슈 #243). 재료와 열리는 때는 docs/defenses.md 6번

const BALLISTA: DefenseData = preload("res://data/defenses/ballista.tres")
const CATAPULT: DefenseData = preload("res://data/defenses/catapult.tres")
const CANNON: DefenseData = preload("res://data/defenses/cannon.tres")
const OIL: DefenseData = preload("res://data/defenses/oil.tres")
const BARRICADE: DefenseData = preload("res://data/defenses/barricade.tres")
const IRON_SWORD: ItemData = preload("res://data/items/iron_sword.tres")
const SWORD: ItemData = preload("res://data/items/sword.tres")
const CREW: int = 1


## 다섯 가지를 모두 만들 수 있고 재료가 넉넉한 대장간
func _forge() -> Forge:
	var rules: ForgeRules = (load("res://data/forge.tres") as ForgeRules).duplicate()
	rules.defenses = [BARRICADE, BALLISTA, CATAPULT, OIL, CANNON]
	var village: Village = Village.new(RunFlow.VILLAGE)
	village.gold = 10
	village.wood = 10
	village.stone = 10
	var stock: Array[ItemData] = []
	var opened: Array[ItemData] = []
	return Forge.new(rules, village, stock, opened)


## 날이 모두 지난 것처럼 끝낸다. 날을 세는 것은 RunState가 한다
func _finish(job: DayJob) -> void:
	job.finished.emit()


func test_when_each_one_opens() -> void:
	var forge: Forge = _forge()
	check(not forge.can_make_defense(BARRICADE, CREW), "열기 전에는 못 만듦")
	check(forge.open_defenses(false) == [BARRICADE, BALLISTA], "바리케이드와 발리스타는 대장간만 있으면 됨")
	check(forge.open_defenses(true) == [CATAPULT], "목수나 석공이 있으면 투석기")
	forge.village.slime = 1
	check(forge.open_defenses(false) == [OIL], "점액을 얻으면 기름솥")
	forge.opened.append(IRON_SWORD)
	forge.village.slime = 0
	check(forge.open_defenses(false) == [CANNON] and forge.opened_defenses.size() == 5, "철을 연구하면 대포이고, 열린 것은 닫히지 않음")
	check(forge.open_defenses(true).is_empty(), "한 번만 알려줌")


func test_materials_and_count() -> void:
	# 금화, 나무, 돌, 철, 점액, 나오는 개수
	var expected: Dictionary[DefenseData, Array] = {
		BARRICADE: [0, 4, 0, 0, 0, 4], BALLISTA: [2, 3, 1, 0, 0, 1], CATAPULT: [2, 2, 3, 0, 0, 1], OIL: [1, 0, 2, 0, 2, 4], CANNON: [4, 2, 0, 2, 0, 1],
	}
	for data: DefenseData in expected:
		var forge: Forge = _forge()
		var village: Village = forge.village
		village.iron = 2
		village.slime = 2
		forge.opened_defenses.append(data)
		var job: DayJob = forge.start_defense(data, CREW)
		check([10 - village.gold, 10 - village.wood, 10 - village.stone, 2 - village.iron, 2 - village.slime] == expected[data].slice(0, 5), "%s: 재료를 씀" % data.display_name)
		check(job.days_left == 3 and forge.defenses.is_empty() and forge.making_defense == data, "%s: 3일이 걸리고 아직 만드는 중" % data.display_name)
		_finish(job)
		check(forge.defenses.size() == expected[data][5] and forge.defenses.all(func(defense: Defense) -> bool: return defense.data == data), "%s: %d개가 나옴" % [data.display_name, expected[data][5]])


func test_not_enough_material() -> void:
	var forge: Forge = _forge()
	forge.open_defenses(false)
	forge.village.wood = 3
	check(forge.start_defense(BARRICADE, CREW) == null and forge.village.wood == 3, "나무가 모자라면 못 만들고 그대로")
	forge.village.gold = 1
	check(forge.start_defense(BALLISTA, CREW) == null and forge.village.wood == 3, "금화가 모자라도 못 만듦")
	forge.village.wood = 4
	check(forge.start_defense(BARRICADE, 0) == null, "사람이 없으면 못 만듦")


func test_gear_and_defenses_take_turns() -> void:
	var forge: Forge = _forge()
	forge.open_defenses(false)
	var job: DayJob = forge.start_defense(BARRICADE, CREW)
	check(forge.start(SWORD, CREW) == null and forge.start_defense(BALLISTA, CREW) == null and forge.busy_workers() == CREW, "시설을 만드는 동안 장비도 못 만듦")
	_finish(job)
	check(forge.busy_workers() == 0 and forge.start(SWORD, CREW) != null, "끝나면 장비를 만듦")
	check(forge.start_defense(BALLISTA, CREW) == null, "장비를 만드는 동안 시설을 못 만듦")


func test_used_ones_are_cleared() -> void:
	var forge: Forge = _forge()
	for i: int in 3:
		forge.defenses.append(Defense.new(BARRICADE))
	forge.defenses.append(Defense.new(BALLISTA))
	var hit: Defense = forge.defenses[0]
	var broken: Defense = forge.defenses[3]
	hit.is_used = true
	broken.hp = 0.0
	check(forge._clear_broken_defenses() == [hit, broken] and forge.defenses.size() == 2, "맞은 바리케이드와 부서진 발리스타만 사라짐")
