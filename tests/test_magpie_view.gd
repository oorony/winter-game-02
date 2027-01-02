extends TestCase
## 설오와 까치가 전투 화면에 보이는 모습: 까치의 길이 이어지는지, 강화 평타로 미끄러져 가는지, 쓰러지면 까치가 앉는지, 전투는 그대로인지

const SEOLO: UnitData = preload("res://data/units/seolo.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const SPOT: Vector2 = Vector2(700.0, 480.0)


func _open_view() -> BattleView:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var view: BattleView = (load("res://scenes/battlefield/battle_view.tscn") as PackedScene).instantiate()
	tree.root.add_child(view)
	view.start([], SampleBattle.wave(), 1)
	view.set_process(false)
	return view


func _hero(sim: BattleSim) -> BattleUnit:
	return sim._add_unit(SEOLO, false, SPOT)


func _foe(sim: BattleSim, offset: Vector2, hp: float) -> BattleUnit:
	var data: UnitData = SKELETON.duplicate()
	data.stats = SKELETON.stats.duplicate()
	data.stats.max_hp = hp
	data.stats.move_speed = 0.0
	data.stats.ad = 0.0
	return sim._add_unit(data, true, SPOT + offset)


## 어깨에서 떠나 적에게 꽂히고 어깨로 돌아올 때까지 자리가 튀지 않는다
func test_bird_path_is_unbroken() -> void:
	var view: BattleView = await _open_view()
	var hero: BattleUnit = _hero(view.sim)
	_foe(view.sim, Vector2(260.0, -150.0), 10.0)
	_foe(view.sim, Vector2(-240.0, 60.0), 50000.0)
	hero.mana = hero.data.mana_max
	var magpies: MagpieView = view._magpies
	var spots: PackedVector2Array = []
	var highest: float = INF
	var left: Vector2 = Vector2.ZERO
	while hero.charges == 0 or not magpies._flights.is_empty():
		view._process(1.0 / 60.0)
		if not magpies._flights.is_empty():
			if spots.is_empty():
				left = view._feet(hero, 1.0)
			spots.append(magpies._spot_at(magpies._flights[0], magpies._flights[0]["clock"]))
			highest = minf(highest, spots[-1].y)
	var feet: Vector2 = view._feet(hero, 1.0)
	check(spots[0].distance_to(left - Vector2(0.0, MagpieView.SHOULDER)) < 40.0 and spots[-1].distance_to(feet - Vector2(0.0, MagpieView.SHOULDER)) < 30.0, "어깨에서 떠나 어깨로 돌아옴 (%s, %s)" % [spots[0] - left, spots[-1] - feet])
	check(highest < feet.y - 380.0, "키의 다섯 배 높이까지 오름")
	var longest: float = 0.0
	for i: int in range(1, spots.size()):
		longest = maxf(longest, spots[i].distance_to(spots[i - 1]))
	check(longest < 75.0, "한 화면에 튀듯이 움직이지 않음 (%.0f px)" % longest)
	check(magpies._acts.get(hero.uid, {}).get("act") == &"recv", "앉으면 힘을 받음")
	view.queue_free()


## 처음에는 가파르게 떨어지고, 적 앞에서 눕듯이 휘어 들어간다. 갈수록 빠르고, 까치는 늘 가는 쪽을 본다
func test_dive_bends_along_a_curve() -> void:
	var view: BattleView = await _open_view()
	var magpies: MagpieView = view._magpies
	for way: Vector2 in [Vector2(300.0, 0.0), Vector2(-260.0, 180.0), Vector2(200.0, -240.0), Vector2.ZERO]:
		var leg: Dictionary = {"phase": Bird.Phase.DIVE, "began": 0.0, "length": 0.34, "from": SPOT, "goal": SPOT + way, "from_top": true, "lift": 0.0}
		var hit: Dictionary = leg.merged({"phase": Bird.Phase.HIT, "began": 0.34, "length": 0.05, "from": SPOT + way}, true)
		var flight: Dictionary = {"legs": [leg, hit], "lift": 0.0}
		var start: Vector2 = magpies._spot_at(flight, 0.0)
		var end: Vector2 = magpies._spot_at(flight, 0.34)
		check(start.is_equal_approx(FieldSpot.of(SPOT, MagpieView.TOP)) and end.is_equal_approx(FieldSpot.of(SPOT + way, MagpieView.BODY)), "%s: 꼭대기에서 떠나 맞는 순간 적에게 닿음" % way)
		var length: float = 0.0
		var spots: PackedVector2Array = [start]
		var is_on_curve: bool = true
		for i: int in range(1, 341):
			var place: Dictionary = magpies._place_at(flight, i / 1000.0)
			spots.append(magpies._spot_at(flight, i / 1000.0))
			length += spots[-1].distance_to(spots[-2])
			if way != Vector2.ZERO:
				var s: float = place["ground"].distance_to(FieldSpot.of(SPOT)) / way.length()
				is_on_curve = is_on_curve and absf(place["height"] - lerpf(MagpieView.BODY, MagpieView.TOP, pow(1.0 - s, 2.0))) < 0.5
		check(is_on_curve, "%s: 높이가 땅에서 간 비율의 곡선을 따름" % way)
		var gone: float = 0.0
		for i: int in range(1, 171):
			gone += spots[i].distance_to(spots[i - 1])
		check_near(gone / length, pow(0.5, 1.9), 0.01, "%s: 갈수록 빨라짐" % way)
		var last: Vector2 = magpies._heading(flight, 0.34)
		if way != Vector2.ZERO:
			check(absf(magpies._heading(flight, 0.05).angle_to(Vector2.DOWN)) < 0.6 and absf(last.angle_to(way)) < 0.25, "%s: 적 앞에서는 땅을 스치는 쪽을 봄 %s" % [way, last])
		check(magpies._heading(flight, 0.38).is_equal_approx(last), "%s: 꽂혀서 멈춘 동안에도 보던 쪽 그대로" % way)
	view.queue_free()


func test_spike_follows_the_curve() -> void:
	var view: BattleView = await _open_view()
	var hero: BattleUnit = _hero(view.sim)
	_foe(view.sim, Vector2(300.0, 0.0), 50000.0)
	hero.mana = hero.data.mana_max
	while view._magpies._spikes.is_empty():
		view._process(1.0 / 60.0)
	var hit: Dictionary = view._magpies._flights[0]["legs"][-1]
	var way: Vector2 = view._magpies._spikes[0]["way"]
	check(hit["phase"] == Bird.Phase.HIT and absf(way.angle_to(hit["goal"] - hero.position)) < 0.25, "꿰뚫는 선도 스쳐 들어온 쪽을 따름 %s" % way)
	view.queue_free()


## 전투에서는 한 번에 돌아가지만, 화면에서는 치기 전의 자리에서 미끄러져 간다
func test_charged_attack_slides_over() -> void:
	var view: BattleView = await _open_view()
	var hero: BattleUnit = _hero(view.sim)
	_foe(view.sim, Vector2(60.0, 0.0), 50000.0)
	hero.charges = 1
	var stood: Vector2 = view._feet(hero, 1.0)
	while hero.charges == 1:
		view._process(1.0 / 60.0)
	check(hero.position.distance_to(SPOT) > 80.0 and view._feet(hero, view._ratio()).distance_to(stood) < 12.0, "막 쳤을 때는 치기 전의 자리")
	var last: Vector2 = view._feet(hero, view._ratio())
	var longest: float = 0.0
	for i: int in 50:
		view._process(1.0 / 60.0)
		var now: Vector2 = view._feet(hero, view._ratio())
		longest = maxf(longest, now.distance_to(last))
		last = now
	check(longest < 14.0 and last.distance_to(view._feet(hero, 1.0)) < 1.0, "끊기지 않고 전투의 자리에 닿음 (%.0f px)" % longest)
	view.queue_free()


func test_bird_stays_beside_the_fallen() -> void:
	var view: BattleView = await _open_view()
	var hero: BattleUnit = _hero(view.sim)
	_foe(view.sim, Vector2(60.0, 0.0), 50000.0)
	view._process(0.06)
	hero.hp = 0.0
	for i: int in 60:
		view._process(1.0 / 60.0)
	check(view._fallen.size() == 1 and view._fallen[0].has("mourn"), "몸이 남음")
	check(view._fallen[0]["mourn"]["bird_age"] < view._magpies._landing_time(), "까치가 돌고 있음")
	for i: int in 1200:
		view._process(1.0 / 60.0)
	check(view._fallen.size() == 1 and view._fallen[0]["mourn"]["bird_age"] > view._magpies._landing_time(), "오래 지나도 곁에 앉아 있음")
	view.queue_free()


## 다 그리면서 싸워도 결과가 화면 없이 계산한 것과 같다
func test_view_does_not_change_the_battle() -> void:
	var view: BattleView = await _open_view()
	var alone: BattleSim = BattleSim.new()
	alone.setup([], SampleBattle.wave(), 1)
	for sim: BattleSim in [view.sim, alone]:
		_hero(sim).mana = 90.0
		for i: int in 6:
			_foe(sim, Vector2(-120.0 + 50.0 * i, -60.0), 60.0 + 90.0 * i)
	for i: int in 400:
		view._step()
		view._magpies.advance(BattleSim.TICK, 0.5)
		alone.step()
	check(view.sim.units.size() == alone.units.size() and range(alone.units.size()).all(func(i: int) -> bool: return view.sim.units[i].hp == alone.units[i].hp and view.sim.units[i].position == alone.units[i].position), "체력과 자리가 모두 같음")
	view.queue_free()
