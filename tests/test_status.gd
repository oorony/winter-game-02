extends TestCase
## 상태 5종 (planning.md 7번). 기준값은 data/status.tres에서 읽어서, 숫자를 조정해도 규칙만 검사한다.

const RULES: StatusRules = preload("res://data/status.tres")
const RAIDER: UnitData = preload("res://data/enemies/raider.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")


func _unit(body: BodyMaterial = BodyMaterial.new()) -> BattleUnit:
	var data: UnitData = UnitData.new()
	data.stats = StatBlock.new()
	data.body = body
	return BattleUnit.new(1, data, true, Vector2.ZERO)


## 상태 하나만 바꾸는 기술. property는 SkillData의 변수 이름
func _skill(property: StringName, amount: float) -> SkillData:
	var skill: SkillData = SkillData.new()
	skill.set(property, amount)
	return skill


func _hit(unit: BattleUnit, property: StringName, amount: float) -> Array[StringName]:
	return StatusEffects.hit(unit, _skill(property, amount), 1.0, RULES)


## 시간을 흘려보내고 그동안 받은 지속 피해를 돌려준다.
func _wait(unit: BattleUnit, seconds: float) -> float:
	var damage: float = 0.0
	for i: int in roundi(seconds / BattleSim.TICK):
		damage += StatusEffects.pass_time(unit, BattleSim.TICK, RULES)
	return damage


func test_status_is_skill_value_times_body_rate() -> void:
	var body: BodyMaterial = BodyMaterial.new()
	body.crack_rate = 2.0
	body.bleed_rate = 0.0
	var unit: BattleUnit = _unit(body)
	_hit(unit, &"crack", 20.0)
	_hit(unit, &"bleed", 90.0)
	check_near(unit.status[Combat.Status.CRACK], 40.0, 0.01, "균열이 두 배로 쌓이는 몸")
	check(not unit.has_effect(StatusEffects.BLEED), "출혈이 없는 몸")


func test_status_fades_back_to_body_start() -> void:
	var body: BodyMaterial = BodyMaterial.new()
	body.start_wet = 50.0
	var unit: BattleUnit = _unit(body)
	check_near(unit.status[Combat.Status.WET], 50.0, 0.01, "젖은 몸으로 시작")
	_hit(unit, &"wet", 30.0)
	_hit(unit, &"heat", 30.0)
	_wait(unit, 60.0)
	check_near(unit.status[Combat.Status.WET], 50.0, 0.01, "시작할 때만큼 젖은 상태로 돌아감")
	check_near(unit.status[Combat.Status.HEAT], 0.0, 0.01, "온도가 식음")


func test_heat_burns_until_it_cools() -> void:
	var unit: BattleUnit = _unit()
	check(_hit(unit, &"heat", RULES.burn_heat - 1.0).is_empty(), "기준보다 낮으면 화상이 아님")
	check(_hit(unit, &"heat", 11.0) == [StatusEffects.BURN], "기준을 넘으면 화상")
	check(_hit(unit, &"heat", 1.0).is_empty(), "이미 화상이면 다시 알리지 않음")
	check(_wait(unit, 0.5) > 0.0, "지속 피해를 받음")
	_wait(unit, 60.0)
	check(not unit.has_effect(StatusEffects.BURN), "식으면 화상이 끝남")
	check(_wait(unit, 1.0) == 0.0, "끝난 뒤에는 피해가 없음")


func test_cold_slows_then_freezes_then_thaws() -> void:
	var unit: BattleUnit = _unit()
	check(_hit(unit, &"heat", RULES.slow_heat) == [StatusEffects.SLOW], "차가워지면 둔화")
	check(unit.can_act(), "둔화여도 움직일 수 있음")
	check(_hit(unit, &"heat", -100.0) == [StatusEffects.FREEZE], "더 차가워지면 빙결")
	_wait(unit, RULES.freeze_time - BattleSim.TICK)
	check(not unit.can_act(), "빙결 시간 동안 못 움직임")
	_wait(unit, BattleSim.TICK)
	check(unit.can_act(), "빙결 시간이 지나면 풀림")
	check(unit.status[Combat.Status.HEAT] >= RULES.thaw_heat, "풀린 뒤에는 온도가 올라가 있음")


## 얼린 뒤 풀릴 때까지 걸린 시간 (초)
func _freeze_and_measure(unit: BattleUnit) -> float:
	_hit(unit, &"heat", -200.0)
	var steps: int = 0
	while unit.has_effect(StatusEffects.FREEZE) and steps < 1000:
		_wait(unit, BattleSim.TICK)
		steps += 1
	return steps * BattleSim.TICK


