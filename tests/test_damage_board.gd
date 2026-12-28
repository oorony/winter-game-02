extends TestCase
## 피해 막대: 준 피해와 막은 피해를 바르게 세고, 많은 순서로 보여주는지

const SLASHER: UnitData = preload("res://data/units/slasher.tres")
const BOWMAN: UnitData = preload("res://data/units/short_bowman.tres")
const PETER: UnitData = preload("res://data/units/peter.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")


func _unit(uid: int, data: UnitData, dealt: float = 0.0, blocked: float = 0.0) -> BattleUnit:
	var unit: BattleUnit = BattleUnit.new(uid, data, false, Vector2.ZERO)
	unit.damage_dealt = dealt
	unit.damage_blocked = blocked
	return unit


func _battle() -> BattleSim:
	var zone: Zone = Zone.new()
	zone.kind = Combat.ZoneKind.GATE
	zone.rect = Rect2(560.0, 800.0, 480.0, 80.0)
	for i: int in 6:
		zone.add(SLASHER)
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = SKELETON
	entry.count = 10
	var wave: WaveData = WaveData.new()
	wave.entries = [entry]
	var sim: BattleSim = BattleSim.new()
	sim.setup([zone], wave, 1)
	return sim


func test_damage_is_counted_without_overkill() -> void:
	var sim: BattleSim = _battle()
	var seen: Dictionary[int, BattleUnit] = {}
	while sim.result == Combat.Result.RUNNING:
		for unit: BattleUnit in sim.units:
			seen[unit.uid] = unit
		sim.step()
		for unit: BattleUnit in sim.units:
			seen[unit.uid] = unit
	var dealt: Dictionary[bool, float] = {true: 0.0, false: 0.0}
	var lost: Dictionary[bool, float] = {true: 0.0, false: 0.0}
	for unit: BattleUnit in seen.values():
		dealt[unit.is_enemy] += unit.damage_dealt
		lost[unit.is_enemy] += unit.start_hp - maxf(unit.hp, 0.0)
	for is_enemy: bool in [true, false]:
		check(dealt[is_enemy] > 0.0 and absf(dealt[is_enemy] - lost[not is_enemy]) < 0.1, "준 피해의 합은 상대가 잃은 체력의 합과 같음")


func test_blocked_is_the_power_before_armor() -> void:
	var sim: BattleSim = _battle()
	sim.step()
	var ally: BattleUnit = sim.units[0]
	var enemy: BattleUnit = sim.units.back()
	var skill: SkillData = enemy.data.skills[0]
	sim._hit(enemy, ally, skill, 1.0, 1.0)
	check(is_equal_approx(ally.damage_blocked, enemy.data.stats.ad * skill.coefficient), "막은 피해는 줄어들기 전의 세기")
	check(enemy.damage_dealt > 0.0 and enemy.damage_dealt <= ally.damage_blocked, "준 피해는 줄어든 뒤의 값")


func test_burn_counts_for_last_hitter() -> void:
	var sim: BattleSim = _battle()
	sim.step()
	var hitter: BattleUnit = sim.units[0]
	var target: BattleUnit = sim.units.back()
	sim._last_hitter[target.uid] = hitter
	var before: float = target.hp
	sim._wear_down(target, 5.0)
	check(is_equal_approx(hitter.damage_dealt, 5.0) and is_equal_approx(target.hp, before - 5.0), "화상과 출혈은 마지막으로 친 유닛이 준 피해")


func test_rows_group_soldiers_and_keep_elites() -> void:
	var units: Array[BattleUnit] = [_unit(1, SLASHER, 10.0, 90.0), _unit(2, SLASHER, 20.0, 5.0), _unit(3, BOWMAN, 50.0), _unit(4, PETER, 40.0, 60.0), _unit(5, PETER, 1.0)]
	units[1].hp = 0.0
	var rows: Array[Dictionary] = DamageBoard.rows_of(units)
	check(rows.size() == 4, "병사는 병종마다 하나, 정예는 한 명씩")
	check(rows[0]["count"] == 2 and rows[0]["alive"] == 1 and rows[0]["dealt"] == 30.0 and rows[0]["blocked"] == 95.0, "쓰러진 병사도 함께 셈")


func test_click_switches_to_blocked() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var view: BattleView = (load("res://scenes/battlefield/battle_view.tscn") as PackedScene).instantiate()
	tree.root.add_child(view)
	var board: DamageBoard = view.damage_board
	board.show_units([_unit(1, SLASHER, 10.0, 90.0), _unit(2, BOWMAN, 50.0)])
	check(board.rows[0]["unit"] == BOWMAN, "처음에는 준 피해가 많은 순서")
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	board._gui_input(click)
	check(board.shows_blocked and board.rows[0]["unit"] == SLASHER, "누르면 막은 피해가 많은 순서로 바뀜")
	view.queue_free()
	await tree.process_frame
