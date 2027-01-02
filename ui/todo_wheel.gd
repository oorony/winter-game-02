class_name TodoWheel
extends BaseButton
## 마을 아래 가운데의 둥근 탁자. 오늘 할 일이 두루마리로 놓이고, 가운데에 온 것만 크게 펼쳐진다.
## 끝낸 일은 접히면서 90도 돌아 끈과 봉인으로 묶인다. 순서와 규칙은 TownTodo가 맡고 여기서는 보여주기만 한다.
## 탁자도 버튼이라서 그 위에 마우스를 두어도 마을이 밀리지 않는다(Town._is_on_button).

## 바퀴를 돌려 이 일을 가운데에 두겠다고 했다. 하루 보내기는 TownTodo.END
signal picked(kind: int)

## 두루마리 하나. k는 가운데에서 몇 칸 떨어져 있는지다
class Scroll:
	var kind: int
	var from: float
	var to: float
	var moved_at: float = -100.0
	var born_at: float
	var is_sealed: bool = false

const OPEN: Texture2D = preload("res://assets/art/ui/todo_open.png")
const SEALED: Texture2D = preload("res://assets/art/ui/todo_sealed.png")
const FOLD: Texture2D = preload("res://assets/art/ui/todo_fold.png")
const TABLE: Texture2D = preload("res://assets/art/ui/todo_table.png")
const RIVET: Texture2D = preload("res://assets/art/ui/todo_rivet.png")
const ARROW: Texture2D = preload("res://assets/art/ui/todo_arrow.png")
const POST: Texture2D = preload("res://assets/art/ui/todo_post.png")
const NAMES: Dictionary[int, String] = {
	TownTodo.Kind.INN: "여관", TownTodo.Kind.TRAINING: "훈련", TownTodo.Kind.SCOUT: "정찰",
	TownTodo.Kind.FORGE: "대장간", TownTodo.Kind.BUILDER: "건설소", TownTodo.END: "하루 보내기",
}

# 여기부터는 도트 단위. 그림의 생김새에 맞춘 자리라서 그림을 바꿀 때만 고친다
const DOT: float = 2.0
const CELL: int = 64
## 그림 줄의 차례: 할 일(TownTodo.Kind), 하루 보내기, 이벤트(Letter.Picture)
const END_ROW: int = 5
const NEWS_ROW: int = 6
## 한 칸을 도는 동안의 그림 수와, 가운데 그림의 번호
const TURNS: int = 12
const MIDDLE: int = 34
## 탁자의 중심. 화면 아래로 내려가 있어서 반원만 보인다
const HUB: Vector2 = Vector2(120.0, 172.0)
const ORBIT: float = 75.0
const RIVETS: int = 44
const RIVET_ORBIT: float = 93.0
## 이 아래는 화면 밖이라 그리지 않는다
const BOTTOM: float = 134.0
const ARROW_X: float = 96.0
const ARROW_Y: float = 121.0
## 가운데에서 첫 옆자리까지의 각도와, 그다음부터의 각도
const FIRST_ANGLE: float = 32.7
const NEXT_ANGLE: float = 15.4
## 한 칸 돌 때 탁자가 도는 각도
const TABLE_ANGLE: float = 360.0 / 14.0
const SHADOW: Color = Color(0.06, 0.03, 0.05, 0.42)
const HOVER: Color = Color(1.18, 1.18, 1.18)
const OFF_COLOR: Color = Color(1.0, 1.0, 1.0, 0.28)
const STREAK: Color = Color("fff0c0")
## 끈의 [색, 위에서부터의 자리, 굵기]
const CORD: Array[Array] = [[Color("1b1420"), -6, 12], [Color("a82c2c"), -5, 10], [Color("d2493c"), -5, 1], [Color("7c1f26"), 3, 2]]