func test_freezing_again_lasts_shorter_until_rested() -> void:
	var unit: BattleUnit = _unit()
	check_near(_freeze_and_measure(unit), RULES.freeze_time, 0.06, "처음에는 빙결 시간 그대로")
	check_near(_freeze_and_measure(unit), RULES.freeze_time * RULES.refreeze_rate, 0.06, "이어서 얼면 짧아짐")
	check_near(_freeze_and_measure(unit), RULES.freeze_time * RULES.refreeze_rate ** 2, 0.06, "또 얼면 더 짧아짐")
	_wait(unit, RULES.refreeze_reset_time - 1.0)
	check(_freeze_and_measure(unit) < RULES.freeze_time * RULES.refreeze_rate ** 2, "충분히 쉬지 않으면 계속 짧아짐")
	_wait(unit, RULES.refreeze_reset_time + BattleSim.TICK)
	check_near(_freeze_and_measure(unit), RULES.freeze_time, 0.06, "한동안 안 얼면 처음으로 돌아옴")


func test_cold_while_frozen_does_not_extend_freeze() -> void:
	var unit: BattleUnit = _unit()
	_hit(unit, &"heat", -200.0)
	for i: int in roundi(RULES.freeze_time / BattleSim.TICK):
		_hit(unit, &"heat", -50.0)
		_wait(unit, BattleSim.TICK)
	check(unit.can_act(), "얼어 있는 동안 더 맞아도 빙결이 길어지지 않음")
	check_near(unit.freeze_rate, RULES.refreeze_rate, 0.001, "한 번 얼린 것으로만 셈")


func test_bleed_deals_damage_for_its_time() -> void:
	var unit: BattleUnit = _unit()
	var skill: SkillData = _skill(&"bleed", 10.0)
	for i: int in 20:
		check(StatusEffects.hit(unit, skill, 1.0, RULES, 0.1).is_empty(), "확률이 빗나가면 여러 번 맞아도 쌓이지 않음")
	check(_wait(unit, 0.05) == 0.0, "아직 피해가 없음")
	check(StatusEffects.hit(unit, skill, 1.0, RULES, 0.09) == [StatusEffects.BLEED], "확률에 들면 바로 출혈")
	_wait(unit, 1.0)
	StatusEffects.hit(unit, skill, 1.0, RULES, 0.0)
	check_near(_wait(unit, 60.0), RULES.bleed_damage * RULES.bleed_time, 0.01, "정해진 시간만큼만 피해")


func test_shock_stuns_but_not_forever() -> void:
	var unit: BattleUnit = _unit()
	check(_hit(unit, &"shock", RULES.stun_limit) == [StatusEffects.STUN], "가득 차면 기절")
	check(not unit.can_act(), "기절하면 못 움직임")
	check(_hit(unit, &"shock", RULES.stun_limit).is_empty(), "기절한 동안에는 다시 기절하지 않음")
	_hit(unit, &"shock", RULES.stun_limit / 2.0)
	check_near(unit.status[Combat.Status.SHOCK], 0.0, 0.01, "기절한 동안 충격이 쌓이지 않음")
	_wait(unit, RULES.stun_time)
	check(unit.can_act(), "시간이 지나면 깨어남")


func test_blunt_stuns_by_chance_without_piling_up() -> void:
	for path: String in ["club", "hammer", "smash", "bump"]:
		var skill: SkillData = load("res://data/skills/%s.tres" % path)
		check(skill.stun == 10.0 and skill.shock == 0.0 and skill.crack == 0.0, "%s: 10%%로 기절하고 충격과 균열은 없음" % skill.display_name)
		var unit: BattleUnit = _unit()
		for i: int in 20:
			check(StatusEffects.hit(unit, skill, 1.0, RULES, 0.0, 0.1).is_empty(), "빗나가면 여러 번 맞아도 기절하지 않음")
		check(unit.status[Combat.Status.SHOCK] == 0.0 and unit.status[Combat.Status.CRACK] == 0.0, "쌓이는 것이 없음")
		check(StatusEffects.hit(unit, skill, 1.0, RULES, 0.99, 0.09) == [StatusEffects.STUN] and not unit.can_act(), "확률에 들면 바로 기절")
		_wait(unit, RULES.stun_time / 2.0)
		StatusEffects.hit(unit, skill, 1.0, RULES, 0.0)
		_wait(unit, RULES.stun_time / 2.0)
		check(unit.can_act(), "기절한 동안 또 터져도 길어지지 않음")


