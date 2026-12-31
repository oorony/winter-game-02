class_name SoldierArt
extends RefCounted
## 일반 병사의 도트 그림. 무엇이 몇 장인지는 soldiers.json에 적혀 있다.
## 병사마다 그림 한 장이고, 줄은 보는 쪽(WAYS), 칸은 왼쪽부터 서기 1장, 걷기, 공격이다.
## 전투를 바꾸지 않는다. 공격은 다시 때리기까지 남은 시간을 보고, 때리는 순간에 맞는 장이 나오게 고른다.

## 보는 쪽. 아래부터 시계 방향이고 그림의 줄 순서와 같다
enum Way { S, SW, W, NW, N, NE, E, SE }

const SHEET: JSON = preload("res://assets/art/units/soldiers.json")
const SHADOW: Texture2D = preload("res://assets/art/units/soldier_shadow.png")
const PICTURES: Dictionary[StringName, Texture2D] = {
	&"slasher": preload("res://assets/art/units/slasher.png"), &"piercer": preload("res://assets/art/units/piercer.png"),
	&"crusher": preload("res://assets/art/units/crusher.png"), &"short_bowman": preload("res://assets/art/units/short_bowman.png"),
	&"long_bowman": preload("res://assets/art/units/long_bowman.png"),
}
## 쏘는 병사의 화살. 칸은 날아가는 쪽 32개(아래부터 시계 방향)이고, 화살촉의 끝이 칸의 가운데다
const ARROWS: Dictionary[StringName, Texture2D] = {
	&"short_bowman": preload("res://assets/art/units/short_bowman_arrow.png"), &"long_bowman": preload("res://assets/art/units/long_bowman_arrow.png"),
}
## 무기를 뺀 몸의 크기 (px). 누르는 곳과 체력 줄의 자리가 이것을 따른다
const BODY: Vector2 = Vector2(24.0, 50.0)
## 그림자의 투명도. 마을의 그림자와 같다
const SHADOW_SHADE: Color = Color(1.0, 1.0, 1.0, 110.0 / 255.0)
## 서 있는 장
const STAND: int = 0
## 이보다 적게 틀었으면 보던 쪽을 그대로 본다 (도). 두 쪽의 사이에서 왔다 갔다 하지 않게 한다
const TURN_ANGLE: float = 30.0
## 카드의 작은 그림에서 머리 위로 비울 칸 (도트)
const PORTRAIT_TOP: float = 17.0

static var _cell: float = SHEET.data["cell"]
static var _foot: Vector2 = Vector2(SHEET.data["foot"][0], SHEET.data["foot"][1])


static func has(unit: UnitData) -> bool:
	return unit.id in PICTURES


## direction을 향한 쪽. before를 보고 있었으면 조금 튼 것은 따르지 않는다
static func way_of(direction: Vector2, before: Way = Way.N) -> Way:
	if direction.is_zero_approx():
		return before
	var looking: Vector2 = Vector2.DOWN.rotated(before * PI / 4.0)
	if absf(looking.angle_to(direction)) <= deg_to_rad(TURN_ANGLE):
		return before
	return posmod(roundi(Vector2.DOWN.angle_to(direction) / (PI / 4.0)), Way.size()) as Way


## 걸은 거리에 맞는 걷기 장. 발이 땅에서 미끄러지지 않는다
static func walk_frame(id: StringName, walked: float) -> int:
	var facts: Dictionary = SHEET.data["soldiers"][id]
	return 1 + posmod(floori(walked / facts["stride"] * facts["walk"]), int(facts["walk"]))


## 다시 때리기까지 left초 남았을 때의 공격 장. 막 때렸으면(left == cooldown) 맞는 장이고, 다 기다리면 그 바로 앞 장이다.
## 공격 간격이 그림의 길이와 다르면 그림을 늘리거나 줄여서 맞춘다
static func attack_frame(id: StringName, left: float, cooldown: float) -> int:
	var facts: Dictionary = SHEET.data["soldiers"][id]
	var times: Array = facts["attack"]
	var total: float = times.reduce(func(sum: float, time: float) -> float: return sum + time, 0.0)
	var at: float = fposmod(_hit_time(facts) + (1.0 - left / cooldown) * total, total)
	var frame: int = 0
	while frame < times.size() - 1 and at >= times[frame] - 0.01:
		at -= times[frame]
		frame += 1
	return 1 + int(facts["walk"]) + frame


## 때리려고 무기를 드는 중인지. 아니면 때린 뒤의 동작이다
static func is_winding_up(id: StringName, left: float, cooldown: float) -> bool:
	var facts: Dictionary = SHEET.data["soldiers"][id]
	return left / cooldown <= _hit_time(facts) / facts["attack"].reduce(func(sum: float, time: float) -> float: return sum + time, 0.0)


## feet: 발의 자리 (px)
static func draw(canvas: CanvasItem, id: StringName, feet: Vector2, way: Way, frame: int) -> void:
	var from: Rect2 = Rect2(Vector2(frame, way) * _cell, Vector2.ONE * _cell)
	# 자리를 한 픽셀에 맞춰서 도트가 뭉개지지 않게 한다
	canvas.draw_texture_rect_region(PICTURES[id], Rect2((feet - _foot * Town.DOT).round(), from.size * Town.DOT), from)


## strength: 1이면 보통 그림자, 0이면 없음
static func draw_shadow(canvas: CanvasItem, feet: Vector2, strength: float = 1.0) -> void:
	var size: Vector2 = SHADOW.get_size() * Town.DOT
	canvas.draw_texture_rect(SHADOW, Rect2((feet + Vector2(4.0, 0.0) - size / 2.0).round(), size), false, Color(SHADOW_SHADE, SHADOW_SHADE.a * strength))


## 화살. tip: 화살촉의 끝 (px)
static func draw_arrow(canvas: CanvasItem, id: StringName, tip: Vector2, heading: Vector2) -> void:
	var cell: float = SHEET.data["arrow"]["cell"]
	var from: Rect2 = Rect2(Vector2(arrow_column(heading, SHEET.data["arrow"]["ways"]), 0.0) * cell, Vector2.ONE * cell)
	canvas.draw_texture_rect_region(ARROWS[id], Rect2((tip - from.size * Town.DOT / 2.0).round(), from.size * Town.DOT), from)


## 날아가는 쪽에 가장 가까운 화살 그림의 칸. 돌리면 도트가 뭉개져서 쪽마다 따로 그렸다. 정예의 화살도 쓴다
static func arrow_column(heading: Vector2, ways: int) -> int:
	return posmod(roundi(Vector2.DOWN.angle_to(heading) / TAU * ways), ways)


## 카드에 넣는 앞모습. 도트 크기를 지키려고 줄이지 않고, 칸이 작으면 머리와 어깨만 보인다
static func draw_portrait(canvas: CanvasItem, id: StringName, box: Rect2) -> void:
	var room: Vector2 = (box.size / Town.DOT).floor().min(Vector2.ONE * (_foot.y + 4.0 - PORTRAIT_TOP))
	var from: Rect2 = Rect2(Vector2(_foot.x - floorf(room.x / 2.0), PORTRAIT_TOP), room)
	canvas.draw_texture_rect_region(PICTURES[id], Rect2((box.get_center() - room * Town.DOT / 2.0).round(), room * Town.DOT), from)


static func _hit_time(facts: Dictionary) -> float:
	return facts["attack"].slice(0, int(facts["hit"])).reduce(func(sum: float, time: float) -> float: return sum + time, 0.0)
