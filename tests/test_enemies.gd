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


## 성벽 안에 적 한 명을, 그보다 왕의 건물에서 먼 곳에 움직이지 않는 아군 한 명을 둔다.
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


func test_enemy_inside_picks_target_by_kind() -> void:
	var far: Vector2 = Vector2(300.0, 1100.0)
	check(far.distance_to(Vector2(800.0, 1300.0)) > BattleSim.new().config.enemy_sight, "아군이 시야 밖에 있음")
	for enemy: UnitData in [SKELETON, SLIME, GOLEM]:
		var sim: BattleSim = _inside_fight(enemy, far)
		var ally: BattleUnit = sim.units[0]
		var full_keep: float = sim.keep_hp
		while ally.hp > 0.0 and sim.keep_hp == full_keep and sim.result == Combat.Result.RUNNING:
			sim.step()
		check((ally.hp <= 0.0) == (enemy != GOLEM), "%s: %s부터 공격" % [enemy.display_name, "왕의 건물" if enemy == GOLEM else "유닛"])
		while sim.result == Combat.Result.RUNNING:
			sim.step()
		check(sim.keep_hp == 0.0, "%s: 결국 왕의 건물을 함락함" % enemy.display_name)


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
