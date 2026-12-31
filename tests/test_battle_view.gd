extends TestCase
## 전투 보기: 배치한 자리에서 시작하고, 배속이나 화면이 결과를 바꾸지 않는지


func _zones() -> Array[Zone]:
	var wall: Zone = Zone.new()
	wall.rect = Rect2(560.0, 960.0, 480.0, 80.0)
	var gate: Zone = Zone.new()
	gate.kind = Combat.ZoneKind.GATE
	gate.rect = Rect2(560.0, 800.0, 480.0, 80.0)
	wall.add(SampleBattle.roster().back())
	for i: int in 4:
		wall.add(SampleBattle.RANGED)
	for i: int in 6:
		gate.add(SampleBattle.MELEE)
	return [wall, gate]


func _open_view() -> BattleView:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var view: BattleView = (load("res://scenes/battlefield/battle_view.tscn") as PackedScene).instantiate()
	tree.root.add_child(view)
	return view


## 끝난 전투를 글자로 요약한다.
func _summary(sim: BattleSim) -> String:
	var lines: PackedStringArray = ["%d %s" % [sim.result, sim.keep_hp]]
	for unit: BattleUnit in sim.units:
		lines.append("%d %s %s" % [unit.uid, unit.position, unit.hp])
	return "\n".join(lines)


func test_battle_starts_where_units_were_placed() -> void:
	var zones: Array[Zone] = _zones()
	var sim: BattleSim = BattleSim.new()
	sim.setup(zones, SampleBattle.wave(), 1)
	var expected: Array[Vector2] = zones[0].spots() + zones[1].spots()
	var actual: Array = sim.units.map(func(unit: BattleUnit) -> Vector2: return unit.position)
	check(actual.size() == 11 and range(11).all(func(i: int) -> bool: return actual[i].is_equal_approx(expected[i])),
		"배치 화면의 자리와 전투의 자리가 같음")


func test_speed_and_view_do_not_change_result() -> void:
	var plain: BattleSim = BattleSim.new()
	plain.setup(_zones(), SampleBattle.wave(), 3)
	while plain.result == Combat.Result.RUNNING:
		plain.step()
	for speed: float in [1.0, 4.0]:
		var view: BattleView = await _open_view()
		view.set_process(false)
		view.start(_zones(), SampleBattle.wave(), 3)
		view.set_process(false)
		view.speed = speed
		while view.sim.result == Combat.Result.RUNNING:
			view._process(0.03)
		view._process(0.03)
		check(_summary(view.sim) == _summary(plain), "%d배속으로 봐도 계산만 한 것과 결과가 같음" % speed)
		check(view.close_button.visible and not view.result_label.text.is_empty(), "끝나면 결과와 돌아가기 버튼이 보임")
		view.free()


func test_pause_stops_battle() -> void:
	var view: BattleView = await _open_view()
	view.start(_zones(), SampleBattle.wave(), 1)
	view.set_process(false)
	view._process(0.05)
	var enemies: int = view.sim.units.size()
	var before: String = _summary(view.sim)
	var mark_time: float = view._mark_time
	view.speed = 0.0
	for i: int in 100:
		view._process(0.05)
	check(enemies == 12 and _summary(view.sim) == before, "정지하면 아무 일도 일어나지 않음")
	check(mark_time > 0.0 and view._mark_time == mark_time, "정지하면 상태 표시의 움직임도 멈춤")
	view.free()


