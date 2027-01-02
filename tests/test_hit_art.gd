extends TestCase
## 때리는 쪽의 타격감: 그림과 표가 맞는지, 맞는 장에서 잠깐 멈추는지, 공격 간격은 그대로인지, 효과가 맞은 자리에 때린 쪽대로 나오는지

const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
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


## 움직이지 않고 쓰러지지 않는 골렘
func _post(view: BattleView, spot: Vector2) -> BattleUnit:
	var golem: UnitData = GOLEM.duplicate()
	golem.stats = GOLEM.stats.duplicate()
	golem.stats.max_hp = 100000.0
	golem.stats.move_speed = 0.0
	return view.sim._add_unit(golem, true, spot)


func _effects_of(view: BattleView, type: StringName) -> Array:
	return view._effects.filter(func(effect: Dictionary) -> bool: return effect["type"] == type)


func test_pictures_match_the_table() -> void:
	var table: Dictionary = HitArt.SHEET.data
	# 바스티안은 맞은 자리 그림 대신 방패의 불꽃을 쓴다
	check(table["units"].keys().size() + EliteArt.OWN_SHEETS.size() == HitArt.PICTURES.size() + 2 and HitArt.has(&"bastian") and HitArt.has(&"apothecary"), "그림과 표의 유닛 수가 같음")
	for id: StringName in HitArt.PICTURES:
		var facts: Dictionary = HitArt._facts(id)
		var unit: UnitData = _kind(id)
		var kinds: int = facts["stop"].size() + int(facts.has("strong"))
		var is_shooter: bool = unit.skills[0].flight_speed > 0.0
		check(HitArt.PICTURES[id].get_size() == Vector2(table["frames"], WAYS * kinds * (2 if is_shooter else 1)) * table["cell"], "%s: 칸과 줄이 표와 같음" % id)
		check(facts["lean"].all(func(lean: float) -> bool: return (lean < 0.0) == is_shooter), "%s: 쏘는 유닛만 뒤로 밀림" % id)
		check(facts["stop"].size() == (EliteArt._facts(id)["swings"].size() if EliteArt.has(unit) else 1), "%s: 공격의 수가 그림과 같음" % id)
		if is_shooter and SoldierArt.has(unit):
			check(facts["muzzle"].size() == WAYS, "%s: 활의 자리가 여덟 쪽 모두 있음" % id)
	for kind: StringName in HitArt.GROUNDS:
		if kind == &"miner_crack":
			var crack: Dictionary = HitArt._facts(&"miner")["crack"]
			check(HitArt.GROUNDS[kind].get_size() == Vector2(crack["count"], 1.0) * crack["cell"] and crack["cell"] == table["ground"]["cell"] and crack["foot"] == table["ground"]["foot"] and crack["count"] == table["ground"]["crack"], "광부의 금은 다른 금과 칸이 같음")
			continue
		check(HitArt.GROUNDS[kind].get_width() == table["ground"][kind] * table["ground"]["cell"], "%s: 땅의 그림도 표와 같음" % kind)


func test_held_keeps_the_pace() -> void:
	check(HitArt.held(1.2, 1.2, 0.1) == 1.2 and HitArt.held(1.11, 1.2, 0.1) == 1.2, "멈추는 동안은 막 때린 때와 같음")
	check(is_equal_approx(HitArt.held(1.1, 1.2, 0.1), 1.2) and is_zero_approx(HitArt.held(0.0, 1.2, 0.1)), "멈춤이 끝나면 이어지고, 다음 공격의 때는 그대로")
	check(HitArt.held(0.13, 0.2, 0.13) < 0.2, "공격이 아주 빠르면 덜 멈춤")
	var before: float = 1.2
	for i: int in 120:
		var now: float = HitArt.held(1.2 - i * 0.01, 1.2, 0.13)
		check(now <= before, "그림이 거꾸로 가지 않음")
		before = now


func test_ways() -> void:
	for way: int in WAYS:
		check(HitArt.way_of(Vector2.DOWN.rotated(way * PI / 4.0 + 0.3)) == way, "가장 가까운 쪽 %d" % way)