func test_bleed_and_stun_keep_their_own_chances() -> void:
	# 뼈칼을 낀 타격 유닛처럼 둘 다 있을 때
	var skill: SkillData = _skill(&"bleed", 10.0)
	skill.stun = 10.0
	var both: Array[StringName] = [StatusEffects.BLEED, StatusEffects.STUN]
	for case: Array in [[0.05, 0.05, both], [0.05, 0.5, [StatusEffects.BLEED]], [0.5, 0.05, [StatusEffects.STUN]], [0.5, 0.5, []]]:
		check(StatusEffects.hit(_unit(), skill, 1.0, RULES, case[0], case[1]) == case[2], "따로 굴려서 같이 터질 수도 있음 (%.2f, %.2f)" % [case[0], case[1]])
	var body: BodyMaterial = BodyMaterial.new()
	body.bleed_rate = 0.0
	check(StatusEffects.hit(_unit(body), skill, 1.0, RULES, 0.05, 0.05) == [StatusEffects.STUN], "피가 없는 적도 기절은 함")


func test_same_seed_stuns_the_same() -> void:
	var logs: Array[Array] = []
	for random_seed: int in [3, 3, 4]:
		var sim: BattleSim = _battle(load("res://data/skills/club.tres"), 3)
		sim._rng.seed = random_seed
		var stuns: Array = []
		for i: int in 600:
			sim.step()
			for event: Dictionary in sim.events:
				if event["type"] == &"status" and event["name"] == StatusEffects.STUN:
					stuns.append([i, event["uid"]])
		logs.append(stuns)
	check(not logs[0].is_empty() and logs[0] == logs[1], "같은 시드면 같은 때 기절")
	check(logs[0] != logs[2], "시드가 다르면 다르게 기절")


func test_wet_body_resists_fire_and_freezes_faster() -> void:
	var dry: BattleUnit = _unit()
	var wet: BattleUnit = _unit()
	_hit(wet, &"wet", 100.0)
	_hit(dry, &"heat", 30.0)
	_hit(wet, &"heat", 30.0)
	check(wet.status[Combat.Status.HEAT] < dry.status[Combat.Status.HEAT], "젖으면 불이 덜 붙음")
	dry = _unit()
	wet = _unit()
	_hit(wet, &"wet", 100.0)
	_hit(dry, &"heat", -30.0)
	_hit(wet, &"heat", -30.0)
	check(wet.status[Combat.Status.HEAT] < dry.status[Combat.Status.HEAT], "젖으면 더 빨리 차가워짐")


func test_heating_then_cooling_cracks() -> void:
	var hot_then_cold: BattleUnit = _unit()
	_hit(hot_then_cold, &"heat", 80.0)
	check(_hit(hot_then_cold, &"heat", -80.0).has(StatusEffects.CRACK), "달군 뒤 얼리면 균열")
	var cold_then_hot: BattleUnit = _unit()
	_hit(cold_then_hot, &"heat", -80.0)
	check(_hit(cold_then_hot, &"heat", 80.0).has(StatusEffects.CRACK), "얼린 뒤 달궈도 균열")
	var only_cold: BattleUnit = _unit()
	_hit(only_cold, &"heat", -40.0)
	_hit(only_cold, &"heat", -40.0)
	check(only_cold.status[Combat.Status.CRACK] == 0.0, "차갑게만 하면 균열이 없음")
	var waited: BattleUnit = _unit()
	_hit(waited, &"heat", 80.0)
	_wait(waited, 60.0)
	_hit(waited, &"heat", -80.0)
	check(waited.status[Combat.Status.CRACK] == 0.0, "식은 뒤에 얼리면 균열이 없음")


# --- 전투 안에서 ---

## 성벽에서 먼 곳에 아군 한 명과 적 여러 명을 세운다. 적은 때리지 않고, 아군은 skill만 쓴다.
func _battle(skill: SkillData, enemy_count: int) -> BattleSim:
	var ally: UnitData = MELEE.duplicate()
	skill.attack_range = 45.0
	ally.skills = [skill]
	var enemy: UnitData = RAIDER.duplicate()
	enemy.skills = []
	enemy.stats = RAIDER.stats.duplicate()
	enemy.stats.max_hp = 10000.0
	var zone: Zone = Zone.new()
	zone.kind = Combat.ZoneKind.GATE
	zone.rect = Rect2(700.0, 500.0, 200.0, 80.0)
	zone.add(ally)
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = enemy
	entry.count = enemy_count
	entry.interval = 0.0
	var wave: WaveData = WaveData.new()
	wave.entries = [entry]
	var sim: BattleSim = BattleSim.new()
	sim.setup([zone], wave, 1)
	sim.step()
	return sim


