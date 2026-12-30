extends TestCase
## 전투 화면의 방어시설 (이슈 #248, docs/defenses.md 3번)

const BALLISTA: DefenseData = preload("res://data/defenses/ballista.tres")
const CATAPULT: DefenseData = preload("res://data/defenses/catapult.tres")
const CANNON: DefenseData = preload("res://data/defenses/cannon.tres")
const OIL: DefenseData = preload("res://data/defenses/oil.tres")
const BOWMAN: UnitData = preload("res://data/units/short_bowman.tres")
const BARRICADE: DefenseData = preload("res://data/defenses/barricade.tres")
const ARCHER: UnitData = preload("res://data/units/ranged.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")


func _open() -> BattleView:
	var view: BattleView = (load("res://scenes/battlefield/battle_view.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.set_process(false)
	return view


## 가운데 칸에 시설 하나와 병사 하나, 그 앞에 바리케이드 하나
func _start(view: BattleView, data: DefenseData, has_crew: bool = true) -> void:
	var wall: Zone = Zone.new()
	wall.rect = Rect2(Field.wall_cell_width() * 5.0, 960.0, Field.wall_cell_width(), 80.0)
	var defense: Defense = Defense.new(data)
	if has_crew:
		defense.board(ARCHER)
	wall.place_defense(defense, Vector2i.ZERO)
	wall.place(ARCHER, Vector2i(3, 0))
	var gate: Zone = Zone.new()
	gate.kind = Combat.ZoneKind.GATE
	gate.rect = Rect2(0.0, 840.0, 1600.0, 80.0)
	gate.place_defense(Defense.new(BARRICADE), Vector2i(10, 0))
	view.start([wall, gate], WaveData.new(), 1)
	view.set_process(false)
	view.sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})


func _foe(view: BattleView, up: float, side: float = 0.0) -> BattleUnit:
	var still: UnitData = SKELETON.duplicate()
	still.stats = SKELETON.stats.duplicate()
	still.stats.move_speed = 0.0
	still.stats.max_hp = 5000.0
	return view.sim._add_unit(still, true, view.sim.defenses[0].position + Vector2(side, -up))


func _run_until(view: BattleView, type: StringName) -> Dictionary:
	for i: int in 200:
		view._step()
		for effect: Dictionary in view._effects:
			if effect["type"] == type:
				return effect
	return {}


func test_every_defense_has_a_shape() -> void:
	for file: String in DirAccess.get_files_at("res://data/defenses"):
		if file.trim_suffix(".remap").ends_with(".tres"):
			var data: DefenseData = load("res://data/defenses/" + file.trim_suffix(".remap"))
			check(data.id in DefenseArt.SIZES, "%s: 그리는 크기가 있음" % data.display_name)


func test_the_crew_stands_behind_and_both_can_be_picked() -> void:
	var view: BattleView = _open()
	_start(view, BALLISTA)
	var body: BattleUnit = view.sim.defenses[0]
	var crew: BattleUnit = view.sim.crews[body.defense]
	check(view._spot(crew, 1.0).y > view._spot(body, 1.0).y, "탄 병사는 시설의 뒤쪽에 보임")
	check(view.unit_at(view._box(body, 1.0).position + Vector2(4.0, 4.0)) == body and view.unit_at(view._box(crew, 1.0).get_center()) == crew, "둘 다 눌러서 고를 수 있음")
	view.pick(body)
	var text: String = view.unit_info.label.get_parsed_text()
	check("탄 병사: %s" % ARCHER.display_name in text and "체력 200 / 200" in text and "때리는 곳" in text and "이동 속도" not in text and "온도" not in text, "시설의 체력, 탄 병사, 때리는 곳이 나옴")
	view.pick(crew)
	check("발리스타에 타고 있음" in view.unit_info.label.get_parsed_text(), "탄 병사를 누르면 어디에 탔는지 나옴")
	view.pick(view.sim.defenses[1])
	text = view.unit_info.label.get_parsed_text()
	check("바리케이드" in text and "AD" not in text and "때리는 곳" not in text and "탄 병사" not in text, "바리케이드에는 공격이 안 나옴")
	view.free()


func test_a_defense_without_a_crew_looks_idle() -> void:
	var view: BattleView = _open()
	_start(view, BALLISTA, false)
	check(not view._is_working(view.sim.defenses[0]) and view._is_working(view.sim.defenses[1]), "병사가 없는 발리스타만 멈춘 모습")
	view.pick(view.sim.defenses[0])
	check("탄 병사가 없어서 움직이지 않음" in view.unit_info.label.get_parsed_text(), "까닭이 능력치 창에 나옴")
	view.free()


