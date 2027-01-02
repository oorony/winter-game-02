extends TestCase
## 아군이 맞고 쓰러지는 모습과 바스티안의 도발: 그림과 표가 맞는지, 공격을 끊지 않는지, 몸이 남는지, 전투는 그대로인지

const WAYS: int = 8
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const BASTIAN: UnitData = preload("res://data/units/bastian.tres")
const SPOT: Vector2 = Vector2(800.0, 560.0)


func _open_view() -> BattleView:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var view: BattleView = (load("res://scenes/battlefield/battle_view.tscn") as PackedScene).instantiate()
	tree.root.add_child(view)
	view.start([], SampleBattle.wave(), 1)
	view.set_process(false)
	return view


func _kind(id: StringName) -> UnitData:
	return load("res://data/units/%s.tres" % id)


## 제자리에 서 있고 쓰러지지 않는 적
func _post(sim: BattleSim, spot: Vector2) -> BattleUnit:
	var data: UnitData = SKELETON.duplicate()
	data.stats = SKELETON.stats.duplicate()
	data.stats.max_hp = 100000.0
	data.stats.move_speed = 0.0
	data.stats.ad = 0.0
	return sim._add_unit(data, true, spot)


func test_pictures_match_the_table() -> void:
	var table: Dictionary = ReactionArt.SHEET.data
	check(table["ways"] == Array(SoldierArt.Way.keys()), "줄의 순서가 다른 그림과 같음")
	for id: StringName in ReactionArt.PICTURES:
		var is_elite: bool = EliteArt.has(_kind(id))
		var cell: float = EliteArt.SHEET.data["cell"] if is_elite else SoldierArt.SHEET.data["cell"]
		var file: String = EliteArt._facts(id)["picture"] if is_elite else String(id)
		for act: StringName in [ReactionArt.HURT, ReactionArt.DEATH]:
			var picture: Texture2D = ReactionArt.PICTURES[id][act]
			check(picture.get_size() == Vector2(table[act]["times"].size(), table[act]["sides"].size() * WAYS) * cell and picture.resource_path.ends_with("/%s_%s.png" % [file, act]), "%s: %s의 칸과 줄이 표와 같음" % [id, act])
			if id in EliteArt.OWN_SHEETS:
				check(EliteArt.OWN_SHEETS[id].data[act] == table[act], "%s: 자기 파일에 적힌 시간과 같음" % id)
	check(not ReactionArt.has(_kind(&"theresia")) and not ReactionArt.has(_kind(&"seolo")), "테레지아는 그림이 없고, 설오는 따로 그림")


func test_sides_and_frames() -> void:
	var hurts: Array = range(WAYS).map(func(side: int) -> int: return ReactionArt.block_of(ReactionArt.HURT, side))
	var deaths: Array = range(WAYS).map(func(side: int) -> int: return ReactionArt.block_of(ReactionArt.DEATH, side))
	check(hurts == range(WAYS) and deaths == [0, 0, 1, 1, 2, 2, 3, 3], "맞기는 여덟 쪽, 쓰러지기는 네 쪽")
	check(ReactionArt.frame_at([50, 50], 0.0) == 0 and ReactionArt.frame_at([50, 50], 0.05) == 1 and ReactionArt.frame_at([50, 50], 9.0) == 1, "끝나면 마지막 장에 머묾")


func test_hurt_never_cuts_an_attack() -> void:
	var view: BattleView = await _open_view()
	var unit: BattleUnit = view.sim._add_unit(_kind(&"slasher"), false, SPOT)
	var foe: BattleUnit = _post(view.sim, SPOT + Vector2(60.0, 0.0))
	view._ways[unit.uid] = SoldierArt.Way.E
	var cooldown: float = unit.data.skills[0].cooldown
	for left: float in [cooldown, 0.1]:
		unit.cooldowns[0] = left
		view._reactions.take_blow(foe, unit)
		check(not view._reactions.is_reeling(unit, 1.0), "막 때렸거나 곧 때릴 때는 하지 않음 (%.1f초)" % left)
	unit.cooldowns[0] = cooldown / 2.0
	view._reactions.take_blow(foe, unit)
	check(view._reactions.is_reeling(unit, 1.0) and view._reactions._hurts[unit.uid]["side"] == 0, "그 사이에는 앞에서 맞은 동작을 함")
	unit.cooldowns[0] = 0.1
	check(not view._reactions.is_reeling(unit, 1.0), "하던 중이라도 때릴 때가 되면 때림")
	unit.cooldowns[0] = 0.0
	view._reactions.advance(ReactionArt.length_of(ReactionArt.HURT))
	view._reactions.take_blow(foe, unit)
	check(not view._reactions.is_reeling(unit, 1.0), "이어서 맞아도 바로 다시 하지 않음")
	view._reactions.advance(MagpieView.HURT_GAP)
	view._reactions.take_blow(foe, unit)
	check(view._reactions.is_reeling(unit, 1.0), "시간이 지나면 다시 함")
	unit.is_walking = true
	view._previous[unit.uid] = view._body_spot(unit) - Vector2(0.0, 4.0)
	check(not view._reactions.is_reeling(unit, 1.0), "걷는 동안은 걸음")
	view.queue_free()


