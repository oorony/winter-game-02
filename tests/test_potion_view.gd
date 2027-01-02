extends TestCase
## 약제사의 물약: 그림과 표가 맞는지, 손을 떠나는 순간이 전투와 맞는지, 터짐과 웅덩이와 치료 표시가 나오는지, 전투는 그대로인지

const CONSTANT: UnitData = preload("res://data/units/apothecary.tres")
const SLASHER: UnitData = preload("res://data/units/slasher.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const SPOT: Vector2 = Vector2(800.0, 560.0)


func _open_view() -> BattleView:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var view: BattleView = (load("res://scenes/battlefield/battle_view.tscn") as PackedScene).instantiate()
	tree.root.add_child(view)
	view.start([], SampleBattle.wave(), 1)
	view.set_process(false)
	return view


## 제자리에 서 있고 쓰러지지 않는 적
func _post(sim: BattleSim, spot: Vector2) -> BattleUnit:
	var data: UnitData = SKELETON.duplicate()
	data.stats = SKELETON.stats.duplicate()
	data.stats.max_hp = 100000.0
	data.stats.move_speed = 0.0
	data.stats.ad = 0.0
	return sim._add_unit(data, true, spot)


func _hurt_ally(sim: BattleSim, spot: Vector2) -> BattleUnit:
	var ally: BattleUnit = sim._add_unit(SLASHER, false, spot)
	ally.hp *= 0.5
	return ally


func _count(view: BattleView, type: StringName) -> int:
	return view._effects.filter(func(effect: Dictionary) -> bool: return effect["type"] == type).size()


func _skill_frame(column: int) -> int:
	return 1 + int(PotionView.SHEET.data["walk"]) + EliteArt._swing_columns(PotionView.ID) + column


func test_pictures_match_the_table() -> void:
	var table: Dictionary = PotionView.SHEET.data
	var ways: int = SoldierArt.Way.size()
	check(EliteArt.PICTURES[PotionView.ID][3].get_size() == Vector2(table["skill"]["times"].size(), ways) * table["cell"], "던지는 동작의 칸과 줄")
	check(table["hand"].size() == ways and table["skill"]["hand"].size() == ways, "보는 쪽마다 손의 자리가 있음")
	check(PotionView.POTION.get_size() == Vector2(table["potion"]["ways"] * table["potion"]["cell"][0], 2 * table["potion"]["cell"][1]), "날아가는 물약")
	check(PotionView.BURST.get_size() == Vector2(table["burst"]["count"] * table["burst"]["cell"][0], 2 * table["burst"]["cell"][1]), "터짐")
	check(PotionView.HEAL.get_size() == Vector2(table["heal"]["count"] * table["heal"]["cell"][0], table["heal"]["cell"][1]), "치료 표시")
	check(PotionView.GUARD.get_size() == Vector2((table["guard"]["out"]["first"] + table["guard"]["out"]["count"]) * table["guard"]["cell"][0], table["guard"]["cell"][1]), "내구력 표시")
	for kind: PotionView.Kind in PotionView.POOLS:
		var facts: Dictionary = table["pool"][PotionView._row(kind)]
		var skill: SkillData = CONSTANT.skills[0] if kind == PotionView.Kind.PURPLE else CONSTANT.mana_skill
		check(PotionView.POOLS[kind].get_size() == Vector2(facts["count"] * table["pool"]["cell"][0], table["pool"]["cell"][1]), "웅덩이")
		check(facts["radius"] * Town.DOT == skill.radius, "웅덩이의 너비가 전투의 범위와 같음")


func test_purple_potion_leaves_the_hand_and_bursts_once() -> void:
	var view: BattleView = await _open_view()
	var thrower: BattleUnit = view.sim._add_unit(CONSTANT, false, SPOT)
	var foe: BattleUnit = _post(view.sim, SPOT + Vector2(200.0, 0.0))
	_post(view.sim, foe.position + Vector2(30.0, 0.0))
	while view.sim.flying.is_empty():
		view._step()
	var shot: Shot = view.sim.flying[0]
	var hand: Vector2 = view._feet(thrower, 1.0) + PotionView.hand_of(PotionView.Kind.PURPLE, SoldierArt.Way.E)
	check(view._launch_spot(shot).is_equal_approx(hand), "손에서 떠남")
	check(view._frame_of(thrower, 0.0) == 1 + int(PotionView.SHEET.data["walk"]) + int(PotionView.SHEET.data["swings"][0]["hit"]), "손에서 물약이 사라지는 장")
	check(view._frame_of(thrower, 0.0) != view._frame_of(thrower, 1.0) and view._shot_spot(shot).y < hand.lerp(view._feet(foe, 1.0), 0.5).y, "높이 솟아서 날아감")
	while _count(view, &"potion_burst") == 0:
		view._step()
	check(_count(view, &"potion_burst") == 1 and _count(view, &"pool") == 1, "둘을 맞혀도 한 번만 터짐")
	check(_count(view, &"hit") == 0 and _count(view, &"clang") == 0, "칼이나 방패의 맞은 자리는 나오지 않음")
	var burst: Dictionary = view._effects.filter(func(effect: Dictionary) -> bool: return effect["type"] == &"potion_burst")[0]
	check(burst["kind"] == PotionView.Kind.PURPLE and burst["at"].is_equal_approx(view._feet(foe, 1.0)), "노린 적의 발밑에서 터짐")
	check(foe.uid in view._blows_taken, "맞은 적은 멈칫함")
	view.free()


func test_green_potion_follows_the_battle() -> void:
	var view: BattleView = await _open_view()
	var thrower: BattleUnit = view.sim._add_unit(CONSTANT, false, SPOT)
	var ally: BattleUnit = _hurt_ally(view.sim, SPOT + Vector2(-200.0, 0.0))
	thrower.mana = CONSTANT.mana_max
	var seen: Dictionary[int, bool] = {}
	var released: int = -1
	for i: int in 33:
		view._step()
		for part: int in 10:
			seen[view._frame_of(thrower, part / 10.0) - _skill_frame(0)] = true
		if released < 0 and not view._potions._flying.is_empty():
			released = view._frame_of(thrower, 0.0) - _skill_frame(0)
			var flight: Dictionary = view._potions._flying.values()[0]
			check(flight["from"].is_equal_approx(view._feet(thrower, 1.0) + PotionView.hand_of(PotionView.Kind.GREEN, SoldierArt.Way.W)), "노린 아군을 보고 손에서 던짐")
			check(flight["to"].is_equal_approx(view._feet(ally, 1.0)), "아군의 발밑으로 감")
	check(released == int(PotionView.SHEET.data["skill"]["release"]), "손에서 물약이 사라지는 장에 떠남 (%d)" % released)
	var count: int = PotionView.SHEET.data["skill"]["times"].size()
	check(range(count).all(func(column: int) -> bool: return seen.has(column)), "던지는 동작의 모든 장이 보임")
	check(ally.uid in view._potions._cures and _count(view, &"pool") == 1, "터지면 웅덩이가 고이고, 맞은 아군에게 표시가 붙음")
	check(thrower.uid not in view._potions._cures, "범위 밖의 아군에게는 없음")
	view.free()


func test_throw_in_place_on_the_wall() -> void:
	var view: BattleView = await _open_view()
	var at: Vector2 = Vector2(800.0, Field.WALL_Y)
	view._potions.burst(at, Combat.Place.WALL)
	var pool: Dictionary = view._effects.filter(func(effect: Dictionary) -> bool: return effect["type"] == &"pool")[0]
	check(pool["layer"] == BattleView.Layer.ON_WALL and pool["at"] == FieldSpot.of(at, FieldSpot.WALL_LIFT), "성벽 위에서 터지면 성벽 위에 고임")
	view.free()


func test_marks_stay_until_the_cure_ends() -> void:
	var view: BattleView = await _open_view()
	var ally: BattleUnit = _hurt_ally(view.sim, SPOT)
	view._known[ally.uid] = ally
	ally.cure = CONSTANT.mana_skill.cure
	ally.effects[StatusEffects.CURE] = 4.0
	view._potions.cure(ally)
	view._potions.advance(1.0)
	view._potions.cure(ally)
	check(view._potions._cures[ally.uid]["age"] == 1.0, "또 맞아도 표시가 처음부터 다시 나오지 않음")
	ally.effects.erase(StatusEffects.CURE)
	view._potions.advance(0.01)
	check(view._potions._cures[ally.uid]["out"] == 0.0, "다 나으면 방패가 옅어지기 시작함")
	view._potions.advance(1.0)
	check(view._potions._cures.is_empty(), "그리고 사라짐")
	var guard: Dictionary = PotionView.SHEET.data["guard"]
	check(PotionView.guard_frame(0.0, -1.0) == 0 and PotionView.guard_frame(0.161, -1.0) == guard["loop"]["first"] and PotionView.guard_frame(1.57, -1.0) == guard["loop"]["first"], "생긴 뒤에는 가운데를 되풀이함")
	check(PotionView.guard_frame(3.0, 0.0) == guard["out"]["first"] and PotionView.guard_frame(3.0, 9.0) == guard["out"]["first"] + guard["out"]["count"] - 1, "사라지는 장")
	view.free()


func test_arc_and_times() -> void:
	var far: Vector2 = PotionView.spot_at(PotionView.Kind.GREEN, Vector2.ZERO, Vector2(300.0, 0.0), 0.5)
	var near: Vector2 = PotionView.spot_at(PotionView.Kind.GREEN, Vector2.ZERO, Vector2(50.0, 0.0), 0.5)
	check_near(far.y, -68.0, 0.1, "멀리 던지면 34도트 솟음")
	check(near.y < 0.0 and near.y > far.y, "가까이 던지면 낮게 남")
	check(PotionView.spot_at(PotionView.Kind.GREEN, Vector2.ZERO, Vector2(50.0, 9.0), 1.0).is_equal_approx(Vector2(50.0, 9.0)), "던진 곳에 떨어짐")
	check_near(PotionView.pool_time(PotionView.Kind.PURPLE), 1.39, 0.001, "보라 웅덩이는 1.35초")
	check_near(PotionView.pool_time(PotionView.Kind.GREEN), 0.99, 0.001, "초록 웅덩이는 0.95초")
