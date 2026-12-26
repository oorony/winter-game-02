class_name Battlefield
extends Node2D
## 전장을 네모로 그린다. 위치는 전부 Field에서 가져오고, 여기서는 크기와 색만 정한다.

@export_group("크기")
@export var wall_thickness: float = 80.0
@export var keep_size: Vector2 = Vector2(260.0, 220.0)
## 화면이 움직이는 것이 보이도록 바닥에 긋는 줄의 간격
@export var grid_step: float = 100.0

@export_group("색")
@export var enemy_ground_color: Color = Color("4a4038")
@export var village_ground_color: Color = Color("46573a")
@export var grid_color: Color = Color(0.0, 0.0, 0.0, 0.12)
@export var wall_color: Color = Color("8b8f98")
@export var gate_color: Color = Color("6b4526")
@export var wall_line_color: Color = Color(0.0, 0.0, 0.0, 0.35)
@export var keep_color: Color = Color("b08d3c")


func _draw() -> void:
	draw_rect(Rect2(0.0, 0.0, Field.SIZE.x, Field.WALL_Y), enemy_ground_color)
	draw_rect(Rect2(0.0, Field.WALL_Y, Field.SIZE.x, Field.SIZE.y - Field.WALL_Y), village_ground_color)
	_draw_grid()
	_draw_centered(Vector2(Field.SIZE.x / 2.0, Field.WALL_Y), Vector2(Field.SIZE.x, wall_thickness), wall_color)
	_draw_centered(Vector2(Field.GATE_X, Field.WALL_Y), Vector2(Field.wall_cell_width() * Field.GATE_CELLS, wall_thickness), gate_color)
	for cell: int in range(1, Field.WALL_CELLS):
		_draw_centered(Vector2(Field.wall_cell_width() * cell, Field.WALL_Y), Vector2(4.0, wall_thickness), wall_line_color)
	_draw_centered(Field.KEEP, keep_size, keep_color)


func _draw_grid() -> void:
	var x: float = grid_step
	while x < Field.SIZE.x:
		draw_line(Vector2(x, 0.0), Vector2(x, Field.SIZE.y), grid_color, 2.0)
		x += grid_step
	var y: float = grid_step
	while y < Field.SIZE.y:
		draw_line(Vector2(0.0, y), Vector2(Field.SIZE.x, y), grid_color, 2.0)
		y += grid_step


func _draw_centered(center: Vector2, size: Vector2, color: Color) -> void:
	draw_rect(Rect2(center - size / 2.0, size), color)
