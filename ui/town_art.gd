class_name TownArt
extends Node2D
## 마을에 서 있는 것을 앞뒤 순서대로 그린다. 바뀐 때에만 다시 그린다. 자리는 도트이고, 이 노드를 2배로 키워서 띄운다.
## 그림자는 같은 목록을 is_shadow인 노드가 그린다. 겹친 곳이 진해지지 않게 CanvasGroup 안에 둔다.

## 마우스를 올린 건물을 이만큼 밝게 그린다
const LIT_COLOR: Color = Color(1.35, 1.35, 1.2)
const FOLDER: String = "res://assets/art/town/"
const PROPS: Texture2D = preload("res://assets/art/town/props.png")
const PROPS_SHADOW: Texture2D = preload("res://assets/art/town/props_shadow.png")
const RESIDENTS: Texture2D = preload("res://assets/art/town/residents.png")
## 표시 아이콘의 크기 (도트)
const ICON_SIZE: float = 16.0


## 그림 하나
class Thing:
	var texture: Texture2D
	var region: Rect2
	## 그림이 놓이는 네모
	var body: Rect2
	var shadow: Texture2D
	var shadow_region: Rect2
	var shadow_at: Vector2
	## 큰 것이 앞에 온다
	var sort: float = 0.0
	## 건물의 이름. 건물이 아니면 비어 있다
	var building: StringName


@export var is_shadow: bool = false

## 마우스를 올린 건물의 이름
var lit: StringName:
	set(value):
		if lit != value:
			lit = value
			queue_redraw()
var _things: Array[Thing] = []


func show_things(things: Array[Thing]) -> void:
	_things = things
	queue_redraw()


func _draw() -> void:
	for thing: Thing in _things:
		if is_shadow:
			if thing.shadow != null:
				draw_texture_rect_region(thing.shadow, Rect2(thing.shadow_at, thing.shadow_region.size), thing.shadow_region)
			continue
		var color: Color = LIT_COLOR if thing.building != &"" and thing.building == lit else Color.WHITE
		draw_texture_rect_region(thing.texture, thing.body, thing.region, color)


## 마을에 서 있는 모든 것을 앞뒤 순서대로 모은다. sites: 짓는 중인 건물, farmers: 밭마다 일하는 농부 수
static func gather(spots: Dictionary[StringName, Vector2], sites: Array[StringName], farmers: Array[int]) -> Array[Thing]:
	var things: Array[Thing] = []
	for building: StringName in spots:
		things.append(_building(building, spots[building], building in sites))
	for prop: Dictionary in TownLayout.shown(spots):
		things.append(_prop(prop))
	for field: int in farmers.size():
		var feet: Array = TownLayout.data["fields"][field]["farmers"]
		for i: int in mini(farmers[field], feet.size()):
			things.append(_farmer(TownLayout.to_vector(feet[i]), field + i))
	# sort가 같으면 먼저 넣은 것이 뒤에 있다
	var order: Array = range(things.size())
	order.sort_custom(func(a: int, b: int) -> bool: return things[a].sort < things[b].sort or (things[a].sort == things[b].sort and a < b))
	var sorted: Array[Thing] = []
	for i: int in order:
		sorted.append(things[i])
	return sorted


## 망루의 뒤쪽과 앞쪽. looks: 성벽 칸마다의 모습 (WallArt)
static func towers(looks: Array[StringName]) -> Array[Thing]:
	var things: Array[Thing] = []
	var spots: Array = TownLayout.data["watchtowers"]
	for i: int in spots.size():
		var suffix: String = WallArt.tower_suffix(looks, i)
		if suffix == "gone":
			continue
		for part: String in ["watch_back", "watch_front"]:
			var thing: Thing = Thing.new()
			_dress(thing, load(FOLDER + part + suffix + ".png"), TownLayout.to_vector(spots[i]) + TownLayout.to_vector(TownLayout.data[part]))
			things.append(thing)
	return things


## 표시 아이콘이 놓이는 네모. center는 마을의 자리(px)
static func icon_rect(center: Vector2) -> Rect2:
	var icon: Vector2 = Vector2.ONE * ICON_SIZE * Town.DOT
	return Rect2(center - icon / 2.0, icon)


## 건물의 그림이 놓이는 네모
static func body_of(building: StringName, at: Vector2, is_site: bool) -> Rect2:
	return _building(building, at, is_site).body


static func _building(building: StringName, at: Vector2, is_site: bool) -> Thing:
	var sheet: Dictionary = TownLayout.data["site"] if is_site else TownLayout.data["buildings"][building]
	var thing: Thing = Thing.new()
	thing.building = building
	thing.sort = at.y + TownLayout.data["buildings"][building]["sort"]
	_dress(thing, load(FOLDER + sheet["image"]), at + TownLayout.to_vector(sheet["image_offset"]))
	thing.shadow = load(FOLDER + sheet["shadow"])
	thing.shadow_region = Rect2(Vector2.ZERO, thing.shadow.get_size())
	thing.shadow_at = at + TownLayout.to_vector(sheet["shadow_offset"])
	return thing


static func _prop(prop: Dictionary) -> Thing:
	var sheet: Dictionary = TownLayout.data["props"][prop["prop"]]
	var at: Vector2 = TownLayout.to_vector(prop["at"])
	var thing: Thing = Thing.new()
	thing.sort = prop["sort"]
	# 본성은 움직이지 않는 그림이지만, 마우스를 올리면 다른 건물처럼 밝아진다
	if prop["prop"] == "castle":
		thing.building = &"castle"
	thing.texture = PROPS
	thing.region = TownLayout.to_rect(sheet["region"])
	thing.body = Rect2(at + TownLayout.to_vector(sheet["offset"]), thing.region.size)
	if "shadow_region" in sheet:
		thing.shadow = PROPS_SHADOW
		thing.shadow_region = TownLayout.to_rect(sheet["shadow_region"])
		thing.shadow_at = at + TownLayout.to_vector(sheet["shadow_offset"])
	return thing


static func _farmer(feet: Vector2, number: int) -> Thing:
	var sheet: Dictionary = TownLayout.data["residents"]
	var cell: Vector2 = TownLayout.to_vector(sheet["cell"])
	var thing: Thing = Thing.new()
	thing.sort = feet.y
	thing.texture = RESIDENTS
	thing.region = Rect2(Vector2(number % int(sheet["count"]) * cell.x, 0.0), cell)
	thing.body = Rect2(feet - TownLayout.to_vector(sheet["foot"]), cell)
	return thing


static func _dress(thing: Thing, texture: Texture2D, at: Vector2) -> void:
	thing.texture = texture
	thing.region = Rect2(Vector2.ZERO, texture.get_size())
	thing.body = Rect2(at, texture.get_size())
