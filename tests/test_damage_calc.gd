extends TestCase
## 피해 계산. 예시 숫자는 planning.md 6번에서 가져왔다.


## AD 50, 방어관통력 10, AP 80, 마법관통력 30
## 물리와 마법 값을 서로 다르게 두어, 계산이 둘을 바꿔 쓰면 테스트가 실패하게 한다.
func _attacker() -> StatBlock:
	var stats: StatBlock = StatBlock.new()
	stats.ad = 50.0
	stats.armor_pen = 10.0
	stats.ap = 80.0
	stats.magic_pen = 30.0
	return stats


## 방어력 20, 관통방어도 80, 타격방어도 -20
func _skeleton() -> StatBlock:
	var stats: StatBlock = StatBlock.new()
	stats.armor = 20.0
	stats.pierce_guard = 80.0
	stats.blunt_guard = -20.0
	return stats


func _skill(phys_type: Combat.PhysType, coefficient: float = 1.0) -> SkillData:
	var skill: SkillData = SkillData.new()
	skill.phys_type = phys_type
	skill.coefficient = coefficient
	return skill


func _magic_skill(coefficient: float = 1.0) -> SkillData:
	var skill: SkillData = _skill(Combat.PhysType.NONE, coefficient)
	skill.damage_kind = Combat.DamageKind.MAGIC
	return skill


func _unit(stats: StatBlock, type: CombatType = null) -> UnitData:
	var unit: UnitData = UnitData.new()
	unit.stats = stats
	unit.combat_type = type
	return unit


func _physical(attacker: StatBlock, target: StatBlock, skill: SkillData, crack: float = 0.0, type: CombatType = null) -> float:
	return DamageCalc.physical(_unit(attacker, type), _unit(target), skill, crack)


func _magic(attacker: StatBlock, target: StatBlock, skill: SkillData) -> float:
	return DamageCalc.magic(_unit(attacker), _unit(target), skill)


func test_skeleton_resists_pierce_and_is_weak_to_blunt() -> void:
	var pierce: float = _physical(_attacker(), _skeleton(), _skill(Combat.PhysType.PIERCE), 0.0, _type("pierce"))
	var blunt: float = _physical(_attacker(), _skeleton(), _skill(Combat.PhysType.BLUNT))
	check_near(pierce, 27.8, 0.05, "해골에게 관통 피해")
	check_near(blunt, 50.0, 0.05, "해골에게 타격 피해")


func test_slash_uses_slash_guard() -> void:
	var target: StatBlock = _skeleton()
	target.slash_guard = 90.0
	# 유효방어력 20 + 90 - 10 = 100 → 절반
	check_near(_physical(_attacker(), target, _skill(Combat.PhysType.SLASH)), 25.0, 0.01, "참격 피해")


## 같은 능력치, 같은 관통 기술이라도 전투 유형에 따라 방어관통력이 다르게 듣는다
func test_combat_type_decides_armor_pen() -> void:
	var target: StatBlock = StatBlock.new()
	target.armor = 120.0
	var skill: SkillData = _skill(Combat.PhysType.PIERCE)
	# 관통: 120 - 10 × 2 = 100 / 활: 120 - 10 × 1.5 = 105 / 나머지: 120 - 10 = 110
	var pierce: float = _physical(_attacker(), target, skill, 0.0, _type("pierce"))
	check_near(pierce, 25.0, 0.01, "관통은 2배")
	for id: String in ["short_bow", "long_bow"]:
		var bow: float = _physical(_attacker(), target, skill, 0.0, _type(id))
		check_near(bow, 5000.0 / 205.0, 0.01, "%s: 1.5배" % id)
		check(pierce > bow, "%s: 방어력이 높은 적에게는 관통이 더 아픔" % id)
	for id: String in ["slash", "blunt", "shield"]:
		check_near(_physical(_attacker(), target, skill, 0.0, _type(id)), 5000.0 / 210.0, 0.01, "%s: 그대로" % id)
	check_near(_physical(_attacker(), target, skill), 5000.0 / 210.0, 0.01, "전투 유형이 없으면 그대로")


func test_shield_always_has_toughness() -> void:
	var stats: StatBlock = StatBlock.new()
	var shield: UnitData = _unit(stats, _type("shield"))
	check_near(DamageCalc.physical(_unit(_attacker()), shield, _skill(Combat.PhysType.SLASH)), 45.0, 0.01, "물리 피해 10% 감소")
	check_near(DamageCalc.magic(_unit(_attacker()), shield, _magic_skill()), 72.0, 0.01, "마법 피해 10% 감소")
	stats.toughness = 0.2
	check_near(DamageCalc.physical(_unit(_attacker()), shield, _skill(Combat.PhysType.SLASH)), 35.0, 0.01, "능력치의 내구력에 더해짐")
	stats.toughness = 0.6
	check_near(DamageCalc.physical(_unit(_attacker()), shield, _skill(Combat.PhysType.SLASH)), 20.0, 0.01, "더해도 60%까지만")


func _type(id: String) -> CombatType:
	return load("res://data/combat_types/%s.tres" % id)


func test_armor_pen_over_armor_does_not_add_damage() -> void:
	var attacker: StatBlock = _attacker()
	attacker.armor_pen = 500.0
	check_near(_physical(attacker, _skeleton(), _skill(Combat.PhysType.SLASH)), 50.0, 0.01, "방어력이 0일 때와 같음")


func test_crack_lowers_armor_but_not_below_zero() -> void:
	var target: StatBlock = StatBlock.new()
	target.armor = 60.0
	var slash: SkillData = _skill(Combat.PhysType.SLASH)
	# 60 - 10 - 25 = 25 → 50 × 100 / 125
	check_near(_physical(_attacker(), target, slash, 25.0), 40.0, 0.01, "균열 25")
	check_near(_physical(_attacker(), target, slash, 100.0), 50.0, 0.01, "균열이 방어력보다 커도 0까지만")


func test_magic_uses_magic_resist_and_magic_pen() -> void:
	var target: StatBlock = StatBlock.new()
	target.armor = 999.0
	target.magic_resist = 130.0
	# 유효마저 130 - 30 = 100 → 80의 절반
	check_near(_magic(_attacker(), target, _magic_skill()), 40.0, 0.01, "마법저항력만 적용됨")
	target.magic_resist = 5.0
	check_near(_magic(_attacker(), target, _magic_skill()), 80.0, 0.01, "마법관통력이 더 커도 0까지만")


func test_toughness_is_capped_at_sixty_percent() -> void:
	var target: StatBlock = StatBlock.new()
	var slash: SkillData = _skill(Combat.PhysType.SLASH)
	target.toughness = 0.2
	check_near(_physical(_attacker(), target, slash), 40.0, 0.01, "내구력 20%")
	target.toughness = 0.9
	check_near(_physical(_attacker(), target, slash), 20.0, 0.01, "물리: 90%여도 60%만 줄임")
	check_near(_magic(_attacker(), target, _magic_skill()), 32.0, 0.01, "마법: 90%여도 60%만 줄임")


func test_coefficient_multiplies_damage() -> void:
	var target: StatBlock = StatBlock.new()
	check_near(_physical(_attacker(), target, _skill(Combat.PhysType.SLASH, 2.0)), 100.0, 0.01, "물리 계수 2배")
	check_near(_magic(_attacker(), target, _magic_skill(0.5)), 40.0, 0.01, "마법 계수 절반")
