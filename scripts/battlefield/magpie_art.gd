class_name MagpieArt
extends RefCounted
## 설오와 까치의 그림. 서기, 걷기, 평타는 다른 정예처럼 EliteArt가 그리고, 여기에는 설오에게만 있는 것이 있다.
## 칸, 장마다의 시간, 거리는 magpie_woman.json에 적혀 있다.

const SHEET: JSON = preload("res://assets/art/units/magpie_woman.json")
const ID: StringName = &"seolo"
## 까치가 날아가 있을 때와, 칼이 강화되어 있을 때의 [서기, 걷기, 평타]
const NO_BIRD: Array[Texture2D] = [
	preload("res://assets/art/units/magpie_woman_no_bird_stand.png"), preload("res://assets/art/units/magpie_woman_no_bird_walk.png"), preload("res://assets/art/units/magpie_woman_no_bird_attack.png"),
]
const GLOW: Array[Texture2D] = [
	preload("res://assets/art/units/magpie_woman_glow_stand.png"), preload("res://assets/art/units/magpie_woman_glow_walk.png"), preload("res://assets/art/units/magpie_woman_attack.png"),
]
## 몸과 같은 칸을 쓰는 동작
const ACTS: Dictionary[StringName, Texture2D] = {
	&"hurt": preload("res://assets/art/units/magpie_woman_hurt.png"), &"no_bird_hurt": preload("res://assets/art/units/magpie_woman_no_bird_hurt.png"),
	&"glow_hurt": preload("res://assets/art/units/magpie_woman_glow_hurt.png"), &"death": preload("res://assets/art/units/magpie_woman_death.png"),
	&"recv": preload("res://assets/art/units/magpie_woman_recv.png"), &"spin": preload("res://assets/art/units/magpie_woman_spin.png"), &"link": preload("res://assets/art/units/magpie_woman_link.png"),
}
const RING: Texture2D = preload("res://assets/art/units/magpie_woman_ring.png")
const DIVE: Texture2D = preload("res://assets/art/units/magpie_dive.png")
const FLY: Texture2D = preload("res://assets/art/units/magpie_fly.png")
const PERCH: Texture2D = preload("res://assets/art/units/magpie_perch.png")
const FEATHER: Texture2D = preload("res://assets/art/units/magpie_feather.png")
## 까치 그림의 줄: 접고 내리꽂기, 반쯤 접기, 펴고 미끄러지기, 날갯짓의 첫 줄
const FOLD: int = 0
const HALF: int = 1
const GLIDE: int = 2
const DIVE_FLAP: int = 3
## 나란히 나는 그림의 줄: 미끄러지기, 기울여 돌기, 날갯짓의 첫 줄
const LEVEL: int = 0
const BANK: int = 1
const FLY_FLAP: int = 2
const FLAPS: int = 6
## 앉은 그림의 칸
const SIT: int = 6
const BOW: int = 7

static var light: Color = Color(SHEET.data["colors"]["light"])
static var middle: Color = Color(SHEET.data["colors"]["middle"])
static var dark: Color = Color(SHEET.data["colors"]["dark"])


static func has(unit: UnitData) -> bool:
	return unit.id == ID


static func facts(name: StringName) -> Dictionary:
	return SHEET.data[name]


static func length_of(act: StringName) -> float:
	return facts(act)["times"].reduce(func(sum: float, ms: float) -> float: return sum + ms, 0.0) / 1000.0


## 동작이 시작되고 age초가 지났을 때의 장
static func frame_at(act: StringName, age: float) -> int:
	var times: Array = facts(act)["times"]
	var left: float = age * 1000.0
	var frame: int = 0
	while frame < times.size() - 1 and left >= times[frame] - 0.01:
		left -= times[frame]
		frame += 1
	return frame


## 강화 평타를 시작하고 age초가 지났을 때 간 거리: (앞으로, 오른쪽으로). 1이면 다 간 것이다
static func went_at(age: float) -> Vector2:
	var spin: Dictionary = facts(&"spin")
	var frame: int = frame_at(&"spin", age)
	var start: float = spin["times"].slice(0, frame).reduce(func(sum: float, ms: float) -> float: return sum + ms, 0.0) / 1000.0
	var part: float = clampf((age - start) * 1000.0 / spin["times"][frame], 0.0, 1.0)
	var now: Array = spin["move"][frame]
	var next: Array = spin["move"][mini(frame + 1, spin["move"].size() - 1)]
	var end: Array = spin["move"][-1]
	return Vector2(lerpf(now[0], next[0], part) / end[0], lerpf(now[1], next[1], part) / end[1])


