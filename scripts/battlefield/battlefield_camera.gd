class_name BattlefieldCamera
extends Camera2D
## 전장을 둘러보는 카메라. 화면 가장자리, WASD·방향키로 움직이고 휠로 확대한다. 배율은 마을처럼 Town.ZOOMS에서만 멈춘다.

## 화면에서 1초에 움직이는 거리 (px). 확대해도 눈에 보이는 빠르기는 같다
@export var pan_speed: float = 900.0
## 화면 위아래 끝에서 이만큼 안쪽부터 움직이기 시작한다 (px)
@export var edge_size: float = 50.0
## 화면 왼쪽과 오른쪽 끝의 폭 (px). 왼쪽 아래의 버튼을 누를 때 움직이지 않게 좁게 둔다
@export var side_edge_size: float = 16.0
## 처음 배율. 1배라야 2배로 띄운 그림의 도트 한 칸이 화면 2픽셀로 고르게 보인다 (docs/art.md)
@export var start_zoom: float = 1.0
## 휠로 배율이 바뀌는 데 걸리는 시간(초)
@export var zoom_time: float = 0.12

## 마우스가 게임 창 안에 있는지. 창 밖으로 나가면 가장자리 이동을 멈춘다
var _mouse_inside: bool = false
var _mouse: Vector2 = Vector2.ZERO
var _glide: Tween
## 플레이어가 고른 배율. 창 크기가 바뀌어도 이 값으로 돌아온다
@onready var _chosen_zoom: float = start_zoom


func _ready() -> void:
	get_viewport().size_changed.connect(_fit_to_field)
	look_at_wall()


## 정면 성벽이 화면 가운데에 오게 한다. 확대한 정도는 그대로 둔다.
func look_at_wall() -> void:
	if _glide != null:
		_glide.kill()
	position = TownWall.front_rect().get_center()
	_fit_to_field()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouse_inside = false


func _input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		_mouse_inside = true
		_mouse = motion.position


## 버튼 같은 UI가 먼저 쓰고 남은 휠 입력만 받는다.
func _unhandled_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_WHEEL_UP:
		_step_zoom(button.position, 1)
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_step_zoom(button.position, -1)


func _process(delta: float) -> void:
	var direction: Vector2 = key_direction()
	if _mouse_inside:
		direction += Vector2(edge_direction(_mouse.x, _view_size().x, side_edge_size), edge_direction(_mouse.y, _view_size().y, edge_size))
	direction = direction.limit_length(1.0)
	if direction != Vector2.ZERO:
		position += direction * pan_speed * delta / zoom.x
		# 확대하는 중이면 지금 배율을 지킨다. 여기서 고른 배율로 건너뛰면 다음 확대가 위치를 잘못 계산해서 화면이 튄다
		var is_zooming: bool = _glide != null and _glide.is_running()
		_fit_to_field(zoom.x if is_zooming else 0.0)


## 누르고 있는 WASD·방향키의 방향. 마을 화면도 함께 쓴다
static func key_direction() -> Vector2:
	return Vector2(
		_key_axis([KEY_A, KEY_LEFT], [KEY_D, KEY_RIGHT]),
		_key_axis([KEY_W, KEY_UP], [KEY_S, KEY_DOWN]))


## 자판 위치로 읽어서 한글 입력 상태에서도 움직인다.
static func _key_axis(negative: Array[Key], positive: Array[Key]) -> float:
	return float(positive.any(Input.is_physical_key_pressed)) - float(negative.any(Input.is_physical_key_pressed))


## 마우스가 가리키던 곳을 그대로 두고 한 단계 확대하거나 줄인다.
func _step_zoom(mouse: Vector2, step: int) -> void:
	var view: Vector2 = _view_size()
	_chosen_zoom = next_zoom(maxf(_chosen_zoom, lowest_zoom(view)), step, view)
	if _glide != null:
		_glide.kill()
	_glide = create_tween()
	_glide.tween_method(func(now: float) -> void:
		position = zoomed_position(position, mouse - view / 2.0, zoom.x, now)
		_fit_to_field(now), zoom.x, _chosen_zoom, zoom_time)


## 확대 정도와 위치를 고쳐서 그림 밖이 보이지 않게 한다.
## wanted: 확대하는 중일 때의 배율. 0이면 고른 배율
func _fit_to_field(wanted: float = 0.0) -> void:
	var view: Vector2 = _view_size()
	zoom = Vector2.ONE * maxf(wanted if wanted > 0.0 else _chosen_zoom, lowest_zoom(view))
	position = clamp_to_field(position, view / zoom.x)
	# 도트가 떨리지 않게 픽셀에 맞춘다
	offset = (position * zoom).round() / zoom - position


func _view_size() -> Vector2:
	return get_viewport_rect().size


## area 밖이 보이지 않는 가장 작은 단계. 화면이 아주 넓으면 Town.ZOOMS의 다음 것을 쓴다
static func lowest_zoom(view: Vector2, area: Vector2 = Town.AREA) -> float:
	var needed: float = min_zoom_for(view, area)
	for level: float in Town.ZOOMS:
		if level >= needed:
			return level
	return needed


## now에서 step 단계 확대한 배율
static func next_zoom(now: float, step: int, view: Vector2, area: Vector2 = Town.AREA) -> float:
	var lowest: float = lowest_zoom(view, area)
	var levels: Array[float] = Town.ZOOMS.filter(func(level: float) -> bool: return level > lowest)
	levels.push_front(lowest)
	return levels[clampi(levels.find(now) + step, 0, levels.size() - 1)]


## area 밖이 안 보이는 가장 작은 확대 배율
static func min_zoom_for(view: Vector2, area: Vector2 = Town.AREA) -> float:
	return maxf(view.x / area.x, view.y / area.y)


## visible_size: 화면에 보이는 크기
static func clamp_to_field(center: Vector2, visible_size: Vector2, area: Vector2 = Town.AREA) -> Vector2:
	var half: Vector2 = visible_size / 2.0
	return center.clamp(half, (area - half).max(half))


## 확대해도 마우스가 가리키던 곳이 그대로 있도록 하는 카메라 위치.
## offset: 화면 가운데에서 마우스까지의 거리 (px)
static func zoomed_position(center: Vector2, offset: Vector2, old_zoom: float, new_zoom: float) -> Vector2:
	return center + offset / old_zoom - offset / new_zoom


## 위쪽이나 왼쪽 가장자리면 음수, 아래쪽이나 오른쪽이면 양수. 끝에 가까울수록 1에 가까워져 부드럽게 빨라진다.
static func edge_direction(mouse: float, length: float, edge: float) -> float:
	var top: float = clampf((edge - mouse) / edge, 0.0, 1.0)
	var bottom: float = clampf((mouse - (length - edge)) / edge, 0.0, 1.0)
	return bottom - top