## 한 칸 도는 시간, 접혀서 묶이는 시간, 새 두루마리가 놓이는 시간(초)
@export var turn_time: float = 0.4
@export var fold_time: float = 0.42
@export var drop_time: float = 0.2

@export_group("화면")
## 가운데 두루마리. 누르면 그 일을 보러 간다
@export var center: BaseButton
## 왼쪽에서부터 두 칸 왼쪽, 한 칸 왼쪽, 한 칸 오른쪽, 두 칸 오른쪽
@export var sides: Array[BaseButton] = []
@export var left_arrow: BaseButton
@export var right_arrow: BaseButton

## 창이 떠 있는 동안에는 접지 않고 기다린다
var is_waiting: bool = false:
	set(value):
		if is_waiting and not value and _folding.is_empty():
			_shown = NOTHING
		is_waiting = value
		_aim()

const NOTHING: int = -2
const STEPS: Array[int] = [-2, -1, 1, 2]
var _scrolls: Array[Scroll] = []
## 일마다의 짧은 설명. 예: "훈련 자리 4개"
var _notes: Dictionary[TownTodo.Kind, String] = {}
var _news: Dictionary[int, TownNews] = {}
var _left: int = 0
var _front: int = TownTodo.END
## 창을 열어 보고 있는 일. 닫았을 때 그 자리에서 바로 접히게 미리 가운데로 돌려 둔다
var _shown: int = NOTHING
## 접히기를 기다리는 일
var _folding: Array[int] = []
var _fold_started: float = -1.0
var _clock: float = 0.0
## 탁자가 돈 칸 수
var _table_from: float = 0.0
var _table_to: float = 0.0
var _table_moved_at: float = -100.0


func _ready() -> void:
	center.position = _place(0.0) * DOT - center.size / 2.0
	for i: int in sides.size():
		var side: BaseButton = sides[i]
		side.pivot_offset = side.size / 2.0
		side.position = _place(STEPS[i]) * DOT - side.size / 2.0
		side.rotation = _angle(STEPS[i])
		side.pressed.connect(_turn.bind(STEPS[i]))
	left_arrow.position = Vector2(HUB.x - ARROW_X, ARROW_Y) * DOT - left_arrow.size / 2.0
	right_arrow.position = Vector2(HUB.x + ARROW_X, ARROW_Y) * DOT - right_arrow.size / 2.0
	left_arrow.pressed.connect(_turn.bind(-1))
	right_arrow.pressed.connect(_turn.bind(1))
	for button: BaseButton in sides + [center, left_arrow, right_arrow] as Array[BaseButton]:
		button.mouse_entered.connect(queue_redraw)
		button.mouse_exited.connect(queue_redraw)


## 할 일이 바뀔 때마다 부른다. 새로 끝난 일은 접히는 모습을 보여준 뒤 가운데에서 비켜난다.
func show_todo(todo: TownTodo, notes: Dictionary[TownTodo.Kind, String], news: Dictionary[int, TownNews]) -> void:
	_notes = notes
	_news = news
	_left = todo.left()
	_front = todo.current()
	var kinds: Array[int] = []
	kinds.assign(todo.today())
	kinds.append(TownTodo.END)
	_scrolls = _scrolls.filter(func(one: Scroll) -> bool: return one.kind in kinds)
	var was_folding: int = _folding[0] if _fold_started >= 0.0 else NOTHING
	_folding = _folding.filter(func(kind: int) -> bool: return kind in kinds and todo.is_done(kind))
	var old: Array[Scroll] = _scrolls
	_scrolls = []
	for kind: int in kinds:
		var found: Array[Scroll] = old.filter(func(one: Scroll) -> bool: return one.kind == kind)
		var one: Scroll = _new_scroll(kind, kinds) if found.is_empty() else found[0]
		_scrolls.append(one)
		if kind == TownTodo.END:
			continue
		if not todo.is_done(kind):
			one.is_sealed = false
			_folding.erase(kind)
		elif not one.is_sealed and kind not in _folding:
			_folding.append(kind)
	# 접히던 일을 다시 할 수 있게 되면 접기를 그만둔다
	if was_folding not in _folding:
		_fold_started = -1.0
	_aim()


