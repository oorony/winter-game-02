extends TestCase
## 적 3종 (planning.md 7번): 재질이 달라서 적마다 통하는 방법이 다른지

const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
const SLIME: UnitData = preload("res://data/enemies/slime.tres")
const RULES: StatusRules = preload("res://data/status.tres")
const WAVES: Array[WaveData] = [
	preload("res://data/waves/wave_1.tres"), preload("res://data/waves/wave_2.tres"), preload("res://data/waves/wave_3.tres"),
]


## 피해량은 모두 같고, 유형과 상태만 다른 기술
func _skill(phys_type: Combat.PhysType, property: StringName = &"heat", amount: float = 0.0) -> SkillData:
	var skill: SkillData = SkillData.new()
	skill.phys_type = phys_type
	skill.set(property, amount)
	return skill


## 기술을 1초마다 번갈아 써서 몇 대 만에 쓰러지는지 센다.
func _hits_to_kill(enemy: UnitData, skills: Array[SkillData]) -> int:
	var attacker: UnitData = UnitData.new()
	attacker.stats = StatBlock.new()
	attacker.stats.ad = 40.0
	var unit: BattleUnit = BattleUnit.new(1, enemy, true, Vector2.ZERO)
	var hits: int = 0
	while unit.hp > 0.0 and hits < 1000:
		var skill: SkillData = skills[hits % skills.size()]
		unit.hp -= DamageCalc.physical(attacker, enemy, skill, unit.status[Combat.Status.CRACK])
		StatusEffects.hit(unit, skill, 1.0, RULES)
		unit.hp -= StatusEffects.pass_time(unit, 1.0, RULES)
		hits += 1
	return hits


func test_every_enemy_has_enough_armor() -> void:
	for file: String in ResourceLoader.list_directory("res://data/enemies"):
		var enemy: UnitData = load("res://data/enemies/" + file)
		check(enemy.stats.armor >= 30.0, "%s: 방어관통력이 버려지지 않게 방어력이 30 이상 (%.0f)" % [enemy.display_name, enemy.stats.armor])


func test_skeleton_dies_faster_to_blunt_than_pierce() -> void:
	var blunt: int = _hits_to_kill(SKELETON, [_skill(Combat.PhysType.BLUNT)])
	var pierce: int = _hits_to_kill(SKELETON, [_skill(Combat.PhysType.PIERCE)])
	check(blunt < pierce, "해골은 관통보다 타격에 빨리 죽음 (타격 %d대, 관통 %d대)" % [blunt, pierce])


func test_golem_dies_faster_when_heated_then_cooled() -> void:
	var fire: SkillData = _skill(Combat.PhysType.NONE, &"heat", 80.0)
	var ice: SkillData = _skill(Combat.PhysType.NONE, &"heat", -80.0)
	var both: int = _hits_to_kill(GOLEM, [fire, ice])
	check(both < _hits_to_kill(GOLEM, [fire]), "골렘은 달구기만 할 때보다 달군 뒤 얼리면 빨리 죽음")
	check(both < _hits_to_kill(GOLEM, [ice]), "얼리기만 할 때보다도 빨리 죽음")


func test_slime_resists_blunt_and_starts_wet() -> void:
	var blunt: int = _hits_to_kill(SLIME, [_skill(Combat.PhysType.BLUNT)])
	check(blunt > _hits_to_kill(SLIME, [_skill(Combat.PhysType.PIERCE)]), "슬라임은 타격에 강함")
	var unit: BattleUnit = BattleUnit.new(1, SLIME, true, Vector2.ZERO)
	check(unit.status[Combat.Status.WET] >= RULES.spread_wet, "처음부터 번개가 옆으로 퍼질 만큼 젖어 있음")


func test_skeleton_and_golem_never_bleed() -> void:
	for enemy: UnitData in [SKELETON, GOLEM]:
		var unit: BattleUnit = BattleUnit.new(1, enemy, true, Vector2.ZERO)
		for i: int in 10:
			StatusEffects.hit(unit, _skill(Combat.PhysType.SLASH, &"bleed", 100.0), 1.0, RULES)
		check(not unit.has_effect(StatusEffects.BLEED), "%s은 피가 나지 않음" % enemy.display_name)


