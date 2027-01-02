extends TestCase
## 병사마다 레벨과 능력치, 체력 (이슈 #75). 규칙은 docs/training.md

const RULES: GrowthRules = preload("res://data/growth.tres")
const BORIS: UnitData = preload("res://data/units/boris.tres")
const SLASHER: UnitData = preload("res://data/units/slasher.tres")
const STORM: UnitData = preload("res://data/units/storm_mage.tres")
const RAIDER: UnitData = preload("res://data/enemies/raider.tres")
const SHIELD: ItemData = preload("res://data/items/shield.tres")
const KINDS: Array[StringName] = [&"slasher", &"piercer", &"crusher", &"short_bowman", &"long_bowman"]


func _roster(random_seed: int = 1) -> Roster:
	return Roster.new(RULES, random_seed)


func _wave(count: int) -> WaveData:
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = RAIDER
	entry.count = count
	var wave: WaveData = WaveData.new()
	wave.entries = [entry]
	return wave


## 병사들이 성문 앞에 선 전투
func _battle(soldiers: Array[Soldier], count: int = 1) -> BattleSim:
	var zone: Zone = Zone.new()
	zone.kind = Combat.ZoneKind.GATE
	zone.rect = Rect2(560.0, 800.0, 480.0, 80.0)
	for soldier: Soldier in soldiers:
		zone.add(soldier.unit)
	var sim: BattleSim = BattleSim.new()
	sim.setup([zone], _wave(count), 1)
	return sim


## 시작 체력과 가장 낮았던 체력이 최대 체력의 이 비율인 유닛
func _hurt(start: float, lowest: float) -> BattleUnit:
	var fighter: BattleUnit = BattleUnit.new(1, SLASHER, false, Vector2.ZERO)
	fighter.start_with(SLASHER.stats.max_hp * start)
	fighter.lowest_hp = SLASHER.stats.max_hp * lowest
	return fighter


func test_five_kinds() -> void:
	var skills: Array[StringName] = []
	for id: StringName in KINDS:
		var kind: UnitData = load("res://data/units/%s.tres" % id)
		check(kind.id == id and not kind.is_elite and kind.slot_cost == 1 and kind.skills[0].id not in skills, "%s: 자기 기술을 쓰는 일반 병사" % kind.display_name)
		skills.append(kind.skills[0].id)
		check((kind.longest_reach() > 100.0) == (id in [&"short_bowman", &"long_bowman"]), "%s: 근접과 원거리" % kind.display_name)


func test_each_soldier_grows_alone() -> void:
	var roster: Roster = _roster()
	var first: Soldier = roster.recruit(SLASHER)
	var second: Soldier = roster.recruit(SLASHER)
	var unit: UnitData = first.unit
	check(first.unit != second.unit and first.level == 1 and first.unit.stats.ad == SLASHER.stats.ad, "처음에는 병종의 능력치 그대로")
	check(roster.gain(first.unit, RULES.exp_for(1) - 1.0) == 0 and roster.gain(first.unit, 1.0) == 1, "경험치가 차면 레벨이 오름")
	check(first.unit.stats.max_hp > SLASHER.stats.max_hp and first.unit.stats.ad > SLASHER.stats.ad, "레벨이 오를 때 체력과 AD가 오름")
	check(first.hp == first.unit.stats.max_hp, "오른 만큼 지금 체력도 오름")
	check(second.unit.stats.ad == SLASHER.stats.ad and SLASHER.stats.ad == 14.0 and SLASHER.skills[0].attack_range == 25.0, "다른 병사와 병종의 데이터는 그대로")
	check(first.unit == unit and roster.soldier_of(unit) == first, "자라도 배치한 유닛은 그대로")


func test_higher_levels_are_harder() -> void:
	check([1, 2, 3, 4, 5].map(RULES.exp_for) == [100.0, 150.0, 200.0, 250.0, 300.0], "100에서 시작해 레벨마다 50씩 더 필요함")
	var soldier: Soldier = _roster().recruit(SLASHER)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	check(soldier.gain(RULES.exp_for(1) + RULES.exp_for(2) + 5.0, rng) == 2 and soldier.level == 3, "한 번에 많이 얻으면 여러 레벨이 오름")
	check_near(soldier.experience, 5.0, 0.01, "남은 경험치는 이어짐")


func test_same_seed_grows_the_same() -> void:
	var stats: Array[Array] = []
	for random_seed: int in [7, 7, 8]:
		var roster: Roster = _roster(random_seed)
		var soldier: Soldier = roster.recruit(SLASHER)
		roster.gain(soldier.unit, 2000.0)
		stats.append([soldier.potential, soldier.unit.stats.max_hp, soldier.unit.stats.ad, soldier.unit.skills[0].bleed, soldier.unit.skills[0].cooldown])
	check(stats[0] == stats[1], "같은 seed면 똑같이 자람")
	check(stats[0] != stats[2], "seed가 다르면 다르게 자람")


