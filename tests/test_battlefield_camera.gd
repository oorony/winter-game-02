extends TestCase
## 전장 카메라의 위치와 확대 계산

const VIEW: Vector2 = Vector2(1280.0, 720.0)


func test_min_zoom_never_shows_outside_field() -> void:
	for view: Vector2 in [VIEW, Vector2(2560.0, 720.0), Vector2(1280.0, 2700.0)]:
		var visible: Vector2 = view / BattlefieldCamera.min_zoom_for(view)
		check(visible.x <= Field.SIZE.x + 0.01 and visible.y <= Field.SIZE.y + 0.01, "%s 화면에서 전장 밖이 안 보임" % view)


func test_position_stops_at_field_edges() -> void:
	var top_left: Vector2 = BattlefieldCamera.clamp_to_field(Vector2(-500.0, -500.0), VIEW)
	var bottom_right: Vector2 = BattlefieldCamera.clamp_to_field(Vector2(9999.0, 9999.0), VIEW)
	check(top_left.is_equal_approx(VIEW / 2.0), "왼쪽 위 끝에서 멈춤")
	check(bottom_right.is_equal_approx(Field.SIZE - VIEW / 2.0), "오른쪽 아래 끝에서 멈춤")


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
