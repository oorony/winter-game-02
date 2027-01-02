class_name BookHeading
extends Control
## 책처럼 생긴 창의 작은 제목. 큰 제목은 밑줄 위에, 작은 제목(is_small)은 줄의 왼쪽에 적는다.

@export var text: String = ""
@export var is_small: bool = false
## 오른쪽 끝에 작게 적을 말
@export var note: String = "":
	set(value):
		note = value
		queue_redraw()


func _draw() -> void:
	if is_small:
		BookArt.text(self, text, Vector2(2.0, 0.0), BookArt.GOLD_LIGHT, BookArt.SMALL)
		var start: float = 10.0 + BookArt.width_of(self, text, BookArt.SMALL)
		BookArt.rect(self, start, 8.0, size.x - start, 2.0, BookArt.GOLD_DARK)
		return
	BookArt.rect(self, 0.0, 36.0, size.x, 2.0, BookArt.INK)
	BookArt.rect(self, 0.0, 34.0, size.x, 2.0, BookArt.GOLD_DARK)
	BookArt.rect(self, 0.0, 34.0, snappedf(BookArt.width_of(self, text) + 12.0, Town.DOT), 2.0, BookArt.GOLD_LIGHT)
	BookArt.text(self, text, Vector2(4.0, 0.0), BookArt.GOLD_LIGHT)
	BookArt.text(self, note, Vector2(0.0, 14.0), BookArt.DIM, BookArt.SMALL, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 2.0)