func test_mages_grow_ap() -> void:
	var roster: Roster = _roster()
	var mage: Soldier = roster.add(STORM, 0)
	roster.gain(mage.unit, RULES.exp_for(1))
	check(mage.unit.stats.ap > STORM.stats.ap and mage.unit.stats.ad == STORM.stats.ad and mage.unit.is_elite, "마법사는 AP가 오름")


func test_potential() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1
	var counts: Array[int] = [0, 0, 0]
	for i: int in 10000:
		counts[RULES.roll_potential(rng)] += 1
	check_near((counts[1] + counts[2]) / 10000.0, 0.05, 0.01, "5% 정도만 1 이상")
	check_near(counts[2] / 10000.0, 0.01, 0.005, "2 이상은 1% 정도")
	var sums: Array[float] = [0.0, 0.0, 0.0]
	var big: int = 0
	for i: int in 4000:
		for potential: int in 3:
			var points: float = RULES.roll_points(potential, 1, rng)
			sums[potential] += points
			big += 1 if potential == 0 and points >= 4 else 0
	check(sums[0] < sums[1] and sums[1] < sums[2], "잠재력이 높을수록 많이 오름")
	check_near(big / 4000.0, 0.25, 0.03, "잠재력 0은 4번에 1번만 많이 오름")
	check(RULES.roll_points(9, 1, rng) > 0.0, "표보다 높은 잠재력은 마지막 줄을 씀")


## 여럿을 길러 본 평균이 docs/training.md 8번의 표와 같다
func test_grows_by_a_share_of_its_own_stats() -> void:
	var alice: UnitData = load("res://data/units/alice.tres")
	var martin: UnitData = load("res://data/units/martin.tres")
	var table: Dictionary[UnitData, Array] = {SLASHER: [0.055, 0.18, 0.33], martin: [0.085, 0.32, 0.64], alice: [0.13, 0.585, 1.3]}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1
	for kind: UnitData in table:
		var potential: int = table.keys().find(kind)
		var hp: Array[float] = [0.0, 0.0, 0.0]
		var power: Array[float] = [0.0, 0.0, 0.0]
		for i: int in 1000:
			var soldier: Soldier = Soldier.new(kind, potential, RULES)
			for step: int in 3:
				while soldier.level < [2, 4, 6][step]:
					soldier.gain(RULES.exp_for(soldier.level), rng)
				hp[step] += (soldier.unit.stats.max_hp / kind.stats.max_hp - 1.0) / 1000.0
				power[step] += (soldier.unit.stats.ad / kind.stats.ad - 1.0) / 1000.0
		for step: int in 3:
			var wanted: float = table[kind][step]
			check_near(hp[step], wanted, wanted * 0.06, "%s: %d레벨의 체력" % [kind.display_name, [2, 4, 6][step]])
			check_near(power[step], wanted, wanted * 0.06, "%s: %d레벨의 공격력" % [kind.display_name, [2, 4, 6][step]])


func test_items_do_not_change_the_growth() -> void:
	var armor: ItemData = load("res://data/items/armor.tres")
	var grown: Array[float] = []
	for is_equipped: bool in [false, true]:
		var soldier: Soldier = Soldier.new(BORIS, 1, RULES)
		if is_equipped:
			soldier.equip(armor)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 1
		soldier.gain(2000.0, rng)
		grown.append(soldier.growth()[&"max_hp"])
	check(grown[0] == grown[1], "아이템을 껴도 원래 체력을 기준으로 자람")


func test_trained_mage_still_grows() -> void:
	var mage: Soldier = Soldier.new(STORM, 0, RULES)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1
	mage.gain(RULES.exp_for(1), rng, true)
	check(mage.growth()[&"ad"] >= STORM.stats.ap * 0.02, "원래 AD가 0인 마법사도 몸을 쓰는 훈련으로 AD가 오름")


func test_items_and_growth_add_up() -> void:
	var roster: Roster = _roster()
	var soldier: Soldier = roster.add(BORIS, 0)
	var bare: float = soldier.unit.stats.armor
	check(soldier.equip(SHIELD) and soldier.unit.stats.armor == bare + SHIELD.bonus[&"armor"], "끼면 능력치가 더해짐")
	roster.gain(soldier.unit, RULES.exp_for(1))
	check(soldier.unit.items == [SHIELD] and soldier.unit.stats.armor == bare + SHIELD.bonus[&"armor"] and soldier.unit.stats.ad > BORIS.stats.ad, "레벨이 올라도 아이템은 그대로")
	check(soldier.equip(SHIELD) and not soldier.equip(SHIELD), "두 개까지만")
	check(soldier.unequip(SHIELD) and soldier.unequip(SHIELD) and not soldier.unequip(SHIELD) and soldier.unit.stats.armor == bare, "빼면 돌아옴")