func _names(sim: BattleSim, type: StringName, key: StringName) -> Array:
	return sim.events.filter(func(event: Dictionary) -> bool: return event["type"] == type) \
		.map(func(event: Dictionary) -> Variant: return event[key])


func test_crack_increases_physical_damage_in_battle() -> void:
	var losses: Array[float] = []
	for crack: float in [0.0, 100.0]:
		var sim: BattleSim = _battle(SkillData.new(), 1)
		sim.units[1].position = sim.units[0].position
		sim.units[1].data.stats.armor = 50.0
		sim.units[1].status[Combat.Status.CRACK] = crack
		sim.step()
		losses.append(10000.0 - sim.units[1].hp)
	check(losses[0] > 0.0 and losses[1] > losses[0], "균열이 있으면 더 아픔")


func test_slow_and_stun_change_movement() -> void:
	var moved: Array[float] = []
	for effect: StringName in [&"", StatusEffects.SLOW, StatusEffects.STUN]:
		var sim: BattleSim = _battle(SkillData.new(), 1)
		var enemy: BattleUnit = sim.units[1]
		if effect != &"":
			enemy.effects[effect] = INF
		if effect == StatusEffects.SLOW:
			enemy.status[Combat.Status.HEAT] = -90.0
		var before: Vector2 = enemy.position
		sim.step()
		moved.append(before.distance_to(enemy.position))
	check_near(moved[1], moved[0] * RULES.slow_speed_rate, 0.001, "둔화면 느리게 걸음")
	check(moved[0] > 0.0 and moved[2] == 0.0, "기절하면 멈춤")


func test_status_event_and_burn_damage_in_battle() -> void:
	var sim: BattleSim = _battle(_skill(&"heat", 100.0), 1)
	sim.units[1].position = sim.units[0].position
	sim.step()
	check(_names(sim, &"status", &"name") == [StatusEffects.BURN], "status 이벤트로 화상을 알림")
	check(_names(sim, &"status", &"uid") == [sim.units[1].uid], "맞은 유닛의 uid")
	sim.units[0].cooldowns[0] = 100.0
	var before: float = sim.units[1].hp
	sim.step()
	check(sim.units[1].hp < before, "맞지 않아도 화상으로 체력이 줄어듦")


func test_lightning_spreads_only_from_wet_target() -> void:
	for wet: float in [0.0, 100.0]:
		var skill: SkillData = _skill(&"shock", 20.0)
		skill.school = Combat.School.LIGHTNING
		var sim: BattleSim = _battle(skill, 6)
		var ally: BattleUnit = sim.units[0]
		# 맞는 적 옆에 10px 간격으로 4명, 멀리 1명
		for i: int in 5:
			sim.units[i + 1].position = ally.position + Vector2(10.0 * i, 0.0)
		sim.units[6].position = ally.position + Vector2(0.0, -RULES.spread_radius - 50.0)
		sim.units[1].status[Combat.Status.WET] = wet
		sim.step()
		var targets: Array = _names(sim, &"attack", &"to")
		if wet == 0.0:
			check(targets == [sim.units[1].uid], "마른 적이면 한 명만 맞음")
		else:
			var expected: Array = range(1, RULES.spread_count + 2).map(func(i: int) -> int: return sim.units[i].uid)
			check(targets == expected, "젖은 적이면 가까운 적부터 옆으로 퍼짐")
			check(sim.units[2].hp > sim.units[1].hp and sim.units[2].hp < 10000.0, "퍼진 번개는 더 약함")
			check(sim.units[2].status[Combat.Status.SHOCK] < sim.units[1].status[Combat.Status.SHOCK], "퍼진 번개는 상태도 덜 쌓음")
			check(ally.hp == ally.data.stats.max_hp, "때린 쪽에는 퍼지지 않음")


func test_stun_in_same_step_does_not_cancel_attack() -> void:
	var sim: BattleSim = _battle(_skill(&"shock", 100.0), 1)
	var ally: BattleUnit = sim.units[0]
	var enemy: BattleUnit = sim.units[1]
	enemy.position = ally.position
	enemy.data.skills = [_skill(&"shock", 100.0)]
	enemy.cooldowns = [0.0]
	sim.step()
	check(_names(sim, &"attack", &"from") == [ally.uid, enemy.uid], "먼저 계산된 쪽이 상대의 공격을 막지 못함")
	check(not ally.can_act() and not enemy.can_act(), "둘 다 기절")
	sim.step()
	check(_names(sim, &"attack", &"from").is_empty(), "다음 step에는 둘 다 공격하지 못함")