func test_body_stays_where_it_fell() -> void:
	var view: BattleView = await _open_view()
	var unit: BattleUnit = view.sim._add_unit(_kind(&"martin"), false, SPOT)
	var foe: BattleUnit = _post(view.sim, SPOT + Vector2(0.0, 60.0))
	view._ways[unit.uid] = SoldierArt.Way.N
	view._reactions.take_blow(foe, unit)
	# 무너진 성벽에서 떨어지던 중
	view._lifts[unit.uid] = 50.0
	unit.hp = 0.0
	view._reactions.fall(unit)
	var fallen: Dictionary = view._fallen[0]
	check(fallen["mark"].is_equal_approx(FieldSpot.of(SPOT)), "몸이 땅에 놓임 %s" % fallen["mark"])
	check(fallen["body"]["id"] == &"martin" and ReactionArt.block_of(ReactionArt.DEATH, fallen["body"]["side"]) == 2, "뒤에서 맞은 쪽으로 쓰러짐")
	for i: int in 200:
		view._process(0.05)
	check(fallen in view._fallen and fallen["body"]["age"] > ReactionArt.length_of(ReactionArt.DEATH), "전투가 끝날 때까지 남음")
	view.start([], SampleBattle.wave(), 1)
	view.set_process(false)
	check(view._fallen.is_empty(), "새 전투에서는 지워짐")
	view.queue_free()


func test_death_event_leaves_a_body() -> void:
	var view: BattleView = await _open_view()
	var unit: BattleUnit = view.sim._add_unit(_kind(&"miner"), false, SPOT)
	view._step()
	unit.hp = 0.0
	view._step()
	check(view._fallen.size() == 1 and view._fallen[0].has("body"), "쓰러진 몸이 그려짐")
	check(not view._effects.any(func(effect: Dictionary) -> bool: return effect["type"] == &"ally_death"), "그림이 있으면 네모가 번쩍이지 않음")
	view.queue_free()


func test_taunt_pictures_match_the_table() -> void:
	var facts: Dictionary = TauntView.SHEET.data["skill"]
	check(TauntView.SKILL.get_size() == Vector2(facts["times"].size(), WAYS) * TauntView.SHEET.data["cell"], "도발하는 동작")
	check(HitArt.CLANG.get_size() == Vector2(facts["clang"]["count"], facts["knock"].size()) * facts["clang"]["cell"], "방패의 불꽃")
	check(TauntView.WAVE.get_size() == Vector2(facts["wave"]["count"] * facts["wave"]["cell"][0], 2 * facts["wave"]["cell"][1]), "고리는 몸 뒤와 몸 앞")
	check(TauntView.SHOUT.get_size() == Vector2(facts["shout"]["count"], WAYS) * facts["shout"]["cell"], "외침")
	check(TauntView.MARK.get_size() == Vector2(facts["mark"]["count"] * facts["mark"]["cell"][0], facts["mark"]["cell"][1]), "느낌표")
	check(TauntView.reach_time(Vector2.ZERO) == 0.0 and TauntView.reach_time(Vector2(40.0, 0.0)) < TauntView.reach_time(Vector2(120.0, 0.0)) and TauntView.reach_time(Vector2(0.0, 900.0)) < 1.0, "고리는 가까운 곳부터 닿음")


func test_marks_rise_when_the_ring_arrives() -> void:
	var view: BattleView = await _open_view()
	var guard_data: UnitData = BASTIAN.duplicate()
	guard_data.stats = BASTIAN.stats.duplicate()
	guard_data.stats.max_hp = 100000.0
	guard_data.stats.move_speed = 0.0
	var unit: BattleUnit = view.sim._add_unit(guard_data, false, SPOT)
	var near: BattleUnit = _post(view.sim, SPOT + Vector2(60.0, 0.0))
	var far: BattleUnit = _post(view.sim, SPOT + Vector2(160.0, 0.0))
	unit.mana = unit.data.mana_max
	while not view._taunts.is_roaring(unit):
		view._process(1.0 / 60.0)
	unit.data.mana_max = INF
	check(view._taunts.is_marked(near) and view._taunts._marks[near.uid] < 0.0 and near.has_effect(StatusEffects.TAUNT), "전투에서는 바로 걸리지만 느낌표는 아직 안 뜸")
	var seen: Dictionary[int, float] = {}
	var age: float = 0.0
	while view._taunts.is_marked(near) or view._taunts.is_marked(far):
		view._process(1.0 / 60.0)
		age += 1.0 / 60.0
		for foe: BattleUnit in [near, far]:
			if foe.uid not in seen and view._taunts._marks.get(foe.uid, -1.0) >= 0.0:
				seen[foe.uid] = age
		if age > 6.0:
			break
	check(seen[near.uid] > TauntView.time_of(23) - 0.05 and seen[near.uid] < seen[far.uid], "포효한 뒤 가까운 적부터 뜸 %s" % seen)
	check(age > 3.0 and age < 3.7, "도발이 풀리면 옅어짐 (%.1f초)" % age)
	check(view._taunts._roars.is_empty() and not view._taunts.is_roaring(unit), "동작도 끝남")
	view.queue_free()


## 다 그리면서 싸워도 결과가 화면 없이 계산한 것과 같다
func test_view_does_not_change_the_battle() -> void:
	var view: BattleView = await _open_view()
	var alone: BattleSim = BattleSim.new()
	alone.setup([], SampleBattle.wave(), 1)
	for sim: BattleSim in [view.sim, alone]:
		for id: StringName in [&"bastian", &"peter", &"miner", &"slasher"]:
			sim._add_unit(_kind(id), false, SPOT + Vector2(sim.units.size() * 40.0, 0.0)).mana = 90.0
		for i: int in 8:
			sim._add_unit(SKELETON, true, SPOT + Vector2(50.0 * i, -60.0))
	for i: int in 400:
		view._step()
		view._reactions.advance(BattleSim.TICK)
		view._taunts.advance(BattleSim.TICK)
		alone.step()
	var facts: Callable = func(sim: BattleSim) -> Array: return sim.units.map(func(unit: BattleUnit) -> Array: return [unit.uid, unit.hp, unit.position])
	check(facts.call(view.sim) == facts.call(alone), "전투의 결과가 같음")
	view.queue_free()
