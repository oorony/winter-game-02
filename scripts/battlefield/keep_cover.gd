class_name KeepCover
extends TownArt
## 본성 뒤에 선 유닛 위에 본성과 그 앞의 집을 한 번 더 덮는다. 유닛의 둘레만 성벽(WallCover)처럼 옅어서 비쳐 보인다.
## 가려진 유닛이 없으면 아무것도 덮지 않는다.

## 원의 안쪽에 본성이 남는 정도. 1이면 옅어지지 않는다
@export_range(0.0, 1.0) var strength: float = 0.5


## standing: 전장에 서 있는 모든 것. 뒤에 있는 것부터.
## 본성 그림의 네모 안만 덮는다. 밖까지 그리면 덮지 않는 앞쪽 집을 가린다
func show_keep(standing: Array[Thing]) -> void:
	var keep: int = standing.find_custom(func(thing: Thing) -> bool: return thing.building == &"castle")
	var pieces: Array[Thing] = []
	for thing: Thing in standing.slice(keep):
		if thing.body.intersects(standing[keep].body):
			var piece: Thing = Thing.new()
			piece.texture = thing.texture
			piece.body = thing.body.intersection(standing[keep].body)
			piece.region = Rect2(thing.region.position + piece.body.position - thing.body.position, piece.body.size)
			pieces.append(piece)
	show_things(pieces)


## 가려진 유닛마다의 원 (도트)
func show_circles(circles: PackedVector3Array) -> void:
	visible = not circles.is_empty()
	WallCover.paint(material, circles, strength)


## 본성 그림이 차지하는 네모 (전투의 좌표)
static func picture() -> Rect2:
	var rect: Rect2 = TownLayout.to_rect(TownLayout.data["castle"]["rect"])
	return Rect2(rect.position * Town.DOT - FieldSpot.OFFSET, rect.size * Town.DOT)


## 이 자리에 선 유닛이 본성에 가려지는지. 본성이 땅에 닿은 아래쪽 끝보다 뒤에 있으면 가려진다
static func hides(feet: Vector2, body_radius: float) -> bool:
	var rect: Rect2 = picture()
	return feet.y > rect.position.y and feet.y < Field.KEEP_BASE.end.y and feet.x > rect.position.x - body_radius and feet.x < rect.end.x + body_radius
