extends TestCase
## 뼈 재료, 재료 연구, 뼈 장비 (이슈 #182). 규칙은 docs/smithy.md 4번

const RULES: ForgeRules = preload("res://data/forge.tres")
const BONE_SWORD: ItemData = preload("res://data/items/bone_sword.tres")
const BONE_ARMOR: ItemData = preload("res://data/items/bone_armor.tres")
const BORIS: UnitData = preload("res://data/units/boris.tres")
const MAGE: UnitData = preload("res://data/units/frida.tres")


func _state(kinds: Array[Buildings.Kind] = [Buildings.Kind.FORGE]) -> RunState:
	var state: RunState = RunState.new(RunFlow.RULES, 500.0, 1, RunFlow.VILLAGE, RunFlow.MORALE, RunFlow.GROWTH, RunFlow.TRAINING, RunFlow.INN)
	state.village.food = 100000
	state.buildings.built.append_array(kinds)
	return state


## 하루를 끝내고, 온 서류 가운데 재료 연구를 묻는 것만 남긴다
func _end_day(state: RunState) -> void:
	state.end_day()
	state.letters = state.letters.filter(func(letter: Letter) -> bool: return letter.asks_research or "뼈 장비" in letter.title)


func test_skeletons_leave_bones() -> void:
	for wave_enemy: WaveEntry in RunFlow.RULES.enemies:
		var wave: WaveData = WaveData.new()
		wave.entries = [wave_enemy]
		var reward: WaveReward = WaveReward.of(RunFlow.REWARDS, wave, 1, [], 1)
		check(reward.bone == (2 if wave_enemy.enemy.id == &"skeleton" else 0), "%s: 해골만 뼈 2개" % wave_enemy.enemy.display_name)
		var state: RunState = _state()
		state.take_reward(reward, [], 1)
		check(state.village.bone == reward.bone, "마을에 들어옴")


func test_research_needs_a_forge_and_a_bone() -> void:
	for bones: int in 2:
		var kinds: Array[Buildings.Kind] = []
		if bones == 0:
			kinds.append(Buildings.Kind.FORGE)
		var state: RunState = _state(kinds)
		state.village.bone = bones
		_end_day(state)
		check(state.letters.is_empty(), "대장간이나 뼈가 없으면 묻지 않음")


func test_research_opens_all_bone_gear() -> void:
	var state: RunState = _state()
	state.village.bone = 1
	_end_day(state)
	check(state.letters.size() == 1 and state.letters[0].choices.size() == 2, "허락할지 물음")
	state.answer_letter(true)
	check(state.jobs.size() == 1 and state.jobs[0].days_left == 3 and state.village.bone == 1, "3일 걸리고 뼈는 쓰지 않음")
	for i: int in 2:
		_end_day(state)
		check(state.letters.is_empty() and state.forge.locked_bone_items().size() == 4, "연구하는 동안 다시 묻지 않음")
	_end_day(state)
	check(state.letters.size() == 1 and state.forge.locked_bone_items().is_empty(), "뼈칼, 뼈창, 뼈방패, 뼈갑옷이 열리고 서류로 알려 줌")
	state.letters.clear()
	state.wave_number += 1
	_end_day(state)
	check(state.letters.is_empty(), "열린 뒤에는 묻지 않음")


func test_later_asks_again_next_wave() -> void:
	var state: RunState = _state()
	state.village.bone = 1
	_end_day(state)
	state.answer_letter(false)
	_end_day(state)
	check(state.letters.is_empty() and state.jobs.is_empty(), "미루면 이번 준비 기간에는 다시 묻지 않음")
	state.wave_number += 1
	_end_day(state)
	check(state.letters.size() == 1, "다음 웨이브를 준비할 때 다시 물음")


func test_bone_gear_costs_bones() -> void:
	var state: RunState = _state()
	state.village.bone = 3
	check(not state.forge.can_make(BONE_SWORD, 1), "연구하기 전에는 못 만듦")
	state._finish_research("뼈")
	var wood: int = state.village.wood
	check(state.forge.start(BONE_SWORD, 1) != null and state.village.bone == 1 and state.village.wood == wood, "뼈 2개만 씀")
	state.forge._finish()
	check(state.items == [BONE_SWORD] and not state.forge.can_make(BONE_SWORD, 1), "뼈가 모자라면 못 만듦")


func test_bone_gear_has_skeleton_strengths() -> void:
	var soldier: Soldier = Soldier.new(BORIS, 1, RunFlow.GROWTH)
	var bleed: float = soldier.unit.skills[0].bleed
	soldier.equip(BONE_SWORD)
	soldier.equip(BONE_ARMOR)
	check(soldier.unit.skills[0].bleed == bleed + 10.0 and soldier.unit.stats.ad == BORIS.stats.ad + 6.0, "뼈칼은 AD와 출혈")
	check(soldier.unit.stats.pierce_guard == BORIS.stats.pierce_guard + 40.0 and soldier.unit.stats.blunt_guard == BORIS.stats.blunt_guard, "뼈갑옷은 관통에 강하고, 해골처럼 타격에 약해지지는 않음")
	soldier.unequip(BONE_SWORD)
	check(soldier.unit.skills[0].bleed == bleed, "빼면 원래대로")
	var mage: Soldier = Soldier.new(MAGE, 1, RunFlow.GROWTH)
	mage.equip(BONE_SWORD)
	check(mage.unit.skills.all(func(skill: SkillData) -> bool: return skill.damage_kind == Combat.DamageKind.PHYSICAL or skill.bleed == 0.0), "마법에는 출혈이 붙지 않음")
