class_name TownArt
extends Node2D
## 마을에 서 있는 것을 앞뒤 순서대로 그린다. 바뀐 때에만 다시 그린다. 자리는 도트이고, 이 노드를 2배로 키워서 띄운다.
## 그림자는 같은 목록을 is_shadow인 노드가 그린다. 겹친 곳이 진해지지 않게 CanvasGroup 안에 둔다.

## 마우스를 올린 건물을 이만큼 밝게 그린다
const LIT_COLOR: Color = Color(1.35, 1.35, 1.2)
## 건물 보기에서 건물이 아닌 것을 이만큼 어둡게 그린다
const DIM_COLOR: Color = Color(0.5, 0.5, 0.56)
## 건물을 놓으면 비킬 집은 이만큼 흐리게 그린다
const LEAVING_COLOR: Color = Color(1.0, 1.0, 1.0, 0.3)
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
	## 자리표에 적힌 집이나 마당의 물건. 건물과 농부는 비어 있다
	var prop: Dictionary = {}


@export var is_shadow: bool = false

## 마우스를 올린 건물의 이름
var lit: StringName:
	set(value):
		if lit != value:
			lit = value
			queue_redraw()
## 건물만 밝게 보일지
var shows_buildings: bool = false:
	set(value):
		shows_buildings = value
		queue_redraw()
var _things: Array[Thing] = []
var _leaving: Array[Thing] = []


func show_things(things: Array[Thing]) -> void:
	_things = things
	_leaving = []
	queue_redraw()


## 이 건물이 at에 서면 비킬 집을 흐리게 한다. at이 Vector2.INF면 모두 되돌린다
func show_leaving(building: StringName, at: Vector2) -> void:
	_leaving = []
	if at != Vector2.INF:
		_leaving = _things.filter(func(thing: Thing) -> bool: return TownLayout.gives_way(thing.prop, building, at))
	queue_redraw()


func _draw() -> void:
	for thing: Thing in _things:
		if is_shadow:
			if thing.shadow != null:
				draw_texture_rect_region(thing.shadow, Rect2(thing.shadow_at, thing.shadow_region.size), thing.shadow_region)
			continue
		var color: Color = LIT_COLOR if thing.building != &"" and (thing.building == lit or shows_buildings) else Color.WHITE
		if shows_buildings and thing.building == &"":
			color = DIM_COLOR
		if thing in _leaving:
			color = LEAVING_COLOR
		draw_texture_rect_region(thing.texture, thing.body, thing.region, color)


## 마을에 서 있는 모든 것을 앞뒤 순서대로 모은다. sites: 짓는 중인 건물, farmers: 밭마다 일하는 농부 수,
## bottom: 마지막 밭의 아래쪽 끝(마을의 자리). 이보다 아래의 농가와 나무는 아직 없다
static func gather(spots: Dictionary[StringName, Vector2], sites: Array[StringName], farmers: Array[int], bottom: float = INF) -> Array[Thing]:
	var things: Array[Thing] = []
	for building: StringName in spots:
		things.append(building_at(building, spots[building], building in sites))
	for prop: Dictionary in TownLayout.shown(spots):
		if prop["at"][1] * Town.DOT <= bottom:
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


## 본성의 그림
static func castle() -> Thing:
	var props: Array = TownLayout.data["fixed"]
	return _prop(props[props.find_custom(func(prop: Dictionary) -> bool: return prop["prop"] == "castle")])


## 표시 아이콘이 놓이는 네모. center는 마을의 자리(px)
static func icon_rect(center: Vector2) -> Rect2:
	var icon: Vector2 = Vector2.ONE * ICON_SIZE * Town.DOT
	return Rect2(center - icon / 2.0, icon)


## at에 선 건물의 그림. at은 땅의 왼쪽 위다
static func building_at(building: StringName, at: Vector2, is_site: bool = false) -> Thing:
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
	thing.prop = prop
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


## residents.png에서 number번째 농부의 자리
static func farmer_region(number: int) -> Rect2:
	var sheet: Dictionary = TownLayout.data["residents"]
	var cell: Vector2 = TownLayout.to_vector(sheet["cell"])
	return Rect2(Vector2(number % int(sheet["count"]) * cell.x, 0.0), cell)


static func _farmer(feet: Vector2, number: int) -> Thing:
	var sheet: Dictionary = TownLayout.data["residents"]
	var thing: Thing = Thing.new()
	thing.sort = feet.y
	thing.texture = RESIDENTS
	thing.region = farmer_region(number)
	thing.body = Rect2(feet - TownLayout.to_vector(sheet["foot"]), thing.region.size)
	return thing


static func _dress(thing: Thing, texture: Texture2D, at: Vector2) -> void:
	thing.texture = texture
	thing.region = Rect2(Vector2.ZERO, texture.get_size())
	thing.body = Rect2(at, texture.get_size())
