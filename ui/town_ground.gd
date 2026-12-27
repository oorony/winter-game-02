class_name TownGround
extends Control
## 마을의 땅과 길. 성벽 밖은 어둡다. 그림은 임시로 코드에서 그린다. 에셋이 정해지면 바꾼다.

@export var ground_color: Color = Color("47583a")
@export var outside_color: Color = Color("2f3b2a")
@export var road_color: Color = Color("8a7a5c")


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), outside_color)
	var middle: Vector2 = TownWall.CENTER
	# 정면이 곧으므로 둥근 땅의 위쪽을 잘라 낸다
	var front: Rect2 = TownWall.front_rect()
	var turn: float = (Vector2(front.end.x, front.get_center().y) - middle).angle()
	var shape: PackedVector2Array = []
	for i: int in 25:
		shape.append(middle + Vector2.from_angle(turn * i / 24.0) * TownWall.RADIUS)
	for i: int in 25:
		shape.append(middle + Vector2.from_angle(-PI - turn * (24 - i) / 24.0) * TownWall.RADIUS)
	draw_colored_polygon(shape, ground_color)
	draw_rect(Rect2(middle.x - TownWall.RADIUS, middle.y, TownWall.RADIUS * 2.0, size.y - middle.y), ground_color)
	draw_rect(Rect2(middle.x - 24.0, front.position.y, 48.0, 300.0), road_color)
	draw_rect(Rect2(middle.x - 400.0, 468.0, 800.0, 36.0), road_color)
