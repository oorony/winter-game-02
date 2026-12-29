extends TestCase
## 전투가 시작될 때 이벤트를 알리는 글 (이슈 #213)


func test_only_events_are_told() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new("user://test_notice.cfg")
	tree.root.add_child(main)
	var wave: WaveData = WaveData.new()
	wave.entries = [flow.state.rules.enemies[0]]
	flow._tell_events(wave)
	check(not flow.notice.visible and flow.notice.get_child_count() == 0, "한 유형만 오면 알리지 않음")
	wave.entries.append(flow.state.rules.enemies[1])
	flow._tell_events(wave)
	var line: Label = flow.notice.get_child(0)
	check(flow.notice.visible and flow.notice.get_child_count() == 1 and wave.entries[0].enemy.display_name in line.text and wave.entries[1].enemy.display_name in line.text, "섞여서 오면 두 유형을 알림")
	check(line.get_theme_color(&"font_color") == BattleNotice.BAD_COLOR, "나쁜 일은 빨간색")
	check(flow.notice.mouse_filter == Control.MOUSE_FILTER_IGNORE and line.mouse_filter == Control.MOUSE_FILTER_IGNORE, "누르는 것을 막지 않음")
	flow._on_battle_started([], wave)
	check(flow.notice.visible and flow.battle_view.is_processing(), "전투가 시작될 때 뜨고 전투는 멈추지 않음")
	flow.notice.clear()
	flow.notice.show_time = 60.0
	flow.notice.tell("하나", true)
	flow.notice.tell("둘", false)
	await tree.process_frame
	await tree.process_frame
	var lines: Array[Node] = flow.notice.get_children()
	check(lines.size() == 2 and not (lines[0] as Label).get_rect().intersects((lines[1] as Label).get_rect()), "둘이 생기면 겹치지 않고 쌓임")
	flow.notice._fade.custom_step(flow.notice.show_time + flow.notice.fade_time + 1.0)
	check(not flow.notice.visible and flow.notice.get_child_count() == 0, "저절로 사라짐")
	main.free()
	DirAccess.remove_absolute("user://test_notice.cfg")