## 새 날이 되면 두루마리를 모두 걷고 새로 놓는다.
func clear() -> void:
	_scrolls.clear()
	_folding.clear()
	_fold_started = -1.0
	_shown = NOTHING


## 이 일의 창을 연다.
func open(kind: int) -> void:
	_shown = kind
	_aim()


## 접히는 모습을 건너뛴다. 기다리지 않고 다음 일로 넘어갈 때 쓴다.
func skip() -> void:
	for kind: int in _folding:
		_scrolls[_index_of(kind)].is_sealed = true
	_folding.clear()
	_fold_started = -1.0
	_shown = NOTHING
	_aim()


## 가운데에 와 있거나 오고 있는 일
func middle() -> int:
	if not _folding.is_empty():
		return _shown if _shown in _folding else _folding[0]
	return _front if _shown == NOTHING or _index_of(_shown) < 0 else _shown


## 가운데에서 화살표 기둥의 바깥까지 (px)
func reach() -> float:
	return (ARROW_X + 12.0) * DOT


func is_sealed(kind: int) -> bool:
	return _scrolls[_index_of(kind)].is_sealed


func _new_scroll(kind: int, kinds: Array[int]) -> Scroll:
	var one: Scroll = Scroll.new()
	one.kind = kind
	one.to = kinds.find(kind) - kinds.find(_front)
	one.from = one.to
	one.born_at = _clock + drop_time * 0.3 * kinds.find(kind)
	return one


func _index_of(kind: int) -> int:
	return _scrolls.find_custom(func(one: Scroll) -> bool: return one.kind == kind)


func _turn(step: int) -> void:
	var index: int = _index_of(middle()) + step
	if index >= 0 and index < _scrolls.size():
		picked.emit(_scrolls[index].kind)


## 가운데에 올 일에 맞춰 모든 두루마리의 갈 자리를 정한다.
func _aim() -> void:
	var goal: int = _index_of(middle())
	if goal < 0:
		return
	var moved: float = 0.0
	for i: int in _scrolls.size():
		var one: Scroll = _scrolls[i]
		if one.to == i - goal:
			continue
		moved = one.to - (i - goal)
		one.from = _now(one)
		one.to = i - goal
		one.moved_at = _clock
	if moved != 0.0:
		_table_from = _table_now()
		_table_to += moved
		_table_moved_at = _clock
	_name_buttons(goal)
	queue_redraw()


func _name_buttons(goal: int) -> void:
	center.tooltip_text = _tip(_scrolls[goal])
	center.disabled = not _folding.is_empty()
	for i: int in sides.size():
		var index: int = goal + STEPS[i]
		sides[i].visible = index >= 0 and index < _scrolls.size()
		sides[i].disabled = center.disabled
		if sides[i].visible:
			sides[i].tooltip_text = _tip(_scrolls[index])
	left_arrow.disabled = center.disabled or goal == 0
	right_arrow.disabled = center.disabled or goal == _scrolls.size() - 1


func _tip(one: Scroll) -> String:
	if one.kind == TownTodo.END:
		return NAMES[one.kind] if _left == 0 else "%s (안 한 일 %d개)" % [NAMES[one.kind], _left]
	if one.kind in _news:
		return _news[one.kind].title if one.is_sealed or one.kind in _folding else "%s (%s)" % [_news[one.kind].title, _news[one.kind].note]
	return "%s (%s)" % [NAMES[one.kind], _notes.get(one.kind, "끝냄")]


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	if not _folding.is_empty() and not is_waiting:
		_fold()
	queue_redraw()


