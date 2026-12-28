class_name BattlefieldCamera
extends Camera2D
## 전장을 둘러보는 카메라. 화면 가장자리, WASD·방향키로 움직이고 휠로 확대한다.

## 화면에서 1초에 움직이는 거리 (px). 확대해도 눈에 보이는 빠르기는 같다
@export var pan_speed: float = 900.0
## 화면 위아래 끝에서 이만큼 안쪽부터 움직이기 시작한다 (px)
@export var edge_size: float = 50.0
## 화면 왼쪽과 오른쪽 끝의 폭 (px). 왼쪽 아래의 버튼을 누를 때 움직이지 않게 좁게 둔다
@export var side_edge_size: float = 16.0
## 처음 배율. 1배라야 2배로 띄운 그림의 도트 한 칸이 화면 2픽셀로 고르게 보인다 (docs/art.md)
@export var start_zoom: float = 1.0
## 휠 한 칸에 확대되는 배율
@export var zoom_step: float = 1.1
@export var max_zoom: float = 2.5

## 마우스가 게임 창 안에 있는지. 창 밖으로 나가면 가장자리 이동을 멈춘다
var _mouse_inside: bool = false
var _mouse: Vector2 = Vector2.ZERO
## 플레이어가 고른 배율. 0이면 가장 축소한 상태. 창 크기가 바뀌어도 이 값으로 돌아온다
@onready var _chosen_zoom: float = start_zoom


func _ready() -> void:
	get_viewport().size_changed.connect(_fit_to_field)
	look_at_wall()


## 성벽이 화면 가운데에 오게 한다. 확대한 정도는 그대로 둔다.
func look_at_wall() -> void:
	position = Vector2(Field.SIZE.x / 2.0, Field.WALL_Y)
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
		_zoom_at(button.position, zoom.x * zoom_step)
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_zoom_at(button.position, zoom.x / zoom_step)


func _process(delta: float) -> void:
	var direction: Vector2 = key_direction()
	if _mouse_inside:
		direction += Vector2(edge_direction(_mouse.x, _view_size().x, side_edge_size), edge_direction(_mouse.y, _view_size().y, edge_size))
	direction = direction.limit_length(1.0)
	if direction != Vector2.ZERO:
		position += direction * pan_speed * delta / zoom.x
		_fit_to_field()


## 누르고 있는 WASD·방향키의 방향. 마을 화면도 함께 쓴다
static func key_direction() -> Vector2:
	return Vector2(
		_key_axis([KEY_A, KEY_LEFT], [KEY_D, KEY_RIGHT]),
		_key_axis([KEY_W, KEY_UP], [KEY_S, KEY_DOWN]))


## 자판 위치로 읽어서 한글 입력 상태에서도 움직인다.
static func _key_axis(negative: Array[Key], positive: Array[Key]) -> float:
	return float(positive.any(Input.is_physical_key_pressed)) - float(negative.any(Input.is_physical_key_pressed))


func _zoom_at(mouse: Vector2, wanted_zoom: float) -> void:
	var view: Vector2 = _view_size()
	var lowest: float = min_zoom_for(view)
	var new_zoom: float = clampf(wanted_zoom, lowest, maxf(max_zoom, lowest))
	position = zoomed_position(position, mouse - view / 2.0, zoom.x, new_zoom)
	_chosen_zoom = 0.0 if is_equal_approx(new_zoom, lowest) else new_zoom
	_fit_to_field()


## 확대 정도와 위치를 고쳐서 전장 밖이 보이지 않게 한다.
func _fit_to_field() -> void:
	var view: Vector2 = _view_size()
	zoom = Vector2.ONE * maxf(_chosen_zoom, min_zoom_for(view))
	position = clamp_to_field(position, view / zoom.x)


func _view_size() -> Vector2:
	return get_viewport_rect().size


## area(전장이나 마을) 밖이 안 보이는 가장 작은 확대 배율
static func min_zoom_for(view: Vector2, area: Vector2 = Field.SIZE) -> float:
	return maxf(view.x / area.x, view.y / area.y)


## visible_size: 화면에 보이는 전장의 크기
static func clamp_to_field(center: Vector2, visible_size: Vector2, area: Vector2 = Field.SIZE) -> Vector2:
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
