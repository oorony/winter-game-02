extends TestCase
## 골렘의 도트 그림: 그림과 표가 맞는지, 걸음과 먼지가 전투와 맞는지, 양손을 번갈아 치는지, 맞으면 돌만 튀는지, 쓰지 않을 때 그림을 놓는지

const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
const SLASHER: UnitData = preload("res://data/units/slasher.tres")
const WAYS: int = 8


func _open_view() -> BattleView:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var view: BattleView = (load("res://scenes/battlefield/battle_view.tscn") as PackedScene).instantiate()
	tree.root.add_child(view)
	view.start([], SampleBattle.wave(), 1)
	view.set_process(false)
	return view


func _shown(view: BattleView, picture: String) -> Array:
	return view._effects.filter(func(effect: Dictionary) -> bool: return effect.get("picture") == picture)


func test_pictures_match_the_table() -> void:
	var view: BattleView = await _open_view()
	var table: Dictionary = GolemView.SHEET.data
	var cell: Vector2 = GolemView._pair(table["cell"])
	check(table["ways"] == Array(SoldierArt.Way.keys()), "줄의 순서가 병사와 같음")
	var sizes: Dictionary[String, Vector2] = {
		"stand": Vector2(1, WAYS) * cell, "walk": Vector2(table["walk"]["count"], WAYS) * cell, "death": Vector2(table["death"]["times"].size(), 3 * WAYS) * cell,
		"attack_right": Vector2(table["attack"]["times"].size(), WAYS) * cell, "attack_left": Vector2(table["attack"]["times"].size(), WAYS) * cell,
	}
	var rows: Dictionary[String, int] = {"step": 2 * WAYS, "blow": 2 * WAYS, "blow_ground": 2, "blow_brace": 2, "chip": WAYS, "fall": 1}
	for title: String in rows:
		sizes[title] = Vector2(table[title]["times"].size(), rows[title]) * GolemView._pair(table[title]["cell"])
	check(sizes.size() == GolemView.PICTURES.size(), "그림마다 표가 있음")
	for title: String in sizes:
		check(view._golems._picture(title).get_size() == sizes[title], "%s의 칸과 줄" % title)
	view.free()


func test_pictures_are_loaded_only_when_needed() -> void:
	var view: BattleView = await _open_view()
	var wave: WaveData = WaveData.new()
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = GOLEM
	entry.count = 1
	wave.entries.append(entry)
	view._golems.release()
	view.start([], SampleBattle.wave(), 1)
	check(view._golems._pictures.is_empty() == not SampleBattle.wave().entries.any(func(other: WaveEntry) -> bool: return other.enemy.id == &"golem"), "골렘이 없는 전투에서는 불러오지 않음")
	view.start([], wave, 1)
	check(view._golems._pictures.size() == GolemView.PICTURES.size(), "골렘이 나오면 시작할 때 모두 불러옴")
	view._close()
	check(view._golems._pictures.is_empty(), "닫으면 놓음")
	var boss: UnitData = GOLEM.duplicate()
	boss.slot_cost *= 4
	check(GolemView.has(GOLEM) and not GolemView.has(boss), "보스는 아직 네모")
	view.free()


func test_steps_match_the_battle() -> void:
	var table: Dictionary = GolemView.SHEET.data
	check(GOLEM.behavior.step_length * 2.0 == table["walk"]["stride"] and GOLEM.behavior.step_radius == table["step"]["radius"] * Town.DOT, "두 걸음이 걷기 한 바퀴이고, 먼지가 퍼지는 곳까지 밀림")
	check(GolemView.walk_frame(42.0) == table["walk"]["steps"]["left"] and GolemView.walk_frame(84.0) == table["walk"]["steps"]["right"], "디디는 장이 전투의 순간과 같음")
	var view: BattleView = await _open_view()
	var golem: BattleUnit = view.sim._add_unit(GOLEM, true, Vector2(800.0, 300.0))
	while golem.trodden < 42.0:
		view._step()
	var dust: Array = _shown(view, "step")
	check(dust.size() == 1 and dust[0]["cell"] == Vector2(0.0, WAYS + SoldierArt.Way.S) and dust[0]["is_under"], "왼손을 디디면 왼손의 먼지가 몸 아래에 남")
	check(view._golems.frame_of(golem, 1.0) == ["walk", 30], "그때 왼손을 디디는 장")
	view.free()


func test_hands_take_turns_at_the_wall() -> void:
	var view: BattleView = await _open_view()
	var golem: BattleUnit = view.sim._add_unit(GOLEM, true, Vector2(800.0, 970.0))
	var hands: Array[String] = []
	var seen: Dictionary[Array, bool] = {}
	for i: int in 250:
		var before: int = view._golems._blows.get(golem.uid, 0)
		view._step()
		for part: int in 10:
			seen[view._golems.frame_of(golem, part / 10.0)] = true
		if view._golems._blows.get(golem.uid, 0) > before:
			var frame: Array = view._golems.frame_of(golem, 0.0)
			hands.append(frame[0])
			check(frame[1] == int(GolemView.SHEET.data["attack"]["hit"]), "치는 순간이 맞는 장")
	check(hands.slice(0, 4) == ["attack_right", "attack_left", "attack_right", "attack_left"], "오른손과 왼손을 번갈아 침 %s" % [hands])
	check(seen.keys().filter(func(frame: Array) -> bool: return frame[0] == "attack_left").size() == GolemView.SHEET.data["attack"]["times"].size(), "왼손의 모든 장이 보임")
	check(_shown(view, "blow").size() == hands.size() and _shown(view, "blow_ground").size() == hands.size() and _shown(view, "blow_brace").size() == hands.size(), "칠 때마다 돌가루와 갈라진 땅이 나옴")
	view.free()


func test_only_chips_fly_when_hit() -> void:
	var view: BattleView = await _open_view()
	var golem: BattleUnit = view.sim._add_unit(GOLEM, true, Vector2(800.0, 300.0))
	var ally: BattleUnit = view.sim._add_unit(SLASHER, false, Vector2(800.0, 400.0))
	view._ways[golem.uid] = SoldierArt.Way.S
	view._take_blow(ally, golem, SLASHER.skills[0])
	view._take_blow(ally, golem, SLASHER.skills[0])
	check(_shown(view, "chip").size() == 1, "한꺼번에 맞아도 한 번만 튐")
	check(golem.uid not in view._hurts and golem.uid not in view._blows_taken, "맞는 동작은 없음")
	check(view._golems._sides[golem.uid] == 0, "앞에서 맞음")
	view._golems.advance(GolemView.CHIP_GAP)
	view._take_blow(ally, golem, SLASHER.skills[0])
	check(_shown(view, "chip").size() == 2, "조금 지나면 또 튐")
	view._golems.fall(golem)
	var body: Dictionary = view._effects.back()
	check(body["type"] == &"golem_death" and body["row"] == SoldierArt.Way.S and GolemView.time_of(body) > 1.6, "그 자리에 쓰러짐")
	check(GolemView.death_row(4, SoldierArt.Way.E) == WAYS + SoldierArt.Way.E and GolemView.death_row(6, SoldierArt.Way.S) == 2 * WAYS, "뒤와 왼쪽에서 맞으면 다르게 쓰러짐")
	check(view.size_of(GOLEM) == Vector2(124.0, 116.0), "누르는 곳이 그림의 크기와 같음")
	view.free()