func test_fallen_allies_stay_marked() -> void:
	var view: BattleView = await _open_view()
	view.start(_zones(), SampleBattle.wave(), 1)
	view.set_process(false)
	view._process(0.05)
	var ally: BattleUnit = view.sim.units.filter(func(unit: BattleUnit) -> bool: return not unit.is_enemy).front()
	var enemy: BattleUnit = view.sim.units.filter(func(unit: BattleUnit) -> bool: return unit.is_enemy).front()
	var spot: Vector2 = view._body_spot(ally)
	ally.hp = 0.0
	enemy.hp = 0.0
	view._process(0.05)
	var types: Array = view._effects.map(func(effect: Dictionary) -> StringName: return effect["type"])
	check(&"ally_death" in types and &"enemy_death" in types, "아군과 적의 죽음이 다른 효과로 보임")
	check(view._fallen.size() == 1 and view._fallen[0]["at"].is_equal_approx(spot), "쓰러진 아군의 자리만 표시됨")
	view.speed = 1.0
	for i: int in 40:
		view._process(0.05)
	check(view._fallen.size() >= 1 and view._fallen[0]["at"].is_equal_approx(spot), "효과가 끝난 뒤에도 표시가 남음")
	view._fallen.clear()
	for i: int in 20:
		view._fallen.append({"at": spot, "mark": view._mark_spot(spot), "size": Vector2.ONE})
	var apart: bool = true
	for i: int in 20:
		for j: int in i:
			apart = apart and view._fallen[i]["mark"].distance_to(view._fallen[j]["mark"]) >= view.fallen_gap
	check(apart, "같은 곳에서 여럿이 쓰러져도 표시가 겹치지 않음")
	view.start(_zones(), SampleBattle.wave(), 1)
	view.set_process(false)
	check(view._fallen.is_empty(), "새 전투에서는 지워짐")
	view.free()


func test_flyers_are_drawn_above_their_shadow() -> void:
	var view: BattleView = await _open_view()
	view.start(_zones(), SampleBattle.wave(), 1)
	view.speed = 0.0
	var unit: BattleUnit = view.sim.units[0]
	unit.position = Vector2(300.0, 900.0)
	unit.place = Combat.Place.AIR
	view._previous.clear()
	var body: float = view.size_of(unit.data).y / 2.0
	var lifted: Vector2 = FieldSpot.of(unit.position, view.air_height + body)
	view._lifts.clear()
	check(view._spot(unit, 1.0) == lifted and view.unit_at(lifted) == unit, "나는 유닛은 떠 있고, 떠 있는 몸을 누르면 골라짐")
	view._previous[unit.uid] = view._body_spot(unit)
	unit.place = Combat.Place.GROUND
	check(view._spot(unit, 0.0) == lifted and view._spot(unit, 1.0) == FieldSpot.of(unit.position, body), "떨어지면 땅까지 이어서 내려옴")
	view.queue_free()


func test_skill_looks_different_from_a_basic_attack() -> void:
	var view: BattleView = await _open_view()
	view.start([], SampleBattle.wave(), 1)
	view.speed = 0.0
	var data: UnitData = SampleBattle.MELEE.duplicate()
	data.mana_skill = data.skills[0].duplicate()
	data.mana_skill.display_name = "시험 스킬"
	var unit: BattleUnit = view.sim._add_unit(data, false, Vector2(800.0, 600.0))
	view.sim._add_unit(SampleBattle.MELEE, true, Vector2(800.0, 570.0))
	view._step()
	var types: Callable = func() -> Array: return view._effects.map(func(effect: Dictionary) -> StringName: return effect["type"])
	check(&"attack" in types.call() and &"skill_name" not in types.call(), "평타에는 이름이 뜨지 않음")
	unit.mana = data.mana_max
	view._step()
	check(&"skill_hit" in types.call(), "스킬에 맞은 것은 다르게 보임")
	var names: Array = view._effects.filter(func(effect: Dictionary) -> bool: return effect["type"] == &"skill_name")
	check(names.size() == 1 and names[0]["name"] == "시험 스킬" and names[0]["unit"] == unit, "쓴 유닛 위에 스킬 이름이 뜸")
	view._show_skill_name(unit, "또 다른 스킬")
	check(view._effects.back()["line"] == 1, "곁에서 함께 쓰면 이름이 위로 쌓임")
	check(view._time_of(names[0]) > view.effect_time and view.skill_time > view.effect_time, "평타보다 오래 보임")
	view.free()


func test_taunt_shows_its_reach_and_who_is_taunted() -> void:
	var view: BattleView = await _open_view()
	view.start([], SampleBattle.wave(), 1)
	view.speed = 0.0
	var data: UnitData = preload("res://data/units/bastian.tres")
	var unit: BattleUnit = view.sim._add_unit(data, false, Vector2(800.0, 600.0))
	var foe: BattleUnit = view.sim._add_unit(SampleBattle.MELEE, true, Vector2(800.0, 520.0))
	unit.mana = data.mana_max
	view._step()
	var rings: Array = view._effects.filter(func(effect: Dictionary) -> bool: return effect["type"] == &"taunt")
	check(rings.size() == 1 and rings[0]["unit"] == unit, "도발하면 유닛 둘레에 고리가 퍼짐")
	check(rings[0]["radius"] == data.mana_skill.attack_range + data.body_radius, "고리는 도발이 닿는 거리까지")
	check(StatusEffects.TAUNT in StatusMarks.marks_of(foe, 1000.0), "걸린 적에게 표시가 뜸")
	view.free()