## block: 맞은 쪽처럼 보는 쪽 8줄씩 묶인 것이 여럿일 때의 묶음
static func draw_act(canvas: CanvasItem, act: StringName, feet: Vector2, way: SoldierArt.Way, frame: int, block: int = 0) -> void:
	var foot: Vector2 = Vector2(SHEET.data["foot"][0], SHEET.data["foot"][1])
	_draw(canvas, ACTS[act], Vector2(frame, block * SoldierArt.Way.size() + way), Vector2.ONE * SHEET.data["cell"], foot, feet)


## 강화 평타의 검기. is_front: 몸의 앞쪽 절반인지. 아직이거나 끝났으면 그리지 않는다
static func draw_ring(canvas: CanvasItem, feet: Vector2, way: SoldierArt.Way, age: float, is_front: bool) -> void:
	var ring: Dictionary = facts(&"spin")["ring"]
	var frame: int = floori((age * 1000.0 - ring["start"]) / ring["ms"])
	if frame < 0 or frame >= ring["count"]:
		return
	var size: Vector2 = Vector2(ring["cell"][0], ring["cell"][1])
	_draw(canvas, RING, Vector2(frame, int(is_front) * SoldierArt.Way.size() + way), size, size / 2.0, feet - Vector2(0.0, ring["above_feet"]) * Town.DOT)


## 오르내리는 까치. heading: 화면에서 가는 쪽, is_lit: 힘을 둘러 빛나는지
static func draw_diving(canvas: CanvasItem, at: Vector2, heading: Vector2, row: int, is_lit: bool) -> void:
	_draw_bird(canvas, DIVE, &"dive", at, heading, row, is_lit)


## 땅과 나란히 나는 까치. heading: 땅 위에서 가는 쪽
static func draw_flying(canvas: CanvasItem, at: Vector2, heading: Vector2, row: int, is_lit: bool) -> void:
	_draw_bird(canvas, FLY, &"fly", at, heading, row, is_lit)


## 내려앉거나 앉아 있는 까치. feet: 발의 자리
static func draw_perched(canvas: CanvasItem, feet: Vector2, looks_right: bool, column: int) -> void:
	_draw(canvas, PERCH, Vector2(column, int(looks_right)), Vector2.ONE * SHEET.data["bird"]["cell"], Vector2.ONE * SHEET.data["bird"]["cell"] / 2.0, feet)


## column: 눕기, 기울기, 서기
static func draw_feather(canvas: CanvasItem, at: Vector2, column: int, is_flipped: bool) -> void:
	var cell: float = SHEET.data["bird"]["feather"]["cell"]
	_draw(canvas, FEATHER, Vector2(column, int(is_flipped)), Vector2.ONE * cell, Vector2.ONE * cell / 2.0, at)


static func _draw_bird(canvas: CanvasItem, picture: Texture2D, kind: StringName, at: Vector2, heading: Vector2, row: int, is_lit: bool) -> void:
	var bird: Dictionary = SHEET.data["bird"]
	var column: int = SoldierArt.arrow_column(heading, bird[kind]["ways"])
	_draw(canvas, picture, Vector2(column, row + int(is_lit) * bird[kind]["lit"]), Vector2.ONE * bird["cell"], Vector2.ONE * bird["cell"] / 2.0, at)


## spot: 그림에서의 칸과 줄, pivot: 칸에서 at에 놓일 자리 (도트)
static func _draw(canvas: CanvasItem, picture: Texture2D, spot: Vector2, size: Vector2, pivot: Vector2, at: Vector2) -> void:
	# 자리를 한 픽셀에 맞춰서 도트가 뭉개지지 않게 한다
	canvas.draw_texture_rect_region(picture, Rect2((at - pivot * Town.DOT).round(), size * Town.DOT), Rect2(spot * size, size))