func test_the_stone_flies_high_and_shows_where_it_hits() -> void:
	var view: BattleView = _open()
	_start(view, CATAPULT)
	var foe: BattleUnit = _foe(view, 500.0)
	_foe(view, 500.0, 50.0)
	var highest: float = 0.0
	var blast: Dictionary = {}
	for i: int in 200:
		view._step()
		for shot: Shot in view.sim.flying:
			if shot.shooter.defense != null:
				highest = maxf(highest, FieldSpot.of(shot.position).y - view._shot_spot(shot).y)
		var blasts: Array[Dictionary] = view._effects.filter(func(effect: Dictionary) -> bool: return effect["type"] == &"blast")
		if not blasts.is_empty():
			blast = blasts[0]
			check(blasts.size() == 1, "여럿이 맞아도 범위는 하나만 그림")
			break
	check(highest > BattleView.LOB_HEIGHT, "바위가 높이 떠서 날아감 (%.0f)" % highest)
	check(blast.get("at") == FieldSpot.of(foe.position) and blast.get("radius") == 90.0, "떨어진 자리에 맞는 범위가 보임")
	view.free()


func test_the_bolt_goes_through() -> void:
	var view: BattleView = _open()
	_start(view, BALLISTA)
	var near: BattleUnit = _foe(view, 300.0)
	var far: BattleUnit = _foe(view, 400.0)
	for i: int in 200:
		view._step()
		var hits: Array[Dictionary] = view._effects.filter(func(effect: Dictionary) -> bool: return effect["type"] == &"attack" and effect["from"] != effect["to"])
		if hits.any(func(hit: Dictionary) -> bool: return hit["from"] == view._spot(near, 1.0) and hit["to"] == view._spot(far, 1.0)):
			check(true, "앞의 적을 지나 뒤의 적까지 이어짐")
			view.free()
			return
	check(false, "앞의 적을 지나 뒤의 적까지 이어짐")
	view.free()


func test_the_board_counts_defenses() -> void:
	var view: BattleView = _open()
	_start(view, BALLISTA)
	_foe(view, 300.0)
	var barricade: BattleUnit = view.sim.defenses[1]
	barricade.damage_blocked = 70.0
	check(not _run_until(view, &"attack").is_empty(), "공격이 일어남")
	for i: int in 60:
		view._step()
	view.damage_board.show_units(view._placed, view.sim.defenses, view._posts)
	var rows: Dictionary[String, Dictionary] = {}
	for row: Dictionary in view.damage_board.rows:
		rows[row["unit"].display_name] = row
	var crew: BattleUnit = view.sim.crews[view.sim.defenses[0].defense]
	check(rows["발리스타"]["dealt"] == crew.damage_dealt and crew.damage_dealt > 0.0, "시설이 준 피해는 시설의 줄에 나옴")
	check(rows["바리케이드"]["blocked"] == 70.0, "바리케이드가 막은 피해도 나옴")
	check(rows[ARCHER.display_name]["count"] == 1, "탄 병사는 병종의 줄에 또 세지 않음")
	view.free()


func test_the_cannon_shakes_the_wall_once_per_shot() -> void:
	var view: BattleView
	# 바로 밑의 적에게는 쏜 step 안에 포탄이 닿는다
	for up: float in [400.0, 30.0]:
		view = _open()
		_start(view, CANNON)
		_foe(view, up)
		var recoil: Dictionary = _run_until(view, &"recoil")
		check(recoil.get("box") == WallArt.cell_rect(5), "%d 앞의 적에게 쏘는 순간 밑의 성벽 칸에 닳는 효과가 보임" % up)
		for i: int in 20:
			view._step()
		for type: StringName in [&"recoil", &"muzzle"]:
			check(view._effects.filter(func(effect: Dictionary) -> bool: return effect["type"] == type).size() == 1, "한 발에 한 번만: %s" % type)
		view.free()
	view = _open()
	_start(view, CATAPULT)
	_foe(view, 400.0)
	check(not _run_until(view, &"blast").is_empty() and view._effects.all(func(effect: Dictionary) -> bool: return effect["type"] != &"recoil"), "투석기는 성벽이 닳지 않음")
	view.free()


func test_the_oil_pours_where_it_hits() -> void:
	var view: BattleView = _open()
	_start(view, OIL)
	var pot: BattleUnit = view.sim.defenses[0]
	var guard: BattleUnit = view.sim.crews[pot.defense]
	check(_run_until(view, &"pour").is_empty() and not pot.has_poured, "적이 없으면 붓지 않음")
	# 도트 그림이 있는 병사로 본다
	guard.data = BOWMAN
	var frames: Dictionary[int, bool] = {}
	for i: int in 12:
		guard.target_uid = pot.uid
		guard.cooldowns[0] = guard.data.skills[0].cooldown * (1.0 - i / 12.0)
		frames[view._frame_of(guard, 1.0)] = true
	check(frames.size() > 1, "기름을 지키는 병사는 자기 무기로 싸우는 모습")
	var spot: Vector2 = Vector2(pot.position.x, view.sim._wall_front())
	for side: float in [-20.0, 20.0]:
		_foe(view, pot.position.y - spot.y, side)
	var pour: Dictionary = _run_until(view, &"pour")
	check(pour.get("at") == FieldSpot.of(spot) and pour.get("radius") == 70.0, "맞는 범위가 실제로 붓는 자리에 보임")
	check(view._effects.all(func(effect: Dictionary) -> bool: return effect["type"] != &"blast"), "범위를 두 번 그리지 않음")
	check(pot.has_poured, "부은 솥은 빈 모습")
	view.free()
