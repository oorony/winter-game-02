extends TestCase
## 정면 성벽이 다친 모습의 규칙

const CONFIG: BattleConfig = preload("res://data/battle.tres")


func _looks(names: Array) -> Array[StringName]:
	var looks: Array[StringName] = []
	for cell: int in Field.WALL_CELLS:
		looks.append(names[cell] if cell < names.size() else WallArt.WHOLE)
	return looks


func test_cracks_follow_the_hp_left() -> void:
	var wall: BattleWall = BattleWall.new(CONFIG)
	var third: float = CONFIG.wall_cell_hp / 3.0
	check(WallArt.look_of(wall, 0) == &"whole", "멀쩡함")
	wall.damage(0, 1.0)
	check(WallArt.look_of(wall, 0) == &"crack1", "조금만 다쳐도 1단계")
	wall.damage(0, third)
	check(WallArt.look_of(wall, 0) == &"crack2", "2/3보다 적게 남으면 2단계")
	wall.damage(0, third)
	check(WallArt.look_of(wall, 0) == &"crack3", "1/3보다 적게 남으면 3단계")
	for cell: int in [0, 1, 2]:
		wall.damage(cell, INF)
	wall.collapse()
	check(WallArt.looks_of(wall).slice(0, 4) == [&"hole", &"down", &"hole", &"whole"], "뚫리면 구멍, 세 칸이 뚫린 가운데는 무너짐")
	wall.damage(5, INF)
	check(WallArt.looks_of(wall).slice(4, 7) == [&"hole", &"hole", &"hole"], "성문은 세 칸이 같은 모습")


func test_cells_are_cut_at_whole_dots() -> void:
	var right: float = 0.0
	for cell: int in Field.WALL_CELLS:
		var box: Rect2 = WallArt.cell_box(cell)
		check(box.position.x == right and box.position == box.position.round() and box.size == box.size.round(), "%d번 칸은 앞 칸에 이어지고 도트에 맞음" % cell)
		right = box.end.x
	check(right == 800.0, "성벽 그림의 끝까지 덮음")


func test_edges_cover_only_beside_standing_cells() -> void:
	var edges: Callable = func(names: Array) -> Array: return WallArt.pieces(_looks(names)).filter(func(piece: Array) -> bool: return piece[0] == WallArt.DOWN_EDGE).map(func(piece: Array) -> float: return piece[1].position.x)
	check(edges.call([&"hole"]) == [], "무너지지 않으면 덮지 않음")
	var one: Rect2 = WallArt.cell_box(1)
	check(edges.call([&"whole", &"down", &"hole"]) == [one.position.x, one.end.x - 14.0], "양옆이 서 있으면 두 끝을 덮음")
	check(edges.call([&"whole", &"down", &"down"]) == [one.position.x, WallArt.cell_box(2).end.x - 14.0], "나란히 무너진 사이는 덮지 않음")
	check(edges.call([&"down"])[0] == 0.0, "맨 끝 칸의 바깥쪽도 덮음")


func test_pieces_never_overlap() -> void:
	var pieces: Array[Array] = WallArt.pieces(_looks([&"down", &"down", &"hole", &"down", &"crack1"]))
	var width: float = pieces.reduce(func(sum: float, piece: Array) -> float: return sum + piece[1].size.x, 0.0)
	check(width == 800.0, "겹치거나 빈 곳 없이 성벽을 한 번만 덮음")


func test_towers_break_with_the_cells_beside() -> void:
	check(WallArt.tower_suffix(_looks([&"hole", &"crack3"]), 0) == "", "구멍이 나도 망루는 서 있음")
	check(WallArt.tower_suffix(_looks([&"down", &"hole"]), 0) == "_broken_l", "왼쪽이 무너지면 왼쪽이 부서짐")
	check(WallArt.tower_suffix(_looks([&"hole", &"down"]), 0) == "_broken_r", "오른쪽이 무너지면 오른쪽이 부서짐")
	check(TownArt.towers(_looks([])).size() == 8 and TownArt.towers(_looks([&"down", &"down"])).size() == 6, "양쪽이 무너지면 망루가 사라짐")
	for i: int in TownLayout.data["watchtowers"].size():
		var seam: float = WallArt.cell_box(int(TownLayout.data["wall_art"]["tower_cells"][i][1])).position.x + TownLayout.data["wall_art"]["rect"][0]
		check(absf(TownLayout.data["watchtowers"][i][0] - seam) < 14.0, "%d번 망루는 두 칸 사이에 걸쳐 있음" % i)


func test_every_building_has_a_picture() -> void:
	for building: String in TownLayout.data["buildings"]:
		check(TownArt.building_at(StringName(building), Vector2.ZERO).body.has_area(), "%s의 그림이 있음" % building)
