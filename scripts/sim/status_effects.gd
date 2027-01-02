class_name StatusEffects
extends RefCounted
## 상태를 쌓고 줄이고, 화상·둔화·빙결·출혈·기절·균열을 켜고 끈다 (planning.md 7번).
## 물리 평타의 출혈과 기절은 확률로 터지고, 나머지는 같은 기술을 같은 만큼 맞으면 항상 같은 상태가 된다.

const BURN: StringName = &"burn"
const SLOW: StringName = &"slow"
const FREEZE: StringName = &"freeze"
const BLEED: StringName = &"bleed"
const STUN: StringName = &"stun"
const CRACK: StringName = &"crack"
## 도발에 걸림. 걸고 때리는 것은 BattleSim이 하고, 여기서는 시간만 잰다
const TAUNT: StringName = &"taunt"
## 약점이 드러나 맞을 때 받는 피해가 늘어남. 화상과 출혈의 피해는 그대로다. 얼마나 느는지는 BattleUnit.weak_rate
const WEAK: StringName = &"weak"
## 날다가 맞아서 땅에 떨어져 있음. 떨어뜨리고 다시 날리는 것은 BattleSim이 한다
const FALL: StringName = &"fall"
## 물약에 맞아 조금씩 낫고 내구력이 오름. 던지고 낫게 하는 것은 BattleSim이 하고, 얼마나인지는 BattleUnit.cure
const CURE: StringName = &"cure"


## 기술에 맞아 상태가 쌓인다. 새로 걸린 상태의 이름을 돌려준다.
## scale: 쌓이는 양의 배율. 옆으로 퍼진 번개는 1보다 작다
## bleed_roll, stun_roll: 0부터 1까지의 무작위 값. 확률보다 작으면 터진다. 출혈과 기절은 서로 상관없어서 같이 터질 수도 있다
static func hit(unit: BattleUnit, skill: SkillData, scale: float, rules: StatusRules, bleed_roll: float = 0.0, stun_roll: float = 0.0) -> Array[StringName]:
	var body: BodyMaterial = unit.body
	# 온도는 맞기 전의 젖음으로 계산한다
	_change_heat(unit, skill.heat * body.heat_rate * scale, rules)
	_add(unit, Combat.Status.WET, skill.wet * body.wet_rate * scale)
	_add(unit, Combat.Status.CRACK, skill.crack * body.crack_rate * scale)
	if not unit.has_effect(STUN):
		# 기절한 동안에는 충격이 쌓이지 않아서 영원히 기절하지 않는다
		_add(unit, Combat.Status.SHOCK, skill.shock * body.shock_rate * scale)
	var started: Array[StringName] = _start_effects(unit, rules)
	if bleed_roll * 100.0 < skill.bleed * body.bleed_rate * scale:
		unit.effects.erase(BLEED)
		_start(unit, BLEED, rules.bleed_time, started)
	if stun_roll * 100.0 < skill.stun * body.shock_rate * scale:
		_start(unit, STUN, rules.stun_time, started)
	if skill.weak_time > 0.0:
		unit.effects.erase(WEAK)
		unit.weak_rate = skill.weak_rate
		_start(unit, WEAK, skill.weak_time, started)
	if skill.fall_time > 0.0 and unit.place == Combat.Place.AIR:
		_start(unit, FALL, skill.fall_time, started)
	return started


## 시간이 흐른다. 상태가 줄어들고, 이번에 받을 지속 피해를 돌려준다.
static func pass_time(unit: BattleUnit, seconds: float, rules: StatusRules) -> float:
	var damage: float = 0.0
	if unit.has_effect(BURN):
		damage += rules.burn_damage * seconds
	if unit.has_effect(BLEED):
		damage += rules.bleed_damage * seconds
	if not unit.has_effect(FREEZE):
		_fade(unit, Combat.Status.HEAT, unit.body.start_heat, rules.heat_decay * seconds)
		unit.freeze_reset_left = maxf(unit.freeze_reset_left - seconds, 0.0)
		if is_zero_approx(unit.freeze_reset_left):
			unit.freeze_rate = 1.0
	_fade(unit, Combat.Status.WET, unit.body.start_wet, rules.wet_decay * seconds)
	_fade(unit, Combat.Status.CRACK, 0.0, rules.crack_decay * seconds)
	_fade(unit, Combat.Status.SHOCK, 0.0, rules.shock_decay * seconds)
	_end_effects(unit, seconds, rules)
	return damage


