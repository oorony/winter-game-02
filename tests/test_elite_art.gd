extends TestCase
## 정예의 도트 그림 (이슈 #307): 그림과 표가 맞는지, 때리는 순간에 맞는 장이 나오는지, 공격을 번갈아 쓰는지

const KINDS: Array[StringName] = [&"theresia", &"nicole", &"edwin", &"martin", &"seolo", &"peter", &"miner", &"bastian", &"apothecary"]
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")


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


## 공격 파일의 장 번호를 그리는 장 번호로
func _frame(id: StringName, column: int) -> int:
	return 1 + int(EliteArt._facts(id)["walk"]) + column


func test_pictures_match_the_table() -> void:
	for id: StringName in KINDS:
		var facts: Dictionary = EliteArt._facts(id)
		var columns: Array = [1, int(facts["walk"]), facts["swings"].reduce(func(sum: int, swing: Dictionary) -> int: return sum + swing["times"].size(), 0)]
		for i: int in 3:
			var picture: Texture2D = EliteArt.PICTURES[id][i]
			check(picture.get_size() == Vector2(columns[i], SoldierArt.Way.size()) * 120.0 and facts["picture"] in picture.resource_path, "%s: %d번째 파일의 칸과 줄이 표와 같음" % [id, i])
		check(EliteArt.has(_kind(id)) and not SoldierArt.has(_kind(id)), "%s: 정예의 그림이 있음" % id)
	check(EliteArt.SHEET.data["ways"] == Array(SoldierArt.Way.keys()), "줄의 순서가 병사와 같음")
	check(not EliteArt.has(_kind(&"boris")) and not EliteArt.has(_kind(&"slasher")), "그림이 없는 정예와 병사는 아님")
	for id: StringName in [&"nicole", &"edwin", &"martin"]:
		var strong: Texture2D = EliteArt.PICTURES[id][3]
		check(strong.get_size() == Vector2(EliteArt._facts(id)["strong"]["times"].size(), 8) * 120.0, "%s: 스킬의 그림과 표도 맞음" % id)
	var beam: Dictionary = EliteArt._facts(&"martin")["strong"]["beam"]
	check(EliteArt.BEAMS[&"martin"].get_size() == Vector2(beam["count"], 8) * beam["cell"], "창의 기운도 그림과 표가 맞음")
	check(beam["first"] == EliteArt._facts(&"martin")["strong"]["hit"] and EliteArt.beam_column(&"martin", beam["first"]) == 0, "기운은 맞는 장부터 나옴")
	check(EliteArt.beam_column(&"martin", beam["first"] - 1) == -1 and EliteArt.beam_column(&"martin", beam["first"] + beam["count"]) == -1 and EliteArt.beam_column(&"nicole", 0) == -1, "그 밖의 장과 기운이 없는 정예에게는 안 나옴")


func test_blow_lands_on_the_hitting_frame() -> void:
	for id: StringName in KINDS:
		var swings: Array = EliteArt._facts(id)["swings"]
		var cooldown: float = _kind(id).skills[0].cooldown
		var seen: Dictionary[int, bool] = {}
		for blows: int in range(1, swings.size() + 1):
			var struck: Dictionary = swings[blows - 1]
			var coming: Dictionary = swings[blows % swings.size()]
			check(EliteArt.attack_frame(id, cooldown, cooldown, blows) == _frame(id, struck["hit"]), "%s: 막 때렸을 때 맞는 장" % id)
			check(EliteArt.attack_frame(id, 0.001, cooldown, blows) == _frame(id, coming["hit"] - 1), "%s: 때리기 바로 앞은 다음 공격의 맞는 장의 앞 장" % id)
			check(EliteArt.is_winding_up(id, 0.001, cooldown, blows) and not EliteArt.is_winding_up(id, cooldown, cooldown, blows), "%s: 드는 중과 때린 뒤를 가림" % id)
			for i: int in 600:
				seen[EliteArt.attack_frame(id, cooldown * (600 - i) / 600.0, cooldown, blows)] = true
		check(seen.size() == EliteArt.PICTURES[id][2].get_width() / 120, "%s: 모든 장이 한 번씩은 나옴" % id)


func test_theresia_takes_turns_in_battle() -> void:
	var view: BattleView = await _open_view()
	var queen: BattleUnit = view.sim._add_unit(_kind(&"theresia"), false, Vector2(800.0, 700.0))
	var golem: UnitData = GOLEM.duplicate()
	golem.stats = GOLEM.stats.duplicate()
	golem.stats.max_hp = 100000.0
	golem.stats.move_speed = 0.0
	view.sim._add_unit(golem, true, Vector2(800.0, 640.0))
	var hits: Array[int] = []
	var blows: int = 0
	for i: int in 200:
		view._step()
		if view._blows.get(queen.uid, 0) > blows:
			blows += 1
			hits.append(view._frame_of(queen, 0.0))
	var turns: Array = EliteArt._facts(&"theresia")["swings"].map(func(swing: Dictionary) -> int: return _frame(&"theresia", swing["hit"]))
	check(turns.size() == 2 and hits.slice(0, 4) == turns + turns, "때릴 때마다 올려 베기와 내려 베기를 번갈아 씀 %s" % [hits.slice(0, 4)])
	check(view.size_of(queen.data) == Vector2(32.0, 82.0) and view.unit_at(view._feet(queen, 1.0) - Vector2(0.0, 70.0)) == queen, "머리를 눌러도 골라짐")
	check(view._feet(queen, 1.0).is_equal_approx(FieldSpot.of(queen.position)), "발이 전투의 자리에 옴")
	view.free()