func test_waves_use_all_three_enemies() -> void:
	var seen: Array[UnitData] = []
	for wave: WaveData in WAVES:
		for entry: WaveEntry in wave.entries:
			if entry.enemy not in seen:
				seen.append(entry.enemy)
		var sim: BattleSim = BattleSim.new()
		sim.setup([], wave, 1)
		while sim.result == Combat.Result.RUNNING:
			sim.step()
		check(sim.result == Combat.Result.LOSE and sim.keep_hp <= 0.0, "막는 유닛이 없으면 왕의 건물이 함락됨")
	check(seen.size() == 3 and SKELETON in seen and GOLEM in seen and SLIME in seen, "웨이브 3개에 세 적이 모두 나옴")


## 성벽 안의 (800, 1300)에 적 한 명을, ally_spot에 움직이지 않는 아군 한 명을 둔다. 적에서 왕의 건물 가장자리까지는 300쯤이다.
func _inside_fight(enemy: UnitData, ally_spot: Vector2) -> BattleSim:
	var ally: UnitData = UnitData.new()
	ally.stats = StatBlock.new()
	ally.stats.max_hp = 100.0
	ally.stats.move_speed = 0.0
	var zone: Zone = Zone.new()
	zone.kind = Combat.ZoneKind.KEEP
	zone.rect = Rect2(700.0, 1400.0, 200.0, 80.0)
	zone.add(ally)
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = enemy
	var wave: WaveData = WaveData.new()
	wave.entries = [entry]
	var sim: BattleSim = BattleSim.new()
	sim.setup([zone], wave, 1)
	sim.step()
	sim.units[0].position = ally_spot
	sim.units[1].position = Vector2(800.0, 1300.0)
	return sim


## 왕의 건물과 유닛 중 무엇을 먼저 치는지
func _hits_keep_first(sim: BattleSim) -> bool:
	var ally: BattleUnit = sim.units[0]
	while ally.hp == ally.start_hp and not sim.was_keep_hit and sim.result == Combat.Result.RUNNING:
		sim.step()
	return sim.was_keep_hit


func test_enemy_inside_picks_the_nearer_target() -> void:
	for enemy: UnitData in [SKELETON, SLIME, GOLEM]:
		var far: BattleSim = _inside_fight(enemy, Vector2(300.0, 1100.0))
		check(_hits_keep_first(far), "%s: 유닛이 더 멀면 왕의 건물부터 공격" % enemy.display_name)
		while far.result == Combat.Result.RUNNING:
			far.step()
		check(far.keep_hp == 0.0 and far.units[0].hp == far.units[0].start_hp, "%s: 멀리 있는 유닛은 두고 왕의 건물을 함락함" % enemy.display_name)
		var near: BattleSim = _inside_fight(enemy, Vector2(650.0, 1250.0))
		check(_hits_keep_first(near) == (enemy == GOLEM), "%s: 유닛이 더 가까우면 %s부터 공격" % [enemy.display_name, "그래도 왕의 건물" if enemy == GOLEM else "유닛"])


func test_enemy_keeps_chasing_its_target_past_the_keep() -> void:
	var sim: BattleSim = _inside_fight(SKELETON, Vector2(800.0, 1200.0))
	sim.step()
	var ally: BattleUnit = sim.units[0]
	check(sim.units[1].target_uid == ally.uid, "가까운 유닛을 노림")
	sim.units[1].position = Vector2(800.0, 1420.0)
	sim.step()
	check(sim.units[1].target_uid == ally.uid and not sim.units[1].targets_keep, "왕의 건물이 더 가까워져도 노리던 유닛을 계속 노림")


## 공격하지 않는 아군이 적을 한 번 친 것으로 한다
func _slap(sim: BattleSim) -> void:
	sim._hit(sim.units[0], sim.units[1], _skill(Combat.PhysType.SLASH), 1.0, 1.0)


