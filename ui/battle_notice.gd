class_name BattleNotice
extends VBoxContainer
## 전투가 시작될 때 이번 전투에 생긴 이벤트를 화면 가운데에 알리는 글. 전투를 멈추지 않고, 저절로 사라지고, 누르는 것을 막지 않는다.
## 여러 개면 위아래로 쌓인다.

const GOOD_COLOR: Color = Color("9dff8a")
const BAD_COLOR: Color = Color("ff6a55")

## 또렷하게 보이는 시간과 흐려지는 시간(초). 전투 속도와 상관없다
@export var show_time: float = 4.0
@export var fade_time: float = 1.0
@export var font_size: int = 36

var _fade: Tween


## 알릴 것이 있을 때만 부른다. 이미 떠 있는 글 아래에 붙는다.
func tell(text: String, is_good: bool) -> void:
	var line: Label = Label.new()
	line.text = text
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_font_size_override(&"font_size", font_size)
	line.add_theme_color_override(&"font_color", GOOD_COLOR if is_good else BAD_COLOR)
	line.add_theme_color_override(&"font_outline_color", Color.BLACK)
	line.add_theme_constant_override(&"outline_size", 12)
	add_child(line)
	modulate.a = 1.0
	show()
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_interval(show_time)
	_fade.tween_property(self, ^"modulate:a", 0.0, fade_time)
	_fade.tween_callback(clear)


func clear() -> void:
	if _fade != null:
		_fade.kill()
	hide()
	for line: Node in get_children():
		remove_child(line)
		line.queue_free()