## 쏜 유닛이 쓰러진 뒤에 화살이 맞아도, 화면이 그 step의 일을 끝까지 보여준다.
func test_arrow_of_a_fallen_archer_is_still_shown() -> void:
	var view: BattleView = await _open_view()
	view.set_process(false)
	view.start([], WaveData.new(), 1)
	view.set_process(false)
	view.sim._spawns.append({"time": 10000.0, "enemy": SampleBattle.MELEE, "order": 0})
	var archer: BattleUnit = view.sim._add_unit(SampleBattle.RANGED, false, Vector2(800.0, 700.0))
	var target: UnitData = SampleBattle.MELEE.duplicate()
	target.stats = SampleBattle.MELEE.stats.duplicate()
	target.stats.max_hp = 100000.0
	target.stats.move_speed = 0.0
	var foe: BattleUnit = view.sim._add_unit(target, true, Vector2(800.0, 340.0))
	view._step()
	check(view.sim.flying.size() == 1, "화살이 날아가는 중")
	archer.hp = 0.0
	view._step()
	check(archer not in view.sim.units, "쏜 유닛이 먼저 쓰러짐")
	view._effects.clear()
	for i: int in 20:
		if foe.hp == foe.start_hp:
			view._step()
	check(foe.hp < foe.start_hp and view._effects.any(func(effect: Dictionary) -> bool: return effect["type"] == &"attack"), "맞은 표시가 나옴")
	view.queue_free()


func test_shots_fly_and_land_after_the_shooter_falls() -> void:
	var view: BattleView = await _open_view()
	view.start([], SampleBattle.wave(), 1)
	view.speed = 0.0
	# 도트 그림이 없는 유닛. 그림이 있는 유닛의 효과는 test_hit_art.gd에서 본다
	var plain: UnitData = preload("res://data/units/long_bowman.tres").duplicate()
	plain.id = &"plain"
	var archer: BattleUnit = view.sim._add_unit(plain, false, Vector2(800.0, 900.0))
	var foe: BattleUnit = view.sim._add_unit(SampleBattle.MELEE, true, Vector2(800.0, 500.0))
	view._step()
	check(view.sim.flying.size() == 1 and view._effects.is_empty(), "쏜 순간에는 맞은 효과가 없음")
	view._step()
	var shot: Shot = view.sim.flying[0]
	var spot: Vector2 = view._shot_spot(shot)
	check(spot.y < view._shots[shot].y and spot.y > view._body_spot(foe).y, "쏜 유닛과 상대 사이를 날아감")
	archer.hp = 0.0
	var hits: Array = []
	for i: int in 20:
		view._step()
		hits = view._effects.filter(func(effect: Dictionary) -> bool: return effect["type"] == &"attack")
		if not hits.is_empty():
			break
	check(archer not in view.sim.units and hits.size() == 1, "쏜 유닛이 쓰러져도 맞은 효과가 보임")
	check(not hits.is_empty() and hits[0]["from"] == hits[0]["to"], "날아온 것은 선 없이 맞은 자리만 보임")
	view.free()


func test_shots_rise_to_a_flying_target() -> void:
	var view: BattleView = await _open_view()
	view.start([], SampleBattle.wave(), 1)
	view.speed = 0.0
	var archer: BattleUnit = view.sim._add_unit(preload("res://data/units/long_bowman.tres"), false, Vector2(800.0, 900.0))
	var foe: BattleUnit = view.sim._add_unit(SampleBattle.MELEE, true, Vector2(800.0, 500.0))
	foe.place = Combat.Place.AIR
	var shot: Shot = Shot.new(archer, foe, archer.data.skills[0], 1.0)
	check(view._shot_spot(shot) == view._body_spot(archer), "쏜 유닛의 몸에서 시작함")
	shot.position = foe.position
	check(view._shot_spot(shot) == view._body_spot(foe), "떠 있는 상대의 몸에 맞음")
	view.free()
