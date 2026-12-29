extends TestCase
## 전장 카메라의 위치와 확대 계산

const VIEW: Vector2 = Vector2(1280.0, 720.0)


func test_min_zoom_never_shows_outside_field() -> void:
	for view: Vector2 in [VIEW, Vector2(2560.0, 720.0), Vector2(1280.0, 2700.0)]:
		var visible: Vector2 = view / BattlefieldCamera.min_zoom_for(view)
		check(visible.x <= Town.AREA.x + 0.01 and visible.y <= Town.AREA.y + 0.01, "%s 화면에서 그림 밖이 안 보임" % view)


func test_position_stops_at_field_edges() -> void:
	var top_left: Vector2 = BattlefieldCamera.clamp_to_field(Vector2(-500.0, -500.0), VIEW)
	var bottom_right: Vector2 = BattlefieldCamera.clamp_to_field(Vector2(9999.0, 9999.0), VIEW)
	check(top_left.is_equal_approx(VIEW / 2.0), "왼쪽 위 끝에서 멈춤")
	check(bottom_right.is_equal_approx(Town.AREA - VIEW / 2.0), "오른쪽 아래 끝에서 멈춤")


func test_zoom_keeps_point_under_mouse() -> void:
	var center: Vector2 = Vector2(800.0, 1000.0)
	var offset: Vector2 = Vector2(300.0, -200.0)
	var before: Vector2 = center + offset / 1.0
	var after: Vector2 = BattlefieldCamera.zoomed_position(center, offset, 1.0, 2.0) + offset / 2.0
	check(before.is_equal_approx(after), "마우스가 가리키던 곳이 그대로임")


func test_edge_moves_only_near_top_and_bottom() -> void:
	check_near(BattlefieldCamera.edge_direction(0.0, 720.0, 50.0), -1.0, 0.001, "맨 위에서는 위로")
	check_near(BattlefieldCamera.edge_direction(720.0, 720.0, 50.0), 1.0, 0.001, "맨 아래에서는 아래로")
	check_near(BattlefieldCamera.edge_direction(360.0, 720.0, 50.0), 0.0, 0.001, "가운데에서는 멈춤")
	check_near(BattlefieldCamera.edge_direction(25.0, 720.0, 50.0), -0.5, 0.001, "가장자리 중간에서는 절반 빠르기")


func test_resizing_window_keeps_chosen_zoom() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var window: SubViewport = SubViewport.new()
	window.size = Vector2i(1280, 720)
	var camera: BattlefieldCamera = BattlefieldCamera.new()
	window.add_child(camera)
	tree.root.add_child(window)
	check(camera.zoom.x == 1.0 and camera.position == TownWall.front_rect().get_center(), "처음에는 1배이고 정면 성벽이 가운데")
	window.size = Vector2i(3000, 720)
	check(camera.zoom.x == 1.5, "화면이 아주 넓으면 그림 밖이 안 보이는 다음 배율이 됨")
	window.size = Vector2i(1280, 720)
	check(camera.zoom.x == 1.0, "되돌리면 다시 1배")
	var seen: Array[float] = []
	for step: int in [1, 1, 1, -1, -1, -1, -1]:
		camera._step_zoom(Vector2(640.0, 360.0), step)
		camera._glide.custom_step(1.0)
		seen.append(camera.zoom.x)
	check(seen == [1.5, 2.0, 2.0, 1.5, 1.0, 0.5, 0.5], "마을과 같은 배율에서만 멈춤")
	camera._step_zoom(Vector2(640.0, 360.0), 1)
	camera.look_at_wall()
	check(camera.zoom.x == 1.0, "바꾸던 중에 돌아와도 어중간한 배율로 남지 않음")
	camera.look_at_wall()
	var before: float = camera.position.x
	camera._mouse_inside = true
	camera._mouse = Vector2(1280.0, 360.0)
	camera._process(0.1)
	check(camera.position.x > before, "오른쪽 끝에 마우스를 대면 오른쪽으로 움직임")
	camera._mouse = Vector2(640.0, 360.0)
	before = camera.position.x
	camera._process(0.1)
	check(camera.position.x == before, "가운데에서는 움직이지 않음")
	window.queue_free()