static func _change_heat(unit: BattleUnit, amount: float, rules: StatusRules) -> void:
	var before: float = unit.status[Combat.Status.HEAT]
	var wetness: float = unit.status[Combat.Status.WET] / 100.0
	if amount > 0.0:
		amount *= 1.0 - rules.wet_fire_resist * wetness
	else:
		amount *= 1.0 + rules.wet_cold_bonus * wetness
	var after: float = clampf(before + amount, -100.0, 100.0)
	unit.status[Combat.Status.HEAT] = after
	# 온도는 저절로 식으므로, 지금 뜨겁다면 방금 달궈진 것이다
	var cooled_while_hot: bool = before >= rules.thermal_shock_heat and after < before
	var heated_while_cold: bool = before <= -rules.thermal_shock_heat and after > before
	if cooled_while_hot or heated_while_cold:
		_add(unit, Combat.Status.CRACK, absf(after - before) * rules.thermal_shock_crack * unit.body.crack_rate)


static func _add(unit: BattleUnit, kind: Combat.Status, amount: float) -> void:
	unit.status[kind] = clampf(unit.status[kind] + amount, 0.0, 100.0)


## 몸의 원래 상태로 조금씩 돌아간다. 슬라임은 말라도 시작할 때만큼은 젖어 있다.
static func _fade(unit: BattleUnit, kind: Combat.Status, rest: float, amount: float) -> void:
	unit.status[kind] = move_toward(unit.status[kind], rest, amount)


static func _start_effects(unit: BattleUnit, rules: StatusRules) -> Array[StringName]:
	var started: Array[StringName] = []
	var heat: float = unit.status[Combat.Status.HEAT]
	# 기준을 넘는 동안 계속되는 상태. 끝나는 시간이 없어서 INF로 둔다
	if heat >= rules.burn_heat:
		_start(unit, BURN, INF, started)
	if heat <= rules.slow_heat:
		_start(unit, SLOW, INF, started)
	if unit.status[Combat.Status.CRACK] >= rules.crack_mark:
		_start(unit, CRACK, INF, started)
	# 한 번 걸리면 정해진 시간 동안 계속되는 상태
	if heat <= rules.freeze_heat and not unit.has_effect(FREEZE):
		_start(unit, FREEZE, rules.freeze_time * unit.freeze_rate, started)
		# 막지는 않지만, 이어서 얼릴수록 유지하기 어려워진다
		unit.freeze_rate *= rules.refreeze_rate
	if unit.status[Combat.Status.SHOCK] >= rules.stun_limit:
		unit.status[Combat.Status.SHOCK] = 0.0
		_start(unit, STUN, rules.stun_time, started)
	return started


static func _start(unit: BattleUnit, effect: StringName, seconds: float, started: Array[StringName]) -> void:
	if not unit.has_effect(effect):
		unit.effects[effect] = seconds
		started.append(effect)


static func _end_effects(unit: BattleUnit, seconds: float, rules: StatusRules) -> void:
	for effect: StringName in unit.effects.keys():
		unit.effects[effect] -= seconds
		# 0.05를 여러 번 빼며 생기는 아주 작은 오차 때문에 한 step 길어지지 않게 한다
		if unit.effects[effect] < 0.001:
			unit.effects.erase(effect)
			if effect == FREEZE:
				unit.status[Combat.Status.HEAT] = maxf(unit.status[Combat.Status.HEAT], rules.thaw_heat)
				unit.freeze_reset_left = rules.refreeze_reset_time
	var heat: float = unit.status[Combat.Status.HEAT]
	if heat < rules.burn_heat:
		unit.effects.erase(BURN)
	if heat > rules.slow_heat:
		unit.effects.erase(SLOW)
	if unit.status[Combat.Status.CRACK] < rules.crack_mark:
		unit.effects.erase(CRACK)
