extends TestCase
## 집무실: 물건마다 제 신호를 보내고, 아직 없는 기능은 누를 수 없는지


func _open_office() -> Office:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var office: Office = (load("res://ui/office.tscn") as PackedScene).instantiate()
	office.night_time = 0.1
	tree.root.add_child(office)
	return office


func test_only_the_candle_works_at_first() -> void:
	var office: Office = await _open_office()
	check(not office.candle.disabled, "촛불은 처음부터 누를 수 있음")
	var others: Array[DeskItem] = [office.papers, office.map, office.compass, office.chess, office.pen]
	check(others.all(func(item: DeskItem) -> bool: return item.disabled), "아직 없는 기능은 누를 수 없음")
	office.map.set_ready(true)
	check(not office.map.disabled and office.chess.disabled, "만들어진 것만 따로 엶")
	office.queue_free()


func test_each_item_sends_its_own_signal() -> void:
	var office: Office = await _open_office()
	var sent: Array[String] = []
	office.papers_opened.connect(func() -> void: sent.append("서류"))
	office.map_opened.connect(func() -> void: sent.append("지도"))
	office.compass_opened.connect(func() -> void: sent.append("나침반"))
	office.chess_opened.connect(func() -> void: sent.append("체스 말"))
	office.pen_opened.connect(func() -> void: sent.append("펜촉"))
	for item: DeskItem in [office.papers, office.map, office.compass, office.chess, office.pen]:
		item.pressed.emit()
	check(sent == ["서류", "지도", "나침반", "체스 말", "펜촉"], "누른 물건의 신호만 나옴")
	office.queue_free()


func test_candle_ends_one_day() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var office: Office = await _open_office()
	var days: Array[int] = [0]
	office.day_ended.connect(func() -> void: days[0] += 1)
	office.candle.pressed.emit()
	office.candle.pressed.emit()
	check(days[0] == 0 and office.night.visible, "어두워지는 동안에는 아직 오늘")
	await tree.create_timer(0.4).timeout
	check(days[0] == 1, "여러 번 눌러도 하루만 지나감")
	check(not office.night.visible, "다시 밝아짐")
	office.queue_free()


func test_shows_day_and_jobs() -> void:
	var office: Office = await _open_office()
	office.show_day(3, 5, [DayJob.new("성벽 수리", 2)])
	check(office.day_label.text == "3일째  (웨이브까지 5일)" and office.jobs_label.text == "성벽 수리: 2일 남음", "날과 하고 있는 일")
	office.show_day(4, 4, [])
	check(office.jobs_label.text == "하고 있는 일 없음", "일이 없으면 없다고 적음")
	office.queue_free()