func test_theresia_matches_the_plan() -> void:
	var queen: UnitData = _kind(&"theresia")
	check(queen.grade == Combat.Grade.HERO and queen.mana_skill == null and queen.skills.size() == 1, "영웅이고 평타만 침")
	check([queen.stats.max_hp, queen.stats.ad, queen.stats.armor, queen.skills[0].cooldown] == [750.0, 115.0, 25.0, 1.2], "이슈에 적힌 능력치")
	check(queen.skills[0].phys_type == Combat.PhysType.BLUNT, "타격")


func test_nicole_aims_and_fires_twice() -> void:
	var view: BattleView = await _open_view()
	var nicole: BattleUnit = view.sim._add_unit(_kind(&"nicole"), false, Vector2(800.0, 700.0))
	nicole.mana = nicole.data.mana_max
	var golem: UnitData = GOLEM.duplicate()
	golem.stats = GOLEM.stats.duplicate()
	golem.stats.max_hp = 100000.0
	golem.stats.move_speed = 0.0
	view.sim._add_unit(golem, true, Vector2(800.0, 480.0))
	var strong: Dictionary = EliteArt._facts(&"nicole")["strong"]
	var first: int = _frame(&"nicole", EliteArt._swing_columns(&"nicole"))
	var seen: Dictionary[int, bool] = {}
	var fired: Array[int] = []
	var shots: int = 0
	for i: int in 39:
		view._step()
		# 한 step보다 짧은 장도 있어서 화면이 그리는 것처럼 step 사이를 나눠 본다
		for part: int in 10:
			seen[view._frame_of(nicole, part / 10.0) - first] = true
		if view.sim.flying.size() > shots:
			fired.append(view._frame_of(nicole, 0.0) - first)
		shots = view.sim.flying.size()
	check(fired == [int(strong["hit"]), int(strong["hit"])], "두 발 모두 쏘는 장에서 나감 %s" % [fired])
	seen.sort()
	check(seen.keys() == range(strong["times"].size()), "조준부터 마무리까지 강한 사격의 모든 장이 보임 %s" % [seen.keys()])
	for i: int in 4:
		view._step()
	check(view._frame_of(nicole, 1.0) < first, "다음 평타부터는 보통 그림")
	view.free()


func test_arrows_leave_from_the_bow() -> void:
	for id: StringName in EliteArt.ARROWS:
		var arrow: Dictionary = EliteArt.SHEET.data["arrow"]
		check(EliteArt.ARROWS[id].get_size() == Vector2(arrow["ways"], 2.0) * arrow["cell"], "%s: 화살 그림의 칸과 줄이 표와 같음" % id)
		var view: BattleView = await _open_view()
		var unit: BattleUnit = view.sim._add_unit(_kind(id), false, Vector2(800.0, 700.0))
		var golem: UnitData = GOLEM.duplicate()
		golem.stats = GOLEM.stats.duplicate()
		golem.stats.move_speed = 0.0
		var foe: BattleUnit = view.sim._add_unit(golem, true, Vector2(1000.0, 700.0))
		for i: int in 40:
			view._step()
			if not view.sim.flying.is_empty():
				break
		var shot: Shot = view.sim.flying[0]
		var bow: Vector2 = view._feet(unit, 1.0) + EliteArt.muzzle_of(id, SoldierArt.Way.E, false)
		check(view._launch_spot(shot).is_equal_approx(bow) and bow.x > view._body_spot(unit).x, "%s: 활이 있는 곳에서 떠남" % id)
		view._ways[unit.uid] = SoldierArt.Way.W
		view._step()
		check(view._launch_spot(shot).is_equal_approx(bow), "%s: 쏜 뒤에 돌아서도 떠난 곳은 그대로" % id)
		shot.position = foe.position
		check(view._shot_spot(shot).is_equal_approx(view._body_spot(foe)), "%s: 상대의 몸에 맞음" % id)
		view.free()


func test_skills_play_their_own_pictures() -> void:
	for id: StringName in [&"edwin", &"martin"]:
		var view: BattleView = await _open_view()
		var unit: BattleUnit = view.sim._add_unit(_kind(id), false, Vector2(800.0, 700.0))
		var golem: UnitData = GOLEM.duplicate()
		golem.stats = GOLEM.stats.duplicate()
		golem.stats.max_hp = 100000.0
		golem.stats.move_speed = 0.0
		var foe: BattleUnit = view.sim._add_unit(golem, true, Vector2(800.0, 700.0))
		var skill: SkillData = unit.data.mana_skill
		foe.position.y -= unit.data.body_radius + golem.body_radius + skill.attack_range * 0.9
		unit.mana = unit.data.mana_max
		var strong: Dictionary = EliteArt._facts(id)["strong"]
		var first: int = _frame(id, EliteArt._swing_columns(id))
		var seen: Dictionary[int, bool] = {}
		var struck: int = -1
		for i: int in roundi(skill.cooldown / BattleSim.TICK):
			var left: int = unit.shots_left
			view._step()
			for part: int in 10:
				seen[view._frame_of(unit, part / 10.0) - first] = true
			if left == 1 and unit.shots_left == 0:
				struck = view._frame_of(unit, 0.0) - first
		check(struck == strong["hit"], "%s: 맞는 장에서 침 (%d)" % [id, struck])
		seen.sort()
		check(seen.keys() == range(strong["times"].size()), "%s: 스킬의 모든 장이 차례로 보임 %s" % [id, seen.keys()])
		view.free()
