class_name TownCarry
extends Node2D
## 들고 있는 건물을 그린다: 마우스를 따라 떠 있는 건물과, 놓일 자리의 땅 네모. 들고 놓는 것은 Town이 정한다. 자리는 도트다.

## 떠 있는 높이
const LIFT: Vector2 = Vector2(0.0, -8.0)
const GOOD_COLOR: Color = Color(0.45, 1.0, 0.5)
const BAD_COLOR: Color = Color(1.0, 0.3, 0.25)
const SHADOW_COLOR: Color = Color(1.0, 1.0, 1.0, 0.43)

## 들고 있는 건물의 이름. 없으면 비어 있다
var building: StringName = &""
## 마우스가 가리키는 자리와, 놓으면 실제로 서는 자리. 놓을 곳이 없으면 target은 Vector2.INF
var wanted: Vector2 = Vector2.INF
var target: Vector2 = Vector2.INF
var _picture: TownArt.Thing


func is_on() -> bool:
	return building != &""


func pick_up(new_building: StringName) -> void:
	building = new_building
	wanted = Vector2.INF
	target = Vector2.INF
	queue_redraw()


func aim(new_wanted: Vector2, new_target: Vector2) -> void:
	wanted = new_wanted
	_picture = TownArt.building_at(building, wanted)
	target = new_target
	queue_redraw()


func put_down() -> void:
	pick_up(&"")


func can_drop() -> bool:
	return is_on() and target != Vector2.INF


func _draw() -> void:
	if not is_on() or wanted == Vector2.INF:
		return
	var color: Color = GOOD_COLOR if can_drop() else BAD_COLOR
	var land: Rect2 = TownLayout.land(building, target if can_drop() else wanted)
	draw_rect(land, Color(color, 0.35))
	draw_rect(land, color, false, 1.0)
	draw_texture_rect_region(_picture.shadow, Rect2(_picture.shadow_at, _picture.shadow_region.size), _picture.shadow_region, SHADOW_COLOR)
	draw_texture_rect_region(_picture.texture, Rect2(_picture.body.position + LIFT, _picture.body.size), _picture.region, Color.WHITE if can_drop() else Color(1.0, 0.55, 0.5, 0.85))
