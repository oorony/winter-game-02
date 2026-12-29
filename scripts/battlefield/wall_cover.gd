class_name WallCover
extends Node2D
## 전장의 정면 성벽. 다친 모습의 규칙은 마을과 같은 WallArt를 쓴다.
## 성벽 뒤에 가려진 유닛의 둘레는 셰이더(wall_cover.gdshader)가 옅게 한다.

const PICTURES: Dictionary[StringName, Texture2D] = {
	WallArt.WHOLE: preload("res://assets/art/town/cover_whole.png"),
	&"crack1": preload("res://assets/art/town/cover_crack1.png"),
	&"crack2": preload("res://assets/art/town/cover_crack2.png"),
	&"crack3": preload("res://assets/art/town/cover_crack3.png"),
	WallArt.HOLE: preload("res://assets/art/town/cover_hole.png"),
	WallArt.DOWN: preload("res://assets/art/town/cover_down.png"),
	WallArt.DOWN_EDGE: preload("res://assets/art/town/cover_down_edge.png"),
}
## 몸보다 이만큼 넓게 옅어진다 (도트)
const CIRCLE_ROOM: float = 9.0
## 셰이더가 한 번에 받는 원의 수
const MOST_CIRCLES: int = 256
## 원의 가장자리에서 안쪽으로 [이만큼까지는(도트), 옅어지는 정도를 이만큼 줄임]. 안쪽일수록 더 옅다
const RINGS: Array[Vector2] = [Vector2(2.0, 0.6), Vector2(5.0, 0.35)]

## 원의 안쪽에 성벽이 남는 정도. 1이면 옅어지지 않는다
@export_range(0.0, 1.0) var strength: float = 0.5

var _looks: Array[StringName] = []
## 가려진 유닛마다 (가운데 x, 가운데 y, 반지름). 단위는 도트
var _circles: PackedVector3Array = []


func show_wall(wall: BattleWall) -> void:
	var looks: Array[StringName] = WallArt.looks_of(wall)
	if looks != _looks:
		_looks = looks
		queue_redraw()


func show_circles(circles: PackedVector3Array) -> void:
	if circles == _circles:
		return
	_circles = circles
	paint(material, circles, strength)


## 셰이더에 원을 넘긴다. inside: 원의 안쪽에 그림이 남는 정도
static func paint(shader: ShaderMaterial, circles: PackedVector3Array, inside: float) -> void:
	circles = circles.slice(0, MOST_CIRCLES)
	shader.set_shader_parameter(&"circle_count", circles.size())
	shader.set_shader_parameter(&"strength", inside)
	if not circles.is_empty():
		shader.set_shader_parameter(&"circles", circles)


## 유닛의 몸(px)을 둘러싸는 원 (도트)
static func circle_of(body: Rect2) -> Vector3:
	var middle: Vector2 = body.get_center() / Town.DOT
	return Vector3(middle.x, middle.y, maxf(body.size.x, body.size.y) / 2.0 / Town.DOT + CIRCLE_ROOM)


## 이 도트에 성벽이 남는 정도. 셰이더와 같은 규칙이고, 테스트와 캡처 비교에 쓴다.
## 원이 겹치면 곱하지 않고 가장 옅은 값 하나만 쓴다
static func left_at(dot: Vector2, circles: PackedVector3Array, inside: float) -> float:
	var left: float = 1.0
	for circle: Vector3 in circles:
		var depth: float = circle.z - dot.distance_to(Vector2(circle.x, circle.y))
		if depth > RINGS[1].x:
			left = minf(left, inside)
		elif depth > RINGS[0].x:
			left = minf(left, lerpf(inside, 1.0, RINGS[1].y))
		elif depth > 0.0:
			left = minf(left, lerpf(inside, 1.0, RINGS[0].y))
	return left


func _draw() -> void:
	WallArt.draw(self, _looks, PICTURES, WallArt.corner())
