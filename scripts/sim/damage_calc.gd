class_name DamageCalc
extends RefCounted
## 피해 계산 (planning.md 6번). 상태를 바꾸지 않고 숫자만 돌려준다.

## 내구력으로 줄일 수 있는 최대 비율
const MAX_TOUGHNESS: float = 0.6


## crack: 맞는 쪽에 쌓인 균열 (0~100). 그만큼 방어력이 깎인다. extra_toughness: 전투 중에 잠깐 더해진 내구력
static func physical(attacker: UnitData, defender: UnitData, skill: SkillData, crack: float = 0.0, extra_toughness: float = 0.0) -> float:
	# 방어관통력이 얼마나 잘 듣는지는 때린 유닛의 전투 유형이 정한다
	var pen: float = attacker.stats.armor_pen * (1.0 if attacker.combat_type == null else attacker.combat_type.pen_rate)
	var defense: float = defender.stats.armor + _type_guard(defender.stats, skill.phys_type) - pen - crack
	return _reduce(attacker.stats.ad * skill.coefficient, maxf(defense, 0.0) * (1.0 - skill.armor_ignore), defender.toughness() + extra_toughness)


static func magic(attacker: UnitData, defender: UnitData, skill: SkillData, extra_toughness: float = 0.0) -> float:
	var defense: float = defender.stats.magic_resist - attacker.stats.magic_pen
	return _reduce(attacker.stats.ap * skill.coefficient, defense, defender.toughness() + extra_toughness)


## 유형방어도. 음수면 그 유형에 약하다.
static func _type_guard(defender: StatBlock, phys_type: Combat.PhysType) -> float:
	match phys_type:
		Combat.PhysType.SLASH:
			return defender.slash_guard
		Combat.PhysType.PIERCE:
			return defender.pierce_guard
		Combat.PhysType.BLUNT:
			return defender.blunt_guard
	return 0.0


## 물리와 마법이 함께 쓰는 마지막 단계: 방어로 줄이고, 내구력으로 한 번 더 줄인다.
static func _reduce(power: float, defense: float, toughness: float) -> float:
	return power * 100.0 / (100.0 + maxf(defense, 0.0)) * (1.0 - minf(toughness, MAX_TOUGHNESS))