func _fold() -> void:
	# 한꺼번에 끝난 일은 보고 있던 하나만 접는 모습을 보여주고, 나머지는 바로 묶는다
	var kind: int = middle()
	for other: int in _folding:
		_scrolls[_index_of(other)].is_sealed = other != kind
	_folding = [kind]
	var one: Scroll = _scrolls[_index_of(kind)]
	if _clock < one.moved_at + turn_time:
		return
	if _fold_started < 0.0:
		_fold_started = _clock
	elif _clock >= _fold_started + fold_time:
		one.is_sealed = true
		_folding.clear()
		_fold_started = -1.0
		_shown = NOTHING
		_aim()


## 탁자 위만 눌리는 곳으로 친다. 두루마리와 화살표는 따로 버튼이 있다.
func _has_point(point: Vector2) -> bool:
	return point.distance_to(HUB * DOT) <= TABLE.get_width() / 2.0 * DOT


func _now(one: Scroll) -> float:
	return lerpf(one.from, one.to, _ease((_clock - one.moved_at) / turn_time))


func _table_now() -> float:
	return lerpf(_table_from, _table_to, _ease((_clock - _table_moved_at) / turn_time))


## 천천히 떼어서 빠르게 돌고, 튕기지 않고 멈춘다.
static func _ease(part: float) -> float:
	return smoothstep(0.0, 1.0, smoothstep(0.0, 1.0, part))


static func _angle(k: float) -> float:
	var far: float = absf(k)
	return deg_to_rad(signf(k) * minf(172.0, far * FIRST_ANGLE if far <= 1.0 else FIRST_ANGLE + (far - 1.0) * NEXT_ANGLE))


static func _place(k: float) -> Vector2:
	return HUB + Vector2.UP.rotated(_angle(k)) * ORBIT


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * DOT)
	for side: float in [-1.0, 1.0]:
		draw_texture(POST, Vector2(HUB.x + side * ARROW_X - 12.0, 107.0))
	draw_texture(TABLE, Vector2(HUB.x - 106.0, HUB.y - 106.0))
	var turned: float = deg_to_rad(_table_now() * TABLE_ANGLE)
	for i: int in RIVETS:
		var at: Vector2 = HUB + Vector2.UP.rotated(turned + (i + 0.5) * TAU / RIVETS) * RIVET_ORBIT
		if at.y < BOTTOM:
			draw_texture(RIVET, (at - Vector2(3.5, 3.5)).round())
	# 가운데에 가까울수록 위에 그린다
	var order: Array[Scroll] = _scrolls.duplicate()
	order.sort_custom(func(a: Scroll, b: Scroll) -> bool: return absf(_now(a)) > absf(_now(b)))
	for one: Scroll in order:
		if _fold_started >= 0.0 and one.kind == _folding[0]:
			_draw_fold(one)
		else:
			_draw_scroll(one)
	_draw_arrow(left_arrow, -1.0)
	_draw_arrow(right_arrow, 1.0)
	draw_set_transform(Vector2.ZERO)


func _row(kind: int) -> int:
	if kind == TownTodo.END:
		return END_ROW
	return NEWS_ROW + _news[kind].picture if kind in _news else kind


func _draw_scroll(one: Scroll) -> void:
	var k: float = _now(one)
	var shown: float = 1.0 if one.is_sealed else clampf((_clock - one.born_at) / drop_time, 0.0, 1.0)
	if absf(k) > 2.9 or shown <= 0.0:
		return
	var near: float = 1.0 - minf(1.0, absf(k))
	var at: Vector2 = (_place(k) + Vector2(-CELL / 2.0, -CELL / 2.0 + 1.0 - pow(1.0 - shown, 3.0) * 16.0)).round()
	var from: Rect2 = Rect2((MIDDLE + clampi(roundi(k * TURNS), -MIDDLE, MIDDLE)) * CELL, _row(one.kind) * CELL, CELL, CELL)
	var sheet: Texture2D = SEALED if one.is_sealed else OPEN
	var box: Rect2 = Rect2(at, Vector2(CELL, CELL))
	var lift: float = 2.0 + 5.0 * near
	draw_texture_rect_region(sheet, Rect2(at + Vector2(roundf(lift * 0.5), roundf(lift)), box.size), from, Color(SHADOW, SHADOW.a * shown))
	draw_texture_rect_region(sheet, box, from, Color(HOVER if _is_under_mouse(one) else Color.WHITE, minf(1.0, shown * 1.8)))


