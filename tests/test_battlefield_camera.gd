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


## 처음 자리로 돌린 카메라에서 휠을 한 번 굴리고, 0.12초 동안 dt마다 움직임과 확대를 번갈아 한다.
## 끝난 위치, 움직인 거리, 지나온 배율을 돌려준다
func _zoom_and_move(camera: BattlefieldCamera, step: int, held: Callable) -> Dictionary:
	camera.look_at_wall()
	camera._step_zoom(Vector2(900.0, 200.0), step)
	var dt: float = 0.01
	var moved: Vector2 = Vector2.ZERO
	var zooms: Array[float] = []
	for i: int in 20:
		moved += held.call() * camera.pan_speed * dt / camera.zoom.x
		camera._process(dt)
		zooms.append(camera.zoom.x)
		if camera._glide.is_valid():
			camera._glide.custom_step(dt)
	return {"at": camera.position, "moved": moved, "zooms": zooms}


func _hold(key: Key, is_down: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = is_down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func test_moving_while_zooming_does_not_jump() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var window: SubViewport = SubViewport.new()
	window.size = Vector2i(1280, 720)
	var camera: BattlefieldCamera = BattlefieldCamera.new()
	window.add_child(camera)
	tree.root.add_child(window)
	# 0.5배는 그림 끝에 닿으므로, 줄이는 것은 2배에서 해 본다
	for step: int in [1, -1]:
		var start: float = 1.0 if step == 1 else 2.0
		camera._chosen_zoom = start
		var alone: Dictionary = _zoom_and_move(camera, step, func() -> Vector2: return Vector2.ZERO)
		var goal: float = camera._chosen_zoom
		for way: String in ["D 키", "가장자리"]:
			camera._chosen_zoom = start
			var is_key: bool = way == "D 키"
			if is_key:
				_hold(KEY_D, true)
			else:
				camera._mouse_inside = true
				camera._mouse = Vector2(1280.0, 360.0)
			var both: Dictionary = _zoom_and_move(camera, step, func() -> Vector2: return Vector2.RIGHT)
			_hold(KEY_D, false)
			camera._mouse_inside = false
			var name: String = "%s, %s배로" % [way, goal]
			var zooms: Array[float] = both["zooms"]
			check(zooms[0] == start and absf(zooms[5] - goal) > 0.05, "%s: 도중에 배율이 끝까지 건너뛰지 않음" % name)
			check(zooms.back() == goal, "%s: 끝나면 고른 배율에 정확히 멈춤" % name)
			check((both["at"] as Vector2).distance_to(alone["at"] + both["moved"]) < 2.0, "%s: 확대만 한 자리에 움직인 만큼을 더한 곳" % name)
	window.queue_free()
