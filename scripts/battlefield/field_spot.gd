class_name FieldSpot
extends RefCounted
## 전투의 좌표(Field)를 마을 그림 위의 자리(px)로 바꾼다. 화면에 그리는 것과 누르는 자리는 모두 이것만 쓴다.
## 전투의 좌표는 발의 자리다. 몸은 그 위로 그린다.

const OFFSET: Vector2 = Vector2(560.0, 120.0)
## 성벽 위의 유닛은 성벽의 높이만큼 올려 그려야 윗길에 선다
const WALL_LIFT: float = 176.0


## lift: 땅에서 떠 있는 높이 (px)
static func of(at: Vector2, lift: float = 0.0) -> Vector2:
	return at + OFFSET - Vector2(0.0, lift)


## 배치 구역이 보이는 네모
static func zone_rect(zone: Zone) -> Rect2:
	return Rect2(of(zone.rect.position, WALL_LIFT if zone.kind == Combat.ZoneKind.WALL else 0.0), zone.rect.size)


## 화면에서 누른 자리가 전투의 어디인지. 성벽의 윗길이면 성벽 위로 본다
static func to_field(point: Vector2) -> Vector2:
	var on_wall: Vector2 = point - OFFSET + Vector2(0.0, WALL_LIFT)
	return on_wall if absf(on_wall.y - Field.WALL_Y) <= Placement.ZONE_HEIGHT / 2.0 else point - OFFSET
