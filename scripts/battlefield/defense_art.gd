class_name DefenseArt
extends RefCounted
## 전투 화면의 방어시설을 임시 도형으로 그린다. 그림이 생기면 바꾼다. 적은 화면 위쪽에서 오므로 모두 위를 본다.

## 시설마다 그리는 크기 (px). 차지하는 칸보다 조금 작다
const SIZES: Dictionary[StringName, Vector2] = {
	&"ballista": Vector2(66.0, 62.0), &"catapult": Vector2(62.0, 66.0), &"cannon": Vector2(58.0, 38.0),
	&"barricade": Vector2(46.0, 32.0), &"oil": Vector2(28.0, 30.0),
}
## 탄 병사가 없어서 움직이지 않는 시설의 색
const IDLE_SHADE: Color = Color(0.5, 0.5, 0.55)
const EDGE: Color = Color("1a1a1a")
const WOOD: Color = Color("a8743f")
const DARK_WOOD: Color = Color("6b4526")
const IRON: Color = Color("8d9aa8")
const STONE: Color = Color("b9b4a8")
const SMOKE: Color = Color("d8d4cc")
const FIRE: Color = Color("ffb04d")
const HURT: Color = Color("ff3b30")


static func draw(canvas: CanvasItem, id: StringName, box: Rect2, shade: Color = Color.WHITE) -> void:
	var middle: Vector2 = box.get_center()
	match id:
		&"ballista":
			_beam(canvas, Vector2(middle.x, box.position.y + 8.0), Vector2(middle.x, box.end.y - 4.0), 12.0, WOOD * shade)
			var bow: PackedVector2Array = [Vector2(box.position.x + 3.0, middle.y + 4.0), Vector2(middle.x - 18.0, box.position.y + 13.0), Vector2(middle.x + 18.0, box.position.y + 13.0), Vector2(box.end.x - 3.0, middle.y + 4.0)]
			canvas.draw_polyline(bow, EDGE, 11.0)
			canvas.draw_polyline(bow, DARK_WOOD * shade, 7.0)
			canvas.draw_polyline([bow[0], Vector2(middle.x, box.end.y - 14.0), bow[3]], Color("efe8d2") * shade, 2.0)
			canvas.draw_line(Vector2(middle.x, box.end.y - 14.0), Vector2(middle.x, box.position.y + 6.0), IRON * shade, 4.0)
			canvas.draw_colored_polygon([Vector2(middle.x, box.position.y - 4.0), Vector2(middle.x + 7.0, box.position.y + 9.0), Vector2(middle.x - 7.0, box.position.y + 9.0)], IRON * shade)
		&"catapult":
			for side: float in [box.position.x + 9.0, box.end.x - 9.0]:
				_beam(canvas, Vector2(side, box.position.y + 12.0), Vector2(side, box.end.y - 4.0), 10.0, DARK_WOOD * shade)
			_beam(canvas, Vector2(box.position.x + 4.0, middle.y), Vector2(box.end.x - 4.0, middle.y), 9.0, WOOD * shade)
			_beam(canvas, Vector2(middle.x, box.position.y + 16.0), Vector2(middle.x, box.end.y - 10.0), 8.0, WOOD * shade)
			_ball(canvas, Vector2(middle.x, box.position.y + 13.0), 12.0, STONE * shade)
		&"cannon":
			for side: float in [box.position.x + 9.0, box.end.x - 9.0]:
				_ball(canvas, Vector2(side, box.end.y - 10.0), 9.0, DARK_WOOD * shade)
			_beam(canvas, Vector2(middle.x, box.position.y + 2.0), Vector2(middle.x, box.end.y - 6.0), 20.0, Color("4a4f58") * shade)
			_ball(canvas, Vector2(middle.x, box.position.y + 4.0), 8.0, EDGE)
		&"barricade":
			for at: float in [box.position.x + 9.0, box.end.x - 9.0]:
				_beam(canvas, Vector2(at - 9.0, box.end.y), Vector2(at + 9.0, box.position.y), 5.0, WOOD * shade)
				_beam(canvas, Vector2(at + 9.0, box.end.y), Vector2(at - 9.0, box.position.y), 5.0, DARK_WOOD * shade)
			_beam(canvas, Vector2(box.position.x, middle.y), Vector2(box.end.x, middle.y), 6.0, WOOD * shade)
		_:
			_ball(canvas, middle + Vector2(0.0, 2.0), box.size.x / 2.0 - 2.0, Color("3c3f46") * shade)
			_beam(canvas, Vector2(box.position.x + 1.0, box.position.y + 7.0), Vector2(box.end.x - 1.0, box.position.y + 7.0), 6.0, Color("565b64") * shade)


