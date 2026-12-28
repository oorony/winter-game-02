extends Node2D
## 상태 표시를 한눈에 보는 시험용 화면. 이 씬만 실행(F6)하고, 스페이스를 누르면 이름이 나온다.
## 냉기나 화염을 쓰는 유닛이 아직 없어서 게임에서는 볼 수 없는 상태를 확인하려고 만들었다.

const NAMES: Dictionary[StringName, String] = {
	StatusEffects.BURN: "화상", StatusEffects.SLOW: "둔화", StatusEffects.FREEZE: "빙결",
	StatusEffects.BLEED: "출혈", StatusEffects.STUN: "기절", StatusEffects.CRACK: "균열", StatusMarks.WET: "젖음",
	StatusEffects.TAUNT: "도발", StatusEffects.WEAK: "약점",
}
## 위 두 줄은 하나씩(아군, 적), 아래 줄은 겹친 상태
const MIXED: Array[Array] = [
	[StatusEffects.BURN, StatusEffects.STUN], [StatusMarks.WET, StatusEffects.SLOW],
	[StatusEffects.CRACK, StatusEffects.BURN], [StatusEffects.CRACK, StatusEffects.FREEZE],
	[StatusEffects.BLEED, StatusEffects.STUN], [StatusMarks.WET, StatusEffects.BLEED],
	[StatusMarks.WET, StatusEffects.CRACK, StatusEffects.BLEED, StatusEffects.BURN, StatusEffects.STUN],
	[StatusEffects.BURN, StatusEffects.STUN, StatusEffects.TAUNT],
	[StatusEffects.BLEED, StatusEffects.FREEZE, StatusEffects.WEAK],
]
const UNIT_SIZE: Vector2 = Vector2(22.0, 32.0)

var _time: float = 0.0
var _show_names: bool = false


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		_show_names = not _show_names


func _draw() -> void:
	var singles: Array = NAMES.keys().map(func(mark: StringName) -> Array: return [mark])
	for row: int in 3:
		var sets: Array = MIXED if row == 2 else singles
		for i: int in sets.size():
			var marks: Array[StringName] = []
			marks.assign(StatusMarks.ORDER.filter(func(mark: StringName) -> bool: return mark in sets[i]))
			var box: Rect2 = Rect2(Vector2(70.0 + i * 140.0, 130.0 + row * 230.0), UNIT_SIZE)
			draw_rect(box, Color("4da3ff") if row != 1 else Color("ff3b30"))
			draw_rect(box.grow(-4.0), Color(0.4, 0.8, 0.5) if row != 1 else Color(0.85, 0.3, 0.3))
			StatusMarks.draw(self, box, marks, _time)
			if _show_names:
				var title: String = "+".join(marks.map(func(mark: StringName) -> String: return NAMES[mark]))
				draw_string(ThemeDB.fallback_font, box.position + Vector2(-189.0, 80.0), title, HORIZONTAL_ALIGNMENT_CENTER, 400.0, 22)