func test_axe_stops_and_marks_the_target() -> void:
	var view: BattleView = await _open_view()
	var queen: BattleUnit = view.sim._add_unit(_kind(&"theresia"), false, Vector2(800.0, 700.0))
	var foe: BattleUnit = _post(view, Vector2(800.0, 640.0))
	var turns: Array[int] = []
	for i: int in 200:
		var blows: int = view._blows.get(queen.uid, 0)
		view._effects.clear()
		view._leans.clear()
		view._step()
		if view._blows.get(queen.uid, 0) == blows:
			continue
		var hits: Array = _effects_of(view, &"hit")
		check(hits.size() == 1 and hits[0]["at"].is_equal_approx(view._spot(foe, 1.0)) and hits[0]["way"] == SoldierArt.Way.N, "맞은 자리에, 때린 쪽의 효과가 하나 나옴")
		check(not _effects_of(view, &"attack").any(func(effect: Dictionary) -> bool: return effect["to"] == hits[0]["at"]) and _effects_of(view, &"dust").size() == 1, "흰 동그라미 대신 나오고, 발밑에 먼지가 남")
		turns.append(hits[0]["block"])
		check(_effects_of(view, &"crack").size() == hits[0]["block"], "내려찍을 때만 땅이 갈라짐")
		var frame: int = view._frame_of(queen, 0.0)
		check(view._frame_of(queen, 0.99) == frame and view._lean_of(queen).y < 0.0, "맞는 장에 멈추고 몸이 앞으로 실림")
		view.speed = 1.0
		view._leans[queen.uid]["age"] = 0.13 + BattleView.LEAN_BACK
		check(view._lean_of(queen).is_zero_approx(), "제자리로 돌아옴")
	check(turns.slice(0, 4) == [0, 1, 0, 1], "올려 베기와 내려 베기의 효과가 번갈아 나옴 %s" % [turns])
	view.free()


func test_bow_shows_release_then_hit() -> void:
	for id: StringName in [&"long_bowman", &"edwin"]:
		var view: BattleView = await _open_view()
		var archer: BattleUnit = view.sim._add_unit(_kind(id), false, Vector2(800.0, 700.0))
		var foe: BattleUnit = _post(view, Vector2(1000.0, 700.0))
		for i: int in 40:
			view._step()
			if not view.sim.flying.is_empty():
				break
		var rings: Array = _effects_of(view, &"hit")
		check(rings.size() == 1 and rings[0]["block"] == HitArt.release_block(id, 0) and rings[0]["at"].x > view._body_spot(archer).x, "%s: 쏘는 순간 활 앞에 고리" % id)
		check(view._lean_of(archer).x < 0.0, "%s: 몸이 뒤로 밀림" % id)
		view._effects.clear()
		view._leans.clear()
		for i: int in 40:
			view._step()
			if foe.hp < foe.start_hp:
				break
		var hits: Array = _effects_of(view, &"hit").filter(func(effect: Dictionary) -> bool: return effect["block"] == 0)
		check(hits.size() == 1 and hits[0]["way"] == SoldierArt.Way.E and hits[0]["at"].is_equal_approx(view._spot(foe, 1.0)), "%s: 화살이 닿은 자리에 날아온 쪽대로" % id)
		check(archer.uid not in view._leans, "%s: 맞을 때는 몸이 움직이지 않음" % id)
		view.free()


func test_effects_fade_out() -> void:
	var view: BattleView = await _open_view()
	view.sim._add_unit(_kind(&"crusher"), false, Vector2(800.0, 700.0))
	var foe: BattleUnit = _post(view, Vector2(800.0, 655.0))
	for i: int in 60:
		view._step()
		if not _effects_of(view, &"crack").is_empty():
			break
	check(_effects_of(view, &"crack").size() == 1 and _effects_of(view, &"burst").size() == 1, "망치도 땅을 울림")
	check(_effects_of(view, &"hit")[0]["at"].is_equal_approx(view._feet(foe, 1.0) - Vector2(0.0, HitArt.height_above_feet(&"crusher"))) and HitArt.height_above_feet(&"theresia") < 0.0, "망치의 충격은 상대의 발밑에 맞춤")
	view.sim.units.clear()
	view.speed = 1.0
	for i: int in 12:
		view._process(0.1)
	check(view._leans.is_empty() and _effects_of(view, &"crack").is_empty() and _effects_of(view, &"hit").is_empty(), "모두 사라짐")
	view.free()