## 큰 화살. 화살 끝이 at이고 way 쪽으로 난다
static func draw_bolt(canvas: CanvasItem, at: Vector2, way: Vector2) -> void:
	var tail: Vector2 = at - way * 50.0
	var side: Vector2 = way.orthogonal() * 9.0
	canvas.draw_line(tail - way * 2.0, at, EDGE, 10.0)
	canvas.draw_line(tail, at, WOOD, 6.0)
	canvas.draw_colored_polygon([at + way * 11.0, at - way * 13.0 + side * 1.3, at - way * 13.0 - side * 1.3], EDGE)
	canvas.draw_colored_polygon([at + way * 7.0, at - way * 10.0 + side, at - way * 10.0 - side], IRON)


## 바위나 대포알
static func draw_ball(canvas: CanvasItem, at: Vector2, is_stone: bool) -> void:
	_ball(canvas, at, 12.0 if is_stone else 8.0, STONE if is_stone else Color("4a4f58"))


## 대포를 쏠 때 포구의 불꽃과 앞으로 퍼지는 연기. progress: 0에서 시작해 1이면 사라진다
static func draw_muzzle(canvas: CanvasItem, at: Vector2, way: Vector2, progress: float) -> void:
	var fade: float = 1.0 - progress
	for i: int in 5:
		var spread: Vector2 = way.rotated((i - 2) * 0.35) * (14.0 + 44.0 * progress)
		canvas.draw_circle(at + spread, 9.0 + 10.0 * progress, Color(SMOKE, fade * 0.7))
	if progress < 0.35:
		canvas.draw_circle(at + way * 12.0, 17.0, FIRE)
		canvas.draw_circle(at + way * 9.0, 9.0, Color.WHITE)


## 반동으로 성벽 칸이 닳을 때: 칸이 붉게 번쩍이고 윗변을 따라 돌가루가 떨어진다
static func draw_dust(canvas: CanvasItem, box: Rect2, progress: float) -> void:
	var fade: float = 1.0 - progress
	canvas.draw_rect(box, Color(HURT, fade * 0.18))
	for i: int in 9:
		# 칸 안에 고르게, 저마다 조금 다른 빠르기로 떨어진다
		var spot: Vector2 = box.position + Vector2(box.size.x * (i + 0.5) / 9.0, box.size.y * (0.2 + (0.35 + 0.1 * (i % 4)) * progress))
		var size: Vector2 = Vector2.ONE * (6.0 + 2.0 * (i % 3))
		canvas.draw_rect(Rect2(spot, size).grow(2.0), Color(EDGE, fade))
		canvas.draw_rect(Rect2(spot, size), Color(STONE, fade))


static func _beam(canvas: CanvasItem, from: Vector2, to: Vector2, width: float, color: Color) -> void:
	var way: Vector2 = from.direction_to(to) * 2.0
	canvas.draw_line(from - way, to + way, EDGE, width + 4.0)
	canvas.draw_line(from, to, color, width)


static func _ball(canvas: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	canvas.draw_circle(at, radius + 2.0, EDGE)
	canvas.draw_circle(at, radius, color)
	canvas.draw_circle(at - Vector2.ONE * radius * 0.3, radius * 0.35, color.lightened(0.3))
