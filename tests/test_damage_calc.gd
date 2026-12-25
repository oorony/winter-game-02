extends TestCase
## 피해 계산. 예시 숫자는 planning.md 6번에서 가져왔다.


## AD 50, 방어관통력 10, AP 50, 마법관통력 10
func _attacker() -> StatBlock:
	var stats: StatBlock = StatBlock.new()
	stats.ad = 50.0
	stats.armor_pen = 10.0
	stats.ap = 50.0
	stats.magic_pen = 10.0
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


func test_skeleton_resists_pierce_and_is_weak_to_blunt() -> void:
	var pierce: float = DamageCalc.physical(_attacker(), _skeleton(), _skill(Combat.PhysType.PIERCE))
	var blunt: float = DamageCalc.physical(_attacker(), _skeleton(), _skill(Combat.PhysType.BLUNT))
	check_near(pierce, 27.0, 0.05, "해골에게 관통 피해")
	check_near(blunt, 50.0, 0.05, "해골에게 타격 피해")


func test_slash_uses_slash_guard() -> void:
	var target: StatBlock = _skeleton()
	target.slash_guard = 90.0
	# 유효방어력 20 + 90 - 10 = 100 → 절반
	check_near(DamageCalc.physical(_attacker(), target, _skill(Combat.PhysType.SLASH)), 25.0, 0.01, "참격 피해")


func test_only_pierce_gets_extra_armor_pen() -> void:
	var target: StatBlock = StatBlock.new()
	target.armor = 115.0
	# 관통: 115 - 10 × 1.5 = 100 / 참격: 115 - 10 = 105
	check_near(DamageCalc.physical(_attacker(), target, _skill(Combat.PhysType.PIERCE)), 25.0, 0.01, "관통은 1.5배")
	check_near(DamageCalc.physical(_attacker(), target, _skill(Combat.PhysType.SLASH)), 5000.0 / 205.0, 0.01, "참격은 그대로")


func test_armor_pen_over_armor_does_not_add_damage() -> void:
	var attacker: StatBlock = _attacker()
	attacker.armor_pen = 500.0
	check_near(DamageCalc.physical(attacker, _skeleton(), _skill(Combat.PhysType.SLASH)), 50.0, 0.01, "방어력이 0일 때와 같음")


func test_crack_lowers_armor_but_not_below_zero() -> void:
	var target: StatBlock = StatBlock.new()
	target.armor = 60.0
	var slash: SkillData = _skill(Combat.PhysType.SLASH)
	# 60 - 10 - 25 = 25 → 50 × 100 / 125
	check_near(DamageCalc.physical(_attacker(), target, slash, 25.0), 40.0, 0.01, "균열 25")
	check_near(DamageCalc.physical(_attacker(), target, slash, 100.0), 50.0, 0.01, "균열이 방어력보다 커도 0까지만")


func test_magic_uses_magic_resist_and_magic_pen() -> void:
	var target: StatBlock = StatBlock.new()
	target.armor = 999.0
	target.magic_resist = 110.0
	check_near(DamageCalc.magic(_attacker(), target, _magic_skill()), 25.0, 0.01, "마법저항력만 적용됨")
	target.magic_resist = 5.0
	check_near(DamageCalc.magic(_attacker(), target, _magic_skill()), 50.0, 0.01, "마법관통력이 더 커도 0까지만")


func test_toughness_is_capped_at_sixty_percent() -> void:
	var target: StatBlock = StatBlock.new()
	var slash: SkillData = _skill(Combat.PhysType.SLASH)
	target.toughness = 0.2
	check_near(DamageCalc.physical(_attacker(), target, slash), 40.0, 0.01, "내구력 20%")
	target.toughness = 0.9
	check_near(DamageCalc.physical(_attacker(), target, slash), 20.0, 0.01, "물리: 90%여도 60%만 줄임")
	check_near(DamageCalc.magic(_attacker(), target, _magic_skill()), 20.0, 0.01, "마법: 90%여도 60%만 줄임")


func test_coefficient_multiplies_damage() -> void:
	var target: StatBlock = StatBlock.new()
	check_near(DamageCalc.physical(_attacker(), target, _skill(Combat.PhysType.SLASH, 2.0)), 100.0, 0.01, "물리 계수 2배")
	check_near(DamageCalc.magic(_attacker(), target, _magic_skill(0.5)), 25.0, 0.01, "마법 계수 절반")
