class_name TownGround
extends Control
## 마을의 땅, 성벽, 성문, 산. 그림 한 장이다.

const PICTURE: Texture2D = preload("res://assets/art/town/ground.png")


func _draw() -> void:
	draw_texture_rect(PICTURE, Rect2(Vector2.ZERO, size), false)
