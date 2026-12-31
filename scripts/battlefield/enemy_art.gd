class_name EnemyArt
extends RefCounted
## 적의 도트 그림. 무엇이 몇 장인지는 enemies.json에 적혀 있다. 줄은 병사(SoldierArt)와 같은 보는 쪽 8개다.
## 병사와 달리 맞는 동작과 죽는 동작이 있다. 그 그림은 줄 8개씩 한 묶음이고, 묶음은 어디에서 맞았는지다.
## 전투를 바꾸지 않는다. 언제 맞고 죽는지는 전투가 정하고, 그림은 거기에 맞춘다.

## 맞는 동작: 옆에서 맞고 밀림, 밑에서 올려 맞아 떠오름, 머리를 찍혀 주저앉음
enum Hurt { SIDE, UP, HEAD }

const SHEET: JSON = preload("res://assets/art/units/enemies/enemies.json")
## 적마다 [움직임(서기 1장, 걷기, 공격), 옆에서 맞기, 올려 맞기와 머리, 죽음]
const PICTURES: Dictionary[StringName, Array] = {
	&"skeleton": [preload("res://assets/art/units/enemies/skeleton.png"), preload("res://assets/art/units/enemies/skeleton_hit.png"), preload("res://assets/art/units/enemies/skeleton_smash.png"), preload("res://assets/art/units/enemies/skeleton_death.png")],
	&"tall_skeleton": [preload("res://assets/art/units/enemies/tall_skeleton.png"), preload("res://assets/art/units/enemies/tall_skeleton_hit.png"), preload("res://assets/art/units/enemies/tall_skeleton_smash.png"), preload("res://assets/art/units/enemies/tall_skeleton_death.png")],
	&"skeleton_archer": [preload("res://assets/art/units/enemies/skeleton_archer.png"), preload("res://assets/art/units/enemies/skeleton_archer_hit.png"), preload("res://assets/art/units/enemies/skeleton_archer_smash.png"), preload("res://assets/art/units/enemies/skeleton_archer_death.png")],
}
## 쏘는 적의 화살. 칸과 가운데는 병사의 화살과 같다
const ARROWS: Dictionary[StringName, Texture2D] = {&"skeleton_archer": preload("res://assets/art/units/enemies/skeleton_archer_arrow.png")}
## 올려 맞기와 죽음의 묶음에서 머리를 찍힌 그림의 자리. 앞, 오른쪽, 뒤, 왼쪽의 다음이다
const HEAD_BLOCK: int = 4
## 다시 때리기까지 이만큼 남으면 맞는 동작을 그만두고 때린다 (초)
const STRIKE_ROOM: float = 0.25
## 막 맞은 동안과, 그 바로 뒤의 짧은 동안의 투명도
const STRUCK_SHADE: float = 0.45
const FADING_SHADE: float = 0.75
const FADING_TIME: float = 0.02
## 맞은 동안 떨리는 간격 (초)
const SHAKE_GAP: float = 0.02

static var _cell: float = SHEET.data["cell"]
static var _foot: Vector2 = Vector2(SHEET.data["foot"][0], SHEET.data["foot"][1])


## 강한 적은 자리를 여러 칸 차지한다. 도트는 키우지 않으므로 보통 적의 그림을 쓰지 않는다
static func has(unit: UnitData) -> bool:
	return unit.id in PICTURES and unit.slot_cost == 1


## 무기를 뺀 몸의 크기 (px)
static func body_of(id: StringName) -> Vector2:
	var body: Array = _facts(id)["body"]
	return Vector2(body[0], body[1]) * Town.DOT


## 걸은 거리에 맞는 걷기 장
static func walk_frame(id: StringName, walked: float) -> int:
	var facts: Dictionary = _facts(id)
	return 1 + posmod(floori(walked / facts["stride"] * facts["walk"]), int(facts["walk"]))


## 다시 때리기까지 left초 남았을 때의 공격 장. 막 때렸으면 맞는 장이고, 다 기다리면 그 바로 앞 장이다. 공격 간격에 맞춰 늘리거나 줄인다
static func attack_frame(id: StringName, left: float, cooldown: float) -> int:
	var facts: Dictionary = _facts(id)
	var times: Array = facts["attack"]
	var total: float = _sum(times)
	var at: float = fposmod(_sum(times.slice(0, int(facts["hit"]))) + (1.0 - left / cooldown) * total, total)
	return 1 + int(facts["walk"]) + _frame_at(times, at)


## 맞은 몸의 어느 쪽인지. 앞이 0이고 오른쪽 앞, 오른쪽, 뒤, 왼쪽의 차례로 8개다
## blow: 때린 쪽에서 맞은 쪽으로 가는 방향, facing: 맞은 적이 보는 쪽
static func side_of(blow: SoldierArt.Way, facing: SoldierArt.Way) -> int:
	var ways: int = SoldierArt.Way.size()
	return posmod(blow + ways / 2 - facing, ways)


## 맞는 동작의 길이 (초)
static func hurt_time(hurt: Hurt) -> float:
	return _sum(_hurt_times(hurt)) / 1000.0


