extends TestCase
## 적의 도트 그림: 그림과 표가 맞는지, 맞은 쪽대로 밀리는지, 도끼에는 떠오르고 주저앉는지, 쓰러진 자리에서 부서지는지, 전투는 그대로인지

const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const WAYS: int = 8


func _open_view() -> BattleView:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var view: BattleView = (load("res://scenes/battlefield/battle_view.tscn") as PackedScene).instantiate()
	tree.root.add_child(view)
	view.start([], SampleBattle.wave(), 1)
	view.speed = 0.0
	view.set_process(false)
	return view


func _kind(id: StringName) -> UnitData:
	return load("res://data/units/%s.tres" % id)


## 움직이지 않고, 때리지 못하고, 좀처럼 쓰러지지 않는 해골
func _post(view: BattleView, spot: Vector2, hp: float = 100000.0) -> BattleUnit:
	var bones: UnitData = SKELETON.duplicate()
	bones.stats = SKELETON.stats.duplicate()
	bones.stats.max_hp = hp
	bones.stats.move_speed = 0.0
	bones.stats.ad = 0.0
	return view.sim._add_unit(bones, true, spot)


func _breaks(view: BattleView) -> Array:
	return view._effects.filter(func(effect: Dictionary) -> bool: return effect["type"] == &"break")


func test_pictures_match_the_table() -> void:
	var table: Dictionary = EnemyArt.SHEET.data
	var cell: float = table["cell"]
	check(table["ways"] == Array(SoldierArt.Way.keys()) and table["enemies"].size() == EnemyArt.PICTURES.size(), "줄의 순서가 병사와 같고, 그림마다 표가 있음")
	for id: StringName in EnemyArt.PICTURES:
		var facts: Dictionary = table["enemies"][id]
		var files: Array = EnemyArt.PICTURES[id]
		check(files[0].get_size() == Vector2(1 + facts["walk"] + facts["attack"].size(), WAYS) * cell, "%s: 움직임의 칸과 줄" % id)
		check(files[1].get_size() == Vector2(table["hurt"]["side"].size(), WAYS * WAYS) * cell, "%s: 여덟 쪽에서 맞기" % id)
		check(files[2].get_size() == Vector2(table["hurt"]["up"].size(), WAYS * 5) * cell and table["hurt"]["head"].size() <= table["hurt"]["up"].size(), "%s: 올려 맞기 네 쪽과 머리" % id)
		check(files[3].get_size() == Vector2(table["death"]["times"].size(), WAYS * 5) * table["death"]["cell"], "%s: 죽음 네 쪽과 머리" % id)
	for id: StringName in EnemyArt.ARROWS:
		check(EnemyArt.ARROWS[id].get_size() == Vector2(table["arrow"]["ways"], 1.0) * table["arrow"]["cell"] and table["enemies"][id]["muzzle"].size() == WAYS, "%s: 화살의 칸과 활의 자리" % id)
	var boss: UnitData = SKELETON.duplicate()
	boss.slot_cost = 4
	check(EnemyArt.has(SKELETON) and not EnemyArt.has(boss) and not EnemyArt.has(_kind(&"slasher")), "강한 적은 도트를 키우지 않으므로 이 그림을 쓰지 않음")


func test_attack_lands_on_the_hitting_frame() -> void:
	for id: StringName in EnemyArt.PICTURES:
		var facts: Dictionary = EnemyArt._facts(id)
		var first: int = 1 + int(facts["walk"])
		check(EnemyArt.attack_frame(id, 1.0, 1.0) == first + facts["hit"] and EnemyArt.attack_frame(id, 0.001, 1.0) == first + facts["hit"] - 1, "%s: 때리는 순간에 맞는 장" % id)
		var seen: Dictionary[int, bool] = {}
		for i: int in 2000:
			seen[EnemyArt.attack_frame(id, (2000 - i) / 2000.0, 1.0)] = true
		check(seen.size() == facts["attack"].size(), "%s: 모든 장이 나옴" % id)


func test_sides() -> void:
	for facing: int in WAYS:
		# 아래를 보는 적을 아래에서 위로 때리면 앞에서 맞은 것이다
		check(EnemyArt.side_of(posmod(facing + 4, WAYS) as SoldierArt.Way, facing as SoldierArt.Way) == 0, "마주 보고 맞으면 앞 %d" % facing)
		check(EnemyArt.side_of(facing as SoldierArt.Way, facing as SoldierArt.Way) == 4, "등 뒤에서 맞으면 뒤 %d" % facing)
	check(EnemyArt.side_of(SoldierArt.Way.E, SoldierArt.Way.S) == 2, "아래를 보는 적의 오른쪽은 화면의 왼쪽")


func test_blow_from_each_side() -> void:
	for way: int in WAYS:
		var view: BattleView = await _open_view()
		var bones: BattleUnit = _post(view, Vector2(800.0, 600.0))
		var from: Vector2 = Vector2.DOWN.rotated(way * PI / 4.0)
		var martin: BattleUnit = view.sim._add_unit(_kind(&"martin"), false, bones.position + from * 50.0)
		view._take_blow(martin, bones, martin.data.skills[0])
		check(view._hurts[bones.uid]["side"] == way and view._hurts[bones.uid]["hurt"] == EnemyArt.Hurt.SIDE, "%d쪽에서 맞음" % way)
		view.free()


