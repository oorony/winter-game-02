extends TestCase
## 상태 표시: 걸린 상태만 보이고, 여러 개가 겹쳐도 빠지지 않는지

const WET_LIMIT: float = 30.0


func _unit(effects: Array[StringName], wet: float = 0.0) -> BattleUnit:
	var unit: BattleUnit = BattleUnit.new(1, SampleBattle.MELEE, false, Vector2.ZERO)
	for effect: StringName in effects:
		unit.effects[effect] = 1.0
	unit.status[Combat.Status.WET] = wet
	return unit


func test_healthy_unit_has_no_marks() -> void:
	check(StatusMarks.marks_of(_unit([]), WET_LIMIT).is_empty(), "아무 상태도 없으면 표시도 없음")


func test_every_effect_has_its_own_mark() -> void:
	for effect: StringName in [StatusEffects.BURN, StatusEffects.SLOW, StatusEffects.FREEZE, StatusEffects.BLEED, StatusEffects.STUN, StatusEffects.CRACK, StatusEffects.TAUNT, StatusEffects.WEAK]:
		check(StatusMarks.marks_of(_unit([effect]), WET_LIMIT) == [effect], "%s 표시가 보임" % effect)


func test_wet_shows_from_limit() -> void:
	check(StatusMarks.marks_of(_unit([], WET_LIMIT - 1.0), WET_LIMIT).is_empty(), "조금 젖은 것은 안 보임")
	check(StatusMarks.marks_of(_unit([], WET_LIMIT), WET_LIMIT) == [StatusMarks.WET], "번개가 퍼질 만큼 젖으면 보임")


func test_overlapping_marks_all_show() -> void:
	var marks: Array[StringName] = StatusMarks.marks_of(_unit([StatusEffects.STUN, StatusEffects.BURN, StatusEffects.BLEED, StatusEffects.CRACK], 100.0), WET_LIMIT)
	check(marks.size() == 5, "겹친 상태가 모두 보임")
	check(StatusMarks.marks_of(_unit([StatusEffects.SLOW, StatusEffects.FREEZE]), WET_LIMIT) == [StatusEffects.FREEZE], "얼면 둔화 대신 얼음만 보임")