## 죽는 동작의 길이 (초). 끝에서 옅어지며 사라진다
static func death_time() -> float:
	return _sum(SHEET.data["death"]["times"]) / 1000.0


## feet: 발의 자리 (px)
static func draw(canvas: CanvasItem, id: StringName, feet: Vector2, way: SoldierArt.Way, frame: int, shade: float = 1.0) -> void:
	_draw_cell(canvas, PICTURES[id][0], Vector2(frame, way), _cell, _foot, feet, shade)


## side: side_of()가 준 쪽, age: 동작이 시작되고 지난 시간 (초)
static func draw_hurt(canvas: CanvasItem, id: StringName, feet: Vector2, way: SoldierArt.Way, hurt: Hurt, side: int, age: float, shade: float = 1.0) -> void:
	var block: int = side if hurt == Hurt.SIDE else _block_of(hurt, side)
	var spot: Vector2 = Vector2(_frame_at(_hurt_times(hurt), age * 1000.0), block * SoldierArt.Way.size() + way)
	_draw_cell(canvas, PICTURES[id][1 if hurt == Hurt.SIDE else 2], spot, _cell, _foot, feet, shade)


## 뼈가 그 자리에서 부서지며 맞은 반대쪽으로 흩어진다
static func draw_death(canvas: CanvasItem, id: StringName, feet: Vector2, way: SoldierArt.Way, hurt: Hurt, side: int, age: float, shade: float = 1.0) -> void:
	var facts: Dictionary = SHEET.data["death"]
	var spot: Vector2 = Vector2(_frame_at(facts["times"], age * 1000.0), _block_of(hurt, side) * SoldierArt.Way.size() + way)
	var fade: float = clampf((death_time() - age) * 1000.0 / facts["fade"], 0.0, 1.0)
	_draw_cell(canvas, PICTURES[id][3], spot, facts["cell"], Vector2(facts["foot"][0], facts["foot"][1]), feet, shade * fade)


## 맞은 뒤 age초가 지났을 때의 투명도. stop: 때린 쪽이 멈추는 시간. 하얗게 번쩍이지 않고 비쳐 보인다
static func shade_at(age: float, stop: float) -> float:
	if age < stop:
		return STRUCK_SHADE
	return FADING_SHADE if age < stop + FADING_TIME else 1.0


## 맞은 동안 좌우로 떨리는 거리 (px). 도트 한 칸씩이고 멈춤이 끝나면 0
static func shake_at(age: float, stop: float) -> Vector2:
	if age >= stop:
		return Vector2.ZERO
	return Vector2(Town.DOT if floori(age / SHAKE_GAP) % 2 == 0 else -Town.DOT, 0.0)


## 쏘기 바로 앞 장에서 화살촉이 있는 곳. 발에서 잰 거리 (px)
static func muzzle_of(id: StringName, way: SoldierArt.Way) -> Vector2:
	var spot: Array = _facts(id)["muzzle"][way]
	return Vector2(spot[0], spot[1]) * Town.DOT


## 화살. tip: 화살촉의 끝 (px)
static func draw_arrow(canvas: CanvasItem, id: StringName, tip: Vector2, heading: Vector2) -> void:
	var cell: float = SHEET.data["arrow"]["cell"]
	_draw_cell(canvas, ARROWS[id], Vector2(SoldierArt.arrow_column(heading, SHEET.data["arrow"]["ways"]), 0.0), cell, Vector2.ONE * cell / 2.0, tip, 1.0)


## 올려 맞기와 죽음은 네 쪽뿐이라, 비스듬히 맞은 것은 앞과 뒤에 넣는다
static func _block_of(hurt: Hurt, side: int) -> int:
	return HEAD_BLOCK if hurt == Hurt.HEAD else [0, 0, 1, 2, 2, 2, 3, 0][side]


static func _hurt_times(hurt: Hurt) -> Array:
	return SHEET.data["hurt"][["side", "up", "head"][hurt]]


static func _facts(id: StringName) -> Dictionary:
	return SHEET.data["enemies"][id]


static func _sum(times: Array) -> float:
	return times.reduce(func(sum: float, time: float) -> float: return sum + time, 0.0)


## at ms에 보일 장. 끝났으면 마지막 장
static func _frame_at(times: Array, at: float) -> int:
	var frame: int = 0
	while frame < times.size() - 1 and at >= times[frame] - 0.01:
		at -= times[frame]
		frame += 1
	return frame


static func _draw_cell(canvas: CanvasItem, picture: Texture2D, spot: Vector2, cell: float, middle: Vector2, at: Vector2, shade: float) -> void:
	var from: Rect2 = Rect2(spot * cell, Vector2.ONE * cell)
	# 자리를 한 픽셀에 맞춰서 도트가 뭉개지지 않게 한다
	canvas.draw_texture_rect_region(picture, Rect2((at - middle * Town.DOT).round(), from.size * Town.DOT), from, Color(1.0, 1.0, 1.0, shade))