func test_axe_lifts_then_smashes() -> void:
	var view: BattleView = await _open_view()
	var queen: BattleUnit = view.sim._add_unit(_kind(&"theresia"), false, Vector2(800.0, 700.0))
	var bones: BattleUnit = _post(view, Vector2(800.0, 660.0))
	var taken: Array[int] = []
	var blows: int = 0
	for i: int in 100:
		view._step()
		if view._blows.get(queen.uid, 0) > blows:
			blows += 1
			taken.append(view._blows_taken[bones.uid]["hurt"])
	check(taken.slice(0, 3) == [EnemyArt.Hurt.UP, EnemyArt.Hurt.HEAD, EnemyArt.Hurt.UP], "올려 치면 떠오르고 내려찍으면 머리를 맞음 %s" % [taken])
	check(HitArt.blow_of(&"crusher", false, 0)["hurt"] == EnemyArt.Hurt.HEAD and HitArt.blow_of(&"martin", true, 1)["hurt"] == EnemyArt.Hurt.SIDE, "망치는 머리, 창은 맞은 쪽대로")
	view.free()


func test_motion_ends_and_makes_room_to_strike() -> void:
	var view: BattleView = await _open_view()
	var martin: BattleUnit = view.sim._add_unit(_kind(&"martin"), false, Vector2(800.0, 700.0))
	var bones: BattleUnit = _post(view, Vector2(800.0, 660.0))
	view._take_blow(martin, bones, martin.data.skills[0])
	view._hurts[bones.uid]["age"] = 0.2
	view._take_blow(martin, bones, martin.data.skills[0])
	check(view._hurts[bones.uid]["age"] == 0.2 and view._blows_taken[bones.uid]["age"] == 0.0, "이어서 맞아도 하던 동작은 이어지고, 비쳐 보이는 것만 다시 함")
	check(view._is_reeling(bones), "맞는 동작 중")
	bones.cooldowns[0] = 0.1
	check(not view._is_reeling(bones), "곧 때릴 차례면 때리는 그림이 나옴")
	bones.cooldowns[0] = 0.8
	check(view._is_reeling(bones), "때린 뒤에는 다시 맞는 동작")
	view.speed = 1.0
	view._hurts[bones.uid]["age"] = 5.0
	view._process(0.001)
	check(bones.uid not in view._hurts and view._enemy_frame_of(bones, 1.0) >= 0, "끝나면 보통 그림으로 돌아옴")
	view.free()


func test_walking_foe_reels_without_stopping() -> void:
	var view: BattleView = await _open_view()
	var archer: BattleUnit = view.sim._add_unit(_kind(&"long_bowman"), false, Vector2(800.0, 900.0))
	var bones: BattleUnit = view.sim._add_unit(SKELETON, true, Vector2(800.0, 500.0))
	for i: int in 10:
		view._step()
	view._take_blow(archer, bones, archer.data.skills[0])
	check(view._is_moving(bones) and view._is_reeling(bones), "걷다가 맞아도 맞는 동작을 함")
	bones.cooldowns[0] = 0.1
	check(view._is_reeling(bones), "걷는 동안에는 때릴 차례가 아니므로 동작이 끊기지 않음")
	var before: Vector2 = bones.position
	view._step()
	check(bones.position != before, "맞는 동작을 해도 전투에서는 계속 걸음")
	view.free()


func test_breaks_where_it_fell() -> void:
	var view: BattleView = await _open_view()
	view.sim._add_unit(_kind(&"martin"), false, Vector2(800.0, 700.0))
	var bones: BattleUnit = _post(view, Vector2(800.0, 660.0), 1.0)
	for i: int in 60:
		view._step()
		if bones.hp <= 0.0:
			break
	var broken: Array = _breaks(view)
	check(broken.size() == 1 and broken[0]["at"].is_equal_approx(FieldSpot.of(bones.position)), "쓰러진 자리에서 부서짐")
	check(broken[0]["side"] == 0 and broken[0]["stop"] > 0.0, "마지막에 맞은 쪽을 따름")
	check(view._effects.all(func(effect: Dictionary) -> bool: return effect["type"] != &"enemy_death"), "네모가 작아지는 효과는 안 나옴")
	check(view._time_of(broken[0]) > EnemyArt.death_time(), "다 부서질 때까지 보임")
	view.free()


func test_view_does_not_change_the_battle() -> void:
	var view: BattleView = await _open_view()
	var alone: BattleSim = BattleSim.new()
	alone.setup([], SampleBattle.wave(), 1)
	for sim: BattleSim in [view.sim, alone]:
		sim._add_unit(_kind(&"theresia"), false, Vector2(800.0, 700.0))
		for i: int in 5:
			sim._add_unit(SKELETON, true, Vector2(760.0 + i * 20.0, 560.0))
	for i: int in 200:
		view._step()
		alone.step()
	var state: Callable = func(sim: BattleSim) -> Array: return sim.units.map(func(unit: BattleUnit) -> Array: return [unit.uid, unit.position, unit.hp])
	check(state.call(view.sim) == state.call(alone), "그림이 있어도 전투의 결과는 같음")
	view.free()
