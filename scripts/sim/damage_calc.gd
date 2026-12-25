class_name DamageCalc
extends RefCounted
## 피해 계산 (planning.md 6번). 상태를 바꾸지 않고 숫자만 돌려준다.

## 관통 유형은 방어관통력이 이만큼 더 잘 듣는다
const PIERCE_PEN_RATE: float = 1.5
## 내구력으로 줄일 수 있는 최대 비율
const MAX_TOUGHNESS: float = 0.6


## crack: 맞는 쪽에 쌓인 균열 (0~100). 그만큼 방어력이 깎인다.
static func physical(attacker: StatBlock, defender: StatBlock, skill: SkillData, crack: float = 0.0) -> float:
	var pen: float = attacker.armor_pen
	if skill.phys_type == Combat.PhysType.PIERCE:
		pen *= PIERCE_PEN_RATE
	var defense: float = defender.armor + _type_guard(defender, skill.phys_type) - pen - crack
	return _reduce(attacker.ad * skill.coefficient, defense, defender.toughness)


static func magic(attacker: StatBlock, defender: StatBlock, skill: SkillData) -> float:
	var defense: float = defender.magic_resist - attacker.magic_pen
	return _reduce(attacker.ap * skill.coefficient, defense, defender.toughness)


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