func test_changing_items_does_not_heal() -> void:
	var armor: ItemData = load("res://data/items/armor.tres")
	var soldier: Soldier = _roster().add(BORIS, 0)
	soldier.equip(armor)
	soldier.hp = 30.0
	for i: int in 3:
		soldier.unequip(armor)
		check(soldier.hp > 0.0 and soldier.hp < 30.0, "빼면 최대 체력과 함께 줄어들지만 죽지는 않음")
		soldier.equip(armor)
	check_near(soldier.hp, 30.0, 0.01, "다친 정예가 갑옷을 뺐다 껴도 회복되지 않음")


func test_wounds_last_and_heal() -> void:
	var roster: Roster = _roster()
	var soldier: Soldier = roster.recruit(SLASHER)
	var full: float = soldier.unit.stats.max_hp
	soldier.hp = full * 0.05
	var sim: BattleSim = _battle([soldier])
	roster.start_battle(sim)
	check(sim.units[0].hp == soldier.hp and sim.units[0].start_hp == soldier.hp, "다친 채로 웨이브에 나감")
	roster.end_day(false)
	check_near(soldier.hp, full * 0.05, 0.01, "굶은 날은 회복하지 않음")
	for i: int in 7:
		roster.end_day()
	check_near(soldier.hp / full, 0.89, 0.01, "7일 뒤에는 가득 찬 것보다 조금 모자람")
	for i: int in 7:
		roster.end_day()
	check(soldier.hp == full, "최대 체력을 넘지 않음")


func test_close_call() -> void:
	var roster: Roster = _roster()
	check(roster.had_close_call(_hurt(1.0, 0.1)), "멀쩡하게 나가 죽을 뻔함")
	check(not roster.had_close_call(_hurt(1.0, 0.3)), "20% 아래로 내려가지 않음")
	check(not roster.had_close_call(_hurt(0.25, 0.15)), "다친 채로 나가 조금만 맞음")
	check(roster.exp_of(_hurt(1.0, 0.1)) > roster.exp_of(_hurt(1.0, 0.3)), "고비를 넘기면 크게 얻음")


func test_battle_gives_experience_and_keeps_wounds() -> void:
	var roster: Roster = _roster()
	var soldiers: Array[Soldier] = []
	for i: int in 4:
		soldiers.append(roster.recruit(SLASHER))
	var absent: Soldier = roster.recruit(SLASHER)
	soldiers[3].hp = 1.0
	var sim: BattleSim = _battle(soldiers, 5)
	# 적이 병사들 앞으로 오게 한다
	sim.config = sim.config.duplicate()
	sim.config.spawn_margin = 650.0
	roster.start_battle(sim)
	while sim.result == Combat.Result.RUNNING:
		sim.step()
	var left: Array[BattleUnit] = sim.units.duplicate()
	check(sim.result == Combat.Result.WIN and left.size() < 4, "누군가 쓰러지며 막아 냄")
	var kills: int = 0
	for fighter: BattleUnit in left:
		kills += fighter.kills
		check(fighter.lowest_hp <= fighter.hp and fighter.lowest_hp > 0.0, "가장 낮았던 체력이 남음")
	check(0 < kills and kills <= 5, "쓰러뜨린 적의 수")
	roster.finish_battle(sim)
	check(roster.all().size() == left.size() + 1 and absent in roster.all() and absent.experience == 0.0, "쓰러진 병사는 빠지고, 쉰 병사는 그대로")
	for fighter: BattleUnit in left:
		var soldier: Soldier = roster.soldier_of(fighter.data)
		check(soldier.level > 1 or soldier.experience >= RULES.battle_exp, "나가서 살아남으면 경험치를 얻음")
	check(left.any(func(fighter: BattleUnit) -> bool: return roster.soldier_of(fighter.data).hp < fighter.data.stats.max_hp), "다친 채로 남음")


func test_bleeding_counts_as_a_kill() -> void:
	var sim: BattleSim = _battle([_roster().recruit(SLASHER)])
	sim.step()
	var ally: BattleUnit = sim.units[0]
	var enemy: BattleUnit = sim.units[1]
	enemy.position = ally.position
	sim._attack(ally, enemy)
	enemy.hp = 0.0
	sim._update_records()
	check(ally.kills == 1 and enemy.kills == 0, "마지막으로 친 유닛이 쓰러뜨린 것으로 셈")


func test_tells_how_far_enemies_got() -> void:
	var sim: BattleSim = _battle([])
	sim.step()
	check(not sim.was_breached and not sim.was_keep_hit, "아직 성벽 밖")
	sim.units[0].position = Vector2(Field.GATE_X, Field.WALL_Y + 100.0)
	sim.step()
	check(sim.was_breached and not sim.was_keep_hit, "성벽 안으로 들어옴")
	sim.units[0].position = Field.KEEP
	sim.step()
	check(sim.was_keep_hit, "왕의 건물까지 공격당함")
	sim.setup([], _wave(1), 1)
	check(not sim.was_breached and not sim.was_keep_hit, "새 전투에서는 처음부터")
