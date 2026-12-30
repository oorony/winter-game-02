class_name EnemyTraits
extends RefCounted
## 적의 데이터에서 정찰로 알아낼 수 있는 특징을 뽑는다. 숫자를 고치면 특징도 저절로 따라 바뀐다.

enum Kind {
	WEAK_SLASH, WEAK_PIERCE, WEAK_BLUNT,
	TOUGH_SLASH, TOUGH_PIERCE, TOUGH_BLUNT,
	ARMORED, WET, BRITTLE, BLOODLESS, HITS_AND_RUNS, PERCHES, SMASHES_CROWD, RUSHES_KEEP,
}


## armored_from: 방어력이 이 값 이상이면 갑옷이 단단하다고 본다
static func of(enemy: UnitData, armored_from: float) -> Array[Kind]:
	var stats: StatBlock = enemy.stats
	var body: BodyMaterial = enemy.body
	var has: Dictionary[Kind, bool] = {
		Kind.WEAK_SLASH: stats.slash_guard < 0.0,
		Kind.WEAK_PIERCE: stats.pierce_guard < 0.0,
		Kind.WEAK_BLUNT: stats.blunt_guard < 0.0,
		Kind.TOUGH_SLASH: stats.slash_guard > 0.0,
		Kind.TOUGH_PIERCE: stats.pierce_guard > 0.0,
		Kind.TOUGH_BLUNT: stats.blunt_guard > 0.0,
		Kind.ARMORED: stats.armor >= armored_from,
		Kind.WET: body.start_wet > 0.0,
		Kind.BRITTLE: body.crack_rate > 1.0,
		Kind.BLOODLESS: body.bleed_rate <= 0.0,
		Kind.HITS_AND_RUNS: enemy.behavior != null and enemy.behavior.dodge_time > 0.0,
		Kind.PERCHES: _perches(enemy) or (enemy.mate != null and _perches(enemy.mate)),
		Kind.SMASHES_CROWD: enemy.skills.any(func(skill: SkillData) -> bool: return skill.form == Combat.Form.AREA),
		Kind.RUSHES_KEEP: enemy.aims_at_buildings(),
	}
	var result: Array[Kind] = []
	for kind: Kind in has:
		if has[kind]:
			result.append(kind)
	return result


static func _perches(enemy: UnitData) -> bool:
	return enemy.behavior != null and enemy.behavior.perches