func test_enemy_turns_to_the_unit_that_hits_it() -> void:
	for enemy: UnitData in [SKELETON, SLIME, GOLEM]:
		var sim: BattleSim = _inside_fight(enemy, Vector2(300.0, 1100.0))
		var ally: BattleUnit = sim.units[0]
		check(_hits_keep_first(sim), "%s: 맞기 전에는 왕의 건물을 공격" % enemy.display_name)
		_slap(sim)
		var keep_hp: float = sim.keep_hp
		for i: int in roundi(60.0 / BattleSim.TICK):
			if ally.hp <= 0.0 or sim.result != Combat.Result.RUNNING:
				break
			sim.step()
		if enemy == GOLEM:
			check(ally.hp == ally.start_hp and sim.keep_hp < keep_hp, "골렘은 맞아도 왕의 건물만 공격")
			continue
		check(ally.hp <= 0.0 and sim.keep_hp == keep_hp, "%s: 맞으면 때린 유닛을 쓰러뜨릴 때까지 쫓음" % enemy.display_name)
		while sim.result == Combat.Result.RUNNING and sim.keep_hp == keep_hp:
			sim.step()
		check(sim.keep_hp < keep_hp, "%s: 쓰러뜨리면 다시 왕의 건물로 감" % enemy.display_name)


func test_enemy_ignores_hits_from_the_wall_and_outside() -> void:
	for spot: Vector2 in [Vector2(300.0, Field.WALL_Y + 10.0), Vector2(300.0, 800.0)]:
		# 성벽 위의 유닛을 때릴 수 있는 적이라도 돌아서지 않는다
		var enemy: UnitData = SKELETON.duplicate()
		enemy.hits |= Combat.Place.WALL
		var sim: BattleSim = _inside_fight(enemy, spot)
		if spot.y > Field.WALL_Y:
			sim.units[0].place = Combat.Place.WALL
		check(_hits_keep_first(sim), "왕의 건물을 공격하는 중")
		var keep_hp: float = sim.keep_hp
		_slap(sim)
		for i: int in 40:
			sim.step()
		check(sim.units[1].angry_uid == 0 and sim.keep_hp < keep_hp, "성벽 위나 밖의 유닛에게 맞으면 그대로 왕의 건물을 공격 (y %d)" % spot.y)


func test_fighting_enemy_does_not_turn() -> void:
	var sim: BattleSim = _inside_fight(SKELETON, Vector2(800.0, 1200.0))
	sim.step()
	_slap(sim)
	check(sim.units[1].angry_uid == 0, "유닛을 노리고 있을 때 맞은 것으로는 상대를 바꾸지 않음")


func test_each_enemy_has_its_own_hole_sight() -> void:
	for enemy: UnitData in [SKELETON, SLIME, GOLEM]:
		# 슬라임은 흔들리며 걸어서 가려는 쪽을 알 수 없으므로, 곧장 걷게 하고 본다
		var straight: UnitData = enemy.duplicate()
		straight.behavior = null
		for gap: float in [-5.0, 5.0]:
			var sim: BattleSim = _inside_fight(straight, Vector2(100.0, 1500.0))
			sim.wall.damage(3, 100000.0)
			var foe: BattleUnit = sim.units[1]
			var hole: float = Field.wall_cell_width() * 3.0 + sim.config.gap_margin
			foe.position = Vector2(hole - enemy.hole_sight - gap, 900.0)
			var x: float = foe.position.x
			sim.step()
			check((foe.position.x > x) == (gap < 0.0), "%s: %d 안에 난 구멍으로만 몰려듦" % [enemy.display_name, enemy.hole_sight])


## 건물만 노리는 적은 성벽 밖에서도 안에서도 유닛에게 멈추지 않는다 (docs/combat.md 2번)
func test_golem_hits_weakly_without_stopping() -> void:
	for y: float in [700.0, 1300.0]:
		var sim: BattleSim = _inside_fight(GOLEM, Vector2(810.0, y))
		var golem: BattleUnit = sim.units[1]
		golem.position = Vector2(800.0, y)
		sim.step()
		var full: float = DamageCalc.physical(GOLEM, sim.units[0].data, GOLEM.skills[0])
		var damage: float = sim.units[0].data.stats.max_hp - sim.units[0].hp
		check(golem.position.y > y, "골렘은 유닛 곁에서 멈추지 않음 (y %d)" % y)
		check(damage > 0.0 and is_equal_approx(damage, full * sim.config.rush_hit_rate), "걸어가며 치는 피해는 정한 배율만큼 약함 (y %d)" % y)