func _is_under_mouse(one: Scroll) -> bool:
	if one.to == 0.0:
		return center.is_hovered() and not center.disabled
	var side: int = STEPS.find(int(one.to))
	return side >= 0 and sides[side].is_hovered()


## 접히면서 돌기(12장), 끈 두르기(3장), 봉인 찍기(2장)
func _draw_fold(one: Scroll) -> void:
	var part: float = (_clock - _fold_started) / fold_time
	var frame: int = mini(12, roundi(part / 0.46 * 12.0)) if part < 0.46 else 13 + mini(2, int((part - 0.46) / 0.07)) if part < 0.68 else 16 + mini(1, int((part - 0.68) / 0.08))
	var middle_at: Vector2 = (_place(0.0) + Vector2(0.0, 1.0)).round()
	var from: Rect2 = Rect2(frame * CELL, _row(one.kind) * CELL, CELL, CELL)
	var box: Rect2 = Rect2(middle_at - Vector2(CELL, CELL) / 2.0, Vector2(CELL, CELL))
	draw_texture_rect_region(FOLD, Rect2(box.position + Vector2(3.0, 7.0), box.size), from, SHADOW)
	if part < 0.5:
		_draw_streaks(middle_at, part / 0.5)
	draw_texture_rect_region(FOLD, box, from)
	if part > 0.34 and part < 0.61:
		_draw_cord(middle_at, clampf((part - 0.34) / 0.13, 0.0, 1.0), clampf((part - 0.46) / 0.14, 0.0, 1.0))


## 도는 동안 축 끝이 지나간 자리를 짧은 호로 남긴다.
func _draw_streaks(at: Vector2, part: float) -> void:
	var turned: float = smoothstep(0.0, 1.0, part)
	for end: float in [0.0, PI]:
		for side: float in [-0.5, 0.5]:
			for i: int in range(2, 16):
				var way: Vector2 = Vector2.from_angle(end - PI / 2.0 * turned + side * (1.0 - turned * 0.55) + i * 0.045)
				var alpha: float = ceilf(sin(PI * part) * (1.0 - i / 16.0) * 4.0) / 4.0 * 0.75
				draw_rect(Rect2((at + way * 30.0).round(), Vector2(1.0, 2.0 if i < 7 else 1.0)), Color(STREAK, alpha))


## 양쪽에서 날아와 감기는 굵은 끈. near: 다가온 만큼, wound: 감긴 만큼
func _draw_cord(at: Vector2, near: float, wound: float) -> void:
	for side: float in [-1.0, 1.0]:
		for i: int in range(ceili(wound * 16.0), 16):
			var far: float = i - 16.0 * wound
			var x: float = roundf(at.x + side * (11.0 + 20.0 * (1.0 - near) + far))
			var y: float = at.y - 1.0 + roundf(sin(far * 0.36 + near * 4.0) * minf(2.5, far * 0.3))
			for line: Array in CORD:
				draw_rect(Rect2(x, y + line[1], 1.0, line[2]), Color(line[0], minf(1.0, near * 1.6)))


func _draw_arrow(button: BaseButton, side: float) -> void:
	var color: Color = OFF_COLOR if button.disabled else HOVER if button.is_hovered() else Color.WHITE
	var pushed: float = 1.0 if button.button_pressed else 0.0
	draw_texture(ARROW, Vector2(HUB.x + side * ARROW_X - 6.0, ARROW_Y - 6.0 + pushed), color)
